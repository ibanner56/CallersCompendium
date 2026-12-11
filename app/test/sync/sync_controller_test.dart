import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:compendium_app/src/diagnostics/crash_reporter.dart';
import 'package:compendium_app/src/diagnostics/error_log.dart';
import 'package:compendium_app/src/screens/settings/settings_keys.dart';
import 'package:compendium_app/src/sync/sync_controller.dart';
import 'package:compendium_app/src/sync/sync_coordinator.dart';
import 'package:compendium_app/src/sync/sync_http_client.dart';
import 'package:compendium_app/src/sync/sync_network.dart';
import 'package:compendium_app/src/sync/sync_runtime.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:drift/drift.dart' show Variable, driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';

import '../support/controllable_sync_transport.dart';
import '../support/fake_clock.dart';
import '../support/noop_sync_transport.dart';
import '../support/test_repositories.dart';

final class _RecordingCrashSink implements CrashLogSink {
  final List<({Object error, String source})> records = [];

  @override
  void record(Object error, StackTrace? stack, {required String source}) =>
      records.add((error: error, source: source));
}

final class _FixedNetwork implements SyncNetworkClassifier {
  _FixedNetwork(this.kind);
  SyncNetworkKind kind;
  @override
  Future<SyncNetworkKind> current() async => kind;
}

/// Records what the surface asked the transport to do, so a test can
/// assert the *request* rather than only its visible effect.
final class _Admin {
  _Admin({
    this.storeBody,
    this.devices = const ['device_1', 'peer_a', 'peer_b'],
    this.manifests = const {},
    this.storeGate,
  });

  /// Overrides the generated store body when a test needs a malformed one.
  final String? storeBody;

  /// Ids returned by `GET /v1/store`, including this device's own — as the
  /// server sends them (spec §5: "including the caller if it has
  /// published").
  final List<String> devices;

  /// What `GET /v1/manifests/{id}` answers: a manifest, its raw JSON body,
  /// or a status code for a refusal. An id with no entry answers `404`.
  final Map<String, Object> manifests;

  /// Holds `GET /v1/store` until completed, when set.
  final Completer<void>? storeGate;

  /// Runs as `GET /v1/store` arrives, before it is answered.
  Future<void> Function()? onStoreRead;

  /// Every request, in order, as `METHOD path`.
  final List<String> requests = [];

  /// The per-request deadline each client was built with.
  final List<Duration?> requestTimeouts = [];

  /// Assigned per test rather than constructed, so each case reads as the one
  /// answer it changes.
  SyncResponseKind storeKind = SyncResponseKind.success;
  SyncResponseKind manifestKind = SyncResponseKind.success;
  SyncResponseKind wipeKind = SyncResponseKind.success;

  final List<String> removed = [];
  int storeReads = 0;
  int wipes = 0;
  int closes = 0;

  SyncHttpResponse _response(SyncResponseKind kind, {String? body}) =>
      SyncHttpResponse(
        statusCode: switch (kind) {
          SyncResponseKind.success => 204,
          SyncResponseKind.notFound => 404,
          _ => 500,
        },
        kind: kind,
        headers: const {},
        body: body == null ? const [] : utf8.encode(body),
      );

  SyncDeviceAdmin adminWith({Duration? requestTimeout}) {
    requestTimeouts.add(requestTimeout);
    return admin;
  }

  SyncDeviceAdmin get admin => SyncDeviceAdmin(
    getStore: ({required previouslyUsed}) async {
      storeReads++;
      requests.add('GET store');
      await onStoreRead?.call();
      await storeGate?.future;
      return SyncStoreResult(
        response: _response(
          storeKind,
          body:
              storeBody ?? jsonEncode({'epoch': 'epoch-1', 'devices': devices}),
        ),
      );
    },
    getManifest: (deviceId) async {
      requests.add('GET manifests/$deviceId');
      return switch (manifests[deviceId]) {
        final SyncManifest manifest => SyncHttpResponse(
          statusCode: 200,
          kind: SyncResponseKind.success,
          headers: const {},
          body: encodeSyncManifestUtf8(manifest),
        ),
        final String raw => SyncHttpResponse(
          statusCode: 200,
          kind: SyncResponseKind.success,
          headers: const {},
          body: utf8.encode(raw),
        ),
        final int status => SyncHttpResponse(
          statusCode: status,
          kind: status == 404
              ? SyncResponseKind.notFound
              : SyncResponseKind.serverError,
          headers: const {},
          body: const [],
        ),
        _ => _response(SyncResponseKind.notFound),
      };
    },
    deleteManifest: (deviceId) async {
      requests.add('DELETE manifests/$deviceId');
      removed.add(deviceId);
      return _response(manifestKind);
    },
    deleteStore: () async {
      wipes++;
      return _response(wipeKind);
    },
    close: () => closes++,
  );
}

/// A sync-local repository whose every transaction fails, standing in for the
/// local clear failing after the server has already destroyed the store.
final class _FailingSyncLocal extends SyncLocalRepository {
  _FailingSyncLocal(super.db);

  @override
  Future<T> transaction<T>(
    Future<T> Function(SyncLocalTransaction transaction) action,
  ) => Future<T>.error(StateError('local clear failed'));
}

