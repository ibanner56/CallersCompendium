import 'dart:convert';
import 'dart:typed_data';

import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/import_io.dart';
import 'package:compendium_app/src/data/import_work_runner.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/screens/import_review_screen.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/l10n_harness.dart';
import '../support/test_repositories.dart';

/// The map-columns step shows an example for every column that has one,
/// wherever in the file it first appears (#3131, part 2). Display only: the
/// spreadsheet reader reads the file as it did.

const _columns = 33;
const _rows = 40;

/// A spreadsheet of [_rows] dances whose first column is Title and whose
/// other columns are sparse: column `c` holds a value only on dance `c + 3`,
/// past the first three rows. The last column holds nothing at all.
String _sparseCsv() {
  final header = ['Title', for (var c = 1; c < _columns; c++) 'Extra $c'];
  final lines = [header.join(',')];
  for (var r = 1; r <= _rows; r++) {
    lines.add(
      [
        'Dance $r',
        for (var c = 1; c < _columns; c++)
          c < _columns - 1 && r == c + 3 ? 'value $c' : '',
      ].join(','),
    );
  }
  return '${lines.join('\r\n')}\r\n';
}

Future<void> _pumpMapping(WidgetTester tester, Uint8List bytes) async {
  await tester.binding.setSurfaceSize(const Size(1000, 8000));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final repos = openTestRepositories();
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
      home: ImportReviewScreen(
        sources: [
          ImportSource(
            kind: ImportSourceKind.csv,
            adapterFactory: CsvAdapter.new,
            bytePicker: () async => bytes,
          ),
        ],
        picker: () async => '',
        bytePicker: () async => bytes,
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('import-choose-usr-file')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('import-continue')));
  await tester.pumpAndSettle();
}

Finder _inColumn(int i, String text) => find.descendant(
  of: find.byKey(ValueKey('csv-column-row-$i')),
  matching: find.textContaining(text),
);

void main() {
  setUp(() => importWorkRunner = runImportWorkInline);
  tearDown(() => importWorkRunner = runImportWorkOnWorker);

  testWidgets('a large file with sparse columns shows an example for every '
      'column that has one', (tester) async {
    await _pumpMapping(tester, Uint8List.fromList(utf8.encode(_sparseCsv())));

    // A full column still shows its first three values.
    expect(_inColumn(0, 'Dance 1 · Dance 2 · Dance 3'), findsOneWidget);
    for (var c = 1; c < _columns - 1; c++) {
      expect(_inColumn(c, 'value $c'), findsOneWidget, reason: 'column $c');
    }
    // An empty column shows no example (its row is there to show one).
    expect(
      find.byKey(const ValueKey('csv-column-row-${_columns - 1}')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('csv-column-${_columns - 1}-example')),
      findsNothing,
    );
  });

  test("the reader's rows are unchanged by the examples", () {
    // Pins the spreadsheet reader on the sparse file: every row, blanks
    // included, as it read before the examples changed. A change here is a
    // parsing change, which #3131 rules out.
    final rows = readCsv(_sparseCsv());
    expect(rows, hasLength(_rows + 1));
    expect(rows.every((r) => r.length == _columns), isTrue);
    expect(rows[1], ['Dance 1', for (var c = 1; c < _columns; c++) '']);
    expect(rows[5][2], 'value 2');
    expect(rows[5].where((cell) => cell.isNotEmpty), ['Dance 5', 'value 2']);
  });
}
