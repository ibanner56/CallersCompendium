import 'dart:async';

import 'package:compendium_app/src/data/backup_document.dart'
    show
        defaultBackupCodecRunner,
        runBackupCodecInline,
        runBackupCodecOnIsolate;
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/export/csv_export.dart';
import 'package:compendium_app/src/widgets/programs_csv_export_action.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/l10n_harness.dart';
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

/// The programs CSV export runs one at a time: a second activation while one
/// is loading and building its rows does nothing (S35's follow-up to #2627,
/// which gave the dances CSV export the same guard).
void main() {
  // A worker isolate's reply never arrives under testWidgets' fake async.
  setUp(() => defaultBackupCodecRunner = runBackupCodecInline);
  tearDown(() => defaultBackupCodecRunner = runBackupCodecOnIsolate);

  late _GatedPrograms programs;

  Future<BuildContext> pumpHost(WidgetTester tester) async {
    final db = openWidgetTestDatabase();
    programs = _GatedPrograms(db);
    final repos = CompendiumRepositories(
      db,
      shippedTaxonomies.anyForm,
      taxonomyForForm: shippedTaxonomies.forForm,
      programs: programs,
    );
    final now = DateTime.utc(2026, 1, 1);
    await repos.programs.create(
      Program(id: 'p1', title: 'Alpha', createdAt: now, updatedAt: now),
    );
    late BuildContext captured;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        home: RepositoriesScope(
          repositories: repos,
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
    );
    return captured;
  }

  testWidgets('a second activation while an export is loading starts no '
      'second export; the next one after it runs', (tester) async {
    final context = await pumpHost(tester);
    var asked = 0;
    final delivery = CsvExportDelivery(
      choicePicker: (context, {notice}) async {
        asked++;
        return null;
      },
    );
    Future<void> export() => exportProgramsCsv(
      context,
      programIds: const ['p1'],
      delivery: delivery,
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
    final delivery = CsvExportDelivery(
      choicePicker: (context, {notice}) async {
        asked++;
        return null;
      },
    );
    Future<void> export() => exportProgramsCsv(
      context,
      programIds: const ['p1'],
      delivery: delivery,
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
    final delivery = CsvExportDelivery(
      choicePicker: (context, {notice}) {
        asked++;
        // The first choice is never answered, as a lost share result.
        return asked == 1
            ? Completer<CsvExportChoice?>().future
            : Future.value(null);
      },
    );
    Future<void> export() => exportProgramsCsv(
      context,
      programIds: const ['p1'],
      delivery: delivery,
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
}
