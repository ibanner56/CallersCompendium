import 'package:compendium_app/src/data/backup_document.dart'
    show defaultBackupCodecRunner, runBackupCodecOnIsolate;
import 'package:compendium_app/src/export/csv_export.dart';
import 'package:compendium_app/src/export/share_file.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../export/rfc4180_test_reader.dart';
import '../support/batch_screen_harness.dart';
import '../support/test_repositories.dart';

Dance _dance(String id, String title, {int? rating}) => Dance(
  id: id,
  title: title,
  rating: rating,
  createdAt: DateTime.utc(2026, 1, 1),
  updatedAt: DateTime.utc(2026, 1, 1),
);

/// Collection selection mode, More batch actions ▸ Export as CSV (#2332).
void main() {
  // A worker isolate's reply never arrives under testWidgets' fake async.
  var runnerCalls = 0;
  setUp(() {
    runnerCalls = 0;
    defaultBackupCodecRunner = <T>(T Function() work) async {
      runnerCalls++;
      return work();
    };
  });
  tearDown(() => defaultBackupCodecRunner = runBackupCodecOnIsolate);

  testWidgets('exports exactly the selected dances, including one the search '
      'hides, and keeps selection mode open', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance('d1', 'Alpha', rating: 5));
    await repos.dances.create(_dance('d2', 'Bravo'));
    await repos.dances.create(_dance('d3', 'Charlie'));

    String? csv;
    final delivery = CsvExportDelivery(
      choicePicker: (context, {notice}) async => CsvExportChoice.save,
      saveInvoker: (content, name) async {
        csv = content;
        return JsonSaveResult(path: '', fileName: name);
      },
    );
    await pumpBatchScreen(tester, repos, csvExportDelivery: delivery);

    await tester.longPress(find.text('Alpha'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('batch-checkbox-d3')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('collection-search-field')),
      'Charlie',
    );
    await tester.pumpAndSettle();
    expect(find.text('Alpha'), findsNothing, reason: 'the search hides Alpha');

    await tester.tap(find.byKey(const ValueKey('batch-more')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('batch-export-csv')));
    await tester.pumpAndSettle();

    expect(csv, isNotNull);
    final rows = csvRecords(csv!);
    expect(rows.map((r) => r['Title']), ['Alpha', 'Charlie']);
    expect(rows.first['Rating'], '5');
    expect(find.text('2 selected'), findsOneWidget);
    expect(
      runnerCalls,
      1,
      reason: 'the sheet is encoded through the codec runner, off the UI',
    );
  });

  testWidgets('the dialog offers Save, Share and Cancel, and Cancel exports '
      'nothing', (tester) async {
    final previous = isBundleShareUnsupported;
    isBundleShareUnsupported = () => false;
    addTearDown(() => isBundleShareUnsupported = previous);
    final repos = openTestRepositories();
    await repos.dances.create(_dance('d1', 'Alpha'));
    var saved = false;
    await pumpBatchScreen(
      tester,
      repos,
      csvExportDelivery: CsvExportDelivery(
        saveInvoker: (content, name) async {
          saved = true;
          return null;
        },
      ),
    );

    await tester.longPress(find.text('Alpha'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('batch-more')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('batch-export-csv')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('csv-export-save')), findsOneWidget);
    expect(find.byKey(const ValueKey('csv-export-share')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('csv-export-cancel')));
    await tester.pumpAndSettle();
    expect(saved, isFalse);
  });

  testWidgets('on Linux one Save… saves, and no Share is offered', (
    tester,
  ) async {
    final previous = isBundleShareUnsupported;
    isBundleShareUnsupported = () => true;
    addTearDown(() => isBundleShareUnsupported = previous);
    final repos = openTestRepositories();
    await repos.dances.create(_dance('d1', 'Alpha'));
    String? saved;
    var shared = false;
    await pumpBatchScreen(
      tester,
      repos,
      csvExportDelivery: CsvExportDelivery(
        saveInvoker: (content, name) async {
          saved = name;
          return JsonSaveResult(path: '', fileName: name);
        },
        shareInvoker: (params) async => shared = true,
      ),
    );

    await tester.longPress(find.text('Alpha'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('batch-more')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('batch-export-csv')));
    await tester.pumpAndSettle();

    // #3122: Share would save through the same dialog as Save there.
    expect(find.byKey(const ValueKey('csv-export-share')), findsNothing);
    final save = find.byKey(const ValueKey('csv-export-save'));
    expect(
      find.descendant(of: save, matching: find.text('Save…')),
      findsOneWidget,
    );
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(saved, endsWith('.csv'));
    expect(shared, isFalse);
  });

  testWidgets('a failing save is logged and shown, not swallowed', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance('d1', 'Alpha'));
    await pumpBatchScreen(
      tester,
      repos,
      csvExportDelivery: CsvExportDelivery(
        choicePicker: (context, {notice}) async => CsvExportChoice.save,
        saveInvoker: (content, name) async => throw StateError('disk full'),
      ),
    );

    await tester.longPress(find.text('Alpha'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('batch-more')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('batch-export-csv')));
    await tester.pumpAndSettle();

    expect(
      find.text("Couldn't save this spreadsheet. Try again."),
      findsOneWidget,
    );
  });
}
