import 'dart:async';

import 'package:compendium_app/src/sync/sync_controller.dart';
import 'package:compendium_app/src/sync/sync_coordinator.dart';
import 'package:compendium_app/src/sync/sync_network.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_clock.dart';
import '../support/noop_sync_transport.dart';
import '../support/test_repositories.dart';

/// Device-scoped settings writes (#1933): a window move must not schedule a
/// sync pass, and nothing here may strand a counter that swallows a later edit.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late CompendiumRepositories repos;
  late int passes;
  late SyncController controller;
  late StreamSubscription<Object?> subscription;

  Future<void> settle() async {
    await pumpEventQueue();
    await Future<void>.delayed(const Duration(milliseconds: 60));
  }

  // Called inside each test, on its fake clock. A table subscription made in
  // `setUp` would deliver each change, and so arm the controller's debounce,
  // on real timers, and a check that no pass ran would then pass before the
  // debounce had run out.
  Future<void> start() async {
    repos = openTestRepositories();
    passes = 0;
    final coordinator = SyncCoordinator(
      syncId: 'configured',
      deviceId: 'device',
      store: CompendiumSyncCoordinatorStore(repos),
      transport: NoopSyncCoordinatorTransport(),
      passOperation: ({initialStore}) async {
        passes++;
        return SyncPassResult(SyncPassStatus.completed);
      },
    );
    controller = SyncController(
      settings: repos.settings,
      syncLocal: repos.syncLocal,
      coordinator: () => coordinator,
      reconfigure: ({bool startPass = true}) async {},
      classifier: _Unmetered(),
      debounce: const Duration(milliseconds: 10),
    );
    addTearDown(controller.dispose);
    // Production wiring (`main.dart`): table names to `notifyTableUpdates`.
    subscription = repos.db.tableUpdates().listen((updates) {
      controller.notifyTableUpdates({for (final u in updates) u.table});
    });
    addTearDown(subscription.cancel);
    await controller.load();
    await controller.setEnabled(true);
    await settle();
    passes = 0;
  }

  testOnFakeClock('a device-scoped write schedules no pass', () async {
    await start();
    await repos.settings.set('window_frame', {'x': 1});
    await settle();
    expect(passes, 0);
  });

  testOnFakeClock('a device-local write schedules no pass', () async {
    await start();
    expect(
      classifySettingsKey('perform_text_scale')!.egress,
      EgressClass.deviceLocal,
    );
    await repos.settings.set('perform_text_scale', 1.5);
    await settle();
    expect(passes, 0);
  });

  testOnFakeClock(
    'a screen-bound setting is per-device: its write schedules no pass, '
    'while the app theme still syncs',
    () async {
      await start();
      // settings-sync-scope (2026-10-29): language, motion and the Perform
      // screen settings stay on each device; theme keeps syncing.
      for (final MapEntry(:key, :value) in const {
        'app_locale': 'de',
        'reduce_motion': true,
        'auto_size_perform_cards': false,
        'perform_stage_mode': false,
      }.entries) {
        await repos.settings.set(key, value);
        await settle();
        expect(passes, 0, reason: key);
      }
      await repos.settings.set('theme_mode', 'dark');
      await settle();
      expect(passes, 1);
    },
  );

  testOnFakeClock('a shareable write schedules exactly one pass', () async {
    await start();
    await repos.settings.set('confirm_before_delete', true);
    await settle();
    expect(passes, 1);
  });

  testOnFakeClock('an unclassified key schedules a pass', () async {
    await start();
    expect(classifySettingsKey('no_such_setting_1933'), isNull);
    await repos.settings.set('no_such_setting_1933', 1);
    await settle();
    expect(passes, 1);
  });

  testOnFakeClock(
    'removing a shareable key permanently schedules a pass',
    () async {
      await start();
      await repos.settings.set('confirm_before_delete', true);
      await settle();
      passes = 0;
      await repos.settings.remove('confirm_before_delete', permanent: true);
      await settle();
      expect(passes, 1);
    },
  );

  testOnFakeClock(
    'a shareable write batched with a device-scoped one schedules a '
    'pass',
    () async {
      await start();
      await repos.db.transaction(() async {
        await repos.settings.set('window_frame', {'x': 2});
        await repos.settings.set('confirm_before_delete', false);
      });
      await settle();
      expect(passes, 1);
    },
  );

  testOnFakeClock(
    'a device-scoped write batched with a synced table schedules a '
    'pass',
    () async {
      await start();
      // One commit: the tally is device-scoped only, but `dances` is in the
      // batch, so it is a real edit.
      await repos.db.transaction(() async {
        await repos.settings.set('window_frame', {'x': 2});
        await repos.dances.create(
          Dance(
            id: 'd1',
            title: 'My Dance',
            figures: const [],
            createdAt: DateTime.utc(2026, 10, 26),
            updatedAt: DateTime.utc(2026, 10, 26),
          ),
        );
      });
      await settle();
      expect(passes, 1);
    },
  );

  testOnFakeClock(
    'a no-op device-scoped write strands nothing: the next genuine '
    'edit still schedules a pass',
    () async {
      await start();
      // Removing an absent key writes no row, so no table update follows it.
      await repos.settings.remove('window_frame', permanent: true);
      await settle();
      expect(passes, 0);

      await repos.settings.set('confirm_before_delete', true);
      await settle();
      expect(passes, 1);
    },
  );

  testOnFakeClock(
    'a device-scoped write does not swallow the controller\'s own '
    'expectation or a later edit',
    () async {
      await start();
      await repos.settings.set('window_frame', {'x': 3});
      await settle();
      await controller.setWifiOnly(false);
      await settle();
      expect(passes, 0, reason: 'the controller\'s own write is bookkeeping');
      await repos.settings.set('confirm_before_delete', true);
      await settle();
      expect(passes, 1);
    },
  );
}

class _Unmetered implements SyncNetworkClassifier {
  @override
  Future<SyncNetworkKind> current() async => SyncNetworkKind.unmetered;
}
