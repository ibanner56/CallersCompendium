import 'dart:convert';
import 'dart:math';

import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;

import '../data/app_database.dart' show resolveDatabaseFile;
import '../data/settings_keys.dart'
    show kSyncDeviceIdKey, kSyncEnabledKey, kSyncEndpointKey, kSyncIdKey;
import '../diagnostics/error_log.dart' show logCaughtError;
import 'sync_coordinator.dart';
import 'sync_http_client.dart';
import 'sync_isolate.dart';
import 'sync_invalidation.dart';

/// Builds the production coordinator after the database-backed settings are
/// available.
///
/// Sync is off until the user turns it on (spec §6.1): the coordinator is built
/// only when `sync_enabled` is exactly `true`, so an unconfigured or disabled
/// installation constructs no client and makes no sync-related network call.
/// A missing sync ID is also the disabled state. The device identifier belongs
/// to one attachment: it is generated when the first coordinator for that
/// attachment is built, erased when the device detaches, and never taken from a
/// peer or a backup file. One a device backup copied is erased at start-up on
/// Android and iOS before this runs, for a backup this build or a later one
/// took (`checkRestoredCopy`, spec §3.3).
///
/// The endpoint is the one recorded at pairing, which always writes it before
/// the sync ID; a missing endpoint is therefore also the disabled state.
final class ConfiguredSyncCoordinatorFactory {
  /// Notified immediately before a completed pass's applied-kinds
  /// invalidation reaches the main connection (see [markSyncAppliedTablesUpdated]).
  ///
  /// Mutable, not a constructor parameter: `main()` constructs this factory
  /// before `SyncController` exists, so `_CompendiumAppState` assigns this
  /// once the controller is built, routing the notification to
  /// `SyncController.expectSyncAppliedInvalidation` so the resulting
  /// `tableUpdates()` event is not mistaken for a local edit that should
  /// schedule a follow-up pass. Left `null` in tests, which build their own
  /// [SyncCoordinator] and never call through this factory.
  void Function()? onBeforeAppliedInvalidation;

  /// Notified immediately before this factory persists a newly minted device
  /// ID, so the controller can mark that settings write as its own
  /// bookkeeping rather than a user edit that schedules a pass. Every attach
  /// mints one, so unmarked it would add a debounced pass after each pairing's
  /// own. Assigned by `_CompendiumAppState` once the controller exists, for
  /// the same reason as [onBeforeAppliedInvalidation].
  void Function()? onBeforeDeviceIdMinted;

  Future<SyncCoordinator?> call(CompendiumRepositories repositories) async {
    if (await repositories.settings.get(kSyncEnabledKey) != true) return null;
    final rawSyncId = await repositories.settings.get(kSyncIdKey);
    if (rawSyncId == null) return null;
    if (rawSyncId is! String) {
      throw const FormatException('stored sync ID must be a string');
    }
    final syncId = normalizeSyncId(rawSyncId);
    if (syncId.isEmpty) return null;
    final rawEndpoint = await repositories.settings.get(kSyncEndpointKey);
    if (rawEndpoint == null) return null;
    final endpoint = rawEndpoint is String
        ? tryParseSyncEndpoint(rawEndpoint)
        : null;
    if (endpoint == null) {
      throw const FormatException('stored sync endpoint is invalid');
    }
    final databasePath = (await resolveDatabaseFile()).path;

    final deviceId = await resolveSyncDeviceId(
      repositories.settings,
      beforeMint: onBeforeDeviceIdMinted,
    );

    final client = SyncHttpClient(endpoint: endpoint, syncId: syncId);
    return SyncCoordinator(
      syncId: syncId,
      deviceId: deviceId,
      store: CompendiumSyncCoordinatorStore(repositories, syncId: syncId),
      transport: SyncHttpCoordinatorTransport(client),
      passOperation: IsolatedSyncPassOperation(
        databasePath: databasePath,
        endpoint: endpoint,
        syncId: syncId,
        deviceId: deviceId,
        onAppliedKinds: syncAppliedKindsHandler(
          repositories,
          beforeInvalidation: () => onBeforeAppliedInvalidation?.call(),
        ),
      ).call,
    );
  }
}

