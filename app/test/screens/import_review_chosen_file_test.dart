import 'dart:convert';
import 'dart:typed_data';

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
}
