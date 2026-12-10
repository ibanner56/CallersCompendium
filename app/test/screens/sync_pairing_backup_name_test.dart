import 'package:clock/clock.dart';
import 'package:compendium_app/src/data/backup_document.dart'
    show
        defaultBackupCodecRunner,
        runBackupCodecInline,
        runBackupCodecOnIsolate;
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/screens/settings/sync_pairing_screen.dart';
import 'package:compendium_app/src/sync/sync_controller.dart';
import 'package:compendium_app/src/sync/sync_network.dart';
import 'package:compendium_app/src/sync/sync_scope.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/l10n_harness.dart';
import '../support/test_repositories.dart';

final class _Network implements SyncNetworkClassifier {
  @override
  Future<SyncNetworkKind> current() async => SyncNetworkKind.unmetered;
}

/// The backup offered while pairing is named like every other backup: by the
/// device's local date, not the UTC date (#2700).
///
/// The clock reads 11:30 pm local on 15 July. In any zone west of UTC that
/// instant is already 16 July in UTC, so a UTC-dated name fails this test
/// there, and CI and preflight run the suite at UTC-10 (`test_zone_test.dart`).
/// In a zone at UTC+0, as in a by-hand run without `TZ`, the two dates
/// coincide and the test cannot tell them apart.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  // testWidgets' fake async never delivers a worker isolate's reply, so the
  // backup codec runs inline here (production runs it on an isolate).
  setUp(() => defaultBackupCodecRunner = runBackupCodecInline);
  tearDown(() => defaultBackupCodecRunner = runBackupCodecOnIsolate);

  testWidgets('Back up now suggests a file named by the local date', (
    tester,
  ) async {
    // Tall enough that the lazy list builds the backup offer unscrolled.
    tester.view.physicalSize = const Size(800, 6000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final names = <String>[];
    final repos = openTestRepositories();
    final controller = SyncController(
      settings: repos.settings,
      syncLocal: repos.syncLocal,
      coordinator: () => null,
      reconfigure: ({bool startPass = true}) async {},
      classifier: _Network(),
    );
    addTearDown(controller.dispose);
    await tester.runAsync(controller.load);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        home: RepositoriesScope(
          repositories: repos,
          child: SyncScope(
            controller: controller,
            child: SyncPairingScreen(
              backupSaver: (json, name) async {
                names.add(name);
                return true;
              },
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('sync-pairing-connect')));
    await tester.pumpAndSettle();

    final lateEvening = Clock.fixed(DateTime(2026, 7, 15, 23, 30));
    final accept = find.byKey(const ValueKey('sync-pairing-backup-accept'));
    await withClock(lateEvening, () => tester.tap(accept));
    await tester.pumpAndSettle();

    expect(names, ['callers-compendium-backup-2026-07-15.json']);
  });
}
