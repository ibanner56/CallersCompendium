import 'dart:async';
import 'dart:io';

import 'package:compendium_core/compendium_core.dart'
    show kMinSupportedSchemaVersion, owedOneTimeRepairs;
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart' as sql;

import '../diagnostics/error_log.dart';
import 'app_database.dart';
import 'single_instance_guard.dart'
    show AdvisoryFileLock, InstanceLockHandle, InstanceLockPrimitive;

/// Directory name (under the database's own directory) holding automatic
/// pre-migration snapshots.
const String kDatabaseBackupsDirName = 'db_backups';

/// How many pre-migration snapshots to retain by default (oldest are pruned).
/// A copy pinned for an outstanding repair debt is kept beside these, outside
/// the count; see [runMigrationPreflight].
const int kDefaultSnapshotRetention = 5;

const String _snapshotPrefix = 'compendium.pre-v';
const String _snapshotSuffix = '.sqlite.bak';

/// Marks a pinned snapshot (`compendium.pre-v<from>-<ts>.pinned.sqlite.bak`):
/// the first copy taken for a one-time repair debt, kept outside the retention
/// count until the debt clears. See [runMigrationPreflight].
const String _pinnedSuffix = '.pinned$_snapshotSuffix';

/// Thrown by [runMigrationPreflight] when the on-disk database was written by a
/// build *older* than the minimum supported schema version floor
/// ([kMinSupportedSchemaVersion]), meaning the migration steps for its version
/// have been retired and cannot be applied.
///
/// Like [DatabaseDowngradeError] this is terminal with *no* Retry: the only
/// forward path is a one-time migration bridge (open the database with the
/// newest release that predates the floor, let it migrate to a supported
/// version, then update again). The AppBootstrap error screen localizes the
/// explanation, and its guidance depends on the platform (`BelowFloorRoute` in
/// `migration_error_labels.dart`): on desktop it gives that route. On Android,
/// which will not install an older release over a newer one, it says not to
/// uninstall and shares a scrubbed copy to update on a computer instead
/// (`recovery_copy.dart`); on iPhone and iPad it offers the same copy, then
/// points beta testers to TestFlight's earlier builds.
///
/// [bridgeTag] is the release tag of the newest release that can still open
/// and migrate a database at [fileVersion] to a version at or above the floor —
/// i.e., the tag whose schema version is the last one *before* [fileVersion]
/// was retired. The app layer derives this from [kBelowFloorBridgeTags].
class DatabaseBelowFloorError implements Exception {
  const DatabaseBelowFloorError({
    required this.fileVersion,
    required this.minSupportedVersion,
    required this.bridgeTag,
  });

  /// The `user_version` persisted in the database file (below the floor).
  final int fileVersion;

  /// The running app's [kMinSupportedSchemaVersion].
  final int minSupportedVersion;

  /// The release tag of the bridge release that can migrate [fileVersion] up
  /// to a supported schema version.
  final String bridgeTag;

  @override
  String toString() =>
      'DatabaseBelowFloorError(file user_version $fileVersion < floor '
      '$minSupportedVersion, bridge: $bridgeTag)';
}

/// Append-only list of `(floor, bridgeTag)` pairs, one entry per floor raise.
///
/// **[floor]** — the value of [kMinSupportedSchemaVersion] introduced by that
/// raise.
/// **[bridgeTag]** — the release tag of the newest release that predates the
/// raise and can therefore still open *and* migrate any database below the new
/// floor up to a supported version. Specifically, it is the newest release that
/// still carries the `onUpgrade` steps for the newly retired version band and
/// whose own schema version is at or above [floor] — so it lands the file on a
/// supported version in one hop. (A release whose schema is *below* [floor]
/// cannot qualify: it would leave the file still refused.)
///
/// When [kMinSupportedSchemaVersion] is next raised, add one entry here:
/// the new floor value and the tag of that release. That is part of the
/// floor-raise checklist.
///
/// Uses [int] floors and [String] tags so the list is encodable without
/// importing the database package.
const List<({int floor, String bridgeTag})> kBelowFloorBridgeTags = [
  // Floor raised to 11 by #837 (d9546a15). beta.6 shipped schema v20, which
  // is comfortably above v11, so it migrates any v1–v10 database through the
  // now-retired steps and lands at a supported version.
  (floor: 11, bridgeTag: 'v0.1.0-beta.6'),
  // Floor raised to 20 once every tester was confirmed on beta.6+. beta.7
  // (schema v25) is the newest release that predates this raise, so it is
  // still the newest release that can open a v11–v19 database and migrate it
  // through the now-retired steps, landing at v25 — comfortably above v20.
  (floor: 20, bridgeTag: 'v0.1.0-beta.7'),
  // Floor raised to 35 once every release before v0.4.0-beta ("Allemande
  // Left") was retired. v0.6.0-beta (schema v38) is the newest release that
  // predates this raise, so it still carries the steps that migrate a v20–v34
  // database to head — landing at v38, comfortably above v35. (v0.3.1-beta,
  // the last release below the floor, would NOT do: it tops out at v32.)
  (floor: 35, bridgeTag: 'v0.6.0-beta'),
  // Floor raised to 39 once every release before v0.7.0-beta was retired
  // (maintainer, 2026-11-12). v0.9.2-beta (schema v41, floor v35) is the newest
  // release that predates this raise, so it still carries the steps that
  // migrate a v35–v38 database to head — landing at v41, above v39. A v20–v34
  // collection now takes two hops: v0.6.0-beta (to v38), then this one.
  (floor: 39, bridgeTag: 'v0.9.2-beta'),
  // Floor raised to 40 when v0.7.0 was retired (its end of life is
  // 2026-11-30; maintainer, 2026-11-25). v0.10.0-beta (schema v41, floor v39)
  // is the newest release that predates this raise, so it still carries the
  // step that migrates a v39 database to head — landing at v41, above v40.
  // Older collections are unaffected: their bridges above already land them
  // at v41.
  (floor: 40, bridgeTag: 'v0.10.0-beta'),
];

/// Returns the [bridgeTag] for a database at [fileVersion] — the release tag
/// of the release that can open that file and migrate it to a version the
/// current floor permits. This may require a second hop if the floor has been
/// raised more than once since that release shipped: the user installs the
/// returned tag, opens the app to migrate, then sees a second recovery screen
/// naming the next bridge if one is needed.
///
/// Iterates [kBelowFloorBridgeTags] in order and returns the first entry whose
/// [floor] exceeds [fileVersion]. If no entry matches (which should not occur
/// for any file version the preflight accepts), returns the last entry's tag as
/// a safe fallback.
String bridgeTagFor(int fileVersion) {
  for (final entry in kBelowFloorBridgeTags) {
    if (entry.floor > fileVersion) return entry.bridgeTag;
  }
  // Fallback: use the most recent entry. Should not be reachable for any
  // below-floor version the preflight is called with.
  return kBelowFloorBridgeTags.last.bridgeTag;
}

/// Thrown by [runMigrationPreflight] when the on-disk database was created by a
/// *newer* build than the one running (its persisted `user_version` exceeds the
/// running [kCompendiumSchemaVersion]).
///
/// drift is forward-only with no `onDowngrade`, so migrating such a file would
/// either silently stamp its version down (leaving newer tables/columns under
/// an older code path) or corrupt data. Instead we refuse to open it and route
/// to the AppBootstrap error screen, which localizes the explanation.
class DatabaseDowngradeError implements Exception {
  const DatabaseDowngradeError({
    required this.fileVersion,
    required this.appVersion,
  });

  /// The `user_version` persisted in the database file.
  final int fileVersion;

  /// The running app's [kCompendiumSchemaVersion].
  final int appVersion;

  @override
  String toString() =>
      'DatabaseDowngradeError(file user_version $fileVersion > app schema '
      'version $appVersion)';
}

/// The most likely reason a pre-migration snapshot could not be written, so the
/// consent surface can name the probable cause in plain language. Classified by
/// [classifySnapshotFailure] (invoked from [runMigrationPreflight]) from the
/// error's type ([SnapshotDatabaseInUse]) or the underlying
/// [FileSystemException]'s OS error code; never trusts raw exception text for
/// control flow.
enum SnapshotFailureCause {
  /// The volume holding the database has no room for the snapshot copy
  /// (`ENOSPC` / Windows disk-full codes).
  diskFull,

  /// The `db_backups` directory (or a parent) cannot be created or written
  /// (`EACCES`/`EPERM`/`EROFS`/`ENOTDIR` / Windows access-denied).
  unwritableBackupsDir,

  /// Another connection, normally another app with the library open,
  /// holds a read transaction that keeps the WAL checkpoint from folding in
  /// the newest commits, so a copy would miss them ([SnapshotDatabaseInUse]).
  /// The remedy is to close that program, not to free space.
  databaseInUse,

  /// Anything else (a WAL checkpoint failure, an unexpected I/O error, …).
  unknown,
}

