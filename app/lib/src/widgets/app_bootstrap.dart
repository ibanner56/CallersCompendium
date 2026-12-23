import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../l10n/app_localizations.dart';
import '../app_metadata.dart'
    show kBugReportFormUrl, kProjectEmail, kSourceRepoUrl;
import '../data/migration_error_labels.dart';
import '../data/regional_formats.dart' show use24HourClockOf;
import '../data/migration_guard.dart'
    show
        DatabaseBelowFloorError,
        DatabaseDowngradeError,
        DatabaseRelocationBlocked,
        MigrationSnapshotAborted,
        SnapshotFailure,
        SnapshotFailureCause,
        snapshotBeforeMigrate;
import '../diagnostics/error_log.dart';
import '../update/retirement_banner.dart' show kReleasesPageUrl;
import '../theme/app_spacing.dart';
import '../utils/launch_external_url.dart';
import 'brand_mark.dart';

/// Gates the app on a startup [future] — the schema migration / derived-index
/// back-fill run by `CompendiumRepositories.ensureMigrated()`. Shows a loading
/// screen while it runs (so nothing reads the derived indexes before they are
/// rebuilt), an error screen with retry if it fails, and [builder]'s content
/// once it completes.
///
/// While the derived-index rebuild runs, [rebuildProgress] (when supplied and
/// reporting a non-empty collection) drives a determinate progress indicator so
/// a large post-migration rebuild shows how far along it is instead of an
/// indeterminate spinner that can look hung (#440). Ordinary launches (no
/// rebuild owed) keep the plain spinner.
///
/// Four errors are terminal, with neither Try again nor "Check again" (maintainer
/// decision R2-check-again, 2026-10-30, which overrode the audit's suggestion
/// of Check again on the last two): whatever the user does to fix them, the app
/// has to be reopened afterwards, and each screen's copy says so. Each offers
/// **Copy details** and a link to the Releases page ([_TerminalScreen]), except
/// [DatabaseBelowFloorError], which offers Copy details and, on Windows, macOS
/// and Linux, a button to the release that can update the data, in place of
/// the generic link (Android and iOS share a copy to update on a computer
/// instead; see [_BelowFloorRecoveryScreen]). Every startup error screen, the
/// generic one included, then says where to report the problem: the Bug
/// report form, then the project's email address ([_ReportProblemLinks]).
/// - [DatabaseDowngradeError] (on-disk data written by a newer build): the only
///   fix is to update the app, so retrying would just fail again.
/// - [DatabaseBelowFloorError] (on-disk data written by a build older than the
///   minimum supported schema version): retrying cannot recover the data; the
///   user must run the bridge release to migrate it (on desktop, or on a
///   computer from a copy shared by a phone or tablet, or through TestFlight
///   for a beta tester on iPhone or iPad), or reset.
///   [onBackUpAndReset], [onResetOnly] and [onShareRecoveryCopy] supply the
///   recovery actions.
/// - [MigrationSnapshotAborted] (no backup could be written): free space, fix
///   the backups folder, or close another app that has the library open, then
///   reopen.
/// - [DatabaseRelocationBlocked] (the library could not be moved safely): fix
///   the folders, then reopen.
class AppBootstrap extends StatelessWidget {
  const AppBootstrap({
    super.key,
    required this.future,
    required this.builder,
    required this.onRetry,
    required this.onBackUpAndReset,
    required this.onResetOnly,
    required this.onShareRecoveryCopy,
    this.rebuildProgress,
  });

  final Future<void> future;
  final WidgetBuilder builder;
  final VoidCallback onRetry;

  /// Called when the user confirms "Back up + reset" on the below-floor
  /// recovery screen. The implementation must: (1) write a snapshot using
  /// [snapshotBeforeMigrate] and surface any [SnapshotFailure] rather than
  /// proceeding; (2) only wipe the database if the snapshot succeeded.
  final Future<void> Function(DatabaseBelowFloorError error) onBackUpAndReset;

  /// Called when the user confirms "Reset only" on the below-floor recovery
  /// screen. This action is unrecoverable; the implementation is responsible
  /// for any confirmation friction the maintainer has specified.
  final Future<void> Function(DatabaseBelowFloorError error) onResetOnly;

  /// Called when the user chooses "Share a copy of your data" on the
  /// below-floor recovery screen, shown on Android, iPhone and iPad only. The
  /// implementation shares a scrubbed recovery copy of the database
  /// (`recovery_copy.dart`) and reports a failure itself. [origin] is the
  /// button's rectangle, which the iPad share sheet anchors to.
  final Future<void> Function(DatabaseBelowFloorError error, Rect? origin)
  onShareRecoveryCopy;

