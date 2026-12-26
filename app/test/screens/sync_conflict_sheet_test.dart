import 'dart:async';

import 'package:compendium_app/l10n/app_localizations.dart';
import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/data/show_program_pay_scope.dart';
import 'package:compendium_app/src/data/sync_writer_lifecycle_scope.dart';
import 'package:compendium_app/src/data/user_figures_scope.dart';
import 'package:compendium_app/src/screens/sync_conflict_details.dart';
import 'package:compendium_app/src/screens/sync_conflict_sheet.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/figure_lines.dart';
import '../support/l10n_harness.dart';
import '../support/test_repositories.dart';

final _tie = DateTime.utc(2026, 9, 30, 12);

/// Queues a §6.3 tie on [key] exactly as a pass would: this device holds
/// [local], another device holds [remote] at the same `updatedAt`.
Future<void> _queueTie(
  CompendiumRepositories repos,
  List<(String key, Object local, Object remote)> ties, {
  Duration remoteLater = Duration.zero,
}) async {
  final storage = CompendiumSyncStorage(repos);
  final local = <SyncRecordAddress, SyncMergeCandidate?>{};
  final peer = <SyncRecordAddress, SyncMergeCandidate?>{};
  for (final (key, mine, theirs) in ties) {
    await repos.settings.set(key, mine, at: _tie);
    final address = (kind: SyncRecordKind.setting, recordId: key);
    final candidate = (await storage.snapshot()).local[address]!;
    local[address] = candidate;
    peer[address] = SyncMergeCandidate.fromBlob(
      SyncRecordBlob(
        kind: SyncRecordKind.setting,
        id: key,
        updatedAt: candidate.updatedAt.add(remoteLater),
        deletedAt: null,
        existenceAt: candidate.existenceAt,
        body: {'value': theirs},
      ),
    );
  }
  final plan = const SyncMergeEngine().plan(
    local: local,
    baseline: const {},
    peers: [peer],
  );
  await storage.refreshConflictReviews(plan.reviews);
}

const _notStored =
    "This device couldn't store one of the versions you picked, so nothing was "
    "saved. It may refer to something this device doesn't have.";

FilledButton _applyButton(WidgetTester tester) => tester.widget<FilledButton>(
  find.byKey(const ValueKey('sync-conflict-apply')),
);

/// Removes this device's theme setting, and queues a choice between [others].
Future<void> _queueWithoutLocal(
  CompendiumRepositories repos,
  List<Object> others,
) async {
  final now = _tie.add(const Duration(minutes: 1));
  await repos.settings.remove('theme_mode');
  final storage = CompendiumSyncStorage(repos);
  await storage.refreshConflictReviews(const []);
  for (final value in others) {
    final blob = SyncRecordBlob(
      kind: SyncRecordKind.setting,
      id: 'theme_mode',
      updatedAt: now,
      deletedAt: null,
      existenceAt: now,
      body: {'value': value},
    );
    final hash = sha256Hex(encodeSyncRecordBlobUtf8(blob));
    await repos.syncLocal.enqueueReview(
      kind: SyncRecordKind.setting,
      recordId: 'theme_mode',
      counterpartId: hash,
      reason: syncConflictChoiceReason,
      candidateBlob: encodeSyncRecordBlob(blob),
      candidateHash: hash,
      queuedAt: now,
    );
  }
}

/// Queues a tie on one dance whose versions differ only in their figures.
Future<void> _queueDanceTie(
  CompendiumRepositories repos, {
  required List<Figure> local,
  required List<Figure> remote,
  List<String>? remoteAuthorIds,
}) async {
  await repos.dances.create(
    Dance(
      id: 'd1',
      title: 'Happy Trails',
      authorIds: const [],
      tagIds: const [],
      figures: local,
      customFields: const [],
      hook: '',
      createdAt: _tie,
      updatedAt: _tie,
    ),
  );
  final storage = CompendiumSyncStorage(repos);
  const address = (kind: SyncRecordKind.dance, recordId: 'd1');
  final mine = (await storage.snapshot()).local[address]!;
  final theirs = SyncMergeCandidate.fromBlob(
    SyncRecordBlob(
      kind: SyncRecordKind.dance,
      id: 'd1',
      updatedAt: mine.updatedAt,
      deletedAt: null,
      existenceAt: mine.existenceAt,
      body: {
        ...mine.blob.body,
        'figures': [for (final f in remote) figureToJson(f)],
        'authorIds': ?remoteAuthorIds,
      },
    ),
  );
  final plan = const SyncMergeEngine().plan(
    local: {address: mine},
    baseline: const {},
    peers: [
      {address: theirs},
    ],
  );
  await storage.refreshConflictReviews(plan.reviews);
}

/// Queues a tie on a record already in the library, whose other version is
/// this device's with [edit] applied.
Future<void> _queueRecordTie(
  CompendiumRepositories repos,
  SyncRecordKind kind,
  String id,
  Map<String, Object?> Function(Map<String, Object?> body) edit,
) async {
  final storage = CompendiumSyncStorage(repos);
  final address = (kind: kind, recordId: id);
  final mine = (await storage.snapshot()).local[address]!;
  final theirs = SyncMergeCandidate.fromBlob(
    SyncRecordBlob(
      kind: kind,
      id: id,
      updatedAt: mine.updatedAt,
      deletedAt: null,
      existenceAt: mine.existenceAt,
      body: edit({...mine.blob.body}),
    ),
  );
  final plan = const SyncMergeEngine().plan(
    local: {address: mine},
    baseline: const {},
    peers: [
      {address: theirs},
    ],
  );
  await storage.refreshConflictReviews(plan.reviews);
}

Dance _dance(
  String id, {
  String title = 'Happy Trails',
  List<Figure> figures = const [],
  List<DanceLink> links = const [],
  List<SourceCitation> sourceCitations = const [],
}) => Dance(
  id: id,
  title: title,
  authorIds: const [],
  tagIds: const [],
  figures: figures,
  customFields: const [],
  hook: '',
  links: links,
  sourceCitations: sourceCitations,
  createdAt: _tie,
  updatedAt: _tie,
);

Program _program({
  DateTime? eventDate,
  String? venue,
  String? venueId,
  List<ProgramSlot> slots = const [],
}) => Program(
  id: 'p1',
  title: 'Friday dance',
  eventDate: eventDate,
  venue: venue,
  venueId: venueId,
  slots: slots,
  createdAt: _tie,
  updatedAt: _tie,
);

Map<String, Object?> _slot(int position, {String? danceId, int? minutes}) => {
  'id': 's$position',
  'position': position,
  'danceId': ?danceId,
  'isAlt': false,
  'danceMinutes': ?minutes,
};

Future<CompendiumRepositories> _pump(
  WidgetTester tester, {
  Size size = const Size(400, 900),
  Future<void> Function(CompendiumRepositories repos)? seed,
  DialectsByForm? dialects,
  Locale? locale,
  SyncWriterCallback? runWrite,
}) async {
  final repos = openTestRepositories();
  final figures = UserFiguresController(repos.userGlossary);
  addTearDown(figures.dispose);
  if (seed != null) {
    // Written before the user's figures are watched, on the test's clock,
    // which then reads them as the test pumps.
    await tester.runAsync(() => seed(repos));
    unawaited(figures.start());
  }
  // The view, not just the render surface: the sheet reads its width from
  // MediaQuery to choose between a bottom sheet and a dialog.
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      builder: (context, child) {
        final scoped = RepositoriesScope(
          repositories: repos,
          child: UserFiguresScope(
            controller: figures,
            child: SyncWriterLifecycleScope(runWrite: runWrite, child: child!),
          ),
        );
        if (dialects == null) return scoped;
        final notifier = ValueNotifier(dialects);
        addTearDown(notifier.dispose);
        return ActiveDialectScope.byForm(dialects: notifier, child: scoped);
      },
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              key: const ValueKey('open'),
              onPressed: () => showSyncConflictSheet(context),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  return repos;
}

Future<void> _open(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('open')));
  await tester.pumpAndSettle();
}

/// Taps Save and lets the save, the reload and any close run to the end.
Future<void> _apply(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('sync-conflict-apply')));
  await tester.pumpAndSettle();
}