/// Thrown by the pre-snapshot checkpoint when another connection keeps it
/// from folding every commit into the main file, even after a brief retry:
/// a byte copy would silently miss those commits. Classified as
/// [SnapshotFailureCause.databaseInUse].
///
/// Its [toString] names the condition but not [path], so a crash log carrying
/// it holds no filesystem path.
final class SnapshotDatabaseInUse implements Exception {
  const SnapshotDatabaseInUse(this.path);

  /// The database file whose WAL could not be checkpointed.
  final String path;

  @override
  String toString() =>
      'SnapshotDatabaseInUse: another connection keeps the WAL checkpoint '
      'from finishing';
}

/// Describes a failed pre-migration snapshot attempt, handed to the injected
/// [SnapshotFailureDecision] so the app can ask the user whether to migrate
/// without a recoverable backup. Carries only classified, non-sensitive data;
/// [error] is retained for diagnostics/logging and must not be rendered raw
/// (it can embed absolute filesystem paths).
@immutable
class SnapshotFailure {
  const SnapshotFailure({
    required this.fromVersion,
    required this.toVersion,
    required this.cause,
    required this.error,
  });

  /// The `user_version` currently persisted in the database file (the version
  /// the pending migration is upgrading *from*).
  final int fromVersion;

  /// The running app's schema version (the version being upgraded *to*).
  final int toVersion;

  /// The classified likely cause, used to phrase the consent copy.
  final SnapshotFailureCause cause;

  /// The underlying error, for logging/diagnostics only — never surfaced raw.
  final Object error;

  @override
  String toString() =>
      'SnapshotFailure(from $fromVersion -> $toVersion, cause: $cause, '
      'error: $error)';
}

/// Decision seam invoked by [runMigrationPreflight] when the pre-migration
/// snapshot fails. Returns `true` to proceed with the migration anyway (with no
/// recoverable backup) or `false` to abort startup. Kept UI-free so the guard
/// stays testable; the app supplies an implementation that surfaces a blocking
/// consent dialog and returns the user's explicit choice.
typedef SnapshotFailureDecision =
    Future<bool> Function(SnapshotFailure failure);

/// Thrown by [runMigrationPreflight] when the pre-migration snapshot fails and
/// the [SnapshotFailureDecision] declines to proceed (or none was supplied).
///
/// Fail-closed, mirroring [DatabaseDowngradeError]: the migration must NOT run,
/// so no schema change happens and the file is left intact for the user to back
/// up manually / free disk / fix permissions / close another app that has the
/// library open before reopening the app.
class MigrationSnapshotAborted implements Exception {
  const MigrationSnapshotAborted(this.failure);

  /// The classified failure that prompted the aborted migration.
  final SnapshotFailure failure;

  @override
  String toString() => 'MigrationSnapshotAborted($failure)';
}

/// Runs the data-safety preflight against the database file *before* drift opens
/// it. Three guards, in order:
///
/// 1. **Downgrade protection** — if the file's `user_version` exceeds
///    [runningSchemaVersion], throw [DatabaseDowngradeError] and do NOT open /
///    migrate.
/// 2. **Below-floor protection** — if the file's `user_version` is below
///    [kMinSupportedSchemaVersion], throw [DatabaseBelowFloorError] and do NOT
///    open / migrate. The migration steps for those versions are retired; the
///    recovery path is a one-time bridge release, not a downgrade or a wipe.
/// 3. **Backup-before-migrate** — if an upgrade is pending (file version <
///    running), **or** a one-time repair this build knows is still owed (see
///    [repairMarkers]), snapshot the file into [snapshotDir] first (retaining
///    the newest [retain], plus at most one pinned copy), so a botched
///    migration or repair is recoverable. The first snapshot taken while a
///    repair is owed is **pinned** (see below). This step is
///    **fail-CLOSED**: if the snapshot cannot be written, the migration is
///    *not* allowed to silently proceed. Instead the failure is classified into
///    a [SnapshotFailure] and handed to [onSnapshotFailure], which returns the
///    user's explicit choice — `true` to proceed without a backup, `false` to
///    abort. If the callback declines (or none is supplied — the safest
///    default), a [MigrationSnapshotAborted] is thrown and no schema change
///    happens (issue #442).
///
/// A missing file (fresh install) or an uninitialized file (`user_version == 0`,
/// which drift will populate via `onCreate`) is a no-op.
///
/// [repairMarkers] is `CompendiumRepositories.oneTimeRepairMarkers`: each
/// one-time repair's completion marker in `settings`, mapped to the value it
/// must hold (or null for presence). `ensureMigrated` runs those repairs after
/// this preflight, and several rewrite `figures_json` and shareable text in
/// place without changing `user_version` — repairs ship as markers, not schema
/// bumps, in a stable PATCH release. A version-only check would let them run
/// with no safety copy (UPGRADE-1), so a file at the running version still
/// snapshots when any marker is absent, tombstoned or stale. A fully repaired
/// file reads every marker as done and does not snapshot. Pass an empty map
/// only where no repair can follow the preflight; an empty map also owes
/// nothing, so it releases a pin (below).
///
/// **Pinning.** A repair that keeps failing meets the same debt on every launch
/// and Retry and snapshots each time, while its sweeps commit separately; with
/// plain retention, the copy from before the first attempt would be pruned
/// after [retain] more attempts, leaving only copies taken after some sweeps
/// had committed. So when a repair is owed (on either path) and [snapshotDir]
/// holds no pinned copy, the snapshot is taken as a pinned copy, which pruning
/// skips: at most one pinned copy, plus [retain] ordinary ones. A folder that
/// cannot be listed counts as holding one, so no further pin is taken there.
///
/// The pin is released as soon as the debt clears: by the app, through
/// [releaseRepairSnapshotPin], once `ensureMigrated` has succeeded in the same
/// session, and as a backstop by any preflight at the running version that
/// owes no repair (which also covers a crash between the two). Releasing in
/// the same session matters: otherwise a later build owing a new repair would
/// find the old pin still there and not pin its own first copy. Release
/// renames the pinned copy into the ordinary rotation and stamps it with the
/// current time, so it is the newest there and outlives at least the next
/// [retain] - 1 snapshots (on platforms where a copy keeps its source's mtime,
/// more), rather than being pruned the moment the repair first completes.
/// On a schema bump that owes no repair, the preflight neither pins nor
/// releases. The pin lives only in the file name; nothing is persisted in the
/// database. A build at the same schema version that does not know a newer
/// build's repair reads it as not owed, and releases that build's pin.
///
/// This reads the file with a short-lived `package:sqlite3` connection (which
/// is WAL-aware, unlike reading the header bytes directly) and never opens the
/// drift database, so no migration is triggered here.
Future<void> runMigrationPreflight({
  required File dbFile,
  required Directory snapshotDir,
  required int runningSchemaVersion,
  required Map<String, String?> repairMarkers,
  int retain = kDefaultSnapshotRetention,
  DateTime Function() now = _utcNow,
  SnapshotFailureDecision? onSnapshotFailure,
}) async {
  if (!await dbFile.exists()) return;

  final fileVersion = readUserVersion(dbFile.path);
  // 0 == brand-new/empty file; drift's onCreate will stamp the current version.
  if (fileVersion == 0) return;

  if (fileVersion > runningSchemaVersion) {
    throw DatabaseDowngradeError(
      fileVersion: fileVersion,
      appVersion: runningSchemaVersion,
    );
  }

  final List<String> owed;
  if (fileVersion < runningSchemaVersion) {
    // Below-floor check: if the file version is retired (below the supported
    // floor), migration steps no longer exist for it. Throw
    // [DatabaseBelowFloorError] so the app can show a recovery screen with
    // the bridge-release guidance rather than a dead-end Retry (issue #841).
    if (fileVersion < kMinSupportedSchemaVersion) {
      throw DatabaseBelowFloorError(
        fileVersion: fileVersion,
        minSupportedVersion: kMinSupportedSchemaVersion,
        bridgeTag: bridgeTagFor(fileVersion),
      );
    }
    // Read only to decide whether this snapshot is pinned; a schema bump
    // snapshots either way.
    owed = _owedRepairs(dbFile.path, repairMarkers);
  } else {
    owed = _owedRepairs(dbFile.path, repairMarkers);
    // At the running version with every repair done: nothing will rewrite the
    // file, so no snapshot — this is the path of every ordinary launch, which
    // also lists [snapshotDir] here. Any repair debt has cleared, so a copy
    // pinned for it is released (normally the app already did, last session).
    if (owed.isEmpty) {
      await _releasePinnedSnapshot(snapshotDir, retain);
      return;
    }
  }

  // Symmetric with the downgrade guard above: both are fail-CLOSED. The
  // pre-migration snapshot is a recoverability safety net; if it can't be
  // written (disk full, unwritable db_backups, checkpoint failure) we must
  // NOT silently migrate, because a botched upgrade would then be
  // unrecoverable. We gate the migration on an explicit user decision
  // ([onSnapshotFailure]); absent a decision — or a decision to decline — we
  // abort (issue #442).
  try {
    await snapshotBeforeMigrate(
      dbFile: dbFile,
      snapshotDir: snapshotDir,
      fromVersion: fileVersion,
      retain: retain,
      timestamp: now(),
      // Only the first copy of a debt: a later attempt's copy has some sweeps
      // committed and joins the ordinary rotation.
      pin: owed.isNotEmpty && !await _hasPinnedSnapshot(snapshotDir),
    );
  } on Object catch (error) {
    // diagnostics: silent — pre-migration snapshot failed; returns SnapshotFailure to caller (bootstrap infrastructure, not UI).
    final failure = SnapshotFailure(
      fromVersion: fileVersion,
      toVersion: runningSchemaVersion,
      cause: classifySnapshotFailure(error),
      error: error,
    );
    // No seam to ask the user (e.g. a headless/test caller that opted out) is
    // treated as a decline: fail closed rather than assume consent.
    final proceed = onSnapshotFailure == null
        ? false
        : await onSnapshotFailure(failure);
    if (!proceed) {
      throw MigrationSnapshotAborted(failure);
    }
    if (kDebugMode) {
      debugPrint(
        'Migration preflight: pre-migration snapshot failed; user chose to '
        'proceed without a backup: $error',
      );
    }
  }
}

