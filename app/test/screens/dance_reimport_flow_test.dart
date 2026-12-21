import 'dart:convert';

import 'package:compendium_app/l10n/app_localizations.dart';
import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/callersbox_online.dart';
import 'package:compendium_app/src/data/contradb_online.dart';
import 'package:compendium_app/src/data/dance_reimport.dart';
import 'package:compendium_app/src/data/import_io.dart';
import 'package:compendium_app/src/data/online_search.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/screens/dance_reimport_flow.dart';
import 'package:compendium_app/src/search/dance_detail_data.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/l10n_harness.dart';
import '../support/test_repositories.dart';

/// Caller's Box dance JSON, trimmed to what [CallersBoxAdapter] reads.
String _tcbJson({String permission = 'full'}) => jsonEncode({
  'ID': '1605',
  'Name': 'A-1 Reel',
  'Authors': ['Chris Weiler'],
  'Permission': permission,
  'FormationBase': 'Duple Minor - Becket',
  'Progression': 'Single',
  'phrases': permission == 'full'
      ? [
          {
            'name': 'A1',
            'figures': ['(8) Long lines forward and back'],
          },
        ]
      : <Object>[],
});

/// A ContraDB dance page without a figures table: a metadata-only stub.
const String _contraDbNoFiguresHtml = '''
<!DOCTYPE html><html><head><title>x</title></head>
<body class="dances-show-body">
<h1 class="dance-show-title">The Rendezvous</h1>
<p class="dance-show-choreographer">by: <strong><a href="/choreographers/4">Adina Gordon</a></strong></p>
<p class="dance-show-formation">formation: improper </p>
</body></html>
''';

const String _contraDbHtml = '''
<!DOCTYPE html><html><head><title>x</title></head>
<body class="dances-show-body">
<h1 class="dance-show-title">The Rendezvous</h1>
<p class="dance-show-choreographer">by: <strong><a href="/choreographers/4">Adina Gordon</a></strong></p>
<p class="dance-show-formation">formation: improper </p>
<table class="table table-bordered table-condensed contra-table-nonfluid">
  <tr class="a1b1 dance-show-long-figure">
    <td>A1</td><td class=dance-show-beats>16</td>
    <td><div class="show-figure">neighbors balance &amp; swing</div></td>
  </tr>
</table>
</body></html>
''';

/// The real Caller's Box service, but its preview carries the composed and
/// interpreted years a record could send. Neither real source parses any, so
/// this is how the online preview is shown a record whose years differ from
/// the dance's.
class _DatedOnline implements OnlineSearchService {
  _DatedOnline(this._inner);
  final CallersBoxOnline _inner;

  @override
  OnlineSource get source => _inner.source;

  @override
  Future<List<OnlineSearchResultRow>> search(OnlineSearchQuery query) =>
      _inner.search(query);

  @override
  Future<OnlineImportResult> import(
    CompendiumRepositories repos,
    ImportRecordPlan plan, {
    DateTime? now,
    DedupeResolution? ambiguousResolution,
    List<String> defaultTagIds = const [],
  }) => _inner.import(
    repos,
    plan,
    now: now,
    ambiguousResolution: ambiguousResolution,
    defaultTagIds: defaultTagIds,
  );

  @override
  Future<OnlinePreview> loadPreview(
    CompendiumRepositories repos,
    OnlineSearchResultRow result, {
    DateTime? now,
    DedupeIndex? index,
  }) async {
    final p = await _inner.loadPreview(repos, result, now: now, index: index);
    final d = p.detail;
    return OnlinePreview(
      result: p.result,
      plan: p.plan,
      detail: DanceDetailData(
        dance: d.dance.copyWith(
          composedOn: PartialDate(1651),
          interpretedOn: PartialDate(1916),
        ),
        difficultyLevel: d.difficultyLevel,
        authorNames: d.authorNames,
        interpreterNames: d.interpreterNames,
        tagNames: d.tagNames,
        tags: d.tags,
        choreographersById: d.choreographersById,
        tagsById: d.tagsById,
        customFieldsById: d.customFieldsById,
        customFields: d.customFields,
        relatedDanceTitles: d.relatedDanceTitles,
        tombstonedRelatedDanceIds: d.tombstonedRelatedDanceIds,
        sourcesById: d.sourcesById,
        crossRefLinker: d.crossRefLinker,
      ),
    );
  }
}

