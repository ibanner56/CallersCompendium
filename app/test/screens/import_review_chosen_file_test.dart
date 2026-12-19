import 'dart:convert';
import 'dart:typed_data';

import 'dart:async';

import 'package:compendium_app/l10n/app_localizations.dart';
import 'package:compendium_app/src/data/chosen_import_file.dart';
import 'package:compendium_app/src/data/import_io.dart';
import 'package:compendium_app/src/data/import_work_runner.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/screens/import_review_screen.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/l10n_harness.dart';
import '../support/test_repositories.dart';

/// Import ▸ Choose file… describes the chosen file instead of pouring it into
/// the editable paste box (#3131, part 1): its name, what kind of file it
/// is, its size and, for a file of dances, how many it holds. The file still
/// reaches the importer unchanged.

Dance _dance(String id, String title) => Dance(
  id: id,
  title: title,
  createdAt: DateTime.utc(2026, 1, 1),
  updatedAt: DateTime.utc(2026, 1, 1),
);

String _archive(List<Dance> dances) => encodeArchive(
  CompendiumArchive(exportedAt: DateTime.utc(2026, 7, 15), dances: dances),
);

Future<CompendiumRepositories> _pump(
  WidgetTester tester, {
  required ImportFilePicker filePicker,
  List<ImportSource>? sources,
  UrlFetcher? fetcher,
}) async {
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
          sources:
              sources ??
              [
                ImportSource(
                  kind: ImportSourceKind.genericJson,
                  adapterFactory: GenericJsonAdapter.new,
                ),
              ],
          filePicker: filePicker,
          fetcher: fetcher,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return repos;
}

ImportFilePicker _file(String name, String text) =>
    () async => PickedImportFile(
      name: name,
      bytes: Uint8List.fromList(utf8.encode(text)),
    );

TextField _pasteField(WidgetTester tester) =>
    tester.widget<TextField>(find.byKey(const ValueKey('import-paste-field')));

Finder _inCard(String text) => find.descendant(
  of: find.byKey(const ValueKey('import-chosen-file')),
  matching: find.textContaining(text),
);