/// Classifies a snapshot [error] into a [SnapshotFailureCause]: a
/// [SnapshotDatabaseInUse] by its type, then a [FileSystemException] by the
/// platform error code (locale-independent), with the OS message only as a
/// fallback. Never trusts message text for anything but a coarse hint.
///
/// Exposed so the below-floor backup-before-reset flow (AppBootstrap's
/// Back up + reset action) can classify its own snapshot failures with the same
/// logic, rather than duplicating the OS-code table.
SnapshotFailureCause classifySnapshotFailure(Object error) {
  if (error is SnapshotDatabaseInUse) return SnapshotFailureCause.databaseInUse;
  if (error is FileSystemException) {
    final code = error.osError?.errorCode;
    // Disk full: POSIX ENOSPC (28); Windows ERROR_DISK_FULL (112) /
    // ERROR_HANDLE_DISK_FULL (39).
    if (code == 28 || code == 112 || code == 39) {
      return SnapshotFailureCause.diskFull;
    }
    // Unwritable path: POSIX EPERM (1), EACCES (13), ENOTDIR (20), EROFS (30);
    // Windows ERROR_ACCESS_DENIED (5).
    if (code == 1 || code == 13 || code == 20 || code == 30 || code == 5) {
      return SnapshotFailureCause.unwritableBackupsDir;
    }
    final message = error.osError?.message.toLowerCase() ?? '';
    if (message.contains('no space') || message.contains('disk full')) {
      return SnapshotFailureCause.diskFull;
    }
    if (message.contains('permission') ||
        message.contains('denied') ||
        message.contains('read-only') ||
        message.contains('not a directory')) {
      return SnapshotFailureCause.unwritableBackupsDir;
    }
  }
  return SnapshotFailureCause.unknown;
}

/// Why [relocateLegacyDatabase] refused to move (or could not finish moving) a
/// database, as a typed discriminator the presentation layer localizes.
enum DatabaseRelocationFailure {
  /// Data files already exist at the new location (the database or a stray
  /// `-wal`/`-shm`) *and* a database exists at a legacy location. Which is
  /// current is not for the app to guess, so every file is left exactly as
  /// found.
  bothExist,

  /// The new location is empty but more than one legacy location holds a
  /// database (on Windows: Documents and the Roaming fallback directory). Left
  /// exactly as found for the user to choose.
  multipleLegacy,

  /// Another process has the legacy database open (the WAL could not be
  /// checkpointed, or it could not be taken out of WAL mode), another process
  /// held the relocation lock past the timeout, the lock could not be taken at
  /// all, or copying, verifying or removing the legacy files failed (disk
  /// full, unwritable directory, a file locked by another process). Anything
  /// the attempt wrote at the new location is removed and any legacy file it
  /// had already deleted is restored from the verified copy, so the next
  /// launch starts again from the original state, with one exception: if the
  /// legacy database file is no longer there, the new copy is kept.
  moveFailed,

  /// No database exists at the new location yet, and the Documents folder
  /// earlier builds used does not exist (for example a redirected folder on a
  /// disconnected network share or drive letter), or on Windows could not be
  /// resolved at all. Whether a library is waiting there cannot be known, so
  /// nothing is created that would start an empty library beside it. Only a
  /// missing path is detected: an unmounted volume whose empty mount-point
  /// folder is still there looks like an empty Documents.
  legacyUnreachable,
}

/// Which folder a [DatabaseCopy] is in, as a typed discriminator the
/// presentation layer localizes (the screen never shows a path).
enum DatabaseCopyLocation {
  /// The current database directory.
  newLocation,

  /// The Documents folder earlier builds used.
  documents,

  /// Another folder an earlier build used (on Windows, the Roaming app data
  /// fallback directory).
  earlierAppFolder,
}

/// Size and age of one database copy found by [relocateLegacyDatabase], shown
/// on the terminal screen so the user can tell which copy is their library.
@immutable
class DatabaseCopy {
  const DatabaseCopy({
    required this.location,
    required this.bytes,
    required this.modified,
  });

  final DatabaseCopyLocation location;

  /// Combined size of the database file and its `-wal`/`-shm` sidecars.
  final int bytes;

  /// The most recent modification time among those files.
  final DateTime modified;
}

/// Thrown by [relocateLegacyDatabase] when it cannot safely complete the move.
///
/// Fail-closed like [MigrationSnapshotAborted] (issue #442): startup stops with
/// a terminal screen and no database is opened, so no second, empty database is
/// created beside the real one. Nothing is deleted on the way out.
class DatabaseRelocationBlocked implements Exception {
  const DatabaseRelocationBlocked(
    this.reason, {
    this.error,
    this.copies = const [],
  });

  final DatabaseRelocationFailure reason;

  /// For [DatabaseRelocationFailure.bothExist] and
  /// [DatabaseRelocationFailure.multipleLegacy]: each conflicting copy's
  /// location, size and modification time. Empty when they could not be read.
  final List<DatabaseCopy> copies;

  /// The underlying error for [DatabaseRelocationFailure.moveFailed], for
  /// diagnostics only: it can embed absolute paths and is never rendered.
  final Object? error;

  @override
  String toString() => 'DatabaseRelocationBlocked($reason, error: $error)';
}

const String _relocatingSuffix = '.relocating';

/// File name of the advisory lock [relocateLegacyDatabase] holds, in the
/// target's directory, for the whole move.
const String kRelocationLockFileName = '.relocation.lock';

/// Name of the note [relocateLegacyDatabase] leaves inside the breadcrumb
/// folder at each earlier location after a successful move.
const String kRelocationBreadcrumbNoteName = 'README.txt';
const List<String> _sidecarSuffixes = ['-wal', '-shm'];

