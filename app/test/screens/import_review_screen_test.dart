import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:compendium_app/l10n/app_localizations.dart';
import 'package:compendium_app/src/data/display_defaults.dart';
import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/import_io.dart';
import 'package:compendium_app/src/data/import_work_runner.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/data/sync_writer_lifecycle_scope.dart';
import 'package:compendium_app/src/screens/dance_editor_screen.dart';
import 'package:compendium_app/src/screens/dance_detail_screen.dart';
import 'package:compendium_app/src/screens/import_review_screen.dart';
import 'package:compendium_app/src/theme/app_theme.dart';
import 'package:compendium_app/src/widgets/figure_diff_view.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart' show testFigure;
import 'package:drift/drift.dart' as drift;
import 'package:drift/native.dart';
import 'package:compendium_app/src/widgets/app_dropdown_field.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../figures_support.dart';
import '../support/fmp_fixture_builder.dart';
import '../support/test_repositories.dart';
import '../support/l10n_harness.dart';
import '../support/pump_until.dart';
import '../support/real_fonts.dart';
import '../support/screen_size.dart';
import '../support/usr_english_question.dart';

/// A drift [drift.QueryInterceptor] that can hold the first write of a commit
/// open on a caller-controlled gate. Used to freeze [ImportReviewScreen] in its
/// `committing` phase deterministically (an in-memory DB otherwise resolves the
/// commit within a single microtask, so the transient committing frame would
/// never render). Reads and open-time work are never gated, so it only bites
/// once the test arms a gate right before pressing Import.
class _CommitGate extends drift.QueryInterceptor {
  Completer<void>? _gate;

  int? _danceInsertsToLetThrough;

  /// Arms the interceptor so the next data write awaits [gate] before running.
  /// With [afterDanceInserts], that many dance-row inserts run first and the
  /// gate holds the next one instead, so the commit stops part-way through its
  /// batch with the earlier records fully handled.
  void arm(Completer<void> gate, {int? afterDanceInserts}) {
    _gate = gate;
    _danceInsertsToLetThrough = afterDanceInserts;
  }

  Future<void> _maybeBlock(String? statement) async {
    final gate = _gate;
    if (gate == null || gate.isCompleted) return;
    final letThrough = _danceInsertsToLetThrough;
    if (letThrough != null) {
      if (statement == null || !statement.contains('INTO "dances"')) return;
      if (letThrough > 0) {
        _danceInsertsToLetThrough = letThrough - 1;
        return;
      }
    }
    _gate = null; // Block only the first write of the armed commit.
    await gate.future;
  }

  @override
  Future<int> runInsert(
    drift.QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) async {
    await _maybeBlock(statement);
    return executor.runInsert(statement, args);
  }

  @override
  Future<void> runBatched(
    drift.QueryExecutor executor,
    drift.BatchedStatements statements,
  ) async {
    await _maybeBlock(null);
    return executor.runBatched(statements);
  }
}

Dance _dance(
  String id,
  String title, {
  List<Figure> figures = const [],
  Provenance? provenance,
}) => Dance(
  id: id,
  title: title,
  figures: figures,
  provenance: provenance,
  createdAt: DateTime.utc(2026, 1, 1),
  updatedAt: DateTime.utc(2026, 1, 1),
);

/// Encodes a one-or-more-dance [CompendiumArchive] as the generic-JSON payload
/// the [GenericJsonAdapter] consumes.
String _archivePayload(
  List<Dance> dances, {
  List<Choreographer> choreographers = const [],
}) => encodeArchive(
  CompendiumArchive(
    exportedAt: DateTime.utc(2026, 7, 15),
    dances: dances,
    choreographers: choreographers,
  ),
);