final AppLocalizations _l10n = lookupAppLocalizations(const Locale('en'));

class _Fetches {
  final tcb = <String>[];
  final contraDb = <String>[];
  final searches = <String>[];
}

void main() {
  late CompendiumRepositories repos;
  late Dance saved;
  late _Fetches fetches;

  setUp(() async {
    repos = openTestRepositories();
    fetches = _Fetches();
    final stamp = DateTime.utc(2026);
    // The dance's own credit: a re-import keeps it, so the preview shows it.
    // ignore: unused_result
    await repos.choreographers.upsert(
      Choreographer(id: 'own-author', name: 'Own Author'),
    );
    // ignore: unused_result
    await repos.choreographers.upsert(
      Choreographer(id: 'own-interpreter', name: 'Own Interpreter'),
    );
    saved = Dance(
      id: 'saved',
      title: 'A1 Reel',
      callingNotes: 'My notes',
      authorIds: const ['own-author'],
      interpreterIds: const ['own-interpreter'],
      figures: [
        testFigure(move: customMove, params: {'text': 'old'}),
      ],
      createdAt: stamp,
      updatedAt: stamp,
    );
    await repos.dances.create(saved);
  });

  Future<void> pumpHost(
    WidgetTester tester, {
    Dance? target,
    ImportPicker? picker,
    Future<String> Function(String url)? tcbJson,
    Future<String> Function(String url)? tcbSearch,
    String contraDbHtml = _contraDbHtml,
    bool datedOnlineRecord = false,
  }) async {
    if (target != null) await repos.dances.update(target);
    final targetDetail = (await DanceDetailData.load(
      repos,
      (target ?? saved).id,
    ))!;
    OnlineSearchService wrapOnline(CallersBoxOnline inner) =>
        datedOnlineRecord ? _DatedOnline(inner) : inner;
    final coordinator = DanceReimportCoordinator(
      repos: repos,
      picker: picker ?? pickImportFile,
      callersBox: wrapOnline(
        CallersBoxOnline(
          jsonFetcher: (url) async {
            fetches.tcb.add(url);
            return tcbJson == null ? _tcbJson() : tcbJson(url);
          },
          searchFetcher: (url) async {
            fetches.searches.add(url);
            if (tcbSearch == null) throw StateError('unexpected search');
            return tcbSearch(url);
          },
        ),
      ),
      contraDb: ContraDbOnline(
        htmlFetcher: (url) async {
          fetches.contraDb.add(url);
          return contraDbHtml;
        },
        searchFetcher: (_) async => throw StateError('unexpected search'),
      ),
    );
    final dialect = ValueNotifier<Dialect>(Dialect.larksRobins);
    addTearDown(dialect.dispose);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        builder: (context, child) => RepositoriesScope(
          repositories: repos,
          child: ActiveDialectScope(notifier: dialect, child: child!),
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              key: const ValueKey('open-reimport'),
              onPressed: () => coordinator.open(context, targetDetail),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> openLinkDialog(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('open-reimport')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('reimport-source-link')));
    await tester.pumpAndSettle();
  }

  Future<void> fetchLink(WidgetTester tester, String input) async {
    await tester.enterText(
      find.byKey(const ValueKey('reimport-link-field')),
      input,
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('reimport-link-fetch')));
    await tester.pumpAndSettle();
  }

  testWidgets('a Caller\'s Box link re-imports figures, formation and '
      'progression, and keeps the saved title and notes', (tester) async {
    await pumpHost(tester);
    await openLinkDialog(tester);
    await fetchLink(
      tester,
      'https://ibiblio.org/contradance/thecallersbox/dance.php?id=1605',
    );

    // The service rebuilt its own canonical endpoint from the validated id.
    expect(fetches.tcb, [
      'https://www.ibiblio.org/contradance/thecallersbox/dance.php?id=1605&format=JSON',
    ]);
    expect(fetches.searches, isEmpty);

    // A contra dance stays contra, so the preview has nothing to warn of.
    expect(find.byKey(const ValueKey('preview-import-notice')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('import-dance')));
    await tester.pumpAndSettle();
    expect(find.text(_l10n.danceReimported), findsOneWidget);

    final after = (await repos.dances.getById('saved'))!;
    expect(after.title, 'A1 Reel');
    expect(after.callingNotes, 'My notes');
    expect(
      after.formation.shape,
      anyOf(FormationShape.becketCw, FormationShape.becketCcw),
    );
    final figures = (after.figuresSource as DecodedFigures).figures;
    expect(figures, isNotEmpty);
    expect(figures.first.move, isNot(customMove));
  });

  // FIX-D: a re-import keeps the dance's own credit
  // (`withReimportedChoreography`), so the preview shows that credit and never
  // the incoming record's, which the re-import does not apply.
  testWidgets('the online re-import preview shows the dance\'s own authors and '
      'interpreters, not the online record\'s', (tester) async {
    await pumpHost(tester);
    await openLinkDialog(tester);
    await fetchLink(tester, '1605');

    expect(find.byKey(const ValueKey('import-dance')), findsOneWidget);
    expect(find.text('Chris Weiler'), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('dance-detail-authors')),
        matching: find.textContaining('Own Author'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('dance-detail-interpreters')),
        matching: find.textContaining('Own Interpreter'),
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    'the archive re-import preview shows the dance\'s own authors and '
    'interpreters, not the file\'s',
    (tester) async {
      final payload = encodeArchive(
        CompendiumArchive(
          exportedAt: DateTime.utc(2026),
          choreographers: [
            Choreographer(id: 'file-author', name: 'File Author'),
            Choreographer(id: 'file-interpreter', name: 'File Interpreter'),
          ],
          dances: [
            Dance(
              id: 'file-dance',
              title: 'A1 Reel',
              authorIds: const ['file-author'],
              interpreterIds: const ['file-interpreter'],
              figures: [
                testFigure(move: customMove, params: {'text': 'new'}),
              ],
              createdAt: DateTime.utc(2026),
              updatedAt: DateTime.utc(2026),
            ),
          ],
        ),
      );
      await pumpHost(tester, picker: () async => payload);
      await tester.tap(find.byKey(const ValueKey('open-reimport')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('reimport-source-json')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('import-dance')), findsOneWidget);
      expect(find.textContaining('File Author'), findsNothing);
      expect(find.textContaining('File Interpreter'), findsNothing);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('dance-detail-authors')),
          matching: find.textContaining('Own Author'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('dance-detail-interpreters')),
          matching: find.textContaining('Own Interpreter'),
        ),
        findsOneWidget,
      );
    },
  );

  // FIX-E: a re-import never changes the composed or interpreted dates
  // (`withReimportedChoreography`), so the preview shows the dance's own
  // years, as its page does, and never the record's.
  Dance datedTarget() => saved.copyWith(
    composedOn: PartialDate(1951, 3, 4),
    interpretedOn: PartialDate(1987),
  );

  void expectYears(String authors, String interpreters) {
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('dance-detail-authors')),
        matching: find.textContaining(authors),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('dance-detail-interpreters')),
        matching: find.textContaining(interpreters),
      ),
      findsOneWidget,
    );
  }

  Future<String> datedArchive() async => encodeArchive(
    CompendiumArchive(
      exportedAt: DateTime.utc(2026),
      dances: [
        Dance(
          id: 'file-dance',
          title: 'A1 Reel',
          composedOn: PartialDate(1651),
          interpretedOn: PartialDate(1916),
          figures: [
            testFigure(move: customMove, params: {'text': 'new'}),
          ],
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
        ),
      ],
    ),
  );

  Future<void> openJsonPreview(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('open-reimport')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('reimport-source-json')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('import-dance')), findsOneWidget);
  }

  testWidgets('the archive re-import preview shows the dance\'s own years, '
      'not the file\'s', (tester) async {
    final payload = await datedArchive();
    await pumpHost(tester, target: datedTarget(), picker: () async => payload);
    await openJsonPreview(tester);

    expectYears('(1951)', '1987');
    expect(find.textContaining('1651'), findsNothing);
    expect(find.textContaining('1916'), findsNothing);
  });

  testWidgets('the online re-import preview shows the dance\'s own years, '
      'not the record\'s', (tester) async {
    await pumpHost(tester, target: datedTarget(), datedOnlineRecord: true);
    await openLinkDialog(tester);
    await fetchLink(tester, '1605');

    expect(find.byKey(const ValueKey('import-dance')), findsOneWidget);
    expectYears('(1951)', '1987');
    expect(find.textContaining('1651'), findsNothing);
    expect(find.textContaining('1916'), findsNothing);
  });

  testWidgets('a dance with no years shows none in the archive preview, '
      'though the file has them', (tester) async {
    final payload = await datedArchive();
    await pumpHost(tester, picker: () async => payload);
    await openJsonPreview(tester);

    expect(find.textContaining('1651'), findsNothing);
    expect(find.textContaining('1916'), findsNothing);
    expectYears('Own Author', 'Own Interpreter');
  });

  testWidgets('a dance with no years shows none in the online preview, '
      'though the record has them', (tester) async {
    await pumpHost(tester, datedOnlineRecord: true);
    await openLinkDialog(tester);
    await fetchLink(tester, '1605');

    expect(find.byKey(const ValueKey('import-dance')), findsOneWidget);
    expect(find.textContaining('1651'), findsNothing);
    expect(find.textContaining('1916'), findsNothing);
  });


  testWidgets('re-importing an English dance from a contra source says it '
      'becomes contra and loses its Barnes reference and Starts improper '
      'mark', (tester) async {
    // Pre-release audit finding GAPC-02, the maintainer's ruling: the form
    // still changes (#2284), and the preview says what that removes.
    final english = Dance(
      id: 'english',
      title: 'A1 Reel',
      form: DanceForm.ecd,
      formation: const Formation(FormationShape.dupleMinor, improper: true),
      barnesReference: 'BIII p. 92',
      figures: [
        testFigure(move: customMove, params: {'text': 'old'}),
      ],
      createdAt: saved.createdAt,
      updatedAt: saved.updatedAt,
    );
    await repos.dances.create(english);
    await pumpHost(tester, target: english);
    await openLinkDialog(tester);
    await fetchLink(
      tester,
      'https://ibiblio.org/contradance/thecallersbox/dance.php?id=1605',
    );

    final notice = find.byKey(const ValueKey('preview-import-notice'));
    expect(notice, findsOneWidget);
    expect(
      find.descendant(
        of: notice,
        matching: find.text(
          _l10n.danceReimportFormChangeNotice(
            'both',
            _l10n.commonDanceFormContra,
          ),
        ),
      ),
      findsOneWidget,
    );

    // The notice says what the import does.
    await tester.tap(find.byKey(const ValueKey('import-dance')));
    await tester.pumpAndSettle();
    final after = (await repos.dances.getById('english'))!;
    expect(after.form, DanceForm.contra);
    expect(after.barnesReference, isEmpty);
    expect(after.formation.improper, isFalse);
  });

  test('reimportFormChange names only what the dance holds', () {
    final stamp = DateTime.utc(2026);
    Dance dance(
      DanceForm form, {
      String barnes = '',
      bool improper = false,
      int? tempo,
      int? beatsPerBar,
    }) => Dance(
      id: 'd',
      title: 'T',
      form: form,
      formation: Formation(FormationShape.dupleMinor, improper: improper),
      barnesReference: barnes,
      tempo: tempo,
      beatsPerBar: beatsPerBar,
      figures: [
        testFigure(move: customMove, params: {'text': 'x'}),
      ],
      createdAt: stamp,
      updatedAt: stamp,
    );
    final contra = Dance(
      id: 'c',
      title: 'T',
      formation: const Formation(FormationShape.dupleImproper),
      figures: [
        testFigure(move: customMove, params: {'text': 'y'}),
      ],
      createdAt: stamp,
      updatedAt: stamp,
    );
    expect(reimportFormChange(dance(DanceForm.ecd, barnes: 'NiB'), contra), (
      form: DanceForm.contra,
      dropsBarnesReference: true,
      dropsImproper: false,
      dropsTempo: false,
      dropsBeatsPerBar: false,
    ));
    expect(reimportFormChange(dance(DanceForm.ecd, improper: true), contra), (
      form: DanceForm.contra,
      dropsBarnesReference: false,
      dropsImproper: true,
      dropsTempo: false,
      dropsBeatsPerBar: false,
    ));
    expect(reimportFormChange(dance(DanceForm.ecd, tempo: 112), contra), (
      form: DanceForm.contra,
      dropsBarnesReference: false,
      dropsImproper: false,
      dropsTempo: true,
      dropsBeatsPerBar: false,
    ));
    expect(reimportFormChange(dance(DanceForm.ecd, beatsPerBar: 2), contra), (
      form: DanceForm.contra,
      dropsBarnesReference: false,
      dropsImproper: false,
      dropsTempo: false,
      dropsBeatsPerBar: true,
    ));
    expect(reimportFormChange(dance(DanceForm.ecd), contra), (
      form: DanceForm.contra,
      dropsBarnesReference: false,
      dropsImproper: false,
      dropsTempo: false,
      dropsBeatsPerBar: false,
    ));
    // The same form, or incoming figures the re-import does not take (so the
    // form stays), is no change.
    expect(reimportFormChange(dance(DanceForm.contra), contra), isNull);
    final figureless = contra.copyWith(figures: const []);
    expect(
      reimportFormChange(dance(DanceForm.ecd, barnes: 'NiB'), figureless),
      isNull,
    );
  });

  test('the notice names a dropped tempo in a sentence of its own (#2969)', () {
    final contra = _l10n.commonDanceFormContra;
    final base = _l10n.danceReimportFormChangeNotice('barnes', contra);
    expect(
      danceReimportNotice(_l10n, (
        form: DanceForm.contra,
        dropsBarnesReference: true,
        dropsImproper: false,
        dropsTempo: true,
        dropsBeatsPerBar: false,
      )),
      '$base\n${_l10n.danceReimportFormChangeTempoNotice}',
    );
    expect(
      danceReimportNotice(_l10n, (
        form: DanceForm.contra,
        dropsBarnesReference: true,
        dropsImproper: false,
        dropsTempo: false,
        dropsBeatsPerBar: false,
      )),
      base,
    );
  });

  test('the notice names a dropped beats per bar in a sentence of its own '
      '(#2970)', () {
    final contra = _l10n.commonDanceFormContra;
    final base = _l10n.danceReimportFormChangeNotice('none', contra);
    expect(
      danceReimportNotice(_l10n, (
        form: DanceForm.contra,
        dropsBarnesReference: false,
        dropsImproper: false,
        dropsTempo: true,
        dropsBeatsPerBar: true,
      )),
      '$base\n${_l10n.danceReimportFormChangeTempoNotice}'
      '\n${_l10n.danceReimportFormChangeBeatsPerBarNotice}',
    );
  });

  testWidgets('a bare id uses the selected source', (tester) async {
    await pumpHost(tester);
    await openLinkDialog(tester);
    await tester.tap(
      find.byKey(const ValueKey('reimport-link-source-contraDb')),
    );
    await tester.pumpAndSettle();
    await fetchLink(tester, '7');

    expect(fetches.contraDb, ['https://contradb.com/dances/7']);
    expect(fetches.tcb, isEmpty);
    expect(find.byKey(const ValueKey('import-dance')), findsOneWidget);
  });

  testWidgets('the dialog starts on the dance\'s own source, so a bare id is '
      'not looked up elsewhere (#1907)', (tester) async {
    await pumpHost(
      tester,
      target: saved.copyWith(
        provenance: Provenance(
          source: ProvenanceSource.contradb,
          externalId: '1234',
          importedAt: DateTime.utc(2026),
        ),
      ),
    );
    await openLinkDialog(tester);
    await fetchLink(tester, '1234');

    expect(fetches.contraDb, ['https://contradb.com/dances/1234']);
    expect(fetches.tcb, isEmpty);
  });

  testWidgets('a dance from an unsupported source starts on the default', (
    tester,
  ) async {
    await pumpHost(
      tester,
      target: saved.copyWith(
        provenance: Provenance(
          source: ProvenanceSource.manual,
          importedAt: DateTime.utc(2026),
        ),
      ),
    );
    await openLinkDialog(tester);
    await fetchLink(tester, '1605');

    expect(fetches.tcb, hasLength(1));
    expect(fetches.contraDb, isEmpty);
  });

  testWidgets('a pasted ContraDB link selects ContraDB itself', (tester) async {
    await pumpHost(tester);
    await openLinkDialog(tester);
    await fetchLink(tester, 'https://contradb.com/dances/42?x=1#top');

    expect(fetches.contraDb, ['https://contradb.com/dances/42']);
    expect(fetches.tcb, isEmpty);
  });

  testWidgets('a pasted link wins over an earlier manual choice', (
    tester,
  ) async {
    await pumpHost(tester);
    await openLinkDialog(tester);
    await tester.tap(
      find.byKey(const ValueKey('reimport-link-source-contraDb')),
    );
    await tester.pumpAndSettle();
    await fetchLink(
      tester,
      'https://www.ibiblio.org/contradance/thecallersbox/dance.php?id=1605',
    );

    expect(fetches.tcb, hasLength(1));
    expect(fetches.contraDb, isEmpty);
  });

  testWidgets('a ContraDB page without figures is refused too', (tester) async {
    await pumpHost(tester, contraDbHtml: _contraDbNoFiguresHtml);
    await openLinkDialog(tester);
    await fetchLink(tester, 'https://contradb.com/dances/7');

    expect(fetches.contraDb, hasLength(1));
    expect(find.text(_l10n.danceReimportFiguresUnavailable), findsOneWidget);
    expect(find.byKey(const ValueKey('import-dance')), findsNothing);
  });

  testWidgets('a foreign host is reported inline and never fetched', (
    tester,
  ) async {
    await pumpHost(tester);
    await openLinkDialog(tester);
    await fetchLink(tester, 'https://example.com/dance.php?id=1605');

    expect(
      find.text(_l10n.importErrorCallersBoxUnsupportedHost),
      findsOneWidget,
    );
    expect(fetches.tcb, isEmpty);
    expect(fetches.contraDb, isEmpty);
    // Still open, so the user can correct it.
    expect(find.byKey(const ValueKey('reimport-link-field')), findsOneWidget);
  });

  testWidgets(
    'a missing Caller\'s Box id reads as that, not as a status code',
    (tester) async {
      await pumpHost(
        tester,
        tcbJson: (_) async => throw const UrlFetchException(
          UrlFetchFailureReason.httpStatus,
          statusCode: 404,
        ),
      );
      await openLinkDialog(tester);
      await fetchLink(tester, '99999999');

      expect(
        find.text(_l10n.importErrorCallersBoxHttpNotFound),
        findsOneWidget,
      );
      expect(find.text(_l10n.danceReimportSourceFailed), findsNothing);
    },
  );

  testWidgets('a title search that cannot reach the source says so', (
    tester,
  ) async {
    await pumpHost(
      tester,
      tcbSearch: (_) async =>
          throw const UrlFetchException(UrlFetchFailureReason.unreachable),
    );
    await tester.tap(find.byKey(const ValueKey('open-reimport')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('reimport-source-callersBox')));
    await tester.pumpAndSettle();

    expect(fetches.searches, hasLength(1));
    expect(find.text(_l10n.importErrorCallersBoxUnreachable), findsOneWidget);
    expect(find.text(_l10n.danceReimportSourceFailed), findsNothing);
  });

  testWidgets('a dance whose figures the source withholds is refused and '
      'the saved figures are untouched', (tester) async {
    await pumpHost(
      tester,
      tcbJson: (_) async => _tcbJson(permission: 'search'),
    );
    await openLinkDialog(tester);
    await fetchLink(tester, '1605');

    expect(find.text(_l10n.danceReimportFiguresUnavailable), findsOneWidget);
    expect(find.byKey(const ValueKey('import-dance')), findsNothing);
    final after = (await repos.dances.getById('saved'))!;
    expect(
      (after.figuresSource as DecodedFigures).figures.single.params['text'],
      'old',
    );
  });

  testWidgets('cancelling the link dialog fetches nothing', (tester) async {
    await pumpHost(tester);
    await openLinkDialog(tester);
    await tester.tap(find.text(_l10n.commonCancel));
    await tester.pumpAndSettle();

    expect(fetches.tcb, isEmpty);
    expect(fetches.contraDb, isEmpty);
    expect(find.byType(SnackBar), findsNothing);
  });

  group('dance id resolvers', () {
    test("Caller's Box: bare id, link, and the typed rejections", () {
      expect(callersBoxDanceIdFromInput(' 1605 '), '1605');
      expect(
        callersBoxDanceIdFromInput(
          'https://www.ibiblio.org/contradance/thecallersbox/dance.php?id=1606&format=JSON',
        ),
        '1606',
      );
      for (final (input, reason) in [
        (
          'https://ibiblio.org/contradance/thecallersbox/dance.php?id=abc',
          UrlFetchFailureReason.callersBoxMissingId,
        ),
        // Another page's id would silently load whichever dance has it.
        (
          'https://ibiblio.org/contradance/thecallersbox/index.php?id=12',
          UrlFetchFailureReason.callersBoxMissingId,
        ),
        (
          'http://ibiblio.org/contradance/thecallersbox/dance.php?id=1',
          UrlFetchFailureReason.insecureScheme,
        ),
        (
          'https://ibiblio.org.evil.com/contradance/thecallersbox/dance.php?id=1',
          UrlFetchFailureReason.callersBoxUnsupportedHost,
        ),
        ('', UrlFetchFailureReason.callersBoxEmptyInput),
      ]) {
        expect(
          () => callersBoxDanceIdFromInput(input),
          throwsA(
            isA<UrlFetchException>().having((e) => e.reason, 'reason', reason),
          ),
          reason: input,
        );
      }
    });

    test('ContraDB: bare id, link, and the typed rejections', () {
      expect(contraDbDanceIdFromInput('7'), '7');
      expect(
        contraDbDanceIdFromInput('https://www.contradb.com/dances/7/?x=1'),
        '7',
      );
      expect(
        () => contraDbDanceIdFromInput('https://contradb.com/programs/33'),
        throwsA(
          isA<UrlFetchException>().having(
            (e) => e.reason,
            'reason',
            UrlFetchFailureReason.contraDbMissingDanceId,
          ),
        ),
      );
    });
  });

  group('link dialog guards typed input', () {
    const field = ValueKey('reimport-link-field');

    testWidgets('typed text survives tap outside, Esc and Back', (
      tester,
    ) async {
      await pumpHost(tester);
      await openLinkDialog(tester);
      await tester.enterText(find.byKey(field), 'https://half-typed');
      await tester.pump();

      await tester.tapAt(const Offset(4, 4));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.byKey(field), findsOneWidget);
      expect(find.text('https://half-typed'), findsOneWidget);
    });

    testWidgets('an empty dialog still closes on a tap outside', (
      tester,
    ) async {
      await pumpHost(tester);
      await openLinkDialog(tester);
      await tester.tapAt(const Offset(4, 4));
      await tester.pumpAndSettle();
      expect(find.byKey(field), findsNothing);
    });
  });
}
