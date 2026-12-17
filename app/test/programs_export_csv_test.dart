import 'package:compendium_app/src/data/backup_document.dart'
    show
        defaultBackupCodecRunner,
        runBackupCodecInline,
        runBackupCodecOnIsolate;
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/data/show_program_pay_scope.dart';
import 'package:compendium_app/src/export/csv_export.dart';
import 'package:compendium_app/src/export/programs_csv.dart';
import 'package:compendium_app/src/export/programs_csv_export_dialog.dart';
import 'package:compendium_app/src/export/share_file.dart';
import 'package:compendium_app/src/screens/app_shell_search_scope.dart';
import 'package:compendium_app/src/screens/programs_list_screen.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'export/rfc4180_test_reader.dart';
import 'support/l10n_harness.dart';
import 'support/test_repositories.dart';

/// Programs list ⋮ ▸ Export programs as CSV (#2333): the programs in the
/// current view, archived ones only while Show archived is on.
final _now = DateTime.utc(2026, 1, 1);

Program _program(String id, String title, {DateTime? archivedAt, int? pay}) =>
    Program(
      id: id,
      title: title,
      archivedAt: archivedAt,
      payMinorUnits: pay,
      payCurrency: pay == null ? null : 'USD',
      createdAt: _now,
      updatedAt: _now,
    );

