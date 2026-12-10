import 'dart:async';

import 'package:compendium_app/src/data/backup_document.dart'
    show defaultBackupCodecRunner, runBackupCodecOnIsolate;
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/export/csv_export.dart';
import 'package:compendium_app/src/widgets/dances_csv_export_action.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/l10n_harness.dart';
import '../support/test_repositories.dart';

/// Records the dialog routes pushed and removed, in order.
class _DialogLog extends NavigatorObserver {
  final events = <String>[];

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is DialogRoute) events.add('push');
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is DialogRoute) events.add('remove');
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is DialogRoute) events.add('pop');
  }
}

/// The dances CSV export's progress dialog (pre-release audit finding E1-08).
void main() {
  // A worker isolate's reply never arrives under testWidgets' fake async.
  setUp(() {
    defaultBackupCodecRunner = <T>(T Function() work) async => work();
  });
  tearDown(() => defaultBackupCodecRunner = runBackupCodecOnIsolate);

  Future<BuildContext> pumpHost(
    WidgetTester tester,
    CompendiumRepositories repos,
    NavigatorObserver observer,
  ) async {
    late BuildContext captured;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        navigatorObservers: [observer],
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

  Future<CompendiumRepositories> library(int count) async {
    final repos = openTestRepositories();
    for (var i = 0; i < count; i++) {
      await repos.dances.create(
        Dance(
          id: 'd$i',
          title: 'Dance $i',
          createdAt: DateTime.utc(2026, 1, 1),
          updatedAt: DateTime.utc(2026, 1, 1),
        ),
      );
    }
    return repos;
  }

  testWidgets('a slow build shows a progress dialog, closed before the Save '
      'or Share choice', (tester) async {
    final repos = await library(6);
    final log = _DialogLog();
    final context = await pumpHost(tester, repos, log);

    var progressShownAtChoice = true;
    final done = exportDancesCsv(
      context,
      source: 'test',
      // Every build counts as slow, and yields after every dance.
      progressDelay: Duration.zero,
      buildSlice: Duration.zero,
      delivery: CsvExportDelivery(
        choicePicker: (context, {notice}) async {
          log.events.add('choice');
          progressShownAtChoice = find
              .byKey(const ValueKey('dances-csv-export-progress'))
              .evaluate()
              .isNotEmpty;
          return null;
        },
      ),
    );
    await tester.pumpAndSettle();
    await done;

    expect(log.events, ['push', 'remove', 'choice']);
    expect(progressShownAtChoice, isFalse);
    expect(find.text('Preparing the spreadsheet…'), findsNothing);
  });

  testWidgets('a fast build shows no progress dialog', (tester) async {
    final repos = await library(2);
    final log = _DialogLog();
    final context = await pumpHost(tester, repos, log);

    final done = exportDancesCsv(
      context,
      source: 'test',
      delivery: CsvExportDelivery(
        choicePicker: (context, {notice}) async {
          log.events.add('choice');
          return null;
        },
      ),
    );
    await tester.pumpAndSettle();
    await done;

    expect(log.events, ['choice']);
  });

  testWidgets('a delivery that never finishes does not disable the next '
      'export', (tester) async {
    final repos = await library(1);
    final context = await pumpHost(tester, repos, _DialogLog());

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
    unawaited(exportDancesCsv(context, source: 'test', delivery: delivery));
    await tester.pumpAndSettle();
    expect(asked, 1);

    final second = exportDancesCsv(context, source: 'test', delivery: delivery);
    await tester.pumpAndSettle();
    await second;
    expect(asked, 2);
  });
}