/// Queues a tie on the user's notes on each of [figureIds] (#709).
Future<void> _queueNoteTie(
  CompendiumRepositories repos,
  List<String> figureIds, {
  String mine = 'Mine.',
  String theirs = 'Theirs.',
}) async {
  final storage = CompendiumSyncStorage(repos);
  final local = <SyncRecordAddress, SyncMergeCandidate?>{};
  final peer = <SyncRecordAddress, SyncMergeCandidate?>{};
  for (final id in figureIds) {
    await repos.figureNotes.set(id, mine, at: _tie);
    final address = (kind: SyncRecordKind.figureNote, recordId: id);
    final candidate = (await storage.snapshot()).local[address]!;
    local[address] = candidate;
    peer[address] = SyncMergeCandidate.fromBlob(
      syncRecordBlobForEntity(
        SyncRecordKind.figureNote,
        FigureNote(figureId: id, notes: theirs),
        updatedAt: candidate.updatedAt,
        existenceAt: candidate.existenceAt,
      )!,
    );
  }
  final plan = const SyncMergeEngine().plan(
    local: local,
    baseline: const {},
    peers: [peer],
  );
  await storage.refreshConflictReviews(plan.reviews);
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets('a conflict on notes names the built-in figure, as the active '
      'dialect names it (#709)', (tester) async {
    final repos = openTestRepositories();
    tester.view
      ..physicalSize = const Size(400, 1400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dialect = ValueNotifier(
      Dialect(name: 'Twirly', moves: const {'swing': 'twirl'}),
    );
    addTearDown(dialect.dispose);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        builder: (context, child) => ActiveDialectScope(
          notifier: dialect,
          child: RepositoriesScope(repositories: repos, child: child!),
        ),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                key: const ValueKey('open'),
                onPressed: () => showSyncConflictSheet(context),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.runAsync(
      () => _queueNoteTie(repos, [
        'swing',
        'pull_by_dancers',
        'no-longer-a-figure',
      ]),
    );
    await _open(tester);

    expect(find.text('Your notes on twirl'), findsOneWidget);
    expect(
      find.text('Your notes on pull by (neighbors)'),
      findsOneWidget,
      reason: 'qualified as the Glossary qualifies it',
    );
    expect(
      find.text('Your notes on a figure'),
      findsOneWidget,
      reason: 'a figure the taxonomy no longer has is named by kind',
    );
    expect(find.textContaining('no-longer-a-figure'), findsNothing);
  });

  testWidgets('a conflict on notes on an English figure names it in the '
      'English dialect (ADR-006 W5)', (tester) async {
    final repos = openTestRepositories();
    tester.view
      ..physicalSize = const Size(400, 1400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dialects = ValueNotifier(
      DialectsByForm({
        DanceForm.contra: Dialect.larksRobins,
        DanceForm.ecd: Dialect(
          name: 'Mine',
          roles: Dialect.leadsFollows.roles,
          moves: const {'ecd_set': 'step'},
        ),
      }),
    );
    addTearDown(dialects.dispose);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        builder: (context, child) => ActiveDialectScope.byForm(
          dialects: dialects,
          child: RepositoriesScope(repositories: repos, child: child!),
        ),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                key: const ValueKey('open'),
                onPressed: () => showSyncConflictSheet(context),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.runAsync(
      () => _queueNoteTie(repos, ['ecd_set'], mine: 'role1s set.'),
    );
    await _open(tester);

    expect(find.text('Your notes on step'), findsOneWidget);
    // The note reads in the English dialect in the choice and in the
    // comparison; contra's would say "larks".
    expect(find.text('leads set.'), findsOneWidget);
    expect(find.text('This device: leads set.'), findsOneWidget);
    expect(find.textContaining('lark'), findsNothing);
  });

  testWidgets('a long note is clipped in the choice, and shown whole in '
      'the comparison (#709)', (tester) async {
    final repos = await _pump(tester, size: const Size(400, 1400));
    await tester.runAsync(() => _queueNoteTie(repos, ['swing']));
    await _open(tester);

    final choice = tester.widget<Text>(find.text('Mine.').first);
    expect(choice.maxLines, 3);
    expect(choice.overflow, TextOverflow.ellipsis);
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is Text && w.data == 'This device: Mine.' && w.maxLines == null,
      ),
      findsOneWidget,
    );
  });

  testWidgets('names the setting and both versions, and preselects '
      'nothing', (tester) async {
    final repos = await _pump(tester);
    await tester.runAsync(
      () => _queueTie(repos, [('theme_mode', 'dark', 'light')]),
    );

    await _open(tester);

    expect(
      find.byKey(const ValueKey('sync-conflict-bottom-sheet')),
      findsOneWidget,
    );
    expect(find.text('Choose which version to keep'), findsOneWidget);
    expect(find.text('Theme'), findsOneWidget);
    expect(find.text('This device'), findsOneWidget);
    expect(find.text('dark'), findsOneWidget);
    expect(find.text('Another device'), findsOneWidget);
    expect(find.text('light'), findsOneWidget);
    final apply = tester.widget<FilledButton>(
      find.byKey(const ValueKey('sync-conflict-apply')),
    );
    expect(apply.onPressed, isNull, reason: 'a choice is only the user\'s');
    expect(
      tester
          .widget<RadioGroup<String>>(find.byType(RadioGroup<String>))
          .groupValue,
      isNull,
      reason: 'no version is shown as chosen until the user picks one',
    );
  });

  testWidgets('keeping the other device\'s version writes it and closes '
      'the choice', (tester) async {
    final repos = await _pump(tester);
    await tester.runAsync(
      () => _queueTie(repos, [('theme_mode', 'dark', 'light')]),
    );
    await _open(tester);

    await tester.tap(find.text('Another device'));
    await tester.pump();
    await _apply(tester);

    expect(find.byType(SyncConflictChoice), findsNothing);
    final value = await tester.runAsync(() => repos.settings.get('theme_mode'));
    expect(value, 'light');
    final remaining = await tester.runAsync(() => syncConflictCount(repos));
    expect(remaining, 0);
  });

  testWidgets('deciding later changes nothing', (tester) async {
    final repos = await _pump(tester);
    await tester.runAsync(
      () => _queueTie(repos, [('theme_mode', 'dark', 'light')]),
    );
    await _open(tester);

    await tester.tap(find.byKey(const ValueKey('sync-conflict-later')));
    await tester.pumpAndSettle();

    expect(find.byType(SyncConflictChoice), findsNothing);
    expect(
      await tester.runAsync(() => repos.settings.get('theme_mode')),
      'dark',
    );
    expect(await tester.runAsync(() => syncConflictCount(repos)), 1);
  });

  testWidgets('opens as a dialog on a wide window', (tester) async {
    final repos = await _pump(tester, size: const Size(1000, 800));
    await tester.runAsync(
      () => _queueTie(repos, [('theme_mode', 'dark', 'light')]),
    );

    await _open(tester);

    expect(find.byKey(const ValueKey('sync-conflict-dialog')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('sync-conflict-bottom-sheet')),
      findsNothing,
    );
  });

  testWidgets('"keep all" chooses for every item, and the user still '
      'confirms', (tester) async {
    final repos = await _pump(tester, size: const Size(400, 1400));
    await tester.runAsync(
      () => _queueTie(repos, [
        ('theme_mode', 'dark', 'light'),
        ('confirm_before_delete', true, false),
      ]),
    );
    await _open(tester);

    await tester.tap(
      find.byKey(const ValueKey('sync-conflict-all-other-device')),
    );
    await tester.pump();
    expect(
      await tester.runAsync(() => repos.settings.get('theme_mode')),
      'dark',
      reason: 'choosing is not saving',
    );

    await _apply(tester);

    expect(
      await tester.runAsync(() => repos.settings.get('theme_mode')),
      'light',
    );
    expect(
      await tester.runAsync(() => repos.settings.get('confirm_before_delete')),
      false,
    );
  });

  // The maintainer's ruling, 2026-11-28: a time the app stamps follows the
  // device's 24-hour setting.
  testWidgets('when a version changed is shown in the device\'s 24-hour '
      'clock when the device uses it', (tester) async {
    late String shown;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
          child: child!,
        ),
        home: Builder(
          builder: (context) {
            shown = syncConflictWhen(context, DateTime(2026, 7, 15, 15, 4));
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    expect(shown, endsWith(' 15:04'));
    expect(shown, isNot(contains('PM')));
  });

  group('showing what differs', () {
    test('a reference to a merged-away record is not a difference', () {
      final l10n = lookupAppLocalizations(const Locale('en'));
      List<String> differing({
        Map<SyncRecordKind, Map<String, String>> aliases = const {},
      }) => [
        for (final field in syncConflictDifferingFields(
          l10n,
          SyncRecordKind.dance,
          {
            'title': 'Hey Day',
            'authorIds': ['c1'],
          },
          {
            'title': 'Hey Day!',
            'authorIds': ['c2'],
          },
          aliases: aliases,
        ))
          field.key,
      ];

      expect(
        differing(
          aliases: {
            SyncRecordKind.choreographer: {'c2': 'c1'},
          },
        ),
        ['title'],
      );
      expect(differing(), ['title', 'authorIds']);
    });

    test('a part kept for a newer version is not shown as a difference', () {
      final l10n = lookupAppLocalizations(const Locale('en'));

      expect(
        syncConflictDifferingFields(
          l10n,
          SyncRecordKind.publishedSource,
          {'title': 'Contra Book', 'addedLater': 'one'},
          {'title': 'Contra Book!', 'addedLater': 'two'},
        ).map((field) => field.key),
        ['title'],
      );
    });

    test('shows exactly the fields the merge treats as visible, so a tie in '
        'any other field is never put to the user', () {
      final l10n = lookupAppLocalizations(const Locale('en'));
      Object? value(String key, String side) =>
          key == 'provenance' ? {'source': side} : side;
      for (final kind in SyncRecordKind.values) {
        final visible = syncUserVisibleFields(kind);
        if (visible == null) continue;
        for (final key in visible.where((path) => !path.contains('.'))) {
          final shown = syncConflictDifferingFields(
            l10n,
            kind,
            {key: value(key, 'contradb')},
            {key: value(key, 'callersbox')},
          ).map((field) => field.key);
          expect(shown, [
            key == 'venueId' ? 'venue' : key,
          ], reason: '${kind.name}.$key is visible to the merge');
        }
        expect(
          syncConflictDifferingFields(
            l10n,
            kind,
            {'provenanceNot': 'a', 'id': 'x'},
            {'provenanceNot': 'b', 'id': 'y'},
          ),
          isEmpty,
          reason: 'a field the merge does not see is not shown',
        );
      }
      expect(
        syncConflictDifferingFields(
          l10n,
          SyncRecordKind.dance,
          {
            'provenance': {'source': 'contradb', 'importedAt': '2026-01-01'},
          },
          {
            'provenance': {'source': 'contradb', 'importedAt': '2026-02-01'},
          },
        ),
        isEmpty,
        reason: "a dance's page shows only where it came from and its licence",
      );
    });

    testWidgets('a single conflict shows its whole comparison at once', (
      tester,
    ) async {
      final repos = await _pump(tester);
      await tester.runAsync(
        () => _queueTie(repos, [('theme_mode', 'dark', 'light')]),
      );
      await _open(tester);

      expect(
        find.byKey(const ValueKey('sync-conflict-comparison-theme_mode')),
        findsOneWidget,
      );
      expect(find.text('Show differences'), findsNothing);
    });

    testWidgets('several conflicts stay compact, each opening its own '
        'comparison', (tester) async {
      final repos = await _pump(tester, size: const Size(400, 1400));
      await tester.runAsync(
        () => _queueTie(repos, [
          ('theme_mode', 'dark', 'light'),
          ('confirm_before_delete', true, false),
        ]),
      );
      await _open(tester);

      expect(find.text('Show differences'), findsNWidgets(2));
      expect(
        find.byKey(const ValueKey('sync-conflict-comparison-theme_mode')),
        findsNothing,
      );

      await tester.tap(
        find.byKey(const ValueKey('sync-conflict-show-differences-theme_mode')),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('sync-conflict-differences-page')),
        findsOneWidget,
        reason: 'a phone gets a page of its own',
      );
      expect(find.text('This device: dark'), findsOneWidget);
      expect(find.text('Another device: light'), findsOneWidget);
    });

    testWidgets('a collection says which entries differ, not how many each '
        'has', (tester) async {
      final repos = await _pump(tester);
      await tester.runAsync(
        () => _queueTie(repos, [
          (
            'shorthand_mappings',
            [
              {'token': 'bs', 'figures': <Object?>[]},
              {'token': 'ca', 'figures': <Object?>[]},
            ],
            [
              {'token': 'bs', 'figures': <Object?>[]},
              {'token': 'nbs', 'figures': <Object?>[]},
            ],
          ),
        ]),
      );
      await _open(tester);

      expect(
        find.text('1 only on this device · 1 only on the other device'),
        findsOneWidget,
      );
      expect(find.text('Only on this device'), findsOneWidget);
      expect(find.text('ca'), findsOneWidget);
      expect(find.text('Only on the other device'), findsOneWidget);
      expect(find.text('nbs'), findsOneWidget);
      expect(find.text('1 more is the same on both'), findsOneWidget);
    });

    testWidgets("a snippet conflict shows each snippet in its figure's form's "
        'dialect (ADR-006 W5)', (tester) async {
      final ecd = figureSnippetSignature(
        Figure(move: 'ecd_set'),
        shippedTaxonomies.forForm(DanceForm.ecd),
      )!;
      final contra = figureSnippetSignature(
        Figure(move: 'balance'),
        contraTaxonomy,
      )!;
      final repos = await _pump(
        tester,
        size: const Size(900, 1400),
        dialects: DialectsByForm({
          DanceForm.contra: Dialect.larksRobins,
          DanceForm.ecd: Dialect.leadsFollows,
        }),
      );
      Map<String, Object?> library(String text) =>
          WalkthroughSnippetLibrary({ecd: text, contra: text}).toJson();
      await tester.runAsync(
        () => _queueTie(repos, [
          (
            'walkthrough_snippets',
            library('role1s go.'),
            library('role2s go.'),
          ),
        ]),
      );
      await _open(tester);

      // The English figure's snippet reads in the English dialect, the contra
      // figure's in contra's: the control that the two dialects differ.
      expect(find.textContaining('leads go.'), findsWidgets);
      expect(find.textContaining('follows go.'), findsWidgets);
      expect(find.textContaining('larks go.'), findsWidgets);
      expect(find.textContaining('robins go.'), findsWidgets);

      // Combining both heads each changed snippet with its text, in the same
      // dialect, never in its stored role tokens.
      await tester.ensureVisible(find.text('Combine both'));
      await tester.tap(find.text('Combine both'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Both devices changed these. For each, choose which to keep:',
        ),
        findsOneWidget,
      );
      expect(find.text('leads go.'), findsOneWidget);
      expect(find.text('larks go.'), findsOneWidget);
      expect(find.textContaining('role1s'), findsNothing);
    });

    testWidgets('a shorthand for a new figure reads as the line it inserts, '
        'and as its name and values where it can\'t be rendered (#1023)', (
      tester,
    ) async {
      Map<String, Object?> shorthand(String id, String who, {int? beats}) => {
        'token': 'zm',
        'figure': id,
        'name': 'zoom',
        'args': {'who': who},
        'beats': ?beats,
      };
      final repos = await _pump(
        tester,
        size: const Size(900, 1400),
        seed: (repos) => repos.userGlossary.upsert(
          UserGlossaryEntry(
            id: 'zoom-id',
            kindName: UserGlossaryEntryKind.customFigure.name,
            name: 'zoom',
            definition: 'A zoom.',
            description: 'Fast.',
            payload: {
              'template': '{who} {move}',
              'defaultBeats': 8,
              'params': [
                {'key': 'who', 'kind': 'dancerSet'},
              ],
            },
            createdAt: _tie,
          ),
        ),
      );
      await tester.runAsync(
        () => _queueTie(repos, [
          (
            'user_figure_shorthands',
            [shorthand('zoom-id', 'role2s')],
            [shorthand('zoom-id', 'role1s', beats: 4)],
          ),
        ]),
      );
      await _open(tester);
      expect(find.textContaining('robins zoom'), findsOneWidget);
      expect(find.textContaining('larks zoom · 4 beats'), findsOneWidget);
      expect(find.text('Shorthands for new figures'), findsWidgets);
    });

    testWidgets('a shorthand for a figure this device lacks reads as its name '
        'and values (#1023)', (tester) async {
      Map<String, Object?> shorthand(String who) => {
        'token': 'zm',
        'figure': 'elsewhere-id',
        'name': 'zoom',
        'args': {'who': who},
      };
      final repos = await _pump(tester, size: const Size(900, 1400));
      await tester.runAsync(
        () => _queueTie(repos, [
          (
            'user_figure_shorthands',
            [shorthand('role2s')],
            [shorthand('role1s')],
          ),
        ]),
      );
      await _open(tester);
      expect(find.textContaining('zoom: robins'), findsOneWidget);
      expect(find.textContaining('zoom: larks'), findsOneWidget);
    });

    testWidgets('a dialect\'s name for a figure of your own is shown by the '
        'figure\'s name (#1023)', (tester) async {
      Map<String, Object?> mine(String name) => {
        'name': 'Mine',
        'moves': {userFigureKeyFor('zoom-id'): name},
      };
      final repos = await _pump(
        tester,
        size: const Size(900, 1400),
        seed: (repos) => repos.userGlossary.upsert(
          UserGlossaryEntry(
            id: 'zoom-id',
            kindName: UserGlossaryEntryKind.customFigure.name,
            name: 'role1s zoom',
            definition: 'A zoom.',
            description: 'Fast.',
            payload: const {
              'template': '{move}',
              'defaultBeats': 8,
              'params': <Object?>[],
            },
            createdAt: _tie,
          ),
        ),
      );
      await tester.runAsync(
        () => _queueTie(repos, [
          ('custom_dialects', [mine('whizz')], [mine('swoosh')]),
        ]),
      );
      await _open(tester);
      expect(find.textContaining('larks zoom → whizz'), findsOneWidget);
      expect(find.textContaining('larks zoom → swoosh'), findsOneWidget);
      expect(find.textContaining('userFigure:'), findsNothing);
    });

    testWidgets('a dialect\'s wording for a move after another figure is named '
        'by its move (#2996)', (tester) async {
      Map<String, Object?> mine(String wording) => {
        'name': 'Mine',
        'moveWordings': {gerundWordingKey('swing'): wording},
      };
      final repos = await _pump(tester, size: const Size(900, 1400));
      await tester.runAsync(
        () => _queueTie(repos, [
          ('custom_dialects', [mine('twirling')], [mine('whirling')]),
        ]),
      );
      await _open(tester);
      for (final wording in ['twirling', 'whirling']) {
        expect(
          find.textContaining('swing, after another figure → $wording'),
          findsOneWidget,
        );
      }
      expect(find.textContaining('gerund:'), findsNothing);
    });

    testWidgets('each version says when it was changed, when that tells '
        'them apart', (tester) async {
      final repos = await _pump(tester);
      await tester.runAsync(
        () => _queueTie(repos, [
          (
            'custom_dialects',
            [
              {'name': 'Mine'},
            ],
            [
              {'name': 'Theirs'},
            ],
          ),
        ], remoteLater: const Duration(days: 2)),
      );
      await _open(tester);

      // One line per version, two days apart (dates themselves depend on the
      // test machine's time zone).
      expect(find.textContaining('Changed '), findsNWidgets(2));
    });

    testWidgets('an exact tie shows no times: they would be the same', (
      tester,
    ) async {
      final repos = await _pump(tester);
      await tester.runAsync(
        () => _queueTie(repos, [('theme_mode', 'dark', 'light')]),
      );
      await _open(tester);

      expect(find.textContaining('Changed '), findsNothing);
    });

    testWidgets('a dance shows the figures that differ, by section', (
      tester,
    ) async {
      final repos = await _pump(tester, size: const Size(400, 1400));
      await tester.runAsync(
        () => _queueDanceTie(
          repos,
          local: [
            Figure(move: 'swing', params: const {'beats': 16}),
            Figure(move: 'circle', params: const {'beats': 8}),
          ],
          remote: [
            Figure(move: 'swing', params: const {'beats': 16}),
            Figure(move: 'star', params: const {'beats': 8}),
          ],
        ),
      );
      await _open(tester);

      expect(find.text('Differs in: Figures'), findsOneWidget);
      // Only the figure that differs is shown, under the section it starts
      // in; the swing both versions share is not repeated.
      expect(find.text('A2'), findsOneWidget);
      expect(find.text('This device: circle left 3 places'), findsOneWidget);
      expect(find.text('Another device: star left 4 places'), findsOneWidget);
      expect(find.text('A1'), findsNothing);
    });

    testWidgets('headings, comments and diagrams are named by what they are, '
        'under no section and with no count (ADR-014)', (tester) async {
      final repos = await _pump(tester, size: const Size(400, 1400));
      await tester.runAsync(
        () => _queueDanceTie(
          repos,
          local: [
            headingLine('Part 2'),
            diagramLine('x  o', caption: 'The end'),
            diagramLine('x'),
            commentLine('All home'),
          ],
          remote: [
            commentLine('Part 2'),
            diagramLine('o  x', caption: 'The end'),
            headingLine('Encore'),
            commentLine('All home', note: 'role1s rest'),
          ],
        ),
      );
      await _open(tester);
      for (final line in [
        'This device: Heading: Part 2',
        'Another device: Comment: Part 2',
        // Alike but for the picture, so the picture is shown.
        'This device: Diagram: The end\nx  o',
        'Another device: Diagram: The end\no  x',
        'This device: Diagram',
        'Another device: Heading: Encore',
        'This device: Comment: All home',
        'Another device: Comment: All home · note: larks rest',
      ]) {
        expect(find.text(line), findsOneWidget, reason: line);
      }
      expect(find.text('A1'), findsNothing);
      expect(find.textContaining('0 beats'), findsNothing);
    });

    testWidgets('a step left out of the count on one device says so, under '
        'its own label (ADR-014 §5 and §6)', (tester) async {
      final repos = await _pump(tester, size: const Size(400, 1400));
      Figure star({bool uncounted = false, String? label}) => testFigure(
        move: 'star',
        params: const {'hand': 'left', 'beats': 8},
      ).withStepMarks(uncounted: uncounted, phraseLabel: label);
      await tester.runAsync(
        () => _queueDanceTie(
          repos,
          local: [star(uncounted: true, label: 'Tag')],
          remote: [star()],
        ),
      );
      await _open(tester);
      expect(find.text('Tag'), findsOneWidget);
      expect(find.textContaining('8 beats, not counted'), findsOneWidget);
      expect(find.textContaining('8 beats'), findsNWidgets(2));
    });

    testWidgets('a formation that differs only in what the shape leaves out '
        'says how (ADR-009)', (tester) async {
      final repos = await _pump(tester, size: const Size(400, 1400));
      Map<String, Object?> formation(int couple) => {
        'shape': 'threeCoupleLongways',
        'improper': true,
        'fields': {
          'shape': 'longways',
          'setSize': 3,
          'unit': 'couple',
          'minorSet': 'none',
          'improperCouples': [couple],
        },
      };
      await tester.runAsync(() async {
        await repos.dances.create(
          Dance(
            id: 'd1',
            title: 'A Test Dance',
            form: DanceForm.ecd,
            formation: EcdFormationFields.tryFromJson(
              formation(1)['fields'],
            )!.toFormation(),
            createdAt: _tie,
            updatedAt: _tie,
          ),
        );
        await _queueRecordTie(
          repos,
          SyncRecordKind.dance,
          'd1',
          (body) => {...body, 'formation': formation(2)},
        );
      });
      await _open(tester);
      expect(
        find.textContaining('Three-couple longways, 1s improper'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Three-couple longways, 2s improper'),
        findsOneWidget,
      );
    });

    for (final (form, texts) in [
      (
        DanceForm.ecd,
        [
          'Longways, 8 couples — Becket; Becket: Clockwise',
          'Longways, 8 couples — Becket; Becket: Direction not stated',
        ],
      ),
      // Fields an older build left when it changed the type say nothing.
      (
        DanceForm.contra,
        ['Longways — Becket', 'Longways — Becket (other details differ)'],
      ),
    ]) {
      testWidgets('two ${form.name} formations that read alike say what '
          'differs', (tester) async {
        final repos = await _pump(tester, size: const Size(400, 1400));
        await tester.runAsync(() async {
          await repos.dances.create(
            Dance(
              id: 'd1',
              title: 'A Test Dance',
              form: form,
              formation: EcdFormationFields(
                shape: EcdSetShape.longways,
                setSize: EcdSetSize.of(8),
                becket: EcdBecket.clockwise,
              ).toFormation(),
              createdAt: _tie,
              updatedAt: _tie,
            ),
          );
          await _queueRecordTie(repos, SyncRecordKind.dance, 'd1', (body) {
            final formation = body['formation']! as Map;
            final fields = formation['fields']! as Map;
            return {
              ...body,
              'formation': {
                ...formation,
                'fields': {...fields, 'becket': 'unspecified'},
              },
            };
          });
        });
        await _open(tester);
        expect(find.text('This device: ${texts.first}'), findsOneWidget);
        expect(find.text('Another device: ${texts.last}'), findsOneWidget);
      });
    }

    // Decision sheet question 66's note: an imported dancer word kept as a
    // note is stored as its canonical token and shown in the reader's
    // dialect, here too.
    testWidgets('a figure that differs only in its note shows the note in '
        'role words, not as stored', (tester) async {
      final repos = await _pump(tester, size: const Size(400, 1400));
      await tester.runAsync(
        () => _queueDanceTie(
          repos,
          local: [
            Figure(move: 'swing', params: const {'beats': 16}, note: 'role2s'),
          ],
          remote: [
            Figure(move: 'swing', params: const {'beats': 16}, note: 'role1s'),
          ],
        ),
      );
      await _open(tester);

      expect(find.textContaining('robins'), findsOneWidget);
      expect(find.textContaining('larks'), findsOneWidget);
      expect(find.textContaining('role2s'), findsNothing);
      expect(find.textContaining('role1s'), findsNothing);
    });

    testWidgets('a use of a figure of your own shows the figure\'s current '
        'wording, not the line its dance stored (#1023)', (tester) async {
      await _pump(
        tester,
        size: const Size(400, 1400),
        seed: (repos) async {
          await repos.userGlossary.upsert(
            UserGlossaryEntry(
              id: 'zoom-id',
              kindName: UserGlossaryEntryKind.customFigure.name,
              name: 'zoom',
              definition: 'A zoom.',
              description: 'Fast.',
              payload: {
                'template': '{who} {move} around',
                'defaultBeats': 8,
                'params': [
                  {'key': 'who', 'kind': 'dancerSet'},
                ],
              },
              createdAt: _tie,
            ),
          );
          await _queueDanceTie(
            repos,
            local: [
              userFigureUseFigure(
                id: 'zoom-id',
                args: const {'who': 'role1s'},
                text: 'a stale stored line',
                beats: 8,
              ),
            ],
            remote: [
              Figure(move: 'circle', params: const {'beats': 8}),
            ],
          );
        },
      );
      await tester.pumpAndSettle();
      await _open(tester);

      expect(find.text('This device: larks zoom around'), findsOneWidget);
      expect(find.textContaining('a stale stored line'), findsNothing);
    });
  });

  group('combine both', () {
    testWidgets('is offered for a list, not for a single setting', (
      tester,
    ) async {
      final repos = await _pump(tester, size: const Size(400, 1400));
      await tester.runAsync(
        () => _queueTie(repos, [
          ('theme_mode', 'dark', 'light'),
          (
            'custom_dialects',
            [
              {'name': 'Mine'},
            ],
            [
              {'name': 'Theirs'},
            ],
          ),
        ]),
      );
      await _open(tester);

      expect(
        find.byKey(
          const ValueKey('sync-conflict-option-custom_dialects-combine'),
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('sync-conflict-option-theme_mode-combine')),
        findsNothing,
      );
      expect(find.text('Keeps all 2 items from both devices'), findsOneWidget);
    });

    testWidgets('asks which version to keep of each entry both changed '
        'before it can be saved, then keeps everything', (tester) async {
      final repos = await _pump(tester, size: const Size(400, 1600));
      await tester.runAsync(
        () => _queueTie(repos, [
          (
            'custom_dialects',
            [
              {'name': 'Shared', 'v': 'mine'},
              {'name': 'Mine only'},
            ],
            [
              {'name': 'Shared', 'v': 'theirs'},
              {'name': 'Theirs only'},
            ],
          ),
        ]),
      );
      await _open(tester);

      await tester.tap(find.text('Combine both'));
      await tester.pump();
      FilledButton apply() => tester.widget<FilledButton>(
        find.byKey(const ValueKey('sync-conflict-apply')),
      );
      expect(
        apply().onPressed,
        isNull,
        reason: 'the entry both changed has no choice yet',
      );

      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('sync-conflict-entry-Shared')),
          matching: find.text('Another device'),
        ),
      );
      await tester.pump();
      expect(apply().onPressed, isNotNull);

      await _apply(tester);

      expect(
        await tester.runAsync(() => repos.settings.get('custom_dialects')),
        [
          {'name': 'Shared', 'v': 'theirs'},
          {'name': 'Mine only'},
          {'name': 'Theirs only'},
        ],
      );
    });

    testWidgets('is unavailable, and says why, when the result would be too '
        'long to keep', (tester) async {
      final repos = await _pump(tester, size: const Size(400, 1400));
      await tester.runAsync(
        () => _queueTie(repos, [
          (
            'custom_dialects',
            [
              for (var i = 0; i < syncMaxCustomDialects; i++) {'name': 'm$i'},
            ],
            [
              {'name': 'theirs'},
            ],
          ),
        ]),
      );
      await _open(tester);

      final combine = tester.widget<RadioListTile<String>>(
        find.byKey(
          const ValueKey('sync-conflict-option-custom_dialects-combine'),
        ),
      );
      expect(combine.enabled, isFalse);
      expect(
        find.text(
          "Can't combine: together these would be 129, and this list holds "
          'at most 128.',
        ),
        findsOneWidget,
      );
    });

    group('for walkthrough snippets with more versions between them than the '
        'app keeps', () {
      const signature = 'swing(who=partner)';
      const warning =
          'Some older wordings of your snippets will be lost: together there '
          'are more than the app can keep.';
      final full = [
        for (var i = 0; i < kMaxSnippetConflictValues; i++) 'version $i',
      ];
      Map<String, Object?> library(
        List<String> versions, {
        String text = 'Swing.',
      }) => WalkthroughSnippetLibrary(
        {signature: text},
        conflicts: {signature: versions},
      ).toJson();
      Future<void> queue(
        CompendiumRepositories repos,
        List<String> mine, {
        String theirText = 'Swing.',
        int? myDialects,
      }) => _queueTie(repos, [
        (
          'walkthrough_snippets',
          library(mine),
          library(['another version'], text: theirText),
        ),
        if (myDialects != null)
          (
            'custom_dialects',
            [
              for (var i = 0; i < myDialects; i++) {'name': 'm$i'},
            ],
            [
              {'name': 'theirs'},
            ],
          ),
      ]);
      Future<WalkthroughSnippetLibrary> stored(
        WidgetTester tester,
        CompendiumRepositories repos,
      ) async => WalkthroughSnippetLibrary.fromJson(
        ((await tester.runAsync(
                  () => repos.settings.get('walkthrough_snippets'),
                ))!
                as Map)
            .cast<String, Object?>(),
      );
      // Sorted first, so the combination keeps it and drops 'version 9'; no
      // single device's version looks like this.
      final combined = ['another version', ...full]..sort();
      final kept = combined.take(kMaxSnippetConflictValues).toList();
      Finder combineOption(String key) =>
          find.byKey(ValueKey('sync-conflict-option-$key-combine'));
      const changedMessage =
          'Some of these versions have changed, so nothing was saved. Check '
          'your choices and save again. If that fails, sync first.';

      FilledButton apply(WidgetTester tester) => tester.widget<FilledButton>(
        find.byKey(const ValueKey('sync-conflict-apply')),
      );

      testWidgets('warns, and can still be chosen', (tester) async {
        final repos = await _pump(tester, size: const Size(400, 1400));
        await tester.runAsync(() => queue(repos, full));
        await _open(tester);

        expect(find.textContaining(warning), findsOneWidget);
        // The snippets themselves match, so the comparison says that what
        // differs is not shown, rather than only counting what is the same.
        expect(
          find.text(
            "These versions differ only in details this view doesn't show.",
          ),
          findsOneWidget,
        );
        expect(find.textContaining('the same on both'), findsNothing);

        await tester.tap(find.text('Combine both'));
        await tester.pump();
        await _apply(tester);

        expect((await stored(tester, repos)).conflicts[signature], kept);
      });

      testWidgets('is not saved without the warning when the versions arrive '
          'after it was picked', (tester) async {
        final repos = await _pump(tester, size: const Size(400, 1400));
        await tester.runAsync(() => queue(repos, ['one version']));
        await _open(tester);
        expect(find.textContaining(warning), findsNothing);
        await tester.tap(find.text('Combine both'));
        await tester.pump();
        expect(apply(tester).onPressed, isNotNull);

        await tester.runAsync(() => queue(repos, full));
        await _apply(tester);

        expect(find.text(changedMessage), findsOneWidget);
        expect(find.textContaining(warning), findsOneWidget);
        expect(
          apply(tester).onPressed,
          isNull,
          reason: 'picked before the option warned, so it is asked again',
        );
      });

      testWidgets('is saved with the version picked for a snippet both '
          'changed', (tester) async {
        final repos = await _pump(tester, size: const Size(400, 1400));
        await tester.runAsync(
          () => queue(repos, full, theirText: 'Their swing.'),
        );
        await _open(tester);
        await tester.tap(find.text('Combine both'));
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(
            of: find.byKey(const ValueKey('sync-conflict-entry-$signature')),
            matching: find.text('Another device'),
          ),
        );
        await tester.pump();
        await _apply(tester);

        final library = await stored(tester, repos);
        expect(library.snippets, {signature: 'Their swing.'});
        expect(library.conflicts[signature], kept);
      });

      testWidgets('can be chosen after an undo', (tester) async {
        final repos = await _pump(tester, size: const Size(400, 1400));
        await tester.runAsync(() => queue(repos, full));
        await _open(tester);
        await tester.tap(find.text('This device'));
        await tester.pump();
        await _apply(tester);
        expect(
          (await stored(tester, repos)).conflicts[signature],
          hasLength(kMaxSnippetConflictValues),
        );
        expect((await stored(tester, repos)).conflicts[signature], isNot(kept));

        await tester.tap(find.byKey(const ValueKey('sync-conflict-undo')));
        await tester.pumpAndSettle();
        expect(find.textContaining(warning), findsOneWidget);
        await tester.tap(find.text('Combine both'));
        await tester.pump();
        await _apply(tester);

        expect((await stored(tester, repos)).conflicts[signature], kept);
      });

      testWidgets('and other picks are what was picked after a refused save, '
          'and a pick whose conflict has gone does not block saving', (
        tester,
      ) async {
        final repos = await _pump(tester, size: const Size(400, 3200));
        Future<void> queueAll({required int dialects, required bool theme}) =>
            _queueTie(repos, [
              (
                'walkthrough_snippets',
                library(full),
                library(['another version'], text: 'Their swing.'),
              ),
              (
                'custom_dialects',
                [
                  for (var i = 0; i < dialects; i++) {'name': 'm$i'},
                ],
                [
                  {'name': 'theirs'},
                ],
              ),
              (
                'custom_dialects_ecd',
                [
                  {'name': 'my English'},
                ],
                [
                  {'name': 'their English'},
                ],
              ),
              if (theme) ('theme_mode', 'dark', 'light'),
            ]);
        await tester.runAsync(() => queueAll(dialects: 1, theme: true));
        await _open(tester);
        for (final key in ['walkthrough_snippets', 'custom_dialects']) {
          await tester.tap(combineOption(key));
          await tester.pumpAndSettle();
        }
        await tester.tap(
          find.descendant(
            of: find.byKey(const ValueKey('sync-conflict-entry-$signature')),
            matching: find.text('Another device'),
          ),
        );
        for (final key in ['custom_dialects_ecd', 'theme_mode']) {
          await tester.tap(
            find.byKey(ValueKey('sync-conflict-option-$key-local')),
          );
        }
        await tester.pump();

        // The dialects outgrow their list, and the theme's conflict goes.
        await tester.runAsync(
          () => queueAll(dialects: syncMaxCustomDialects, theme: false),
        );
        await _apply(tester);
        expect(
          find.byKey(const ValueKey('sync-conflict-option-theme_mode-local')),
          findsNothing,
        );
        await _apply(tester);

        final snippets = await stored(tester, repos);
        expect(snippets.snippets, {signature: 'Their swing.'});
        expect(snippets.conflicts[signature], kept);
        expect(
          await tester.runAsync(
            () => repos.settings.get('custom_dialects_ecd'),
          ),
          [
            {'name': 'my English'},
          ],
          reason: 'this device\'s set was picked, not a combination',
        );
        expect(
          find.byKey(
            const ValueKey('sync-conflict-option-custom_dialects-local'),
          ),
          findsOneWidget,
          reason: 'only the refused choice is left to make',
        );
        expect(combineOption('walkthrough_snippets'), findsNothing);
      });

      for (final changes in [false, true]) {
        testWidgets('${changes ? 'has to be picked again' : 'stays picked'} '
            'when another choice is refused and the snippets '
            '${changes ? 'changed too' : 'did not change'}', (tester) async {
          final repos = await _pump(tester, size: const Size(400, 2400));
          await tester.runAsync(() => queue(repos, full, myDialects: 1));
          await _open(tester);
          for (final key in ['walkthrough_snippets', 'custom_dialects']) {
            await tester.tap(combineOption(key));
            await tester.pump();
          }

          // The dialects change, so the save is refused.
          await tester.runAsync(
            () => queue(repos, changes ? ['one version'] : full, myDialects: 2),
          );
          await _apply(tester);
          expect(find.text(changedMessage), findsOneWidget);
          if (changes) {
            expect(apply(tester).onPressed, isNull);
          } else {
            await _apply(tester);
            expect((await stored(tester, repos)).conflicts[signature], kept);
          }
        });
      }
    });

    for (final changed in ['the other device', 'this device']) {
      testWidgets('asks again, saving nothing, when $changed changes an entry '
          'while the choice is open', (tester) async {
        const signature = 'swing(who=partner)';
        Map<String, Object?> library(String text) =>
            WalkthroughSnippetLibrary({signature: text}).toJson();
        Future<void> queue(
          CompendiumRepositories repos,
          String mine,
          String theirs,
        ) => _queueTie(repos, [
          ('walkthrough_snippets', library(mine), library(theirs)),
          // A second conflict that does not change.
          ('theme_mode', 'dark', 'light'),
        ]);
        final repos = await _pump(tester, size: const Size(400, 2400));
        // The snippet both have is the same, so no entry needs a pick.
        await tester.runAsync(
          () => _queueTie(repos, [
            (
              'walkthrough_snippets',
              library('Swing.'),
              WalkthroughSnippetLibrary({
                signature: 'Swing.',
                'balance(who=partner)': 'Balance.',
              }).toJson(),
            ),
            ('theme_mode', 'dark', 'light'),
          ]),
        );
        await _open(tester);
        await tester.tap(find.text('Combine both'));
        await tester.pump();
        await tester.tap(
          find.byKey(const ValueKey('sync-conflict-option-theme_mode-local')),
        );
        await tester.pump();

        final ours = changed == 'this device' ? 'My new text.' : 'Swing.';
        final theirs = changed == 'this device' ? 'Swing.' : 'Their new text.';
        await tester.runAsync(() => queue(repos, ours, theirs));
        await _apply(tester);

        expect(
          find.text(
            'Some of these versions have changed, so nothing was saved. Check '
            'your choices and save again. If that fails, sync first.',
          ),
          findsOneWidget,
        );
        expect(
          await tester.runAsync(
            () => repos.settings.get('walkthrough_snippets'),
          ),
          library(ours),
        );
        // The choice that did not change is still picked.
        expect(
          tester
              .widgetList<RadioGroup<String>>(find.byType(RadioGroup<String>))
              .where((group) => group.groupValue != null),
          hasLength(1),
        );
        // The combination is not. Picking it again asks which text to keep.
        expect(
          find.byKey(
            const ValueKey('sync-conflict-pick-each-walkthrough_snippets'),
          ),
          findsNothing,
        );
        await tester.tap(find.text('Combine both'));
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(
            of: find.byKey(const ValueKey('sync-conflict-entry-$signature')),
            matching: find.text('Another device'),
          ),
        );
        await tester.pump();
        await _apply(tester);
        expect(
          await tester.runAsync(
            () => repos.settings.get('walkthrough_snippets'),
          ),
          library(theirs),
        );
        expect(
          await tester.runAsync(
            () => SyncReviewQueueResolver(
              CompendiumSyncStorage(repos),
            ).conflictCount(),
          ),
          0,
          reason: 'the unchanged choice was saved too',
        );
      });
    }

    testWidgets('is no longer picked once a refused save finds the result '
        'would be too long to keep', (tester) async {
      Future<void> queue(CompendiumRepositories repos, int mine) =>
          _queueTie(repos, [
            (
              'custom_dialects',
              [
                for (var i = 0; i < mine; i++) {'name': 'm$i'},
              ],
              [
                {'name': 'theirs'},
              ],
            ),
          ]);
      final repos = await _pump(tester, size: const Size(400, 1400));
      await tester.runAsync(() => queue(repos, 1));
      await _open(tester);
      await tester.tap(find.text('Combine both'));
      await tester.pump();
      FilledButton apply() => tester.widget<FilledButton>(
        find.byKey(const ValueKey('sync-conflict-apply')),
      );
      expect(apply().onPressed, isNotNull);

      // This device's set grows, and a sync queues the conflict afresh, while
      // the choice is open.
      await tester.runAsync(() => queue(repos, syncMaxCustomDialects));
      await _apply(tester);

      expect(
        find.text(
          'Some of these versions have changed, so nothing was saved. Check '
          'your choices and save again. If that fails, sync first.',
        ),
        findsOneWidget,
      );
      expect(
        tester
            .widget<RadioListTile<String>>(
              find.byKey(
                const ValueKey('sync-conflict-option-custom_dialects-combine'),
              ),
            )
            .enabled,
        isFalse,
      );
      expect(
        apply().onPressed,
        isNull,
        reason: 'the pick is an option that is no longer available',
      );
      expect(
        tester
            .widget<RadioGroup<String>>(find.byType(RadioGroup<String>))
            .groupValue,
        isNull,
      );
    });
  });

  testWidgets("a picked version of another device's that is replaced is not "
      'saved, and is no longer picked', (tester) async {
    final repos = await _pump(tester);
    await tester.runAsync(
      () => _queueTie(repos, [('theme_mode', 'dark', 'light')]),
    );
    await _open(tester);
    await tester.tap(find.text('Another device'));
    await tester.pump();

    await tester.runAsync(
      () => _queueTie(repos, [('theme_mode', 'dark', 'system')]),
    );
    await _apply(tester);

    expect(
      find.text(
        'Some of these versions have changed, so nothing was saved. Check '
        'your choices and save again. If that fails, sync first.',
      ),
      findsOneWidget,
    );
    expect(
      await tester.runAsync(() => repos.settings.get('theme_mode')),
      'dark',
    );
    expect(
      tester
          .widget<FilledButton>(
            find.byKey(const ValueKey('sync-conflict-apply')),
          )
          .onPressed,
      isNull,
    );
  });

  testWidgets('a combination is no longer picked once this device\'s copy was '
      'edited, before a sync lists it again', (tester) async {
    final repos = await _pump(tester, size: const Size(400, 1400));
    await tester.runAsync(
      () => _queueTie(repos, [
        (
          'custom_dialects',
          [
            {'name': 'mine'},
          ],
          [
            {'name': 'theirs'},
          ],
        ),
      ]),
    );
    await _open(tester);
    await tester.tap(find.text('Combine both'));
    await tester.pump();
    await tester.runAsync(
      () => repos.settings.set('custom_dialects', [
        {'name': 'mine'},
        {'name': 'added here'},
      ], at: _tie.add(const Duration(minutes: 1))),
    );
    await _apply(tester);

    expect(find.byKey(const ValueKey('sync-conflict-error')), findsOneWidget);
    expect(_applyButton(tester).onPressed, isNull);
  });

  testWidgets('this device\'s version is no longer picked once it is gone', (
    tester,
  ) async {
    final repos = await _pump(tester, size: const Size(400, 1400));
    await tester.runAsync(
      () => _queueTie(repos, [('theme_mode', 'dark', 'light')]),
    );
    await _open(tester);
    await tester.tap(find.text('This device'));
    await tester.pump();
    await tester.runAsync(() => _queueWithoutLocal(repos, ['light', 'system']));
    await _apply(tester);

    expect(find.text('This device'), findsNothing);
    expect(_applyButton(tester).onPressed, isNull);
  });

  testWidgets('a refused save says nothing more once no conflict is left', (
    tester,
  ) async {
    final repos = await _pump(tester);
    await tester.runAsync(
      () => _queueTie(repos, [('theme_mode', 'dark', 'light')]),
    );
    await _open(tester);
    await tester.tap(find.text('Another device'));
    await tester.pump();
    await tester.runAsync(
      () => CompendiumSyncStorage(repos).refreshConflictReviews(const []),
    );
    await _apply(tester);

    expect(find.text('Nothing needs choosing right now.'), findsOneWidget);
    expect(find.byKey(const ValueKey('sync-conflict-error')), findsNothing);
  });

  testWidgets('a version this device cannot store is refused as that', (
    tester,
  ) async {
    final repos = await _pump(tester);
    await tester.runAsync(
      () => _queueDanceTie(
        repos,
        local: const [],
        remote: const [],
        remoteAuthorIds: ['not-here'],
      ),
    );
    await _open(tester);
    await tester.tap(find.text('Another device').first);
    await tester.pump();
    await _apply(tester);

    expect(find.text(_notStored), findsOneWidget);
  });

  testWidgets('a refused save still says so when the list cannot be read '
      'again', (tester) async {
    late final CompendiumRepositories repos;
    repos = await _pump(
      tester,
      runWrite: <T>(write) async {
        try {
          return await write();
        } finally {
          await repos.db.close();
        }
      },
    );
    await tester.runAsync(
      () => _queueTie(repos, [('theme_mode', 'dark', 'light')]),
    );
    await _open(tester);
    await tester.tap(find.text('Another device'));
    await tester.pump();
    await tester.runAsync(
      () => _queueTie(repos, [('theme_mode', 'dark', 'system')]),
    );
    await _apply(tester);

    expect(find.byKey(const ValueKey('sync-conflict-error')), findsOneWidget);
  });

  testWidgets('choosing again after an undo says when this device cannot '
      'store the version', (tester) async {
    final repos = await _pump(tester);
    await tester.runAsync(
      () => _queueDanceTie(
        repos,
        local: const [],
        remote: [Figure(move: 'swing')],
      ),
    );
    final earlier = (await tester.runAsync(() async {
      final storage = CompendiumSyncStorage(repos);
      final row = (await repos.syncLocal.listReviewQueue()).single;
      final done = await storage.resolveConflicts([
        SyncConflictDecision(
          kind: row.kind,
          recordId: row.recordId,
          keepCandidateHash: row.candidateHash,
        ),
      ], now: () => _tie);
      return done.reconsiderations.single;
    }))!;
    final before = earlier.before!;
    unawaited(
      showSyncConflictSheet(
        tester.element(find.byKey(const ValueKey('open'))),
        reconsider: [
          SyncConflictReconsideration(
            kind: earlier.kind,
            recordId: earlier.recordId,
            before: SyncRecordBlob(
              v: before.v,
              kind: before.kind,
              id: before.id,
              updatedAt: before.updatedAt,
              deletedAt: null,
              existenceAt: before.existenceAt,
              body: {
                ...before.body,
                'authorIds': ['not-here'],
              },
            ),
            offered: earlier.offered,
            writtenWireHash: earlier.writtenWireHash,
            writtenAt: earlier.writtenAt,
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('This device').first);
    await tester.pump();
    await _apply(tester);

    expect(find.text(_notStored), findsOneWidget);
  });

  group('undo', () {
    Future<void> saveOtherDevicesTheme(
      WidgetTester tester,
      CompendiumRepositories repos,
    ) async {
      await tester.runAsync(
        () => _queueTie(repos, [('theme_mode', 'dark', 'light')]),
      );
      await _open(tester);
      await tester.tap(find.text('Another device'));
      await tester.pump();
      await _apply(tester);
    }

    testWidgets('the saved prompt is transient: it floats and times out '
        'rather than persisting until dismissed (#463)', (tester) async {
      final repos = await _pump(tester);
      await saveOtherDevicesTheme(tester, repos);

      final snackBar = tester.widget<SnackBar>(
        find.byKey(const ValueKey('sync-conflict-saved')),
      );
      // The prompt runs its own timer (so hover and focus can hold it), so
      // the scaffold's `persist` no longer says whether it times out; the
      // pump below does.
      expect(snackBar.behavior, SnackBarBehavior.floating);

      await tester.pump(snackBar.duration);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('sync-conflict-saved')), findsNothing);
    });

    testWidgets('reopens the choice with the earlier versions; picking again '
        'saves the new choice', (tester) async {
      final repos = await _pump(tester);
      await saveOtherDevicesTheme(tester, repos);
      expect(
        await tester.runAsync(() => repos.settings.get('theme_mode')),
        'light',
      );
      expect(find.text('Your choices are saved.'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('sync-conflict-undo')));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Choose again between the versions you had. Nothing changes until '
          'you save.',
        ),
        findsOneWidget,
      );
      expect(find.text('dark'), findsOneWidget);
      expect(find.text('light'), findsOneWidget);
      expect(
        await tester.runAsync(() => repos.settings.get('theme_mode')),
        'light',
        reason: 'reopening changes nothing',
      );

      await tester.tap(find.text('This device'));
      await tester.pump();
      await _apply(tester);

      expect(
        await tester.runAsync(() => repos.settings.get('theme_mode')),
        'dark',
      );
    });

    testWidgets('closing the reopened choice without picking changes '
        'nothing', (tester) async {
      final repos = await _pump(tester);
      await saveOtherDevicesTheme(tester, repos);

      await tester.tap(find.byKey(const ValueKey('sync-conflict-undo')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('sync-conflict-later')));
      await tester.pumpAndSettle();

      expect(
        await tester.runAsync(() => repos.settings.get('theme_mode')),
        'light',
      );
    });
  });

  group('showing every saved detail', () {
    testWidgets('a program whose versions differ only in pay shows the pay, '
        'even while Show pay is off (#2355)', (tester) async {
      Map<String, Object?> body(int pay, String currency) => {
        'id': 'p1',
        'title': 'Night',
        'status': 'draft',
        'notes': '',
        'hideAlternates': false,
        'slots': const <Object?>[],
        'payMinorUnits': pay,
        'payCurrency': currency,
        'createdAt': '2026-09-01T00:00:00.000Z',
      };
      final theirs = SyncRecordBlob(
        kind: SyncRecordKind.program,
        id: 'p1',
        updatedAt: DateTime.utc(2026, 9, 30),
        deletedAt: null,
        existenceAt: DateTime.utc(2026, 9, 30),
        body: body(30000, 'EUR'),
      );
      final showPay = ValueNotifier<bool>(false);
      addTearDown(showPay.dispose);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          builder: (context, child) =>
              ShowProgramPayScope(notifier: showPay, child: child!),
          home: Scaffold(
            body: SingleChildScrollView(
              child: SyncConflictComparison(
                group: SyncConflictGroup(
                  kind: SyncRecordKind.program,
                  recordId: 'p1',
                  localBody: body(25000, 'USD'),
                  candidates: syncConflictGroupFor(
                    SyncConflictReconsideration(
                      kind: SyncRecordKind.program,
                      recordId: 'p1',
                      before: null,
                      offered: [theirs],
                      writtenWireHash: 'written',
                      writtenAt: DateTime.utc(2026, 9, 30),
                    ),
                  ).candidates,
                ),
                lookups: const SyncConflictLookups(),
              ),
            ),
          ),
        ),
      );

      expect(find.textContaining('250.00 USD'), findsOneWidget);
      expect(find.textContaining('300.00 EUR'), findsOneWidget);
    });

    testWidgets('people stored family name first are set apart with '
        'semicolons in the author and interpreter lists', (tester) async {
      Map<String, Object?> body(String title) => {
        'id': 'd1',
        'title': title,
        'authorIds': const ['c1', 'c2'],
        'interpreterIds': const ['c2', 'c1'],
        'tagIds': const ['t1', 't2'],
        'createdAt': '2026-09-01T00:00:00.000Z',
      };
      final theirs = SyncRecordBlob(
        kind: SyncRecordKind.dance,
        id: 'd1',
        updatedAt: DateTime.utc(2026, 9, 30),
        deletedAt: null,
        existenceAt: DateTime.utc(2026, 9, 30),
        body: {
          ...body('Hey Day!'),
          'authorIds': const ['c1'],
          'interpreterIds': const ['c2'],
          'tagIds': const ['t1'],
        },
      );
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: Scaffold(
            body: SingleChildScrollView(
              child: SyncConflictComparison(
                group: SyncConflictGroup(
                  kind: SyncRecordKind.dance,
                  recordId: 'd1',
                  localBody: body('Hey Day'),
                  candidates: syncConflictGroupFor(
                    SyncConflictReconsideration(
                      kind: SyncRecordKind.dance,
                      recordId: 'd1',
                      before: null,
                      offered: [theirs],
                      writtenWireHash: 'written',
                      writtenAt: DateTime.utc(2026, 9, 30),
                    ),
                  ).candidates,
                ),
                lookups: const SyncConflictLookups(
                  choreographers: {'c1': 'Sharp, Cecil', 'c2': 'Shaw, Pat'},
                  tags: {'t1': 'Easy, slow', 't2': 'Jig'},
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.textContaining('Sharp, Cecil; Shaw, Pat'), findsOneWidget);
      expect(find.textContaining('Shaw, Pat; Sharp, Cecil'), findsOneWidget);
      // Tags are not people: their list keeps the plain separator.
      expect(find.textContaining('Easy, slow, Jig'), findsOneWidget);
    });

    testWidgets('one of the user\'s own figures is compared in the active '
        'dialect, by what it becomes (#709)', (tester) async {
      final compound = canonicalJson(
        CompoundDefinition(
          params: const [],
          figures: [
            testFigure(move: 'swing', params: const {'who': 'partners'}),
          ],
          bindings: const [],
        ).toJson(),
      );
      Map<String, Object?> body(String definition, String payload) => {
        'id': 'g1',
        'kind': 'compound',
        'name': 'role1s spiral',
        'definition': definition,
        'description': 'Round.',
        'keywords': const <String>[],
        'notes': null,
        'payload': payload,
        'createdAt': '2026-09-01T00:00:00.000Z',
      };
      final theirs = SyncRecordBlob(
        kind: SyncRecordKind.glossaryEntry,
        id: 'g1',
        updatedAt: DateTime.utc(2026, 9, 30),
        deletedAt: null,
        existenceAt: DateTime.utc(2026, 9, 30),
        body: body('role2s lead.', '{not json'),
      );
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: Scaffold(
            body: SingleChildScrollView(
              child: SyncConflictComparison(
                group: SyncConflictGroup(
                  kind: SyncRecordKind.glossaryEntry,
                  recordId: 'g1',
                  localBody: body('role1s lead.', compound),
                  candidates: syncConflictGroupFor(
                    SyncConflictReconsideration(
                      kind: SyncRecordKind.glossaryEntry,
                      recordId: 'g1',
                      before: null,
                      offered: [theirs],
                      writtenWireHash: 'written',
                      writtenAt: DateTime.utc(2026, 9, 30),
                    ),
                  ).candidates,
                ),
                lookups: const SyncConflictLookups(),
              ),
            ),
          ),
        ),
      );

      expect(find.text('Definition'), findsOneWidget);
      expect(find.textContaining('larks lead.'), findsOneWidget);
      expect(find.textContaining('robins lead.'), findsOneWidget);
      expect(find.textContaining('role1s'), findsNothing);
      expect(find.text('What it is'), findsOneWidget);
      expect(find.textContaining('Combination · '), findsOneWidget);
      expect(find.textContaining('swing'), findsOneWidget);
      expect(find.textContaining('Needs repair'), findsOneWidget);
      expect(find.textContaining('{not json'), findsNothing);
    });

    testWidgets('a term, and the figure another device made of it, are '
        'compared by its dance form and its wording (#1023)', (tester) async {
      Map<String, Object?> body(String kind, String payload) => {
        'id': 'g1',
        'kind': kind,
        'name': 'zesty corners',
        'definition': 'A lively turn.',
        'description': 'Corners.',
        'keywords': const <String>[],
        'notes': null,
        'payload': payload,
        'createdAt': '2026-09-01T00:00:00.000Z',
      };
      final figure = canonicalJson(
        UserFigureDefinition(
          form: 'contra',
          template: '{move} with the role1s',
          defaultBeats: 8,
          params: const [],
        ).toJson(),
      );
      final theirs = SyncRecordBlob(
        kind: SyncRecordKind.glossaryEntry,
        id: 'g1',
        updatedAt: DateTime.utc(2026, 9, 30),
        deletedAt: null,
        existenceAt: DateTime.utc(2026, 9, 30),
        body: body('customFigure', figure),
      );
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: Scaffold(
            body: SingleChildScrollView(
              child: SyncConflictComparison(
                group: SyncConflictGroup(
                  kind: SyncRecordKind.glossaryEntry,
                  recordId: 'g1',
                  localBody: body('term', '{"form":"ecd"}'),
                  candidates: syncConflictGroupFor(
                    SyncConflictReconsideration(
                      kind: SyncRecordKind.glossaryEntry,
                      recordId: 'g1',
                      before: null,
                      offered: [theirs],
                      writtenWireHash: 'written',
                      writtenAt: DateTime.utc(2026, 9, 30),
                    ),
                  ).candidates,
                ),
                lookups: const SyncConflictLookups(),
              ),
            ),
          ),
        ),
      );

      expect(find.textContaining('Term · '), findsOneWidget);
      expect(find.textContaining('English (ECD)'), findsOneWidget);
      expect(find.textContaining('New figure · '), findsOneWidget);
      expect(find.textContaining('{move} with the larks'), findsOneWidget);
      expect(find.textContaining('Newer version'), findsNothing);
    });

    testWidgets('a merged-away record a version cites is named as the record '
        'it became', (tester) async {
      final theirs = SyncRecordBlob(
        kind: SyncRecordKind.dance,
        id: 'd1',
        updatedAt: DateTime.utc(2026, 9, 30),
        deletedAt: null,
        existenceAt: DateTime.utc(2026, 9, 30),
        body: {
          'id': 'd1',
          'title': 'Hey Day',
          'customFields': [
            {'fieldId': 'f2', 'value': 'Becket'},
          ],
        },
      );
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: Scaffold(
            body: SingleChildScrollView(
              child: SyncConflictComparison(
                group: SyncConflictGroup(
                  kind: SyncRecordKind.dance,
                  recordId: 'd1',
                  localBody: {
                    'id': 'd1',
                    'title': 'Hey Day',
                    'customFields': [
                      {'fieldId': 'f1', 'value': 'Improper'},
                    ],
                  },
                  candidates: syncConflictGroupFor(
                    SyncConflictReconsideration(
                      kind: SyncRecordKind.dance,
                      recordId: 'd1',
                      before: null,
                      offered: [theirs],
                      writtenWireHash: 'written',
                      writtenAt: DateTime.utc(2026, 9, 30),
                    ),
                  ).candidates,
                  aliases: const {
                    SyncRecordKind.customFieldDef: {'f2': 'f1'},
                  },
                ),
                lookups: const SyncConflictLookups(
                  customFields: {'f1': 'Formation note'},
                ),
              ),
            ),
          ),
        ),
      );

      expect(
        find.textContaining('Formation note: Becket'),
        findsOneWidget,
        reason: 'custom field f2 was merged into f1',
      );
      expect(find.textContaining('Not on this device'), findsNothing);
    });

    for (final (name, kind, id, edit, mine, theirs) in [
      (
        "a tag's colour",
        SyncRecordKind.tag,
        't1',
        (Map<String, Object?> body) => {...body, 'color': 0xFF445566},
        '#112233',
        '#445566',
      ),
      (
        "a venue's sponsor",
        SyncRecordKind.venue,
        'v1',
        (Map<String, Object?> body) => {...body, 'sponsor': 'LCFD'},
        'CDS',
        'LCFD',
      ),
    ]) {
      testWidgets('$name is shown when it is all that changed', (tester) async {
        final repos = await _pump(tester);
        await tester.runAsync(() async {
          expect(
            await repos.tags.upsert(
              Tag(id: 't1', name: 'Easy', color: 0xFF112233),
            ),
            't1',
          );
          await repos.venues.upsert(
            Venue(id: 'v1', name: 'Grange', sponsor: 'CDS'),
          );
          await _queueRecordTie(repos, kind, id, edit);
        });
        await _open(tester);

        expect(find.text('This device: $mine'), findsOneWidget);
        expect(find.text('Another device: $theirs'), findsOneWidget);
        expect(find.textContaining('only in details this view'), findsNothing);
      });
    }

    testWidgets("a program's linked and written venues are shown together", (
      tester,
    ) async {
      final repos = await _pump(tester);
      await tester.runAsync(() async {
        await repos.venues.upsert(Venue(id: 'v1', name: 'Grange Hall'));
        await repos.venues.upsert(Venue(id: 'v2', name: 'Town Hall'));
        await repos.programs.create(_program(venue: 'upstairs', venueId: 'v1'));
        await _queueRecordTie(
          repos,
          SyncRecordKind.program,
          'p1',
          (body) => {...body, 'venue': 'downstairs', 'venueId': 'v2'},
        );
      });
      await _open(tester);

      expect(find.text('This device: Grange Hall · upstairs'), findsOneWidget);
      expect(
        find.text('Another device: Town Hall · downstairs'),
        findsOneWidget,
      );
    });

    for (final (currency, units, mineText, theirsText) in [
      ('USD', 25050, '250.50 USD', '300.00 USD'),
      ('JPY', 5000, '5000 JPY', '6000 JPY'),
    ]) {
      testWidgets('a program pay in $currency is shown formatted, with its '
          'currency code', (tester) async {
        final repos = await _pump(tester);
        await tester.runAsync(() async {
          await repos.programs.create(
            Program(
              id: 'p1',
              title: 'Friday dance',
              payMinorUnits: units,
              payCurrency: currency,
              createdAt: _tie,
              updatedAt: _tie,
            ),
          );
          await _queueRecordTie(
            repos,
            SyncRecordKind.program,
            'p1',
            (body) => {
              ...body,
              'payMinorUnits': currency == 'JPY' ? 6000 : 30000,
            },
          );
        });
        await _open(tester);

        expect(find.text('This device: $mineText'), findsOneWidget);
        expect(find.text('Another device: $theirsText'), findsOneWidget);
        expect(find.textContaining('25050'), findsNothing);
      });
    }

    testWidgets('a program archived on one device only is shown as a '
        'difference', (tester) async {
      final repos = await _pump(tester);
      await tester.runAsync(() async {
        await repos.programs.create(
          Program(
            id: 'p1',
            title: 'Friday dance',
            createdAt: _tie,
            updatedAt: _tie,
          ),
        );
        await _queueRecordTie(
          repos,
          SyncRecordKind.program,
          'p1',
          (body) => {...body, 'archivedAt': '2026-09-15T12:00:00.000Z'},
        );
      });
      await _open(tester);

      expect(find.textContaining('Archived'), findsWidgets);
      expect(find.text('This device: Not set'), findsOneWidget);
      expect(find.textContaining('Another device: '), findsOneWidget);
      // A formatted value, never the raw wire timestamp.
      expect(find.textContaining('2026-09-15T'), findsNothing);
      expect(find.textContaining('only in details this view'), findsNothing);
    });

    testWidgets('two versions archived an hour apart on the same day read '
        'differently: the time is shown', (tester) async {
      final repos = await _pump(tester);
      await tester.runAsync(() async {
        await repos.programs.create(
          Program(
            id: 'p1',
            title: 'Friday dance',
            archivedAt: DateTime.utc(2026, 9, 15, 10),
            createdAt: _tie,
            updatedAt: _tie,
          ),
        );
        await _queueRecordTie(
          repos,
          SyncRecordKind.program,
          'p1',
          (body) => {...body, 'archivedAt': '2026-09-15T11:00:00.000Z'},
        );
      });
      await _open(tester);

      String valueOf(String prefix) => tester
          .widget<Text>(find.textContaining(prefix))
          .data!
          .substring(prefix.length);
      final mine = valueOf('This device: ');
      final theirs = valueOf('Another device: ');
      expect(mine, isNot('Not set'));
      expect(mine, isNot(theirs));
    });

    testWidgets("a dialect shows the terms that differ, not just its name", (
      tester,
    ) async {
      final repos = await _pump(tester);
      final mine = {
        ...Dialect.larksRobins.toJson(),
        'name': 'Mine',
        'moves': {'swing': 'swing'},
      };
      await tester.runAsync(
        () => _queueTie(repos, [
          (
            'custom_dialects',
            [mine],
            [
              {
                ...mine,
                'moves': {'swing': 'twirl'},
              },
            ],
          ),
        ]),
      );
      await _open(tester);

      expect(find.text('Mine: Move substitutions'), findsOneWidget);
      expect(find.text('This device: swing → swing'), findsOneWidget);
      expect(find.text('Another device: swing → twirl'), findsOneWidget);
    });

    testWidgets('a dialect is shown as its caller wrote it', (tester) async {
      final repos = await _pump(tester);
      final mine = {
        ...Dialect.larksRobins.toJson(),
        'name': 'Mine',
        'roles': {
          'role1': {'singular': 'jay'},
          'role2': {'singular': 'wren'},
        },
      };
      await tester.runAsync(
        () => _queueTie(repos, [
          (
            'custom_dialects_ecd',
            [mine],
            [
              {
                ...mine,
                'roles': {
                  'role1': {'singular': 'gent'},
                  'role2': {'singular': 'wren'},
                },
              },
              {...mine, 'name': 'Gents & Ladies'},
            ],
          ),
        ]),
      );
      await _open(tester);

      // The maintainer's ruling of 2026-11-27: a user's dialect is not
      // overwritten, so it is not reworded or renamed here either.
      expect(find.textContaining('Gents & Ladies'), findsWidgets);
      expect(find.text('Mine: Role terms'), findsOneWidget);
      expect(find.text('Another device: role1 → gent / gents'), findsOneWidget);
    });

    testWidgets('a theme shows the colours that differ', (tester) async {
      final repos = await _pump(tester);
      Map<String, Object?> theme(int primary) => {
        'id': 'th1',
        'name': 'Dusk',
        'brightness': 'dark',
        'roles': {'primary': primary, 'onPrimary': 0xFFFFFFFF},
      };
      await tester.runAsync(
        () => _queueTie(repos, [
          ('custom_themes', [theme(0xFF112233)], [theme(0xFF445566)]),
        ]),
      );
      await _open(tester);

      expect(find.text('Dusk: Primary'), findsOneWidget);
      expect(find.text('This device: #112233'), findsOneWidget);
      expect(find.text('Another device: #445566'), findsOneWidget);
    });

    testWidgets("a figure's note or walkthrough is shown when it is all "
        'that changed', (tester) async {
      final repos = await _pump(tester, size: const Size(400, 1400));
      await tester.runAsync(
        () => _queueDanceTie(
          repos,
          local: [
            Figure(move: 'swing', params: const {'beats': 16}, note: 'gently'),
            Figure(move: 'circle', params: const {'beats': 8}),
          ],
          remote: [
            Figure(move: 'swing', params: const {'beats': 16}, note: 'firmly'),
            Figure(
              move: 'circle',
              params: const {'beats': 8},
              walkthroughOverride: 'Circle all the way',
            ),
          ],
        ),
      );
      await _open(tester);

      expect(find.textContaining('note: gently'), findsOneWidget);
      expect(find.textContaining('note: firmly'), findsOneWidget);
      expect(
        find.textContaining('walkthrough: Circle all the way'),
        findsOneWidget,
      );
    });

    testWidgets('slots are matched by dance and by repeat, not by title', (
      tester,
    ) async {
      final repos = await _pump(tester);
      await tester.runAsync(() async {
        await repos.dances.create(_dance('a', title: 'Chorus Jig'));
        await repos.dances.create(_dance('b', title: 'Chorus Jig'));
        await repos.dances.create(_dance('c', title: 'Rory'));
        await repos.programs.create(
          _program(
            slots: [
              ProgramSlot(id: 's0', position: 0, danceId: 'a'),
              ProgramSlot(id: 's1', position: 1, danceId: 'c'),
              ProgramSlot(id: 's2', position: 2, danceId: 'c'),
            ],
          ),
        );
        await _queueRecordTie(
          repos,
          SyncRecordKind.program,
          'p1',
          (body) => {
            ...body,
            'slots': [_slot(0, danceId: 'b'), _slot(1, danceId: 'c')],
          },
        );
      });
      await _open(tester);

      // The other device's "Chorus Jig" is a different dance; it also has
      // one "Rory" where this device has two.
      expect(find.text('Only on this device'), findsOneWidget);
      expect(find.text('Only on the other device'), findsOneWidget);
      expect(find.text('Chorus Jig'), findsNWidgets(2));
      expect(find.text('Rory'), findsOneWidget);
      expect(find.text('The same dances, in a different order.'), findsNothing);
    });

    testWidgets('a break only on one device reads as the translated label', (
      tester,
    ) async {
      final repos = await _pump(tester, locale: const Locale('de'));
      await tester.runAsync(() async {
        await repos.dances.create(_dance('a', title: 'Chorus Jig'));
        await repos.programs.create(
          _program(
            slots: [
              ProgramSlot(id: 's0', position: 0, danceId: 'a'),
              ProgramSlot(id: 's1', position: 1, text: Program.breakSlotText),
            ],
          ),
        );
        await _queueRecordTie(
          repos,
          SyncRecordKind.program,
          'p1',
          (body) => {
            ...body,
            'slots': [_slot(0, danceId: 'a')],
          },
        );
      });
      await _open(tester);

      final de = lookupAppLocalizations(const Locale('de'));
      expect(find.text(de.syncConflictOnlyHereHeader), findsOneWidget);
      expect(find.text(de.programsBreakSlotLabel), findsOneWidget);
      expect(find.text(Program.breakSlotText), findsNothing);
    });

    testWidgets('a timing change is not reported as a reorder', (tester) async {
      final repos = await _pump(tester);
      await tester.runAsync(() async {
        await repos.dances.create(_dance('a', title: 'Chorus Jig'));
        await repos.programs.create(
          _program(
            slots: [ProgramSlot(id: 's0', position: 0, danceId: 'a')],
          ),
        );
        await _queueRecordTie(
          repos,
          SyncRecordKind.program,
          'p1',
          (body) => {
            ...body,
            'slots': [_slot(0, danceId: 'a', minutes: 12)],
          },
        );
      });
      await _open(tester);

      expect(find.text('The same dances, in a different order.'), findsNothing);
      expect(
        find.text(
          'The same dances, with different details such as timings or '
          'alternates.',
        ),
        findsOneWidget,
      );
    });

    testWidgets("a citation's page and a link's destination, kind and group "
        'are shown', (tester) async {
      final repos = await _pump(tester, size: const Size(400, 1400));
      await tester.runAsync(() async {
        await repos.publishedSources.upsert(
          PublishedSource(id: 'src', title: 'Zesty Contras'),
        );
        await repos.dances.create(_dance('rel', title: 'Rory'));
        await repos.dances.create(
          _dance(
            'd1',
            sourceCitations: [SourceCitation(sourceId: 'src', page: '12')],
            links: [
              DanceLink(
                id: 'l1',
                kind: LinkKind.video,
                url: 'https://a.example/v',
                label: 'Teaching video',
              ),
              DanceLink(
                id: 'l2',
                kind: LinkKind.relatedDance,
                targetDanceId: 'rel',
              ),
            ],
          ),
        );
        await _queueRecordTie(repos, SyncRecordKind.dance, 'd1', (body) {
          return {
            ...body,
            'sourceCitations': [
              {'sourceId': 'src', 'page': '42'},
            ],
            'links': [
              {
                'id': 'l1',
                'kind': 'source',
                'url': 'https://b.example/v',
                'label': 'Teaching video',
              },
              {
                'id': 'l2',
                'kind': 'relatedDance',
                'targetDanceId': 'rel',
                'transitive': true,
              },
            ],
          };
        });
      });
      await _open(tester);

      expect(find.text('This device: Zesty Contras, p. 12'), findsOneWidget);
      expect(find.text('Another device: Zesty Contras, p. 42'), findsOneWidget);
      expect(
        find.text(
          'This device: video · Teaching video · https://a.example/v; '
          'link · Rory',
        ),
        findsOneWidget,
      );
      expect(
        find.text(
          'Another device: source link · Teaching video · '
          'https://b.example/v; link · Rory · in the related-dance group',
        ),
        findsOneWidget,
      );
    });

    testWidgets('an event date is the day the program names, in any time '
        'zone', (tester) async {
      final repos = await _pump(tester);
      await tester.runAsync(() async {
        await repos.programs.create(
          _program(eventDate: DateTime.utc(2026, 10, 5)),
        );
        await _queueRecordTie(
          repos,
          SyncRecordKind.program,
          'p1',
          (body) => {...body, 'eventDate': '2026-10-06T00:00:00.000Z'},
        );
      });
      await _open(tester);

      expect(find.text('This device: 10/5/2026'), findsOneWidget);
      expect(find.text('Another device: 10/6/2026'), findsOneWidget);
    });

    test('a calendar date reads the same day west of Greenwich', () {
      // A stored midnight-UTC date is read by its UTC fields, so no time
      // zone can move it to the day before.
      final day = syncConflictCalendarDate('2026-10-05T00:00:00.000Z');
      expect((day.year, day.month, day.day), (2026, 10, 5));
    });
  });
}