/// Moves a database left in a legacy location (Documents, or an earlier
/// fallback directory) to [target], once, before anything opens either file.
///
/// Returns `true` when a database was moved and `false` when there was nothing
/// to do (no legacy database exists, which is every launch after the first).
///
/// Moves `compendium.sqlite`, its `-wal`/`-shm` sidecars and the pre-migration
/// snapshots from the legacy directory's [kDatabaseBackupsDirName] folder. Only
/// files matching the snapshot naming are moved from that folder (Documents is
/// the user's own folder), and the folder is removed only if that leaves it
/// empty.
///
/// Rules, in the order they bite:
/// - **No library is not the same as an unreachable Documents.** When
///   no database exists at [target] yet and either [documentsDirectory] is
///   given but does not exist, or [documentsUnresolvable] is set (Windows could
///   not resolve Documents), throw
///   [DatabaseRelocationFailure.legacyUnreachable] and create nothing: a
///   missing Documents path (a redirected folder on a disconnected share or
///   drive letter) would otherwise look like "no legacy database", and drift
///   would start an empty library beside the real one. Only a missing path is
///   detected; an unmounted volume that leaves an empty mount-point folder
///   behind is not. Once [target] holds a database this check is skipped (an
///   empty library can no longer be started by mistake). A `null`
///   [documentsDirectory] without [documentsUnresolvable] means Linux without
///   `xdg-user-dirs`, where no earlier build could have kept a database.
/// - **One mover at a time.** The whole move runs under an exclusive advisory
///   lock on [kRelocationLockFileName] in the target's directory (the same
///   [AdvisoryFileLock] the single-instance guard uses), plus an in-process
///   queue because POSIX record locks never contend within one process. Every
///   precondition below is checked only once the lock is held, so a second
///   process that waited sees the finished move (no legacy database) and does
///   nothing. If the lock is still held after [lockTimeout], or cannot be
///   taken at all, nothing is touched ([DatabaseRelocationFailure.moveFailed]).
/// - **Never overwrite.** If the target database (or a sidecar) exists, or more
///   than one legacy database exists, throw [DatabaseRelocationBlocked]
///   ([DatabaseRelocationFailure.bothExist] or
///   [DatabaseRelocationFailure.multipleLegacy]) and touch nothing; the error
///   carries each copy's location, size and age
///   ([DatabaseRelocationBlocked.copies]) so the user can choose.
/// - **Checkpoint first** (`wal_checkpoint(TRUNCATE)`, as the pre-migration
///   snapshot does), and require it to report not busy: a busy result means
///   another connection holds the WAL, so the main file is not yet a complete
///   database and nothing is copied ([DatabaseRelocationFailure.moveFailed]).
/// - **Never move a database someone has open, and keep everyone out until it
///   is gone.** A not-busy checkpoint only proves no other connection is
///   *reading*; an idle one (an older build left running) would lose whatever
///   it writes after the copy. The checking connection stays open with an
///   exclusive SQLite lock from the check until the main file is deleted
///   (`_LegacyHold`): a WAL database must leave WAL mode first, which SQLite
///   refuses while any other connection has the file open
///   ([DatabaseRelocationFailure.moveFailed]); after that every other reader
///   or writer, in any process, gets SQLITE_BUSY. The database is copied in
///   rollback-journal mode; drift's setup puts it back in WAL mode on open,
///   and a move that gives up restores WAL mode on the old file. Limits:
///   - A database still in rollback-journal mode (written by a build before
///     WAL) cannot be probed for an *idle* connection, which holds no lock; it
///     is locked out from the check on, but on POSIX a write it makes after the
///     unlink goes to the deleted file.
///   - Windows cannot delete an open file, so the lock is released just before
///     the main file is deleted. A process opening it in that gap keeps it
///     open (SQLite does not share delete access), so the delete fails and the
///     move rolls back; one that opens, writes and closes inside the gap is not
///     caught.
///   - On Windows SQLite's lock bytes sit at the 1 GiB offset, so copying a
///     database larger than 1 GiB through a second handle fails
///     ([DatabaseRelocationFailure.moveFailed], nothing deleted).
/// - **Copy, fsync, verify size, then rename into place**: every file is copied
///   to `<name>.relocating` beside its destination, flushed to disk and its
///   length compared with the source; only when all of them verify are they
///   renamed to their final names. A crash before that leaves only `.relocating`
///   files, which the next launch discards and redoes.
/// - **Delete the source last.** Sidecars and snapshots first, the main database
///   file last. Any failure before or during this step is rolled back: legacy
///   files already deleted are restored from the verified copy and what this
///   attempt wrote at the target is removed, so the legacy files are exactly as
///   found. The target copy is kept instead if that restore fails, or if the
///   legacy database file is no longer there when the attempt gives up (data
///   is never left in fewer places than before).
///
/// The **breadcrumb** at the source path is made inside the delete step, right
/// after the main file is deleted (on Windows, after the exclusive hold was
/// released for that delete; on POSIX, while it is still held); if it cannot
/// be made the move rolls back like any other delete failure. (A crash in the instant between that delete
/// and the breadcrumb leaves the path free, and nothing repairs it later.)
/// Breadcrumbs at the other legacy paths whose folder exists are best-effort.
/// A breadcrumb is a *folder* named
/// `compendium.sqlite` holding a [kRelocationBreadcrumbNoteName] that says
/// where the library went. Every earlier build (v0.1.0 to v0.5.4) skips its
/// preflight because `File.exists()` is false for a folder, then asks SQLite to
/// open the path, which cannot open a folder; it shows its startup error
/// screen instead of creating a new, empty library there. This function, for
/// the same reason, never sees a breadcrumb as a legacy database.
///
/// A *crash* (not a reported failure) between the rename and the last delete
/// leaves both copies; the next launch reports
/// [DatabaseRelocationFailure.bothExist] rather than overwriting either: a user
/// (not the app) decides which to delete, see `docs/user/faq.md`.
///
/// [deleter] is injectable so tests can fail the source cleanup part-way; the
/// production default deletes via [File]. A legacy file in
/// [documentsDirectory] is reported as [DatabaseCopyLocation.documents], any
/// other as [DatabaseCopyLocation.earlierAppFolder]. [lockPrimitive] (default
/// [AdvisoryFileLock]), [lockTimeout], [afterRename] (called after each file
/// is renamed into place) and [whileQueued] (called each time this call finds
/// another relocation in this process running, just before it waits for that
/// one to end) are test seams.
Future<bool> relocateLegacyDatabase({
  required File target,
  required List<File> legacy,
  Future<void> Function(File file)? deleter,
  Directory? documentsDirectory,
  bool documentsUnresolvable = false,
  @visibleForTesting InstanceLockPrimitive? lockPrimitive,
  @visibleForTesting Duration lockTimeout = const Duration(seconds: 30),
  @visibleForTesting Future<void> Function(File renamed)? afterRename,
  @visibleForTesting void Function()? whileQueued,
}) async {
  // Checked before the lock, because it must also bite when no legacy
  // database is visible: that is exactly what an unreachable Documents looks
  // like.
  if (!target.existsSync() &&
      (documentsUnresolvable ||
          (documentsDirectory != null && !documentsDirectory.existsSync()))) {
    throw const DatabaseRelocationBlocked(
      DatabaseRelocationFailure.legacyUnreachable,
    );
  }
  // Every launch after the first ends here, without creating anything.
  if (_existingLegacy(target, legacy).isEmpty) return false;
  return _whileHoldingRelocationLock(
    target.parent,
    lockPrimitive ?? const AdvisoryFileLock(),
    lockTimeout,
    whileQueued,
    () => _relocateWhileLocked(
      target: target,
      legacy: legacy,
      delete: deleter ?? (file) => file.delete(),
      afterRename: afterRename,
      documentsDirectory: documentsDirectory,
    ),
  );
}

List<File> _existingLegacy(File target, List<File> legacy) => [
  for (final file in legacy)
    if (p.canonicalize(file.path) != p.canonicalize(target.path) &&
        file.existsSync())
      file,
];

/// The relocation running in this process, if any; see
/// [_whileHoldingRelocationLock].
Future<void>? _relocationInProgress;

/// Runs [body] holding the relocation lock in [dir]: first this process's own
/// queue (an OS advisory lock is per-process on POSIX, so it would not keep two
/// attempts in one process apart), then the OS lock, polled until [timeout].
/// Any failure to take the lock is [DatabaseRelocationFailure.moveFailed]
/// before anything is touched.
Future<bool> _whileHoldingRelocationLock(
  Directory dir,
  InstanceLockPrimitive primitive,
  Duration timeout,
  void Function()? whileQueued,
  Future<bool> Function() body,
) async {
  while (_relocationInProgress != null) {
    whileQueued?.call();
    await _relocationInProgress;
  }
  final done = Completer<void>();
  _relocationInProgress = done.future;
  try {
    final InstanceLockHandle handle;
    try {
      handle = await _acquireRelocationLock(dir, primitive, timeout);
    } on Object catch (error) {
      // diagnostics: silent — fail-closed; the typed error carries the cause.
      throw DatabaseRelocationBlocked(
        DatabaseRelocationFailure.moveFailed,
        error: error,
      );
    }
    try {
      return await body();
    } finally {
      await handle.release();
    }
  } finally {
    _relocationInProgress = null;
    done.complete();
  }
}