/// A coordinator whose pass operation counts calls and never reaches a network.
SyncCoordinator _coordinator(
  CompendiumRepositories repos,
  List<int> passes, {
  SyncPassStatus status = SyncPassStatus.completed,
}) => SyncCoordinator(
  syncId: 'configured',
  deviceId: 'device',
  store: CompendiumSyncCoordinatorStore(repos),
  transport: NoopSyncCoordinatorTransport(),
  passOperation: ({initialStore}) async {
    passes.add(1);
    return SyncPassResult(status);
  },
);

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late CompendiumRepositories repos;
  late List<int> passes;
  late _FixedNetwork network;
  late DateTime clock;
  SyncCoordinator? coordinator;

  SyncController build({Duration debounce = const Duration(seconds: 30)}) {
    final controller = SyncController(
      settings: repos.settings,
      syncLocal: repos.syncLocal,
      coordinator: () => coordinator,
      reconfigure: ({bool startPass = true}) async {},
      classifier: network,
      now: () => clock,
      debounce: debounce,
    );
    addTearDown(controller.dispose);
    return controller;
  }

  setUp(() {
    repos = openTestRepositories();
    passes = [];
    network = _FixedNetwork(SyncNetworkKind.unmetered);
    clock = DateTime.utc(2026, 9, 21, 12);
    coordinator = _coordinator(repos, passes);
  });

  group('defaults and enablement', () {
    test('sync is off and WiFi-only is on by default', () async {
      final controller = build();
      await controller.load();
      expect(controller.enabled, isFalse);
      expect(controller.wifiOnly, isTrue);
      expect(controller.excludeImports, isFalse);
    });

    test('while disabled no trigger reaches the coordinator', () async {
      final controller = build();
      await controller.load();
      for (final trigger in SyncTrigger.values) {
        expect(await controller.trigger(trigger), SyncGateOutcome.disabled);
      }
      expect(passes, isEmpty);
    });

    test('enabled but unpaired makes no request', () async {
      final controller = build();
      await controller.load();
      await controller.setEnabled(true);
      coordinator = null;
      expect(await controller.onAppStart(), SyncGateOutcome.notPaired);
      expect(passes, isEmpty);
    });

    test('enabling persists consent and asks for reconfiguration', () async {
      var reconfigured = 0;
      final controller = SyncController(
        settings: repos.settings,
        syncLocal: repos.syncLocal,
        coordinator: () => null,
        reconfigure: ({bool startPass = true}) async => reconfigured++,
        classifier: network,
      );
      addTearDown(controller.dispose);
      await controller.setEnabled(true);
      expect(await repos.settings.get(kSyncEnabledKey), isTrue);
      await controller.setEnabled(false);
      expect(await repos.settings.get(kSyncEnabledKey), isFalse);
      expect(reconfigured, 2);
    });
  });

  group('§6.12 triggers', () {
    test('a metered connection suppresses automatic passes', () async {
      final controller = build();
      await controller.load();
      await controller.setEnabled(true);
      network.kind = SyncNetworkKind.metered;

      expect(
        await controller.trigger(SyncTrigger.appStart),
        SyncGateOutcome.suppressedMetered,
      );
      expect(
        await controller.trigger(SyncTrigger.debouncedChange),
        SyncGateOutcome.suppressedMetered,
      );
      expect(passes, isEmpty);
      expect(controller.lastSuccessAt, isNull);
    });

    test('a manual attempt on a metered connection routes to the setting '
        'instead of running or failing', () async {
      final controller = build();
      await controller.load();
      await controller.setEnabled(true);
      network.kind = SyncNetworkKind.metered;
      var routed = 0;
      controller.wifiSettingRequests.addListener(() => routed++);

      expect(await controller.syncNow(), SyncGateOutcome.suppressedMetered);
      expect(routed, 1);
      expect(passes, isEmpty);
    });

    test(
      'a suppressed pass runs at the next trigger without user action',
      () async {
        final controller = build();
        await controller.load();
        await controller.setEnabled(true);
        network.kind = SyncNetworkKind.metered;
        await controller.trigger(SyncTrigger.appStart);
        expect(passes, isEmpty);

        network.kind = SyncNetworkKind.unmetered;
        expect(
          await controller.trigger(SyncTrigger.debouncedChange),
          SyncGateOutcome.ran,
        );
        expect(passes, hasLength(1));
      },
    );

    test(
      'setExcludeImports persists and is off by default (spec §6.1)',
      () async {
        final controller = build();
        await controller.load();
        expect(controller.excludeImports, isFalse);

        await controller.setExcludeImports(true);
        expect(controller.excludeImports, isTrue);
        expect(await repos.settings.get(kSyncExcludeImportsKey), isTrue);

        await controller.setExcludeImports(false);
        expect(controller.excludeImports, isFalse);
        expect(await repos.settings.get(kSyncExcludeImportsKey), isFalse);
      },
    );

    test('turning WiFi-only off lets a metered connection sync', () async {
      final controller = build();
      await controller.load();
      await controller.setEnabled(true);
      await controller.setWifiOnly(false);
      network.kind = SyncNetworkKind.metered;

      expect(await controller.syncNow(), SyncGateOutcome.ran);
      expect(passes, hasLength(1));
      expect(await repos.settings.get(kSyncWifiOnlyKey), isFalse);
    });

    test('offline suppresses a pass and records nothing', () async {
      final controller = build();
      await controller.load();
      await controller.setEnabled(true);
      network.kind = SyncNetworkKind.offline;
      expect(await controller.syncNow(), SyncGateOutcome.suppressedOffline);
      expect(passes, isEmpty);
      expect(controller.lastSuccessAt, isNull);
    });

    test('an unknown connection is not treated as metered', () async {
      final controller = build();
      await controller.load();
      await controller.setEnabled(true);
      network.kind = SyncNetworkKind.unknown;
      expect(await controller.syncNow(), SyncGateOutcome.ran);
    });

    test('a completed pass records the last-success time; a failed one does '
        'not', () async {
      final controller = build();
      await controller.load();
      await controller.setEnabled(true);
      coordinator = _coordinator(repos, passes, status: SyncPassStatus.failed);
      await controller.syncNow();
      expect(controller.lastSuccessAt, isNull);

      coordinator = _coordinator(repos, passes);
      await controller.syncNow();
      expect(controller.lastSuccessAt, clock);
      expect(
        await repos.settings.get(kSyncLastSuccessAtKey),
        clock.toIso8601String(),
      );
    });

    test('a coordinator that throws is recorded as a failed pass, not an '
        'unhandled error', () async {
      coordinator = SyncCoordinator(
        syncId: 'configured',
        deviceId: 'device',
        store: CompendiumSyncCoordinatorStore(repos),
        transport: NoopSyncCoordinatorTransport(),
        passOperation: ({initialStore}) async =>
            throw StateError('sync isolate crashed'),
      );
      final controller = build();
      await controller.load();
      await controller.setEnabled(true);

      // The await itself must not throw: a debounced pass reaches this
      // through `unawaited(trigger(...))`, so an uncaught error here would
      // become an unhandled async error rather than a status the surface
      // can read.
      expect(await controller.syncNow(), SyncGateOutcome.ran);
      expect(controller.lastResult?.status, SyncPassStatus.failed);
      expect(controller.lastSuccessAt, isNull);
    });

    testOnFakeClock(
      'changes inside the debounce window share one automatic pass',
      () async {
        final controller = build(debounce: const Duration(milliseconds: 20));
        await controller.load();
        await controller.setEnabled(true);
        controller
          ..notifyLocalChange()
          ..notifyLocalChange()
          ..notifyLocalChange();
        await Future<void>.delayed(const Duration(milliseconds: 120));
        expect(passes, hasLength(1));
      },
    );

    testOnFakeClock(
      'bookkeeping-only table updates schedule nothing',
      () async {
        final controller = build(debounce: const Duration(milliseconds: 10));
        await controller.load();
        await controller.setEnabled(true);
        passes.clear();
        controller.notifyTableUpdates({'baseline_entries', 'review_queue'});
        await Future<void>.delayed(const Duration(milliseconds: 80));
        expect(passes, isEmpty);
      },
    );

    testOnFakeClock(
      'a content table alongside a bookkeeping table still schedules a '
      'pass',
      () async {
        final controller = build(debounce: const Duration(milliseconds: 10));
        await controller.load();
        await controller.setEnabled(true);
        passes.clear();
        controller.notifyTableUpdates({'baseline_state', 'dances'});
        await Future<void>.delayed(const Duration(milliseconds: 80));
        expect(passes, hasLength(1));
      },
    );

    testOnFakeClock(
      'settings plus a bookkeeping table is a settings-only write, so the '
      'controller\'s own write is swallowed',
      () async {
        final controller = build(debounce: const Duration(milliseconds: 10));
        await controller.load();
        await controller.setEnabled(true);
        passes.clear();
        controller.expectOwnSettingsWrite();
        controller.notifyTableUpdates({'baseline_entries', 'settings'});
        await Future<void>.delayed(const Duration(milliseconds: 80));
        expect(passes, isEmpty);
      },
    );

    testOnFakeClock(
      'local changes while sync is off schedule nothing',
      () async {
        final controller = build(debounce: const Duration(milliseconds: 10));
        await controller.load();
        controller.notifyLocalChange();
        await Future<void>.delayed(const Duration(milliseconds: 60));
        expect(passes, isEmpty);
      },
    );
  });

  group('in-flight bookkeeping and change notifications', () {
    test(
      'status stays running until every overlapping trigger has finished',
      () async {
        final gate = Completer<void>();
        coordinator = SyncCoordinator(
          syncId: 'configured',
          deviceId: 'device',
          store: CompendiumSyncCoordinatorStore(repos),
          transport: NoopSyncCoordinatorTransport(),
          passOperation: ({initialStore}) async {
            passes.add(1);
            await gate.future;
            return const SyncPassResult(SyncPassStatus.completed);
          },
        );
        addTearDown(coordinator!.dispose);
        final controller = build();
        await controller.load();
        await controller.setEnabled(true);

        final first = controller.syncNow();
        await Future<void>.delayed(Duration.zero);
        final second = controller.trigger(SyncTrigger.debouncedChange);
        await Future<void>.delayed(Duration.zero);
        expect(controller.running, isTrue);

        // Release the first pass; the coalesced follow-up is still outstanding
        // for the second trigger, so the surface must not report idle yet.
        gate.complete();
        await first;
        if (passes.length < 2) {
          expect(controller.running, isTrue);
        }
        await second;
        expect(controller.running, isFalse);
      },
    );

    testOnFakeClock(
      'an edit during a pass is queued as one follow-up pass',
      () async {
        final controller = build(debounce: const Duration(milliseconds: 10));
        final gate = Completer<void>();
        coordinator = SyncCoordinator(
          syncId: 'configured',
          deviceId: 'device',
          store: CompendiumSyncCoordinatorStore(repos),
          transport: NoopSyncCoordinatorTransport(),
          passOperation: ({initialStore}) async {
            passes.add(1);
            if (passes.length == 1) await gate.future;
            return const SyncPassResult(SyncPassStatus.completed);
          },
        );
        addTearDown(coordinator!.dispose);
        await controller.load();
        await controller.setEnabled(true);

        final pass = controller.syncNow();
        await Future<void>.delayed(Duration.zero);
        controller
          ..notifyLocalChange()
          ..notifyLocalChange();
        gate.complete();
        await pass;
        await Future<void>.delayed(const Duration(milliseconds: 120));
        expect(passes, hasLength(2));
      },
    );

    testOnFakeClock(
      "a pass's own applied-kinds invalidation does not schedule a "
      'follow-up pass',
      () async {
        // Mirrors production timing exactly: the isolate boundary's
        // `onAppliedKinds` hook (wired through `main.dart` to
        // `expectSyncAppliedInvalidation`) fires, and the resulting
        // `tableUpdates()` notification reaches `notifyLocalChange` — all
        // before the pass's own `passOperation` returns, i.e. while this
        // trigger's `coordinator.trigger()` call is still unresolved.
        final controller = build(debounce: const Duration(milliseconds: 10));
        coordinator = SyncCoordinator(
          syncId: 'configured',
          deviceId: 'device',
          store: CompendiumSyncCoordinatorStore(repos),
          transport: NoopSyncCoordinatorTransport(),
          passOperation: ({initialStore}) async {
            passes.add(1);
            controller.expectSyncAppliedInvalidation();
            controller.notifyLocalChange();
            return const SyncPassResult(
              SyncPassStatus.completed,
              appliedKinds: [SyncRecordKind.dance],
            );
          },
        );
        addTearDown(coordinator!.dispose);
        await controller.load();
        await controller.setEnabled(true);

        await controller.syncNow();
        await Future<void>.delayed(const Duration(milliseconds: 120));
        expect(
          passes,
          hasLength(1),
          reason:
              'the pass reporting its own applied kinds must not queue a '
              'redundant follow-up pass',
        );
      },
    );

    testOnFakeClock(
      'a user edit during a pass whose own applied-kinds invalidation also '
      'fires still schedules exactly one follow-up pass',
      () async {
        final controller = build(debounce: const Duration(milliseconds: 10));
        coordinator = SyncCoordinator(
          syncId: 'configured',
          deviceId: 'device',
          store: CompendiumSyncCoordinatorStore(repos),
          transport: NoopSyncCoordinatorTransport(),
          passOperation: ({initialStore}) async {
            passes.add(1);
            if (passes.length == 1) {
              // The pass's own self-invalidation...
              controller.expectSyncAppliedInvalidation();
              controller.notifyLocalChange();
              // ...and an independent, genuine local edit landing in the
              // same instant. Only the latter is a reason to run again.
              controller.notifyLocalChange();
            }
            return const SyncPassResult(
              SyncPassStatus.completed,
              appliedKinds: [SyncRecordKind.dance],
            );
          },
        );
        addTearDown(coordinator!.dispose);
        await controller.load();
        await controller.setEnabled(true);

        await controller.syncNow();
        await Future<void>.delayed(const Duration(milliseconds: 120));
        expect(
          passes,
          hasLength(2),
          reason: 'the genuine edit still earns exactly one follow-up pass',
        );
      },
    );

    testOnFakeClock(
      'an applied-kinds invalidation left pending across a disable does not '
      'swallow the next genuine edit after re-enabling',
      () async {
        final controller = build(debounce: const Duration(milliseconds: 10));
        await controller.load();
        await controller.setEnabled(true);

        // The hook fires (as it would from a pass's own applied-kinds
        // invalidation)...
        controller.expectSyncAppliedInvalidation();
        // ...but sync is disabled before the resulting table invalidation
        // reaches `notifyLocalChange` (e.g. the applying pass is torn down
        // mid-apply). The early return for a disabled controller must not
        // skip consuming the counter, or it outlives this pass entirely.
        await controller.setEnabled(false);
        controller.notifyLocalChange();

        await controller.setEnabled(true);
        passes.clear();

        // A genuine edit after re-enabling must schedule a pass, not be
        // mistaken for the invalidation that was already accounted for.
        controller.notifyLocalChange();
        await Future<void>.delayed(const Duration(milliseconds: 80));
        expect(
          passes,
          hasLength(1),
          reason:
              'a stale pending-invalidation counter must not survive a '
              'disable/re-enable cycle and swallow a real edit',
        );
      },
    );

    testOnFakeClock(
      'a shareable-settings change schedules a pass, but the controller\'s '
      'own bookkeeping write does not',
      () async {
        final controller = build(debounce: const Duration(milliseconds: 10));
        await controller.load();
        await controller.setEnabled(true);

        // The enable write's own change notification arrives first, exactly as
        // it would from the real database stream, and must not schedule a pass.
        controller.notifyLocalChange(settingsOnly: true);
        await Future<void>.delayed(const Duration(milliseconds: 80));
        expect(passes, isEmpty, reason: 'the enable write is not a user edit');

        // A genuine shareable-preference change is a record and must be synced.
        controller.notifyLocalChange(settingsOnly: true);
        await Future<void>.delayed(const Duration(milliseconds: 80));
        expect(passes, hasLength(1), reason: 'a user preference is a record');

        // The pass that just ran recorded its own success; that settings
        // write's own notification is not a user edit and must not start
        // another pass.
        passes.clear();
        await controller.syncNow();
        passes.clear();
        controller.notifyLocalChange(settingsOnly: true);
        await Future<void>.delayed(const Duration(milliseconds: 80));
        expect(passes, isEmpty);
      },
    );

    testOnFakeClock(
      'the self-write expectation from a disable cannot leak into the next '
      'enabled session',
      () async {
        final controller = build(debounce: const Duration(milliseconds: 10));
        await controller.load();

        // Enable and consume its own bookkeeping write, exactly as the real
        // settings stream would deliver it.
        await controller.setEnabled(true);
        controller.notifyLocalChange(settingsOnly: true);
        await Future<void>.delayed(const Duration(milliseconds: 80));
        passes.clear();

        // Disabling also expects a self write, but `notifyLocalChange` bails
        // out before it ever inspects the counter once `enabled` is false —
        // exactly as it does in production — so nothing here consumes it.
        await controller.setEnabled(false);

        // Re-enable and consume this session's own bookkeeping write too.
        await controller.setEnabled(true);
        controller.notifyLocalChange(settingsOnly: true);
        await Future<void>.delayed(const Duration(milliseconds: 80));
        passes.clear();

        // A genuine user settings-only edit after re-enabling must still
        // schedule a pass. On the leaking code the disable's uncollected
        // expectation is still outstanding and swallows this call instead.
        controller.notifyLocalChange(settingsOnly: true);
        await Future<void>.delayed(const Duration(milliseconds: 80));
        expect(
          passes,
          hasLength(1),
          reason: 'a real preference edit after re-enabling is a record',
        );
      },
    );
  });

  group('peer summaries (the Other devices list)', () {
    test('a completed survey replaces them, a pass that surveyed nothing '
        'keeps them, and detach forgets them', () async {
      final results = <SyncPassResult>[];
      final summary = SyncPeerSummary(
        peerId: 'peer_a',
        writtenAt: DateTime.utc(2026, 9, 19),
        waitingCount: 3,
      );
      coordinator = SyncCoordinator(
        syncId: 'configured',
        deviceId: 'device',
        store: CompendiumSyncCoordinatorStore(repos),
        transport: NoopSyncCoordinatorTransport(),
        passOperation: ({initialStore}) async => results.removeAt(0),
      );
      addTearDown(() => coordinator?.dispose());
      await repos.settings.set(kSyncIdKey, 'correct horse battery staple');
      await repos.settings.set(kSyncEndpointKey, 'https://sync.example.test/');
      final controller = build();
      await controller.load();
      await controller.setEnabled(true);

      results.add(SyncPassResult(SyncPassStatus.completed, peers: [summary]));
      await controller.syncNow();
      expect(controller.peerSummaries, {'peer_a': summary});

      results.add(
        const SyncPassResult(
          SyncPassStatus.failed,
          failure: SyncFailure(SyncFailureCause.unreachable),
        ),
      );
      await controller.syncNow();
      expect(controller.peerSummaries, {
        'peer_a': summary,
      }, reason: 'a pass that read no manifest says nothing about the peers');

      results.add(const SyncPassResult(SyncPassStatus.completed, peers: []));
      await controller.syncNow();
      expect(
        controller.peerSummaries,
        isEmpty,
        reason: 'an empty survey is a finding: no other device was seen',
      );

      results.add(SyncPassResult(SyncPassStatus.completed, peers: [summary]));
      await controller.syncNow();
      await controller.detach();
      expect(controller.peerSummaries, isEmpty);
    });
  });

  group('§6.14 item 4 expiry warning', () {
    test('warns once the last success is 21 days old, not before', () async {
      final controller = build();
      await controller.load();
      await controller.setEnabled(true);
      await repos.settings.set(kSyncIdKey, 'configured');
      await controller.syncNow();
      await controller.load();
      expect(controller.expiryApproaching, isFalse);

      clock = clock.add(const Duration(days: 20, hours: 23));
      expect(controller.expiryApproaching, isFalse);
      clock = clock.add(const Duration(hours: 1));
      expect(controller.expiryApproaching, isTrue);
    });

    test('never warns before a first success', () async {
      final controller = build();
      await controller.load();
      await controller.setEnabled(true);
      clock = clock.add(const Duration(days: 90));
      expect(controller.expiryApproaching, isFalse);
    });
  });

  group('pass report notices (spec §2 "report")', () {
    /// A coordinator whose pass returns [result] each time, so a test can
    /// walk a sequence of pass outcomes through the real controller.
    SyncCoordinator reporting(SyncPassResult Function() result) =>
        SyncCoordinator(
          syncId: 'configured',
          deviceId: 'device',
          store: CompendiumSyncCoordinatorStore(repos),
          transport: NoopSyncCoordinatorTransport(),
          passOperation: ({initialStore}) async => result(),
        );

    const tie = SyncReport(
      code: SyncReportCode.equalUpdatedAt,
      kind: SyncRecordKind.dance,
      recordId: 'dance-1',
      message: 'Different record bodies have the same updatedAt.',
    );

    Future<SyncController> paired() async {
      await repos.settings.set(kSyncIdKey, 'configured');
      final controller = build();
      await controller.load();
      await controller.setEnabled(true);
      return controller;
    }

    test('reports raised by a pass are kept as notices', () async {
      var result = const SyncPassResult(
        SyncPassStatus.completed,
        reports: [tie],
      );
      coordinator = reporting(() => result);
      final controller = await paired();
      await controller.syncNow();

      expect(controller.notices.map((r) => r.code), [
        SyncReportCode.equalUpdatedAt,
      ]);
    });

    test('duplicate reports are coalesced by their coalescing key', () async {
      // `SyncReportSink` coalesces within one sink, but a fresh attach that
      // continues into a steady pass concatenates two sinks' output verbatim
      // (sync_coordinator.dart, the continuation result), so the same
      // condition can arrive twice in one result.
      var result = const SyncPassResult(
        SyncPassStatus.completed,
        reports: [tie, tie],
      );
      coordinator = reporting(() => result);
      final controller = await paired();
      await controller.syncNow();

      expect(controller.notices.length, 1);
    });

    test('a completed pass that raises nothing clears the notices', () async {
      var result = const SyncPassResult(
        SyncPassStatus.completed,
        reports: [tie],
      );
      coordinator = reporting(() => result);
      final controller = await paired();
      await controller.syncNow();
      expect(controller.notices, isNotEmpty);

      result = const SyncPassResult(SyncPassStatus.completed);
      await controller.syncNow();

      expect(controller.notices, isEmpty);
    });

    // A pass that stops part-way still returns whatever it had accumulated —
    // the coordinator's blob-publication and manifest-publication failures
    // all carry `reports: reports.reports`. Replacing the set from one of
    // those would retract a divergence the pass never re-examined, which is
    // the same silence this surface exists to end.
    test('a pass that did not complete adds its own reports without '
        'retracting the ones it never re-checked', () async {
      var result = const SyncPassResult(
        SyncPassStatus.completed,
        reports: [tie],
      );
      coordinator = reporting(() => result);
      final controller = await paired();
      await controller.syncNow();

      result = const SyncPassResult(
        SyncPassStatus.failed,
        reports: [
          SyncReport(
            code: SyncReportCode.unresolvedBlob,
            kind: SyncRecordKind.dance,
            recordId: 'dance-2',
            peerId: 'peer-1',
            message: 'Blob returned 500.',
          ),
        ],
      );
      await controller.syncNow();

      expect(controller.notices.map((r) => r.code).toSet(), {
        SyncReportCode.equalUpdatedAt,
        SyncReportCode.unresolvedBlob,
      });
    });

    // The engine reports a rejected peer record once per session: its wire
    // hash enters `SyncPeerManifestCache.rejectedHashes` and later passes skip
    // it. `sync_coordinator_test.dart` pins exactly that — the same
    // still-present record reports on the first pass and not the second — so
    // a later silent completed pass is not evidence the record is gone.
    test('a completed pass that raises nothing keeps a notice the engine only '
        'reports once per session, while clearing the rest', () async {
      const peerQuarantine = SyncReport(
        code: SyncReportCode.quarantinedRecord,
        kind: SyncRecordKind.dance,
        recordId: 'dance-3',
        peerId: 'peer-1',
        message: 'Inbound record timestamp exceeded the local clock window.',
      );
      var result = const SyncPassResult(
        SyncPassStatus.completed,
        reports: [tie, peerQuarantine],
      );
      coordinator = reporting(() => result);
      final controller = await paired();
      await controller.syncNow();

      result = const SyncPassResult(SyncPassStatus.completed);
      await controller.syncNow();

      expect(
        controller.notices.map((r) => r.code),
        [SyncReportCode.quarantinedRecord],
        reason:
            'the tie was re-examined and is gone; the rejected peer '
            'record was never re-reported, so silence proves nothing',
      );
    });

    // The local quarantine sweep shares the code but not the suppression: it
    // has no peer id and is recomputed every pass, so silence about it is
    // real evidence and its notice must clear.
    test(
      'a locally quarantined record clears like any other condition',
      () async {
        var result = const SyncPassResult(
          SyncPassStatus.completed,
          reports: [
            SyncReport(
              code: SyncReportCode.quarantinedRecord,
              kind: SyncRecordKind.dance,
              recordId: 'dance-4',
              message: 'Record remained quarantined after peer-only repair.',
            ),
          ],
        );
        coordinator = reporting(() => result);
        final controller = await paired();
        await controller.syncNow();
        expect(controller.notices, isNotEmpty);

        result = const SyncPassResult(SyncPassStatus.completed);
        await controller.syncNow();

        expect(controller.notices, isEmpty);
      },
    );

    test('a pass that did not complete leaves the notices standing', () async {
      var result = const SyncPassResult(
        SyncPassStatus.completed,
        reports: [tie],
      );
      coordinator = reporting(() => result);
      final controller = await paired();
      await controller.syncNow();

      result = const SyncPassResult(SyncPassStatus.failed);
      await controller.syncNow();

      expect(controller.notices.map((r) => r.code), [
        SyncReportCode.equalUpdatedAt,
      ]);
    });

    test(
      'detaching forgets the notices with the rest of the store state',
      () async {
        var result = const SyncPassResult(
          SyncPassStatus.completed,
          reports: [tie],
        );
        coordinator = reporting(() => result);
        final controller = await paired();
        await controller.syncNow();
        expect(controller.notices, isNotEmpty);

        await controller.detach();

        expect(controller.notices, isEmpty);
      },
    );
  });

  group('connectivity classification', () {
    test('maps platform results', () {
      expect(
        classifyConnectivity([ConnectivityResult.wifi]),
        SyncNetworkKind.unmetered,
      );
      expect(
        classifyConnectivity([ConnectivityResult.mobile]),
        SyncNetworkKind.metered,
      );
      expect(
        classifyConnectivity([
          ConnectivityResult.mobile,
          ConnectivityResult.wifi,
        ]),
        SyncNetworkKind.unmetered,
      );
      expect(
        classifyConnectivity([
          ConnectivityResult.mobile,
          ConnectivityResult.vpn,
        ]),
        SyncNetworkKind.metered,
        reason: 'a VPN overlay must not hide a cellular link',
      );
      expect(
        classifyConnectivity([ConnectivityResult.vpn]),
        SyncNetworkKind.unknown,
      );
      expect(
        classifyConnectivity([ConnectivityResult.none]),
        SyncNetworkKind.offline,
      );
      expect(classifyConnectivity([]), SyncNetworkKind.unknown);
      expect(
        classifyConnectivity([ConnectivityResult.other]),
        SyncNetworkKind.unknown,
      );
    });

    test('a platform check that answers is still classified', () async {
      final classifier = ConnectivityPlusNetworkClassifier(
        check: () async => [ConnectivityResult.mobile],
      );
      expect(await classifier.current(), SyncNetworkKind.metered);
    });

    // A Linux system with no system D-Bus: with `dbus` 0.8.0 the platform
    // call never completed, so every sync attempt waited on it forever. (0.8.1
    // fails it instead; this guards any call that hangs.)
    test('a platform check that never answers degrades to unknown', () async {
      final classifier = ConnectivityPlusNetworkClassifier(
        check: () => Completer<List<ConnectivityResult>>().future,
        timeout: Duration.zero,
      );
      expect(await classifier.current(), SyncNetworkKind.unknown);
    });

    // Without a system D-Bus, `dbus` also reports the failed connection on a
    // signal stream `nm` listens to without an error handler, so the
    // platform call raises it as an uncaught error besides whatever its
    // future does. In the app that reached the crash log once per attempt.
    //
    // The failing check gets a timeout no test would wait out, so it passes
    // only if the failure itself reaches the classifier.
    for (final (name, answer, timeout)
        in <(String, SyncConnectivityCheck, Duration)>[
          (
            'never answers',
            () => Completer<List<ConnectivityResult>>().future,
            Duration.zero,
          ),
          (
            'fails',
            () => Future.error(const SocketException('Connection failed')),
            const Duration(days: 1),
          ),
        ]) {
      test('an uncaught error from a platform check that $name stays in the '
          'classifier', () async {
        final classifier = ConnectivityPlusNetworkClassifier(
          check: () {
            StreamController<void>()
              ..stream.listen((_) {})
              ..addError(const SocketException('Connection failed'));
            return answer();
          },
          timeout: timeout,
        );
        final escaped = <Object>[];
        final kind = Completer<SyncNetworkKind>();
        runZonedGuarded(
          () => classifier.current().then(kind.complete),
          (error, _) => escaped.add(error),
        );
        expect(await kind.future, SyncNetworkKind.unknown);
        await pumpEventQueue();
        expect(escaped, isEmpty);
      });
    }

    // A check that times out lets the pass through even with *Sync only on
    // Wi-Fi* on, so it leaves a record. A check that fails as it does on Linux
    // without a system D-Bus -- its future and a stray uncaught error both --
    // fails on every attempt there, so it leaves none.
    test('a check that times out is logged, by type only', () async {
      final sink = _RecordingCrashSink();
      installCaughtErrorLog(sink);
      addTearDown(resetCaughtErrorLogForTesting);

      await ConnectivityPlusNetworkClassifier(
        check: () {
          StreamController<void>()
            ..stream.listen((_) {})
            ..addError(const SocketException('Connection failed'));
          return Future.error(const SocketException('Connection failed'));
        },
        timeout: const Duration(days: 1),
      ).current();
      await pumpEventQueue();
      expect(sink.records, isEmpty);

      await ConnectivityPlusNetworkClassifier(
        check: () => Completer<List<ConnectivityResult>>().future,
        timeout: Duration.zero,
      ).current();
      expect(sink.records, hasLength(1));
      expect(sink.records.single.source, 'sync_network.current');
      expect(sink.records.single.error, isNot(isA<TimeoutException>()));
      expect(
        '${sink.records.single.error}',
        contains('original type was TimeoutException'),
      );
    });
  });

  group('pairing (spec §6.2, §6.14 items 1, 2, 5)', () {
    test('probeFor builds a live probe for the endpoint it is given', () {
      final controller = build();
      final probe = controller.probeFor(
        'alpha-bravo-charlie-delta',
        Uri.parse(kDefaultSyncEndpoint),
      );
      addTearDown(() => probe.close?.call());
      expect(probe.close, isNotNull);
    });

    test('tryParseSyncEndpoint enforces the spec §8 entry validation', () {
      expect(
        tryParseSyncEndpoint(' https://sync.example.test/ '),
        Uri.parse('https://sync.example.test/'),
      );
      expect(tryParseSyncEndpoint('http://127.0.0.1:33333'), isNotNull);
      for (final rejected in [
        '',
        'sync.example.test',
        'http://sync.example.test/',
        'https://user@sync.example.test/',
        'https://sync.example.test/?q=1',
        'https://sync.example.test/#f',
      ]) {
        expect(tryParseSyncEndpoint(rejected), isNull, reason: rejected);
      }
    });

    test('isDefaultSyncEndpoint compares by origin', () {
      expect(isDefaultSyncEndpoint(Uri.parse(kDefaultSyncEndpoint)), isTrue);
      expect(
        isDefaultSyncEndpoint(
          Uri.parse('https://athenaeum.callerscompendium.com'),
        ),
        isTrue,
      );
      expect(
        isDefaultSyncEndpoint(Uri.parse('https://sync.example.test/')),
        isFalse,
      );
    });

    test('probeFor uses the injected factory over the real client', () {
      final probe = SyncPairingProbe(
        getStore: ({required previouslyUsed}) async =>
            throw UnimplementedError(),
        createStore: () async => throw UnimplementedError(),
      );
      final controller = SyncController(
        settings: repos.settings,
        syncLocal: repos.syncLocal,
        coordinator: () => coordinator,
        reconfigure: ({bool startPass = true}) async {},
        pairingProbeFactory: (syncId, endpoint) => probe,
        classifier: network,
      );
      addTearDown(controller.dispose);
      expect(
        identical(
          controller.probeFor(
            'correct horse battery staple',
            Uri.parse('https://sync.example.test/'),
          ),
          probe,
        ),
        isTrue,
      );
    });

    test('completePairing persists the ID and endpoint, marks paired, and '
        'asks for reconfiguration exactly once', () async {
      var reconfigured = 0;
      final controller = SyncController(
        settings: repos.settings,
        syncLocal: repos.syncLocal,
        coordinator: () => coordinator,
        reconfigure: ({bool startPass = true}) async => reconfigured++,
        classifier: network,
      );
      addTearDown(controller.dispose);
      await controller.load();
      expect(controller.paired, isFalse);

      await controller.completePairing(
        'correct horse battery staple',
        Uri.parse('https://sync.example.test/'),
      );

      expect(controller.paired, isTrue);
      expect(controller.endpoint, Uri.parse('https://sync.example.test/'));
      expect(
        await repos.settings.get(kSyncIdKey),
        'correct horse battery staple',
      );
      expect(
        await repos.settings.get(kSyncEndpointKey),
        'https://sync.example.test/',
      );
      expect(reconfigured, 1);
    });

    test('completePairing never carries a device ID over from an earlier '
        'attachment', () async {
      // An install that detached on a version which kept its device ID still
      // holds that ID while unpaired; the next pairing must not publish as it.
      await repos.settings.set(kSyncDeviceIdKey, 'stale_device');
      Object? idAtReconfigure = 'not observed';
      final controller = SyncController(
        settings: repos.settings,
        syncLocal: repos.syncLocal,
        coordinator: () => coordinator,
        reconfigure: ({bool startPass = true}) async {
          idAtReconfigure = await repos.settings.get(kSyncDeviceIdKey);
        },
        classifier: network,
      );
      addTearDown(controller.dispose);
      await controller.load();
      expect(controller.paired, isFalse);

      await controller.completePairing(
        'correct horse battery staple',
        Uri.parse('https://sync.example.test/'),
      );

      expect(
        idAtReconfigure,
        isNull,
        reason:
            'the coordinator factory mints only when no ID is stored, so a '
            'stale ID present at reconfigure would be reused',
      );
      final rows = await repos.db
          .customSelect(
            'SELECT 1 FROM settings WHERE key = ?',
            variables: [Variable.withString(kSyncDeviceIdKey)],
          )
          .get();
      expect(rows, isEmpty, reason: 'a tombstone would keep the old ID');
    });

    testOnFakeClock(
      'pairing a device that holds no device ID leaves no self-write '
      'expectation armed to swallow the next edit',
      () async {
        // Wired as `main.dart` wires production: table updates on the settings
        // table alone are reported as settings-only changes. Without the
        // wiring, no expectation is ever consumed and a leaked one is
        // invisible.
        final controller = SyncController(
          settings: repos.settings,
          syncLocal: repos.syncLocal,
          coordinator: () => coordinator,
          reconfigure: ({bool startPass = true}) async {},
          classifier: network,
          debounce: const Duration(milliseconds: 1),
        );
        addTearDown(controller.dispose);
        final subscription = repos.db.tableUpdates().listen((updates) {
          final tables = {for (final u in updates) u.table};
          controller.notifyLocalChange(
            settingsOnly: tables.length == 1 && tables.contains('settings'),
          );
        });
        addTearDown(subscription.cancel);
        await controller.setEnabled(true);
        await controller.completePairing(
          'correct horse battery staple',
          Uri.parse('https://sync.example.test/'),
        );
        await pumpEventQueue();
        await Future<void>.delayed(const Duration(milliseconds: 20));
        final before = passes.length;

        await repos.settings.set('confirm_before_delete', true);
        await pumpEventQueue();
        await Future<void>.delayed(const Duration(milliseconds: 20));

        expect(
          passes.length,
          before + 1,
          reason: 'a genuine preference change must schedule a pass',
        );
      },
    );

    testOnFakeClock(
      'pairing runs exactly one pass, although the coordinator mints a '
      'device ID as it is built',
      () async {
        // Production wiring: table updates on `settings` alone reach the
        // controller as settings-only changes, and reconfigure resolves the
        // device ID the way `ConfiguredSyncCoordinatorFactory` does, with the
        // factory's mint hook pointed at the controller.
        late SyncController controller;
        controller = SyncController(
          settings: repos.settings,
          syncLocal: repos.syncLocal,
          coordinator: () => coordinator,
          reconfigure: ({bool startPass = true}) async {
            if (await repos.settings.get(kSyncIdKey) == null) return;
            await resolveSyncDeviceId(
              repos.settings,
              beforeMint: controller.expectOwnSettingsWrite,
            );
          },
          classifier: network,
          debounce: const Duration(milliseconds: 1),
        );
        addTearDown(controller.dispose);
        final subscription = repos.db.tableUpdates().listen((updates) {
          final tables = {for (final u in updates) u.table};
          controller.notifyLocalChange(
            settingsOnly: tables.length == 1 && tables.contains('settings'),
          );
        });
        addTearDown(subscription.cancel);
        await controller.setEnabled(true);
        await pumpEventQueue();
        final before = passes.length;

        await controller.completePairing(
          'correct horse battery staple',
          Uri.parse('https://sync.example.test/'),
        );
        await pumpEventQueue();
        await Future<void>.delayed(const Duration(milliseconds: 20));

        expect(await repos.settings.get(kSyncDeviceIdKey), isNotNull);
        expect(
          passes.length - before,
          1,
          reason:
              'the minted ID is bookkeeping; treating it as an edit schedules '
              'a second, debounced pass after every attach',
        );
      },
    );

    test('completePairing awaits the fresh-attach pass so lastResult carries '
        'the real W8 duplicate count', () async {
      coordinator = SyncCoordinator(
        syncId: 'configured',
        deviceId: 'device',
        store: CompendiumSyncCoordinatorStore(repos),
        transport: NoopSyncCoordinatorTransport(),
        passOperation: ({initialStore}) async =>
            const SyncPassResult(SyncPassStatus.completed, duplicateCount: 5),
      );
      addTearDown(() => coordinator?.dispose());
      final controller = build();
      await controller.load();
      await controller.setEnabled(true);

      await controller.completePairing(
        'correct horse battery staple',
        Uri.parse(kDefaultSyncEndpoint),
      );

      expect(
        controller.lastResult?.duplicateCount,
        5,
        reason:
            'reconfigure alone only awaits coordinator construction, not '
            'the app-start pass it schedules unawaited',
      );
      expect(
        controller.mergedDuplicates,
        5,
        reason: 'the count is latched so it outlives the pass that found it',
      );
    });

    // Issue #1350. The pairing surface cannot infer this: a suppressed pass
    // and a completed one both leave `completePairing` returning normally,
    // and `lastResult` after a suppressed one belongs to some other pass.
    test('completePairing returns what the §6.12 gate did with the first '
        'pass, rather than discarding it', () async {
      coordinator = SyncCoordinator(
        syncId: 'configured',
        deviceId: 'device',
        store: CompendiumSyncCoordinatorStore(repos),
        transport: NoopSyncCoordinatorTransport(),
        passOperation: ({initialStore}) async =>
            const SyncPassResult(SyncPassStatus.completed),
      );
      addTearDown(() => coordinator?.dispose());
      final controller = build();
      await controller.load();
      await controller.setEnabled(true);

      network.kind = SyncNetworkKind.unmetered;
      expect(
        await controller.completePairing(
          'correct horse battery staple',
          Uri.parse(kDefaultSyncEndpoint),
        ),
        SyncGateOutcome.ran,
      );

      network.kind = SyncNetworkKind.metered;
      expect(
        await controller.completePairing(
          'correct horse battery staple',
          Uri.parse(kDefaultSyncEndpoint),
        ),
        SyncGateOutcome.suppressedMetered,
        reason: 'wifiOnly defaults to on, so a metered first pass is deferred',
      );

      network.kind = SyncNetworkKind.offline;
      expect(
        await controller.completePairing(
          'correct horse battery staple',
          Uri.parse(kDefaultSyncEndpoint),
        ),
        SyncGateOutcome.suppressedOffline,
      );
    });

    // The Connect Device Sync screen spun forever after Continue on a Linux
    // system without a system D-Bus: the gate waited on a platform check that
    // never answered, whatever *Sync only on Wi-Fi* was set to.
    test('completePairing is not held by a connectivity check that never '
        'answers', () async {
      coordinator = SyncCoordinator(
        syncId: 'configured',
        deviceId: 'device',
        store: CompendiumSyncCoordinatorStore(repos),
        transport: NoopSyncCoordinatorTransport(),
        passOperation: ({initialStore}) async =>
            const SyncPassResult(SyncPassStatus.completed),
      );
      addTearDown(() => coordinator?.dispose());
      final controller = SyncController(
        settings: repos.settings,
        syncLocal: repos.syncLocal,
        coordinator: () => coordinator,
        reconfigure: ({bool startPass = true}) async {},
        classifier: ConnectivityPlusNetworkClassifier(
          check: () => Completer<List<ConnectivityResult>>().future,
          timeout: Duration.zero,
        ),
        now: () => clock,
      );
      addTearDown(controller.dispose);
      await controller.load();
      await controller.setEnabled(true);

      expect(
        await controller.completePairing(
          'correct horse battery staple',
          Uri.parse(kDefaultSyncEndpoint),
        ),
        SyncGateOutcome.ran,
        reason:
            'an unclassified connection does not suppress sync, even with '
            'Sync only on Wi-Fi on (its default)',
      );
    });

    // Production's reconfigure does not merely rebuild the coordinator: it
    // installs it and immediately fires an app-start pass it does not await
    // (`main.dart`, `unawaited(_runSyncStart())`). Every other test here uses
    // a no-op reconfigure, so none of them reproduced that — and the
    // coordinator *queues* a trigger arriving while a pass is in flight rather
    // than joining it, so pairing ran two full passes back to back and
    // returned the second one's outcome for the dialog to describe the first
    // one with.
    test('completePairing runs exactly one pass even though the app starts '
        'one of its own on every reconfiguration', () async {
      final startPasses = <int>[];
      coordinator = _coordinator(repos, startPasses);
      addTearDown(() => coordinator?.dispose());
      late final SyncController controller;
      controller = SyncController(
        settings: repos.settings,
        syncLocal: repos.syncLocal,
        coordinator: () => coordinator,
        // Exactly what main.dart does, including not awaiting it.
        reconfigure: ({bool startPass = true}) async {
          if (startPass) unawaited(controller.onAppStart());
        },
        classifier: network,
        now: () => clock,
      );
      addTearDown(controller.dispose);
      await controller.load();
      await controller.setEnabled(true);
      startPasses.clear();

      final outcome = await controller.completePairing(
        'correct horse battery staple',
        Uri.parse(kDefaultSyncEndpoint),
      );
      // Let anything the reconfiguration started settle, so a second pass
      // cannot hide behind the await above.
      await pumpEventQueue();

      expect(outcome, SyncGateOutcome.ran);
      expect(
        startPasses.length,
        1,
        reason:
            'the automatic app-start pass must be suppressed for pairing, so '
            'the outcome returned belongs to the pass the dialog describes',
      );
    });

    // The count belongs to a store, not to the device: reporting the previous
    // store's merges as this attach's would be a number about records that
    // are no longer there.
    test('completePairing clears a merged-duplicates count left over from a '
        'previous attach', () async {
      var merges = 6;
      coordinator = SyncCoordinator(
        syncId: 'configured',
        deviceId: 'device',
        store: CompendiumSyncCoordinatorStore(repos),
        transport: NoopSyncCoordinatorTransport(),
        passOperation: ({initialStore}) async =>
            SyncPassResult(SyncPassStatus.completed, duplicateCount: merges),
      );
      addTearDown(() => coordinator?.dispose());
      final controller = build();
      await controller.load();
      await controller.setEnabled(true);
      await controller.completePairing(
        'correct horse battery staple',
        Uri.parse(kDefaultSyncEndpoint),
      );
      expect(controller.mergedDuplicates, 6);

      // The second attach merges nothing, which an ordinary pass also reports,
      // so only the reset can tell them apart.
      merges = 0;
      await controller.completePairing(
        'alpha bravo charlie delta',
        Uri.parse(kDefaultSyncEndpoint),
      );

      expect(controller.mergedDuplicates, 0);
    });

    test('a steady-state pass reporting zero cannot clear the count an '
        'earlier fresh attach set', () async {
      var merges = 4;
      coordinator = SyncCoordinator(
        syncId: 'configured',
        deviceId: 'device',
        store: CompendiumSyncCoordinatorStore(repos),
        transport: NoopSyncCoordinatorTransport(),
        passOperation: ({initialStore}) async =>
            SyncPassResult(SyncPassStatus.completed, duplicateCount: merges),
      );
      addTearDown(() => coordinator?.dispose());
      final controller = build();
      await controller.load();
      await controller.setEnabled(true);
      await controller.completePairing(
        'correct horse battery staple',
        Uri.parse(kDefaultSyncEndpoint),
      );
      expect(controller.mergedDuplicates, 4);

      merges = 0;
      await controller.syncNow();

      expect(controller.mergedDuplicates, 4);
    });
  });

  group('detach (spec glossary, §6.2 step 3)', () {
    /// The store the detach clean-up talks to. By default this device's own
    /// manifest is not on it, so the clean-up stops after two reads.
    late _Admin admin;

    setUp(() => admin = _Admin());

    Future<SyncController> paired({
      Future<void> Function(Future<void> Function() operation)? runExclusive,
      Future<void> Function({bool startPass})? reconfigure,
      Duration detachCleanupDeadline = kSyncDetachCleanupDeadline,
    }) async {
      await repos.settings.set(kSyncEnabledKey, true);
      await repos.settings.set(kSyncIdKey, 'correct horse battery staple');
      await repos.settings.set(kSyncEndpointKey, 'https://sync.example.test/');
      await repos.settings.set(kSyncDeviceIdKey, 'device_1');
      await repos.settings.set(kSyncLastUsedFingerprintKey, ['verifier']);
      await repos.settings.set(kSyncLastSuccessAtKey, '2026-09-20T12:00:00Z');
      await repos.syncLocal.replaceBaseline(epoch: 'epoch-1');
      final controller = SyncController(
        settings: repos.settings,
        syncLocal: repos.syncLocal,
        coordinator: () => coordinator,
        reconfigure: reconfigure ?? ({bool startPass = true}) async {},
        runExclusive: runExclusive ?? (operation) => operation(),
        deviceAdminFactory: (syncId, endpoint, {requestTimeout}) =>
            admin.adminWith(requestTimeout: requestTimeout),
        classifier: network,
        now: () => clock,
        detachCleanupDeadline: detachCleanupDeadline,
      );
      addTearDown(controller.dispose);
      await controller.load();
      expect(controller.paired, isTrue);
      return controller;
    }

    Future<bool> hasRow(String key) async {
      final rows = await repos.db
          .customSelect(
            'SELECT 1 FROM settings WHERE key = ?',
            variables: [Variable.withString(key)],
          )
          .get();
      return rows.isNotEmpty;
    }

    test('erases the sync ID and store-scoped state inside the writer '
        'boundary, and leaves everything the spec keeps', () async {
      var exclusiveRuns = 0;
      late SyncController controller;
      controller = await paired(
        runExclusive: (operation) async {
          exclusiveRuns++;
          expect(
            controller.paired,
            isTrue,
            reason:
                'reporting unpaired here would offer Connect, and a pairing '
                'completing in this window loses the ID it just wrote',
          );
          await operation();
        },
      );

      await controller.detach();

      expect(exclusiveRuns, 1);
      expect(controller.paired, isFalse);
      expect(controller.endpoint, isNull);
      expect(controller.lastSuccessAt, isNull);
      expect(
        await hasRow(kSyncIdKey),
        isFalse,
        reason: 'a tombstone would keep the credential on disk',
      );
      expect(await hasRow(kSyncLastSuccessAtKey), isFalse);
      expect(await hasRow(kSyncEndpointKey), isFalse);
      expect(await repos.syncLocal.getBaselineState(), isNull);

      expect(
        await hasRow(kSyncDeviceIdKey),
        isFalse,
        reason:
            'a device ID kept across detach links this attachment to the '
            'next one, in whatever store or server that is',
      );

      expect(controller.enabled, isTrue, reason: 'detach is not disable');
      expect(await repos.settings.get(kSyncEnabledKey), isTrue);
      expect(await repos.settings.get(kSyncLastUsedFingerprintKey), [
        'verifier',
      ]);
    });

    test('pairing again after a detach publishes under a new device '
        'ID', () async {
      // Reconfigure resolves the ID exactly as the production factory does,
      // so this exercises the clear and the mint together rather than each
      // against a stubbed other half.
      String? resolved;
      final controller = await paired(
        reconfigure: ({bool startPass = true}) async {
          if (await repos.settings.get(kSyncIdKey) == null) return;
          resolved = await resolveSyncDeviceId(repos.settings);
        },
      );

      await controller.detach();
      await controller.completePairing(
        'correct horse battery staple',
        Uri.parse('https://sync.example.test/'),
      );

      expect(resolved, isNotNull);
      expect(
        resolved,
        isNot('device_1'),
        reason: 're-attaching, even to the same store, is a new attachment',
      );
    });

    test(
      'a detach the writer refuses leaves the device fully attached',
      () async {
        final controller = await paired(
          runExclusive: (operation) async =>
              throw StateError('writer refused during shutdown'),
        );

        await expectLater(controller.detach(), throwsStateError);

        expect(controller.paired, isTrue);
        expect(
          await repos.settings.get(kSyncIdKey),
          'correct horse battery staple',
        );
        expect(
          await repos.settings.get(kSyncEndpointKey),
          'https://sync.example.test/',
        );
        expect(await repos.syncLocal.getBaselineState(), isNotNull);
        expect(await repos.settings.get(kSyncDeviceIdKey), 'device_1');
      },
    );

    test('a pass finishing after the clear does not restore its '
        'last-success time', () async {
      final gate = Completer<void>();
      coordinator = SyncCoordinator(
        syncId: 'configured',
        deviceId: 'device',
        store: CompendiumSyncCoordinatorStore(repos),
        transport: NoopSyncCoordinatorTransport(),
        passOperation: ({initialStore}) async {
          await gate.future;
          return const SyncPassResult(SyncPassStatus.completed);
        },
      );
      addTearDown(() => coordinator?.dispose());
      late SyncController controller;
      controller = await paired(
        runExclusive: (operation) async {
          final pass = controller.trigger(SyncTrigger.manual);
          await operation();
          gate.complete();
          expect(await pass, SyncGateOutcome.ran);
        },
      );

      await controller.detach();

      expect(controller.lastSuccessAt, isNull);
      expect(await repos.settings.get(kSyncLastSuccessAtKey), isNull);
    });
  });

  group('detach clean-up: removing this device\'s own manifest', () {
    late _Admin admin;

    /// This device's manifest, or a peer's, in the store's epoch.
    SyncManifest manifest(
      String deviceId,
      Map<String, String> settings, {
      String epoch = 'epoch-1',
      DateTime? writtenAt,
    }) => SyncManifest(
      deviceId: deviceId,
      epoch: epoch,
      // Peers publish after this device by default, as live devices that
      // synced since would; a test that is about the timing says so.
      writtenAt:
          writtenAt ??
          (deviceId == 'device_1'
              ? DateTime.utc(2026, 9, 20, 12)
              : DateTime.utc(2026, 9, 20, 12, 5)),
      records: {SyncRecordKind.setting: settings},
    );

    String hash(String character) => List.filled(64, character).join();

    Future<SyncController> paired({
      Duration detachCleanupDeadline = kSyncDetachCleanupDeadline,
    }) async {
      await repos.settings.set(kSyncEnabledKey, true);
      await repos.settings.set(kSyncIdKey, 'correct horse battery staple');
      await repos.settings.set(kSyncEndpointKey, 'https://sync.example.test/');
      await repos.settings.set(kSyncDeviceIdKey, 'device_1');
      final controller = SyncController(
        settings: repos.settings,
        syncLocal: repos.syncLocal,
        coordinator: () => coordinator,
        reconfigure: ({bool startPass = true}) async {},
        deviceAdminFactory: (syncId, endpoint, {requestTimeout}) {
          expect(
            syncId,
            'correct horse battery staple',
            reason: 'the clean-up must address the store being left',
          );
          return admin.adminWith(requestTimeout: requestTimeout);
        },
        classifier: network,
        now: () => clock,
        detachCleanupDeadline: detachCleanupDeadline,
      );
      addTearDown(controller.dispose);
      await controller.load();
      return controller;
    }

    /// Every entry of `device_1`'s manifest is carried by some peer, with the
    /// identical hash — `a` by one peer and `b` by the other.
    _Admin reflected({Completer<void>? storeGate}) => _Admin(
      storeGate: storeGate,
      manifests: {
        'device_1': manifest('device_1', {'a': hash('1'), 'b': hash('2')}),
        'peer_a': manifest('peer_a', {'a': hash('1')}),
        'peer_b': manifest('peer_b', {'b': hash('2'), 'c': hash('3')}),
      },
    );

    test('removes it when every entry is carried by a peer, with short '
        'timeouts', () async {
      admin = reflected();
      final controller = await paired();

      await controller.detach();

      expect(
        await controller.detachCleanup,
        SyncDetachCleanupOutcome.deleteSent,
      );
      expect(admin.requests, [
        'GET store',
        'GET manifests/device_1',
        'GET manifests/peer_a',
        'GET manifests/peer_b',
        'DELETE manifests/device_1',
      ]);
      expect(admin.requestTimeouts, [kSyncDetachCleanupRequestTimeout]);
      expect(admin.closes, 1, reason: 'the clean-up owns its client');
    });

    test('removes a manifest from before an upgrade, though no peer carries '
        'the settings this build withdrew from sync', () async {
      // Written by the older build, so it still lists Reduce motion. Upgraded
      // peers never list it (spec §6.7, amended 2026-10-29).
      admin = _Admin(
        devices: const ['device_1', 'peer_a'],
        manifests: {
          'device_1': manifest('device_1', {
            'a': hash('1'),
            'reduce_motion': hash('2'),
          }),
          'peer_a': manifest('peer_a', {'a': hash('1')}),
        },
      );
      final controller = await paired();

      await controller.detach();

      expect(
        await controller.detachCleanup,
        SyncDetachCleanupOutcome.deleteSent,
      );
    });

    test('keeps it when the only carrier wrote before this device did — an '
        'older leftover of its own', () async {
      // `leftover` is this device's manifest from an earlier attachment:
      // identical hashes, written earlier by the same clock. Counting it would
      // remove the only live copy of this attachment's entries, leaving them
      // on a manifest the user may remove next.
      admin = _Admin(
        devices: const ['device_1', 'leftover'],
        manifests: {
          'device_1': manifest('device_1', {'a': hash('1')}),
          'leftover': manifest('leftover', {
            'a': hash('1'),
          }, writtenAt: DateTime.utc(2026, 9, 1, 12)),
        },
      );
      final controller = await paired();

      await controller.detach();

      expect(
        await controller.detachCleanup,
        SyncDetachCleanupOutcome.skippedNotReflected,
      );
      expect(admin.removed, isEmpty);
    });

    test('keeps it when the only carrier wrote in the same second — a '
        'leftover from an attachment left and replaced within it', () async {
      // `writtenAt` is stored to the whole second, so a leftover from an
      // attachment that was detached, re-paired and published within one
      // second reads the same as this one. Equal is not later.
      admin = _Admin(
        devices: const ['device_1', 'leftover'],
        manifests: {
          'device_1': manifest('device_1', {
            'a': hash('1'),
          }, writtenAt: DateTime.utc(2026, 9, 20, 12)),
          'leftover': manifest('leftover', {
            'a': hash('1'),
          }, writtenAt: DateTime.utc(2026, 9, 20, 12)),
        },
      );
      final controller = await paired();

      await controller.detach();

      expect(
        await controller.detachCleanup,
        SyncDetachCleanupOutcome.skippedNotReflected,
      );
      expect(admin.removed, isEmpty);
    });

    test('a carrier written one second later counts', () async {
      admin = _Admin(
        devices: const ['device_1', 'peer_a'],
        manifests: {
          'device_1': manifest('device_1', {
            'a': hash('1'),
          }, writtenAt: DateTime.utc(2026, 9, 20, 12)),
          'peer_a': manifest('peer_a', {
            'a': hash('1'),
          }, writtenAt: DateTime.utc(2026, 9, 20, 12, 0, 1)),
        },
      );
      final controller = await paired();

      await controller.detach();

      expect(
        await controller.detachCleanup,
        SyncDetachCleanupOutcome.deleteSent,
      );
    });

    test('keeps it when its last edit is on no peer', () async {
      admin = _Admin(
        manifests: {
          'device_1': manifest('device_1', {'a': hash('1'), 'b': hash('9')}),
          'peer_a': manifest('peer_a', {'a': hash('1')}),
          // Carries `b`, but an older version of it.
          'peer_b': manifest('peer_b', {'b': hash('2')}),
        },
      );
      final controller = await paired();

      await controller.detach();

      expect(
        await controller.detachCleanup,
        SyncDetachCleanupOutcome.skippedNotReflected,
      );
      expect(admin.removed, isEmpty);
    });

    test('keeps it when a peer manifest is in another epoch', () async {
      admin = _Admin(
        manifests: {
          'device_1': manifest('device_1', {'a': hash('1')}),
          'peer_a': manifest('peer_a', {'a': hash('1')}, epoch: 'epoch-0'),
          'peer_b': manifest('peer_b', {'a': hash('1')}),
        },
      );
      final controller = await paired();

      await controller.detach();

      expect(
        await controller.detachCleanup,
        SyncDetachCleanupOutcome.skippedUnknown,
      );
      expect(admin.removed, isEmpty);
    });

    test('keeps it when a peer manifest cannot be read', () async {
      admin = _Admin(
        manifests: {
          'device_1': manifest('device_1', {'a': hash('1')}),
          'peer_a': manifest('peer_a', {'a': hash('1')}),
          'peer_b': 500,
        },
      );
      final controller = await paired();

      await controller.detach();

      expect(
        await controller.detachCleanup,
        SyncDetachCleanupOutcome.skippedUnknown,
      );
      expect(admin.removed, isEmpty);
    });

    test('keeps it when a peer manifest lists a record kind this build does '
        'not know (#709): detach reads peers strictly, so such a manifest '
        'leaves clean-up undecided, as an unreadable one does', () async {
      final known = manifest('peer_b', {'a': hash('1')}).toJson();
      admin = _Admin(
        manifests: {
          'device_1': manifest('device_1', {'a': hash('1')}),
          'peer_a': manifest('peer_a', {'a': hash('1')}),
          'peer_b': jsonEncode({
            ...known,
            'records': {
              ...(known['records']! as Map<String, Object?>),
              'futureKind': {'f': hash('2')},
            },
          }),
        },
      );
      final controller = await paired();

      await controller.detach();

      expect(
        await controller.detachCleanup,
        SyncDetachCleanupOutcome.skippedUnknown,
      );
      expect(admin.removed, isEmpty);
    });

    test('the only device in a store keeps it', () async {
      admin = _Admin(
        devices: const ['device_1'],
        manifests: {
          'device_1': manifest('device_1', {'a': hash('1')}),
        },
      );
      final controller = await paired();

      await controller.detach();

      expect(
        await controller.detachCleanup,
        SyncDetachCleanupOutcome.skippedOnlyDevice,
      );
      expect(admin.requests, ['GET store']);
    });

    test('a manifest that is not there is left alone', () async {
      admin = _Admin(
        manifests: {
          'peer_a': manifest('peer_a', {'a': hash('1')}),
        },
      );
      final controller = await paired();

      await controller.detach();

      expect(
        await controller.detachCleanup,
        SyncDetachCleanupOutcome.skippedNoManifest,
      );
      expect(admin.requests, ['GET store', 'GET manifests/device_1']);
    });

    test('offline makes no request at all', () async {
      admin = reflected();
      network.kind = SyncNetworkKind.offline;
      final controller = await paired();

      await controller.detach();

      expect(
        await controller.detachCleanup,
        SyncDetachCleanupOutcome.skippedConnection,
      );
      expect(admin.requests, isEmpty);
    });

    test('a metered connection with Sync only on Wi-Fi makes no request, and '
        'does not send the user to the setting', () async {
      admin = reflected();
      network.kind = SyncNetworkKind.metered;
      final controller = await paired();
      expect(controller.wifiOnly, isTrue);

      await controller.detach();

      expect(
        await controller.detachCleanup,
        SyncDetachCleanupOutcome.skippedConnection,
      );
      expect(admin.requests, isEmpty);
      expect(controller.wifiSettingRequests.value, 0);
    });

    test('detach completes before any network work, which starts only '
        'after the clear', () async {
      final gate = Completer<void>();
      addTearDown(() {
        if (!gate.isCompleted) gate.complete();
      });
      admin = reflected(storeGate: gate);
      Object? phraseAtFirstRequest = 'not read';
      Object? deviceIdAtFirstRequest = 'not read';
      admin.onStoreRead = () async {
        phraseAtFirstRequest = await repos.settings.get(kSyncIdKey);
        deviceIdAtFirstRequest = await repos.settings.get(kSyncDeviceIdKey);
      };
      final controller = await paired();

      await controller.detach();

      expect(controller.paired, isFalse);
      expect(
        admin.requests,
        isEmpty,
        reason: 'detach returned before the clean-up sent anything',
      );
      await pumpEventQueue();
      expect(admin.requests, [
        'GET store',
      ], reason: 'the clean-up runs on its own once detach has returned');
      expect(
        phraseAtFirstRequest,
        isNull,
        reason: 'the phrase was forgotten on disk before anything was sent',
      );
      expect(deviceIdAtFirstRequest, isNull);
      gate.complete();
      expect(
        await controller.detachCleanup,
        SyncDetachCleanupOutcome.deleteSent,
      );
    });

    test('a new pairing cancels it', () async {
      final gate = Completer<void>();
      addTearDown(() {
        if (!gate.isCompleted) gate.complete();
      });
      admin = reflected(storeGate: gate);
      final controller = await paired();

      await controller.detach();
      final cleanup = controller.detachCleanup;
      expect(cleanup, isNotNull);
      await pumpEventQueue();
      expect(admin.requests, ['GET store'], reason: 'cancelled mid-request');
      // Building the probe is where a pairing starts; it sends nothing yet.
      controller
          .probeFor(
            'correct-horse-battery-staple',
            Uri.parse('https://sync.example.test/'),
          )
          .close
          ?.call();
      gate.complete();

      expect(await cleanup, SyncDetachCleanupOutcome.cancelled);
      expect(admin.requests, ['GET store']);
      expect(admin.closes, 1, reason: 'cancelling closes the client');
      expect(controller.detachCleanup, isNull);
    });

    test('turning Device Sync off stops it before its next request', () async {
      final gate = Completer<void>();
      addTearDown(() {
        if (!gate.isCompleted) gate.complete();
      });
      admin = reflected(storeGate: gate);
      final controller = await paired();

      await controller.detach();
      final cleanup = controller.detachCleanup;
      await pumpEventQueue();
      expect(admin.requests, ['GET store']);
      await controller.setEnabled(false);
      gate.complete();

      expect(await cleanup, SyncDetachCleanupOutcome.cancelled);
      expect(admin.requests, [
        'GET store',
      ], reason: 'while Device Sync is off the app sends nothing anywhere');
    });

    test('a failed DELETE is ignored', () async {
      admin = reflected()..manifestKind = SyncResponseKind.serverError;
      final controller = await paired();

      await controller.detach();

      expect(
        await controller.detachCleanup,
        SyncDetachCleanupOutcome.deleteSent,
      );
      expect(admin.removed, ['device_1']);
      expect(controller.paired, isFalse);
      expect(controller.lastAdminFailure, isNull);
      expect(controller.notices, isEmpty);
    });

    test('gives up at its deadline', () async {
      final gate = Completer<void>();
      addTearDown(() {
        if (!gate.isCompleted) gate.complete();
      });
      admin = reflected(storeGate: gate);
      final controller = await paired(
        detachCleanupDeadline: const Duration(milliseconds: 20),
      );

      await controller.detach();

      expect(await controller.detachCleanup, SyncDetachCleanupOutcome.timedOut);
      expect(admin.closes, 1);
      gate.complete();
      await pumpEventQueue();
      expect(admin.removed, isEmpty, reason: 'nothing follows a timeout');
    });
  });

  group('device management (spec §3.3, glossary wipe / §5.3)', () {
    /// An attached device whose own protocol id is `device_1`.
    Future<SyncController> paired(
      _Admin fake, {
      Future<void> Function(Future<void> Function() operation)? runExclusive,
      SyncLocalRepository? syncLocal,

      /// Notified with the sync ID each time the controller asks for a
      /// device-management client, so a test can assert on the credential the
      /// controller *reached for* rather than only on what was finally sent.
      void Function(String syncId)? onAdminRequested,
    }) async {
      await repos.settings.set(kSyncEnabledKey, true);
      await repos.settings.set(kSyncIdKey, 'correct horse battery staple');
      await repos.settings.set(kSyncEndpointKey, 'https://sync.example.test/');
      await repos.settings.set(kSyncDeviceIdKey, 'device_1');
      await repos.settings.set(kSyncLastUsedFingerprintKey, ['verifier']);
      await repos.settings.set(kSyncLastSuccessAtKey, '2026-09-20T12:00:00Z');
      await repos.syncLocal.replaceBaseline(epoch: 'epoch-1');
      final controller = SyncController(
        settings: repos.settings,
        syncLocal: syncLocal ?? repos.syncLocal,
        coordinator: () => coordinator,
        reconfigure: ({bool startPass = true}) async {},
        runExclusive: runExclusive ?? (operation) => operation(),
        deviceAdminFactory: (syncId, endpoint, {requestTimeout}) {
          onAdminRequested?.call(syncId);
          return fake.adminWith(requestTimeout: requestTimeout);
        },
        classifier: network,
        now: () => clock,
      );
      addTearDown(controller.dispose);
      await controller.load();
      expect(controller.paired, isTrue);
      return controller;
    }

    Future<bool> hasRow(String key) async {
      final rows = await repos.db
          .customSelect(
            'SELECT 1 FROM settings WHERE key = ?',
            variables: [Variable.withString(key)],
          )
          .get();
      return rows.isNotEmpty;
    }

    test(
      'the listing excludes this device, which the server does include',
      () async {
        final fake = _Admin();
        final controller = await paired(fake);

        final result = await controller.listStoreDevices();

        expect(result.outcome, SyncAdminOutcome.done);
        expect(
          result.devices,
          ['peer_a', 'peer_b'],
          reason:
              'spec §5: a client MUST exclude its own id from the peer set, and '
              'offering to remove this device would be a different action',
        );
        expect(fake.closes, 1, reason: 'the listing owns the client it built');
        expect(
          result.selfDeviceId,
          'device_1',
          reason: 'the list shows this device its own tag',
        );
      },
    );

    test(
      'a malformed store answer is a failed listing, never a short one',
      () async {
        final fake = _Admin(storeBody: '{"epoch":"epoch-1"}');
        final controller = await paired(fake);

        final result = await controller.listStoreDevices();

        expect(result.outcome, SyncAdminOutcome.failed);
        expect(result.devices, isEmpty);
      },
    );

    test('a listing against a store that has gone says so', () async {
      final fake = _Admin()..storeKind = SyncResponseKind.notFound;
      final controller = await paired(fake);

      expect(
        (await controller.listStoreDevices()).outcome,
        SyncAdminOutcome.storeMissing,
      );
    });

    test('removing a peer issues exactly one DELETE for that id, inside the '
        'writer boundary', () async {
      final fake = _Admin();
      var exclusiveRuns = 0;
      final controller = await paired(
        fake,
        runExclusive: (operation) async {
          exclusiveRuns++;
          expect(
            fake.removed,
            isEmpty,
            reason: 'the DELETE must not have been issued before the boundary',
          );
          await operation();
        },
      );

      expect(await controller.removeDevice('peer_a'), SyncAdminOutcome.done);

      expect(fake.removed, ['peer_a']);
      expect(
        exclusiveRuns,
        1,
        reason:
            'a DELETE landing mid-pass makes that pass report the peer as a '
            'malformed manifest; only the writer boundary serialises it',
      );
    });

    test('removing a peer tombstones its capability record, so the other '
        'devices drop it too, and leaves the rest', () async {
      final fake = _Admin();
      final controller = await paired(fake);
      const caps = {
        'capabilities': ['glossary.v1'],
      };
      await repos.settings.set(syncCapabilityRecordKey('peer_a'), caps);
      await repos.settings.set(syncCapabilityRecordKey('peer_b'), caps);

      expect(await controller.removeDevice('peer_a'), SyncAdminOutcome.done);

      expect(
        await repos.settings.get(syncCapabilityRecordKey('peer_a')),
        isNull,
      );
      final row =
          await (repos.db.select(repos.db.settings)
                ..where((t) => t.key.equals(syncCapabilityRecordKey('peer_a'))))
              .getSingle();
      expect(row.deletedAt, isNotNull, reason: 'a tombstone, so it syncs');
      expect(await repos.settings.get(syncCapabilityRecordKey('peer_b')), caps);
    });

    test('a removal that fails keeps the peer\'s capability record', () async {
      final fake = _Admin()..manifestKind = SyncResponseKind.serverError;
      final controller = await paired(fake);
      const caps = {
        'capabilities': ['glossary.v1'],
      };
      await repos.settings.set(syncCapabilityRecordKey('peer_a'), caps);

      expect(await controller.removeDevice('peer_a'), SyncAdminOutcome.failed);

      expect(await repos.settings.get(syncCapabilityRecordKey('peer_a')), caps);
    });

    test('removing this device is refused before any request', () async {
      final fake = _Admin();
      var exclusiveRuns = 0;
      final controller = await paired(
        fake,
        runExclusive: (operation) async {
          exclusiveRuns++;
          await operation();
        },
      );

      expect(
        await controller.removeDevice('device_1'),
        SyncAdminOutcome.refused,
      );

      expect(fake.removed, isEmpty);
      expect(exclusiveRuns, 0, reason: 'nothing was requested, so nothing ran');
      expect(controller.paired, isTrue, reason: 'refusing is not detaching');
    });

    test('a removal the server refuses reports failure', () async {
      final fake = _Admin()..manifestKind = SyncResponseKind.serverError;
      final controller = await paired(fake);

      expect(await controller.removeDevice('peer_a'), SyncAdminOutcome.failed);
      expect(fake.removed, ['peer_a']);
    });

    test(
      'a removal answered 404 reports the store gone, not the peer',
      () async {
        final fake = _Admin()..manifestKind = SyncResponseKind.notFound;
        final controller = await paired(fake);

        expect(
          await controller.removeDevice('peer_a'),
          SyncAdminOutcome.storeMissing,
        );
      },
    );

    test('wipe deletes the store inside the writer boundary and clears this '
        "device's attachment", () async {
      final fake = _Admin();
      var exclusiveRuns = 0;
      final controller = await paired(
        fake,
        runExclusive: (operation) async {
          exclusiveRuns++;
          await operation();
        },
      );

      expect(await controller.wipeStore(), SyncAdminOutcome.done);

      expect(fake.wipes, 1);
      expect(exclusiveRuns, 1);
      expect(
        controller.paired,
        isFalse,
        reason:
            'a device left attached would be offered the §6.3 replacement '
            'dialog — that is, offered to re-create the store under the '
            'phrase that leaked',
      );
      expect(controller.endpoint, isNull);
      expect(controller.lastSuccessAt, isNull);
      expect(
        await hasRow(kSyncIdKey),
        isFalse,
        reason: 'a tombstone would keep the credential on disk',
      );
      expect(await hasRow(kSyncEndpointKey), isFalse);
      expect(await hasRow(kSyncLastSuccessAtKey), isFalse);
      expect(await repos.syncLocal.getBaselineState(), isNull);
      expect(controller.enabled, isTrue, reason: 'wipe is not disable');
      expect(await hasRow(kSyncDeviceIdKey), isFalse);
    });

    test('a failed wipe changes nothing locally', () async {
      final fake = _Admin()..wipeKind = SyncResponseKind.serverError;
      final controller = await paired(fake);

      expect(await controller.wipeStore(), SyncAdminOutcome.failed);

      expect(fake.wipes, 1);
      expect(
        controller.paired,
        isTrue,
        reason: 'the store still exists, so the device is still attached',
      );
      expect(
        await repos.settings.get(kSyncIdKey),
        'correct horse battery staple',
      );
      expect(await repos.syncLocal.getBaselineState(), isNotNull);
      expect(
        await repos.settings.get(kSyncDeviceIdKey),
        'device_1',
        reason: 'the device is still attached and still publishes as itself',
      );
    });

    test('wiping a store that has already gone still detaches', () async {
      final fake = _Admin()..wipeKind = SyncResponseKind.notFound;
      final controller = await paired(fake);

      expect(
        await controller.wipeStore(),
        SyncAdminOutcome.done,
        reason: '404 is the end state the user asked for, not a failure',
      );
      expect(controller.paired, isFalse);
      expect(await hasRow(kSyncIdKey), isFalse);
    });

    test("leaving for a reset removes this device's own manifest, then "
        'forgets the attachment', () async {
      final fake = _Admin();
      var exclusiveRuns = 0;
      final controller = await paired(
        fake,
        runExclusive: (operation) async {
          exclusiveRuns++;
          await operation();
        },
      );

      expect(await controller.leaveStoreForReset(), SyncAdminOutcome.done);

      expect(
        fake.requests,
        ['DELETE manifests/device_1'],
        reason:
            'unconditional: no GET of the peers, and nothing but the one '
            'DELETE, so no orphan is left once the database is gone',
      );
      expect(fake.wipes, 0, reason: 'other devices keep their store');
      expect(exclusiveRuns, 1);
      expect(controller.paired, isFalse);
      expect(await hasRow(kSyncIdKey), isFalse);
      expect(await hasRow(kSyncDeviceIdKey), isFalse);
      expect(await hasRow(kSyncEndpointKey), isFalse);
      expect(controller.enabled, isTrue, reason: 'leaving is not disabling');
    });

    test('a refused removal leaves the device attached, so the caller does '
        'not wipe', () async {
      final fake = _Admin()..manifestKind = SyncResponseKind.serverError;
      final controller = await paired(fake);

      expect(await controller.leaveStoreForReset(), SyncAdminOutcome.failed);

      expect(fake.removed, ['device_1']);
      expect(controller.paired, isTrue);
      expect(
        await repos.settings.get(kSyncIdKey),
        'correct horse battery staple',
      );
      expect(await repos.settings.get(kSyncDeviceIdKey), 'device_1');
      expect(controller.lastAdminFailure, isNotNull);
    });

    test('a 404 (the store is already gone) counts as removed', () async {
      final fake = _Admin()..manifestKind = SyncResponseKind.notFound;
      final controller = await paired(fake);

      expect(await controller.leaveStoreForReset(), SyncAdminOutcome.done);
      expect(controller.paired, isFalse);
    });

    test('leaving for a reset while a wipe is in flight is refused, not '
        'waved through', () async {
      final gate = Completer<void>();
      final fake = _Admin();
      final controller = await paired(
        fake,
        runExclusive: (operation) async {
          await gate.future;
          await operation();
        },
      );

      final wipe = controller.wipeStore();
      expect(await controller.leaveStoreForReset(), SyncAdminOutcome.failed);
      expect(fake.removed, isEmpty);
      expect(controller.paired, isTrue);

      gate.complete();
      expect(await wipe, SyncAdminOutcome.done);
    });

    test('leaving for a reset while not paired sends nothing', () async {
      final fake = _Admin();
      final controller = await paired(fake);
      await controller.detach();

      expect(await controller.leaveStoreForReset(), SyncAdminOutcome.notPaired);
      // `detach` starts its own background clean-up, which reads the store;
      // what must not happen is any removal.
      expect(fake.removed, isEmpty);
      expect(fake.wipes, 0);
    });

    test('a pass finishing during a wipe does not restore its last-success '
        'time', () async {
      final gate = Completer<void>();
      coordinator = SyncCoordinator(
        syncId: 'configured',
        deviceId: 'device_1',
        store: CompendiumSyncCoordinatorStore(repos),
        transport: NoopSyncCoordinatorTransport(),
        passOperation: ({initialStore}) async {
          await gate.future;
          return const SyncPassResult(SyncPassStatus.completed);
        },
      );
      addTearDown(() => coordinator?.dispose());
      final fake = _Admin();
      late SyncController controller;
      controller = await paired(
        fake,
        runExclusive: (operation) async {
          final pass = controller.trigger(SyncTrigger.manual);
          await operation();
          gate.complete();
          expect(await pass, SyncGateOutcome.ran);
        },
      );

      expect(await controller.wipeStore(), SyncAdminOutcome.done);

      expect(controller.lastSuccessAt, isNull);
      expect(await repos.settings.get(kSyncLastSuccessAtKey), isNull);
    });

    test('a removal queued behind a real detach never uses the old '
        'credential', () async {
      // Replaces an earlier version of this guard that called
      // `controller.load()` from inside its fake boundary. Production detach
      // never does that, so the old test cleared the cached fields itself and
      // then checked they were clear — it could not have caught the race it
      // was named for.
      //
      // This mirrors `main.dart`'s `_runSyncWriter` instead: writers run one
      // at a time and the next is released in the OUTER finally, so it starts
      // before the previous caller's own `await` resumes. Nothing here calls
      // `load()`; the only thing that clears the controller's view is the
      // production code under test.
      final fake = _Admin();
      final requestedCredentials = <String>[];
      Future<void>? tail;
      final detachHoldsBoundary = Completer<void>();
      final releaseDetach = Completer<void>();
      var first = true;

      Future<void> writerBoundary(Future<void> Function() operation) async {
        final prior = tail;
        final release = Completer<void>();
        tail = release.future;
        try {
          if (prior != null) await prior;
          if (first) {
            first = false;
            detachHoldsBoundary.complete();
            await releaseDetach.future;
          }
          await operation();
        } finally {
          if (!release.isCompleted) release.complete();
        }
      }

      // Offline, so the detach clean-up — which does address the old store,
      // deliberately and only after the clear — sends nothing and builds no
      // client: every credential recorded below can only be the removal's.
      // The removal itself is not gated on the connection.
      network.kind = SyncNetworkKind.offline;
      final controller = await paired(
        fake,
        runExclusive: writerBoundary,
        onAdminRequested: requestedCredentials.add,
      );

      final detaching = controller.detach();
      await detachHoldsBoundary.future;
      // Queues behind the detach, as a user tapping Remove and then
      // Disconnect would.
      final removing = controller.removeDevice('peer_a');
      await pumpEventQueue();
      releaseDetach.complete();
      final outcome = await removing;
      await detaching;

      expect(
        requestedCredentials,
        isEmpty,
        reason:
            'the detach committed first, so any credential built here would '
            'name a store this device has left',
      );
      expect(fake.removed, isEmpty);
      expect(outcome, SyncAdminOutcome.notPaired);
      expect(controller.paired, isFalse);
    });

    test('a writer boundary that fails before the operation runs is a '
        'failure, not notPaired', () async {
      final fake = _Admin();
      final controller = await paired(
        fake,
        // `_runSyncWriter` can throw before it ever calls the operation: it
        // disposes the coordinator first, and refuses outright during
        // shutdown. The device is still attached when that happens.
        runExclusive: (operation) async =>
            throw StateError('cannot start a database writer during shutdown'),
      );

      expect(
        await controller.wipeStore(),
        SyncAdminOutcome.failed,
        reason:
            'notPaired would tell the caller the attachment had already gone, '
            'which is untrue and is the class of defect this change removes',
      );
      expect(fake.wipes, 0);
      expect(controller.paired, isTrue);
    });

    test('a wipe whose local clear fails reports the store gone, never a '
        'failure', () async {
      final fake = _Admin();
      final controller = await paired(
        fake,
        syncLocal: _FailingSyncLocal(repos.db),
      );

      expect(
        await controller.wipeStore(),
        SyncAdminOutcome.wipedButStillAttached,
        reason:
            'the DELETE succeeded, so the store is irreversibly gone; calling '
            'this a failure invites a retry of something that already happened',
      );

      expect(fake.wipes, 1);
      expect(
        controller.paired,
        isTrue,
        reason: 'the clear failed, so this device really is still attached',
      );
      expect(
        await repos.settings.get(kSyncIdKey),
        'correct horse battery staple',
        reason: 'the surface must not claim a phrase was forgotten',
      );
    });

    test('a wipe whose boundary fails only after the clear committed is still '
        'a success', () async {
      final fake = _Admin();
      final controller = await paired(
        fake,
        // The writer boundary reconfigures after the operation; a failure
        // there happens once the store is gone and the clear has committed.
        runExclusive: (operation) async {
          await operation();
          throw StateError('post-operation reconfigure failed');
        },
      );

      expect(await controller.wipeStore(), SyncAdminOutcome.done);
      expect(controller.paired, isFalse);
      expect(await hasRow(kSyncIdKey), isFalse);
    });

    test('an unpaired device requests nothing', () async {
      final fake = _Admin();
      final controller = SyncController(
        settings: repos.settings,
        syncLocal: repos.syncLocal,
        coordinator: () => coordinator,
        reconfigure: ({bool startPass = true}) async {},
        deviceAdminFactory: (syncId, endpoint, {requestTimeout}) =>
            fake.adminWith(requestTimeout: requestTimeout),
        classifier: network,
      );
      addTearDown(controller.dispose);
      await controller.load();
      expect(controller.paired, isFalse);

      expect(
        (await controller.listStoreDevices()).outcome,
        SyncAdminOutcome.notPaired,
      );
      expect(
        await controller.removeDevice('peer_a'),
        SyncAdminOutcome.notPaired,
      );
      expect(await controller.wipeStore(), SyncAdminOutcome.notPaired);
      expect(fake.storeReads, 0);
      expect(fake.removed, isEmpty);
      expect(fake.wipes, 0);
    });
  });

  group('replacement (spec §6.3 step 1, §6.14 item 6)', () {
    /// A coordinator that reports a missing previously used store on every
    /// trigger until the confirmation's own `POST /v1/store` has actually
    /// happened — so a retried trigger before that reproduces the same
    /// condition, and only a real confirm resolves it.
    SyncCoordinator replacementCoordinator(
      ControllableSyncTransport transport,
    ) => SyncCoordinator(
      syncId: 'configured',
      deviceId: 'device',
      store: CompendiumSyncCoordinatorStore(repos),
      transport: transport,
      passOperation: ({initialStore}) async {
        if (transport.createStoreCalls == 0) {
          return const SyncPassResult(SyncPassStatus.replacementRequired);
        }
        return const SyncPassResult(
          SyncPassStatus.completed,
          duplicateCount: 3,
        );
      },
    );

    test('replacementPending turns on when the coordinator reports a missing '
        'previously used store', () async {
      final transport = ControllableSyncTransport();
      coordinator = replacementCoordinator(transport);
      final controller = build();
      addTearDown(() => coordinator?.dispose());
      controller.attachCoordinator(coordinator);
      await controller.load();
      await controller.setEnabled(true);

      expect(controller.replacementPending, isFalse);
      await controller.syncNow();
      expect(controller.replacementPending, isTrue);
    });

    test(
      'confirm creates once and records the fresh-attach duplicate count',
      () async {
        final transport = ControllableSyncTransport();
        coordinator = replacementCoordinator(transport);
        final controller = build();
        addTearDown(() => coordinator?.dispose());
        controller.attachCoordinator(coordinator);
        await controller.load();
        await controller.setEnabled(true);
        await controller.syncNow();
        expect(controller.replacementPending, isTrue);

        // A double tap must still issue exactly one `POST /v1/store`: the
        // coordinator's own single-flight confirmation guard, exercised
        // through the controller.
        final first = controller.confirmReplacement();
        final second = controller.confirmReplacement();
        final results = await Future.wait([first, second]);

        expect(transport.createStoreCalls, 1);
        expect(controller.replacementPending, isFalse);
        expect(results.every((r) => r == SyncGateOutcome.ran), isTrue);
        expect(controller.lastResult?.status, SyncPassStatus.completed);
        expect(controller.lastResult?.duplicateCount, 3);
      },
    );

    testOnFakeClock(
      'an edit during a confirmation is followed by a debounced pass',
      () async {
        final transport = ControllableSyncTransport();
        final gate = Completer<void>();
        var postConfirmPasses = 0;
        coordinator = SyncCoordinator(
          syncId: 'configured',
          deviceId: 'device',
          store: CompendiumSyncCoordinatorStore(repos),
          transport: transport,
          passOperation: ({initialStore}) async {
            if (transport.createStoreCalls == 0) {
              return const SyncPassResult(SyncPassStatus.replacementRequired);
            }
            postConfirmPasses++;
            if (postConfirmPasses == 1) await gate.future;
            return const SyncPassResult(SyncPassStatus.completed);
          },
        );
        addTearDown(() => coordinator?.dispose());
        final controller = build(debounce: const Duration(milliseconds: 10));
        controller.attachCoordinator(coordinator);
        await controller.load();
        await controller.setEnabled(true);
        await controller.syncNow();
        expect(controller.replacementPending, isTrue);

        final confirmation = controller.confirmReplacement();
        while (postConfirmPasses == 0) {
          await Future<void>.delayed(Duration.zero);
        }
        controller.notifyLocalChange();
        gate.complete();
        await confirmation;
        expect(postConfirmPasses, 1);

        await Future<void>.delayed(const Duration(milliseconds: 80));
        expect(
          postConfirmPasses,
          2,
          reason: 'the edit made mid-confirmation must schedule its own pass',
        );
      },
    );

    test(
      'decline issues no POST and leaves the decision available later',
      () async {
        final transport = ControllableSyncTransport();
        coordinator = replacementCoordinator(transport);
        final controller = build();
        addTearDown(() => coordinator?.dispose());
        controller.attachCoordinator(coordinator);
        await controller.load();
        await controller.setEnabled(true);
        await controller.syncNow();
        expect(controller.replacementPending, isTrue);

        controller.declineReplacement();

        expect(transport.createStoreCalls, 0);
        expect(controller.replacementPending, isFalse);

        // The decision is still available: a later manual sync re-offers it
        // rather than silently having resolved it.
        await controller.syncNow();
        expect(controller.replacementPending, isTrue);
      },
    );

    // This is also the guard for "any other non-2xx stays failed" under the
    // §5.2 `409` adoption: a 500 must not be swept into the adopt branch.
    test(
      'a failed confirmation leaves the decision pending and retryable',
      () async {
        final transport = ControllableSyncTransport()
          ..createStoreResponse = const SyncHttpResponse(
            statusCode: 500,
            kind: SyncResponseKind.serverError,
            headers: {},
            body: [],
          );
        coordinator = replacementCoordinator(transport);
        final controller = build();
        addTearDown(() => coordinator?.dispose());
        controller.attachCoordinator(coordinator);
        await controller.load();
        await controller.setEnabled(true);
        await controller.syncNow();
        expect(controller.replacementPending, isTrue);

        final outcome = await controller.confirmReplacement();

        expect(outcome, SyncGateOutcome.ran);
        expect(controller.lastResult?.status, SyncPassStatus.failed);
        expect(
          controller.replacementPending,
          isTrue,
          reason:
              'the coordinator never emits a fresh replacementRequired event '
              'for a still-pending decision, so clearing this on a failure '
              'would hide it permanently',
        );

        // The decision is retryable once the transport recovers.
        transport.createStoreResponse = const SyncHttpResponse(
          statusCode: 201,
          kind: SyncResponseKind.created,
          headers: {},
          body: [],
        );
        final retry = await controller.confirmReplacement();
        expect(retry, SyncGateOutcome.ran);
        expect(controller.lastResult?.status, SyncPassStatus.completed);
        expect(controller.replacementPending, isFalse);
      },
    );

    // Spec §6.12: a confirmation fresh-attaches — the largest transfer sync
    // ever makes — so it passes the same connection gate as every other
    // manual attempt rather than spending mobile data with the default
    // setting on.
    test(
      'a metered connection with WiFi-only on defers the confirmation, sends '
      'nothing and routes to the setting',
      () async {
        final transport = ControllableSyncTransport();
        coordinator = replacementCoordinator(transport);
        final controller = build();
        addTearDown(() => coordinator?.dispose());
        controller.attachCoordinator(coordinator);
        await controller.load();
        await controller.setEnabled(true);
        await controller.syncNow();
        expect(controller.replacementPending, isTrue);
        expect(controller.wifiOnly, isTrue, reason: 'the default');
        final resultBefore = controller.lastResult;
        network.kind = SyncNetworkKind.metered;

        final outcome = await controller.confirmReplacement();

        expect(outcome, SyncGateOutcome.suppressedMetered);
        expect(transport.createStoreCalls, 0);
        expect(transport.getStoreCalls, 0);
        expect(controller.wifiSettingRequests.value, 1);
        expect(
          controller.replacementPending,
          isTrue,
          reason: 'a deferred decision is still there to make later',
        );
        expect(
          identical(controller.lastResult, resultBefore),
          isTrue,
          reason:
              'a suppressed attempt records nothing, so the surface keeps '
              'saying what the last real pass found',
        );
      },
    );

    test(
      'offline defers the confirmation without routing to the setting',
      () async {
        final transport = ControllableSyncTransport();
        coordinator = replacementCoordinator(transport);
        final controller = build();
        addTearDown(() => coordinator?.dispose());
        controller.attachCoordinator(coordinator);
        await controller.load();
        await controller.setEnabled(true);
        await controller.syncNow();
        expect(controller.replacementPending, isTrue);
        network.kind = SyncNetworkKind.offline;

        final outcome = await controller.confirmReplacement();

        expect(outcome, SyncGateOutcome.suppressedOffline);
        expect(transport.createStoreCalls, 0);
        expect(
          controller.wifiSettingRequests.value,
          0,
          reason: 'no WiFi setting would help while there is no connection',
        );
        expect(controller.replacementPending, isTrue);
      },
    );

    // The gate reads the *setting*, not just the classifier: a metered
    // connection alone must not stop a user who has turned WiFi-only off.
    test('a metered connection with WiFi-only off confirms normally', () async {
      final transport = ControllableSyncTransport();
      coordinator = replacementCoordinator(transport);
      final controller = build();
      addTearDown(() => coordinator?.dispose());
      controller.attachCoordinator(coordinator);
      await controller.load();
      await controller.setEnabled(true);
      await controller.syncNow();
      await controller.setWifiOnly(false);
      network.kind = SyncNetworkKind.metered;

      final outcome = await controller.confirmReplacement();

      expect(outcome, SyncGateOutcome.ran);
      expect(transport.createStoreCalls, 1);
      expect(controller.replacementPending, isFalse);
    });

    // The dialog fires this without awaiting it, so an escaping error becomes
    // an unhandled async error logged as a crash, with no status the user
    // ever sees.
    test(
      'a throwing transport is recorded as a failed pass rather than escaping',
      () async {
        final transport = ControllableSyncTransport()
          ..createStoreError = const SocketException('no route to host');
        coordinator = replacementCoordinator(transport);
        final controller = build();
        addTearDown(() => coordinator?.dispose());
        controller.attachCoordinator(coordinator);
        await controller.load();
        await controller.setEnabled(true);
        await controller.syncNow();
        expect(controller.replacementPending, isTrue);

        // Returning at all is half the guard: before the fix this `await`
        // rethrew the SocketException.
        final outcome = await controller.confirmReplacement();

        expect(outcome, SyncGateOutcome.ran);
        expect(controller.lastResult?.status, SyncPassStatus.failed);
        expect(
          controller.lastResult?.message,
          contains('SocketException'),
          reason: 'the type, never the message, which can carry the endpoint',
        );
        expect(controller.replacementPending, isTrue);
        expect(
          controller.notices,
          isEmpty,
          reason:
              'a synthesized failure carries no reports, so it must not put '
              'anything on the notice surface',
        );
      },
    );

    test('attachCoordinator(null) detaches from a disposed coordinator', () {
      final controller = build();
      controller.attachCoordinator(coordinator);
      controller.attachCoordinator(null);
      // No StreamSubscription leak assertion is possible from the outside;
      // this only proves the call is safe to make with no coordinator.
      expect(controller.replacementPending, isFalse);
    });
  });
}
