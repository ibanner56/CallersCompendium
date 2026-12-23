/// App-layer controller that owns the update-check preferences and the latest
/// check result, backed by the free-form [SettingsRepository] (F2 — the same
/// store every other setting uses). Mirrors [CustomThemesController]: a
/// [ChangeNotifier] loaded once at bootstrap, mutated from Settings, and
/// exposed to the tree via an `UpdateScope`.
///
/// The pure comparison/parse/selection logic lives in the `update/` model
/// files; this controller only holds state, persists prefs, and calls
/// [UpdateService]. Honors the ADR-002 §5 privacy contract: auto-check is
/// opt-in (default off), the banner is gated by a stored dismissed version, and
/// the automatic check's failures are silent (the manual check reports them
/// in its status line).
///
/// It also keeps the running build's announced end-of-life date
/// ([retirementNotice]): found by whichever check runs (manual, or the opt-in
/// auto-check), cached on the device so it survives restarts and offline
/// launches, and cleared once an authenticated manifest stops announcing it.
library;

import 'dart:async';
import 'dart:io';

import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../app_metadata.dart';
import '../diagnostics/error_log.dart';
import 'artifact_destination.dart';
import 'artifact_downloader.dart';
import 'artifact_handoff.dart';
import 'artifact_verifier.dart';
import 'current_platform.dart';
import 'install_kind.dart';
import 'semver.dart';
import 'update_config.dart';
import 'update_manifest.dart';
import 'update_service.dart';
import 'update_temp_sweep.dart';

/// The state of the manual "Check for updates" action, surfaced as inline
/// status text in Settings (never an error dialog — ADR-002 §5).
enum UpdateCheckStatus {
  /// No check has run yet this session.
  idle,

  /// A check is in flight.
  checking,

  /// A check completed and found no newer version. The *automatic* check also
  /// only reaches here by reading a manifest. A failed *automatic* check leaves
  /// the status as it was, silently (ADR-002 §5, erratum 2026-10-29); the
  /// manual check reports a failure as [couldNotCheck] or [newerFormat].
  noUpdate,

  /// A check found a strictly-newer version (the banner is now eligible).
  updateAvailable,

  /// A **manual** check could not read the manifest: offline, unreachable,
  /// unsigned or tampered, or malformed. Says nothing about whether an update
  /// exists.
  couldNotCheck,

  /// A **manual** check fetched an authentic manifest in a format this build
  /// cannot read, which means a newer release exists. There is no artifact or
  /// banner to offer — the Releases page is the way forward.
  newerFormat,
}

/// The state of the desktop assisted-download flow (ADR-002 "Stage 1.5"):
/// download → mandatory sha256 verify → OS-handoff. Surfaced by the banner and
/// Settings so the user sees progress and — unlike the silent check — a clear
/// error on failure.
enum AssistedDownloadStatus {
  /// No download has been started (or a terminal state was cleared by a fresh
  /// check).
  idle,

  /// The artifact is streaming to a temp file.
  downloading,

  /// The download finished and its sha256 is being verified.
  verifying,

  /// Verification passed; the verified file is being handed to the OS installer.
  handingOff,

  /// A verified macOS disk image awaits the user's decision to update and quit.
  awaitingMacosInstall,

  /// The OS-handoff succeeded — the user finishes installing from here. On
  /// macOS and Windows the installer was launched; on Linux it was revealed in
  /// the file manager for the user to run (see [UpdateController.handoffResult]).
  completed,

  /// The download, verification, or handoff failed. [UpdateController.downloadFailure]
  /// says why; a verification failure has already deleted the file.
  failed,

  /// The user cancelled an in-flight download.
  cancelled,
}

/// Why an assisted download ended in [AssistedDownloadStatus.failed].
///
/// A discriminator, not a message: the controller is locale-free, so it records
/// the reason and the presentation layer localizes it
/// (`update_failure_labels.dart`), like `UrlFetchFailureReason` for imports.
enum UpdateDownloadFailure {
  /// No folder could be prepared to receive the file, or (off macOS) something
  /// already sat at the app-chosen download path.
  destinationUnavailable,

  /// macOS only: the path chosen in the Save panel holds something the app
  /// will not replace — a folder, a symbolic link, or a file it could not
  /// delete. A Finder alias is a regular file and is replaced like one.
  destinationOccupied,

  /// The file's size did not match the manifest; it was deleted.
  incomplete,

  /// The download URL's host was refused.
  refusedHost,

  /// The transfer failed (network or another transport error).
  unreachable,

  /// The server answered with an error status (404, 5xx, ...).
  serverError,

  /// The disk filled up while the file was being written.
  diskFull,

  /// The file could not be created or written: the location is not writable.
  unwritable,