  /// Optional live progress of the derived-index rebuild step of [future]. When
  /// `null` (the default) or reporting an empty collection, the loading screen
  /// shows an indeterminate spinner.
  final ValueListenable<DerivedRebuildProgress?>? rebuildProgress;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: future,
      builder: (context, snapshot) {
        final l10n = AppLocalizations.of(context);
        if (snapshot.connectionState != ConnectionState.done) {
          return _buildLoading(context);
        }
        if (snapshot.hasError) {
          final error = snapshot.error;
          if (error is DatabaseDowngradeError) {
            return _TerminalScreen(
              icon: Icons.system_update_alt,
              errorType: 'DatabaseDowngradeError',
              stackTrace: snapshot.stackTrace,
              typedDetails: [
                'fileVersion: ${error.fileVersion}',
                'appVersion: ${error.appVersion}',
              ],
              body: [
                Text(
                  databaseDowngradeMessage(l10n),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.migrationDowngradeVersions(
                    error.fileVersion,
                    error.appVersion,
                  ),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            );
          }
          if (error is DatabaseBelowFloorError) {
            return _BelowFloorRecoveryScreen(
              error: error,
              stackTrace: snapshot.stackTrace,
              onBackUpAndReset: () => onBackUpAndReset(error),
              onResetOnly: () => onResetOnly(error),
              onShareRecoveryCopy: (origin) =>
                  onShareRecoveryCopy(error, origin),
            );
          }
          // The user was asked to consent to migrating without a recoverable
          // backup (the pre-migration snapshot failed) and chose to abort, or
          // there was no way to ask (issue #442). Like the downgrade case this
          // is terminal with *no* Retry: retrying wouldn't create the backup —
          // the user must free space / fix the backups folder / close another
          // app that has the library open, and reopen.
          if (error is MigrationSnapshotAborted) {
            return _TerminalScreen(
              icon: _snapshotAbortedIcon(error.failure.cause),
              errorType: 'MigrationSnapshotAborted',
              stackTrace: snapshot.stackTrace,
              typedDetails: [
                'cause: ${error.failure.cause.name}',
                'fromVersion: ${error.failure.fromVersion}',
                'toVersion: ${error.failure.toVersion}',
              ],
              body: [
                Text(
                  migrationSnapshotAbortedMessage(l10n, error.failure),
                  textAlign: TextAlign.center,
                ),
              ],
            );
          }
          // The one-time move of the database out of Documents could not be
          // completed safely, or could not be ruled out (Documents
          // unreachable). Terminal, no Try again: nothing was deleted, and
          // opening a database now would create an empty one beside the real
          // library.
          if (error is DatabaseRelocationBlocked) {
            return _TerminalScreen(
              icon: Icons.folder_off_outlined,
              errorType: 'DatabaseRelocationBlocked',
              stackTrace: snapshot.stackTrace,
              typedDetails: [
                'reason: ${error.reason.name}',
                for (final copy in error.copies)
                  'copy: ${copy.location.name}, ${copy.bytes} bytes',
              ],
              body: [
                Text(
                  databaseRelocationMessage(l10n, error.reason),
                  textAlign: TextAlign.center,
                ),
                // Which copy is the library is the user's call: give
                // them each copy's size and last change to decide by.
                // Plain Text, so screen readers announce every value.
                if (error.copies.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(
                    l10n.migrationRelocationCopiesHeading,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  for (final copy in error.copies)
                    Text(
                      databaseCopyDetails(
                        l10n,
                        MaterialLocalizations.of(context),
                        copy,
                        use24Hour: use24HourClockOf(context),
                      ),
                      textAlign: TextAlign.center,
                    ),
                ],
              ],
            );
          }
          return _BootstrapErrorScreen(
            errorType: '${error.runtimeType}',
            stackTrace: snapshot.stackTrace,
            onRetry: onRetry,
          );
        }
        return builder(context);
      },
    );
  }

  /// The loading screen shown while [future] runs. Uses an indeterminate
  /// spinner unless [rebuildProgress] reports an in-progress rebuild over a
  /// non-empty collection, in which case it shows a determinate indicator and a
  /// percentage label (#440).
  Widget _buildLoading(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final progress = rebuildProgress;
    if (progress == null) return _indeterminateLoading(context, l10n);
    return ValueListenableBuilder<DerivedRebuildProgress?>(
      valueListenable: progress,
      builder: (context, value, _) {
        if (value == null || value.total == 0) {
          return _indeterminateLoading(context, l10n);
        }
        final percent = (value.fraction * 100).round();
        return Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _loadingMark(context),
                const SizedBox(height: 24),
                SizedBox(
                  width: 48,
                  height: 48,
                  child: CircularProgressIndicator(
                    value: value.fraction,
                    semanticsLabel: l10n.appBootstrapRebuildingIndex,
                    semanticsValue: '$percent%',
                  ),
                ),
                const SizedBox(height: 16),
                Text(l10n.appBootstrapRebuildingIndexProgress(percent)),
              ],
            ),
          ),
        );
      },
    );
  }

  /// The quiet brand mark above the startup spinner (same muted treatment as
  /// the empty states).
  Widget _loadingMark(BuildContext context) => BrandMark(
    size: 64,
    color: Theme.of(context).colorScheme.onSurfaceVariant,
  );

  Widget _indeterminateLoading(BuildContext context, AppLocalizations l10n) =>
      Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _loadingMark(context),
              const SizedBox(height: 24),
              CircularProgressIndicator(
                semanticsLabel: l10n.appBootstrapPreparing,
              ),
            ],
          ),
        ),
      );

  /// Picks a terminal-screen icon that reflects the *actual* snapshot-failure
  /// cause (issue #442 review): a storage glyph for a full disk, a
  /// folder-off glyph for an unwritable backups folder, and a generic warning
  /// otherwise — so the icon never misleads (it previously always showed
  /// `disc_full`, even for permission/unknown failures).
  IconData _snapshotAbortedIcon(SnapshotFailureCause cause) {
    switch (cause) {
      case SnapshotFailureCause.diskFull:
        return Icons.disc_full;
      case SnapshotFailureCause.unwritableBackupsDir:
        return Icons.folder_off_outlined;
      case SnapshotFailureCause.databaseInUse:
        return Icons.lock_outline;
      case SnapshotFailureCause.unknown:
        return Icons.warning_amber_outlined;
    }
  }
}