Future<void> _pump(
  WidgetTester tester,
  CompendiumRepositories repos, {
  required String payload,
  SourceAdapter Function()? adapterFactory,
  List<ImportSource>? sources,
  UrlFetcher? fetcher,
  ImportBytePicker? bytePicker,
}) async {
  await tester.binding.setSurfaceSize(const Size(1000, 1600));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      home: RepositoriesScope(
        repositories: repos,
        child: ImportReviewScreen(
          sources:
              sources ??
              [
                ImportSource(
                  kind: ImportSourceKind.genericJson,
                  adapterFactory: adapterFactory ?? GenericJsonAdapter.new,
                ),
              ],
          picker: () async => payload,
          bytePicker: bytePicker,
          fetcher: fetcher,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Drives input → planning → review: taps "Choose file…" (canned picker) then
/// "Review import".
Future<void> _toReview(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('import-choose-file')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('import-continue')));
  await tester.pumpAndSettle();
}

/// Types [url] into the URL field and taps "Fetch".
Future<void> _fetch(WidgetTester tester, String url) async {
  await tester.enterText(find.byKey(const ValueKey('import-url-field')), url);
  await tester.tap(find.byKey(const ValueKey('import-fetch-url')));
  await tester.pumpAndSettle();
}

/// Pumps the review screen with [RepositoriesScope] and [ActiveDialectScope]
/// installed **above** the Navigator (via [MaterialApp.builder], mirroring
/// `main.dart`) so the per-row **Edit** action can push the real
/// [DanceEditorScreen] route and have it find its inherited scopes.
Future<void> _pumpForEdit(
  WidgetTester tester,
  CompendiumRepositories repos, {
  required String payload,
  List<ImportSource>? sources,
  ImportBytePicker? bytePicker,
}) async {
  await tester.binding.setSurfaceSize(const Size(1000, 1600));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final notifier = ValueNotifier<Dialect>(Dialect.larksRobins);
  addTearDown(notifier.dispose);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      builder: (context, child) => RepositoriesScope(
        repositories: repos,
        child: ActiveDialectScope(notifier: notifier, child: child!),
      ),
      home: ImportReviewScreen(
        sources:
            sources ??
            [
              ImportSource(
                kind: ImportSourceKind.genericJson,
                adapterFactory: GenericJsonAdapter.new,
              ),
            ],
        picker: () async => payload,
        bytePicker: bytePicker,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  // A .USR commit builds its sets on [importWorkRunner]; under fake time a
  // worker isolate's reply never arrives, so build in place.
  setUp(() => importWorkRunner = runImportWorkInline);
  tearDown(() => importWorkRunner = runImportWorkOnWorker);
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('planning shows determinate progress that tracks the parse', (
    tester,
  ) async {
    // Hold planning open on the sixth of ten records: the first five are done,
    // so the spinner must read 50%, not spin forever like a hang.
    final gate = Completer<void>();
    final repos = openTestRepositories();
    await _pump(
      tester,
      repos,
      payload: _archivePayload([
        for (var i = 0; i < 10; i++) _dance('d$i', 'Dance $i'),
      ]),
      adapterFactory: () => _GatedJsonAdapter(gate, gateAtFetch: 6),
    );
    await tester.tap(find.byKey(const ValueKey('import-choose-file')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('import-continue')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    final spinner = tester.widget<CircularProgressIndicator>(
      find.descendant(
        of: find.byKey(const ValueKey('import-planning')),
        matching: find.byType(CircularProgressIndicator),
      ),
    );
    expect(spinner.value, closeTo(0.5, 1e-9));

    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('Dance 0'), findsOneWidget);
    expect(find.byKey(const ValueKey('import-planning')), findsNothing);
  });

  testWidgets('an oversized text import file is rejected with a friendly '
      'SnackBar', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1000, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repos = openTestRepositories();
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        home: RepositoriesScope(
          repositories: repos,
          child: ImportReviewScreen(
            sources: [
              ImportSource(
                kind: ImportSourceKind.genericJson,
                adapterFactory: GenericJsonAdapter.new,
              ),
            ],
            picker: () async =>
                throw const ImportFileTooLargeException(30 * 1024 * 1024),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('import-choose-file')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('import-file-too-large')), findsOneWidget);
    expect(
      find.text(
        'That file is larger than the 25 MB limit. Choose a smaller file and try again.',
      ),
      findsOneWidget,
    );
  });

  // FAIL-4: a file that is not UTF-8, or that the file system will not hand
  // over, escaped the button and nothing on screen changed.
  for (final (label, error, key) in [
    (
      'not UTF-8 text',
      const FormatException('Unexpected extension byte'),
      'import-file-not-text',
    ),
    (
      'locked or unreachable',
      const FileSystemException('Cannot open file'),
      'import-file-unreadable',
    ),
  ]) {
    testWidgets('choosing a file that is $label says so', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1000, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final repos = openTestRepositories();
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: RepositoriesScope(
            repositories: repos,
            child: ImportReviewScreen(
              sources: [
                ImportSource(
                  kind: ImportSourceKind.genericJson,
                  adapterFactory: GenericJsonAdapter.new,
                ),
              ],
              picker: () async => throw error,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('import-choose-file')));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byKey(ValueKey(key)), findsOneWidget);
    });
  }

  /// Presses Import with the commit held at the second dance's insert, then
  /// expects the committing view to read "1 / 3": one record handled.
  Future<void> expectCommitCountAdvances(
    WidgetTester tester,
    _CommitGate gate,
  ) async {
    final l10n = lookupAppLocalizations(const Locale('en'));
    final commitGate = Completer<void>();
    gate.arm(commitGate, afterDanceInserts: 1);
    await tester.tap(find.byKey(const ValueKey('import-commit-button')));
    await tester.pump();
    await tester.pump();
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('import-commit-progress')))
          .data,
      l10n.importReviewCommitProgress(1, 3),
    );
    commitGate.complete();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('import-result-dialog')), findsOneWidget);
  }

  CompendiumRepositories gatedRepos(_CommitGate gate) => CompendiumRepositories(
    openWidgetTestDatabase(
      executor: NativeDatabase.memory().interceptWith(gate),
    ),
    contraTaxonomy,
  );

  testWidgets('a generic-JSON commit count advances as records are written', (
    tester,
  ) async {
    // Each of the screen's three commit calls must forward its progress; this
    // one covers the generic pipeline path.
    final gate = _CommitGate();
    await _pump(
      tester,
      gatedRepos(gate),
      payload: _archivePayload([
        _dance('d1', 'First Reel'),
        _dance('d2', 'Second Reel'),
        _dance('d3', 'Third Reel'),
      ]),
    );
    await _toReview(tester);
    await expectCommitCountAdvances(tester, gate);
  });

  testWidgets('a published-collection commit count advances as records are '
      'written', (tester) async {
    final gate = _CommitGate();
    const metadata = PublishedCollectionMetadata(
      collectionId: 'published',
      collectionVersion: '1.0.0',
      archiveDigest: 'digest',
      permission: 'author-granted',
      license: 'CC0',
    );
    await tester.binding.setSurfaceSize(const Size(1000, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        home: RepositoriesScope(
          repositories: gatedRepos(gate),
          child: ImportReviewScreen(
            sources: [
              ImportSource(
                kind: ImportSourceKind.publishedCollection,
                adapterFactory: () => PublishedCollectionAdapter(metadata),
                preselected: true,
              ),
            ],
            publishedCollection: PublishedCollectionSeed(
              json: _archivePayload([
                _dance('d1', 'First Reel'),
                _dance('d2', 'Second Reel'),
                _dance('d3', 'Third Reel'),
              ]),
              metadata: metadata,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await expectCommitCountAdvances(tester, gate);
  });

  testWidgets('standalone published seed cannot fall back to editable input', (
    tester,
  ) async {
    final repos = openTestRepositories();
    final source = ImportSource(
      kind: ImportSourceKind.publishedCollection,
      adapterFactory: () => PublishedCollectionAdapter(
        PublishedCollectionMetadata(
          collectionId: 'published',
          collectionVersion: '1.0.0',
          archiveDigest: 'digest',
          permission: '{}',
          license: 'CC0',
        ),
      ),
      preselected: true,
    );
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        home: RepositoriesScope(
          repositories: repos,
          child: ImportReviewScreen(
            sources: [source],
            publishedCollection: const PublishedCollectionSeed(
              json: 'not an archive',
              metadata: PublishedCollectionMetadata(
                collectionId: 'published',
                collectionVersion: '1.0.0',
                archiveDigest: 'digest',
                permission: '{}',
                license: 'CC0',
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('import-message')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('import-back-to-input')));
    await tester.pumpAndSettle();

    expect(find.byType(ImportReviewScreen), findsNothing);
  });

  testWidgets('renders a new-dance row and commits it into the collection', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await _pump(
      tester,
      repos,
      payload: _archivePayload([_dance('d1', 'Brand New Reel')]),
    );

    await _toReview(tester);

    expect(find.byKey(const ValueKey('import-row-0')), findsOneWidget);
    expect(find.text('Brand New Reel'), findsOneWidget);
    // A new dance defaults to import (importable count = 1).
    expect(find.text('Will import: 1 dance (of 1)'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('import-commit-button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('import-result-dialog')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('import-summary-Created')),
      findsOneWidget,
    );

    final all = await repos.dances.listAll();
    expect(all.map((d) => d.title), contains('Brand New Reel'));
  });

  testWidgets('a collection import tags new dances with the default import '
      'tags (#1476), and undo leaves the tag itself alone', (tester) async {
    final repos = openTestRepositories();
    final tagId = await repos.tags.upsert(Tag(id: 'no-card', name: 'No card'));
    await repos.settings.set(
      kDefaultImportTagNamesKey,
      encodeDefaultImportTagNames(['No card', 'Deleted tag']),
    );
    await _pump(
      tester,
      repos,
      payload: _archivePayload([_dance('d1', 'Tagged On Import')]),
    );
    await _toReview(tester);
    await tester.tap(find.byKey(const ValueKey('import-commit-button')));
    await tester.pumpAndSettle();

    final imported = (await repos.dances.listAll()).single;
    expect(imported.tagIds, [tagId]);

    await tester.tap(find.byKey(const ValueKey('import-undo-button')));
    await tester.pumpAndSettle();

    expect(await repos.dances.listAll(), isEmpty);
    expect(await repos.tags.getById(tagId), isNotNull);
  });

  testWidgets('with no default import tags a new dance stays untagged', (
    tester,
  ) async {
    final repos = openTestRepositories();
    final _ = await repos.tags.upsert(Tag(id: 'no-card', name: 'No card'));
    await _pump(
      tester,
      repos,
      payload: _archivePayload([_dance('d1', 'Plain Import')]),
    );
    await _toReview(tester);
    await tester.tap(find.byKey(const ValueKey('import-commit-button')));
    await tester.pumpAndSettle();

    expect((await repos.dances.listAll()).single.tagIds, isEmpty);
  });

  testWidgets('reimport row updates the matched dance in place', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(
      _dance(
        'existing',
        'Old Title',
        provenance: Provenance(
          source: ProvenanceSource.json,
          externalId: 'ext1',
          importedAt: DateTime.utc(2026, 1, 1),
        ),
      ).copyWith(rating: 4, callingNotes: 'My notes'),
    );

    await _pump(
      tester,
      repos,
      payload: _archivePayload([
        _dance(
          'incoming',
          'Refreshed Title',
          figures: [customFigure('Circle right once around')],
          provenance: Provenance(
            source: ProvenanceSource.json,
            externalId: 'ext1',
            importedAt: DateTime.utc(2026, 6, 1),
          ),
        ),
      ]),
    );
    await _toReview(tester);

    // The reimport option is offered but is NOT selected by default (issue
    // #446): the row defaults to skip/keep-local so a re-import never silently
    // overwrites local edits. The user must deliberately choose to overwrite.
    expect(find.byKey(const ValueKey('import-row-0-reimport')), findsOneWidget);
    expect(find.text('Will import: 0 dances (of 1)'), findsOneWidget);
    // No overwrite is queued yet, so the pre-commit warning is absent.
    expect(
      find.byKey(const ValueKey('import-overwrite-warning')),
      findsNothing,
    );

    // Deliberately choose to re-import (overwrite) the matched dance.
    await tester.tap(find.byKey(const ValueKey('import-row-0-reimport')));
    await tester.pumpAndSettle();
    expect(find.text('Will import: 1 dance (of 1)'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('import-commit-button')));
    await tester.pumpAndSettle();

    final all = await repos.dances.listAll();
    expect(all.length, 1);
    expect(all.single.id, 'existing');
    // Only the choreography is refreshed; the caller's own title, rating and
    // notes stay (INTAKE-7).
    expect(figuresOf(all.single), hasLength(1));
    expect(all.single.title, 'Old Title');
    expect(all.single.rating, 4);
    expect(all.single.callingNotes, 'My notes');
  });

  testWidgets('Also update title and credit is offered only on Re-import, '
      'off by default, and takes the title and credit when ticked', (
    tester,
  ) async {
    final repos = openTestRepositories();
    final author = await repos.choreographers.upsert(
      Choreographer(id: 'old-author', name: 'Old Author'),
    );
    await repos.dances.create(
      _dance(
        'existing',
        'Old Title',
        provenance: Provenance(
          source: ProvenanceSource.json,
          externalId: 'ext1',
          importedAt: DateTime.utc(2026, 1, 1),
        ),
      ).copyWith(authorIds: [author], rating: 4, callingNotes: 'My notes'),
    );

    await _pump(
      tester,
      repos,
      payload: _archivePayload(
        [
          _dance(
            'incoming',
            'Corrected Title',
            figures: [customFigure('Circle right once around')],
            provenance: Provenance(
              source: ProvenanceSource.json,
              externalId: 'ext1',
              importedAt: DateTime.utc(2026, 6, 1),
            ),
          ).copyWith(authorIds: ['new-author']),
        ],
        choreographers: [Choreographer(id: 'new-author', name: 'New Author')],
      ),
    );
    await _toReview(tester);

    final box = find.byKey(const ValueKey('import-row-0-title-and-credit'));
    // Not on a skipped row: it changes nothing there.
    expect(box, findsNothing);
    await tester.tap(find.byKey(const ValueKey('import-row-0-reimport')));
    await tester.pumpAndSettle();
    expect(box, findsOneWidget);
    expect(tester.widget<CheckboxListTile>(box).value, isFalse);
    // One control to a screen reader: its label, the dance it applies to, and
    // its state.
    expect(
      tester.getSemantics(
        find.descendant(of: box, matching: find.byType(Checkbox)),
      ),
      isSemantics(
        label:
            'Also update title and credit\n'
            'Takes this file\'s title and author credit for "Old Title". '
            'Your rating, tags, notes and links stay as they are.',
        hasCheckedState: true,
        isChecked: false,
        hasTapAction: true,
      ),
    );

    await tester.tap(box);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('import-commit-button')));
    await tester.pumpAndSettle();

    final dance = (await repos.dances.getById('existing'))!;
    expect(dance.title, 'Corrected Title');
    expect(
      [
        for (final id in dance.authorIds)
          (await repos.choreographers.getById(id))!.name,
      ],
      ['New Author'],
    );
    expect(figuresOf(dance), hasLength(1));
    expect(dance.rating, 4);
    expect(dance.callingNotes, 'My notes');
  });

  // The maintainer's ruling, 2026-11-28: when Re-import onto makes an English
  // dance contra, the warning names what that removes, on the rows it
  // applies to.
  testWidgets('a re-import that makes an English dance contra names what it '
      'removes, on its row and in the count above Import', (tester) async {
    final repos = openTestRepositories();
    Provenance prov(String ext, int month) => Provenance(
      source: ProvenanceSource.json,
      externalId: ext,
      importedAt: DateTime.utc(2026, month, 1),
    );
    final figure = [
      testFigure(move: customMove, params: {'text': 'x'}),
    ];
    await repos.dances.create(
      Dance(
        id: 'english',
        title: 'Old English',
        form: DanceForm.ecd,
        formation: const Formation(FormationShape.dupleMinor, improper: true),
        barnesReference: 'BIII p. 92',
        figures: figure,
        provenance: prov('ext1', 1),
        createdAt: DateTime.utc(2026, 1, 1),
        updatedAt: DateTime.utc(2026, 1, 1),
      ),
    );
    await repos.dances.create(
      _dance(
        'contra',
        'Old Contra',
        figures: figure,
        provenance: prov('ext2', 1),
      ),
    );

    await _pump(
      tester,
      repos,
      payload: _archivePayload(
        [
          _dance(
            'in1',
            'English Refreshed',
            figures: figure,
            provenance: prov('ext1', 6),
          ),
          _dance(
            'in2',
            'Contra Refreshed',
            figures: figure,
            provenance: prov('ext2', 6),
          ).copyWith(authorIds: ['c1', 'c2']),
          // No provenance: matched by title only, so it can be linked.
          _dance('in3', 'Old English', figures: figure),
        ],
        choreographers: [
          Choreographer(id: 'c1', name: 'Sharp, Cecil'),
          Choreographer(id: 'c2', name: 'Shaw, Pat'),
        ],
      ),
    );
    await _toReview(tester);
    await tester.tap(find.byKey(const ValueKey('import-row-0-reimport')));
    await tester.tap(find.byKey(const ValueKey('import-row-1-reimport')));
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('import-row-0-form-change')))
          .data,
      "Importing changes this dance's form to Contra, so its Barnes "
      'reference and its Starts improper mark will be removed.',
    );
    // A contra dance refreshed from a contra dance keeps its form: no notice.
    expect(
      find.byKey(const ValueKey('import-row-1-form-change')),
      findsNothing,
    );
    const removes =
        '1 of them becomes another dance form and loses its Barnes reference, '
        'Starts improper mark, tempo or beats a bar, as its row says.';
    expect(find.textContaining(removes), findsOneWidget);
    // A name stored family name first keeps its comma, so the row's credit
    // sets the names apart with a semicolon.
    expect(
      find.textContaining('By Sharp, Cecil; Shaw, Pat · '),
      findsOneWidget,
    );

    // Import and edit asks first, and its question names the same removal.
    await tester.tap(find.byKey(const ValueKey('import-row-0-edit')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('import-edit-overwrite-confirm')),
        matching: find.textContaining(
          'so its Barnes reference and its Starts improper mark will be '
          'removed.',
        ),
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    // A link onto the same dance replaces it outright, so the overwrite
    // warning counts it and the re-import count leaves it out, as it leaves
    // out a retitle (the dance is counted once, as replaced).
    await tester.tap(find.byKey(const ValueKey('import-row-2-link-english')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('import-overwrite-warning')),
      findsOneWidget,
    );
    expect(find.textContaining(removes), findsNothing);
    await tester.tap(find.byKey(const ValueKey('import-row-2-skip')));
    await tester.pumpAndSettle();
    expect(find.textContaining(removes), findsOneWidget);

    // Skipping the English row takes both away.
    await tester.tap(find.byKey(const ValueKey('import-row-0-skip')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('import-row-0-form-change')),
      findsNothing,
    );
    expect(find.textContaining(removes), findsNothing);
    expect(
      find.byKey(const ValueKey('import-reimport-warning')),
      findsOneWidget,
    );
  });

  testWidgets(
    'reimport row defaults to keep-local (skip) and shows an accessible '
    're-import warning only once Re-import is chosen',
    (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        _dance(
          'existing',
          'Old Title',
          provenance: Provenance(
            source: ProvenanceSource.json,
            externalId: 'ext1',
            importedAt: DateTime.utc(2026, 1, 1),
          ),
        ),
      );

      await _pump(
        tester,
        repos,
        payload: _archivePayload([
          _dance(
            'incoming',
            'Refreshed Title',
            provenance: Provenance(
              source: ProvenanceSource.json,
              externalId: 'ext1',
              importedAt: DateTime.utc(2026, 6, 1),
            ),
          ),
        ]),
      );
      await _toReview(tester);

      // Default is skip: nothing importable, commit disabled, no warning.
      expect(find.text('Will import: 0 dances (of 1)'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(
              find.byKey(const ValueKey('import-commit-button')),
            )
            .onPressed,
        isNull,
      );
      expect(
        find.byKey(const ValueKey('import-overwrite-warning')),
        findsNothing,
      );

      // Choosing Re-import surfaces the accessible count banner. A re-import
      // replaces only the choreography (INTAKE-7), so it says that, not
      // "overwritten".
      await tester.tap(find.byKey(const ValueKey('import-row-0-reimport')));
      await tester.pumpAndSettle();

      const reimportOne =
          'Re-import replaces the figures, formation and progression of 1 '
          'existing dance, and can change its dance form. Its rating, tags and '
          'notes stay.';
      expect(
        find.byKey(const ValueKey('import-reimport-warning')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('import-overwrite-warning')),
        findsNothing,
      );
      expect(find.text(reimportOne), findsOneWidget);
      // The count is announced to assistive tech as a warning (not color-only).
      expect(find.bySemanticsLabel('Warning: $reimportOne'), findsOneWidget);

      // Ticking Also update title and credit adds that to the banner.
      await tester.tap(
        find.byKey(const ValueKey('import-row-0-title-and-credit')),
      );
      await tester.pumpAndSettle();
      expect(
        find.text(
          "$reimportOne 1 of them also takes the file's title and credit.",
        ),
        findsOneWidget,
      );

      // Switching back to skip removes the warning again.
      await tester.tap(find.byKey(const ValueKey('import-row-0-skip')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('import-reimport-warning')),
        findsNothing,
      );
    },
  );

  testWidgets(
    'the re-import warning aggregates and pluralizes across reimport rows',
    (tester) async {
      final repos = openTestRepositories();
      for (final ext in ['ext1', 'ext2']) {
        await repos.dances.create(
          _dance(
            'existing-$ext',
            'Old $ext',
            provenance: Provenance(
              source: ProvenanceSource.json,
              externalId: ext,
              importedAt: DateTime.utc(2026, 1, 1),
            ),
          ),
        );
      }

      await _pump(
        tester,
        repos,
        payload: _archivePayload([
          for (final ext in ['ext1', 'ext2'])
            _dance(
              'incoming-$ext',
              'Fresh $ext',
              provenance: Provenance(
                source: ProvenanceSource.json,
                externalId: ext,
                importedAt: DateTime.utc(2026, 6, 1),
              ),
            ),
        ]),
      );
      await _toReview(tester);

      // Both rows default to skip (keep-local): no overwrites queued.
      expect(
        find.byKey(const ValueKey('import-overwrite-warning')),
        findsNothing,
      );

      // Choose Re-import on the first row → singular banner.
      await tester.tap(find.byKey(const ValueKey('import-row-0-reimport')));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Re-import replaces the figures, formation and progression of 1 '
          'existing dance, and can change its dance form. Its rating, tags and '
          'notes stay.',
        ),
        findsOneWidget,
      );

      // Choose Re-import on the second row → aggregated, pluralized banner.
      await tester.tap(find.byKey(const ValueKey('import-row-1-reimport')));
      await tester.pumpAndSettle();
      const reimportTwo =
          'Re-import replaces the figures, formation and progression of 2 '
          'existing dances, and can change their dance form. Their ratings, '
          'tags and notes stay.';
      expect(find.text(reimportTwo), findsOneWidget);
      expect(find.bySemanticsLabel('Warning: $reimportTwo'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('import-overwrite-warning')),
        findsNothing,
      );
    },
  );

  testWidgets(
    'colliding legacy aliases within one batch import as new rather than '
    'both reimporting the same dance',
    (tester) async {
      final repos = openTestRepositories();
      // A single existing local dance, received under the bare upstream id
      // before receive keys carried the upstream source.
      await repos.dances.create(
        _dance(
          'existing',
          'Old Title',
          provenance: Provenance(
            source: ProvenanceSource.json,
            externalId: '457',
            importedAt: DateTime.utc(2026, 1, 1),
          ),
        ),
      );

      // Two incoming records with distinct receive keys (`contradb:457`,
      // `callersbox:457`) whose legacy fallback key is the same bare `457`.
      // These are two different dances that only coincide on that stale
      // alias — letting each independently fall back to it would reimport
      // both onto 'existing', overwriting it twice and mapping two program
      // slots onto one dance. Neither may claim the alias once two distinct
      // current keys in the batch resolve to it, so both come in as new.
      await _pump(
        tester,
        repos,
        payload: _archivePayload([
          for (final (id, source) in [
            ('incoming-a', ProvenanceSource.contradb),
            ('incoming-b', ProvenanceSource.callersbox),
          ])
            _dance(
              id,
              'Fresh $id',
              provenance: Provenance(
                source: source,
                externalId: '457',
                importedAt: DateTime.utc(2026, 6, 1),
              ),
            ),
        ]),
      );
      await _toReview(tester);

      // Neither row reimports the existing dance; both are offered as new.
      expect(find.byKey(const ValueKey('import-row-0-reimport')), findsNothing);
      expect(find.byKey(const ValueKey('import-row-1-reimport')), findsNothing);
      expect(find.byKey(const ValueKey('import-row-0-create')), findsOneWidget);
      expect(find.byKey(const ValueKey('import-row-1-create')), findsOneWidget);

      // Nothing is queued to be overwritten.
      expect(
        find.byKey(const ValueKey('import-overwrite-warning')),
        findsNothing,
      );
    },
  );

  testWidgets('ambiguous row defaults to skip and is not committed silently', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance('existing', "Sackett's Harbor"));

    await _pump(
      tester,
      repos,
      payload: _archivePayload([
        _dance(
          'incoming',
          'Sacketts Harbor',
          figures: [customFigure('Circle right once around')],
        ),
      ]),
    );
    await _toReview(tester);

    // Ambiguous → link/duplicate/skip offered; skip is the default, so nothing
    // is importable until the user chooses.
    expect(find.byKey(const ValueKey('import-row-0-skip')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('import-row-0-duplicate')),
      findsOneWidget,
    );
    expect(find.textContaining('Same dance — replace'), findsOneWidget);
    expect(find.text('Will import: 0 dances (of 1)'), findsOneWidget);
    // Commit is disabled while everything is skipped (no misleading control).
    final commit = tester.widget<FilledButton>(
      find.byKey(const ValueKey('import-commit-button')),
    );
    expect(commit.onPressed, isNull);

    // Choosing "duplicate" makes it importable and commits a new dance.
    await tester.tap(find.byKey(const ValueKey('import-row-0-duplicate')));
    await tester.pumpAndSettle();
    expect(find.text('Will import: 1 dance (of 1)'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('import-commit-button')));
    await tester.pumpAndSettle();

    final all = await repos.dances.listAll();
    expect(all.length, 2);
  });

  testWidgets('skip all possible matches sets every ambiguous row to skip', (
    tester,
  ) async {
    final l10n = lookupAppLocalizations(const Locale('en'));
    final repos = openTestRepositories();
    await repos.dances.create(_dance('existing', "Sackett's Harbor"));

    await _pump(
      tester,
      repos,
      payload: _archivePayload([
        _dance(
          'incoming',
          'Sacketts Harbor',
          figures: [customFigure('Circle right once around')],
        ),
      ]),
    );
    await _toReview(tester);
    // Only possible matches here, so only that bulk control is offered.
    expect(find.byKey(const ValueKey('import-bulk-reimport')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('import-row-0-duplicate')));
    await tester.pumpAndSettle();
    expect(find.text(l10n.importReviewWillImport(1, 1)), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('import-bulk-skip-ambiguous')));
    await tester.pumpAndSettle();
    expect(find.text(l10n.importReviewWillImport(0, 1)), findsOneWidget);
  });

  testWidgets('linking an ambiguous row updates the chosen candidate', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance('cand', "Sackett's Harbor"));

    await _pump(
      tester,
      repos,
      payload: _archivePayload([
        _dance(
          'incoming',
          'Sacketts Harbor',
          figures: [customFigure('Circle right once around')],
        ),
      ]),
    );
    await _toReview(tester);

    await tester.tap(find.byKey(const ValueKey('import-row-0-link-cand')));
    await tester.pumpAndSettle();
    // Link rewrites the matched dance with the incoming content, exactly like
    // re-import, so it must raise the same overwrite warning before commit.
    expect(
      find.byKey(const ValueKey('import-overwrite-warning')),
      findsOneWidget,
    );
    expect(find.text('1 existing dance will be overwritten'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('import-commit-button')));
    await tester.pumpAndSettle();

    final all = await repos.dances.listAll();
    expect(all.length, 1);
    expect(all.single.id, 'cand');
    expect(all.single.title, 'Sacketts Harbor');
    expect(find.byKey(const ValueKey('import-summary-Linked')), findsOneWidget);
  });

  group('possible matches under another title (#1907)', () {
    // The reporter's collection: two dances by Chris Weiler, and an incoming
    // Caller's Box variant spelled differently from both.
    Future<CompendiumRepositories> reporterCollection() async {
      final repos = openTestRepositories();
      // ignore: unused_result
      await repos.choreographers.upsert(
        Choreographer(id: 'weiler', name: 'Chris Weiler'),
      );
      for (final (id, title) in [
        ('base', 'A1 Reel'),
        ('impvar', 'A1 Reel (Imp Var)'),
      ]) {
        await repos.dances.create(
          _dance(id, title).copyWith(authorIds: const ['weiler']),
        );
      }
      return repos;
    }

    String incomingVariant() => encodeArchive(
      CompendiumArchive(
        exportedAt: DateTime.utc(2026, 7, 15),
        choreographers: [Choreographer(id: 'cw', name: 'Chris Weiler')],
        dances: [
          _dance(
            'incoming',
            'A-1 Reel {variant}',
            figures: [customFigure('Circle right once around')],
          ).copyWith(authorIds: const ['cw']),
        ],
      ),
    );

    testWidgets('are offered, labelled, and never chosen for the user', (
      tester,
    ) async {
      final l10n = lookupAppLocalizations(const Locale('en'));
      final repos = await reporterCollection();
      await _pump(tester, repos, payload: incomingVariant());
      await _toReview(tester);

      expect(find.text(l10n.importReviewPossibleTitleMatch), findsOneWidget);
      expect(
        find.text(l10n.importReviewOptionPossibleTitle('A1 Reel (Imp Var)')),
        findsOneWidget,
      );
      expect(
        find.text(l10n.importReviewOptionPossibleTitle('A1 Reel')),
        findsOneWidget,
      );
      // New dance stays the default, so committing as-is adds a dance and
      // replaces nothing.
      expect(find.text(l10n.importReviewWillImport(1, 1)), findsOneWidget);
      expect(
        find.byKey(const ValueKey('import-overwrite-warning')),
        findsNothing,
      );
      // Not a dedupe match, so the possible-match bulk control is not offered.
      expect(
        find.byKey(const ValueKey('import-bulk-skip-ambiguous')),
        findsNothing,
      );
      await tester.tap(find.byKey(const ValueKey('import-commit-button')));
      await tester.pumpAndSettle();
      expect(await repos.dances.listAll(), hasLength(3));
    });

    testWidgets('"Skip all possible matches" leaves a row whose only matches '
        'are these on New dance', (tester) async {
      final l10n = lookupAppLocalizations(const Locale('en'));
      final repos = await reporterCollection();
      await repos.dances.create(_dance('sackett', "Sackett's Harbor"));
      await _pump(
        tester,
        repos,
        payload: encodeArchive(
          CompendiumArchive(
            exportedAt: DateTime.utc(2026, 7, 15),
            choreographers: [Choreographer(id: 'cw', name: 'Chris Weiler')],
            dances: [
              // A genuine fuzzy match, so the bulk control is offered…
              _dance('fuzzy', 'Sacketts Harbor'),
              // …and a row whose only matches are under another title.
              _dance(
                'incoming',
                'A-1 Reel {variant}',
                figures: [customFigure('Circle right once around')],
              ).copyWith(authorIds: const ['cw']),
            ],
          ),
        ),
      );
      await _toReview(tester);
      await tester.tap(find.byKey(const ValueKey('import-row-0-duplicate')));
      await tester.pumpAndSettle();
      expect(find.text(l10n.importReviewWillImport(2, 2)), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey('import-bulk-skip-ambiguous')),
      );
      await tester.pumpAndSettle();

      // The fuzzy row is skipped; the possible-only row is still New dance.
      expect(find.text(l10n.importReviewWillImport(1, 2)), findsOneWidget);
    });

    testWidgets('a dance that is already a fuzzy candidate is offered once', (
      tester,
    ) async {
      final l10n = lookupAppLocalizations(const Locale('en'));
      final repos = await reporterCollection();
      // `A-1 Reel` scores ~0.89 against `A1 Reel` (a fuzzy candidate) and has
      // the same core title, so `base` is in both lists.
      await _pump(
        tester,
        repos,
        payload: encodeArchive(
          CompendiumArchive(
            exportedAt: DateTime.utc(2026, 7, 15),
            choreographers: [Choreographer(id: 'cw', name: 'Chris Weiler')],
            dances: [
              _dance(
                'incoming',
                'A-1 Reel',
                figures: [customFigure('Circle right once around')],
              ).copyWith(authorIds: const ['cw']),
            ],
          ),
        ),
      );
      await _toReview(tester);

      expect(tester.takeException(), isNull);
      expect(
        find.byKey(const ValueKey('import-row-0-link-base')),
        findsOneWidget,
      );
      expect(
        find.text(l10n.importReviewOptionPossibleTitle('A1 Reel')),
        findsNothing,
      );
      expect(
        find.text(l10n.importReviewOptionPossibleTitle('A1 Reel (Imp Var)')),
        findsOneWidget,
      );
    });

    testWidgets('choosing one replaces that dance and only that one', (
      tester,
    ) async {
      final repos = await reporterCollection();
      await _pump(tester, repos, payload: incomingVariant());
      await _toReview(tester);

      await tester.tap(find.byKey(const ValueKey('import-row-0-link-impvar')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('import-overwrite-warning')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('import-commit-button')));
      await tester.pumpAndSettle();

      final all = {for (final d in await repos.dances.listAll()) d.id: d};
      expect(all.keys, unorderedEquals(['base', 'impvar']));
      expect(all['impvar']!.title, 'A-1 Reel {variant}');
      expect(all['base']!.title, 'A1 Reel');
    });
  });

  group('a record with no figures never replaces a dance', () {
    // Replacing a dance writes the incoming figure list over its own, so a
    // record that carries none (a Caller's Box dance below the `full`
    // permission tier, a title-only list) would erase the transcription.
    Future<CompendiumRepositories> collection() async {
      final repos = openTestRepositories();
      // ignore: unused_result
      await repos.choreographers.upsert(
        Choreographer(id: 'weiler', name: 'Chris Weiler'),
      );
      for (final (id, title) in [
        ('base', 'A1 Reel'),
        ('impvar', 'A1 Reel (Imp Var)'),
        ('musk', 'Money Musk'),
      ]) {
        await repos.dances.create(
          _dance(
            id,
            title,
            figures: [customFigure('Circle left once around')],
          ).copyWith(authorIds: const ['weiler']),
        );
      }
      return repos;
    }

    String incoming(String title) => encodeArchive(
      CompendiumArchive(
        exportedAt: DateTime.utc(2026, 7, 15),
        choreographers: [Choreographer(id: 'cw', name: 'Chris Weiler')],
        dances: [
          _dance('incoming', title).copyWith(authorIds: const ['cw']),
        ],
      ),
    );

    Future<void> expectFiguresKept(
      CompendiumRepositories repos,
      String id,
    ) async {
      final kept = (await repos.dances.getById(id))!;
      expect((kept.figuresSource as DecodedFigures).figures, hasLength(1));
    }

    testWidgets('is not offered a dance under another title to replace', (
      tester,
    ) async {
      final repos = await collection();
      await _pump(tester, repos, payload: incoming('A-1 Reel {variant}'));
      await _toReview(tester);

      expect(
        find.byKey(const ValueKey('import-row-0-link-impvar')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('import-row-0-link-base')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('import-row-0-no-figures-note')),
        findsOneWidget,
      );

      // Importing it as a new dance still works.
      await tester.tap(find.byKey(const ValueKey('import-commit-button')));
      await tester.pumpAndSettle();
      expect(await repos.dances.listAll(), hasLength(4));
      await expectFiguresKept(repos, 'impvar');
      await expectFiguresKept(repos, 'base');
    });

    testWidgets('is not offered a fuzzy match to replace', (tester) async {
      final repos = await collection();
      await _pump(tester, repos, payload: incoming('A-1 Reel'));
      await _toReview(tester);

      expect(
        find.byKey(const ValueKey('import-row-0-link-base')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('import-row-0-link-impvar')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('import-row-0-duplicate')),
        findsOneWidget,
      );
    });

    testWidgets('matching your dance exactly can be a variation, not '
        '"Same dance"', (tester) async {
      final repos = await collection();
      await _pumpForEdit(tester, repos, payload: incoming('Money Musk'));
      await _toReview(tester);

      expect(
        find.byKey(const ValueKey('import-row-0-link-musk')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('import-row-0-variation-musk')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('import-overwrite-warning')),
        findsNothing,
      );
      await expectFiguresKept(repos, 'musk');
    });
  });

  testWidgets('batch errors are surfaced without blocking the good record', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await _pump(
      tester,
      repos,
      payload: 'ignored',
      adapterFactory: () => _PartlyBrokenAdapter(),
    );
    await _toReview(tester);

    // One record read, one couldn't be read.
    expect(find.byKey(const ValueKey('import-batch-errors')), findsOneWidget);
    expect(find.byKey(const ValueKey('import-row-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('import-row-1')), findsNothing);
    expect(find.text('Will import: 1 dance (of 1)'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('import-commit-button')));
    await tester.pumpAndSettle();
    final all = await repos.dances.listAll();
    expect(all.map((d) => d.title), contains('Good One'));
  });

  testWidgets('undo reverts a committed import', (tester) async {
    final repos = openTestRepositories();
    await _pump(
      tester,
      repos,
      payload: _archivePayload([_dance('d1', 'Undo Me')]),
    );
    await _toReview(tester);
    await tester.tap(find.byKey(const ValueKey('import-commit-button')));
    await tester.pumpAndSettle();

    expect((await repos.dances.listAll()).length, 1);

    await tester.tap(find.byKey(const ValueKey('import-undo-button')));
    await tester.pumpAndSettle();

    expect((await repos.dances.listAll()).isEmpty, isTrue);
    expect(
      find.byKey(const ValueKey('import-undone-snackbar')),
      findsOneWidget,
    );
  });

  testWidgets('a payload with no dances shows an empty state', (tester) async {
    final repos = openTestRepositories();
    await _pump(tester, repos, payload: _archivePayload([]));
    await _toReview(tester);
    expect(find.text('No dances found'), findsOneWidget);
    expect(find.byKey(const ValueKey('import-commit-button')), findsNothing);
  });

  testWidgets('back on the no-dances message does not ask to discard', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await _pump(tester, repos, payload: _archivePayload([]));
    await _toReview(tester);
    expect(find.text('No dances found'), findsOneWidget);

    await tester.state<NavigatorState>(find.byType(Navigator)).maybePop();
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('import-leave-dialog')), findsNothing);
  });

  testWidgets('an undecodable payload shows an honest error', (tester) async {
    final repos = openTestRepositories();
    await _pump(tester, repos, payload: 'not json at all');
    await _toReview(tester);
    expect(find.text("Couldn't read the import"), findsOneWidget);
    final l10n = lookupAppLocalizations(const Locale('en'));
    // The reason is named; the stage-only "not found" is gone (IMP-01).
    expect(find.text(l10n.importRecordErrorDiscover), findsNothing);
    expect(
      find.text(l10n.importRecordErrorNotCompendiumArchive),
      findsOneWidget,
    );
    expect(find.textContaining("share file"), findsOneWidget);
    // A file source still offers to pick another file.
    expect(find.text(l10n.importReviewTryAnother), findsOneWidget);
  });

  group('the back-to-input label follows the input method (CS-05)', () {
    // The Compendium JSON source takes a file, a paste and a URL. The label
    // names what the user can actually redo: a paste or a URL has no file to
    // swap, so it reads "Try again"; only a picked file reads "Try another
    // file" (backupimport-5).
    Finder backLabel(String text) => find.descendant(
      of: find.byKey(const ValueKey('import-back-to-input')),
      matching: find.text(text),
    );

    testWidgets('pasted invalid text offers Try again', (tester) async {
      final repos = openTestRepositories();
      await _pump(tester, repos, payload: 'unused');
      await tester.enterText(
        find.byKey(const ValueKey('import-paste-field')),
        'hello',
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('import-continue')));
      await tester.pumpAndSettle();

      final l10n = lookupAppLocalizations(const Locale('en'));
      expect(find.text("Couldn't read the import"), findsOneWidget);
      expect(backLabel(l10n.commonTryAgain), findsOneWidget);
      expect(find.text(l10n.importReviewTryAnother), findsNothing);
    });

    testWidgets('an invalid URL body offers Try again', (tester) async {
      final repos = openTestRepositories();
      await _pump(
        tester,
        repos,
        payload: 'unused',
        fetcher: (url) async => 'hello',
      );
      await _fetch(tester, 'https://example.com/bad.json');
      await tester.tap(find.byKey(const ValueKey('import-continue')));
      await tester.pumpAndSettle();

      final l10n = lookupAppLocalizations(const Locale('en'));
      expect(find.text("Couldn't read the import"), findsOneWidget);
      expect(backLabel(l10n.commonTryAgain), findsOneWidget);
      expect(find.text(l10n.importReviewTryAnother), findsNothing);
    });

    testWidgets('a bad file after a paste still offers Try another file', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await _pump(tester, repos, payload: 'not json at all');
      await tester.enterText(
        find.byKey(const ValueKey('import-paste-field')),
        'hello',
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('import-continue')));
      await tester.pumpAndSettle();
      final l10n = lookupAppLocalizations(const Locale('en'));
      expect(backLabel(l10n.commonTryAgain), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('import-back-to-input')));
      await tester.pumpAndSettle();
      await _toReview(tester);

      expect(find.text("Couldn't read the import"), findsOneWidget);
      expect(backLabel(l10n.importReviewTryAnother), findsOneWidget);
      expect(find.text(l10n.commonTryAgain), findsNothing);
    });

    testWidgets('Clear after a file pick, then a paste, counts as a paste', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await _pump(tester, repos, payload: 'not json at all');
      await tester.tap(find.byKey(const ValueKey('import-choose-file')));
      await tester.pumpAndSettle();
      // A chosen file switches the box off until it is cleared (#3131).
      await tester.tap(find.byKey(const ValueKey('import-chosen-file-clear')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('import-paste-field')),
        'hello',
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('import-continue')));
      await tester.pumpAndSettle();

      final l10n = lookupAppLocalizations(const Locale('en'));
      expect(backLabel(l10n.commonTryAgain), findsOneWidget);
    });
  });

  group('figure-variation diff prompt (issue #686)', () {
    // A confident match (exact normalized title + an intersecting tokenized
    // author set — issue #685) whose figures genuinely differ (issue #686's
    // canonicalization-aware comparison) gets a richer "Variation?" block
    // instead of the plain link row: an inline diff plus a choice between
    // importing the incoming record as a distinct variation (with an
    // optional relatedDance link back) or treating it as the same dance.

    /// Encodes a self-contained archive whose only dance carries [authorName]
    /// via an embedded [Choreographer] — [GenericJsonAdapter] turns this into
    /// the draft's `authorNames`, matching a local dance's author by *name*
    /// regardless of either side's id (see `generic_json_adapter.dart`).
    String archivePayload(Dance dance, String authorName) => encodeArchive(
      CompendiumArchive(
        exportedAt: DateTime.utc(2026, 7, 15),
        dances: [dance],
        choreographers: [Choreographer(id: 'archive-author', name: authorName)],
      ),
    );

    testWidgets(
      'confident match with differing figures shows the Variation? block',
      (tester) async {
        final repos = openTestRepositories();
        // ignore: unused_result
        await repos.choreographers.upsert(
          Choreographer(id: 'local-author', name: 'Bob Smith'),
        );
        await repos.dances.create(
          Dance(
            id: 'local-1',
            title: 'Money Musk',
            authorIds: const ['local-author'],
            figures: [customFigure('Circle left once around')],
            createdAt: DateTime.utc(2026, 1, 1),
            updatedAt: DateTime.utc(2026, 1, 1),
          ),
        );

        await _pumpForEdit(
          tester,
          repos,
          payload: archivePayload(
            Dance(
              id: 'incoming-1',
              title: 'Money Musk',
              authorIds: const ['archive-author'],
              figures: [customFigure('Circle right once around')],
              createdAt: DateTime.utc(2026, 6, 1),
              updatedAt: DateTime.utc(2026, 6, 1),
            ),
            'Bob Smith',
          ),
        );
        await _toReview(tester);

        expect(
          find.byKey(const ValueKey('import-row-0-variation')),
          findsOneWidget,
        );
        expect(find.byType(FigureDiffView), findsOneWidget);
        expect(
          find.byKey(const ValueKey('import-row-0-variation-local-1')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('import-row-0-link-local-1')),
          findsOneWidget,
        );
        // The plain scored "… with this version (NN% match)" row is NOT offered for
        // a confident+differing candidate — it's replaced by the richer pair
        // above.
        expect(find.textContaining('with this version ('), findsNothing);
      },
    );

    testWidgets(
      'confident match with identical figures keeps the plain (#685) UI',
      (tester) async {
        final repos = openTestRepositories();
        // ignore: unused_result
        await repos.choreographers.upsert(
          Choreographer(id: 'local-author', name: 'Bob Smith'),
        );
        final sharedFigures = [customFigure('Circle left once around')];
        await repos.dances.create(
          Dance(
            id: 'local-1',
            title: 'Money Musk',
            authorIds: const ['local-author'],
            figures: sharedFigures,
            createdAt: DateTime.utc(2026, 1, 1),
            updatedAt: DateTime.utc(2026, 1, 1),
          ),
        );

        await _pumpForEdit(
          tester,
          repos,
          payload: archivePayload(
            Dance(
              id: 'incoming-1',
              title: 'Money Musk',
              authorIds: const ['archive-author'],
              figures: sharedFigures,
              createdAt: DateTime.utc(2026, 6, 1),
              updatedAt: DateTime.utc(2026, 6, 1),
            ),
            'Bob Smith',
          ),
        );
        await _toReview(tester);

        expect(
          find.byKey(const ValueKey('import-row-0-variation')),
          findsNothing,
        );
        expect(find.byType(FigureDiffView), findsNothing);
        // Falls through to the existing (#685) plain scored link row.
        expect(
          find.byKey(const ValueKey('import-row-0-link-local-1')),
          findsOneWidget,
        );
        expect(find.textContaining('with this version ('), findsOneWidget);
      },
    );

    testWidgets(
      'a contra figure the save would upgrade is not a difference from the '
      'stored twin (ADR-010 §4.6)',
      (tester) async {
        final repos = openTestRepositories();
        // ignore: unused_result
        await repos.choreographers.upsert(
          Choreographer(id: 'local-author', name: 'Bob Smith'),
        );
        final circle = Figure(
          move: 'circle',
          params: const {'direction': 'left', 'beats': 8},
        );
        Dance english(String id, DateTime at) => Dance(
          id: id,
          title: 'Money Musk',
          form: DanceForm.ecd,
          authorIds: [id == 'local-1' ? 'local-author' : 'archive-author'],
          figures: [circle],
          createdAt: at,
          updatedAt: at,
        );
        // Saved, so stored as its English twin.
        await repos.dances.create(english('local-1', DateTime.utc(2026, 1, 1)));
        final stored = await repos.dances.getById('local-1');
        expect(
          (stored!.figuresSource as DecodedFigures).figures.single.move,
          'ecd_circle',
        );

        await _pumpForEdit(
          tester,
          repos,
          payload: archivePayload(
            english('incoming-1', DateTime.utc(2026, 6, 1)),
            'Bob Smith',
          ),
        );
        await _toReview(tester);

        expect(
          find.byKey(const ValueKey('import-row-0-variation')),
          findsNothing,
        );
        expect(find.byType(FigureDiffView), findsNothing);
      },
    );

    testWidgets(
      'choosing "Import as a variation" imports a new dance and links back',
      (tester) async {
        final repos = openTestRepositories();
        // ignore: unused_result
        await repos.choreographers.upsert(
          Choreographer(id: 'local-author', name: 'Bob Smith'),
        );
        await repos.dances.create(
          Dance(
            id: 'local-1',
            title: 'Money Musk',
            authorIds: const ['local-author'],
            figures: [customFigure('Circle left once around')],
            createdAt: DateTime.utc(2026, 1, 1),
            updatedAt: DateTime.utc(2026, 1, 1),
          ),
        );

        await _pumpForEdit(
          tester,
          repos,
          payload: archivePayload(
            Dance(
              id: 'incoming-1',
              title: 'Money Musk',
              authorIds: const ['archive-author'],
              figures: [customFigure('Circle right once around')],
              createdAt: DateTime.utc(2026, 6, 1),
              updatedAt: DateTime.utc(2026, 6, 1),
            ),
            'Bob Smith',
          ),
        );
        await _toReview(tester);

        await tester.tap(
          find.byKey(const ValueKey('import-row-0-variation-local-1')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Will import: 1 dance (of 1)'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('import-commit-button')));
        await tester.pumpAndSettle();

        final all = await repos.dances.listAll();
        expect(all.length, 2);
        final imported = all.firstWhere((d) => d.id != 'local-1');
        expect(imported.title, 'Money Musk');
        expect(
          imported.links.any(
            (l) =>
                l.kind == LinkKind.relatedDance && l.targetDanceId == 'local-1',
          ),
          isTrue,
          reason: 'the new variation should link back to the original',
        );
        final original = all.firstWhere((d) => d.id == 'local-1');
        expect(
          original.links.any(
            (l) =>
                l.kind == LinkKind.relatedDance &&
                l.targetDanceId == imported.id,
          ),
          isTrue,
          reason: 'the original should gain a reciprocal relatedDance link',
        );
        expect(
          find.byKey(const ValueKey('import-summary-Variation')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'unchecking "link back" imports the variation without a relatedDance '
      'link',
      (tester) async {
        final repos = openTestRepositories();
        // ignore: unused_result
        await repos.choreographers.upsert(
          Choreographer(id: 'local-author', name: 'Bob Smith'),
        );
        await repos.dances.create(
          Dance(
            id: 'local-1',
            title: 'Money Musk',
            authorIds: const ['local-author'],
            figures: [customFigure('Circle left once around')],
            createdAt: DateTime.utc(2026, 1, 1),
            updatedAt: DateTime.utc(2026, 1, 1),
          ),
        );

        await _pumpForEdit(
          tester,
          repos,
          payload: archivePayload(
            Dance(
              id: 'incoming-1',
              title: 'Money Musk',
              authorIds: const ['archive-author'],
              figures: [customFigure('Circle right once around')],
              createdAt: DateTime.utc(2026, 6, 1),
              updatedAt: DateTime.utc(2026, 6, 1),
            ),
            'Bob Smith',
          ),
        );
        await _toReview(tester);

        await tester.tap(
          find.byKey(const ValueKey('import-row-0-variation-local-1')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('import-row-0-variation-linkback')),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('import-commit-button')));
        await tester.pumpAndSettle();

        final all = await repos.dances.listAll();
        final imported = all.firstWhere((d) => d.id != 'local-1');
        expect(imported.links, isEmpty);
        final original = all.firstWhere((d) => d.id == 'local-1');
        expect(original.links, isEmpty);
      },
    );

    testWidgets(
      'choosing "Same dance — replace" behaves like the existing link '
      'option',
      (tester) async {
        final repos = openTestRepositories();
        // ignore: unused_result
        await repos.choreographers.upsert(
          Choreographer(id: 'local-author', name: 'Bob Smith'),
        );
        await repos.dances.create(
          Dance(
            id: 'local-1',
            title: 'Money Musk',
            authorIds: const ['local-author'],
            figures: [customFigure('Circle left once around')],
            createdAt: DateTime.utc(2026, 1, 1),
            updatedAt: DateTime.utc(2026, 1, 1),
          ),
        );

        await _pumpForEdit(
          tester,
          repos,
          payload: archivePayload(
            Dance(
              id: 'incoming-1',
              title: 'Money Musk',
              authorIds: const ['archive-author'],
              figures: [customFigure('Circle right once around')],
              createdAt: DateTime.utc(2026, 6, 1),
              updatedAt: DateTime.utc(2026, 6, 1),
            ),
            'Bob Smith',
          ),
        );
        await _toReview(tester);

        await tester.tap(
          find.byKey(const ValueKey('import-row-0-link-local-1')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('import-overwrite-warning')),
          findsOneWidget,
        );
        expect(
          find.text('1 existing dance will be overwritten'),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const ValueKey('import-commit-button')));
        await tester.pumpAndSettle();

        final all = await repos.dances.listAll();
        expect(all.length, 1);
        expect(all.single.id, 'local-1');
        expect(
          find.byKey(const ValueKey('import-summary-Linked')),
          findsOneWidget,
        );
      },
    );
  });

  // F26 (#3119): several editions of one dance under the same title and
  // credit. The comparison, the replacement and the Undo all follow the
  // edition the caller chose, by its id, never the first one listed.
  group('several editions of one dance (#3119)', () {
    String archivePayload(Dance dance) => encodeArchive(
      CompendiumArchive(
        exportedAt: DateTime.utc(2026, 7, 15),
        dances: [dance],
        choreographers: [
          Choreographer(id: 'archive-author', name: 'Bob Smith'),
        ],
      ),
    );

    Future<void> seedEditions(
      CompendiumRepositories repos, {
      required List<Figure> first,
      required List<Figure> second,
    }) async {
      // ignore: unused_result
      await repos.choreographers.upsert(
        Choreographer(id: 'local-author', name: 'Bob Smith'),
      );
      for (final (id, figures) in [('ed-1', first), ('ed-2', second)]) {
        await repos.dances.create(
          Dance(
            id: id,
            title: 'Money Musk',
            authorIds: const ['local-author'],
            figures: figures,
            createdAt: DateTime.utc(2026, 1, 1),
            updatedAt: DateTime.utc(2026, 1, 1),
          ),
        );
      }
    }

    final incoming = Dance(
      id: 'incoming-1',
      title: 'Money Musk',
      authorIds: const ['archive-author'],
      figures: [customFigure('Incoming line')],
      createdAt: DateTime.utc(2026, 6, 1),
      updatedAt: DateTime.utc(2026, 6, 1),
    );

    List<String> diffLines(WidgetTester tester) => [
      for (final text in tester.widgetList<Text>(
        find.descendant(
          of: find.byType(FigureDiffView),
          matching: find.byType(Text),
        ),
      ))
        ?text.data,
    ];

    testWidgets('choosing the second edition compares, replaces and undoes '
        'the second, by id', (tester) async {
      final repos = openTestRepositories();
      await seedEditions(
        repos,
        first: [customFigure('First edition line')],
        second: [
          customFigure('Second edition line'),
          customFigure('Second edition coda'),
        ],
      );
      await _pumpForEdit(tester, repos, payload: archivePayload(incoming));
      await _toReview(tester);

      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      // Each option says what tells the editions apart.
      expect(
        find.textContaining(l10n.importReviewCandidateFigures(1)),
        findsWidgets,
      );
      expect(
        find.textContaining(l10n.importReviewCandidateFigures(2)),
        findsWidgets,
      );
      // Nothing chosen yet: no comparison is shown against either edition.
      expect(find.byType(FigureDiffView), findsNothing);
      expect(find.text(l10n.importReviewCompareChoose), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('import-row-0-link-ed-2')));
      await tester.pumpAndSettle();

      final lines = diffLines(tester);
      expect(lines, contains('Second edition line'));
      expect(lines, isNot(contains('First edition line')));
      // The comparison names which edition it is against.
      expect(
        tester
            .widget<Text>(
              find.byKey(const ValueKey('import-row-0-variation-target')),
            )
            .data,
        contains(l10n.importReviewCandidateFigures(2)),
      );
      expect(
        find.byKey(const ValueKey('import-overwrite-warning')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('import-commit-button')));
      await tester.pumpAndSettle();

      Future<List<String>> lineTexts(String id) async => [
        for (final f
            in ((await repos.dances.getById(id))!.figuresSource
                    as DecodedFigures)
                .figures)
          f.params['text']! as String,
      ];
      expect(await lineTexts('ed-2'), ['Incoming line']);
      expect(await lineTexts('ed-1'), ['First edition line']);
      expect((await repos.dances.listAll()).length, 2);

      await tester.tap(find.byKey(const ValueKey('import-undo-button')));
      await tester.pumpAndSettle();
      expect(await lineTexts('ed-2'), [
        'Second edition line',
        'Second edition coda',
      ]);
      expect(await lineTexts('ed-1'), ['First edition line']);
    });

    testWidgets('choosing the first edition compares against the first', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await seedEditions(
        repos,
        first: [customFigure('First edition line')],
        second: [
          customFigure('Second edition line'),
          customFigure('Second edition coda'),
        ],
      );
      await _pumpForEdit(tester, repos, payload: archivePayload(incoming));
      await _toReview(tester);

      await tester.tap(
        find.byKey(const ValueKey('import-row-0-variation-ed-1')),
      );
      await tester.pumpAndSettle();
      final lines = diffLines(tester);
      expect(lines, contains('First edition line'));
      expect(lines, isNot(contains('Second edition line')));
    });

    testWidgets('editions that cannot be told apart are never replaced', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await seedEditions(
        repos,
        first: [customFigure('Same line')],
        second: [customFigure('Same line')],
      );
      await _pumpForEdit(tester, repos, payload: archivePayload(incoming));
      await _toReview(tester);

      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      expect(
        find.text(l10n.importReviewCandidatesIndistinguishable),
        findsOneWidget,
      );
      for (final id in ['ed-1', 'ed-2']) {
        expect(find.byKey(ValueKey('import-row-0-link-$id')), findsNothing);
        expect(
          find.byKey(ValueKey('import-row-0-variation-$id')),
          findsNothing,
        );
      }
      expect(
        find.byKey(const ValueKey('import-row-0-duplicate')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('import-row-0-skip')), findsOneWidget);
    });

    // #3119: the options' details, the comparison and a note wrap, never
    // clip, at 2× text on a 360 dp screen, with the bundled fonts.
    testWidgets('wraps at 2x text on a 360 dp screen', (tester) async {
      await loadBundledFonts(tester);
      final repos = openTestRepositories();
      await seedEditions(
        repos,
        first: [customFigure('First edition line')],
        second: [
          customFigure('Second edition line'),
          customFigure('Second edition coda'),
        ],
      );
      await setScreenSize(tester, const Size(360, 6000));
      final notifier = ValueNotifier<Dialect>(Dialect.larksRobins);
      addTearDown(notifier.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: RepositoriesScope(
              repositories: repos,
              child: ActiveDialectScope(notifier: notifier, child: child!),
            ),
          ),
          home: ImportReviewScreen(
            sources: [
              ImportSource(
                kind: ImportSourceKind.genericJson,
                adapterFactory: GenericJsonAdapter.new,
              ),
            ],
            picker: () async => archivePayload(
              incoming.copyWith(
                figures: [
                  customFigure(
                    'Incoming line',
                  ).copyWith(note: 'A note that runs long enough to wrap'),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _toReview(tester);
      await tester.tap(find.byKey(const ValueKey('import-row-0-link-ed-2')));
      await tester.pumpAndSettle();
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      final toggle = find.widgetWithText(
        TextButton,
        l10n.importReviewVariationShowNote,
      );
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(
        find.text(
          '${l10n.importReviewMetadataAuthor('Bob Smith')} · '
          '${l10n.importReviewCandidateFigures(2)}',
        ),
        // Its two options, and the comparison's heading.
        findsNWidgets(3),
      );
      expect(
        find.text(
          l10n.importReviewVariationNote(
            'A note that runs long enough to wrap',
          ),
        ),
        findsOneWidget,
      );
      expect(
        tester
            .getSize(
              find.widgetWithText(
                TextButton,
                l10n.importReviewVariationHideNote,
              ),
            )
            .height,
        greaterThanOrEqualTo(48),
      );
    });

    testWidgets('one confident edition still shows its comparison at once', (
      tester,
    ) async {
      final repos = openTestRepositories();
      // ignore: unused_result
      await repos.choreographers.upsert(
        Choreographer(id: 'local-author', name: 'Bob Smith'),
      );
      await repos.dances.create(
        Dance(
          id: 'ed-1',
          title: 'Money Musk',
          authorIds: const ['local-author'],
          figures: [customFigure('First edition line')],
          createdAt: DateTime.utc(2026, 1, 1),
          updatedAt: DateTime.utc(2026, 1, 1),
        ),
      );
      await _pumpForEdit(tester, repos, payload: archivePayload(incoming));
      await _toReview(tester);

      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      expect(find.byType(FigureDiffView), findsOneWidget);
      expect(find.text(l10n.importReviewCompareChoose), findsNothing);
      // A title no other option shares needs no details.
      expect(
        find.textContaining(l10n.importReviewCandidateFigures(1)),
        findsNothing,
      );
    });

    testWidgets('titles differing only in spacing are told apart, and Edit '
        'names the edition it overwrites', (tester) async {
      final repos = openTestRepositories();
      // ignore: unused_result
      await repos.choreographers.upsert(
        Choreographer(id: 'local-author', name: 'Bob Smith'),
      );
      for (final (id, title, figures) in [
        ('ed-1', 'Money Musk', [customFigure('First edition line')]),
        (
          'ed-2',
          ' Money  Musk ',
          [customFigure('Second edition line'), customFigure('Second coda')],
        ),
      ]) {
        await repos.dances.create(
          Dance(
            id: id,
            title: title,
            authorIds: const ['local-author'],
            figures: figures,
            createdAt: DateTime.utc(2026, 1, 1),
            updatedAt: DateTime.utc(2026, 1, 1),
          ),
        );
      }
      await _pumpForEdit(tester, repos, payload: archivePayload(incoming));
      await _toReview(tester);

      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      expect(
        find.textContaining(l10n.importReviewCandidateFigures(2)),
        findsWidgets,
      );
      await tester.tap(find.byKey(const ValueKey('import-row-0-link-ed-2')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('import-row-0-edit')));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('import-edit-overwrite-confirm')),
          matching: find.textContaining(l10n.importReviewCandidateFigures(2)),
        ),
        findsOneWidget,
      );
    });

    testWidgets('a figureless row loses no option to identical figureless '
        'editions, so says nothing about them', (tester) async {
      final repos = openTestRepositories();
      await seedEditions(repos, first: const [], second: const []);
      final figureless = Dance(
        id: 'incoming-1',
        title: 'Money Musk',
        authorIds: const ['archive-author'],
        createdAt: DateTime.utc(2026, 6, 1),
        updatedAt: DateTime.utc(2026, 6, 1),
      );
      await _pumpForEdit(tester, repos, payload: archivePayload(figureless));
      await _toReview(tester);

      expect(
        find.byKey(const ValueKey('import-row-0-targets-withheld')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('import-row-0-no-figures-note')),
        findsOneWidget,
      );
    });

    testWidgets('choosing an identical edition shows no other comparison', (
      tester,
    ) async {
      final repos = openTestRepositories();
      // ed-1 differs from the incoming dance; ed-2 has its figures exactly.
      await seedEditions(
        repos,
        first: [
          customFigure('First edition line'),
          customFigure('First edition coda'),
        ],
        second: [customFigure('Incoming line')],
      );
      await _pumpForEdit(tester, repos, payload: archivePayload(incoming));
      await _toReview(tester);

      // The one differing edition is compared at once, as before.
      expect(diffLines(tester), contains('First edition line'));

      await tester.tap(find.byKey(const ValueKey('import-row-0-link-ed-2')));
      await tester.pumpAndSettle();
      // ed-2 is chosen: ed-1's comparison would read as ed-2's.
      expect(find.byType(FigureDiffView), findsNothing);
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      expect(find.text(l10n.importReviewCompareChoose), findsNothing);
    });

    testWidgets('a possible title match that cannot be told apart is not '
        'offered', (tester) async {
      final repos = openTestRepositories();
      // ignore: unused_result
      await repos.choreographers.upsert(
        Choreographer(id: 'weiler', name: 'Chris Weiler'),
      );
      for (final id in ['base-1', 'base-2']) {
        await repos.dances.create(
          _dance(id, 'A1 Reel').copyWith(authorIds: const ['weiler']),
        );
      }
      final payload = encodeArchive(
        CompendiumArchive(
          exportedAt: DateTime.utc(2026, 7, 15),
          choreographers: [Choreographer(id: 'cw', name: 'Chris Weiler')],
          dances: [
            _dance(
              'incoming',
              'A-1 Reel {variant}',
              figures: [customFigure('Circle right once around')],
            ).copyWith(authorIds: const ['cw']),
          ],
        ),
      );
      await _pump(tester, repos, payload: payload);
      await _toReview(tester);

      for (final id in ['base-1', 'base-2']) {
        expect(find.byKey(ValueKey('import-row-0-link-$id')), findsNothing);
      }
      expect(
        find.byKey(const ValueKey('import-row-0-targets-withheld')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('import-row-0-create')), findsOneWidget);
    });
  });

  // F28 (#3119): a title wholly in a script the duplicate check cannot
  // compare is labelled and swept by "Skip all possible matches".
  group('a title the duplicate check cannot read (#3119)', () {
    testWidgets('is labelled and skipped by Skip all possible matches', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await _pump(
        tester,
        repos,
        payload: _archivePayload([_dance('j', '六甲おろし'), _dance('a', 'Alpha')]),
      );
      await _toReview(tester);

      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      Finder rowTitled(String title) => find.ancestor(
        of: find.text(title),
        matching: find.byWidgetPredicate(
          (w) =>
              w.key is ValueKey<String> &&
              RegExp(
                r'^import-row-\d+$',
              ).hasMatch((w.key! as ValueKey<String>).value),
        ),
      );
      expect(
        find.descendant(
          of: rowTitled('六甲おろし'),
          matching: find.text(l10n.importReviewUncheckedTitle),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: rowTitled('Alpha'),
          matching: find.text(l10n.importReviewUncheckedTitle),
        ),
        findsNothing,
      );
      // Still offered as new by default (#1443: such titles never match).
      expect(find.text('Will import: 2 dances (of 2)'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey('import-bulk-skip-ambiguous')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Will import: 1 dance (of 2)'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('import-commit-button')));
      await tester.pumpAndSettle();
      expect((await repos.dances.listAll()).map((d) => d.title), ['Alpha']);
    });

    testWidgets('a punctuation-only or Latin title is not labelled', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await _pump(
        tester,
        repos,
        payload: _archivePayload([_dance('p', '???'), _dance('a', 'Alpha')]),
      );
      await _toReview(tester);
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      expect(find.text(l10n.importReviewUncheckedTitle), findsNothing);
      expect(
        find.byKey(const ValueKey('import-bulk-skip-ambiguous')),
        findsNothing,
      );
    });
  });

  group('end-to-end through the real pipeline', () {
    test('GenericJsonAdapter + ImportPipeline lands multiple dances', () async {
      final repos = openTestRepositories();
      final payload = _archivePayload([
        _dance('a', 'Alpha'),
        _dance('b', 'Beta'),
      ]);

      final pipeline = ImportPipeline(repos.dances, repos.choreographers);
      final batch = await pipeline.plan(
        GenericJsonAdapter(),
        ImportRequest(payload: payload),
      );
      expect(batch.plannedCount, 2);
      expect(batch.hasErrors, isFalse);

      final session = await pipeline.commit(
        batch,
        now: DateTime.utc(2026, 7, 15),
        newId: uuidV4,
      );
      expect(session.committedCount, 2);
      final titles = (await repos.dances.listAll()).map((d) => d.title).toSet();
      expect(titles, containsAll(['Alpha', 'Beta']));
    });
  });

  group('Import from URL', () {
    testWidgets('a fetched archive drives the review queue and commits', (
      tester,
    ) async {
      final repos = openTestRepositories();
      final payload = _archivePayload([_dance('u1', 'Fetched Reel')]);
      await _pump(
        tester,
        repos,
        payload: 'unused',
        fetcher: (url) async => payload,
      );

      await _fetch(tester, 'https://example.com/archive.json');
      // The fetched body populates the payload field.
      expect(find.text(payload), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('import-continue')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('import-row-0')), findsOneWidget);
      expect(find.text('Fetched Reel'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('import-commit-button')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('import-result-dialog')),
        findsOneWidget,
      );
      final all = await repos.dances.listAll();
      expect(all.map((d) => d.title), contains('Fetched Reel'));
    });

    testWidgets('the fetched URL is carried onto ImportRequest.uri', (
      tester,
    ) async {
      final repos = openTestRepositories();
      final adapter = _CapturingAdapter();
      await _pump(
        tester,
        repos,
        payload: 'unused',
        adapterFactory: () => adapter,
        fetcher: (url) async => 'body',
      );

      await _fetch(tester, 'https://example.com/archive.json');
      await tester.tap(find.byKey(const ValueKey('import-continue')));
      await tester.pumpAndSettle();

      expect(adapter.lastRequest?.uri, 'https://example.com/archive.json');
      expect(adapter.lastRequest?.payload, 'body');
    });

    testWidgets('a fetch failure shows the error and does not crash', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await _pump(
        tester,
        repos,
        payload: 'unused',
        fetcher: (url) async => throw const UrlFetchException(
          UrlFetchFailureReason.httpStatus,
          statusCode: 404,
        ),
      );

      await _fetch(tester, 'https://example.com/missing.json');

      expect(find.byKey(const ValueKey('import-url-error')), findsOneWidget);
      // A 404 on a generic URL no longer shows the raw status (IMP-06).
      expect(
        find.text(
          'Nothing was found at that address. Check the URL, then try again.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('HTTP'), findsNothing);
      // Still on the input phase; nothing crashed and no review list appeared.
      expect(find.byKey(const ValueKey('import-review-list')), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('an empty-body failure surfaces its message', (tester) async {
      final repos = openTestRepositories();
      await _pump(
        tester,
        repos,
        payload: 'unused',
        fetcher: (url) async =>
            throw const UrlFetchException(UrlFetchFailureReason.emptyResponse),
      );

      await _fetch(tester, 'https://example.com/empty.json');

      expect(find.byKey(const ValueKey('import-url-error')), findsOneWidget);
      expect(
        find.text(
          'The URL returned an empty response. Check that the link points to the data you want to import, then try again.',
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('a non-UrlFetchException is still surfaced without crashing', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await _pump(
        tester,
        repos,
        payload: 'unused',
        fetcher: (url) async => throw StateError('boom'),
      );

      await _fetch(tester, 'https://example.com/x.json');

      expect(find.byKey(const ValueKey('import-url-error')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group("Caller's Box routing", () {
    // Minimal real-shaped TCB per-dance JSON (id=1, "The Nice Combination").
    const tcbJson =
        '{"ID":1,"Name":"The Nice Combination","Permission":"full"}';

    List<ImportSource> sourcesFor() => [
      ImportSource(
        kind: ImportSourceKind.genericJson,
        adapterFactory: GenericJsonAdapter.new,
      ),
      ImportSource(
        kind: ImportSourceKind.callersBox,
        adapterFactory: CallersBoxAdapter.new,
        urlBuilder: buildCallersBoxJsonUrl,
      ),
    ];

    Future<void> selectCallersBox(WidgetTester tester) async {
      await tester.tap(find.byKey(const ValueKey('import-source-select')));
      await tester.pumpAndSettle();
      await tester.tap(find.text("The Caller's Box").last);
      await tester.pumpAndSettle();
    }

    // IMP-06: the generic fetcher only reports httpStatus / unreachable; the
    // screen attributes them to the selected source so an id gets id wording.
    Future<void> failFetchWith(
      WidgetTester tester,
      UrlFetchException error,
    ) async {
      final repos = openTestRepositories();
      await _pump(
        tester,
        repos,
        payload: 'unused',
        sources: sourcesFor(),
        fetcher: (url) async => throw error,
      );
      await selectCallersBox(tester);
      await _fetch(tester, '999999');
    }

    Text inlineError(WidgetTester tester) => tester.widget<Text>(
      find.descendant(
        of: find.byKey(const ValueKey('import-url-error')),
        matching: find.byType(Text),
      ),
    );

    testWidgets('a 404 for an id says there is no dance with that id, not '
        'HTTP 404', (tester) async {
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      await failFetchWith(
        tester,
        const UrlFetchException(
          UrlFetchFailureReason.httpStatus,
          statusCode: 404,
        ),
      );

      final message = inlineError(tester).data!;
      expect(message, l10n.importErrorCallersBoxHttpNotFound);
      expect(message, isNot(contains('HTTP')));
      expect(message, isNot(contains('404')));
    });

    testWidgets('a 429 for an id says it is busy, not HTTP 429', (
      tester,
    ) async {
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      await failFetchWith(
        tester,
        const UrlFetchException(
          UrlFetchFailureReason.httpStatus,
          statusCode: 429,
        ),
      );

      final message = inlineError(tester).data!;
      expect(message, l10n.importErrorCallersBoxHttpBusy);
      expect(message, isNot(contains('HTTP')));
    });

    testWidgets('offline for an id names The Caller\'s Box, not "the URL"', (
      tester,
    ) async {
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      await failFetchWith(
        tester,
        const UrlFetchException(UrlFetchFailureReason.unreachable),
      );

      final message = inlineError(tester).data!;
      expect(message, l10n.importErrorCallersBoxUnreachable);
      expect(message, isNot(contains('Check the URL')));
    });

    testWidgets('a transport error that is not a UrlFetchException is also '
        'worded for the selected source', (tester) async {
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      final repos = openTestRepositories();
      await _pump(
        tester,
        repos,
        payload: 'unused',
        sources: sourcesFor(),
        fetcher: (url) async => throw StateError('socket'),
      );
      await selectCallersBox(tester);
      await _fetch(tester, '999999');

      expect(inlineError(tester).data, l10n.importErrorCallersBoxUnreachable);
    });

    testWidgets('a bare id is resolved to the &format=JSON endpoint and '
        'parsed by CallersBoxAdapter', (tester) async {
      final repos = openTestRepositories();
      String? fetchedUrl;
      await _pump(
        tester,
        repos,
        payload: 'unused',
        sources: sourcesFor(),
        fetcher: (url) async {
          fetchedUrl = url;
          return tcbJson;
        },
      );

      await selectCallersBox(tester);
      await _fetch(tester, '1');

      // The bare id became the canonical TCB JSON endpoint.
      expect(
        fetchedUrl,
        'https://www.ibiblio.org/contradance/thecallersbox/dance.php?id=1&format=JSON',
      );

      await tester.tap(find.byKey(const ValueKey('import-continue')));
      await tester.pumpAndSettle();

      // The dance was parsed by CallersBoxAdapter and reached the review queue.
      expect(find.byKey(const ValueKey('import-row-0')), findsOneWidget);
      expect(find.text('The Nice Combination'), findsOneWidget);
    });

    testWidgets('a pasted dance URL gains format=JSON and is fetched', (
      tester,
    ) async {
      final repos = openTestRepositories();
      String? fetchedUrl;
      await _pump(
        tester,
        repos,
        payload: 'unused',
        sources: sourcesFor(),
        fetcher: (url) async {
          fetchedUrl = url;
          return tcbJson;
        },
      );

      await selectCallersBox(tester);
      await _fetch(
        tester,
        'https://www.ibiblio.org/contradance/thecallersbox/dance.php?id=1',
      );

      expect(fetchedUrl, contains('id=1'));
      expect(fetchedUrl, contains('format=JSON'));
    });

    testWidgets('a bad Caller\'s Box input shows an inline error, no fetch', (
      tester,
    ) async {
      final repos = openTestRepositories();
      var fetchCalls = 0;
      await _pump(
        tester,
        repos,
        payload: 'unused',
        sources: sourcesFor(),
        fetcher: (url) async {
          fetchCalls++;
          return tcbJson;
        },
      );

      await selectCallersBox(tester);
      // A URL with no dance id can't be turned into an endpoint.
      await _fetch(
        tester,
        'https://www.ibiblio.org/contradance/thecallersbox/dances.php',
      );

      expect(find.byKey(const ValueKey('import-url-error')), findsOneWidget);
      expect(fetchCalls, 0);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'a URL from a non-allowlisted host shows an inline error naming the '
      'supported hosts, and is never fetched (#621)',
      (tester) async {
        final repos = openTestRepositories();
        var fetchCalls = 0;
        await _pump(
          tester,
          repos,
          payload: 'unused',
          sources: sourcesFor(),
          fetcher: (url) async {
            fetchCalls++;
            return tcbJson;
          },
        );

        await selectCallersBox(tester);
        // A lookalike host must be rejected before any URL is built/fetched.
        await _fetch(
          tester,
          'https://ibiblio.org.evil.com/contradance/thecallersbox/dance.php?id=1',
        );

        expect(find.byKey(const ValueKey('import-url-error')), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('import-url-error')),
            matching: find.textContaining('ibiblio.org'),
          ),
          findsOneWidget,
        );
        // #766 removed thecallersbox.com from the allowlist, so the message
        // must no longer offer it as somewhere the user could paste from.
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('import-url-error')),
            matching: find.textContaining('thecallersbox.com'),
          ),
          findsNothing,
        );
        expect(fetchCalls, 0);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('switching source clears stale URL provenance', (tester) async {
      final repos = openTestRepositories();
      final adapter = _CapturingAdapter();
      // A generic-JSON source using a provenance-capturing adapter, plus the
      // Caller's Box source. Fetch under Caller's Box, then switch back to
      // generic and plan: the previous fetch URL must NOT be reattached.
      await _pump(
        tester,
        repos,
        payload: 'unused',
        sources: [
          ImportSource(
            kind: ImportSourceKind.genericJson,
            adapterFactory: () => adapter,
          ),
          ImportSource(
            kind: ImportSourceKind.callersBox,
            adapterFactory: CallersBoxAdapter.new,
            urlBuilder: buildCallersBoxJsonUrl,
          ),
        ],
        fetcher: (url) async => 'body',
      );

      await selectCallersBox(tester);
      await _fetch(tester, '1');

      // Switch back to the generic JSON source.
      await tester.tap(find.byKey(const ValueKey('import-source-select')));
      await tester.pumpAndSettle();
      await tester.tap(find.text("a Caller's Compendium JSON file").last);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('import-continue')));
      await tester.pumpAndSettle();

      // Provenance was dropped on the switch, so it plans as a paste.
      expect(adapter.lastRequest?.uri, isNull);
    });
  });

  group('ContraDB routing', () {
    // Minimal real-shaped ContraDB dance page (id=1, "The Rendezvous").
    const contraDbPage =
        '<!DOCTYPE html><html><body class="dances-show-body">'
        '<h1 class="dance-show-title">The Rendezvous</h1>'
        '<p class="dance-show-choreographer">by: '
        '<strong><a href="/choreographers/4">Adina Gordon</a></strong></p>'
        '<p class="dance-show-formation">formation: improper </p>'
        '<table class="contra-table-nonfluid">'
        '<tr><td>A1</td><td class=dance-show-beats>16</td>'
        '<td><div class="show-figure">neighbors balance &amp; swing</div></td>'
        '</tr></table></body></html>';

    List<ImportSource> sourcesFor() => [
      ImportSource(
        kind: ImportSourceKind.genericJson,
        adapterFactory: GenericJsonAdapter.new,
      ),
      ImportSource(
        kind: ImportSourceKind.contraDb,
        adapterFactory: ContraDbHtmlAdapter.new,
        urlBuilder: buildContraDbUrl,
      ),
    ];

    Future<void> selectContraDb(WidgetTester tester) async {
      await tester.tap(find.byKey(const ValueKey('import-source-select')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('ContraDB').last);
      await tester.pumpAndSettle();
    }

    testWidgets('a bare id resolves to the dance page and is scraped by '
        'ContraDbHtmlAdapter', (tester) async {
      final repos = openTestRepositories();
      String? fetchedUrl;
      await _pump(
        tester,
        repos,
        payload: 'unused',
        sources: sourcesFor(),
        fetcher: (url) async {
          fetchedUrl = url;
          return contraDbPage;
        },
      );

      await selectContraDb(tester);
      await _fetch(tester, '1');

      // The bare id became the canonical ContraDB dance page URL.
      expect(fetchedUrl, 'https://contradb.com/dances/1');

      await tester.tap(find.byKey(const ValueKey('import-continue')));
      await tester.pumpAndSettle();

      // The dance was parsed by ContraDbHtmlAdapter and reached the queue.
      expect(find.byKey(const ValueKey('import-row-0')), findsOneWidget);
      expect(find.text('The Rendezvous'), findsOneWidget);
    });

    testWidgets('a bad ContraDB input shows an inline error, no fetch', (
      tester,
    ) async {
      final repos = openTestRepositories();
      var fetchCalls = 0;
      await _pump(
        tester,
        repos,
        payload: 'unused',
        sources: sourcesFor(),
        fetcher: (url) async {
          fetchCalls++;
          return contraDbPage;
        },
      );

      await selectContraDb(tester);
      // A URL with no dance id can't be turned into a dance page URL.
      await _fetch(tester, 'https://contradb.com/dances');

      expect(find.byKey(const ValueKey('import-url-error')), findsOneWidget);
      expect(fetchCalls, 0);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'a URL from a non-allowlisted host shows an inline error naming the '
      'supported host, and is never fetched (#667/#621)',
      (tester) async {
        final repos = openTestRepositories();
        var fetchCalls = 0;
        await _pump(
          tester,
          repos,
          payload: 'unused',
          sources: sourcesFor(),
          fetcher: (url) async {
            fetchCalls++;
            return contraDbPage;
          },
        );

        await selectContraDb(tester);
        // A lookalike host must be rejected before any URL is built/fetched.
        await _fetch(tester, 'https://contradb.com.evil.com/dances/1');

        expect(find.byKey(const ValueKey('import-url-error')), findsOneWidget);
        // Assert BOTH allowlisted hosts, not just one. `textContaining` on the
        // bare host alone would keep passing while the message named only one
        // of the two — the message's whole job here is to tell the user every
        // host that works (#783).
        for (final host in ['contradb.com', 'www.contradb.com']) {
          expect(
            find.descendant(
              of: find.byKey(const ValueKey('import-url-error')),
              matching: find.textContaining(host),
            ),
            findsOneWidget,
            reason: 'the error should name $host as a supported host',
          );
        }
        expect(fetchCalls, 0);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('URL source auto-detection', () {
    const tcbJson =
        '{"ID":1,"Name":"The Nice Combination","Permission":"full"}';

    /// The real source list with its preselection moved to the generic-JSON
    /// source. Every adapter, urlBuilder, and matchesUrl is the production one —
    /// only which source the screen *opens* on changes, so a URL auto-flip to
    /// The Caller's Box stays observable now that #823 made The Caller's Box the
    /// default. Done through [ImportSource.preselected] rather than a tap
    /// because a manual pick deliberately disables auto-detection.
    List<ImportSource> sourcesOpeningOnGenericJson() => [
      for (final s in defaultImportSources())
        ImportSource(
          kind: s.kind,
          adapterFactory: s.adapterFactory,
          urlBuilder: s.urlBuilder,
          matchesUrl: s.matchesUrl,
          bytePicker: s.bytePicker,
          pastedTextOnly: s.pastedTextOnly,
          preselected: s.kind == ImportSourceKind.genericJson,
        ),
    ];

    ImportSource selectedSource(WidgetTester tester) => tester
        .widget<AppDropdownField<ImportSource>>(
          find.byKey(const ValueKey('import-source-select')),
        )
        .initialValue!;

    Future<void> typeUrl(WidgetTester tester, String url) async {
      await tester.enterText(
        find.byKey(const ValueKey('import-url-field')),
        url,
      );
      await tester.pumpAndSettle();
    }

    testWidgets('a Caller\'s Box URL flips the selector to The Caller\'s Box '
        'and routes through CallersBoxAdapter', (tester) async {
      final repos = openTestRepositories();
      String? fetchedUrl;
      // #823 made The Caller's Box the source the screen opens on, which would
      // make a flip *to* Caller's Box unobservable. Open on the generic-JSON
      // source instead — but via the preselection, not a manual pick, because a
      // deliberate pick deliberately disables auto-detection.
      await _pump(
        tester,
        repos,
        payload: 'unused',
        sources: sourcesOpeningOnGenericJson(),
        fetcher: (url) async {
          fetchedUrl = url;
          return tcbJson;
        },
      );

      expect(selectedSource(tester).kind, ImportSourceKind.genericJson);
      await typeUrl(
        tester,
        'https://www.ibiblio.org/contradance/thecallersbox/dance.php?id=1',
      );
      // The selector auto-flipped to Caller's Box without the user touching it.
      expect(selectedSource(tester).kind, ImportSourceKind.callersBox);

      await tester.tap(find.byKey(const ValueKey('import-fetch-url')));
      await tester.pumpAndSettle();
      expect(fetchedUrl, contains('format=JSON'));

      await tester.tap(find.byKey(const ValueKey('import-continue')));
      await tester.pumpAndSettle();
      // Parsed by CallersBoxAdapter (the auto-detected source).
      expect(find.text('The Nice Combination'), findsOneWidget);
    });

    testWidgets('the screen opens on The Caller\'s Box, not the first source '
        '(#823)', (tester) async {
      final repos = openTestRepositories();
      await _pump(
        tester,
        repos,
        payload: 'unused',
        sources: defaultImportSources(),
        fetcher: (url) async => 'unused',
      );

      // Before #823 this was the generic-JSON source, purely because it was
      // first. Order and default are now separate concerns, so the title list
      // leads the dropdown while The Caller's Box is what the screen opens on.
      expect(selectedSource(tester).kind, ImportSourceKind.callersBox);
      expect(
        defaultImportSources().first.kind,
        ImportSourceKind.titleList,
        reason: 'the default must not simply be sources.first again',
      );
    });

    testWidgets('a ContraDB URL flips the selector to ContraDB', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await _pump(
        tester,
        repos,
        payload: 'unused',
        sources: defaultImportSources(),
        fetcher: (url) async => 'unused',
      );

      await typeUrl(tester, 'https://contradb.com/dances/42');
      expect(selectedSource(tester).kind, ImportSourceKind.contraDb);
    });

    testWidgets('a manual source choice is respected (no auto-flip after)', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await _pump(
        tester,
        repos,
        payload: 'unused',
        sources: defaultImportSources(),
        fetcher: (url) async => 'unused',
      );

      // User explicitly picks ContraDB…
      await tester.tap(find.byKey(const ValueKey('import-source-select')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('ContraDB').last);
      await tester.pumpAndSettle();
      expect(selectedSource(tester).kind, ImportSourceKind.contraDb);

      // …then pastes a Caller's Box URL: the manual choice wins, no auto-flip.
      await typeUrl(
        tester,
        'https://www.ibiblio.org/contradance/thecallersbox/dance.php?id=1',
      );
      expect(selectedSource(tester).kind, ImportSourceKind.contraDb);
    });
  });

  group("Caller's Companion .USR import", () {
    // A minimal but structurally real CC `.USR` byte image: two dances
    // (external ids 4/7 → "Simplicity Swing", "Petronella"), one set whose
    // date and Location become the program title ("2020/03/14 - Grange Hall",
    // #1976), and a SetItem referencing an absent dance (99) so a program note
    // is produced.
    // [secondSet] adds a later set ("Second Hall", using dance 4), as a fresher
    // export of the same library would.
    // [dances] false leaves the `Dance` table empty: a file with sets alone.
    Uint8List ccUsrBytes({
      bool thirdDance = false,
      bool secondSet = false,
      bool dances = true,
      String? userField,
      List<(String, String)> related = const [],
    }) => buildFmp12Fixture([
      FmpFixtureTable(
        index: 1,
        name: 'Dance',
        columnNames: ['zk_Dance_ID', 'Name', 'Author1', 'UserDefined_1'],
        rows: [
          if (dances)
            MapEntry(10, {
              1: '4',
              2: 'Simplicity Swing',
              3: 'Becky Hill',
              4: ?userField,
            }),
          if (dances) MapEntry(11, {1: '7', 2: 'Petronella', 3: 'Trad'}),
          if (thirdDance) MapEntry(12, {1: '9', 2: 'Chorus Jig', 3: 'Trad'}),
        ],
      ),
      FmpFixtureTable(
        index: 2,
        name: 'Set',
        columnNames: [
          'zk_Set_ID',
          'Date',
          'Location',
          'Band',
          'Caller',
          'Notes',
        ],
        rows: [
          MapEntry(20, {
            1: '1',
            2: '3/14/2020',
            3: 'Grange Hall',
            4: 'The Band',
            5: 'Jane',
            6: 'a good night',
          }),
          if (secondSet)
            MapEntry(21, {
              1: '2',
              2: '3/21/2020',
              3: 'Second Hall',
              4: 'The Band',
              5: 'Jane',
            }),
        ],
      ),
      FmpFixtureTable(
        index: 3,
        name: 'SetItem',
        columnNames: [
          'zk_Set_ID',
          'zk_SetItem_ID',
          'zk_Dance_ID',
          'Order',
          'Time',
          'Break',
        ],
        rows: [
          MapEntry(30, {1: '1', 2: '101', 3: '4', 4: '1', 5: '8'}),
          MapEntry(31, {1: '1', 2: '102', 3: '7', 4: '2'}),
          MapEntry(32, {1: '1', 2: '103', 4: '3', 6: 'Waltz break'}),
          MapEntry(33, {1: '1', 2: '104', 3: '99', 4: '4'}),
          if (secondSet) MapEntry(34, {1: '2', 2: '201', 3: '4', 4: '1'}),
        ],
      ),
      if (related.isNotEmpty)
        FmpFixtureTable(
          index: 4,
          name: 'Dance_Related',
          columnNames: ['zk_Dance1_ID', 'zk_Dance2_ID'],
          rows: [
            for (var i = 0; i < related.length; i++)
              MapEntry(40 + i, {1: related[i].$1, 2: related[i].$2}),
          ],
        ),
    ]);

    List<ImportSource> sourcesFor(ImportBytePicker picker) => [
      ImportSource(
        kind: ImportSourceKind.genericJson,
        adapterFactory: GenericJsonAdapter.new,
      ),
      ImportSource(
        kind: ImportSourceKind.callersCompanionUsr,
        adapterFactory: CallersCompanionUsrAdapter.new,
        bytePicker: picker,
      ),
    ];

    Future<void> selectUsr(WidgetTester tester) async {
      await tester.tap(find.byKey(const ValueKey('import-source-select')));
      await tester.pumpAndSettle();
      await tester.tap(find.text("a Caller's Companion .USR file").last);
      await tester.pumpAndSettle();
    }

    Future<void> chooseAndReview(WidgetTester tester) async {
      await tester.tap(find.byKey(const ValueKey('import-choose-usr-file')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('import-continue')));
      await tester.pumpAndSettle();
      await answerUsrEnglishQuestion(tester);
    }

    // A dance carrying a CC user field could not be committed on its own, and
    // the sets a later Import built recorded an Edit-committed dance as "not
    // imported".
    testWidgets('Edit commits a dance with a user field, and the later Import '
        'puts it in its set', (tester) async {
      final repos = openTestRepositories();
      final bytes = ccUsrBytes(userField: 'Needs card');
      await _pumpForEdit(
        tester,
        repos,
        payload: 'unused',
        sources: sourcesFor(() async => bytes),
        bytePicker: () async => bytes,
      );
      await selectUsr(tester);
      await chooseAndReview(tester);

      await tester.tap(find.byKey(const ValueKey('import-row-0-edit')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('import-edit-error')), findsNothing);
      expect(find.byType(DanceEditorScreen), findsOneWidget);
      final edited = (await repos.dances.listAll()).single;
      expect(edited.title, 'Simplicity Swing');
      expect(edited.customFields.single.value, 'Needs card');

      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('import-commit-button')));
      await tester.pumpAndSettle();

      final program = (await repos.programs.listAll()).single;
      expect(program.slots.first.danceId, edited.id);
    });

    // The commit batch holds only the rows acted on, so a dance left at Skip
    // reached the programs with no title and became a bare "Dance not
    // imported" note (#1976).
    testWidgets('a dance left at Skip keeps its title in its set, and a '
        'deleted dance is left out', (tester) async {
      final repos = openTestRepositories();
      final bytes = ccUsrBytes();
      await _pump(
        tester,
        repos,
        payload: 'unused',
        sources: sourcesFor(() async => bytes),
        bytePicker: () async => bytes,
      );
      await selectUsr(tester);
      await chooseAndReview(tester);
      await tester.tap(find.byKey(const ValueKey('import-row-1-skip')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('import-commit-button')));
      await tester.pumpAndSettle();

      final swing = (await repos.dances.listAll()).single;
      final program = (await repos.programs.listAll()).single;
      expect(program.slots.map((s) => s.danceId ?? s.text), [
        swing.id,
        'Petronella',
        'Waltz break',
      ]);
    });

    testWidgets('a file with sets and no dances offers its sets, and Import '
        'writes them as programs', (tester) async {
      final repos = openTestRepositories();
      final bytes = ccUsrBytes(dances: false);
      await _pump(
        tester,
        repos,
        payload: 'unused',
        sources: sourcesFor(() async => bytes),
        bytePicker: () async => bytes,
      );
      await selectUsr(tester);
      await chooseAndReview(tester);
      expect(find.text('No dances found'), findsNothing);
      expect(
        find.text('This file contains 1 program and no dances to import.'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('import-commit-button')));
      await tester.pumpAndSettle();
      expect(await repos.dances.listAll(), isEmpty);
      final program = (await repos.programs.listAll()).single;
      expect(program.title, '2020/03/14 - Grange Hall');
      // Its dances are not in the file, so only the break is left.
      expect(program.slots.map((s) => s.text), ['Waltz break']);
    });

    testWidgets('leaving the sets-only review asks to discard it, and Back '
        'returns to choosing a file', (tester) async {
      final repos = openTestRepositories();
      final bytes = ccUsrBytes(dances: false);
      await _pump(
        tester,
        repos,
        payload: 'unused',
        sources: sourcesFor(() async => bytes),
        bytePicker: () async => bytes,
      );
      await selectUsr(tester);
      await chooseAndReview(tester);
      await tester.state<NavigatorState>(find.byType(Navigator)).maybePop();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('import-leave-dialog')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('discard-cancel')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('import-back-to-input')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('import-count-label')), findsNothing);
      expect(
        find.byKey(const ValueKey('import-choose-usr-file')),
        findsOneWidget,
      );
    });

    testWidgets('the commit builds the sets on the import worker', (
      tester,
    ) async {
      var runs = 0;
      importWorkRunner = <T>(T Function() work) {
        runs++;
        return runImportWorkInline(work);
      };
      final repos = openTestRepositories();
      final bytes = ccUsrBytes();
      await _pump(
        tester,
        repos,
        payload: 'unused',
        sources: sourcesFor(() async => bytes),
        bytePicker: () async => bytes,
      );
      await selectUsr(tester);
      await chooseAndReview(tester);
      await tester.tap(find.byKey(const ValueKey('import-commit-button')));
      await tester.pumpAndSettle();
      expect(runs, 1);
      expect(await repos.programs.listAll(), hasLength(1));
    });

    // A dance re-imported through Import and edit reached the batch Import
    // only as an earlier dance, which did not say how it was written, so it
    // still got the file's related-dance links (INTAKE-7).
    testWidgets('a dance re-imported through Import and edit gets none of the '
        "file's related-dance links", (tester) async {
      final repos = openTestRepositories();
      final first = ccUsrBytes();
      await _pump(
        tester,
        repos,
        payload: 'unused',
        sources: sourcesFor(() async => first),
        bytePicker: () async => first,
      );
      await selectUsr(tester);
      await chooseAndReview(tester);
      await tester.tap(find.byKey(const ValueKey('import-commit-button')));
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox.shrink());

      final bytes = ccUsrBytes(related: [('4', '7')]);
      await _pumpForEdit(
        tester,
        repos,
        payload: 'unused',
        sources: sourcesFor(() async => bytes),
        bytePicker: () async => bytes,
      );
      await selectUsr(tester);
      await chooseAndReview(tester);
      await tester.tap(find.byKey(const ValueKey('import-bulk-reimport')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('import-row-0-edit')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('import-edit-overwrite-continue')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(DanceEditorScreen), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('import-commit-button')));
      await tester.pumpAndSettle();

      final swing = (await repos.dances.listAll()).singleWhere(
        (d) => d.title == 'Simplicity Swing',
      );
      expect(swing.links, isEmpty);
    });

    testWidgets('the byte source shows a .USR file button, not URL/paste', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await _pump(
        tester,
        repos,
        payload: 'unused',
        sources: sourcesFor(() async => ccUsrBytes()),
        bytePicker: () async => ccUsrBytes(),
      );

      await selectUsr(tester);

      expect(
        find.byKey(const ValueKey('import-choose-usr-file')),
        findsOneWidget,
      );
      // Text-only affordances are hidden for a binary source.
      expect(find.byKey(const ValueKey('import-url-field')), findsNothing);
      expect(find.byKey(const ValueKey('import-paste-field')), findsNothing);
      expect(find.byKey(const ValueKey('import-choose-file')), findsNothing);
    });

    testWidgets('a file that is not a .USR names the problem (IMP-01)', (
      tester,
    ) async {
      final repos = openTestRepositories();
      final random = Uint8List.fromList(List<int>.generate(256, (i) => i));
      await _pump(
        tester,
        repos,
        payload: 'unused',
        sources: sourcesFor(() async => random),
        bytePicker: () async => random,
      );

      await selectUsr(tester);
      await chooseAndReview(tester);

      final l10n = lookupAppLocalizations(const Locale('en'));
      expect(find.text(l10n.importRecordErrorNotUsrDatabase), findsOneWidget);
      expect(find.text(l10n.importRecordErrorDiscover), findsNothing);
      expect(find.text(l10n.importReviewTryAnother), findsOneWidget);
    });

    testWidgets('a .USR over the resource limits says it is too large '
        '(IMP-01)', (tester) async {
      final repos = openTestRepositories();
      List<ImportSource> sources() => [
        ImportSource(
          kind: ImportSourceKind.callersCompanionUsr,
          adapterFactory: () => CallersCompanionUsrAdapter(
            reader: (bytes, limits) =>
                throw const FmpResourceLimitException('too many records'),
          ),
          bytePicker: () async => ccUsrBytes(),
        ),
      ];
      await _pump(
        tester,
        repos,
        payload: 'unused',
        sources: sources(),
        bytePicker: () async => ccUsrBytes(),
      );

      await chooseAndReview(tester);

      final l10n = lookupAppLocalizations(const Locale('en'));
      expect(find.text(l10n.importRecordErrorFileTooLarge), findsOneWidget);
      expect(find.text(l10n.importRecordErrorDiscover), findsNothing);
    });

    // FAIL-4: the same for the .USR picker.
    testWidgets('a .USR the file system will not hand over says so', (
      tester,
    ) async {
      final repos = openTestRepositories();
      Future<Uint8List?> locked() async =>
          throw const FileSystemException('Cannot open file');
      await _pump(
        tester,
        repos,
        payload: 'unused',
        sources: sourcesFor(locked),
        bytePicker: locked,
      );

      await selectUsr(tester);
      await tester.tap(find.byKey(const ValueKey('import-choose-usr-file')));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(
        find.byKey(const ValueKey('import-file-unreadable')),
        findsOneWidget,
      );
    });

    testWidgets('an oversized .USR is rejected with a friendly SnackBar and '
        'nothing is loaded', (tester) async {
      final repos = openTestRepositories();
      await _pump(
        tester,
        repos,
        payload: 'unused',
        sources: sourcesFor(
          () async => throw const ImportFileTooLargeException(30 * 1024 * 1024),
        ),
        bytePicker: () async =>
            throw const ImportFileTooLargeException(30 * 1024 * 1024),
      );

      await selectUsr(tester);
      await tester.tap(find.byKey(const ValueKey('import-choose-usr-file')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('import-file-too-large')),
        findsOneWidget,
      );
      expect(
        find.text(
          'That file is larger than the 25 MB limit. Choose a smaller file and try again.',
        ),
        findsOneWidget,
      );
      // The oversized file was refused before reading, so no payload loaded.
      expect(find.byKey(const ValueKey('import-usr-chosen')), findsNothing);
    });

    testWidgets('planning lists the .USR dances for review', (tester) async {
      final repos = openTestRepositories();
      await _pump(
        tester,
        repos,
        payload: 'unused',
        sources: sourcesFor(() async => ccUsrBytes()),
        bytePicker: () async => ccUsrBytes(),
      );

      await selectUsr(tester);
      await chooseAndReview(tester);

      expect(find.text('Simplicity Swing'), findsOneWidget);
      expect(find.text('Petronella'), findsOneWidget);
      expect(find.text('Will import: 2 dances (of 2)'), findsOneWidget);
    });

    testWidgets(
      're-import all sets every matched dance to Re-import in one tap, '
      'and Skip puts them back',
      (tester) async {
        final l10n = lookupAppLocalizations(const Locale('en'));
        final repos = openTestRepositories();
        final bytes = ccUsrBytes(thirdDance: true);
        await _pump(
          tester,
          repos,
          payload: 'unused',
          sources: sourcesFor(() async => bytes),
          bytePicker: () async => bytes,
        );
        await selectUsr(tester);
        await chooseAndReview(tester);
        await tester.tap(find.byKey(const ValueKey('import-commit-button')));
        await tester.pumpAndSettle();
        expect(repos.dances.listAll(), completion(hasLength(3)));

        // Open the same file again: every row now matches a local dance.
        await tester.pumpWidget(const SizedBox.shrink());
        await _pump(
          tester,
          repos,
          payload: 'unused',
          sources: sourcesFor(() async => bytes),
          bytePicker: () async => bytes,
        );
        await selectUsr(tester);
        await chooseAndReview(tester);
        expect(find.text(l10n.importReviewWillImport(0, 3)), findsOneWidget);
        expect(
          find.byKey(const ValueKey('import-reimport-warning')),
          findsNothing,
        );

        await tester.tap(find.byKey(const ValueKey('import-bulk-reimport')));
        await tester.pumpAndSettle();
        expect(find.text(l10n.importReviewWillImport(3, 3)), findsOneWidget);
        expect(
          find.byKey(const ValueKey('import-reimport-warning')),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const ValueKey('import-bulk-skip')));
        await tester.pumpAndSettle();
        expect(find.text(l10n.importReviewWillImport(0, 3)), findsOneWidget);
        expect(
          find.byKey(const ValueKey('import-reimport-warning')),
          findsNothing,
        );

        // Per-row choices stay editable after a bulk change.
        await tester.tap(find.byKey(const ValueKey('import-row-0-reimport')));
        await tester.pumpAndSettle();
        expect(find.text(l10n.importReviewWillImport(1, 3)), findsOneWidget);

        // A bulk change keeps a row's Also update title and credit tick.
        final box = find.byKey(const ValueKey('import-row-0-title-and-credit'));
        await tester.tap(box);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('import-bulk-reimport')));
        await tester.pumpAndSettle();
        expect(tester.widget<CheckboxListTile>(box).value, isTrue);
      },
    );

    testWidgets('a batch with no match shows no bulk controls', (tester) async {
      final repos = openTestRepositories();
      await _pump(
        tester,
        repos,
        payload: 'unused',
        sources: sourcesFor(() async => ccUsrBytes()),
        bytePicker: () async => ccUsrBytes(),
      );
      await selectUsr(tester);
      await chooseAndReview(tester);
      expect(find.byKey(const ValueKey('import-bulk-reimport')), findsNothing);
      expect(
        find.byKey(const ValueKey('import-bulk-skip-ambiguous')),
        findsNothing,
      );
    });

    testWidgets('the commit shows how many dances have been written', (
      tester,
    ) async {
      final l10n = lookupAppLocalizations(const Locale('en'));
      final gate = _CommitGate();
      final repos = CompendiumRepositories(
        openWidgetTestDatabase(
          executor: NativeDatabase.memory().interceptWith(gate),
        ),
        contraTaxonomy,
      );
      final bytes = ccUsrBytes(thirdDance: true);
      await _pump(
        tester,
        repos,
        payload: 'unused',
        sources: sourcesFor(() async => bytes),
        bytePicker: () async => bytes,
      );
      await selectUsr(tester);
      await chooseAndReview(tester);

      final commitGate = Completer<void>();
      gate.arm(commitGate);
      await tester.tap(find.byKey(const ValueKey('import-commit-button')));
      await tester.pump();
      expect(find.byKey(const ValueKey('import-committing')), findsOneWidget);
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('import-commit-progress')))
            .data,
        l10n.importReviewCommitProgress(0, 3),
      );

      commitGate.complete();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('import-committing')), findsNothing);
      expect(
        find.byKey(const ValueKey('import-result-dialog')),
        findsOneWidget,
      );
    });

    testWidgets('the commit count advances as records are written', (
      tester,
    ) async {
      // The test above only sees the pre-commit seed, which is shown whether
      // or not the screen listens to the commit's progress. Holding the second
      // dance's insert means exactly one record has been handled, so the screen
      // can only read "1 / 3" if every commit path forwards its progress.
      final l10n = lookupAppLocalizations(const Locale('en'));
      final gate = _CommitGate();
      final repos = CompendiumRepositories(
        openWidgetTestDatabase(
          executor: NativeDatabase.memory().interceptWith(gate),
        ),
        contraTaxonomy,
      );
      final bytes = ccUsrBytes(thirdDance: true);
      await _pump(
        tester,
        repos,
        payload: 'unused',
        sources: sourcesFor(() async => bytes),
        bytePicker: () async => bytes,
      );
      await selectUsr(tester);
      await chooseAndReview(tester);

      final commitGate = Completer<void>();
      gate.arm(commitGate, afterDanceInserts: 1);
      await tester.tap(find.byKey(const ValueKey('import-commit-button')));
      await tester.pump();
      await tester.pump();
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('import-commit-progress')))
            .data,
        l10n.importReviewCommitProgress(1, 3),
      );

      commitGate.complete();
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('import-result-dialog')),
        findsOneWidget,
      );
    });

    testWidgets('the file is released once planning succeeds, kept when it '
        'fails', (tester) async {
      // A `.USR` of tens of thousands of dances is ~250 MB. Once planned, its
      // rows live in the batch and nothing later needs the file, so the screen
      // lets it go; going back to the input step then has no file "ready".
      // A file that could not be planned is kept, so it can be tried again.
      Uint8List programsOnly() => buildFmp12Fixture([
        FmpFixtureTable(
          index: 1,
          name: 'Dance',
          columnNames: ['zk_Dance_ID', 'Name'],
          rows: const [],
        ),
        FmpFixtureTable(
          index: 3,
          name: 'Set',
          columnNames: ['zk_Set_ID', 'Location'],
          rows: [
            MapEntry(1, {1: '9', 2: 'Grange Hall'}),
          ],
        ),
      ]);

      final repos = openTestRepositories();
      Future<void> planAndGoBack(Uint8List bytes) async {
        // Start each scenario from a fresh screen (its own State, and so its
        // own selected source).
        await tester.pumpWidget(const SizedBox.shrink());
        await _pump(
          tester,
          repos,
          payload: 'unused',
          sources: sourcesFor(() async => bytes),
          bytePicker: () async => bytes,
        );
        await selectUsr(tester);
        await tester.tap(find.byKey(const ValueKey('import-choose-usr-file')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('import-usr-chosen')), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('import-continue')));
        await tester.pumpAndSettle();
        await answerUsrEnglishQuestion(tester);
        await tester.tap(find.byKey(const ValueKey('import-back-to-input')));
        await tester.pumpAndSettle();
      }

      await planAndGoBack(programsOnly());
      expect(
        find.byKey(const ValueKey('import-usr-chosen')),
        findsNothing,
        reason: 'a planned file is released',
      );

      await planAndGoBack(Uint8List.fromList(List<int>.filled(8192, 0x41)));
      expect(
        find.byKey(const ValueKey('import-usr-chosen')),
        findsOneWidget,
        reason: 'a file that failed to plan stays for another attempt',
      );
    });

    testWidgets('committing does not decode the .USR a second time', (
      tester,
    ) async {
      var reads = 0;
      final repos = openTestRepositories();
      await _pump(
        tester,
        repos,
        payload: 'unused',
        sources: [
          ImportSource(
            kind: ImportSourceKind.callersCompanionUsr,
            adapterFactory: () => CallersCompanionUsrAdapter(
              reader: (bytes, limits) async {
                reads++;
                return readCcUsrArchive(bytes, limits: limits);
              },
            ),
            bytePicker: () async => ccUsrBytes(),
          ),
        ],
        bytePicker: () async => ccUsrBytes(),
      );

      await tester.tap(find.byKey(const ValueKey('import-choose-usr-file')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('import-continue')));
      await tester.pumpAndSettle();
      await answerUsrEnglishQuestion(tester);
      expect(reads, 1, reason: 'planning reads the file once');

      await tester.tap(find.byKey(const ValueKey('import-commit-button')));
      await tester.pumpAndSettle();

      expect(find.text('Programs: 1'), findsOneWidget);
      expect(reads, 1, reason: 'commit built its programs from that read');
    });

    testWidgets('the default .USR source parses on a background isolate and '
        'still plans and commits', (tester) async {
      final repos = openTestRepositories();
      await _pump(
        tester,
        repos,
        payload: 'unused',
        sources: defaultImportSources(),
        bytePicker: () async => ccUsrBytes(),
      );

      await selectUsr(tester);
      await tester.tap(find.byKey(const ValueKey('import-choose-usr-file')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('import-continue')));
      await tester.pumpAndSettle();
      await answerUsrEnglishQuestion(tester, settle: false);
      // The isolate needs real wall-clock time, which the fake-async test zone
      // does not give it on its own.
      await pumpUntilFound(tester, find.text('Simplicity Swing'));
      expect(find.text('Simplicity Swing'), findsOneWidget);
      expect(find.text('Petronella'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('import-commit-button')));
      await pumpUntilFound(
        tester,
        find.byKey(const ValueKey('import-result-dialog')),
      );
      expect(find.text('Created: 2'), findsOneWidget);
      expect(find.text('Programs: 1'), findsOneWidget);
    });

    group('the English dances question (ADR-006 W6)', () {
      Future<void> toQuestion(
        WidgetTester tester,
        CompendiumRepositories repos,
      ) async {
        await _pump(
          tester,
          repos,
          payload: 'unused',
          sources: sourcesFor(() async => ccUsrBytes()),
          bytePicker: () async => ccUsrBytes(),
        );
        await selectUsr(tester);
        await tester.tap(find.byKey(const ValueKey('import-choose-usr-file')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('import-continue')));
        await tester.pumpAndSettle();
      }

      Future<List<DanceForm>> commitForms(
        WidgetTester tester,
        CompendiumRepositories repos,
      ) async {
        await tester.tap(find.byKey(const ValueKey('import-commit-button')));
        await tester.pumpAndSettle();
        return [for (final d in await repos.dances.listAll()) d.form];
      }

      testWidgets('Yes imports the file\'s dances as English', (tester) async {
        final repos = openTestRepositories();
        await toQuestion(tester, repos);
        await answerUsrEnglishQuestion(tester, english: true);
        expect(await commitForms(tester, repos), [
          DanceForm.ecd,
          DanceForm.ecd,
        ]);
      });

      testWidgets('No reads them by their Type', (tester) async {
        final repos = openTestRepositories();
        await toQuestion(tester, repos);
        await answerUsrEnglishQuestion(tester);
        expect(await commitForms(tester, repos), [
          DanceForm.contra,
          DanceForm.contra,
        ]);
      });

      testWidgets('closing the question plans nothing', (tester) async {
        final repos = openTestRepositories();
        await toQuestion(tester, repos);
        await tester.tapAt(const Offset(4, 4));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('import-usr-english-question')),
          findsNothing,
        );
        expect(find.text('Simplicity Swing'), findsNothing);
        expect(find.byKey(const ValueKey('import-continue')), findsOneWidget);
      });

      testWidgets('trying a file again after a failed plan does not ask '
          'again but keeps the answer; choosing a file again asks', (
        tester,
      ) async {
        final repos = openTestRepositories();
        final notUsr = Uint8List.fromList(List<int>.filled(8192, 0x41));
        // The English answer each plan was given.
        final answers = <bool>[];
        Uint8List pick() => Uint8List.fromList(notUsr);
        await _pump(
          tester,
          repos,
          payload: 'unused',
          // Each choice reads the file afresh, as the real picker does.
          sources: [
            ImportSource(
              kind: ImportSourceKind.genericJson,
              adapterFactory: GenericJsonAdapter.new,
            ),
            ImportSource(
              kind: ImportSourceKind.callersCompanionUsr,
              adapterFactory: () => _AnswerSpyUsrAdapter(answers),
              bytePicker: () async => pick(),
            ),
          ],
          bytePicker: () async => pick(),
        );
        await selectUsr(tester);
        await tester.tap(find.byKey(const ValueKey('import-choose-usr-file')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('import-continue')));
        await tester.pumpAndSettle();
        await answerUsrEnglishQuestion(tester, english: true);
        await tester.tap(find.byKey(const ValueKey('import-back-to-input')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('import-usr-chosen')), findsOneWidget);

        // The kept file again: no question.
        await tester.tap(find.byKey(const ValueKey('import-continue')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('import-usr-english-question')),
          findsNothing,
        );
        await tester.tap(find.byKey(const ValueKey('import-back-to-input')));
        await tester.pumpAndSettle();

        // Chosen again, it is a new file to ask about.
        await tester.tap(find.byKey(const ValueKey('import-choose-usr-file')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('import-continue')));
        await tester.pumpAndSettle();
        await answerUsrEnglishQuestion(tester);
        // The kept file was planned with its Yes; the new one with its No.
        expect(answers, [true, true, false]);
      });
    });

    testWidgets('committing persists dances AND programs and surfaces the '
        'program names + notes', (tester) async {
      final repos = openTestRepositories();
      await _pump(
        tester,
        repos,
        payload: 'unused',
        sources: sourcesFor(() async => ccUsrBytes()),
        bytePicker: () async => ccUsrBytes(),
      );

      await selectUsr(tester);
      await chooseAndReview(tester);

      await tester.tap(find.byKey(const ValueKey('import-commit-button')));
      await tester.pumpAndSettle();

      // Result dialog surfaces both dances and programs.
      expect(
        find.byKey(const ValueKey('import-result-dialog')),
        findsOneWidget,
      );
      expect(find.text('Created: 2'), findsOneWidget);
      expect(find.text('Programs: 1'), findsOneWidget);
      // Program name-level confirmation (the Set's date and Location).
      expect(find.text('• 2020/03/14 - Grange Hall'), findsOneWidget);
      // The SetItem referencing an absent dance (99) produced a note.
      expect(
        find.byKey(const ValueKey('import-program-notes')),
        findsOneWidget,
      );

      // Both dances and the program are actually in the database.
      final dances = await repos.dances.listAll();
      expect(
        dances.map((d) => d.title),
        containsAll(<String>['Simplicity Swing', 'Petronella']),
      );
      final programs = await repos.programs.listAll();
      expect(programs, hasLength(1));
      expect(programs.single.title, '2020/03/14 - Grange Hall');
    });

    // INTAKE-1: a re-import row defaults to Skip (#446) and is left out of the
    // commit, and a row committed through "Import and edit" is too. The
    // program slots for those dances must still link to them.
    testWidgets('re-importing with the default Skip keeps the program slots '
        'linked to the dances already here', (tester) async {
      final repos = openTestRepositories();
      final first = ccUsrBytes();
      await _pump(
        tester,
        repos,
        payload: 'unused',
        sources: sourcesFor(() async => first),
        bytePicker: () async => first,
      );
      await selectUsr(tester);
      await chooseAndReview(tester);
      await tester.tap(find.byKey(const ValueKey('import-commit-button')));
      await tester.pumpAndSettle();
      final linked = (await repos.programs.listAll()).single.slots
          .map((s) => s.danceId)
          .toList();
      expect(linked.nonNulls, hasLength(2));

      // A fresher export: the same two dances plus a new one.
      final again = ccUsrBytes(thirdDance: true);
      await tester.pumpWidget(const SizedBox.shrink());
      await _pump(
        tester,
        repos,
        payload: 'unused',
        sources: sourcesFor(() async => again),
        bytePicker: () async => again,
      );
      await selectUsr(tester);
      await chooseAndReview(tester);
      expect(
        find.text(
          lookupAppLocalizations(
            const Locale('en'),
          ).importReviewWillImport(1, 3),
        ),
        findsOneWidget,
        reason: 'the two known dances default to Skip',
      );
      await tester.tap(find.byKey(const ValueKey('import-commit-button')));
      await tester.pumpAndSettle();

      final program = (await repos.programs.listAll()).single;
      expect(program.slots.map((s) => s.danceId).toList(), linked);
    });

    // A caller who re-imports only to pick up new sets already has every
    // dance, so every row defaults to Skip. The sets must still import.
    testWidgets('a re-import with every dance at Skip still imports its sets', (
      tester,
    ) async {
      final l10n = lookupAppLocalizations(const Locale('en'));
      final repos = openTestRepositories();
      final first = ccUsrBytes();
      await _pump(
        tester,
        repos,
        payload: 'unused',
        sources: sourcesFor(() async => first),
        bytePicker: () async => first,
      );
      await selectUsr(tester);
      await chooseAndReview(tester);
      await tester.tap(find.byKey(const ValueKey('import-commit-button')));
      await tester.pumpAndSettle();
      final swing = (await repos.dances.listAll()).singleWhere(
        (d) => d.title == 'Simplicity Swing',
      );

      final again = ccUsrBytes(secondSet: true);
      await tester.pumpWidget(const SizedBox.shrink());
      await _pump(
        tester,
        repos,
        payload: 'unused',
        sources: sourcesFor(() async => again),
        bytePicker: () async => again,
      );
      await selectUsr(tester);
      await chooseAndReview(tester);
      expect(find.text(l10n.importReviewWillImport(0, 2)), findsOneWidget);
      expect(find.text(l10n.importReviewWillImportPrograms(2)), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('import-commit-button')));
      await tester.pumpAndSettle();

      final second = (await repos.programs.listAll()).singleWhere(
        (p) => p.title == '2020/03/21 - Second Hall',
      );
      expect(second.slots.single.danceId, swing.id);
      expect(await repos.dances.listAll(), hasLength(2));
    });

    testWidgets('a dance committed through Import and edit keeps its program '
        'slot', (tester) async {
      final repos = openTestRepositories();
      await _pumpForEdit(
        tester,
        repos,
        payload: 'unused',
        sources: sourcesFor(() async => ccUsrBytes()),
        bytePicker: () async => ccUsrBytes(),
      );
      await selectUsr(tester);
      await chooseAndReview(tester);
      await tester.tap(find.byKey(const ValueKey('import-row-0-edit')));
      await tester.pumpAndSettle();
      expect(find.byType(DanceEditorScreen), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('import-commit-button')));
      await tester.pumpAndSettle();

      final swing = (await repos.dances.listAll()).singleWhere(
        (d) => d.title == 'Simplicity Swing',
      );
      final slot = (await repos.programs.listAll()).single.slots.first;
      expect(slot.danceId, swing.id);
      expect(slot.text, isNull);
    });

    testWidgets('re-importing a Set dedupes onto the existing program and '
        'the dialog reports it as updated', (tester) async {
      final repos = openTestRepositories();
      // Pre-seed a CC-imported program whose provenance key matches the Set's
      // zk_Set_ID ('1') — simulating a prior import of the same file.
      await repos.programs.create(
        Program(
          id: 'existing-prog',
          title: 'Old Title',
          createdAt: DateTime.utc(2025, 1, 1),
          updatedAt: DateTime.utc(2025, 1, 1),
          provenance: Provenance(
            source: ProvenanceSource.callersCompanion,
            externalId: '1',
            importedAt: DateTime.utc(2025, 1, 1),
            sourceVersion: 'cc-usr-1',
          ),
        ),
      );

      await _pump(
        tester,
        repos,
        payload: 'unused',
        sources: sourcesFor(() async => ccUsrBytes()),
        bytePicker: () async => ccUsrBytes(),
      );

      await selectUsr(tester);
      await chooseAndReview(tester);
      await tester.tap(find.byKey(const ValueKey('import-commit-button')));
      await tester.pumpAndSettle();

      // The dialog reports one program, surfaced as updated (re-imported).
      expect(find.text('Programs: 1'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('import-programs-updated')),
        findsOneWidget,
      );
      expect(find.text('1 updated (re-imported)'), findsOneWidget);

      // No duplicate: the existing program was overwritten in place.
      final programs = await repos.programs.listAll();
      expect(programs, hasLength(1));
      expect(programs.single.id, 'existing-prog');
      expect(programs.single.title, '2020/03/14 - Grange Hall');
    });

    testWidgets('Undo reverts the imported dances AND programs', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await _pump(
        tester,
        repos,
        payload: 'unused',
        sources: sourcesFor(() async => ccUsrBytes()),
        bytePicker: () async => ccUsrBytes(),
      );

      await selectUsr(tester);
      await chooseAndReview(tester);
      await tester.tap(find.byKey(const ValueKey('import-commit-button')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('import-undo-button')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('import-undone-snackbar')),
        findsOneWidget,
      );
      expect(await repos.dances.listAll(), isEmpty);
      expect(await repos.programs.listAll(), isEmpty);
    });

    group('incomplete file (IMP-02)', () {
      // Many small sectors, so cutting the bytes short really does lose rows
      // the way an incomplete copy of a real file does.
      Uint8List fullUsr() => buildFmp12FixtureMultiSector([
        FmpFixtureTable(
          index: 1,
          name: 'Dance',
          columnNames: ['zk_Dance_ID', 'Name', 'Author1'],
          rows: [
            for (var i = 1; i <= 60; i++)
              MapEntry(1000 + i, {1: '$i', 2: 'Dance number $i', 3: 'Trad'}),
          ],
        ),
        FmpFixtureTable(
          index: 2,
          name: 'Set',
          columnNames: ['zk_Set_ID', 'Location'],
          rows: [
            MapEntry(1, {1: '1', 2: 'Grange Hall'}),
          ],
        ),
        FmpFixtureTable(
          index: 3,
          name: 'SetItem',
          columnNames: ['zk_Set_ID', 'zk_Dance_ID'],
          rows: [
            MapEntry(1, {1: '1', 2: '1'}),
          ],
        ),
        FmpFixtureTable(
          index: 4,
          name: 'Dance_Related',
          columnNames: ['zk_Dance1_ID', 'zk_Dance2_ID'],
          rows: const [],
        ),
      ], options: const FmpMultiSectorOptions(sectorBudget: 300));

      Future<void> reviewBytes(WidgetTester tester, Uint8List bytes) async {
        final repos = openTestRepositories();
        await _pump(
          tester,
          repos,
          payload: 'unused',
          sources: sourcesFor(() async => bytes),
          bytePicker: () async => bytes,
        );
        await selectUsr(tester);
        await chooseAndReview(tester);
      }

      testWidgets('a complete file shows no incomplete-file warning', (
        tester,
      ) async {
        await reviewBytes(tester, fullUsr());

        expect(
          find.byKey(const ValueKey('import-batch-warnings')),
          findsNothing,
        );
        expect(find.text('Will import: 60 dances (of 60)'), findsOneWidget);
      });

      testWidgets('a file cut in half warns before commit while some dances '
          'were read', (tester) async {
        final full = fullUsr();
        await reviewBytes(
          tester,
          Uint8List.sublistView(full, 0, full.length ~/ 2),
        );

        final l10n = await AppLocalizations.delegate.load(const Locale('en'));
        expect(
          find.byKey(const ValueKey('import-batch-warnings')),
          findsOneWidget,
        );
        expect(find.text(l10n.importIssueUsrFileTruncated), findsOneWidget);
        // Some dances survived, so this is the normal review with a banner.
        expect(
          find.byKey(const ValueKey('import-commit-button')),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('import-message')), findsNothing);
      });

      testWidgets('a file that lost every dance still says why', (
        tester,
      ) async {
        final full = fullUsr();
        // Header, the first body sector and little else: no Dance rows survive.
        await reviewBytes(tester, Uint8List.sublistView(full, 0, 4096 * 3));

        final l10n = await AppLocalizations.delegate.load(const Locale('en'));
        expect(find.byKey(const ValueKey('import-message')), findsOneWidget);
        expect(
          find.byKey(const ValueKey('import-batch-warnings')),
          findsOneWidget,
        );
        expect(find.text(l10n.importIssueUsrFileTruncated), findsOneWidget);
      });
    });
  });

  group('file from a newer version (IMP-10)', () {
    String patchedVersion(int version) {
      final json =
          jsonDecode(_archivePayload([_dance('a', 'Alpha')]))
              as Map<String, Object?>;
      json['schemaVersion'] = version;
      return jsonEncode(json);
    }

    testWidgets('shows one update-first banner and no per-row decoding note', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await _pump(
        tester,
        repos,
        payload: patchedVersion(archiveSchemaVersion + 1),
      );
      await _toReview(tester);

      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      expect(
        find.byKey(const ValueKey('import-batch-warnings')),
        findsOneWidget,
      );
      expect(find.text(l10n.importIssueArchiveNewerSchema), findsOneWidget);
      expect(find.text(l10n.importIssueArchiveReadWarning), findsNothing);
      // The dance itself is still importable.
      expect(
        find.byKey(const ValueKey('import-commit-button')),
        findsOneWidget,
      );
    });

    testWidgets('an archive from this version shows no banner', (tester) async {
      final repos = openTestRepositories();
      await _pump(tester, repos, payload: patchedVersion(archiveSchemaVersion));
      await _toReview(tester);

      expect(find.byKey(const ValueKey('import-batch-warnings')), findsNothing);
    });
  });

  // F20 (#3119): an entry the file could not be read is counted in review and
  // at completion, apart from the dances the caller chose to skip.
  group('a partly unreadable file (#3119)', () {
    String partlyUnreadable() {
      final json =
          jsonDecode(
                _archivePayload([
                  _dance('a', 'Alpha'),
                  _dance('b', 'Leaky <b>Text</b>'),
                ]),
              )
              as Map<String, Object?>;
      // Not a string: the codec skips this entry.
      (json['dances'] as List).cast<Map<String, Object?>>().firstWhere(
        (d) => d['id'] == 'b',
      )['title'] = 42;
      return jsonEncode(json);
    }

    testWidgets('reports the unreadable entry in review and at completion, '
        'apart from Skipped', (tester) async {
      final repos = openTestRepositories();
      await _pump(tester, repos, payload: partlyUnreadable());
      await _toReview(tester);

      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      expect(
        find.byKey(const ValueKey('import-batch-warnings')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('import-batch-warnings')),
          matching: find.text(l10n.importIssueArchiveEntriesUnreadable(1)),
        ),
        findsOneWidget,
      );
      expect(find.textContaining('Leaky'), findsNothing);

      await tester.tap(find.byKey(const ValueKey('import-commit-button')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('import-summary-Unreadable')),
        findsOneWidget,
      );
      expect(find.text(l10n.importReviewSummaryUnreadable(1)), findsOneWidget);
      expect(find.text(l10n.importReviewSummarySkipped(0)), findsOneWidget);
      expect((await repos.dances.listAll()).map((d) => d.title), ['Alpha']);
    });

    testWidgets('a wholly readable file has no unreadable line', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await _pump(
        tester,
        repos,
        payload: _archivePayload([_dance('a', 'Alpha')]),
      );
      await _toReview(tester);
      await tester.tap(find.byKey(const ValueKey('import-commit-button')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('import-summary-Unreadable')),
        findsNothing,
      );
    });
  });

  group('fetchImportUrl (default seam)', () {
    test('returns the body on a 200', () async {
      final client = MockClient(
        (_) async => http.Response('{"schemaVersion":1}', 200),
      );
      expect(
        await fetchImportUrl('https://example.com/a.json', client: client),
        '{"schemaVersion":1}',
      );
    });

    test('rejects an empty URL', () async {
      await expectLater(
        fetchImportUrl('   '),
        throwsA(isA<UrlFetchException>()),
      );
    });

    test('rejects a non-http(s) URL', () async {
      await expectLater(
        fetchImportUrl('ftp://example.com/a.json'),
        throwsA(isA<UrlFetchException>()),
      );
    });

    test('throws on a non-2xx status', () async {
      final client = MockClient((_) async => http.Response('nope', 404));
      await expectLater(
        fetchImportUrl('https://example.com/a.json', client: client),
        throwsA(
          isA<UrlFetchException>()
              .having(
                (e) => e.reason,
                'reason',
                UrlFetchFailureReason.httpStatus,
              )
              .having((e) => e.statusCode, 'statusCode', 404),
        ),
      );
    });

    test('throws on an empty body', () async {
      final client = MockClient((_) async => http.Response('   ', 200));
      await expectLater(
        fetchImportUrl('https://example.com/a.json', client: client),
        throwsA(isA<UrlFetchException>()),
      );
    });

    test('wraps a transport failure', () async {
      final client = MockClient((_) async => throw Exception('offline'));
      await expectLater(
        fetchImportUrl('https://example.com/a.json', client: client),
        throwsA(isA<UrlFetchException>()),
      );
    });
  });

  group('edit prior to import (#266)', () {
    testWidgets('Edit commits the parsed dance faithfully and opens it in the '
        'editor, where a correction persists', (tester) async {
      final repos = openTestRepositories();
      await _pumpForEdit(
        tester,
        repos,
        payload: _archivePayload([_dance('d1', 'Parsed Reel')]),
      );
      await _toReview(tester);

      expect(find.text('Parsed Reel'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('import-row-0-edit')));
      await tester.pumpAndSettle();

      // The row's parsed dance was committed faithfully and the editor opened.
      expect(find.byType(DanceEditorScreen), findsOneWidget);
      final committed = await repos.dances.listAll();
      expect(committed.map((d) => d.title), ['Parsed Reel']);
      final committedId = committed.single.id;

      // Correcting the title in the editor and saving persists the edit.
      await tester.enterText(
        find.byKey(const ValueKey('title-field')),
        'Corrected Reel',
      );
      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();

      final saved = await repos.dances.getById(committedId);
      expect(saved!.title, 'Corrected Reel');
    });

    testWidgets('Edit commits only its row; remaining rows still import as '
        'parsed via the batch Import button', (tester) async {
      final repos = openTestRepositories();
      await _pumpForEdit(
        tester,
        repos,
        payload: _archivePayload([
          _dance('d1', 'First Reel'),
          _dance('d2', 'Second Jig'),
        ]),
      );
      await _toReview(tester);
      expect(find.text('Will import: 2 dances (of 2)'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('import-row-0-edit')));
      await tester.pumpAndSettle();
      expect(find.byType(DanceEditorScreen), findsOneWidget);

      // Leave the editor unchanged (no correction to the parsed dance).
      await tester.pageBack();
      await tester.pumpAndSettle();

      // Back on review: row 0 is marked imported and only row 1 is left.
      expect(
        find.byKey(const ValueKey('import-row-0-imported')),
        findsOneWidget,
      );
      expect(find.text('Will import: 1 dance (of 2)'), findsOneWidget);

      // Batch-import the rest.
      await tester.tap(find.byKey(const ValueKey('import-commit-button')));
      await tester.pumpAndSettle();

      final titles = (await repos.dances.listAll())
          .map((d) => d.title)
          .toList();
      expect(titles, containsAll(['First Reel', 'Second Jig']));
      // The edited row was committed exactly once (not re-committed by Import).
      expect(titles.where((t) => t == 'First Reel'), hasLength(1));
    });

    group('Import and edit on a matched row', () {
      Future<CompendiumRepositories> pumpMatched(WidgetTester tester) async {
        final repos = openTestRepositories();
        await repos.dances.create(
          _dance(
            'existing',
            'Old Title',
            provenance: Provenance(
              source: ProvenanceSource.json,
              externalId: 'ext1',
              importedAt: DateTime.utc(2026, 1, 1),
            ),
          ),
        );
        await _pumpForEdit(
          tester,
          repos,
          payload: _archivePayload([
            _dance(
              'incoming',
              'Refreshed Title',
              figures: [customFigure('Circle right once around')],
              provenance: Provenance(
                source: ProvenanceSource.json,
                externalId: 'ext1',
                importedAt: DateTime.utc(2026, 6, 1),
              ),
            ),
          ]),
        );
        await _toReview(tester);
        await tester.tap(find.byKey(const ValueKey('import-row-0-reimport')));
        await tester.pumpAndSettle();
        return repos;
      }

      testWidgets('asks first, names the matched dance, and Cancel writes '
          'nothing', (tester) async {
        final l10n = lookupAppLocalizations(const Locale('en'));
        final repos = await pumpMatched(tester);

        await tester.tap(find.byKey(const ValueKey('import-row-0-edit')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('import-edit-overwrite-confirm')),
          findsOneWidget,
        );
        // A re-import is not a replacement (INTAKE-7), so the dialog says what
        // it does replace.
        expect(find.text(l10n.importReviewEditReimportTitle), findsOneWidget);
        expect(
          find.text(l10n.importReviewEditReimportBody('Old Title')),
          findsOneWidget,
        );
        expect(find.text(l10n.importReviewEditOverwriteTitle), findsNothing);

        await tester.tap(find.text(l10n.commonCancel));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('import-edit-overwrite-confirm')),
          findsNothing,
        );
        expect(find.byType(DanceEditorScreen), findsNothing);
        expect(
          find.byKey(const ValueKey('import-row-0-imported')),
          findsNothing,
        );
        final existing = await repos.dances.getById('existing');
        expect(existing!.title, 'Old Title');
      });

      testWidgets('Continue re-imports onto the matched dance and opens the '
          'editor', (tester) async {
        final repos = await pumpMatched(tester);

        await tester.tap(find.byKey(const ValueKey('import-row-0-edit')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('import-edit-overwrite-continue')),
        );
        await tester.pumpAndSettle();

        expect(find.byType(DanceEditorScreen), findsOneWidget);
        final existing = await repos.dances.getById('existing');
        // A re-import replaces only the choreography (INTAKE-7).
        expect(figuresOf(existing!), hasLength(1));
        expect(existing.title, 'Old Title');

        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('import-row-0-imported')),
          findsOneWidget,
        );
      });

      testWidgets('with Also update title and credit ticked, says so and '
          'takes the title', (tester) async {
        final l10n = lookupAppLocalizations(const Locale('en'));
        final repos = await pumpMatched(tester);
        await tester.tap(
          find.byKey(const ValueKey('import-row-0-title-and-credit')),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('import-row-0-edit')));
        await tester.pumpAndSettle();
        expect(
          find.text(
            l10n.importReviewEditReimportTitleAndCreditBody('Old Title'),
          ),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const ValueKey('import-edit-overwrite-continue')),
        );
        await tester.pumpAndSettle();

        expect(find.byType(DanceEditorScreen), findsOneWidget);
        final existing = await repos.dances.getById('existing');
        expect(existing!.title, 'Refreshed Title');
        expect(figuresOf(existing), hasLength(1));
      });
    });

    group('Import and edit on a Link row', () {
      Future<CompendiumRepositories> pumpLinked(WidgetTester tester) async {
        final repos = openTestRepositories();
        await repos.dances.create(_dance('cand', "Sackett's Harbor"));
        await _pumpForEdit(
          tester,
          repos,
          payload: _archivePayload([
            _dance(
              'incoming',
              'Sacketts Harbor',
              figures: [customFigure('Circle right once around')],
            ),
          ]),
        );
        await _toReview(tester);
        await tester.tap(find.byKey(const ValueKey('import-row-0-link-cand')));
        await tester.pumpAndSettle();
        return repos;
      }

      testWidgets('asks first, names the linked dance, and Cancel writes '
          'nothing', (tester) async {
        final l10n = lookupAppLocalizations(const Locale('en'));
        final repos = await pumpLinked(tester);

        await tester.tap(find.byKey(const ValueKey('import-row-0-edit')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('import-edit-overwrite-confirm')),
          findsOneWidget,
        );
        expect(find.text(l10n.importReviewEditOverwriteTitle), findsOneWidget);
        expect(
          find.text(l10n.importReviewEditOverwriteBody("Sackett's Harbor")),
          findsOneWidget,
        );

        await tester.tap(find.text(l10n.commonCancel));
        await tester.pumpAndSettle();

        expect(find.byType(DanceEditorScreen), findsNothing);
        expect(
          find.byKey(const ValueKey('import-row-0-imported')),
          findsNothing,
        );
        final existing = await repos.dances.getById('cand');
        expect(existing!.title, "Sackett's Harbor");
      });

      testWidgets('Continue replaces the linked dance and opens the editor', (
        tester,
      ) async {
        final repos = await pumpLinked(tester);

        await tester.tap(find.byKey(const ValueKey('import-row-0-edit')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('import-edit-overwrite-continue')),
        );
        await tester.pumpAndSettle();

        expect(find.byType(DanceEditorScreen), findsOneWidget);
        final existing = await repos.dances.getById('cand');
        expect(existing!.title, 'Sacketts Harbor');
      });
    });

    testWidgets('the row button reads "Import and edit"', (tester) async {
      final l10n = lookupAppLocalizations(const Locale('en'));
      final repos = openTestRepositories();
      await _pumpForEdit(
        tester,
        repos,
        payload: _archivePayload([_dance('d1', 'Parsed Reel')]),
      );
      await _toReview(tester);

      expect(find.text(l10n.importReviewImportAndEdit), findsOneWidget);
      expect(find.text(l10n.commonEdit), findsNothing);
    });

    testWidgets('Edit is disabled when the row is set to Skip', (tester) async {
      final repos = openTestRepositories();
      await _pumpForEdit(
        tester,
        repos,
        payload: _archivePayload([_dance('d1', 'Skippable')]),
      );
      await _toReview(tester);

      await tester.tap(find.byKey(const ValueKey('import-row-0-skip')));
      await tester.pumpAndSettle();

      final editButton = tester.widget<TextButton>(
        find.byKey(const ValueKey('import-row-0-edit')),
      );
      expect(editButton.onPressed, isNull);
    });
  });

  group('shared bundle (share-target consent, issue #432)', () {
    Dance sharedDance(String id, String title) => Dance(
      id: id,
      title: title,
      createdAt: DateTime.utc(2026, 1, 1),
      updatedAt: DateTime.utc(2026, 1, 1),
    );

    // A bundle carrying one new dance, one program referencing it, and one
    // venue the program is set at — exercising the full archive commit path.
    CompendiumArchive danceProgramVenueArchive() => CompendiumArchive(
      exportedAt: DateTime.utc(2026, 7, 15),
      dances: [sharedDance('d1', 'Shared Reel')],
      programs: [
        Program(
          id: 'p1',
          title: 'Shared Spring Fling',
          venueId: 'v1',
          slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
          createdAt: DateTime.utc(2026, 4, 1),
          updatedAt: DateTime.utc(2026, 4, 1),
        ),
      ],
      venues: [Venue(id: 'v1', name: 'The Grange Hall')],
    );

    SharedBundleImport bundleFor(
      CompendiumArchive archive, {
      int? entityCount,
    }) {
      final json = encodeArchive(archive);
      return SharedBundleImport(
        json: json,
        archive: archive,
        entityCount: entityCount ?? compendiumArchiveEntityCount(archive),
      );
    }

    // Mounts the review screen for a shared [bundle], pushed on top of a home
    // scaffold, mirroring main.dart's `_navigatorKey.push`.
    Future<void> pumpShared(
      WidgetTester tester,
      CompendiumRepositories repos,
      SharedBundleImport bundle, {
      SourceAdapter Function()? adapterFactory,
      SyncWriterCallback? runWrite,
      Locale locale = const Locale('en'),
      Size size = const Size(1000, 1600),
      double textScale = 1,
    }) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          locale: locale,
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: RepositoriesScope(
              repositories: repos,
              child: SyncWriterLifecycleScope(
                runWrite: runWrite,
                child: child!,
              ),
            ),
          ),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  key: const ValueKey('open-review'),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ImportReviewScreen(
                        sources: [
                          ImportSource(
                            kind: ImportSourceKind.genericJson,
                            adapterFactory:
                                adapterFactory ?? GenericJsonAdapter.new,
                          ),
                        ],
                        sharedBundle: bundle,
                      ),
                    ),
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('open-review')));
      await tester.pumpAndSettle();
    }

    // Rewrites the bundle's `schemaVersion` to one this build has not seen,
    // as a bundle exported by a newer app would carry.
    SharedBundleImport newerBundleFor(CompendiumArchive archive) {
      final json = jsonDecode(encodeArchive(archive)) as Map<String, Object?>;
      json['schemaVersion'] = archiveSchemaVersion + 1;
      final text = jsonEncode(json);
      return SharedBundleImport(
        json: text,
        archive: archive,
        entityCount: compendiumArchiveEntityCount(archive),
      );
    }

    List<Dance> qualityDances() {
      final structured = testFigure(move: 'swing');
      final custom = testFigure(
        move: customMove,
        params: {'text': 'A fanciful mystery call'},
      );
      return [
        _dance('q0', 'Notes-only dance').copyWith(
          callingNotes: 'Invite everyone to share a favorite dance memory.',
        ),
        _dance('q1', 'All-custom dance', figures: [custom]),
        _dance(
          'q2',
          'Partly recognized',
          figures: [structured, custom, structured],
        ),
        _dance(
          'q3',
          'Fully structured',
          figures: [structured, structured, structured],
        ),
      ];
    }

    Finder qualityRow(String title) =>
        find.ancestor(of: find.text(title), matching: find.byType(Card));

    testWidgets('A13: four quality labels describe figures and preserve notes '
        'through import and detail', (tester) async {
      final semantics = tester.ensureSemantics();
      final repos = openTestRepositories();
      final dances = qualityDances();
      final archive = CompendiumArchive(
        exportedAt: DateTime.utc(2026, 12, 16),
        dances: dances,
      );
      await pumpShared(tester, repos, bundleFor(archive));
      final labels = [
        'No figures',
        'Unrecognized',
        '2/3 structured',
        '3/3 structured',
      ];
      for (var i = 0; i < dances.length; i++) {
        final row = qualityRow(dances[i].title);
        expect(row, findsOneWidget);
        expect(
          find.descendant(of: row, matching: find.text(labels[i])),
          findsOneWidget,
        );
        expect(
          find.descendant(of: row, matching: find.bySemanticsLabel(labels[i])),
          findsOneWidget,
        );
      }
      expect(find.text('Will import: 4 dances (of 4)'), findsOneWidget);
      final notesRow = qualityRow(dances.first.title);
      expect(
        tester.getCenter(find.text(dances.first.title)).dy,
        tester
            .getCenter(
              find.descendant(of: notesRow, matching: find.byType(Chip)),
            )
            .dy,
      );
      expect(
        find.descendant(
          of: notesRow,
          matching: find.byKey(const ValueKey('import-row-0-skip')),
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('import-commit-button')));
      await tester.pumpAndSettle();
      final imported = await repos.dances.listAll();
      expect(imported, hasLength(4));
      final notesDance = imported.singleWhere(
        (d) => d.title == dances.first.title,
      );
      expect(notesDance.callingNotes, dances.first.callingNotes);
      expect(figuresOf(notesDance), isEmpty);
      for (final original in dances.skip(1)) {
        expect(
          figuresOf(imported.singleWhere((d) => d.title == original.title)),
          figuresOf(original),
        );
      }
      final dialect = ValueNotifier(Dialect.larksRobins);
      addTearDown(dialect.dispose);
      await tester.pumpWidget(
        MaterialApp(
          key: const ValueKey('a13-detail'),
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: RepositoriesScope(
            repositories: repos,
            child: ActiveDialectScope(
              notifier: dialect,
              child: DanceDetailScreen(danceId: notesDance.id),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text(dances.first.callingNotes, findRichText: true),
        findsOneWidget,
      );
      semantics.dispose();
    });

    for (final locale in ['en', 'da', 'de', 'fr', 'ja', 'nl']) {
      testWidgets('A13: $locale quality labels fit narrow large-text rows', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        final repos = openTestRepositories();
        final dances = qualityDances();
        final l10n = lookupAppLocalizations(Locale(locale));
        await pumpShared(
          tester,
          repos,
          bundleFor(
            CompendiumArchive(
              exportedAt: DateTime.utc(2026, 12, 16),
              dances: dances,
            ),
          ),
          locale: Locale(locale),
          size: const Size(320, 1100),
          textScale: 1.8,
        );
        expect(tester.takeException(), isNull);
        final labels = [
          l10n.importReviewNoFigures,
          l10n.importReviewCustom,
          l10n.importReviewStructured(2, 3),
          l10n.importReviewStructured(3, 3),
        ];
        for (var i = 0; i < dances.length; i++) {
          final row = qualityRow(dances[i].title);
          await tester.ensureVisible(row);
          await tester.pumpAndSettle();
          final label = find.descendant(
            of: row,
            matching: find.text(labels[i]),
          );
          expect(label, findsOneWidget);
          expect(
            find.descendant(
              of: row,
              matching: find.bySemanticsLabel(labels[i]),
            ),
            findsOneWidget,
          );
          final text = tester.widget<Text>(label);
          expect(text.maxLines, isNull);
          expect(text.overflow, isNot(TextOverflow.ellipsis));
          final bounds = tester.getRect(label);
          final rowBounds = tester.getRect(row);
          expect(bounds.left, greaterThanOrEqualTo(rowBounds.left));
          expect(bounds.right, lessThanOrEqualTo(rowBounds.right));
          expect(bounds.top, greaterThanOrEqualTo(rowBounds.top));
          expect(bounds.bottom, lessThanOrEqualTo(rowBounds.bottom));
          final paragraph = tester.renderObject<RenderParagraph>(label);
          expect(paragraph.didExceedMaxLines, isFalse);
          final glyphs = paragraph.getBoxesForSelection(
            TextSelection(baseOffset: 0, extentOffset: labels[i].length),
          );
          expect(glyphs, isNotEmpty);
          for (final box in glyphs) {
            expect(box.left, greaterThanOrEqualTo(-0.1));
            expect(box.right, lessThanOrEqualTo(paragraph.size.width + 0.1));
            expect(box.bottom, lessThanOrEqualTo(paragraph.size.height + 0.1));
          }
        }
        semantics.dispose();
      });
    }

    testWidgets('A13: unreadable and contradictory zero scores are not empty', (
      tester,
    ) async {
      final l10n = lookupAppLocalizations(const Locale('en'));
      final repos = openTestRepositories();
      final dances = [
        Dance(
          id: 'unreadable',
          title: 'Unreadable source',
          figuresSource: const UnreadableFigures('[1]'),
          createdAt: DateTime.utc(2026, 1, 1),
          updatedAt: DateTime.utc(2026, 1, 1),
        ),
        _dance(
          'nonempty',
          'Nonempty source',
          figures: [testFigure(move: 'swing')],
        ),
        _dance('empty-scored', 'Empty source with nonzero score'),
      ];
      await pumpShared(
        tester,
        repos,
        bundleFor(
          CompendiumArchive(
            exportedAt: DateTime.utc(2026, 12, 16),
            dances: dances,
          ),
        ),
        adapterFactory: _QualityBoundaryAdapter.new,
      );
      final unreadable = qualityRow('Unreadable source');
      expect(
        find.descendant(
          of: unreadable,
          matching: find.text(l10n.danceFiguresUnreadable),
        ),
        findsOneWidget,
      );
      for (final dance in dances) {
        expect(
          find.descendant(
            of: qualityRow(dance.title),
            matching: find.text('No figures'),
          ),
          findsNothing,
        );
      }
      expect(
        find.descendant(
          of: qualityRow('Nonempty source'),
          matching: find.text(l10n.importReviewStructured(0, 0)),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: qualityRow('Empty source with nonzero score'),
          matching: find.text(l10n.importReviewStructured(3, 3)),
        ),
        findsOneWidget,
      );
    });

    testWidgets(
      'A13: malformed JSON is rejected and record warnings stay separate',
      (tester) async {
        final repos = openTestRepositories();
        final payload =
            jsonDecode(
                  _archivePayload([
                    _dance(
                      'good',
                      'Readable notes',
                    ).copyWith(callingNotes: 'Keep this note.'),
                    _dance('bad', 'Damaged record'),
                  ]),
                )
                as Map<String, dynamic>;
        final records = payload['dances'] as List<dynamic>;
        (records.singleWhere((d) => d['id'] == 'bad')
            as Map<String, dynamic>)['figures'] = [
          1,
        ];
        expect(
          () => GenericJsonAdapter().parse(
            RawRecord(
              source: ProvenanceSource.json,
              payload: jsonEncode({
                ...payload,
                'dances': [records.singleWhere((d) => d['id'] == 'bad')],
              }),
              contentType: 'application/json',
            ),
          ),
          throwsA(
            isA<ImportError>().having(
              (e) => e.stage,
              'stage',
              ImportStage.parse,
            ),
          ),
        );
        await _pump(
          tester,
          repos,
          payload: 'test',
          adapterFactory: _PartlyBrokenAdapter.new,
        );
        await _toReview(tester);
        expect(
          find.byKey(const ValueKey('import-batch-errors')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: qualityRow('Good One'),
            matching: find.text('No figures'),
          ),
          findsOneWidget,
        );
        expect(find.text('Will import: 1 dance (of 1)'), findsOneWidget);
      },
    );

    // The same update-first banner the pasted-file path shows (IMP-10): once,
    // for the whole bundle, with no per-row decoding note beside it.
    void expectNewerVersionBannerOnly(AppLocalizations l10n) {
      expect(
        find.byKey(const ValueKey('import-batch-warnings')),
        findsOneWidget,
      );
      expect(find.text(l10n.importIssueArchiveNewerSchema), findsOneWidget);
      expect(find.text(l10n.importIssueArchiveReadWarning), findsNothing);
    }

    testWidgets('a dance + program bundle from a newer version shows the '
        'update-first banner once', (tester) async {
      final l10n = lookupAppLocalizations(const Locale('en'));
      final repos = openTestRepositories();

      await pumpShared(
        tester,
        repos,
        newerBundleFor(danceProgramVenueArchive()),
      );

      expect(find.byKey(const ValueKey('import-row-0')), findsOneWidget);
      expectNewerVersionBannerOnly(l10n);
    });

    testWidgets('a programs-only bundle from a newer version shows the '
        'update-first banner', (tester) async {
      final l10n = lookupAppLocalizations(const Locale('en'));
      final repos = openTestRepositories();
      final archive = CompendiumArchive(
        exportedAt: DateTime.utc(2026, 7, 15),
        programs: [
          Program(
            id: 'p1',
            title: 'Announcements Only',
            slots: [ProgramSlot(id: 's1', position: 0, text: 'Welcome')],
            createdAt: DateTime.utc(2026, 4, 1),
            updatedAt: DateTime.utc(2026, 4, 1),
          ),
        ],
      );

      await pumpShared(tester, repos, newerBundleFor(archive));

      expect(find.byKey(const ValueKey('import-row-0')), findsNothing);
      expectNewerVersionBannerOnly(l10n);
    });

    testWidgets('a bundle from this version shows no banner', (tester) async {
      final repos = openTestRepositories();

      await pumpShared(tester, repos, bundleFor(danceProgramVenueArchive()));

      expect(find.byKey(const ValueKey('import-batch-warnings')), findsNothing);
    });

    // INTAKE-2: a shared field whose key is the caller's but whose type
    // differs used to fail the whole import at commit with a generic error.
    // Review now says where its values will go, and Import puts them in a new
    // `<key>_2` field (maintainer decisions, 2026-10-29 and its round 2).
    testWidgets('a custom field that differs from the caller\'s is noted in '
        'review, then imported under <key>_2', (tester) async {
      final l10n = lookupAppLocalizations(const Locale('en'));
      final repos = openTestRepositories();
      expect(
        await repos.customFieldDefs.upsert(
          CustomFieldDef(
            id: 'local-tempo',
            key: 'tempo',
            label: 'My tempo',
            type: CustomFieldType.text,
          ),
        ),
        'local-tempo',
      );
      expect(
        await repos.customFieldDefs.upsert(
          CustomFieldDef(
            id: 'local-card',
            key: 'card',
            label: 'Card',
            type: CustomFieldType.choice,
            choices: const ['A'],
          ),
        ),
        'local-card',
      );
      final archive = CompendiumArchive(
        exportedAt: DateTime.utc(2026, 7, 15),
        dances: [
          Dance(
            id: 'd1',
            title: 'Shared Reel',
            customFields: [CustomFieldValue(fieldId: 'f1', value: 120)],
            createdAt: DateTime.utc(2026, 1, 1),
            updatedAt: DateTime.utc(2026, 1, 1),
          ),
        ],
        customFields: [
          CustomFieldDef(
            id: 'f1',
            key: 'tempo',
            label: 'Tempo',
            type: CustomFieldType.number,
          ),
          CustomFieldDef(
            id: 'f2',
            key: 'card',
            label: 'Card',
            type: CustomFieldType.choice,
            choices: const ['A', 'B'],
          ),
        ],
      );
      final note = l10n.importIssueArchiveCustomFieldKeyConflict(
        'My tempo',
        'tempo_2',
      );
      // Same code, other field: a bullet of its own, not folded into the
      // first.
      final cardNote = l10n.importIssueArchiveCustomFieldKeyConflict(
        'Card',
        'card_2',
      );

      await pumpShared(tester, repos, bundleFor(archive));

      expect(
        find.byKey(const ValueKey('import-batch-warnings')),
        findsOneWidget,
      );
      expect(find.text('• $note'), findsOneWidget);
      expect(find.text('• $cardNote'), findsOneWidget);
      expect(await repos.customFieldDefs.listAll(), hasLength(2));

      await tester.tap(find.byKey(const ValueKey('import-commit-button')));
      await tester.pumpAndSettle();

      expect(find.text(l10n.importReviewImportError), findsNothing);
      expect(
        find.byKey(const ValueKey('import-result-dialog')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('import-result-dialog')),
          matching: find.text('• $note'),
        ),
        findsOneWidget,
      );
      final value = (await repos.dances.listAll()).single.customFields.single;
      expect(value.value, 120);
      expect(
        (await repos.customFieldDefs.getById(value.fieldId))!.key,
        'tempo_2',
      );
      final local = (await repos.customFieldDefs.getById('local-tempo'))!;
      expect(local.type, CustomFieldType.text);
      expect(local.label, 'My tempo');
    });

    testWidgets(
      'lands directly on the review list and commits NOTHING until Import',
      (tester) async {
        final repos = openTestRepositories();

        await pumpShared(tester, repos, bundleFor(danceProgramVenueArchive()));

        // Skipped the manual input phase — straight to the review/consent list.
        expect(
          find.byKey(const ValueKey('import-review-list')),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('import-row-0')), findsOneWidget);
        expect(find.text('Shared Reel'), findsOneWidget);

        // The untrusted bundle has written nothing before the user confirms.
        expect(await repos.dances.listAll(), isEmpty);
        expect(await repos.programs.listAll(), isEmpty);
        expect(await repos.venues.listAll(), isEmpty);
      },
    );

    testWidgets(
      'Import commits dances + programs + venues via the archive importer, '
      'and shows the same result summary as any other import',
      (tester) async {
        final repos = openTestRepositories();

        await pumpShared(tester, repos, bundleFor(danceProgramVenueArchive()));

        await tester.tap(find.byKey(const ValueKey('import-commit-button')));
        await tester.pumpAndSettle();

        // The whole archive committed — not just the dance.
        final dances = await repos.dances.listAll();
        expect(dances.map((d) => d.title), contains('Shared Reel'));
        expect(await repos.programs.listAll(), hasLength(1));
        expect(await repos.venues.listAll(), hasLength(1));

        // INTAKE-6: one summary for every route, which says what each dance
        // row did and what the programs did, not one count of every entity.
        final l10n = lookupAppLocalizations(const Locale('en'));
        expect(
          find.byKey(const ValueKey('import-result-dialog')),
          findsOneWidget,
        );
        expect(find.text(l10n.importReviewSummaryCreated(1)), findsOneWidget);
        expect(find.text(l10n.importReviewSummaryPrograms(1)), findsOneWidget);
        expect(find.text(l10n.importReviewUndoWithPrograms), findsOneWidget);
      },
    );

    // INTAKE-1, scenario B: a second shared program that uses a dance from
    // the first plans that dance as a re-import, which defaults to Skip. The
    // new program's slot must link to the dance already here.
    testWidgets('a second shared program links its slot to a dance received '
        'before, which defaults to Skip', (tester) async {
      final repos = openTestRepositories();
      await pumpShared(tester, repos, bundleFor(danceProgramVenueArchive()));
      await tester.tap(find.byKey(const ValueKey('import-commit-button')));
      await tester.pumpAndSettle();
      final reel = (await repos.dances.listAll()).single;

      final secondProgram = CompendiumArchive(
        exportedAt: DateTime.utc(2026, 7, 20),
        // A newer title, so the dance would visibly change were it written.
        dances: [sharedDance('d1', 'Shared Reel (revised)')],
        programs: [
          Program(
            id: 'p2',
            title: 'Summer Social',
            slots: [ProgramSlot(id: 's9', position: 0, danceId: 'd1')],
            createdAt: DateTime.utc(2026, 5, 1),
            updatedAt: DateTime.utc(2026, 5, 1),
          ),
        ],
      );
      await tester.pumpWidget(const SizedBox.shrink());
      await pumpShared(tester, repos, bundleFor(secondProgram));
      await tester.tap(find.byKey(const ValueKey('import-commit-button')));
      await tester.pumpAndSettle();

      final summer = (await repos.programs.listAll()).singleWhere(
        (p) => p.title == 'Summer Social',
      );
      expect(summer.slots.single.danceId, reel.id);
      expect(summer.slots.single.text, isNull);
      // Skip still leaves the dance as it is.
      expect((await repos.dances.listAll()).single.title, 'Shared Reel');
    });

    testWidgets(
      'a dance that fails to import is listed in the result, not counted as a '
      'success',
      (tester) async {
        final repos = openTestRepositories();
        // A commit failure is recorded on its record rather than thrown, so
        // the rest of the file still imports.
        await repos.db.customStatement(
          'CREATE TRIGGER boom BEFORE INSERT ON dances '
          "WHEN NEW.title = 'Doomed Reel' BEGIN SELECT RAISE(ABORT, 'boom'); END",
        );
        final archive = danceProgramVenueArchive();
        await pumpShared(
          tester,
          repos,
          bundleFor(
            CompendiumArchive(
              exportedAt: archive.exportedAt,
              dances: [...archive.dances, sharedDance('d2', 'Doomed Reel')],
              programs: archive.programs,
              venues: archive.venues,
            ),
          ),
        );

        await tester.tap(find.byKey(const ValueKey('import-commit-button')));
        await tester.pumpAndSettle();

        expect((await repos.dances.listAll()).map((d) => d.title), [
          'Shared Reel',
        ]);
        final l10n = lookupAppLocalizations(const Locale('en'));
        // One dance and one program imported; one dance failed.
        expect(find.text(l10n.importReviewSummaryCreated(1)), findsOneWidget);
        expect(find.text(l10n.importReviewSummaryPrograms(1)), findsOneWidget);
        expect(find.text(l10n.importReviewRecordsFailed(1)), findsOneWidget);
      },
    );

    // INTAKE-6: settings.md says default import tags apply from the import
    // screen; a shared file reached it and was not tagged.
    testWidgets('the default import tags go on the dances a shared file '
        'creates', (tester) async {
      final repos = openTestRepositories();
      final tagId = await repos.tags.upsert(
        Tag(id: 'mine', name: 'From friends'),
      );
      await repos.settings.set(
        kDefaultImportTagNamesKey,
        encodeDefaultImportTagNames(['From friends']),
      );
      await pumpShared(tester, repos, bundleFor(danceProgramVenueArchive()));

      await tester.tap(find.byKey(const ValueKey('import-commit-button')));
      await tester.pumpAndSettle();

      expect((await repos.dances.listAll()).single.tagIds, [tagId]);
    });

    // Added to F13 from #1979: the commit's notes were recorded and never
    // shown.
    testWidgets('the result lists the notes the commit raised: a related '
        'link left out, and a program slot whose dance is not here', (
      tester,
    ) async {
      final repos = openTestRepositories();
      final l10n = lookupAppLocalizations(const Locale('en'));
      final archive = CompendiumArchive(
        exportedAt: DateTime.utc(2026, 7, 15),
        dances: [
          Dance(
            id: 'd1',
            title: 'Shared Reel',
            links: [
              DanceLink(
                id: 'l1',
                kind: LinkKind.relatedDance,
                targetDanceId: 'not-in-the-file',
              ),
            ],
            createdAt: DateTime.utc(2026, 1, 1),
            updatedAt: DateTime.utc(2026, 1, 1),
          ),
        ],
        programs: [
          Program(
            id: 'p1',
            title: 'Shared Spring Fling',
            slots: [
              ProgramSlot(id: 's1', position: 0, danceId: 'd1'),
              ProgramSlot(id: 's2', position: 1, danceId: 'not-here-either'),
            ],
            createdAt: DateTime.utc(2026, 4, 1),
            updatedAt: DateTime.utc(2026, 4, 1),
          ),
        ],
      );
      await pumpShared(tester, repos, bundleFor(archive));

      await tester.tap(find.byKey(const ValueKey('import-commit-button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('import-notes')), findsOneWidget);
      expect(
        find.text('• ${l10n.importIssueRelatedDanceUnresolved}'),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('import-program-notes')),
        findsOneWidget,
      );
      expect(
        find.text('• ${l10n.importIssueProgramUnresolvedDance}'),
        findsOneWidget,
      );
    });

    testWidgets(
      '#880: after Try another edits share-target text, Import commits the edit',
      (tester) async {
        final repos = openTestRepositories();
        var planAttempts = 0;
        final editedArchive = CompendiumArchive(
          exportedAt: DateTime.utc(2026, 7, 15),
          dances: [sharedDance('d2', 'Edited Reel')],
          programs: [
            Program(
              id: 'p2',
              title: 'Edited Dance Party',
              venueId: 'v2',
              slots: [ProgramSlot(id: 's2', position: 0, danceId: 'd2')],
              createdAt: DateTime.utc(2026, 4, 2),
              updatedAt: DateTime.utc(2026, 4, 2),
            ),
          ],
          venues: [Venue(id: 'v2', name: 'Edited Hall')],
        );

        await pumpShared(
          tester,
          repos,
          bundleFor(danceProgramVenueArchive()),
          adapterFactory: () =>
              planAttempts++ == 0 ? _FailingAdapter() : GenericJsonAdapter(),
        );

        expect(find.text("Couldn't read the import"), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('import-back-to-input')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('import-paste-field')),
          encodeArchive(editedArchive),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('import-continue')));
        await tester.pumpAndSettle();

        expect(find.text('Edited Reel'), findsOneWidget);
        expect(find.text('Shared Reel'), findsNothing);

        await tester.tap(find.byKey(const ValueKey('import-commit-button')));
        await tester.pumpAndSettle();

        final dances = await repos.dances.listAll();
        final programs = await repos.programs.listAll();
        final venues = await repos.venues.listAll();
        expect(dances.map((d) => d.title), contains('Edited Reel'));
        expect(dances.map((d) => d.title), isNot(contains('Shared Reel')));
        expect(programs.map((p) => p.title), contains('Edited Dance Party'));
        expect(
          programs.map((p) => p.title),
          isNot(contains('Shared Spring Fling')),
        );
        expect(venues.map((v) => v.name), contains('Edited Hall'));
        expect(venues.map((v) => v.name), isNot(contains('The Grange Hall')));
      },
    );

    testWidgets(
      'A08: decoded metadata categories reconcile with the file total',
      (tester) async {
        final repos = openTestRepositories();
        final base = danceProgramVenueArchive();
        final archive = decodeArchive(
          encodeArchive(
            CompendiumArchive(
              exportedAt: base.exportedAt,
              dances: base.dances,
              programs: base.programs,
              venues: base.venues,
              choreographers: [Choreographer(id: 'a1', name: 'Author')],
              difficultyLevels: [
                DifficultyLevel(id: 'l1', label: 'Level', position: 0),
              ],
              publishedSources: [PublishedSource(id: 'b1', title: 'Book')],
              customFields: [
                CustomFieldDef(
                  id: 'f1',
                  key: 'field',
                  label: 'Field',
                  type: CustomFieldType.text,
                ),
              ],
              tags: [Tag(id: 't1', name: 'Tag')],
            ),
          ),
        ).archive;
        expect(compendiumArchiveEntityCount(archive), 8);
        await pumpShared(tester, repos, bundleFor(archive));
        expect(find.text('In this file · 8 items'), findsOneWidget);
        expect(
          find.text(
            '1 dance · 1 author · 1 program · 1 venue · '
            '1 difficulty level · 1 published source · 1 custom field · 1 tag',
          ),
          findsOneWidget,
        );
      },
    );

    for (final language in ['en', 'da', 'de', 'fr', 'ja', 'nl']) {
      testWidgets(
        'A08: narrow large-text $language programs-only footer and status fit',
        (tester) async {
          final repos = openTestRepositories();
          final gate = Completer<void>();
          final locale = Locale(language);
          final l10n = lookupAppLocalizations(locale);
          final base = danceProgramVenueArchive();
          final archive = CompendiumArchive(
            exportedAt: base.exportedAt,
            programs: base.programs,
            venues: base.venues,
          );
          await pumpShared(
            tester,
            repos,
            bundleFor(archive),
            locale: locale,
            size: const Size(320, 1100),
            textScale: 1.8,
            runWrite: <T>(operation) async {
              await gate.future;
              return operation();
            },
          );
          expect(find.text(l10n.importReviewWillImport(0, 0)), findsOneWidget);
          expect(
            find.text(l10n.importReviewWillImportPrograms(1)),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
          final button = find.byKey(const ValueKey('import-commit-button'));
          expect(tester.getRect(button).right, lessThanOrEqualTo(320));
          expect(tester.getRect(button).bottom, lessThanOrEqualTo(1100));
          await tester.tap(button);
          await tester.pump();
          expect(find.text(l10n.sharedImportSaving), findsOneWidget);
          expect(tester.takeException(), isNull);
          gate.complete();
          await tester.pumpAndSettle();
          expect(find.text(l10n.sharedImportSaving), findsNothing);
          expect(await repos.dances.listAll(), isEmpty);
          expect(await repos.programs.listAll(), hasLength(1));
        },
      );
    }

    testWidgets(
      'A08: shared commit failure removes live status and allows retry',
      (tester) async {
        final repos = openTestRepositories();
        final gate = Completer<void>();
        var calls = 0;
        await pumpShared(
          tester,
          repos,
          bundleFor(danceProgramVenueArchive()),
          runWrite: <T>(operation) async {
            calls++;
            if (calls == 1) {
              await gate.future;
              throw StateError('Test writer lifecycle failure');
            }
            return operation();
          },
        );
        await tester.tap(find.byKey(const ValueKey('import-commit-button')));
        await tester.pump();
        expect(find.text('Saving the shared collection…'), findsOneWidget);
        gate.complete();
        await tester.pumpAndSettle();
        expect(find.text('Saving the shared collection…'), findsNothing);
        expect(
          find.byKey(const ValueKey('import-commit-error')),
          findsOneWidget,
        );
        expect(await repos.dances.listAll(), isEmpty);
        expect(await repos.programs.listAll(), isEmpty);
        ScaffoldMessenger.of(
          tester.element(find.byKey(const ValueKey('import-commit-button'))),
        ).removeCurrentSnackBar();
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('import-commit-button')));
        await tester.pumpAndSettle();
        expect(calls, 2);
        expect(await repos.programs.listAll(), hasLength(1));
      },
    );

    testWidgets(
      'A08: file contents stay distinct from skipped dance and program work',
      (tester) async {
        final repos = openTestRepositories();
        await pumpShared(tester, repos, bundleFor(danceProgramVenueArchive()));
        expect(find.text('In this file · 3 items'), findsOneWidget);
        expect(find.text('1 dance · 1 program · 1 venue'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('import-row-0-skip')));
        await tester.pumpAndSettle();
        expect(find.text('Will import: 0 dances (of 1)'), findsOneWidget);
        expect(find.text('1 dance skipped'), findsOneWidget);
        expect(find.text('Programs to import: 1 program'), findsOneWidget);
        expect(find.text('In this file · 3 items'), findsOneWidget);
      },
    );

    testWidgets(
      'A08: pending shared commit announces honest status until success',
      (tester) async {
        final gate = _CommitGate();
        final repos = CompendiumRepositories(
          openWidgetTestDatabase(
            executor: NativeDatabase.memory().interceptWith(gate),
          ),
          contraTaxonomy,
        );
        var writes = 0;
        await pumpShared(
          tester,
          repos,
          bundleFor(danceProgramVenueArchive()),
          runWrite: <T>(operation) {
            writes++;
            return operation();
          },
        );
        final commitGate = Completer<void>();
        gate.arm(commitGate);
        final commit = tester
            .widget<FilledButton>(
              find.byKey(const ValueKey('import-commit-button')),
            )
            .onPressed!;
        commit();
        commit();
        await tester.pump();
        final status = find.text('Saving the shared collection…');
        expect(status, findsOneWidget);
        expect(
          tester
              .widget<Semantics>(
                find
                    .ancestor(of: status, matching: find.byType(Semantics))
                    .first,
              )
              .properties
              .liveRegion,
          isTrue,
        );
        expect(
          find.byKey(const ValueKey('import-commit-button')),
          findsNothing,
        );
        commitGate.complete();
        await tester.pumpAndSettle();
        expect(status, findsNothing);
        expect(await repos.dances.listAll(), hasLength(1));
        expect(await repos.programs.listAll(), hasLength(1));
        expect(
          writes,
          1,
          reason: 'repeated activation must not start a writer',
        );
        expect(find.byKey(const ValueKey('import-commit-error')), findsNothing);
      },
    );

    testWidgets(
      'a bundle above the soft cap shows the warning yet still imports; '
      'at or below the cap shows no warning',
      (tester) async {
        final repos = openTestRepositories();

        final base = danceProgramVenueArchive();
        final archive = CompendiumArchive(
          exportedAt: base.exportedAt,
          dances: base.dances,
          programs: base.programs,
          venues: base.venues,
          tags: [for (var i = 0; i < 498; i++) Tag(id: 't$i', name: 'Tag $i')],
        );
        await pumpShared(
          tester,
          repos,
          bundleFor(decodeArchive(encodeArchive(archive)).archive),
        );
        expect(find.text('In this file · 501 items'), findsOneWidget);
        expect(
          find.text('1 dance · 1 program · 1 venue · 498 tags'),
          findsOneWidget,
        );

        expect(
          find.byKey(const ValueKey('import-soft-cap-warning')),
          findsOneWidget,
        );
        // Soft, not a block: the Import button is still enabled and works.
        final button = tester.widget<FilledButton>(
          find.byKey(const ValueKey('import-commit-button')),
        );
        expect(button.onPressed, isNotNull);

        await tester.tap(find.byKey(const ValueKey('import-commit-button')));
        await tester.pumpAndSettle();
        expect(await repos.programs.listAll(), hasLength(1));
      },
    );

    testWidgets('exactly at the soft cap (500) shows no warning', (
      tester,
    ) async {
      final repos = openTestRepositories();
      final base = danceProgramVenueArchive();
      final archive = CompendiumArchive(
        exportedAt: base.exportedAt,
        dances: base.dances,
        programs: base.programs,
        venues: base.venues,
        tags: [for (var i = 0; i < 497; i++) Tag(id: 't$i', name: 'Tag $i')],
      );

      await pumpShared(
        tester,
        repos,
        bundleFor(decodeArchive(encodeArchive(archive)).archive),
      );
      expect(find.text('In this file · 500 items'), findsOneWidget);

      expect(
        find.byKey(const ValueKey('import-soft-cap-warning')),
        findsNothing,
      );
    });

    testWidgets('the Undo removes EXACTLY the imported batch, leaving '
        'pre-existing rows untouched', (tester) async {
      final repos = openTestRepositories();
      // A pre-existing dance the user already had — the undo must not touch it.
      await repos.dances.create(sharedDance('keeper', 'Keeper Jig'));

      await pumpShared(tester, repos, bundleFor(danceProgramVenueArchive()));

      await tester.tap(find.byKey(const ValueKey('import-commit-button')));
      await tester.pumpAndSettle();

      // Imported alongside the keeper.
      expect(await repos.dances.listAll(), hasLength(2));
      expect(await repos.programs.listAll(), hasLength(1));
      expect(await repos.venues.listAll(), hasLength(1));

      // Undo the batch.
      await tester.tap(find.byKey(const ValueKey('import-undo-button')));
      await tester.pumpAndSettle();

      // Precisely the imported batch is gone; the pre-existing row remains.
      final remaining = await repos.dances.listAll();
      expect(remaining, hasLength(1));
      expect(remaining.single.title, 'Keeper Jig');
      expect(await repos.programs.listAll(), isEmpty);
      expect(await repos.venues.listAll(), isEmpty);
    });

    // The Undo is a dialog button now, which stays up while the undo runs; a
    // second tap must not start a second undo of the same import.
    testWidgets('Undo is disabled while it runs', (tester) async {
      final gate = _CommitGate();
      final repos = CompendiumRepositories(
        openWidgetTestDatabase(
          executor: NativeDatabase.memory().interceptWith(gate),
        ),
        contraTaxonomy,
      );
      await pumpShared(tester, repos, bundleFor(danceProgramVenueArchive()));
      await tester.tap(find.byKey(const ValueKey('import-commit-button')));
      await tester.pumpAndSettle();

      final undoGate = Completer<void>();
      gate.arm(undoGate);
      await tester.tap(find.byKey(const ValueKey('import-undo-button')));
      await tester.pump();
      expect(
        tester
            .widget<TextButton>(
              find.byKey(const ValueKey('import-undo-button')),
            )
            .onPressed,
        isNull,
      );

      undoGate.complete();
      await tester.pumpAndSettle();
      expect(await repos.dances.listAll(), isEmpty);
      expect(await repos.programs.listAll(), isEmpty);
    });

    testWidgets('a failed Undo says so and can be tried again', (tester) async {
      final repos = openTestRepositories();
      await pumpShared(tester, repos, bundleFor(danceProgramVenueArchive()));
      await tester.tap(find.byKey(const ValueKey('import-commit-button')));
      await tester.pumpAndSettle();
      // The undo's first write fails.
      await repos.db.customStatement(
        'CREATE TRIGGER boom BEFORE DELETE ON programs '
        "BEGIN SELECT RAISE(ABORT, 'boom'); END",
      );

      await tester.tap(find.byKey(const ValueKey('import-undo-button')));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('import-undo-failed')), findsOneWidget);
      expect(
        tester
            .widget<TextButton>(
              find.byKey(const ValueKey('import-undo-button')),
            )
            .onPressed,
        isNotNull,
      );

      await repos.db.customStatement('DROP TRIGGER boom');
      await tester.tap(find.byKey(const ValueKey('import-undo-button')));
      await tester.pumpAndSettle();
      expect(await repos.programs.listAll(), isEmpty);
    });

    testWidgets(
      'Done closes the result and keeps the import, as on every other route',
      (tester) async {
        final repos = openTestRepositories();

        await pumpShared(tester, repos, bundleFor(danceProgramVenueArchive()));

        await tester.tap(find.byKey(const ValueKey('import-commit-button')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('import-done-button')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('import-result-dialog')),
          findsNothing,
        );
        // Undo never fired, so the committed batch is retained.
        expect(await repos.programs.listAll(), hasLength(1));
        expect(await repos.dances.listAll(), hasLength(1));
      },
    );

    testWidgets(
      'suppresses the per-row Edit affordance so nothing writes before the '
      'batch Import consent',
      (tester) async {
        final repos = openTestRepositories();

        await pumpShared(tester, repos, bundleFor(danceProgramVenueArchive()));

        // The dance row renders, but its one-click Edit (which would commit that
        // dance immediately, outside the batch Undo) is gone on the share path.
        expect(find.byKey(const ValueKey('import-row-0')), findsOneWidget);
        expect(find.byKey(const ValueKey('import-row-0-edit')), findsNothing);
      },
    );

    testWidgets(
      'share-target custom difficulty survives planning before bulk commit',
      (tester) async {
        final repos = openTestRepositories();
        final level = DifficultyLevel(
          id: 'share-target-workshop',
          label: 'Workshop',
          position: 3,
        );
        final archive = CompendiumArchive(
          exportedAt: DateTime.utc(2026, 7, 15),
          schemaVersion: archiveSchemaVersionDifficultyLevels,
          difficultyLevels: [level],
          dances: [
            Dance(
              id: 'share-target-dance',
              title: 'Share Target Workshop Dance',
              difficultyLevelId: level.id,
              createdAt: DateTime.utc(2026, 1, 1),
              updatedAt: DateTime.utc(2026, 1, 1),
            ),
          ],
        );

        await pumpShared(tester, repos, bundleFor(archive));
        expect(find.byKey(const ValueKey('import-row-0-edit')), findsNothing);
        await tester.tap(find.byKey(const ValueKey('import-commit-button')));
        await tester.pumpAndSettle();

        expect(
          (await repos.dances.listAll()).single.difficultyLevelId,
          level.id,
        );
        expect(await repos.difficultyLevels.getById(level.id), level);
      },
    );

    testWidgets(
      'a program-only bundle (no dances) can still be imported with consent',
      (tester) async {
        final repos = openTestRepositories();

        // A valid bundle carrying a program of only free-text slots and no
        // dances — intake accepts it, and the pre-#432 path imported it, so the
        // consent screen must still offer an Import.
        final archive = CompendiumArchive(
          exportedAt: DateTime.utc(2026, 7, 15),
          programs: [
            Program(
              id: 'p1',
              title: 'Announcements Night',
              slots: [ProgramSlot(id: 's1', position: 0, text: 'Welcome!')],
              createdAt: DateTime.utc(2026, 4, 1),
              updatedAt: DateTime.utc(2026, 4, 1),
            ),
          ],
        );

        await pumpShared(tester, repos, bundleFor(archive));

        // Lands on the review list with an enabled Import and no dance rows —
        // not the dead-end "no dances" message — and writes nothing yet.
        expect(
          find.byKey(const ValueKey('import-review-list')),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('import-row-0')), findsNothing);
        final button = tester.widget<FilledButton>(
          find.byKey(const ValueKey('import-commit-button')),
        );
        expect(button.onPressed, isNotNull);
        expect(await repos.programs.listAll(), isEmpty);

        await tester.tap(find.byKey(const ValueKey('import-commit-button')));
        await tester.pumpAndSettle();

        expect(await repos.programs.listAll(), hasLength(1));
        expect(await repos.dances.listAll(), isEmpty);
        expect(
          find.byKey(const ValueKey('import-summary-Programs')),
          findsOneWidget,
        );
      },
    );

    // ── Issue #869: Import gating when all dances are skipped ────────────────

    testWidgets(
      '#869: skipping every dance still enables Import when the bundle carries '
      'a program (share-target path)',
      (tester) async {
        final repos = openTestRepositories();

        await pumpShared(tester, repos, bundleFor(danceProgramVenueArchive()));

        // Set the one dance row to Skip — now importable == 0.
        await tester.tap(find.byKey(const ValueKey('import-row-0-skip')));
        await tester.pumpAndSettle();

        // Import must still be enabled: the program will be written regardless
        // of how dance rows are dispositioned.
        final button = tester.widget<FilledButton>(
          find.byKey(const ValueKey('import-commit-button')),
        );
        expect(button.onPressed, isNotNull);

        // The programs label must be present to satisfy the acceptance criterion
        // that the label cannot read "0 of 1" beside an enabled button without
        // indicating the program.
        expect(
          find.byKey(const ValueKey('import-programs-label')),
          findsOneWidget,
        );

        // Committing writes the program but not the skipped dance.
        await tester.tap(find.byKey(const ValueKey('import-commit-button')));
        await tester.pumpAndSettle();

        expect(await repos.programs.listAll(), hasLength(1));
        expect(await repos.dances.listAll(), isEmpty);
      },
    );

    testWidgets(
      '#869: skipping every dance keeps Import disabled when the bundle has no '
      'program — nothing to write',
      (tester) async {
        final repos = openTestRepositories();

        // Dance-only archive: no programs, so skipping the dance leaves nothing
        // to import.
        final archive = CompendiumArchive(
          exportedAt: DateTime.utc(2026, 7, 15),
          dances: [
            Dance(
              id: 'd1',
              title: 'Skip Jig',
              createdAt: DateTime.utc(2026, 1, 1),
              updatedAt: DateTime.utc(2026, 1, 1),
            ),
          ],
        );
        await pumpShared(tester, repos, bundleFor(archive));

        // Set the one dance row to Skip.
        await tester.tap(find.byKey(const ValueKey('import-row-0-skip')));
        await tester.pumpAndSettle();

        // importable == 0 and no programs → button must stay disabled.
        final button = tester.widget<FilledButton>(
          find.byKey(const ValueKey('import-commit-button')),
        );
        expect(button.onPressed, isNull);
      },
    );

    testWidgets(
      '#869: programs label is shown on the common path (dances selected, bundle '
      'carries a program)',
      (tester) async {
        final repos = openTestRepositories();

        // Leave default choices — dance is set to Import.
        await pumpShared(tester, repos, bundleFor(danceProgramVenueArchive()));

        // Import is enabled (existing behaviour).
        final button = tester.widget<FilledButton>(
          find.byKey(const ValueKey('import-commit-button')),
        );
        expect(button.onPressed, isNotNull);

        // Programs label is also shown on the common path, not only in the
        // all-dances-skipped edge case.
        expect(
          find.byKey(const ValueKey('import-programs-label')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'embedded: the Close button is disabled while committing so a mid-commit '
      'close cannot strand the imported data',
      (tester) async {
        // A gate-wrapped in-memory DB lets us hold the commit open in the
        // `committing` phase long enough to inspect the guarded Close button.
        final gate = _CommitGate();
        final repos = CompendiumRepositories(
          openWidgetTestDatabase(
            executor: NativeDatabase.memory().interceptWith(gate),
          ),
          contraTaxonomy,
        );
        var closed = 0;
        await tester.binding.setSurfaceSize(const Size(1000, 1600));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        // Embedded (onClose provided): the leading Close invokes onClose
        // directly, which PopScope does NOT intercept — so it must be disabled
        // mid-commit or it would unmount the screen and strand the write.
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: testLocalizationsDelegates,
            supportedLocales: testSupportedLocales,
            home: RepositoriesScope(
              repositories: repos,
              child: ImportReviewScreen(
                sources: [
                  ImportSource(
                    kind: ImportSourceKind.genericJson,
                    adapterFactory: GenericJsonAdapter.new,
                  ),
                ],
                sharedBundle: bundleFor(danceProgramVenueArchive()),
                onClose: () => closed++,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        IconButton closeButton() => tester.widget<IconButton>(
          find.byKey(const ValueKey('import-close')),
        );
        // Enabled while reviewing.
        expect(closeButton().onPressed, isNotNull);

        // Arm the gate, then begin the commit: the first write blocks, so the
        // screen stays in its committing phase until we release the gate.
        final commitGate = Completer<void>();
        gate.arm(commitGate);
        await tester.tap(find.byKey(const ValueKey('import-commit-button')));
        await tester.pump();
        expect(find.byKey(const ValueKey('import-committing')), findsOneWidget);
        // Guarded: Close is disabled mid-commit, mirroring the PopScope.
        expect(closeButton().onPressed, isNull);
        expect(closed, 0);

        // Release the gate: the commit finishes and the data lands. Done on
        // the result fires onClose exactly once — nothing stranded.
        commitGate.complete();
        await tester.pumpAndSettle();
        expect(await repos.dances.listAll(), hasLength(1));
        expect(await repos.programs.listAll(), hasLength(1));
        expect(await repos.venues.listAll(), hasLength(1));
        expect(closed, 0);
        await tester.tap(find.byKey(const ValueKey('import-done-button')));
        await tester.pumpAndSettle();
        expect(closed, 1);
      },
    );

    testWidgets('Back during review asks first; Keep reviewing stays', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await pumpShared(tester, repos, bundleFor(danceProgramVenueArchive()));
      expect(
        find.byKey(const ValueKey('import-commit-button')),
        findsOneWidget,
      );

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('import-leave-dialog')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('discard-cancel')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('import-leave-dialog')), findsNothing);
      expect(
        find.byKey(const ValueKey('import-commit-button')),
        findsOneWidget,
      );
      expect(await repos.dances.listAll(), isEmpty);
    });

    testWidgets('Back during review, then Discard, leaves with nothing '
        'imported', (tester) async {
      final repos = openTestRepositories();
      await pumpShared(tester, repos, bundleFor(danceProgramVenueArchive()));

      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('discard-confirm')));
      await tester.pumpAndSettle();

      expect(find.byType(ImportReviewScreen), findsNothing);
      expect(await repos.dances.listAll(), isEmpty);
    });

    testWidgets('embedded system back during review asks, then closes the '
        'pane and not the route', (tester) async {
      final repos = openTestRepositories();
      var closed = 0;
      await tester.binding.setSurfaceSize(const Size(1000, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: RepositoriesScope(
            repositories: repos,
            child: ImportReviewScreen(
              sources: [
                ImportSource(
                  kind: ImportSourceKind.genericJson,
                  adapterFactory: GenericJsonAdapter.new,
                ),
              ],
              sharedBundle: bundleFor(danceProgramVenueArchive()),
              onClose: () => closed++,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      unawaited(navigator.maybePop());
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('import-leave-dialog')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('discard-confirm')));
      await tester.pumpAndSettle();

      expect(closed, 1);
      expect(find.byType(ImportReviewScreen), findsOneWidget);
    });

    testWidgets(
      'a review that is not the showing destination does not intercept '
      'back',
      (tester) async {
        final repos = openTestRepositories();
        await tester.binding.setSurfaceSize(const Size(1000, 1600));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: testLocalizationsDelegates,
            supportedLocales: testSupportedLocales,
            home: RepositoriesScope(
              repositories: repos,
              child: ImportReviewScreen(
                sources: [
                  ImportSource(
                    kind: ImportSourceKind.genericJson,
                    adapterFactory: GenericJsonAdapter.new,
                  ),
                ],
                sharedBundle: bundleFor(danceProgramVenueArchive()),
                onClose: () {},
                isActive: false,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('import-commit-button')),
          findsOneWidget,
        );

        await tester.state<NavigatorState>(find.byType(Navigator)).maybePop();
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('import-leave-dialog')), findsNothing);
      },
    );

    testWidgets('embedded Close during review asks first', (tester) async {
      final repos = openTestRepositories();
      var closed = 0;
      await tester.binding.setSurfaceSize(const Size(1000, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: RepositoriesScope(
            repositories: repos,
            child: ImportReviewScreen(
              sources: [
                ImportSource(
                  kind: ImportSourceKind.genericJson,
                  adapterFactory: GenericJsonAdapter.new,
                ),
              ],
              sharedBundle: bundleFor(danceProgramVenueArchive()),
              onClose: () => closed++,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('import-close')));
      await tester.pumpAndSettle();
      expect(closed, 0);
      await tester.tap(find.byKey(const ValueKey('discard-cancel')));
      await tester.pumpAndSettle();
      expect(closed, 0);

      await tester.tap(find.byKey(const ValueKey('import-close')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('discard-confirm')));
      await tester.pumpAndSettle();
      expect(closed, 1);
    });
  });

  // ──────────────────────────────────────────────────────────────────────────
  // Manual picker + .ccshare containing programs (issue #852)
  // ──────────────────────────────────────────────────────────────────────────
  //
  // Regression guard: a .ccshare bundle containing programs must NOT silently
  // drop the programs when imported via the manual file picker. The picker path
  // must route through CompendiumArchiveImporter (dances + programs + venues),
  // the same path the OS share-target uses.
  //
  // Falsification targets differ by test:
  // - Most tests (routing, undo, dance-only scope guard): revert this fix.
  //   With the fix reverted the picker routes through GenericJsonAdapter
  //   (dance-only), the program is never committed, and the assertions on
  //   repos.programs.listAll() fail.
  // - The staleness test (overwrite paste field with dance-only payload): mutate-out
  //   _refreshPickedBundle's bundle-detection logic so it always leaves
  //   _cachedPickedBundle null. The hazard is that _commit could route on a
  //   stale cache; the mutate-out restores that path. A revert is wrong here
  //   because the hazard only exists in code introduced by this PR.
  // - The harmless-edit test (trailing-newline edit keeps programs): also
  //   mutate-out. With plan-time detection, a harmless edit to an archive
  //   re-decodes and keeps the bundle — but a stale-equality check (the round-3
  //   approach) would drop it. Mutate-out restores that stale check.

  group('manual picker with .ccshare containing programs (issue #852)', () {
    // A minimal archive with one dance, one program referencing it, and one
    // venue — exactly the round-trip bundle a share produces.
    CompendiumArchive pickerArchive() => CompendiumArchive(
      exportedAt: DateTime.utc(2026, 7, 15),
      dances: [
        Dance(
          id: 'd1',
          title: 'Picker Reel',
          createdAt: DateTime.utc(2026, 1, 1),
          updatedAt: DateTime.utc(2026, 1, 1),
        ),
      ],
      programs: [
        Program(
          id: 'p1',
          title: 'Picker Spring Fling',
          venueId: 'v1',
          slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
          createdAt: DateTime.utc(2026, 4, 1),
          updatedAt: DateTime.utc(2026, 4, 1),
        ),
      ],
      venues: [Venue(id: 'v1', name: 'The Picker Grange')],
    );

    // Mounts the review screen with a canned picker that returns [payload],
    // pushed on top of a home scaffold (mirroring main.dart's navigator push),
    // as a share-target import is.
    Future<void> pumpWithPicker(
      WidgetTester tester,
      CompendiumRepositories repos,
      String payload,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1000, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          builder: (context, child) =>
              RepositoriesScope(repositories: repos, child: child!),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  key: const ValueKey('open-review'),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ImportReviewScreen(
                        sources: [
                          ImportSource(
                            kind: ImportSourceKind.genericJson,
                            adapterFactory: GenericJsonAdapter.new,
                          ),
                        ],
                        picker: () async => payload,
                      ),
                    ),
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('open-review')));
      await tester.pumpAndSettle();
    }

    testWidgets(
      'picking a .ccshare with a program commits the dance AND program via '
      'the archive importer',
      (tester) async {
        final repos = openTestRepositories();
        final archive = pickerArchive();
        final payload = encodeArchive(archive);

        await pumpWithPicker(tester, repos, payload);

        // Drive through the picker → plan → review flow.
        await _toReview(tester);

        // The dance row appears; nothing is committed yet.
        expect(
          find.byKey(const ValueKey('import-review-list')),
          findsOneWidget,
        );
        expect(find.text('Picker Reel'), findsOneWidget);
        expect(await repos.dances.listAll(), isEmpty);
        expect(await repos.programs.listAll(), isEmpty);

        await tester.tap(find.byKey(const ValueKey('import-commit-button')));
        await tester.pumpAndSettle();

        // Dance AND program committed — the fix under test.
        final dances = await repos.dances.listAll();
        expect(dances.map((d) => d.title), contains('Picker Reel'));
        expect(await repos.programs.listAll(), hasLength(1));
        expect(await repos.venues.listAll(), hasLength(1));

        // Archive-importer path: the summary reports the program too.
        expect(
          find.byKey(const ValueKey('import-summary-Programs')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'the Undo after a picked .ccshare removes the dance AND program',
      (tester) async {
        final repos = openTestRepositories();
        final payload = encodeArchive(pickerArchive());

        await pumpWithPicker(tester, repos, payload);
        await _toReview(tester);
        await tester.tap(find.byKey(const ValueKey('import-commit-button')));
        await tester.pumpAndSettle();

        expect(await repos.dances.listAll(), hasLength(1));
        expect(await repos.programs.listAll(), hasLength(1));

        await tester.tap(find.byKey(const ValueKey('import-undo-button')));
        await tester.pumpAndSettle();

        expect(await repos.dances.listAll(), isEmpty);
        expect(await repos.programs.listAll(), isEmpty);
        expect(await repos.venues.listAll(), isEmpty);
      },
    );

    testWidgets(
      'picking a .ccshare without programs still uses the dance-only path '
      '(no regression on the pre-existing dance import)',
      (tester) async {
        final repos = openTestRepositories();
        // A plain dance-only archive — no programs, no _pickedBundle.
        final payload = encodeArchive(
          CompendiumArchive(
            exportedAt: DateTime.utc(2026, 7, 15),
            dances: [
              Dance(
                id: 'd2',
                title: 'Plain Jig',
                createdAt: DateTime.utc(2026, 1, 1),
                updatedAt: DateTime.utc(2026, 1, 1),
              ),
            ],
          ),
        );

        await pumpWithPicker(tester, repos, payload);
        await _toReview(tester);
        await tester.tap(find.byKey(const ValueKey('import-commit-button')));
        await tester.pumpAndSettle();

        final dances = await repos.dances.listAll();
        expect(dances.map((d) => d.title), contains('Plain Jig'));
        // No programs — the dance-only path, whose summary has no programs.
        expect(await repos.programs.listAll(), isEmpty);
        expect(
          find.byKey(const ValueKey('import-result-dialog')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('import-summary-Programs')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'picking a bundle with only a custom difficulty uses the archive importer',
      (tester) async {
        final repos = openTestRepositories();
        final archive = CompendiumArchive(
          exportedAt: DateTime.utc(2026, 7, 15),
          schemaVersion: archiveSchemaVersionDifficultyLevels,
          difficultyLevels: [
            DifficultyLevel(
              id: 'custom-workshop',
              label: 'Workshop',
              position: 3,
            ),
          ],
          dances: [
            Dance(
              id: 'custom-dance',
              title: 'Custom Workshop Dance',
              difficultyLevelId: 'custom-workshop',
              createdAt: DateTime.utc(2026, 1, 1),
              updatedAt: DateTime.utc(2026, 1, 1),
            ),
          ],
        );

        final payload = encodeArchive(archive);
        expect(decodeArchive(payload).archive.difficultyLevels, hasLength(1));
        await pumpWithPicker(tester, repos, payload);
        await _toReview(tester);
        expect(find.byKey(const ValueKey('import-row-0-edit')), findsNothing);
        await tester.tap(find.byKey(const ValueKey('import-commit-button')));
        await tester.pumpAndSettle();

        final dances = await repos.dances.listAll();
        expect(dances.single.difficultyLevelId, 'custom-workshop');
        expect(
          (await repos.difficultyLevels.getById('custom-workshop'))?.label,
          'Workshop',
        );
      },
    );

    testWidgets(
      'a harmless edit to the paste field after picking a .ccshare still '
      'commits the dance and program',
      (tester) async {
        // Regression guard for the round-4 finding: the round-3 fix used a
        // stale-equality check (_effectivePickedBundle returned null when the
        // texts differed). A trailing newline — a plausible, harmless user
        // action — changed the text, cleared the check, and silently dropped
        // the program. Issue #852 recurring via a trivial edit.
        //
        // The plan-time detection (_refreshPickedBundle) re-decodes the text at each
        // Continue, so a trailing newline that still decodes to an archive with
        // programs updates the cache with the new decode rather than clearing
        // it. Both the dance and the program must commit.
        //
        // Mutate-out target: restore the round-3 stale-equality check
        // (`return bundle.json == _pasteController.text ? bundle : null`).
        // With it, the newline causes _effectivePickedBundle to return null,
        // _commit falls through to GenericJsonAdapter, and the program-count
        // assertion below fails (isEmpty instead of hasLength(1)).
        final repos = openTestRepositories();
        final archive = pickerArchive(); // has one dance + one program
        final payload = encodeArchive(archive);

        await pumpWithPicker(tester, repos, payload);
        await tester.tap(find.byKey(const ValueKey('import-choose-file')));
        await tester.pumpAndSettle();

        // Add a trailing newline — the minimal harmless edit that changed the
        // text equality check while preserving the archive.
        await tester.enterText(
          find.byKey(const ValueKey('import-paste-field')),
          '$payload\n',
        );
        await tester.pumpAndSettle();

        // Plan and commit.
        await tester.tap(find.byKey(const ValueKey('import-continue')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('import-commit-button')));
        await tester.pumpAndSettle();

        // Both the dance and the program must be committed.
        final dances = await repos.dances.listAll();
        expect(dances.map((d) => d.title), contains('Picker Reel'));
        expect(await repos.programs.listAll(), hasLength(1));
        // Archive path: the summary reports the program too.
        expect(
          find.byKey(const ValueKey('import-summary-Programs')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'editing the paste field after picking a .ccshare commits the edited '
      'text only — the original decoded bundle is not used',
      (tester) async {
        // This guards the staleness hazard identified in PR #874 review:
        // overwriting the paste field with a dance-only payload must commit
        // only what is in the paste field — the program from the originally
        // picked archive must not bleed through.
        //
        // With plan-time detection, _refreshPickedBundle re-decodes at each
        // Continue and updates _cachedPickedBundle to match the current text.
        // An overwrite with dance-only JSON produces a cache miss (no programs),
        // and _commit falls through to GenericJsonAdapter.
        //
        // Mutate-out target: disable program detection in _refreshPickedBundle so
        // _cachedPickedBundle is always null. The round-3 stale-equality check
        // had the same surface — with it, the cache is set at pick time and
        // cleared when the text changes; with its absence, the cache stays set
        // from the original pick, so _commit routes through
        // CompendiumArchiveImporter and writes the original program. Either
        // mutation causes the "programs isEmpty" assertion below to fail.
        final repos = openTestRepositories();
        final original = pickerArchive(); // has a program
        final originalPayload = encodeArchive(original);

        // A dance-only archive we will substitute by editing the paste field.
        final editedPayload = encodeArchive(
          CompendiumArchive(
            exportedAt: DateTime.utc(2026, 7, 15),
            dances: [
              Dance(
                id: 'd99',
                title: 'Edited Reel',
                createdAt: DateTime.utc(2026, 1, 1),
                updatedAt: DateTime.utc(2026, 1, 1),
              ),
            ],
          ),
        );

        // Pick the bundle-with-programs, then overwrite the paste field with the
        // dance-only payload before planning — simulating a user edit.
        await pumpWithPicker(tester, repos, originalPayload);
        await tester.tap(find.byKey(const ValueKey('import-choose-file')));
        await tester.pumpAndSettle();
        // Clear the chosen file, which switches the box off while it is held
        // (#3131), then paste over it (simulates the user editing after pick).
        await tester.tap(
          find.byKey(const ValueKey('import-chosen-file-clear')),
        );
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('import-paste-field')),
          editedPayload,
        );
        await tester.pumpAndSettle();

        // Plan and commit the edited payload.
        await tester.tap(find.byKey(const ValueKey('import-continue')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('import-commit-button')));
        await tester.pumpAndSettle();

        // The edited payload's dance committed, not the original bundle's.
        final dances = await repos.dances.listAll();
        expect(dances.map((d) => d.title), contains('Edited Reel'));
        // No program — the stale decoded bundle was not used.
        expect(await repos.programs.listAll(), isEmpty);
        // Dance-only path: a summary with no programs.
        expect(
          find.byKey(const ValueKey('import-result-dialog')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('import-summary-Programs')),
          findsNothing,
        );
      },
    );

    // ── Issue #869: Import gating when all dances are skipped (picker path) ─

    testWidgets(
      '#869: skipping every dance still enables Import when a picked .ccshare '
      'carries a program (_effectivePickedBundle path)',
      (tester) async {
        final repos = openTestRepositories();
        final payload = encodeArchive(pickerArchive());

        await pumpWithPicker(tester, repos, payload);
        await _toReview(tester);

        // Set the one dance row to Skip — now importable == 0.
        await tester.tap(find.byKey(const ValueKey('import-row-0-skip')));
        await tester.pumpAndSettle();

        // Import must still be enabled: the program will be written regardless
        // of how dance rows are dispositioned.
        final button = tester.widget<FilledButton>(
          find.byKey(const ValueKey('import-commit-button')),
        );
        expect(button.onPressed, isNotNull);

        // Programs label must be present.
        expect(
          find.byKey(const ValueKey('import-programs-label')),
          findsOneWidget,
        );

        // Committing writes the program but not the skipped dance.
        await tester.tap(find.byKey(const ValueKey('import-commit-button')));
        await tester.pumpAndSettle();

        expect(await repos.programs.listAll(), hasLength(1));
        expect(await repos.dances.listAll(), isEmpty);
      },
    );
  });

  // ── Issue #869: programs label absent on the non-shared import path ────────

  testWidgets(
    '#869: programs label is absent on a non-shared (manual-input) import',
    (tester) async {
      final repos = openTestRepositories();

      await _pump(
        tester,
        repos,
        payload: _archivePayload([_dance('d1', 'Non-Shared Reel')]),
      );
      await _toReview(tester);

      // No sharedBundle and no _effectivePickedBundle: programs label must be absent.
      expect(find.byKey(const ValueKey('import-programs-label')), findsNothing);
    },
  );

  // ──────────────────────────────────────────────────────────────────────────
  // Bundle routing is decided once per plan, from decoded JSON keys
  // (local audit issue 13: findings 22 and 23)
  // ──────────────────────────────────────────────────────────────────────────

  group('bundle detection runs once per plan on decoded keys', () {
    Future<void> pumpCounting(
      WidgetTester tester,
      CompendiumRepositories repos,
      String payload,
      List<int> calls,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1000, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: RepositoriesScope(
            repositories: repos,
            child: ImportReviewScreen(
              sources: [
                ImportSource(
                  kind: ImportSourceKind.genericJson,
                  adapterFactory: GenericJsonAdapter.new,
                ),
              ],
              picker: () async => payload,
              archiveDecoder: (root) {
                calls.add(1);
                return archiveFromJson(root);
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    // One dance carrying one tag: a metadata bundle, which only the archive
    // importer route stages.
    String taggedPayload() => encodeArchive(
      CompendiumArchive(
        exportedAt: DateTime.utc(2026, 7, 15),
        tags: [Tag(id: 't1', name: 'Escaped Tag')],
        dances: [
          Dance(
            id: 'd1',
            title: 'Tagged Reel',
            tagIds: const ['t1'],
            createdAt: DateTime.utc(2026, 1, 1),
            updatedAt: DateTime.utc(2026, 1, 1),
          ),
        ],
      ),
    );

    Future<void> edit(WidgetTester tester, String text) async {
      // A chosen file is held apart and switches the box off until it is
      // cleared (#3131).
      final clear = find.byKey(const ValueKey('import-chosen-file-clear'));
      if (clear.evaluate().isNotEmpty) {
        await tester.tap(clear);
        await tester.pumpAndSettle();
      }
      await tester.enterText(
        find.byKey(const ValueKey('import-paste-field')),
        text,
      );
      await tester.pumpAndSettle();
    }

    testWidgets('picking and editing does not decode; Continue decodes once', (
      tester,
    ) async {
      final repos = openTestRepositories();
      final calls = <int>[];
      final payload = taggedPayload();
      await pumpCounting(tester, repos, payload, calls);

      await tester.tap(find.byKey(const ValueKey('import-choose-file')));
      await tester.pumpAndSettle();
      for (var i = 0; i < 5; i++) {
        await edit(tester, '$payload${' ' * (i + 1)}');
      }
      expect(calls, isEmpty, reason: 'no decode while editing');

      await tester.tap(find.byKey(const ValueKey('import-continue')));
      await tester.pumpAndSettle();
      expect(calls, hasLength(1));
    });

    testWidgets('an escaped "dances" key with a tag routes as a bundle', (
      tester,
    ) async {
      final repos = openTestRepositories();
      final calls = <int>[];
      final literal = taggedPayload();
      final escaped = literal.replaceFirst(
        '"dances"',
        '"${String.fromCharCode(0x5c)}u0064ances"',
      );
      expect(escaped, isNot(literal), reason: 'fixture must contain the key');
      expect(escaped.contains('"dances"'), isFalse);
      await pumpCounting(tester, repos, escaped, calls);

      await _toReview(tester);
      await tester.tap(find.byKey(const ValueKey('import-commit-button')));
      await tester.pumpAndSettle();

      // Only the archive-importer route brings the file's tags in.
      expect((await repos.tags.listAll()).map((t) => t.name), ['Escaped Tag']);
    });

    testWidgets('unrelated JSON and a dances-less object skip the archive '
        'decode', (tester) async {
      final repos = openTestRepositories();
      final calls = <int>[];
      await pumpCounting(tester, repos, '{"foo": 1}', calls);
      await _toReview(tester);
      expect(calls, isEmpty);
    });

    testWidgets('a malformed dances value leaves the bundle null and does not '
        'throw', (tester) async {
      final repos = openTestRepositories();
      final calls = <int>[];
      await pumpCounting(tester, repos, '{"dances": "x"}', calls);
      await _toReview(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('re-planning unchanged text does not decode again; changed '
        'text does', (tester) async {
      final repos = openTestRepositories();
      final calls = <int>[];
      // Zero dances and no programs → the "nothing to import" message, which
      // offers "Try another" back to the input step.
      await pumpCounting(tester, repos, '{"dances": []}', calls);
      await _toReview(tester);
      expect(calls, hasLength(1));

      await tester.tap(find.byKey(const ValueKey('import-back-to-input')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('import-continue')));
      await tester.pumpAndSettle();
      expect(calls, hasLength(1), reason: 'unchanged text is memoised');

      await tester.tap(find.byKey(const ValueKey('import-back-to-input')));
      await tester.pumpAndSettle();
      await edit(tester, taggedPayload());
      await tester.tap(find.byKey(const ValueKey('import-continue')));
      await tester.pumpAndSettle();
      expect(calls, hasLength(2), reason: 'changed text is decoded again');
      await tester.tap(find.byKey(const ValueKey('import-commit-button')));
      await tester.pumpAndSettle();
      expect(await repos.tags.listAll(), hasLength(1));
    });
  });
}

/// A [SourceAdapter] that records the [ImportRequest] it was planned with, so a
/// test can assert the source URL was stashed on [ImportRequest.uri]. Produces
/// one trivial new dance so the review queue renders.
class _CapturingAdapter implements SourceAdapter {
  ImportRequest? lastRequest;

  @override
  ProvenanceSource get source => ProvenanceSource.json;

  @override
  Future<List<DiscoveredRecord>> discover(ImportRequest request) async {
    lastRequest = request;
    return const [
      DiscoveredRecord(source: ProvenanceSource.json, externalId: 'c1'),
    ];
  }

  @override
  Future<RawRecord> fetch(DiscoveredRecord record) async => RawRecord(
    source: source,
    externalId: record.externalId,
    payload: 'captured',
    contentType: 'text/plain',
  );

  @override
  StructuredDraft parse(RawRecord raw) => StructuredDraft(
    dance: Dance(
      id: 'captured',
      title: 'Captured Dance',
      createdAt: DateTime.utc(2026, 1, 1),
      updatedAt: DateTime.utc(2026, 1, 1),
    ),
    raw: raw,
  );
}

// Exercise the renderer's typed boundary without changing real adapter admission.
class _QualityBoundaryAdapter extends GenericJsonAdapter {
  @override
  StructuredDraft parse(RawRecord raw) {
    final draft = super.parse(raw);
    return draft.copyWith(
      quality: draft.dance.id == 'empty-scored'
          ? const ParseQuality(totalFigures: 3, customFigures: 0)
          : ParseQuality.perfect,
    );
  }
}

class _FailingAdapter implements SourceAdapter {
  @override
  ProvenanceSource get source => ProvenanceSource.json;

  @override
  Future<List<DiscoveredRecord>> discover(ImportRequest request) async {
    throw StateError('forced plan failure');
  }

  @override
  Future<RawRecord> fetch(DiscoveredRecord record) async {
    throw StateError('unreachable');
  }

  @override
  StructuredDraft parse(RawRecord raw) {
    throw StateError('unreachable');
  }
}

/// A [SourceAdapter] that discovers two records but fails to fetch one — used
/// to exercise the review UI's non-blocking batch-error handling.
class _PartlyBrokenAdapter implements SourceAdapter {
  @override
  ProvenanceSource get source => ProvenanceSource.json;

  @override
  Future<List<DiscoveredRecord>> discover(ImportRequest request) async =>
      const [
        DiscoveredRecord(source: ProvenanceSource.json, externalId: 'ok'),
        DiscoveredRecord(source: ProvenanceSource.json, externalId: 'broken'),
      ];

  @override
  Future<RawRecord> fetch(DiscoveredRecord record) async {
    if (record.externalId == 'broken') {
      throw fetchError(source, 'boom', externalId: 'broken');
    }
    return RawRecord(
      source: source,
      externalId: record.externalId,
      payload: 'ok',
      contentType: 'text/plain',
    );
  }

  @override
  StructuredDraft parse(RawRecord raw) => StructuredDraft(
    dance: Dance(
      id: 'good',
      title: 'Good One',
      createdAt: DateTime.utc(2026, 1, 1),
      updatedAt: DateTime.utc(2026, 1, 1),
    ),
    raw: raw,
  );
}

/// A [GenericJsonAdapter] whose [fetch] of the [gateAtFetch]th record waits on
/// [gate], holding a plan open at a known point.
class _GatedJsonAdapter extends GenericJsonAdapter {
  _GatedJsonAdapter(this.gate, {required this.gateAtFetch});

  final Completer<void> gate;
  final int gateAtFetch;
  int _fetches = 0;

  @override
  Future<RawRecord> fetch(DiscoveredRecord record) async {
    if (++_fetches == gateAtFetch) await gate.future;
    return super.fetch(record);
  }
}

/// A Caller's Companion adapter that records whether each plan was asked to
/// read the file as English dances.
class _AnswerSpyUsrAdapter extends CallersCompanionUsrAdapter {
  _AnswerSpyUsrAdapter(this.answers);

  final List<bool> answers;

  @override
  Future<List<DiscoveredRecord>> discover(ImportRequest request) {
    answers.add(
      request.options[CallersCompanionUsrAdapter.englishDancesOption] == true,
    );
    return super.discover(request);
  }
}