Future<void> _choose(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('import-choose-file')));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => importWorkRunner = runImportWorkInline);
  tearDown(() => importWorkRunner = runImportWorkOnWorker);

  testWidgets('a chosen file is described, not pasted into the box, and '
      'still imports', (tester) async {
    final json = _archive([_dance('a', 'Rory'), _dance('b', 'Anna')]);
    final repos = await _pump(
      tester,
      filePicker: _file('my dances.json', json),
    );
    await _choose(tester);

    expect(_pasteField(tester).controller!.text, isEmpty);
    expect(_inCard('my dances.json'), findsOneWidget);
    expect(_inCard('JSON file'), findsOneWidget);
    expect(_inCard('KB'), findsOneWidget);
    expect(_inCard('2 dances'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('import-continue')));
    await tester.pumpAndSettle();
    expect(find.text('Rory'), findsOneWidget);
    expect(find.text('Anna'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('import-commit-button')));
    await tester.pumpAndSettle();
    final titles = (await tester.runAsync(
      repos.dances.listAll,
    ))!.map((d) => d.title).toSet();
    expect(titles, {'Rory', 'Anna'});
  });

  testWidgets('while a file is held the paste box is off, and Clear forgets '
      'the file', (tester) async {
    await _pump(
      tester,
      filePicker: _file('one.json', _archive([_dance('a', 'Rory')])),
    );
    await _choose(tester);
    expect(_pasteField(tester).enabled, isFalse);
    expect(_inCard('1 dance'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('import-chosen-file-clear')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('import-chosen-file')), findsNothing);
    expect(_pasteField(tester).enabled, isTrue);
    final review = tester.widget<ButtonStyleButton>(
      find.byKey(const ValueKey('import-continue')),
    );
    expect(review.onPressed, isNull);
  });

  testWidgets('a file that is not a file of dances shows no count', (
    tester,
  ) async {
    await _pump(tester, filePicker: _file('notes.json', 'not json'));
    await _choose(tester);
    expect(_inCard('notes.json'), findsOneWidget);
    expect(_inCard('dance'), findsNothing);
  });

  testWidgets('a URL fetched after a pick replaces the file', (tester) async {
    await _pump(
      tester,
      filePicker: _file('one.json', _archive([_dance('a', 'Rory')])),
      fetcher: (url) async => _archive([_dance('z', 'Fetched')]),
    );
    await _choose(tester);
    await tester.enterText(
      find.byKey(const ValueKey('import-url-field')),
      'https://example.com/d.json',
    );
    await tester.tap(find.byKey(const ValueKey('import-fetch-url')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('import-chosen-file')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('import-continue')));
    await tester.pumpAndSettle();
    expect(find.text('Fetched'), findsOneWidget);
    expect(find.text('Rory'), findsNothing);
  });

  testWidgets('a spreadsheet chosen with Choose file… is named too', (
    tester,
  ) async {
    await _pump(
      tester,
      sources: defaultImportSources(),
      filePicker: _file('my list.csv', 'Title\r\nRory\r\n'),
    );
    await _choose(tester);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('import-usr-chosen')),
        matching: find.textContaining('my list.csv'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('import-usr-chosen')),
        matching: find.textContaining('Spreadsheet (CSV)'),
      ),
      findsOneWidget,
    );
  });

  // The count runs on a real worker isolate in production. A closure that
  // captured the screen's State could not be sent there, and the count
  // silently never appeared; the inline runner the other tests use hides it.
  testWidgets('the count arrives from a real worker isolate', (tester) async {
    importWorkRunner = runImportWorkOnWorker;
    await _pump(
      tester,
      filePicker: _file('one.json', _archive([_dance('a', 'Rory')])),
    );
    await _choose(tester);
    final deadline = DateTime.now().add(const Duration(seconds: 20));
    while (_inCard('1 dance').evaluate().isEmpty &&
        DateTime.now().isBefore(deadline)) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
    }
    expect(_inCard('1 dance'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a count that arrives after a newer pick is dropped', (
    tester,
  ) async {
    final slow = Completer<void>();
    var calls = 0;
    importWorkRunner = <T>(T Function() work) async {
      // The first file's count is held back until the second is chosen.
      if (calls++ == 0) await slow.future;
      return work();
    };
    final files = [
      ('first.json', _archive([_dance('a', 'Rory'), _dance('b', 'Anna')])),
      ('second.json', _archive([_dance('c', 'Petronella')])),
    ];
    var pick = 0;
    await _pump(
      tester,
      filePicker: () async {
        final (name, text) = files[pick++];
        return PickedImportFile(
          name: name,
          bytes: Uint8List.fromList(utf8.encode(text)),
        );
      },
    );
    await _choose(tester);
    await _choose(tester);
    expect(_inCard('second.json'), findsOneWidget);
    expect(_inCard('1 dance'), findsOneWidget);

    slow.complete();
    await tester.pumpAndSettle();
    expect(_inCard('2 dances'), findsNothing);
    expect(_inCard('1 dance'), findsOneWidget);
  });

  testWidgets('Clear forgets a spreadsheet chosen with Choose file…', (
    tester,
  ) async {
    await _pump(
      tester,
      sources: defaultImportSources(),
      filePicker: _file('my list.csv', 'Title\r\nRory\r\n'),
    );
    await _choose(tester);
    await tester.tap(find.byKey(const ValueKey('import-usr-chosen-clear')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('import-usr-chosen')), findsNothing);
    final review = tester.widget<ButtonStyleButton>(
      find.byKey(const ValueKey('import-continue')),
    );
    expect(review.onPressed, isNull);
  });

  group('chosenImportFileKindKey', () {
    const all = {
      ImportSourceKind.genericJson,
      ImportSourceKind.csv,
      ImportSourceKind.callersCompanionUsr,
    };
    test('names a file by its extension', () {
      expect(
        chosenImportFileKindKey(
          'a.ccshare',
          ImportSourceKind.callersBox,
          available: all,
        ),
        'share',
      );
      expect(
        chosenImportFileKindKey(
          'a.CSV',
          ImportSourceKind.callersBox,
          available: all,
        ),
        'csv',
      );
      expect(
        chosenImportFileKindKey('a.json', ImportSourceKind.csv, available: all),
        'json',
      );
      expect(
        chosenImportFileKindKey('a.docx', ImportSourceKind.csv, available: all),
        'other',
      );
    });

    test('an extension whose importer is not offered names nothing', () {
      expect(
        chosenImportFileKindKey(
          'a.csv',
          ImportSourceKind.genericJson,
          available: {ImportSourceKind.genericJson},
        ),
        'other',
      );
    });

    test('with no name, the byte source it was chosen for', () {
      expect(
        chosenImportFileKindKey(
          null,
          ImportSourceKind.danceOrganiser,
          available: all,
        ),
        'mdb',
      );
    });
  });

  test('sizes read in whole KB, rounded up, then MB', () {
    final l10n = lookupAppLocalizations(const Locale('en'));
    expect(chosenImportFileSize(l10n, 1), '1 KB');
    expect(chosenImportFileSize(l10n, 1024 * 1024 - 1), '1,024 KB');
    expect(chosenImportFileSize(l10n, 5 * 1024 * 1024 + 300 * 1024), '5.3 MB');
  });

  // A file shared into the app is seeded into the editable box, not held as a
  // chosen file, so a hand edit there is what makes it a paste (CS-05). The
  // chosen file's Clear does that for a picked file; this keeps the edit's
  // own reset covered.
  testWidgets('editing a shared file by hand counts as a paste', (
    tester,
  ) async {
    final archive = CompendiumArchive(exportedAt: DateTime.utc(2026, 7, 15));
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
            sharedBundle: SharedBundleImport(
              json: encodeArchive(archive),
              archive: archive,
              entityCount: 0,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final l10n = lookupAppLocalizations(const Locale('en'));
    Finder back(String label) => find.descendant(
      of: find.byKey(const ValueKey('import-back-to-input')),
      matching: find.text(label),
    );
    expect(back(l10n.importReviewTryAnother), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('import-back-to-input')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('import-paste-field')),
      'hello',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('import-continue')));
    await tester.pumpAndSettle();
    expect(back(l10n.commonTryAgain), findsOneWidget);
  });
}