/// The user guide's steps for updating a shared recovery copy on a computer and
/// restoring it on a phone or tablet (`docs/user/faq.md`; the heading's anchor
/// is checked by `app_bootstrap_test.dart`).
const String kBelowFloorRecoveryGuideUrl =
    '$kSourceRepoUrl/blob/main/docs/user/faq.md'
    '#my-data-is-too-old-to-open-on-my-phone-or-tablet';

/// Terminal recovery screen shown when the on-disk database was written by a
/// build older than the minimum supported schema version floor (issue #841).
///
/// Like [DatabaseDowngradeError], this is terminal with *no* Retry — retrying
/// cannot apply retired migration steps. Two recovery paths are offered:
/// - **Back up + reset**: snapshot the database first (fail-closed — if the
///   snapshot cannot be written, the wipe is not performed), then wipe to a
///   fresh state.
/// - **Reset only**: wipe to a fresh state immediately, with no backup.
///
/// What the primary message says depends on the platform ([BelowFloorRoute],
/// pre-release audit finding F-01), so the reset buttons are the fallback, not
/// the only offer:
/// - **Windows, macOS and Linux**: the data is recoverable by running the
///   bridge release first; a filled **Get** button opens its release page.
/// - **Android**: there is no Get button. Android will not install the older
///   bridge over this version, and uninstalling to make room deletes the
///   library, so the message says not to uninstall. The primary action is
///   **Share a copy of your data**: a scrubbed copy ([onShareRecoveryCopy],
///   `recovery_copy.dart`) the caller saves off the device, updates with the
///   bridge on a computer and restores here, following the user guide that
///   **How to update it on a computer** opens ([kBelowFloorRecoveryGuideUrl]).
/// - **iPhone and iPad**: there is no Get button either (the release page has
///   no iOS download, and the App Store offers no earlier version), so the
///   message leads with the same share action and guide as Android. It then
///   points TestFlight beta testers to TestFlight's earlier builds, without
///   promising the bridge is still listed there.
class _BelowFloorRecoveryScreen extends StatefulWidget {
  const _BelowFloorRecoveryScreen({
    required this.error,
    required this.stackTrace,
    required this.onBackUpAndReset,
    required this.onResetOnly,
    required this.onShareRecoveryCopy,
  });

  final DatabaseBelowFloorError error;
  final StackTrace? stackTrace;
  final Future<void> Function() onBackUpAndReset;
  final Future<void> Function() onResetOnly;
  final Future<void> Function(Rect? origin) onShareRecoveryCopy;

  @override
  State<_BelowFloorRecoveryScreen> createState() =>
      _BelowFloorRecoveryScreenState();
}

class _BelowFloorRecoveryScreenState extends State<_BelowFloorRecoveryScreen> {
  bool _inFlight = false;