  /// The sha256 check failed; the file was deleted.
  checksumMismatch,

  /// The verified file could not be handed to the operating system.
  handoffFailed,

  /// An unexpected error interrupted the install step.
  installFailed,
}

/// An announced end of support for the running build (ADR-002 §2
/// `retirements`).
class RetirementNotice {
  const RetirementNotice({required this.endOfLife, required this.isPast});

  /// The announced end-of-life day — a UTC-midnight calendar date; display it
  /// as a date, never convert it as an instant.
  final DateTime endOfLife;

  /// Whether that day has arrived on the device's local calendar. The notice
  /// is worded as a deadline before it and as a lapse from it on.
  final bool isPast;
}

/// Owns update prefs + the latest check result.
class UpdateController extends ChangeNotifier {
  UpdateController(
    this._settings, {
    UpdateService? service,
    SemVer? currentVersion,
    UpdatePlatform? platform,
    UpdateArch? arch,
    InstallKind? installKind,
    ArtifactDownloader? downloader,
    ArtifactVerifier? verifier,
    ArtifactHandoff? handoff,
    ArtifactDestinationPicker? macosDestinationPicker,
    Future<Directory> Function()? temporaryDirectoryProvider,
    Iterable<String> Function()? runningExecutablePathsProvider,
    this.onMacosShutdown,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now,
       _service = service ?? UpdateService(),
       currentVersion =
           currentVersion ??
           (SemVer.tryParse(kUpdaterVersion) ??
               const SemVer(major: 0, minor: 0, patch: 0)),
       _platform = platform ?? currentUpdatePlatform(),
       _arch = arch ?? currentUpdateArch(),
       // Detection reads the real process, so it only means something for the
       // real platform: a test that fakes [platform] gets the standard channel
       // unless it names an [installKind].
       installKind =
           installKind ??
           (platform == null
               ? detectInstallKind(platform: currentUpdatePlatform())
               : InstallKind.standard),
       _downloader = downloader ?? downloadArtifact,
       _verifier = verifier ?? verifyArtifactSha256,
       _handoff = handoff ?? handoffArtifactToOs,
       _macosDestinationPicker =
           macosDestinationPicker ?? pickMacosArtifactDestination,
       _temporaryDirectoryProvider =
           temporaryDirectoryProvider ?? getTemporaryDirectory,
       _runningExecutablePaths =
           runningExecutablePathsProvider ?? runningExecutablePaths;

  final SettingsRepository _settings;
  final UpdateService _service;

  /// The assisted-download seams (ADR-002 "Stage 1.5"), all injectable so the
  /// flow is unit-testable without a real network, disk hash, or OS launch.
  final ArtifactDownloader _downloader;
  final ArtifactVerifier _verifier;
  final ArtifactHandoff _handoff;
  final ArtifactDestinationPicker _macosDestinationPicker;
  final Future<Directory> Function() _temporaryDirectoryProvider;
  final Iterable<String> Function() _runningExecutablePaths;
  final Future<void> Function()? onMacosShutdown;
  final DateTime Function() _clock;

  /// The running release identity (parsed from [kUpdaterVersion]) that manifest
  /// versions are compared against.
  final SemVer currentVersion;

  final UpdatePlatform _platform;
  final UpdateArch _arch;

  /// How this copy was installed (PLAT-5, PLAT-6). A [InstallKind.store] copy
  /// is never offered an update (it reads an end-of-support date only); a [InstallKind.portable] copy checks but is pointed at the
  /// release instead of being handed an installer it cannot use.
  final InstallKind installKind;

  /// Whether this copy is ever offered an update. A store copy is updated by
  /// its store, so it is not: its check reads the release information for an
  /// end-of-support date only (maintainer decision, 2026-10-30).
  bool get offersUpdates => installKind != InstallKind.store;

  /// Where the end-of-support "Get update" action goes on a store copy: its
  /// store listing, or TestFlight for an iOS beta. `null` on every other
  /// copy, which opens the release.
  String? get storeListingUrl => installKind == InstallKind.store
      ? storeListingUrlFor(_platform, isBeta: currentVersion.isPreRelease)
      : null;

  bool _betaChannel = false;
  bool _autoCheck = false;
  SemVer? _dismissedVersion;
  UpdateAvailable? _available;
  UpdateCheckStatus _status = UpdateCheckStatus.idle;
  DateTime? _endOfLife;
  bool _retirementHidden = false;

  AssistedDownloadStatus _downloadStatus = AssistedDownloadStatus.idle;
  DownloadProgress? _downloadProgress;
  UpdateDownloadFailure? _downloadFailure;
  HandoffResult? _handoffResult;
  File? _pendingMacosArtifact;
  DownloadCancelToken? _cancelToken;
  int _lastNotifiedProgressTick = -1;

  /// Whether the user has opted into the beta channel (default off → stable).
  bool get betaChannel => _betaChannel;

  /// Whether the automatic background check is enabled (default off).
  bool get autoCheck => _autoCheck;

  /// The channel the check fetches, derived from [betaChannel]. A store copy
  /// has no channel choice (it is never offered an update), so it reads the
  /// channel its own build was released on, whatever a beta preference stored
  /// before it was a store copy says.
  UpdateChannel get channel {
    final beta = offersUpdates ? _betaChannel : currentVersion.isPreRelease;
    return beta ? UpdateChannel.beta : UpdateChannel.stable;
  }

  /// The last version the user dismissed from the banner, or `null`.
  SemVer? get dismissedVersion => _dismissedVersion;

  /// The status of the most recent manual check.
  UpdateCheckStatus get status => _status;

  /// The most recent found update, ungated by the dismissed version — used by
  /// Settings to name the available version even if the banner is suppressed.
  /// The banner itself uses [bannerUpdate], which applies the dismissed gate.
  UpdateAvailable? get foundUpdate => _available;

  /// The update the banner should show, or `null`. Applies the dismissed-version
  /// gate: a found update is shown only while it is **strictly newer** than the
  /// dismissed version, so a dismissed version never reappears until a newer one
  /// is published (ADR-002 §5).
  UpdateAvailable? get bannerUpdate {
    final found = _available;
    if (found == null) return null;
    final dismissed = _dismissedVersion;
    if (dismissed != null && !found.version.isNewerThan(dismissed)) return null;
    return found;
  }

  /// The end of support announced for the running build, or `null` when none
  /// is known. Not affected by [hideRetirementBanner] — Settings always shows
  /// it.
  RetirementNotice? get retirementNotice {
    final endOfLife = _endOfLife;
    if (endOfLife == null) return null;
    final now = _clock();
    final today = DateTime.utc(now.year, now.month, now.day);
    return RetirementNotice(
      endOfLife: endOfLife,
      isPast: !today.isBefore(endOfLife),
    );
  }

  /// The notice the app-wide retirement banner should show, or `null` once the
  /// user has hidden it. Hiding lasts for this session only: unlike an update,
  /// an end of support is not something the user can opt out of hearing about,
  /// so it returns on the next launch.
  RetirementNotice? get retirementBanner =>
      _retirementHidden ? null : retirementNotice;

  /// Hides the retirement banner until the app is next launched.
  void hideRetirementBanner() {
    if (_retirementHidden) return;
    _retirementHidden = true;
    notifyListeners();
  }

  /// The status of the desktop assisted-download flow.
  AssistedDownloadStatus get downloadStatus => _downloadStatus;

  /// The latest download progress snapshot while [downloadStatus] is
  /// [AssistedDownloadStatus.downloading], else `null`.
  DownloadProgress? get downloadProgress => _downloadProgress;

  /// Why the download failed when [downloadStatus] is
  /// [AssistedDownloadStatus.failed], else `null`. Deliberately a typed reason
  /// and not prose: the controller has no locale, so the UI turns it into text
  /// with `updateDownloadFailureMessage` when it is displayed.
  UpdateDownloadFailure? get downloadFailure => _downloadFailure;

  /// How the verified artifact was handed off when [downloadStatus] is
  /// [AssistedDownloadStatus.completed] — [HandoffResult.launched] on macOS and
  /// Windows, [HandoffResult.revealed] on Linux — so the UI can instruct the
  /// user accurately (open vs. run-it-yourself). `null` before completion.
  HandoffResult? get handoffResult => _handoffResult;

  /// Whether a verified macOS disk image awaits user approval to mount and quit.
  bool get isAwaitingMacosInstall =>
      _downloadStatus == AssistedDownloadStatus.awaitingMacosInstall &&
      _pendingMacosArtifact != null;

  /// Whether an assisted download/verify/handoff is currently in flight (so the
  /// UI shows progress + a cancel affordance and suppresses a second start).
  bool get isDownloadInFlight =>
      _downloadStatus == AssistedDownloadStatus.downloading ||
      _downloadStatus == AssistedDownloadStatus.verifying ||
      _downloadStatus == AssistedDownloadStatus.handingOff;

  /// The artifact the assisted-download flow would fetch, or `null` when the
  /// flow is unavailable: only on **desktop** (ADR-002 "Stage 1.5" is
  /// desktop-only; mobile stays a link) and only when the found update actually
  /// carries an artifact for this platform/arch. The banner/Settings offer
  /// "Download & install" exactly when this is non-null.
  UpdateArtifact? get downloadableArtifact {
    if (!isDesktopUpdatePlatform(_platform)) return null;
    // A portable copy cannot take the installer the manifest names.
    if (installKind != InstallKind.standard) return null;
    return _available?.artifact;
  }

  /// Whether the "Download & install" affordance should be offered.
  bool get canAssistDownload => downloadableArtifact != null;

  /// Runs the desktop assisted-download flow for the found update's artifact:
  /// stream it to a temp file → **mandatory sha256 verification** → OS-handoff.
  ///
  /// On macOS, verification ends at [AssistedDownloadStatus.awaitingMacosInstall]
  /// until [installPendingMacosUpdate] receives explicit approval.
  /// A concurrent call is ignored while one is in flight. Never throws — every
  /// failure resolves to [AssistedDownloadStatus.failed] with a user-facing
  /// [downloadFailure] (a verification mismatch also deletes the file). This is
  /// deliberately **not** a silent no-op like the automatic check: it is a security gate
  /// (ADR-002 §6, "Stage 1.5").
  Future<void> startAssistedDownload() async {
    if (isDownloadInFlight || isAwaitingMacosInstall) return;
    final artifact = downloadableArtifact;
    if (artifact == null) return;

    final token = DownloadCancelToken();
    _cancelToken = token;
    _downloadFailure = null;
    _downloadProgress = null;
    _handoffResult = null;
    _lastNotifiedProgressTick = -1;
    _downloadStatus = AssistedDownloadStatus.downloading;
    notifyListeners();

    Directory? downloadDir;
    late final File destination;
    var usesTemporaryDirectory = false;
    try {
      if (_platform == UpdatePlatform.macos) {
        // A sandboxed macOS app must obtain this path through a user-initiated
        // Save As panel. Writing first into the app container gives the image a
        // hard quarantine flag ("created without user consent"), which prevents
        // Gatekeeper from launching the installed application.
        final selected = await _macosDestinationPicker(artifact);
        // A cancel pressed while the panel was open wins: return before the
        // chosen path is touched, so a file the user just confirmed replacing
        // is not deleted for a download that will never run.
        if (selected == null || token.isCancelled) {
          _cancelDownloadState(null);
          return;
        }
        // The downloader refuses anything already at its destination (#626).
        // The Save panel has already asked the user to confirm "Replace", so
        // a regular file here is removed first; anything else is reported as
        // occupied rather than written through or blamed on the network.
        if (!_clearMacosDestination(selected)) {
          _failDownload(UpdateDownloadFailure.destinationOccupied);
          return;
        }
        destination = selected;
      } else {
        final dir = await _temporaryDirectoryProvider();
        // A fresh, randomly-named subdirectory per attempt (issue #626): the
        // artifact is written under an unpredictable path so a local attacker
        // cannot pre-plant a symlink at a guessable location to redirect the
        // write (CWE-59/377). The downloader's own `create(exclusive: true)`
        // guard is defense-in-depth on top of this.
        downloadDir = await dir.createTemp(kUpdateTempDirPrefix);
        usesTemporaryDirectory = true;
        destination = File(
          '${downloadDir.path}/${downloadFileName(artifact.url)}',
        );
      }
    } on Object catch (error, stackTrace) {
      logCaughtError(
        error,
        stackTrace,
        source: 'update_controller.startAssistedDownload.prepareDir',
      );
      if (usesTemporaryDirectory && downloadDir != null) {
        await _deleteDirQuietly(downloadDir);
      }
      _failDownload(UpdateDownloadFailure.destinationUnavailable);
      return;
    }

    File? downloaded;
    try {
      final outcome = await _downloader(
        artifact,
        destination: destination,
        onProgress: _onDownloadProgress,
        cancelToken: token,
      );

      if (token.isCancelled || outcome.kind == DownloadResultKind.cancelled) {
        _cancelDownloadState(outcome.file);
        if (usesTemporaryDirectory) {
          await _deleteDownloadDir(downloadDir!, outcome);
        }
        return;
      }
      if (!outcome.isSuccess || outcome.file == null) {
        final failure = _downloadFailureFor(outcome.kind);
        _logDownloadFailure(failure, outcome);
        _failDownload(failure);
        if (usesTemporaryDirectory) {
          await _deleteDownloadDir(downloadDir!, outcome);
        }
        return;
      }
      final file = outcome.file!;
      downloaded = file;

      _downloadStatus = AssistedDownloadStatus.verifying;
      _downloadProgress = null;
      notifyListeners();

      final verified = await _verifier(file, artifact.sha256);
      if (token.isCancelled) {
        _cancelDownloadState(file);
        if (usesTemporaryDirectory) await _deleteDirQuietly(downloadDir!);
        return;
      }
      if (!verified) {
        await _deleteQuietly(file);
        if (usesTemporaryDirectory) await _deleteDirQuietly(downloadDir!);
        _failDownload(UpdateDownloadFailure.checksumMismatch);
        return;
      }

      if (_platform == UpdatePlatform.macos) {
        _pendingMacosArtifact = file;
        _downloadStatus = AssistedDownloadStatus.awaitingMacosInstall;
        _downloadProgress = null;
        notifyListeners();
        return;
      }

      _downloadStatus = AssistedDownloadStatus.handingOff;
      notifyListeners();

      final handoff = await _handoff(file, _platform);
      if (handoff == HandoffResult.failed) {
        if (usesTemporaryDirectory) {
          await _deleteDirQuietly(downloadDir!);
        } else {
          await _deleteQuietly(file);
        }
        _failDownload(UpdateDownloadFailure.handoffFailed);
        return;
      }

      _handoffResult = handoff;
      _downloadStatus = AssistedDownloadStatus.completed;
      _downloadProgress = null;
      notifyListeners();
    } on Object catch (error, stackTrace) {
      // The default seams are written to fail closed (return a result, never
      // throw), but an injected seam or an unforeseen I/O error could throw.
      // Honour this method's "never throws" contract: delete any partial file
      // and surface a loud, actionable error instead of getting stuck in-flight.
      logCaughtError(
        error,
        stackTrace,
        source: 'update_controller.startAssistedDownload.install',
      );
      await _deleteQuietly(downloaded ?? destination);
      if (usesTemporaryDirectory) await _deleteDirQuietly(downloadDir!);
      _failDownload(UpdateDownloadFailure.installFailed);
    } finally {
      _cancelToken = null;
    }
  }

  /// Opens the verified pending macOS disk image and then closes the application.
  ///
  /// Does nothing unless [isAwaitingMacosInstall] is true. The disk image is
  /// never opened, and the app is never closed, before the mandatory checksum
  /// verification performed by [startAssistedDownload].
  Future<void> installPendingMacosUpdate() async {
    if (!isAwaitingMacosInstall) return;
    final file = _pendingMacosArtifact!;
    _downloadStatus = AssistedDownloadStatus.handingOff;
    notifyListeners();

    final HandoffResult handoff;
    try {
      handoff = await _handoff(file, UpdatePlatform.macos);
    } on Object catch (error, stackTrace) {
      logCaughtError(
        error,
        stackTrace,
        source: 'update_controller.installPendingMacosUpdate',
      );
      await _deleteQuietly(file);
      _pendingMacosArtifact = null;
      _failDownload(UpdateDownloadFailure.installFailed);
      return;
    }

    if (handoff == HandoffResult.failed) {
      await _deleteQuietly(file);
      _pendingMacosArtifact = null;
      _failDownload(UpdateDownloadFailure.handoffFailed);
      return;
    }

    _handoffResult = handoff;
    _pendingMacosArtifact = null;
    _downloadStatus = AssistedDownloadStatus.completed;
    _downloadProgress = null;
    notifyListeners();
    final shutdown = onMacosShutdown;
    if (shutdown != null) {
      try {
        await shutdown();
      } on Object catch (error, stackTrace) {
        logCaughtError(
          error,
          stackTrace,
          source: 'update_controller.installPendingMacosUpdate.shutdown',
        );
      }
    }
  }

  /// Requests cancellation of an in-flight assisted download. A no-op when
  /// nothing is running; the flow resolves to [AssistedDownloadStatus.cancelled]
  /// and the partial file is deleted.
  void cancelDownload() => _cancelToken?.cancel();

  /// Deletes update-download directories that earlier runs left in the temp
  /// directory and nobody has touched for [kUpdateTempDirMinAge]; see
  /// [sweepStaleUpdateTempDirs]. The app calls it once per launch, fire and
  /// forget, on every platform; only the Windows and Linux download flow makes
  /// such directories, so elsewhere it finds nothing. It needs no opt-in (it is local housekeeping and sends nothing)
  /// and never throws: a temp directory that cannot be resolved or listed just
  /// means nothing is swept.
  ///
  /// Safe next to a download: it only removes a directory whose newest file is
  /// a week old, and a download in flight keeps its file's modification time
  /// current while one that just completed is only minutes old. It also never
  /// removes the directory holding the running executable (see
  /// [runningExecutablePaths]), so a Linux AppImage the user keeps running from
  /// where it was downloaded survives however old it is.
  Future<void> sweepStaleDownloads() async {
    try {
      final dir = await _temporaryDirectoryProvider();
      await sweepStaleUpdateTempDirs(
        dir,
        now: _clock,
        inUsePaths: _runningExecutablePaths(),
      );
    } on Object {
      // diagnostics: silent — best-effort housekeeping; the temp directory
      // could not be resolved, so there is nothing to sweep.
    }
  }

  /// Clears a terminal download state (completed/failed/cancelled) back to idle
  /// so the affordance re-arms — e.g. after the user reads an error and wants to
  /// retry.
  void resetDownload() {
    if (isDownloadInFlight) return;
    _downloadStatus = AssistedDownloadStatus.idle;
    _downloadProgress = null;
    _downloadFailure = null;
    _handoffResult = null;
    _pendingMacosArtifact = null;
    notifyListeners();
  }

  void _onDownloadProgress(DownloadProgress progress) {
    _downloadProgress = progress;
    // Throttle rebuilds: notify only when the whole-percent (or, when the total
    // is unknown, each ~256 KiB) advances, so a fast stream does not spam the
    // banner/Settings with a rebuild per chunk.
    final fraction = progress.fraction;
    final tick = fraction != null
        ? (fraction * 100).floor()
        : progress.bytesReceived ~/ (256 * 1024);
    if (tick != _lastNotifiedProgressTick) {
      _lastNotifiedProgressTick = tick;
      notifyListeners();
    }
  }

  void _cancelDownloadState(File? file) {
    if (file != null) unawaited(_deleteQuietly(file));
    _downloadStatus = AssistedDownloadStatus.cancelled;
    _downloadProgress = null;
    _downloadFailure = null;
    _handoffResult = null;
    _pendingMacosArtifact = null;
    _cancelToken = null;
    notifyListeners();
  }

  void _failDownload(UpdateDownloadFailure failure) {
    _downloadStatus = AssistedDownloadStatus.failed;
    _downloadFailure = failure;
    _downloadProgress = null;
    _handoffResult = null;
    _pendingMacosArtifact = null;
    _cancelToken = null;
    notifyListeners();
  }

  /// Records a failed download in the diagnostics log. Only the typed failure,
  /// the outcome kind and an HTTP status are written: [DownloadOutcome.message]
  /// can embed the OS error text, which names the destination path.
  void _logDownloadFailure(
    UpdateDownloadFailure failure,
    DownloadOutcome outcome,
  ) {
    final status = outcome.httpStatus;
    logCaughtError(
      _UpdateDownloadError(
        '${failure.name} (${outcome.kind.name}'
        '${status == null ? '' : ', HTTP $status'})',
      ),
      null,
      source: 'update_controller.startAssistedDownload',
    );
  }

  UpdateDownloadFailure _downloadFailureFor(DownloadResultKind kind) {
    switch (kind) {
      case DownloadResultKind.sizeMismatch:
        return UpdateDownloadFailure.incomplete;
      case DownloadResultKind.refusedHost:
        return UpdateDownloadFailure.refusedHost;
      case DownloadResultKind.httpError:
        return UpdateDownloadFailure.serverError;
      case DownloadResultKind.diskFull:
        return UpdateDownloadFailure.diskFull;
      case DownloadResultKind.permissionDenied:
        return UpdateDownloadFailure.unwritable;
      case DownloadResultKind.destinationOccupied:
        // Only macOS lets the user choose another name or folder; elsewhere the
        // app picked the temp path itself, so that advice would be unusable.
        return _platform == UpdatePlatform.macos
            ? UpdateDownloadFailure.destinationOccupied
            : UpdateDownloadFailure.destinationUnavailable;
      case DownloadResultKind.networkError:
      case DownloadResultKind.success:
      case DownloadResultKind.cancelled:
        return UpdateDownloadFailure.unreachable;
    }
  }

  /// Makes [path], which the user picked and confirmed in the macOS Save
  /// panel, free for the downloader. Deletes it only when it is a **regular
  /// file**, checked without following links, so a symlink is never followed
  /// to its target and a directory is never removed. Returns `false` when
  /// something else is there or the delete fails; the path is then untouched
  /// by this method. Never used for the Windows/Linux temp-dir path, where
  /// anything already present is refused outright.
  ///
  /// Synchronous on purpose: one `lstat` and at most one `unlink` on a path
  /// the user just chose. Doing it with async I/O would add an event-loop
  /// round trip that widget tests under fake async never complete.
  bool _clearMacosDestination(File path) {
    try {
      final type = FileSystemEntity.typeSync(path.path, followLinks: false);
      if (type == FileSystemEntityType.notFound) return true;
      if (type != FileSystemEntityType.file) return false;
      path.deleteSync();
      return true;
    } on Object catch (error, stackTrace) {
      logCaughtError(
        error,
        stackTrace,
        source: 'update_controller.clearMacosDestination',
      );
      return false;
    }
  }

  Future<void> _deleteQuietly(File file) async {
    try {
      if (await file.exists()) await file.delete();
    } on Object {
      // diagnostics: silent — best-effort cleanup; the caller's own failure
      // (already logged/surfaced) is what matters, not a delete error on top
      // of it.
    }
  }

  /// Removes the per-attempt temp directory after a failed or cancelled
  /// download, and again once [DownloadOutcome.released] completes when the
  /// downloader returned with its partial file still open: on Windows that
  /// open file blocks the first removal. Each attempt's directory is unique,
  /// so the late removal cannot touch a newer download's files.
  Future<void> _deleteDownloadDir(
    Directory dir,
    DownloadOutcome outcome,
  ) async {
    await _deleteDirQuietly(dir);
    final released = outcome.released;
    if (released != null) {
      unawaited(released.then((_) => _deleteDirQuietly(dir)));
    }
  }

  /// Best-effort recursive removal of the per-attempt temp directory created
  /// in [startAssistedDownload] (issue #626). Only ever called on a
  /// non-success path — the directory (and its file) are deliberately left in
  /// place after [AssistedDownloadStatus.completed] so the user can still
  /// reach the verified artifact. [sweepStaleDownloads] removes it at a later
  /// launch.
  Future<void> _deleteDirQuietly(Directory dir) async {
    try {
      if (await dir.exists()) await dir.delete(recursive: true);
    } on Object {
      // diagnostics: silent — best-effort cleanup; the caller's own failure
      // (already logged/surfaced) is what matters, not a delete error on top
      // of it.
    }
  }

  /// Clears a terminal (or idle) download state when a fresh check result comes
  /// in, so a newly-found version re-arms the affordance. Leaves an in-flight
  /// download untouched.
  void _resetDownloadForNewResult() {
    if (isDownloadInFlight) return;
    if (_downloadStatus == AssistedDownloadStatus.idle &&
        _downloadFailure == null) {
      return;
    }
    _downloadStatus = AssistedDownloadStatus.idle;
    _downloadProgress = null;
    _downloadFailure = null;
    _handoffResult = null;
    _pendingMacosArtifact = null;
  }

  /// Loads the persisted prefs into memory. Defensive: any read failure or
  /// non-bool value falls back to the safe default (off) so startup never
  /// blocks on a settings hiccup.
  Future<void> load() async {
    final beta = await _settings
        .get(kUpdateBetaChannelKey)
        .catchError(
          (_) => null,
        ); // diagnostics: silent — beta-channel pref read failed; falls back to false.
    _betaChannel = beta is bool ? beta : false;

    final auto = await _settings
        .get(kUpdateAutoCheckKey)
        .catchError(
          (_) => null,
        ); // diagnostics: silent — auto-check pref read failed; falls back to false.
    _autoCheck = auto is bool ? auto : false;

    final dismissed = await _settings
        .get(kUpdateDismissedVersionKey)
        .catchError(
          (_) => null,
        ); // diagnostics: silent — dismissed-version pref read failed; falls back to null.
    _dismissedVersion = dismissed is String ? SemVer.tryParse(dismissed) : null;

    final retirement = await _settings
        .get(kUpdateRetirementNoticeKey)
        .catchError(
          (_) => null,
        ); // diagnostics: silent — cached retirement read failed; the next check re-finds it.
    _endOfLife = _cachedEndOfLife(retirement);
    if (retirement != null && _endOfLife == null) {
      // A notice cached by a build the user has since updated away from (or a
      // malformed one): nothing will ever read it again, so drop it.
      await _settings
          .remove(kUpdateRetirementNoticeKey, permanent: true)
          .catchError(
            (_) {},
          ); // diagnostics: silent — best-effort cleanup of an ignored cache row.
    }

    notifyListeners();
  }

  /// The end-of-life date in a cached notice, or `null` when [stored] is not a
  /// well-formed notice **for the running build**. A notice cached by an older
  /// build is ignored rather than trusted: the user has since updated, and the
  /// new build learns its own date from its next check.
  DateTime? _cachedEndOfLife(Object? stored) {
    if (stored is! Map) return null;
    final build = stored['build'];
    final date = stored['endOfLife'];
    if (build is! String || date is! String) return null;
    if (SemVer.tryParse(build) != currentVersion) return null;
    return UpdateRetirement.parseDate(date);
  }

  /// Records the end-of-life date an authenticated manifest announced for the
  /// running build — or, when it announced none, forgets any cached one (the
  /// maintainer withdrew or postponed it).
  Future<void> _applyEndOfLife(DateTime? endOfLife) async {
    if (endOfLife == _endOfLife) return;
    _endOfLife = endOfLife;
    notifyListeners();
    try {
      if (endOfLife == null) {
        await _settings.remove(kUpdateRetirementNoticeKey, permanent: true);
      } else {
        await _settings.set(kUpdateRetirementNoticeKey, {
          'build': currentVersion.toString(),
          'endOfLife': _isoDate(endOfLife),
        });
      }
    } on Object catch (error, stackTrace) {
      // The in-memory notice is already right for this session; only the
      // offline carry-over to the next launch is lost.
      logCaughtError(
        error,
        stackTrace,
        source: 'update_controller.applyEndOfLife',
      );
    }
  }

  static String _isoDate(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  /// Runs a check now (the manual "Check for updates" action, available on
  /// every build but a store one, which does nothing: [offersUpdates]).
  /// Concurrent presses are ignored while one is in flight. Never
  /// throws — a failure resolves to [UpdateCheckStatus.couldNotCheck] or, for
  /// an authentic manifest this build cannot read,
  /// [UpdateCheckStatus.newerFormat].
  Future<void> checkNow() =>
      offersUpdates ? _check(manual: true) : Future.value();

  Future<void> _check({required bool manual}) async {
    if (_status == UpdateCheckStatus.checking) return;
    // What the status line said before this check, for an automatic check that
    // fails: it must leave the line as it found it, not claim "No update found".
    final statusBefore = _status;
    _status = UpdateCheckStatus.checking;
    notifyListeners();

    final requestedChannel = channel;
    final outcome = await _service.checkManifest(
      channel: requestedChannel,
      currentVersion: currentVersion,
      platform: _platform,
      arch: _arch,
    );

    // The user switched channels while this check was in flight — the result
    // belongs to the old channel, so drop all of it (setBetaChannel already
    // reset the state for the new channel). That includes its end-of-life
    // date: a beta release refreshes only beta.json, so the two channels can
    // carry different retirement lists, and a late answer from the old one
    // could resurrect a withdrawn date over the channel the user now reads.
    if (requestedChannel != channel) return;

    // A failed check leaves the cached notice alone: being offline is
    // not evidence that the announcement was withdrawn.
    final checked = switch (outcome) {
      UpdateChecked(:final result) => result,
      UpdateCheckFailed() => null,
    };
    if (checked != null) await _applyEndOfLife(checked.endOfLife);
    if (!offersUpdates) {
      // A store copy reads the release information for its end-of-support
      // date only: no update offer, and no status line to speak of.
      _status = statusBefore;
      notifyListeners();
      return;
    }
    final result = checked?.update;

    // A failed check says nothing about the release it could not reach, so it
    // leaves the update found earlier (and any download state for it) alone;
    // only a completed check, with or without an update, replaces them.
    if (checked != null) {
      _available = result;
      _resetDownloadForNewResult();
    }
    _status = switch ((result, outcome)) {
      (UpdateAvailable(), _) => UpdateCheckStatus.updateAvailable,
      (_, UpdateChecked()) => UpdateCheckStatus.noUpdate,
      // The automatic check never speaks up about a failure (ADR-002 §5), and
      // "No update found" would be a claim that no check completed to make.
      _ when !manual => statusBefore,
      (_, UpdateCheckFailed(failure: UpdateCheckFailure.unsupportedFormat)) =>
        UpdateCheckStatus.newerFormat,
      (_, UpdateCheckFailed()) => UpdateCheckStatus.couldNotCheck,
    };
    notifyListeners();
  }

  /// Triggers a check only when the auto-check pref is on (opt-in, default
  /// off). Wired to app bootstrap so a check runs at most once per launch and
  /// only for opted-in users (ADR-002 §5).
  Future<void> maybeAutoCheck() async {
    if (_autoCheck) await _check(manual: false);
  }

  /// Sets the beta opt-in and persists it. Switching channels clears any
  /// pending result/status (it belonged to the other channel) so a stale
  /// cross-channel banner never lingers.
  Future<void> setBetaChannel(bool value) async {
    if (_betaChannel == value) return;
    _betaChannel = value;
    _available = null;
    _status = UpdateCheckStatus.idle;
    _resetDownloadForNewResult();
    notifyListeners();
    await _settings.set(kUpdateBetaChannelKey, value);
  }

  /// Sets the auto-check opt-in and persists it.
  Future<void> setAutoCheck(bool value) async {
    if (_autoCheck == value) return;
    _autoCheck = value;
    notifyListeners();
    await _settings.set(kUpdateAutoCheckKey, value);
  }

  /// Records [version] as dismissed (hiding the banner until a strictly-newer
  /// version appears) and persists it.
  Future<void> dismiss(SemVer version) async {
    _dismissedVersion = version;
    notifyListeners();
    await _settings.set(kUpdateDismissedVersionKey, version.toString());
  }
}

/// A download failure reduced to its typed cause, safe to persist in the
/// diagnostics log (no path, URL or OS message).
class _UpdateDownloadError implements Exception {
  const _UpdateDownloadError(this.summary);

  final String summary;

  @override
  String toString() => 'UpdateDownloadError: $summary';
}