Future<InstanceLockHandle> _acquireRelocationLock(
  Directory dir,
  InstanceLockPrimitive primitive,
  Duration timeout,
) async {
  final lockFile = File(p.join(dir.path, kRelocationLockFileName));
  final waited = Stopwatch()..start();
  while (true) {
    final handle = await primitive.tryAcquire(lockFile);
    if (handle != null) return handle;
    if (waited.elapsed >= timeout) {
      throw FileSystemException(
        'relocation lock is held by another process',
        lockFile.path,
      );
    }
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
}

Future<bool> _relocateWhileLocked({
  required File target,
  required List<File> legacy,
  required Future<void> Function(File file) delete,
  required Future<void> Function(File renamed)? afterRename,
  required Directory? documentsDirectory,
}) async {
  // Re-checked under the lock: another process may have finished (or begun
  // and failed) the move while this one waited.
  final sources = _existingLegacy(target, legacy);
  if (sources.isEmpty) return false;

  DatabaseCopyLocation locationOf(File file) =>
      documentsDirectory != null &&
          p.canonicalize(file.parent.path) ==
              p.canonicalize(documentsDirectory.path)
      ? DatabaseCopyLocation.documents
      : DatabaseCopyLocation.earlierAppFolder;
  final targetOccupied = [
    target,
    for (final suffix in _sidecarSuffixes) File('${target.path}$suffix'),
  ].any((file) => file.existsSync());
  if (targetOccupied) {
    throw DatabaseRelocationBlocked(
      DatabaseRelocationFailure.bothExist,
      copies: _describeCopies([
        // Only a database file is a copy to choose; stray sidecars are not.
        if (target.existsSync()) (target, DatabaseCopyLocation.newLocation),
        for (final source in sources) (source, locationOf(source)),
      ]),
    );
  }
  if (sources.length > 1) {
    throw DatabaseRelocationBlocked(
      DatabaseRelocationFailure.multipleLegacy,
      copies: _describeCopies([
        for (final source in sources) (source, locationOf(source)),
      ]),
    );
  }
  final source = sources.single;

  final moves = <(File, File)>[];
  final temps = <File>[];
  final finals = <File>[];
  _LegacyHold? hold;
  try {
    await _moveWhileHolding(
      source: source,
      target: target,
      moves: moves,
      temps: temps,
      finals: finals,
      delete: delete,
      afterRename: afterRename,
      onHold: (held) => hold = held,
    );
  } finally {
    // Idempotent: on Windows the hold was already released before the delete.
    await hold?.release();
  }
  // The source path's breadcrumb was made inside the move; the others (and
  // every crumb's note) are best-effort.
  for (final file in legacy) {
    await _leaveBreadcrumb(file, target);
  }
  return true;
}

Future<bool> _moveWhileHolding({
  required File source,
  required File target,
  required List<(File, File)> moves,
  required List<File> temps,
  required List<File> finals,
  required Future<void> Function(File file) delete,
  required Future<void> Function(File renamed)? afterRename,
  required void Function(_LegacyHold hold) onHold,
}) async {
  final _LegacyHold hold;
  try {
    hold = await _LegacyHold.acquire(source);
    onHold(hold);
    moves.add((source, target));
    for (final suffix in _sidecarSuffixes) {
      final sidecar = File('${source.path}$suffix');
      if (sidecar.existsSync()) {
        moves.add((sidecar, File('${target.path}$suffix')));
      }
    }
    final legacyBackups = Directory(
      p.join(source.parent.path, kDatabaseBackupsDirName),
    );
    final targetBackups = Directory(
      p.join(target.parent.path, kDatabaseBackupsDirName),
    );
    if (legacyBackups.existsSync()) {
      for (final entry in legacyBackups.listSync(followLinks: false)) {
        if (entry is File && _isSnapshot(p.basename(entry.path))) {
          moves.add((
            entry,
            File(p.join(targetBackups.path, p.basename(entry.path))),
          ));
        }
      }
    }
    if (moves.any((move) => move.$2.existsSync())) {
      throw const DatabaseRelocationBlocked(
        DatabaseRelocationFailure.bothExist,
      );
    }

    await target.parent.create(recursive: true);
    if (moves.any(
      (move) => p.basename(move.$2.parent.path) == kDatabaseBackupsDirName,
    )) {
      await targetBackups.create(recursive: true);
    }
    for (final (from, to) in moves) {
      final temp = File('${to.path}$_relocatingSuffix');
      temps.add(temp);
      // The database file is copied through the hold's own handle: on POSIX,
      // closing *any* descriptor this process has on the file would drop the
      // SQLite lock that keeps other processes out.
      if (from.path == source.path) {
        await hold.copyTo(temp);
      } else {
        await from.copy(temp.path);
      }
      final handle = await temp.open(mode: FileMode.append);
      try {
        await handle.flush();
      } finally {
        await handle.close();
      }
      if (await temp.length() != await from.length()) {
        throw FileSystemException('relocated copy has the wrong size', to.path);
      }
    }
    for (final (index, (_, to)) in moves.indexed) {
      await temps[index].rename(to.path);
      finals.add(to);
      await afterRename?.call(to);
    }
  } on DatabaseRelocationBlocked {
    // diagnostics: silent — typed fail-closed outcome, thrown before anything
    // was written; the caller routes it to the terminal screen.
    rethrow;
  } on Object catch (error) {
    // diagnostics: silent — fail-closed; the typed error carries the cause.
    await _discard(temps);
    // The renamed copy goes only while the legacy database is still there:
    // if something else removed it, the copy may be the only one left.
    if (source.existsSync()) await _discard(finals);
    throw DatabaseRelocationBlocked(
      DatabaseRelocationFailure.moveFailed,
      error: error,
    );
  }

  final deleted = <(File, File)>[];
  try {
    // Main database file last: until it is gone the legacy library is intact.
    for (final move in moves.reversed) {
      // Windows cannot delete a file this process still has open; release the
      // lock just before. Another process opening it in that gap keeps it open
      // (SQLite never shares delete access), so the delete fails and is rolled
      // back below; on POSIX the file is unlinked while still locked.
      if (move.$1.path == source.path && Platform.isWindows) {
        await hold.release();
      }
      await delete(move.$1);
      deleted.add(move);
    }
    // The breadcrumb at the old path is part of the move: if it cannot be
    // made (something took the freed path), the move rolls back below rather
    // than leave the path for an older build to start an empty library in.
    await Directory(source.path).create();
    if (FileSystemEntity.typeSync(source.path, followLinks: false) !=
        FileSystemEntityType.directory) {
      throw FileSystemException('breadcrumb could not be made', source.path);
    }
  } on Object catch (error) {
    // diagnostics: silent — rolled back below; the typed error carries the cause.
    var restored = true;
    for (final (from, to) in deleted) {
      try {
        await to.copy(from.path);
      } on Object {
        // diagnostics: silent — the target copy is kept below.
        restored = false;
      }
    }
    // Only a fully restored legacy library lets the target copy go: otherwise
    // (a restore failed, or the legacy database file is gone, deleted by
    // something other than this attempt) keep it, so the data is never left
    // in fewer places than before.
    if (restored && source.existsSync()) await _discard(finals);
    throw DatabaseRelocationBlocked(
      DatabaseRelocationFailure.moveFailed,
      error: error,
    );
  }
  // Best-effort: an emptied legacy folder is cosmetic.
  try {
    final legacyBackups = Directory(
      p.join(source.parent.path, kDatabaseBackupsDirName),
    );
    if (legacyBackups.existsSync() && legacyBackups.listSync().isEmpty) {
      await legacyBackups.delete();
    }
  } on FileSystemException {
    // diagnostics: silent — cosmetic cleanup of an empty folder.
  }
  return true;
}

/// Size and age of each `(database file, location)` pair, counting its
/// `-wal`/`-shm` sidecars. Empty if any of them cannot be read: the details
/// help the user choose, and their absence must not hide the blocking message.
List<DatabaseCopy> _describeCopies(List<(File, DatabaseCopyLocation)> found) {
  try {
    return [
      for (final (file, location) in found)
        () {
          final present = [
            file,
            for (final suffix in _sidecarSuffixes) File('${file.path}$suffix'),
          ].where((f) => f.existsSync()).toList();
          return DatabaseCopy(
            location: location,
            bytes: present.fold(0, (sum, f) => sum + f.lengthSync()),
            modified: present
                .map((f) => f.lastModifiedSync())
                .reduce((a, b) => a.isAfter(b) ? a : b),
          );
        }(),
    ];
  } on Object catch (error, stackTrace) {
    logCaughtErrorTypeOnly(
      error,
      stackTrace,
      source: 'migration_guard.describeCopies',
    );
    return const [];
  }
}

/// Leaves a folder named like the database at [legacyFile]'s path, with a note
/// inside, so an earlier build fails to open it rather than creating an empty
/// library there (see [relocateLegacyDatabase]). Only where the path is free
/// and its folder exists; best-effort, since the move itself has succeeded.
Future<void> _leaveBreadcrumb(File legacyFile, File target) async {
  if (p.canonicalize(legacyFile.path) == p.canonicalize(target.path)) return;
  try {
    if (!legacyFile.parent.existsSync()) return;
    final type = FileSystemEntity.typeSync(legacyFile.path, followLinks: false);
    // A file or link there is someone else's; a folder is already a crumb
    // (the moved database's own, made as part of the move).
    if (type != FileSystemEntityType.notFound &&
        type != FileSystemEntityType.directory) {
      return;
    }
    final crumb = await Directory(legacyFile.path).create();
    final note = File(p.join(crumb.path, kRelocationBreadcrumbNoteName));
    if (note.existsSync()) return;
    await note.writeAsString(
      "Caller's Compendium moved your library out of this folder, to:\n"
      '\n'
      '    ${target.parent.path}\n'
      '\n'
      'This folder stays here so that an older version of the app, if you\n'
      'open one, shows an error instead of starting a new, empty library.\n'
      'Current versions ignore it. You can delete it if you will not open an\n'
      'older version again.\n',
      flush: true,
    );
  } on Object catch (error, stackTrace) {
    logCaughtErrorTypeOnly(
      error,
      stackTrace,
      source: 'migration_guard.leaveBreadcrumb',
    );
  }
}

/// Best-effort removal of files this relocation attempt itself created.
Future<void> _discard(List<File> files) async {
  for (final file in files) {
    try {
      if (file.existsSync()) await file.delete();
    } on FileSystemException {
      // diagnostics: silent — a leftover `.relocating` file is discarded by the
      // next attempt; a leftover final file is reported as bothExist.
    }
  }
}

/// App-facing entry point: resolves the real database file + snapshot directory
/// (via `path_provider`), moves a database an earlier build left in a legacy
/// location into place ([relocateLegacyDatabase]), and runs
/// [runMigrationPreflight]. Wired into
/// `main.dart`'s startup sequence. [onSnapshotFailure] is the consent seam
/// invoked only when the pre-migration snapshot fails (see
/// [runMigrationPreflight]); `main.dart` supplies an implementation that
/// surfaces a blocking dialog. Left `null` only by callers that intentionally
/// opt out, in which case a snapshot failure fails closed.
///
/// [operatingSystem] overrides the running platform, as in
/// [resolveDatabaseLocations], so tests can drive each platform's relocation.
Future<void> runMigrationPreflightForApp({
  required int runningSchemaVersion,
  required Map<String, String?> repairMarkers,
  SnapshotFailureDecision? onSnapshotFailure,
  String? operatingSystem,
}) async {
  final locations = await resolveDatabaseLocations(
    operatingSystem: operatingSystem,
  );
  const fileName = '$kDatabaseName.sqlite';
  final dbFile = File(p.join(locations.primary.path, fileName));
  // Before any open: drift would otherwise create a new, empty database beside
  // the library an earlier build left in Documents.
  await relocateLegacyDatabase(
    target: dbFile,
    legacy: [
      for (final dir in locations.legacy) File(p.join(dir.path, fileName)),
    ],
    documentsDirectory: locations.documents,
    documentsUnresolvable: locations.documentsUnresolvable,
  );
  final snapshotDir = Directory(
    p.join(dbFile.parent.path, kDatabaseBackupsDirName),
  );
  await runMigrationPreflight(
    dbFile: dbFile,
    snapshotDir: snapshotDir,
    runningSchemaVersion: runningSchemaVersion,
    repairMarkers: repairMarkers,
    onSnapshotFailure: onSnapshotFailure,
  );
}

/// The keys of [repairMarkers] whose one-time repair the database at [path]
/// still owes, read with a short-lived `package:sqlite3` connection so drift
/// never opens the file here (same reasoning as [readUserVersion]).
///
/// Tombstoned markers are filtered out exactly as every sweep's own gate
/// filters them (`deleted_at IS NULL`). A file whose markers cannot be read at
/// all — no `settings` table, say — is treated as owing every repair: the cost
/// of being wrong that way is one extra snapshot, and the other way is a repair
/// with no safety copy.
List<String> _owedRepairs(String path, Map<String, String?> repairMarkers) {
  if (repairMarkers.isEmpty) return const [];
  final keys = repairMarkers.keys.toList();
  final placeholders = List.filled(keys.length, '?').join(', ');
  final db = sql.sqlite3.open(path);
  try {
    final rows = db.select(
      'SELECT key, value_json FROM settings '
      'WHERE key IN ($placeholders) AND deleted_at IS NULL',
      keys,
    );
    return owedOneTimeRepairs(
      expected: repairMarkers,
      live: {
        for (final row in rows)
          row['key'] as String: row['value_json'] as String,
      },
    );
  } on sql.SqliteException {
    // diagnostics: silent — unreadable markers are treated as owed, which only snapshots.
    return keys;
  } finally {
    db.close();
  }
}

/// Reads the persisted `PRAGMA user_version` of the SQLite file at [path]
/// without going through drift. Returns 0 for a brand-new/empty file.
int readUserVersion(String path) {
  final db = sql.sqlite3.open(path);
  try {
    final result = db.select('PRAGMA user_version');
    final value = result.first.values.first;
    if (value is int) return value;
    return int.tryParse('$value') ?? 0;
  } finally {
    db.close();
  }
}

/// Copies [dbFile] to a timestamped snapshot in [snapshotDir] and prunes the
/// directory to the newest [retain] snapshots. Returns the snapshot file.
///
/// The WAL is folded into the main file first (`wal_checkpoint(TRUNCATE)`) so
/// the byte copy is a complete, self-contained database. If another connection
/// keeps the checkpoint from folding in every commit, this throws a
/// [SnapshotDatabaseInUse] rather than copy a main file that lacks some (see
/// [_checkpoint]); [runMigrationPreflight] hands that to the user as any other
/// snapshot failure.
///
/// With [pin], the copy is named as a pinned snapshot, which pruning skips; the
/// caller decides when to pin and [runMigrationPreflight] releases it.
Future<File> snapshotBeforeMigrate({
  required File dbFile,
  required Directory snapshotDir,
  required int fromVersion,
  required DateTime timestamp,
  int retain = kDefaultSnapshotRetention,
  bool pin = false,
}) async {
  await snapshotDir.create(recursive: true);
  await _checkpoint(dbFile.path);

  // Disambiguate collisions: microsecond timestamps make same-name snapshots
  // vanishingly unlikely, but a retry loop *could* still land in the same
  // microsecond, so fall back to an incrementing suffix rather than silently
  // overwriting a previous backup.
  final base = '$_snapshotPrefix$fromVersion-${_formatTimestamp(timestamp)}';
  final suffix = pin ? _pinnedSuffix : _snapshotSuffix;
  var dest = File(p.join(snapshotDir.path, '$base$suffix'));
  var collision = 1;
  // A pinned and an ordinary copy of the same instant never share a name, but
  // checking both keeps a later release's rename from colliding.
  while (await dest.exists() || await _unpinnedName(dest).exists()) {
    dest = File(p.join(snapshotDir.path, '$base-$collision$suffix'));
    collision++;
  }
  // Copy under a name no snapshot pattern matches, flush it to disk, then
  // rename: a copy cut short by a crash, a force-quit or a power loss must
  // never pass for a snapshot, least of all a pinned one, which nothing would
  // ever prune or replace. Without the flush, a filesystem may persist the
  // rename before the data. A partial copy left by such a crash is removed
  // first.
  await _removePartialCopies(snapshotDir);
  final partial = File('${dest.path}$_partialSuffix');
  try {
    await dbFile.copy(partial.path);
    final handle = await partial.open(mode: FileMode.append);
    try {
      await handle.flush();
    } finally {
      await handle.close();
    }
    await _renameWithRetry(partial, dest);
  } on Object {
    // diagnostics: silent — rethrown; the caller reports the snapshot failure.
    try {
      if (partial.existsSync()) await partial.delete();
    } on FileSystemException {
      // diagnostics: silent — removed by the next snapshot instead.
    }
    rethrow;
  }

  await _pruneSnapshots(snapshotDir, retain);
  return dest;
}

/// Renames [from] to [to], retrying briefly: on Windows a scanner that opened
/// the freshly written file (antivirus, indexing) makes the move fail with a
/// sharing violation until it lets go.
Future<void> _renameWithRetry(File from, File to) async {
  for (var attempt = 1; ; attempt++) {
    try {
      await from.rename(to.path);
      return;
    } on FileSystemException {
      // diagnostics: silent — retried, then rethrown to the snapshot failure.
      if (attempt == _checkpointAttempts) rethrow;
      await Future<void>.delayed(_checkpointRetryDelay);
    }
  }
}

/// Suffix of a snapshot still being copied; see [snapshotBeforeMigrate].
const String _partialSuffix = '.partial';

/// Deletes copies an interrupted [snapshotBeforeMigrate] left in [dir].
Future<void> _removePartialCopies(Directory dir) async {
  for (final entry in dir.listSync(followLinks: false)) {
    final name = p.basename(entry.path);
    if (entry is File &&
        name.startsWith(_snapshotPrefix) &&
        name.endsWith('$_snapshotSuffix$_partialSuffix')) {
      try {
        await entry.delete();
      } on FileSystemException {
        // diagnostics: silent — a leftover partial copy is never read.
      }
    }
  }
}

DateTime _utcNow() => DateTime.now().toUtc();

/// Whether a `wal_checkpoint(TRUNCATE)` result row (`busy`, `log`,
/// `checkpointed`) leaves every committed transaction in the main database
/// file: either it finished (`busy` 0), or every frame in the WAL was copied
/// back and only the WAL's reset was blocked. A row of -1s means the
/// checkpoint could not run at all, so nothing is known to be copied.
@visibleForTesting
bool checkpointLeftMainFileComplete({
  required int busy,
  required int log,
  required int checkpointed,
}) => busy == 0 || (log >= 0 && checkpointed == log);

/// How many times [_checkpoint] tries before giving up on a busy WAL.
const int _checkpointAttempts = 5;

/// The pause between [_checkpoint]'s attempts.
const Duration _checkpointRetryDelay = Duration(milliseconds: 100);

/// Checkpoints (and truncates) the WAL so all committed data lives in the main
/// database file, making a plain file copy a complete snapshot.
///
/// The pragma does not throw when another connection is in the way: a reader
/// whose read transaction began before the newest commits stops the checkpoint
/// short of them, and the pragma reports that only in its result row
/// (`busy, log, checkpointed`): `busy` is 1 and fewer frames were checkpointed
/// than the WAL holds. Copying the main file then would miss those commits
/// without any error. So the row is read, the checkpoint is retried briefly
/// (yielding between attempts, so the loading screen keeps painting), and a
/// WAL still incomplete after that throws [SnapshotDatabaseInUse], so the
/// caller fails closed instead.
///
/// `busy` alone is too strict: TRUNCATE also reports it when every frame is
/// already in the main file and only the reset of the WAL was blocked (a
/// reader at the newest snapshot, or a writer with nothing committed yet).
/// That main file is complete, so `log == checkpointed` is accepted too.
///
/// A database not in WAL mode reports `0, -1, -1` and has nothing to fold in.
Future<void> _checkpoint(String path) async {
  final db = sql.sqlite3.open(path);
  try {
    for (var attempt = 1; ; attempt++) {
      final row = db.select('PRAGMA wal_checkpoint(TRUNCATE)').first.values;
      if (checkpointLeftMainFileComplete(
        busy: row[0] as int,
        log: row[1] as int,
        checkpointed: row[2] as int,
      )) {
        return;
      }
      if (attempt == _checkpointAttempts) {
        throw SnapshotDatabaseInUse(path);
      }
      await Future<void>.delayed(_checkpointRetryDelay);
    }
  } finally {
    db.close();
  }
}

/// An exclusive SQLite lock on the legacy database, held from the in-use
/// check until it is deleted (or the move gives up), so no other connection,
/// in this process or another, can read or write it in between.
///
/// [acquire] checkpoints the WAL and requires it not busy (a reader pins it),
/// sets `locking_mode = EXCLUSIVE`, takes a WAL database out of WAL mode
/// (`journal_mode = DELETE`, which SQLite refuses while any other connection,
/// even an idle one, has the file open), then opens `BEGIN EXCLUSIVE`. From
/// then on every other connection gets SQLITE_BUSY. A rollback-journal
/// database (from a build before WAL) is not probed for idle connections: one
/// holds no lock, so it cannot be seen; it is still locked out from here on.
///
/// The copy goes through [_raf], opened after the lock and closed only after
/// the connection: POSIX record locks are per process, and closing any other
/// descriptor on the file would release SQLite's.
class _LegacyHold {
  _LegacyHold._(this._file, this._db, this._wasWal, this._raf);

  final File _file;
  final bool _wasWal;
  sql.Database? _db;
  RandomAccessFile? _raf;

  static Future<_LegacyHold> acquire(File file) async {
    final db = sql.sqlite3.open(file.path);
    final bool wasWal;
    try {
      final row = db.select('PRAGMA wal_checkpoint(TRUNCATE)').first;
      if (row.values.first != 0) {
        throw FileSystemException(
          'WAL checkpoint is blocked (database busy)',
          file.path,
        );
      }
      wasWal = _journalMode(db) == 'wal';
      db.execute('PRAGMA locking_mode = EXCLUSIVE');
      if (wasWal) {
        db.execute('PRAGMA journal_mode = DELETE');
        if (_journalMode(db) != 'delete') {
          throw FileSystemException(
            'database is open in another connection (cannot leave WAL mode)',
            file.path,
          );
        }
      }
      db.execute('BEGIN EXCLUSIVE');
    } on Object {
      // diagnostics: silent — rethrown; the caller reports moveFailed.
      db.close();
      rethrow;
    }
    final RandomAccessFile raf;
    try {
      raf = await file.open();
    } on Object {
      // diagnostics: silent — rethrown; the caller reports moveFailed.
      db
        ..execute('ROLLBACK')
        ..close();
      rethrow;
    }
    return _LegacyHold._(file, db, wasWal, raf);
  }

  /// Copies the held database file to [to] through the held handle.
  Future<void> copyTo(File to) async {
    final from = _raf!;
    await from.setPosition(0);
    final out = await to.open(mode: FileMode.write);
    try {
      final buffer = Uint8List(1 << 20);
      while (true) {
        final read = await from.readInto(buffer);
        if (read == 0) break;
        await out.writeFrom(buffer, 0, read);
      }
    } finally {
      await out.close();
    }
  }

  /// Ends the transaction and closes the connection, then the copy handle.
  /// If the file is still there (the move gave up) it is put back in WAL mode
  /// when it was found in it. Idempotent; never throws.
  Future<void> release() async {
    final db = _db;
    final raf = _raf;
    _db = null;
    _raf = null;
    if (db != null) {
      try {
        db.execute('ROLLBACK');
        if (_wasWal && _file.existsSync()) {
          db.execute('PRAGMA journal_mode = WAL');
        }
      } on Object {
        // diagnostics: silent — best effort; drift's setup re-enables WAL on
        // the next open.
      } finally {
        db.close();
      }
    }
    try {
      await raf?.close();
    } on Object {
      // diagnostics: silent — a read-only handle; nothing to flush.
    }
  }
}

String _journalMode(sql.Database db) =>
    '${db.select('PRAGMA journal_mode').single.values.single}'.toLowerCase();

/// Filename-safe, lexicographically-sortable UTC timestamp with microsecond
/// resolution (`YYYYMMDDTHHMMSSmmmuuuZ`).
String _formatTimestamp(DateTime t) {
  final u = t.toUtc();
  String two(int n) => n.toString().padLeft(2, '0');
  String three(int n) => n.toString().padLeft(3, '0');
  final year = u.year.toString().padLeft(4, '0');
  return '$year${two(u.month)}${two(u.day)}T'
      '${two(u.hour)}${two(u.minute)}${two(u.second)}'
      '${three(u.millisecond)}${three(u.microsecond)}Z';
}

/// Any automatic snapshot, pinned or not: what relocation moves.
bool _isSnapshot(String basename) =>
    basename.startsWith(_snapshotPrefix) && basename.endsWith(_snapshotSuffix);

bool _isPinned(String basename) =>
    _isSnapshot(basename) && basename.endsWith(_pinnedSuffix);

/// [file] with its pinned marker removed (itself when not pinned).
File _unpinnedName(File file) {
  final name = p.basename(file.path);
  if (!name.endsWith(_pinnedSuffix)) return file;
  return File(
    p.join(
      file.parent.path,
      '${name.substring(0, name.length - _pinnedSuffix.length)}'
      '$_snapshotSuffix',
    ),
  );
}

List<File> _pinnedSnapshots(Directory dir) => [
  if (dir.existsSync())
    for (final entry in dir.listSync(followLinks: false))
      if (entry is File && _isPinned(p.basename(entry.path))) entry,
];

/// Whether [dir] already holds a pinned snapshot. A directory that exists but
/// cannot be listed reads as holding one, so no pin is asked for: a pin there
/// could never be found again, by this check or by a release. (The snapshot
/// itself then fails closed, as [snapshotBeforeMigrate] lists [dir] too.)
Future<bool> _hasPinnedSnapshot(Directory dir) async {
  try {
    return _pinnedSnapshots(dir).isNotEmpty;
  } on FileSystemException {
    // diagnostics: silent — the snapshot's own listing reports the failure.
    return true;
  }
}

/// Releases the snapshot pinned for a one-time repair debt in [snapshotDir],
/// once that debt has cleared: the app calls this after `ensureMigrated`
/// succeeds. See [runMigrationPreflight]. Best effort; never throws a
/// [FileSystemException].
Future<void> releaseRepairSnapshotPin({
  required Directory snapshotDir,
  int retain = kDefaultSnapshotRetention,
}) => _releasePinnedSnapshot(snapshotDir, retain);

/// Moves every pinned snapshot in [dir] into the ordinary rotation and prunes
/// it to [retain]. Best effort: this runs on every ordinary launch, which must
/// not fail over a backup folder, and a pin that stays only keeps one copy.
Future<void> _releasePinnedSnapshot(Directory dir, int retain) async {
  try {
    final pinned = _pinnedSnapshots(dir);
    if (pinned.isEmpty) return;
    for (final file in pinned) {
      // [snapshotBeforeMigrate] never pins a name whose unpinned form exists,
      // but a copy placed by hand could still collide: never overwrite it.
      final released = _unpinnedName(file);
      final stem = released.path.substring(
        0,
        released.path.length - _snapshotSuffix.length,
      );
      var dest = released;
      for (var n = 1; dest.existsSync(); n++) {
        dest = File('$stem-released$n$_snapshotSuffix');
      }
      await file.rename(dest.path);
      // Count it as new, so the clean copy outlives the moment its repair
      // first completes. If this fails the copy keeps its own, older time and
      // ages out with the rotation as any ordinary copy does.
      try {
        await dest.setLastModified(DateTime.now());
      } on FileSystemException {
        // diagnostics: silent — only the copy's place in the rotation.
      }
    }
    await _pruneSnapshots(dir, retain);
  } on FileSystemException {
    // diagnostics: silent — best effort; a pin whose rename failed is
    // retried by the next release.
  }
}

/// Deletes the oldest snapshots so at most [retain] remain, leaving a pinned
/// snapshot alone (it is outside the count). Ordering is by
/// modified time, with the (lexicographically sortable, timestamped) filename
/// as a deterministic tie-breaker so coarse-resolution filesystems that give
/// several snapshots the same mtime never prune out of order.
Future<void> _pruneSnapshots(Directory dir, int retain) async {
  if (retain < 0) return;
  final snapshots = <(File, DateTime)>[];
  await for (final entry in dir.list()) {
    final name = p.basename(entry.path);
    if (entry is File && _isSnapshot(name) && !_isPinned(name)) {
      snapshots.add((entry, (await entry.stat()).modified));
    }
  }
  if (snapshots.length <= retain) return;
  // Oldest first, by mtime, so recency order is correct even when snapshots
  // span multiple `fromVersion`s. A just-written copy is among the newest; a
  // released pin is stamped with the time of its release.
  snapshots.sort((a, b) {
    final byMtime = a.$2.compareTo(b.$2);
    if (byMtime != 0) return byMtime;
    return p.basename(a.$1.path).compareTo(p.basename(b.$1.path));
  });
  for (final (file, _) in snapshots.take(snapshots.length - retain)) {
    try {
      await file.delete();
    } on FileSystemException {
      // diagnostics: silent — best-effort pruning; a snapshot we couldn't
      // delete is harmless.
    }
  }
}

/// Result of [performBackUpAndReset] — either the snapshot succeeded and the
/// wipe can proceed, or it failed and the database must be left untouched.
sealed class BackUpAndResetResult {
  const BackUpAndResetResult();
}

/// The pre-reset snapshot was written successfully. The caller may proceed with
/// the wipe (after any confirmation UI). [snapshotFile] is the written file.
/// [diagnosticLogFile] is the accompanying log written beside the backup; may
/// be `null` if writing the log failed (non-blocking — the snapshot is the
/// load-bearing artefact).
final class BackUpReady extends BackUpAndResetResult {
  const BackUpReady(this.snapshotFile, {this.diagnosticLogFile});
  final File snapshotFile;
  final File? diagnosticLogFile;
}

/// The pre-reset snapshot could not be written. The database must NOT be wiped.
/// [cause] is the classified failure for use in the UI.
final class BackUpFailed extends BackUpAndResetResult {
  const BackUpFailed({required this.cause, required this.error});
  final SnapshotFailureCause cause;

  /// The underlying error, for diagnostics/logging — never surfaced raw.
  final Object error;
}

/// Fail-closed pre-reset backup: attempts to snapshot [dbFile] into
/// [snapshotDir] before any wipe, then writes an accompanying diagnostic log.
///
/// Returns [BackUpReady] if the snapshot succeeded, or [BackUpFailed] if it
/// did not. The caller **must not wipe** when [BackUpFailed] is returned.
///
/// A diagnostic log (plain text, schema/version metadata only — no user
/// content, no filesystem paths) is written beside the backup when possible.
/// Log failure is non-blocking: [BackUpReady.diagnosticLogFile] is `null` when
/// writing it failed, but the reset may still proceed.
///
/// Privacy: the diagnostic log contains only non-personal technical metadata
/// (schema version, floor, app version, platform, timestamp). It is intended
/// to be shared with support alongside the backup — egress: shareable,
/// subject: none, DPV term: nonPersonal. No user-authored content, no
/// filesystem paths, no personally identifiable information.
///
/// [snapshotWriter] is injectable so tests can inject a failing writer without
/// touching the filesystem; the production default is [snapshotBeforeMigrate].
///
/// This is the testable core of `_backUpAndReset` in `main.dart`: the Flutter
/// layer handles dialogs and navigation; this function owns the fail-closed
/// invariant.
Future<BackUpAndResetResult> performBackUpAndReset({
  required File dbFile,
  required Directory snapshotDir,
  required int fileVersion,
  required String appVersion,
  required String platform,
  String? bridgeTag,
  Future<File> Function({
    required File dbFile,
    required Directory snapshotDir,
    required int fromVersion,
    required DateTime timestamp,
  })?
  snapshotWriter,
}) async {
  final writer = snapshotWriter ?? snapshotBeforeMigrate;
  final now = DateTime.now().toUtc();
  final File snapshot;
  try {
    snapshot = await writer(
      dbFile: dbFile,
      snapshotDir: snapshotDir,
      fromVersion: fileVersion,
      timestamp: now,
    );
  } on Object catch (error) {
    // diagnostics: silent — snapshot write failed; returns BackUpFailed to caller (bootstrap infrastructure, not UI).
    return BackUpFailed(cause: classifySnapshotFailure(error), error: error);
  }

  // Snapshot succeeded. Attempt to write an accompanying diagnostic log.
  // A log failure is non-blocking: the backup is the load-bearing artefact.
  File? logFile;
  try {
    logFile = await _writeDiagnosticLog(
      snapshotDir: snapshotDir,
      timestamp: now,
      fileVersion: fileVersion,
      appVersion: appVersion,
      platform: platform,
      bridgeTag: bridgeTag,
    );
  } on Object {
    // diagnostics: silent — non-fatal: proceed without a log file.
  }

  return BackUpReady(snapshot, diagnosticLogFile: logFile);
}

/// Writes a plain-text diagnostic log file beside the backup. Contains only
/// non-personal technical metadata — no user content, no filesystem paths.
///
/// File name: `compendium-reset-diagnostics-<timestamp>.txt`
Future<File> _writeDiagnosticLog({
  required Directory snapshotDir,
  required DateTime timestamp,
  required int fileVersion,
  required String appVersion,
  required String platform,
  String? bridgeTag,
}) async {
  await snapshotDir.create(recursive: true);
  final ts = _formatTimestamp(timestamp);
  final file = File(
    p.join(snapshotDir.path, 'compendium-reset-diagnostics-$ts.txt'),
  );
  final buffer = StringBuffer()
    ..writeln('Caller\'s Compendium — below-floor reset diagnostics')
    ..writeln('Generated: ${timestamp.toIso8601String()}')
    ..writeln('App version: $appVersion')
    ..writeln('Platform: $platform')
    ..writeln('Database schema version: $fileVersion')
    ..writeln('Minimum supported schema version: $kMinSupportedSchemaVersion')
    ..writeln('Bridge release: ${bridgeTag ?? 'none'}');
  await file.writeAsString(buffer.toString(), flush: true);
  return file;
}

/// Result of [performReset] — either the database was deleted and the app can
/// reopen a fresh one, or deletion failed and the database file is intact.
sealed class ResetResult {
  const ResetResult();
}

/// The database file was deleted successfully. The caller should reopen a fresh
/// database and restart the bootstrap sequence.
final class ResetComplete extends ResetResult {
  const ResetComplete();
}

/// The database file could not be deleted. The file is still present; the
/// caller should reopen the original database so the app returns to a usable
/// state (it will show the recovery screen again).
final class ResetFailed extends ResetResult {
  const ResetFailed(this.error);
  final Object error;
}

/// Deletes [dbFile] and its WAL/SHM sidecar files.
///
/// Returns [ResetComplete] if [dbFile] was deleted, or [ResetFailed] if the
/// deletion threw. The database must be closed by the caller **before** this
/// is called; [dbFile] is closed by the time [performReset] is invoked.
///
/// WAL/SHM sidecar deletion is best-effort: a failure there is caught and
/// ignored because the load-bearing step is the main file.
///
/// [dbDeleter] is injectable so tests can inject a failing deleter without
/// touching the real filesystem; the production default deletes via [File].
Future<ResetResult> performReset({
  required File dbFile,
  Future<void> Function(File file)? dbDeleter,
}) async {
  final deleter = dbDeleter ?? (file) => file.delete();
  try {
    if (await dbFile.exists()) {
      await deleter(dbFile);
    }
  } on Object catch (error) {
    // diagnostics: silent — DB file deletion failed; returns ResetFailed to caller (bootstrap infrastructure, not UI).
    return ResetFailed(error);
  }
  // WAL/SHM sidecars: best-effort, non-load-bearing.
  for (final suffix in ['-wal', '-shm']) {
    final sidecar = File('${dbFile.path}$suffix');
    if (await sidecar.exists()) {
      try {
        await sidecar.delete();
      } on FileSystemException {
        // diagnostics: silent — best-effort: a stale sidecar is harmless once
        // the main file is gone.
      }
    }
  }
  return const ResetComplete();
}