  /// The on-screen rectangle of the widget [context] belongs to, which the
  /// iPad share sheet anchors to; `null` before layout.
  static Rect? _originOf(BuildContext context) {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_inFlight) return;
    setState(() => _inFlight = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _inFlight = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // The platform the app runs on, not the theme's look: the route depends on
    // how the app is installed there.
    final route = belowFloorRouteFor(defaultTargetPlatform);
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.history_edu_outlined, size: 48),
              const SizedBox(height: 8),
              Text(
                databaseBelowFloorHeadline(l10n),
                style: Theme.of(context).textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                databaseBelowFloorBody(
                  l10n,
                  widget.error.bridgeTag,
                  route: route,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              // Recovering the data is the primary action; the two resets
              // abandon it, so they are outlined and sit under their own label.
              // Android and iOS have no Get button: Android will not install
              // the older release over this one, and the release page has no
              // iOS download (pre-release audit finding F-01). They share a
              // scrubbed copy instead, to update on a computer.
              if (route != BelowFloorRoute.desktop) ...[
                Builder(
                  builder: (buttonContext) => FilledButton.icon(
                    key: const ValueKey('bootstrap-share-recovery-copy'),
                    onPressed: _inFlight
                        ? null
                        : () => _run(
                            () => widget.onShareRecoveryCopy(
                              _originOf(buttonContext),
                            ),
                          ),
                    icon: Icon(Icons.adaptive.share),
                    label: Text(l10n.migrationBelowFloorShareCopy),
                  ),
                ),
                const SizedBox(height: 8),
                TextButton(
                  key: const ValueKey('bootstrap-recovery-guide'),
                  onPressed: () =>
                      launchExternalUrl(context, kBelowFloorRecoveryGuideUrl),
                  child: Text(l10n.migrationBelowFloorComputerGuide),
                ),
                const SizedBox(height: 16),
              ],
              if (route == BelowFloorRoute.desktop) ...[
                FilledButton.icon(
                  key: const ValueKey('bootstrap-get-bridge'),
                  onPressed: () => launchExternalUrl(
                    context,
                    '$kReleasesPageUrl/tag/${widget.error.bridgeTag}',
                  ),
                  icon: const Icon(Icons.open_in_new),
                  label: Text(
                    databaseBelowFloorGetBridge(l10n, widget.error.bridgeTag),
                  ),
                ),
                const SizedBox(height: 24),
              ],
              Text(
                databaseBelowFloorStartFresh(l10n),
                style: Theme.of(context).textTheme.titleSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                key: const ValueKey('bootstrap-back-up-and-reset'),
                onPressed: _inFlight
                    ? null
                    : () => _run(widget.onBackUpAndReset),
                child: Text(databaseBelowFloorBackUpAndReset(l10n)),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                key: const ValueKey('bootstrap-reset-only'),
                onPressed: _inFlight ? null : () => _run(widget.onResetOnly),
                child: Text(databaseBelowFloorResetOnly(l10n)),
              ),
              const SizedBox(height: 16),
              _CopyDetailsButton(
                details: _terminalDetails('DatabaseBelowFloorError', [
                  'fileVersion: ${widget.error.fileVersion}',
                  'minSupportedVersion: ${widget.error.minSupportedVersion}',
                  'bridgeTag: ${widget.error.bridgeTag}',
                ], widget.stackTrace),
              ),
              const _ReportProblemLinks(),
            ],
          ),
        ),
      ),
    );
  }
}

/// The generic startup-failure screen: the error's *type* (never its message),
/// a Copy details control, where to report the problem
/// ([_ReportProblemLinks]), where the log lives, and Retry.
///
/// The message is withheld on purpose. It can carry file paths or text derived
/// from the database that just failed (#1469, CWE-209), and scrubbing needs
/// `SensitiveTerms`, which is gathered from that same database. The full record
/// is in the on-device crash log (source `main.bootstrap`).
class _BootstrapErrorScreen extends StatelessWidget {
  const _BootstrapErrorScreen({
    required this.errorType,
    required this.stackTrace,
    required this.onRetry,
  });