/// What the production coordinator does when a sync pass reports the kinds
/// it applied ([IsolatedSyncPassOperation.onAppliedKinds]): calls
/// [beforeInvalidation], invalidates the main connection's live queries over
/// those kinds' tables ([markSyncAppliedTablesUpdated]), both before it
/// returns, then upgrades the borrowed figures the pass may have brought in
/// ([upgradeBorrowedTwinsAfterSyncApply]). The isolate boundary ignores the
/// returned future, which completes when the upgrade has; a test awaits it.
Future<void> Function(Set<SyncRecordKind> kinds) syncAppliedKindsHandler(
  CompendiumRepositories repositories, {
  void Function()? beforeInvalidation,
}) => (kinds) {
  beforeInvalidation?.call();
  markSyncAppliedTablesUpdated(repositories.db, kinds);
  return upgradeBorrowedTwinsAfterSyncApply(repositories, kinds);
};

/// Upgrades, as an ordinary stamped edit, the borrowed figures a sync pass
/// may have brought in that a twin in their dance's own form maps fully
/// (ADR-010 §4.6, [DanceRepository.upgradeBorrowedTwinsInStore]), when the
/// pass applied any dance ([kinds] holds [SyncRecordKind.dance]). Returns how
/// many dances changed.
///
/// A sync write keeps the peer's exact bytes (`writeFromSync`, sync-spec
/// §6.5), so the upgrade cannot happen inside the apply; it runs here, on the
/// main connection, once the pass has ended. Each dance it changes is stamped
/// one tick past the `updatedAt` of the body it rewrote, not at the clock, so
/// a human edit on any device stamped in a later second still wins (one in
/// the same second ties with it: sync merge settles the tie only if the two
/// are the same dance once upgraded, sync-spec §6.3); its write reaches
/// `SyncController` as a local edit, which schedules a pass (or marks a
/// running one dirty) to upload it.
/// A dance with nothing to upgrade is not written (I2), nor is one whose
/// same-second choice is waiting: the stamp would settle it (sync-spec §6.3).
///
/// *Agent's call* (ADR-010 §9 step 5): the dances examined are those the
/// derived `dance_figures` rows show holding a move some twin table maps
/// from, not the ids the pass applied. Only the applied kinds cross the
/// isolate boundary ([IsolatedSyncPassOperation.onAppliedKinds]); carrying
/// the applied ids across it too was rejected as a wider change to the
/// worker's result message for a scan that is one indexed query per
/// borrowing form and that decodes only the dances holding a move a twin
/// table maps from, though not every such figure maps fully. It also catches
/// a dance a failed pass applied before it threw, which no id list would
/// name.
///
/// A failure is logged and dropped, a dance at a time: the figures of a dance
/// that could not be written stay as the peer sent them, which the editor
/// still shows and checks, and the next pass that applies a dance, or the
/// next save of the dance, upgrades them.
Future<int> upgradeBorrowedTwinsAfterSyncApply(
  CompendiumRepositories repositories,
  Set<SyncRecordKind> kinds,
) async {
  if (!kinds.contains(SyncRecordKind.dance)) return 0;
  const source = 'sync_runtime.upgradeBorrowedTwinsAfterSyncApply';
  try {
    final outcome = await repositories.dances.upgradeBorrowedTwinsInStore(
      onDanceFailed: (_, error, stack) =>
          logCaughtError(error, stack, source: source),
    );
    return outcome.upgraded;
  } on Object catch (error, stack) {
    logCaughtError(error, stack, source: source);
    return 0;
  }
}

/// This device's stored sync device ID, minting and persisting a new one when
/// none is stored.
///
/// The only place a device ID is created. A stored value that is not a valid
/// identifier throws rather than being replaced, so corruption is loud instead
/// of silently giving the device a second identity in the store. [beforeMint]
/// runs immediately before a minted ID is written, and only then.
@visibleForTesting
Future<String> resolveSyncDeviceId(
  SettingsRepository settings, {
  void Function()? beforeMint,
}) async {
  final raw = await settings.get(kSyncDeviceIdKey);
  switch (raw) {
    case null:
      final bytes = List<int>.generate(18, (_) => Random.secure().nextInt(256));
      final deviceId = base64Url.encode(bytes).replaceAll('=', '');
      beforeMint?.call();
      await settings.set(kSyncDeviceIdKey, deviceId);
      return deviceId;
    case String value when _validDeviceId.hasMatch(value):
      return value;
    default:
      throw const FormatException('stored sync device ID is invalid');
  }
}

final _validDeviceId = RegExp(r'^[A-Za-z0-9_-]{1,64}$');
