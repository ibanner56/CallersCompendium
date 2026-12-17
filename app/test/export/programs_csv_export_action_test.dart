import 'dart:async';

import 'package:compendium_app/src/data/backup_document.dart'
    show
        defaultBackupCodecRunner,
        runBackupCodecInline,
        runBackupCodecOnIsolate;
import 'package:compendium_app/l10n/app_localizations.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/data/show_program_pay_scope.dart';
import 'package:compendium_app/src/export/csv_export.dart';
import 'package:compendium_app/src/export/programs_csv.dart';
import 'package:compendium_app/src/export/programs_csv_export_dialog.dart';
import 'package:compendium_app/src/export/share_file.dart';
import 'package:compendium_app/src/widgets/programs_csv_export_action.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/l10n_harness.dart';
import 'rfc4180_test_reader.dart';
import '../support/test_repositories.dart';

/// Programs whose [getByIds] can be held open, or made to fail, so a test can
/// act while an export is still loading its programs.
class _GatedPrograms extends ProgramRepository {
  _GatedPrograms(super.db);

  Completer<void>? gate;
  bool fail = false;
  int reads = 0;

  @override
  Future<List<Program>> getByIds(
    Iterable<String> ids, {
    bool includeDeleted = false,
  }) async {
    reads++;
    final held = gate;
    if (held != null) await held.future;
    if (fail) throw StateError('programs unreadable');
    return super.getByIds(ids, includeDeleted: includeDeleted);
  }
}

/// A delivery that records what it was given to save or share, and is never
/// asked to choose: the programs export asks with its own dialog.
({CsvExportDelivery delivery, List<String> saved, List<String> shared})
recordingDelivery() {
  final saved = <String>[];
  final shared = <String>[];
  return (
    delivery: CsvExportDelivery(
      choicePicker: (context, {notice}) =>
          throw StateError('the programs export asks with its own dialog'),
      saveInvoker: (csv, name) async {
        saved.add(csv);
        return JsonSaveResult(path: '', fileName: name);
      },
      shareInvoker: (params) async => shared.add('shared'),
      fileWriter: (contents, name) async => throw UnimplementedError(),
    ),
    saved: saved,
    shared: shared,
  );
}