  final String errorType;
  final StackTrace? stackTrace;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                BrandMark(
                  size: 48,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                const SizedBox(height: 8),
                Text(l10n.appBootstrapError, textAlign: TextAlign.center),
                const SizedBox(height: 8),
                Text(
                  l10n.appBootstrapLogHint,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: onRetry,
                  child: Text(l10n.commonTryAgain),
                ),
                const SizedBox(height: 8),
                _CopyDetailsButton(
                  details: _terminalDetails(errorType, const [], stackTrace),
                ),
                const _ReportProblemLinks(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The text behind every Copy details button on a startup screen: the error's
/// *type*, any typed discriminators in [typedDetails] (version numbers, enum
/// names — never the error's own message, which can carry paths or text from
/// the database that just failed), and the stack scrubbed by [CrashRedactor],
/// the same shape `CrashFallback` copies, so the stack's absolute paths are
/// collapsed before it reaches the clipboard.
String _terminalDetails(
  String errorType,
  List<String> typedDetails,
  StackTrace? stackTrace,
) {
  final buffer = StringBuffer(errorType);
  for (final line in typedDetails) {
    buffer.write('\n$line');
  }
  if (stackTrace != null) {
    buffer.write('\n\n${CrashRedactor().scrub(stackTrace.toString())}');
  }
  return buffer.toString();
}

/// One of the three terminal startup screens other than below-floor: an icon, [body], the log hint, and
/// [_TerminalHelpActions] (Copy details, the Releases link and where to report
/// the problem). There is no
/// Retry and no "Check again" — see [AppBootstrap].
class _TerminalScreen extends StatelessWidget {
  const _TerminalScreen({
    required this.icon,
    required this.errorType,
    required this.stackTrace,
    required this.typedDetails,
    required this.body,
  });

  final IconData icon;
  final String errorType;
  final StackTrace? stackTrace;
  final List<String> typedDetails;
  final List<Widget> body;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 48),
                const SizedBox(height: 8),
                ...body,
                const SizedBox(height: 16),
                Text(
                  l10n.appBootstrapLogHint,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 16),
                _TerminalHelpActions(
                  details: _terminalDetails(
                    errorType,
                    typedDetails,
                    stackTrace,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Copy details, a link to the Releases page and where to report the problem
/// ([_ReportProblemLinks]), shared by the three terminal startup screens other
/// than below-floor.
class _TerminalHelpActions extends StatelessWidget {
  const _TerminalHelpActions({required this.details});

  final String details;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _CopyDetailsButton(details: details),
        const SizedBox(height: 8),
        TextButton.icon(
          key: const ValueKey('bootstrap-releases-link'),
          onPressed: () => launchExternalUrl(context, kReleasesPageUrl),
          icon: const Icon(Icons.open_in_new),
          label: Text(l10n.appBootstrapReleasesLink),
        ),
        const _ReportProblemLinks(),
      ],
    );
  }
}

/// Where to report the problem, under Copy details on every startup error
/// screen: the repository's Bug report form first, then the project's email
/// address, for someone without GitHub (the maintainer's ruling, 2026-11-28).
/// The address is the button's own text, so it can be copied by hand where no
/// mail app opens.
class _ReportProblemLinks extends StatelessWidget {
  const _ReportProblemLinks();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 8),
        TextButton.icon(
          key: const ValueKey('bootstrap-bug-report-link'),
          onPressed: () => launchExternalUrl(context, kBugReportFormUrl),
          icon: const Icon(Icons.open_in_new),
          label: Text(l10n.appBootstrapBugReportLink),
        ),
        TextButton.icon(
          key: const ValueKey('bootstrap-email-link'),
          onPressed: () => launchEmail(context, kProjectEmail),
          icon: const Icon(Icons.mail_outline),
          label: Text(l10n.appBootstrapEmailLink(kProjectEmail)),
        ),
      ],
    );
  }
}

/// The Copy details button: copies [details] and says so.
class _CopyDetailsButton extends StatefulWidget {
  const _CopyDetailsButton({required this.details});

  final String details;

  @override
  State<_CopyDetailsButton> createState() => _CopyDetailsButtonState();
}

class _CopyDetailsButtonState extends State<_CopyDetailsButton> {
  bool _copied = false;

  Future<void> _copy() async {
    try {
      await Clipboard.setData(ClipboardData(text: widget.details));
      if (mounted) setState(() => _copied = true);
    } catch (error, stackTrace) {
      // A clipboard failure is new information (the bootstrap failure itself is
      // already logged). logCaughtError is exception-proof, so a broken
      // diagnostics store cannot make this screen throw.
      logCaughtError(error, stackTrace, source: 'app_bootstrap._copy');
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return OutlinedButton.icon(
      key: const ValueKey('bootstrap-copy-details'),
      onPressed: _copied ? null : _copy,
      icon: Icon(_copied ? Icons.check : Icons.copy_outlined),
      label: Text(
        _copied ? l10n.appBootstrapCopiedDetails : l10n.appBootstrapCopyDetails,
      ),
    );
  }
}