void main() {
  // A worker isolate's reply never arrives under testWidgets' fake async.
  setUp(() => defaultBackupCodecRunner = runBackupCodecInline);
  tearDown(() => defaultBackupCodecRunner = runBackupCodecOnIsolate);

  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  for (final compact in [false, true]) {
    final layout = compact ? 'compact' : 'wide';

    testWidgets('$layout: exports the listed programs, with pay, and the '
        'archived ones only while Show archived is on', (tester) async {
      final repos = openTestRepositories();
      await repos.programs.create(_program('p1', 'Alpha', pay: 10000));
      await repos.programs.create(
        _program('p2', 'Bravo', archivedAt: DateTime.utc(2026, 2, 1)),
      );
      await repos.programs.create(_program('p3', 'Charlie'));
      await repos.programs.softDelete('p3', at: DateTime.utc(2026, 3, 1));

      final exported = <String>[];
      final summaries = <ProgramsCsvSummary>[];
      final delivery = CsvExportDelivery(
        saveInvoker: (csv, name) async {
          exported.add(csv);
          return JsonSaveResult(path: '', fileName: name);
        },
      );
      await tester.binding.setSurfaceSize(const Size(600, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          builder: (context, child) {
            final scoped = RepositoriesScope(
              repositories: repos,
              child: child!,
            );
            return compact
                ? AppShellSearchScope(
                    searchPrograms: () async {},
                    child: scoped,
                  )
                : scoped;
          },
          home: ProgramsListScreen(
            csvExportDelivery: delivery,
            csvChoicePicker:
                (context, {required summary, required showPay}) async {
                  summaries.add(summary);
                  return const ProgramsCsvExportChoice(
                    CsvExportChoice.save,
                    includePay: true,
                  );
                },
          ),
        ),
      );
      await tester.pumpAndSettle();

      Future<void> export() async {
        await tester.tap(find.byKey(const ValueKey('programs-more-actions')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('programs-export-csv')));
        await tester.pumpAndSettle();
      }

      await export();
      expect(exported, hasLength(1));
      var rows = csvRecords(exported.last);
      expect(rows.map((r) => r['Title']), ['Alpha']);
      expect(rows.single['Pay'], '100.00');
      expect(rows.single['Currency'], 'USD');
      expect(
        [summaries.last.programs, summaries.last.archived],
        [1, 0],
        reason: 'Show archived off: the summary counts what is listed',
      );

      await tester.tap(find.byKey(const ValueKey('programs-more-actions')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('programs-toggle-archived')));
      await tester.pumpAndSettle();

      await export();
      rows = csvRecords(exported.last);
      expect(rows.map((r) => r['Title']), [
        'Alpha',
        'Bravo',
      ], reason: 'in the list\'s own order (title, ascending)');
      expect(
        [summaries.last.programs, summaries.last.archived],
        [2, 1],
        reason: 'Show archived on: the archived one is counted',
      );

      await tester.tap(find.byKey(const ValueKey('programs-sort-direction')));
      await tester.pumpAndSettle();
      await export();
      expect(csvRecords(exported.last).map((r) => r['Title']), [
        'Bravo',
        'Alpha',
      ], reason: 'the export follows the list when its order changes');
    });
  }

  for (final showPay in [true, false]) {
    testWidgets('with Show pay ${showPay ? 'on' : 'off'}, the dialog '
        '${showPay ? 'has no notice and the file has' : 'says pay is hidden and the file has no'} '
        'pay columns', (tester) async {
      final repos = openTestRepositories();
      await repos.programs.create(_program('p1', 'Alpha', pay: 12345));
      String? saved;
      final showPayNotifier = ValueNotifier<bool>(showPay);
      addTearDown(showPayNotifier.dispose);
      await tester.binding.setSurfaceSize(const Size(600, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          builder: (context, child) => RepositoriesScope(
            repositories: repos,
            child: ShowProgramPayScope(
              notifier: showPayNotifier,
              child: child!,
            ),
          ),
          home: ProgramsListScreen(
            // The real choice dialog, so its notice is what a caller sees.
            csvExportDelivery: CsvExportDelivery(
              saveInvoker: (csv, name) async {
                saved = csv;
                return JsonSaveResult(path: '', fileName: name);
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('programs-more-actions')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('programs-export-csv')));
      await tester.pumpAndSettle();

      final notice = find.byKey(const ValueKey('csv-export-notice'));
      final includePay = find.byKey(const ValueKey('programs-csv-include-pay'));
      if (showPay) {
        expect(notice, findsNothing);
        expect(
          tester.widget<CheckboxListTile>(includePay).value,
          isTrue,
          reason: 'ticked by default',
        );
        expect(
          tester
              .widget<Text>(
                find.byKey(const ValueKey('programs-csv-summary-pay')),
              )
              .data,
          '1 program has pay recorded.',
        );
      } else {
        expect(includePay, findsNothing);
        expect(
          tester.widget<Text>(notice).data,
          startsWith('Pay is hidden in Settings'),
        );
      }
      await tester.tap(find.byKey(const ValueKey('csv-export-save')));
      await tester.pumpAndSettle();

      final header = readRfc4180(saved!).first;
      expect(header.contains('Pay'), showPay);
      expect(header.contains('Currency'), showPay);
      expect(saved!.contains('123.45'), showPay);
    });
  }

  testWidgets('the item is off while the list shows no program', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.programs.create(
      _program('p1', 'Archived', archivedAt: DateTime.utc(2026, 2, 1)),
    );
    await tester.binding.setSurfaceSize(const Size(600, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        builder: (context, child) =>
            RepositoriesScope(repositories: repos, child: child!),
        home: const ProgramsListScreen(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('programs-more-actions')));
    await tester.pumpAndSettle();
    final item = tester.widget<PopupMenuItem<Object?>>(
      find.byKey(const ValueKey('programs-export-csv')),
    );
    expect(item.enabled, isFalse);
  });

  group('the real export dialog (#3075)', () {
    Future<({List<String> saved, ValueNotifier<bool> showPay})> pumpList(
      WidgetTester tester, {
      Size size = const Size(600, 1200),
      double textScale = 1,
    }) async {
      final repos = openTestRepositories();
      await repos.programs.create(_program('p1', 'Alpha', pay: 12345));
      await repos.programs.create(_program('p2', 'Bravo'));
      final saved = <String>[];
      final showPay = ValueNotifier<bool>(true);
      addTearDown(showPay.dispose);
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: RepositoriesScope(
              repositories: repos,
              child: ShowProgramPayScope(notifier: showPay, child: child!),
            ),
          ),
          home: ProgramsListScreen(
            csvExportDelivery: CsvExportDelivery(
              saveInvoker: (csv, name) async {
                saved.add(csv);
                return JsonSaveResult(path: '', fileName: name);
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return (saved: saved, showPay: showPay);
    }

    Future<void> openDialog(WidgetTester tester) async {
      await tester.tap(find.byKey(const ValueKey('programs-more-actions')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('programs-export-csv')));
      await tester.pumpAndSettle();
    }

    final includePay = find.byKey(const ValueKey('programs-csv-include-pay'));
    final save = find.byKey(const ValueKey('csv-export-save'));

    testWidgets('unticking pay leaves it out of that file; Show pay stays on '
        'and the next export is ticked again and has pay', (tester) async {
      final host = await pumpList(tester);
      await openDialog(tester);
      expect(
        tester
            .widget<Text>(
              find.byKey(const ValueKey('programs-csv-summary-count')),
            )
            .data,
        "The file has 2 programs, in the list's order.",
      );
      expect(
        tester
            .widget<Text>(
              find.byKey(const ValueKey('programs-csv-summary-archived')),
            )
            .data,
        'None of them is archived.',
      );
      expect(
        find.byKey(const ValueKey('programs-csv-summary-notes')),
        findsOneWidget,
      );
      await tester.tap(includePay);
      await tester.pumpAndSettle();
      expect(tester.widget<CheckboxListTile>(includePay).value, isFalse);
      await tester.tap(save);
      await tester.pumpAndSettle();

      expect(host.showPay.value, isTrue);
      final header = readRfc4180(host.saved.single).first;
      expect(header, isNot(contains('Pay')));
      expect(header, isNot(contains('Currency')));
      expect(host.saved.single, isNot(contains('123.45')));

      await openDialog(tester);
      expect(tester.widget<CheckboxListTile>(includePay).value, isTrue);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(csvRecords(host.saved.last).map((r) => r['Pay']), ['123.45', '']);
    });

    testWidgets('Cancel saves nothing', (tester) async {
      final host = await pumpList(tester);
      await openDialog(tester);
      await tester.tap(find.byKey(const ValueKey('csv-export-cancel')));
      await tester.pumpAndSettle();
      expect(host.saved, isEmpty);
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('at twice the text size on a 360 dp phone the dialog '
        'scrolls to its actions without overflowing', (tester) async {
      final host = await pumpList(
        tester,
        size: const Size(360, 640),
        textScale: 2,
      );
      await openDialog(tester);
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(includePay);
      await tester.pumpAndSettle();
      await tester.tap(includePay);
      await tester.pumpAndSettle();
      await tester.ensureVisible(save);
      await tester.pumpAndSettle();
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(readRfc4180(host.saved.single).first, isNot(contains('Pay')));
    });
  });
}