/// The programs CSV export runs one at a time: a second activation while one
/// is loading and building its rows does nothing, as #2627 made the dances
/// CSV export do.
void main() {
  // A worker isolate's reply never arrives under testWidgets' fake async.
  setUp(() => defaultBackupCodecRunner = runBackupCodecInline);
  tearDown(() => defaultBackupCodecRunner = runBackupCodecOnIsolate);

  late _GatedPrograms programs;

  late CompendiumRepositories repos;

  Future<BuildContext> pumpHost(
    WidgetTester tester, {
    ValueNotifier<bool>? showPay,
  }) async {
    final db = openWidgetTestDatabase();
    programs = _GatedPrograms(db);
    repos = CompendiumRepositories(
      db,
      shippedTaxonomies.anyForm,
      taxonomyForForm: shippedTaxonomies.forForm,
      programs: programs,
    );
    final now = DateTime.utc(2026, 1, 1);
    await repos.programs.create(
      Program(
        id: 'p1',
        title: 'Alpha',
        payMinorUnits: 12345,
        payCurrency: 'USD',
        createdAt: now,
        updatedAt: now,
      ),
    );
    await repos.programs.create(
      Program(
        id: 'p2',
        title: 'Bravo',
        archivedAt: now,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await repos.programs.create(
      Program(
        id: 'p3',
        title: 'Charlie',
        payMinorUnits: 5000,
        payCurrency: 'JPY',
        createdAt: now,
        updatedAt: now,
      ),
    );
    late BuildContext captured;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        home: RepositoriesScope(
          repositories: repos,
          child: ShowProgramPayScope(
            notifier: showPay ?? ValueNotifier<bool>(true),
            child: Scaffold(
              body: Builder(
                builder: (context) {
                  captured = context;
                  return const SizedBox.expand();
                },
              ),
            ),
          ),
        ),
      ),
    );
    return captured;
  }

  testWidgets('a second activation while an export is loading starts no '
      'second export; the next one after it runs', (tester) async {
    final context = await pumpHost(tester);
    var asked = 0;
    Future<void> export() => exportProgramsCsv(
      context,
      programIds: const ['p1'],
      // Never the platform's own save: a broken Cancel must fail, not hang.
      delivery: recordingDelivery().delivery,
      choicePicker: (context, {required summary, required showPay}) async {
        asked++;
        return null;
      },
      source: 'test',
    );

    programs.gate = Completer<void>();
    final first = export();
    final second = export();
    await tester.pump();
    programs.gate!.complete();
    programs.gate = null;
    await tester.pumpAndSettle();
    await Future.wait([first, second]);
    expect(programs.reads, 1, reason: 'the second activation loaded nothing');
    expect(asked, 1, reason: 'one export, one Save or Share choice');

    final third = export();
    await tester.pumpAndSettle();
    await third;
    expect(asked, 2, reason: 'an export after the first one ends runs');
  });

  testWidgets('an export that fails does not disable the next one', (
    tester,
  ) async {
    final context = await pumpHost(tester);
    var asked = 0;
    Future<void> export() => exportProgramsCsv(
      context,
      programIds: const ['p1'],
      // Never the platform's own save: a broken Cancel must fail, not hang.
      delivery: recordingDelivery().delivery,
      choicePicker: (context, {required summary, required showPay}) async {
        asked++;
        return null;
      },
      source: 'test',
    );

    programs.fail = true;
    await export();
    await tester.pumpAndSettle();
    expect(asked, 0);
    expect(
      find.text("Couldn't make this spreadsheet. Try again."),
      findsOneWidget,
    );

    programs.fail = false;
    final next = export();
    await tester.pumpAndSettle();
    await next;
    expect(asked, 1);
  });

  testWidgets('a delivery that never finishes does not disable the next '
      'export', (tester) async {
    final context = await pumpHost(tester);
    var asked = 0;
    Future<void> export() => exportProgramsCsv(
      context,
      programIds: const ['p1'],
      // Never the platform's own save: a broken Cancel must fail, not hang.
      delivery: recordingDelivery().delivery,
      choicePicker: (context, {required summary, required showPay}) {
        asked++;
        // The first choice is never answered, as a lost share result.
        return asked == 1
            ? Completer<ProgramsCsvExportChoice?>().future
            : Future.value(null);
      },
      source: 'test',
    );

    unawaited(export());
    await tester.pumpAndSettle();
    expect(asked, 1);

    final second = export();
    await tester.pumpAndSettle();
    await second;
    expect(asked, 2);
  });

  group('the export dialog (#3075)', () {
    testWidgets('unticking pay leaves both pay columns out of this file only; '
        'Show pay is unchanged', (tester) async {
      final showPay = ValueNotifier<bool>(true);
      addTearDown(showPay.dispose);
      final context = await pumpHost(tester, showPay: showPay);
      final out = recordingDelivery();
      final offered = <bool>[];
      var includePay = false;

      Future<void> export() async {
        final done = exportProgramsCsv(
          context,
          programIds: const ['p1', 'p3'],
          delivery: out.delivery,
          choicePicker: (context, {required summary, required showPay}) async {
            offered.add(showPay);
            return ProgramsCsvExportChoice(
              CsvExportChoice.save,
              includePay: includePay,
            );
          },
          source: 'test',
        );
        await tester.pumpAndSettle();
        await done;
      }

      await export();
      expect(offered, [true], reason: 'the checkbox is offered');
      expect(showPay.value, isTrue, reason: 'Show pay is not changed');
      final header = readRfc4180(out.saved.single).first;
      expect(header, isNot(contains('Pay')));
      expect(header, isNot(contains('Currency')));
      expect(out.saved.single, isNot(contains('123.45')));
      expect(out.saved.single, isNot(contains('USD')));
      expect(csvRecords(out.saved.single).map((r) => r['Title']), [
        'Alpha',
        'Charlie',
      ]);

      includePay = true;
      await export();
      final rows = csvRecords(out.saved.last);
      expect(rows.map((r) => r['Pay']), ['123.45', '5000']);
      expect(rows.map((r) => r['Currency']), ['USD', 'JPY']);
    });

    testWidgets('while Show pay is off, ticking pay cannot put it in the '
        'file', (tester) async {
      final showPay = ValueNotifier<bool>(false);
      addTearDown(showPay.dispose);
      final context = await pumpHost(tester, showPay: showPay);
      final out = recordingDelivery();
      bool? offered;
      final done = exportProgramsCsv(
        context,
        programIds: const ['p1'],
        delivery: out.delivery,
        choicePicker: (context, {required summary, required showPay}) async {
          offered = showPay;
          // A picker that wrongly says yes: the export still leaves pay out.
          return const ProgramsCsvExportChoice(
            CsvExportChoice.save,
            includePay: true,
          );
        },
        source: 'test',
      );
      await tester.pumpAndSettle();
      await done;
      expect(offered, isFalse);
      expect(readRfc4180(out.saved.single).first, isNot(contains('Pay')));
      expect(out.saved.single, isNot(contains('123.45')));
    });

    testWidgets('the summary counts the programs loaded, not the IDs asked '
        'for: one deleted while the export loads is in neither', (
      tester,
    ) async {
      final context = await pumpHost(tester);
      final out = recordingDelivery();
      ProgramsCsvSummary? seen;
      programs.gate = Completer<void>();
      final done = exportProgramsCsv(
        context,
        programIds: const ['p1', 'p2', 'p3'],
        delivery: out.delivery,
        choicePicker: (context, {required summary, required showPay}) async {
          seen = summary;
          return const ProgramsCsvExportChoice(
            CsvExportChoice.save,
            includePay: true,
          );
        },
        source: 'test',
      );
      await tester.pump();
      await repos.programs.softDelete('p3', at: DateTime.utc(2026, 2, 1));
      programs.gate!.complete();
      programs.gate = null;
      await tester.pumpAndSettle();
      await done;

      expect(seen!.programs, 2);
      expect(seen!.archived, 1, reason: 'Bravo is archived');
      expect(seen!.withPay, 1, reason: 'Charlie, the other paid one, is gone');
      final rows = csvRecords(out.saved.single);
      expect(rows.map((r) => r['Title']), ['Alpha', 'Bravo']);
      expect(rows.where((r) => r['Pay']!.isNotEmpty), hasLength(1));
    });

    testWidgets('a save that fails says so, and never that it saved', (
      tester,
    ) async {
      final context = await pumpHost(tester);
      final done = exportProgramsCsv(
        context,
        programIds: const ['p1'],
        delivery: CsvExportDelivery(
          saveInvoker: (csv, name) async => throw StateError('disk full'),
        ),
        choicePicker: (context, {required summary, required showPay}) async =>
            const ProgramsCsvExportChoice(
              CsvExportChoice.save,
              includePay: true,
            ),
        source: 'test',
      );
      await tester.pumpAndSettle();
      await done;
      final l10n = lookupAppLocalizations(const Locale('en'));
      expect(find.text(l10n.exportCsvSaveError), findsOneWidget);
      expect(find.textContaining('saved'), findsNothing);
      expect(find.textContaining('Saved'), findsNothing);
    });

    testWidgets('Cancel saves and shares nothing', (tester) async {
      final context = await pumpHost(tester);
      final out = recordingDelivery();
      final done = exportProgramsCsv(
        context,
        programIds: const ['p1'],
        delivery: out.delivery,
        choicePicker: (context, {required summary, required showPay}) async =>
            null,
        source: 'test',
      );
      await tester.pumpAndSettle();
      await done;
      expect(out.saved, isEmpty);
      expect(out.shared, isEmpty);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('a second activation while the chosen file is encoding starts '
        'no second export', (tester) async {
      final context = await pumpHost(tester);
      final out = recordingDelivery();
      final encoding = Completer<void>();
      defaultBackupCodecRunner = <T>(T Function() work) async {
        await encoding.future;
        return work();
      };
      var asked = 0;
      Future<void> export() => exportProgramsCsv(
        context,
        programIds: const ['p1'],
        delivery: out.delivery,
        choicePicker: (context, {required summary, required showPay}) async {
          asked++;
          return const ProgramsCsvExportChoice(
            CsvExportChoice.save,
            includePay: true,
          );
        },
        source: 'test',
      );

      final first = export();
      await tester.pumpAndSettle();
      expect(asked, 1);
      final readsBefore = programs.reads;
      final second = export();
      await tester.pumpAndSettle();
      expect(
        programs.reads,
        readsBefore,
        reason: 'the second one loaded nothing',
      );
      encoding.complete();
      await tester.pumpAndSettle();
      await Future.wait([first, second]);
      expect(asked, 1);
      expect(out.saved, hasLength(1));

      defaultBackupCodecRunner = runBackupCodecInline;
      final third = export();
      await tester.pumpAndSettle();
      await third;
      expect(asked, 2, reason: 'the guard is released after encoding');
    });
  });
}
