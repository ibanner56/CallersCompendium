import 'dart:async';
import 'dart:io' show Directory, File, Platform, exit;

import 'package:clock/clock.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:drift/drift.dart' show TableUpdate;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind, kBackMouseButton;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart'
    show MethodCall, MethodChannel, PlatformException;
import 'package:path/path.dart' as p;

import 'l10n/app_localizations.dart';
import 'src/data/photo_capture.dart' show deleteLeftoverCapturedPhotos;
import 'src/data/user_figures_scope.dart';
import 'src/data/active_dialect_scope.dart';
import 'src/data/aggressive_beats_update_scope.dart';
import 'src/data/application_shutdown_controller.dart';
import 'src/data/app_database.dart';
import 'src/data/app_theme_scope.dart';
import 'src/data/archive_intake_labels.dart';
import 'src/data/archive_intake_service.dart';
import 'src/data/dance_link_intake.dart';
import 'src/export/dance_code.dart' show DanceLinkException;
import 'src/export/share_file.dart' show clearLeftoverSharedFiles;
import 'src/data/backup_export_labels.dart';
import 'src/data/backup_io.dart' show BackupSaver, saveBackupToFile;
import 'src/data/backup_reminder.dart';
import 'src/data/backup_service.dart' show exportBackupNow;
import 'src/data/sync_writer_lifecycle_scope.dart';
import 'src/data/callersbox_online.dart';
import 'src/data/collection_filter_scope.dart';
import 'src/data/collection_facets_scope.dart';
import 'src/data/collection_tile_fields_scope.dart';
import 'src/data/dance_share_fields_scope.dart';
import 'src/data/confirm_before_delete_scope.dart';
import 'src/data/undo_prompt_duration_scope.dart';
import 'src/data/contradb_online.dart';
import 'src/data/custom_themes_controller.dart';
import 'src/data/custom_themes_scope.dart';
import 'src/data/date_format_scope.dart';
import 'src/data/desktop_open_path.dart';
import 'src/data/dialect_library_controller.dart';
import 'src/data/dialect_library_scope.dart';
import 'src/data/editor_draft_shutdown_scope.dart';
import 'src/data/file_dialog_labels.dart';
import 'src/data/first_day_of_week_scope.dart';
import 'src/data/formation_colors_controller.dart';
import 'src/data/formation_colors_scope.dart';
import 'src/data/import_error_labels.dart';
import 'src/data/import_io.dart';
import 'src/data/incoming_file_channel.dart';
import 'src/data/keep_remarks.dart';
import 'src/data/locale_scope.dart';
import 'src/data/migration_error_labels.dart';
import 'src/data/migration_guard.dart';
import 'src/data/recovery_copy.dart'
    show prepareRecoveryCopy, shareRecoveryCopyFile;
import 'src/data/numbered_part_headings_scope.dart';
import 'src/data/online_search.dart';
import 'src/data/persisted_preference.dart';
import 'src/data/colour_dance_theme_scope.dart';
import 'src/data/reduce_motion_scope.dart';
import 'src/data/regional_formats.dart';
import 'src/data/repeated_dance_scope.dart';
import 'src/data/repositories_scope.dart';
import 'src/data/require_event_date_for_history_scope.dart';
import 'src/data/calling_history_tracking_scope.dart';
import 'src/data/require_performed_for_history_scope.dart';
import 'src/data/default_program_caller_scope.dart';
import 'src/data/track_history_for_all_callers_scope.dart';
import 'src/data/horizontal_top_nav_scope.dart';
import 'src/data/seed_service.dart';
import 'src/data/mark_all_sets_status_scope.dart';
import 'src/data/set_list_share_scope.dart';
import 'src/data/matrix_collision_mode_scope.dart';
import 'src/data/program_matrix_column_config_scope.dart';
import 'src/data/program_auto_commit_scope.dart';
import 'src/data/set_list_color_coding_scope.dart';
import 'src/data/show_performed_toggles_scope.dart';
import 'src/data/show_program_pay_scope.dart';
import 'src/data/shorthand_mappings_controller.dart';
import 'src/data/shorthand_mappings_scope.dart';
import 'src/data/single_instance_guard.dart';
import 'src/data/soft_delete_retention.dart';
import 'src/data/sort_ignore_articles_scope.dart';
import 'src/data/verbose_figure_rendering_scope.dart';
import 'src/data/capitalize_figures_scope.dart';
import 'src/data/dance_side_panel_scope.dart';
import 'src/data/figure_count_format.dart';
import 'src/data/show_custom_figures_scope.dart';
import 'src/data/calling_card_settings_scope.dart';
import 'src/data/show_glossary_scope.dart';
import 'src/data/show_repertoire_scope.dart';
import 'src/data/check_choreography_scope.dart';
import 'src/data/event_rules_scope.dart';
import 'src/data/weekends_and_series_scope.dart';
import 'src/data/suggestions_scope.dart';
import 'src/data/decimal_turns_scope.dart';
import 'src/data/canonical_discouraged_terms_scope.dart';
import 'src/data/display_defaults.dart'
    show kCanonicalDiscouragedTermsKey, kDefaultProgramCallerKey;
import 'src/data/venue_entity_mode_scope.dart';
import 'src/data/venue_call_count_scope.dart';
import 'src/data/walkthrough_snippet_library_controller.dart';
import 'src/data/walkthrough_snippet_library_scope.dart';
import 'src/data/wording_lessons_controller.dart';
import 'src/data/wording_lessons_scope.dart';
import 'src/data/window_service.dart';
import 'src/diagnostics/crash_log_store.dart';
import 'src/diagnostics/crash_reporter.dart';
import 'src/diagnostics/error_log.dart';
import 'src/licenses.dart';
import 'src/search/dance_detail_data.dart';
import 'src/data/calendar_startup.dart';
import 'src/screens/app_shell.dart';
import 'src/screens/calendar_import_screen.dart';
import 'src/screens/calendar_startup_message.dart';
import 'src/screens/program_summary_screen.dart';
import 'src/screens/contradb_program_import_screen.dart';
import 'src/screens/dance_detail_screen.dart';
import 'src/screens/dance_reimport_flow.dart';
import 'src/screens/import_review_screen.dart';
import 'src/screens/settings_screen.dart'
    show
        kAppThemeKey,
        kAutoCommitProgramChangesKey,
        kColourDanceThemeKey,
        kCollectionHiddenFacetsKey,
        kCollectionTileVisibleFieldsKey,
        kMatrixExactBeatCollisionKey,
        kProgramDanceShareFieldsKey,
        kProgramMatrixColumnsKey,
        kHistoryOrderIgnoreUndatedKey,
        kHistoryOrderIgnoreUnperformedKey,
        kRecencyRequireEventDateKey,
        kRecencyRequirePerformedKey,
        kRequireEventDateForHistoryKey,
        kRequirePerformedForHistoryKey,
        kSortIgnoreArticlesKey,
        kTrackHistoryForAllCallersKey,
        kVenueCallCountKey,
        kVenueEntityModeKey;
import 'src/theme/app_motion.dart';
import 'src/theme/app_theme.dart';
import 'src/app_metadata.dart';
import 'src/sync/restored_copy_check.dart';
import 'src/sync/sync_controller.dart';
import 'src/sync/sync_coordinator.dart';
import 'src/sync/sync_network.dart';
import 'src/sync/sync_scope.dart';
import 'src/sync/synced_settings_reload.dart';
import 'src/sync/sync_runtime.dart';
import 'src/theme/destructive_button_style.dart';
import 'src/theme/keyboard_dismiss.dart';
import 'src/update/update_controller.dart';
import 'src/update/update_scope.dart';
import 'src/utils/app_scaffold_messenger.dart';
import 'src/utils/perform_route_observer.dart';
import 'src/widgets/app_bootstrap.dart';
import 'src/widgets/app_closing_overlay.dart';
import 'src/widgets/app_menu_bar.dart';
import 'src/widgets/app_shortcuts.dart';
import 'src/widgets/command_palette.dart';
import 'src/widgets/focus_ring_layer.dart';
import 'src/widgets/online_import_dialogs.dart';
import 'src/widgets/online_import_snack_bar.dart';

AppData _defaultAppDataFactory() => AppData(openAppDatabase());

const MethodChannel _applicationTerminationChannel = MethodChannel(
  'is.banner.callerscompendium/application_lifecycle',
);
const String _requestApplicationShutdownMethod = 'requestApplicationShutdown';

Future<ResetResult> _resetDatabaseFile(File dbFile) =>
    performReset(dbFile: dbFile);

Future<void> main(List<String> args) async {
  // Install the local, offline crash log and global error-capture stack (issue
  // #458) as the very first thing, so an error during startup itself is still
  // recorded. [CrashLogStore] resolves its directory lazily on first write, so
  // constructing the reporter before the binding is initialized is safe, and it
  // gives the zone's error handler (below) something to forward to.
  final crashReporter = CrashReporter(store: CrashLogStore.appSupport());
  // Wrap the whole app in a guarded zone so uncaught *async* errors are
  // captured too (sync framework/engine errors go through the handlers
  // installed by [installGlobalErrorHandlers]).
  runGuarded(() async {
    WidgetsFlutterBinding.ensureInitialized();
    installGlobalErrorHandlers(crashReporter);
    // Installs the seam every caught, user-facing error (issue #963) reaches
    // the same log the three global handlers above write to — see
    // `error_log.dart` for why this can't be a scoped/InheritedWidget lookup.
    installCaughtErrorLog(crashReporter);
    // #441: On desktop, refuse a second instance BEFORE constructing [AppData]
    // (which opens the on-device database) so two processes can't race the
    // migration / derived-rebuild marker and trip `database is locked`. The
    // guard takes an OS advisory lock in the app's private support directory;
    // if another live instance already holds it, this launch asks that instance
    // to bring its window forward over a loopback socket (ERR-05) and exits
    // before any database connection is opened. Crash-safe: the OS releases the
    // advisory lock when the holder dies, so a crashed prior instance never
    // bricks a relaunch. No-op off desktop (mobile owns single-instance; web has
    // no `dart:io`) and in the headless test harness, which never runs `main`.
    // The raise request is ignored until a [WindowService] exists and has shown
    // the window (the first launch shows it by itself); [raiseForwarder] follows
    // the service when a Retry or reset replaces it.
    //
    // PLAT-3: on Windows and Linux a double-clicked `.ccshare` arrives as an
    // argument. A second launch forwards it to the running instance; the
    // first launch opens it once ready. [IncomingFileChannel] checks the path
    // either way, and it only ever reaches import review.
    final raiseForwarder = WindowRaiseForwarder();
    final desktopOpenPath = desktopOpenPathFromArgs(args);
    final incomingFileChannel = IncomingFileChannel(
      initialDesktopPath: desktopOpenPath,
    );
    final singleInstance = DesktopSingleInstance.isSupportedPlatform
        ? DesktopSingleInstance()
        : null;
    if (singleInstance != null &&
        await handleSecondLaunch(
              singleInstance,
              onRaise: raiseForwarder.raise,
              onOpen: incomingFileChannel.openDesktopPath,
              openPath: desktopOpenPath,
            ) ==
            SecondLaunchOutcome.exitNow) {
      exit(0);
    }
    // Register the bundled font (OFL) and ported-code (fmptools, MIT) license
    // texts so Flutter's showLicensePage — reachable from Settings ▸ About ▸
    // View licenses — includes them.
    registerBundledLicenses();
    // [AppData] is opened once here and handed to [CompendiumApp] (which owns
    // disposal) so we never open the database twice. The database itself opens
    // lazily on first use: the desktop window restore (which reads the persisted
    // frame) and the startup sweep both run inside [CompendiumApp]'s bootstrap
    // future, so a database that won't open (corrupt/locked) surfaces on the
    // AppBootstrap error/retry screen instead of throwing out of `main` before
    // `runApp` — which would leave a blank window with no way to recover.
    final appData = AppData(openAppDatabase());
    final editorDraftShutdownController = EditorDraftShutdownController();
    Future<void> closeApp() => flushEditorDraftsThenClose(
      editorDraftShutdownController,
      appData.close,
    );

    final shutdownController = ApplicationShutdownController(closeApp);
    _applicationTerminationChannel.setMethodCallHandler((
      MethodCall call,
    ) async {
      if (call.method != _requestApplicationShutdownMethod) {
        throw PlatformException(
          code: 'not_implemented',
          // Developer-facing platform-channel error, never shown in the UI.
          message:
              'Unsupported application lifecycle method: ${call.method}', // i18n-ignore
        );
      }
      await shutdownController.close();
    });
    Future<void> closeWindow() async {
      await shutdownController.close();
      // Remove the raise port file on a clean exit. A crash leaves it behind,
      // which is harmless (the next launch overwrites it).
      await singleInstance?.raiseChannel.close();
    }

    WindowService buildWindowService(SettingsRepository settings) =>
        raiseForwarder.register(WindowService(settings, onClose: closeWindow));
    final appWindowService = buildWindowService(appData.repositories.settings);
    // Kept as a variable (not just `.call` torn off) so `_CompendiumAppState`
    // can assign `onBeforeAppliedInvalidation` once its `SyncController`
    // exists — this factory is built here, before that controller does.
    final syncCoordinatorFactory = ConfiguredSyncCoordinatorFactory();
    runApp(
      CompendiumApp(
        appData: appData,
        windowService: appWindowService,
        windowServiceFactory: buildWindowService,
        applicationShutdownController: shutdownController,
        syncCoordinatorFactory: syncCoordinatorFactory.call,
        productionSyncCoordinatorFactory: syncCoordinatorFactory,
        editorDraftShutdownController: editorDraftShutdownController,
        crashReporter: crashReporter,
        migrationPreflight: (onSnapshotFailure) => runMigrationPreflightForApp(
          runningSchemaVersion: kCompendiumSchemaVersion,
          // Read from the unopened facade: the scope marker's expected value
          // comes from the schema and the privacy registry, not the file.
          repairMarkers: appData.repositories.oneTimeRepairMarkers,
          onSnapshotFailure: onSnapshotFailure,
        ),
        releaseRepairSnapshotPin: () async {
          final dbFile = await resolveDatabaseFile();
          await releaseRepairSnapshotPin(
            snapshotDir: Directory(
              p.join(dbFile.parent.path, kDatabaseBackupsDirName),
            ),
          );
        },
        seedInitialCollection: (repos, onNewInstall) =>
            SeedService(repos, onNewInstall: onNewInstall).ensureSeeded(),
        noBackupMarker: platformNoBackupMarker(),
        incomingFileChannel: incomingFileChannel,
        installPlatformMenuBar:
            !kIsWeb && defaultTargetPlatform == TargetPlatform.macOS,
      ),
    );
  }, crashReporter);
}

/// Test seam: the scope widget types [CompendiumApp] mounts above the
/// navigator, outermost first, as the real wrapper list builds them.
@visibleForTesting
abstract interface class AppScopeTypesSource {
  List<Type> get appScopeTypes;
}

/// How long closing the app waits for a running sync pass (FAIL-12).
///
/// A pass can make several requests, each bounded at 30 s, so on a bad link
/// an unbounded wait could keep the window open for minutes. Giving up is safe: a
/// production pass runs in a worker isolate on its own database connection,
/// so closing the app's connection cannot cut into the pass's transaction,
/// and exiting with the pass still running is the interruption the sync spec
/// already requires to leave no partial apply (sync-implementation.md, W6;
/// sync-spec.md §6.7).
/// The pass that did not finish runs again on the next launch.
const Duration kShutdownSyncPassWait = Duration(seconds: 10);

/// Root widget. The on-device database is initially opened in [main] and
/// injected; the reset flow can replace it with a fresh instance. This widget's
/// bootstrap future ([_startupSequence]) then, in order: restores the desktop
/// window frame (no-op off desktop; forces the DB open), runs any pending schema
/// migration / derived-index back-fill via
/// [CompendiumRepositories.ensureMigrated] (schema-v2 `dance_figures.section`),
/// then performs a startup purge sweep that hard-deletes soft-deleted
/// dances AND programs past the configured retention window, and blanks the
/// ones Device Sync has published, which cannot be erased
/// ([DanceRepository.purgeDeleted] / [ProgramRepository.purgeDeleted]); the
/// window is user-configurable (30 / 90 days / never — ROADMAP G.4), defaulting
/// to 30 days, and the sweep is skipped entirely when set to never. A failed
/// read of the retention setting also skips that launch's sweep (it does not
/// fall back to the 30-day default, which would purge what a "never" user meant
/// to keep). The app
/// then hands the repositories facade down to the Collection screen via
/// [RepositoriesScope]. The once-per-launch `PRAGMA quick_check` integrity probe
/// ([CompendiumDatabase.quickCheck]) is not part of that gated sequence: it runs
/// after the first ready frame, and a failure only raises a warning banner.
///
/// Startup is gated by [AppBootstrap]: the app shows a loading screen until the
/// bootstrap future completes so no screen reads stale data, and an error
/// screen with retry is shown if any step fails — including a database that
/// won't open during the window restore.
class CompendiumApp extends StatefulWidget {
  const CompendiumApp({
    super.key,
    required this.appData,
    required this.windowService,
    this.initialRequirePerformedForHistory = false,
    this.migrationPreflight,
    this.releaseRepairSnapshotPin,
    this.integrityCheck,
    this.backupSaver,
    this.crashReporter,
    this.seedInitialCollection,
    this.noBackupMarker,
    this.incomingFileChannel,
    this.incomingFileReader,
    this.incomingFileDeleter,
    this.incomingUrlFetcher,
    this.calendarStartupFetcher,
    this.nowOverride,
    this.appDataFactory = _defaultAppDataFactory,
    this.windowServiceFactory,
    this.databaseFileResolver = resolveDatabaseFile,
    this.databaseResetter = _resetDatabaseFile,
    this.applicationShutdownController,
    this.syncCoordinatorFactory,
    this.productionSyncCoordinatorFactory,
    this.syncNetworkClassifier = const ConnectivityPlusNetworkClassifier(),
    this.syncDebounce = kSyncChangeDebounce,
    this.syncPairingProbeFactory,
    this.editorDraftShutdownController,
    this.updateTemporaryDirectoryProvider,
    this.shutdownSyncPassWait = kShutdownSyncPassWait,
    this.installPlatformMenuBar = false,
  });

  /// The initially opened database + repositories facade. Injected from [main]
  /// so the desktop window frame can be read before `runApp`; the app owns its
  /// disposal and replaces it after a successful reset.
  final AppData appData;

  /// The desktop window service to tear down on dispose (no-op off desktop).
  final WindowService windowService;

  /// Serializes database shutdown requested by AppKit or the desktop window.
  ///
  /// The reset flow swaps this controller's action to its replacement database,
  /// so native termination never closes a stale connection.
  final ApplicationShutdownController? applicationShutdownController;

  /// How long closing the app waits for a sync pass that is still running
  /// before it closes the database anyway. Injectable so a test need not wait
  /// out the production bound. See [kShutdownSyncPassWait].
  final Duration shutdownSyncPassWait;

  /// Whether to install the macOS menu bar ([AppMenuBar], PLAT-8). [main] sets
  /// it on macOS. It defaults to off because a widget test has no platform
  /// menu channel, and setting menus there reports an error.
  final bool installPlatformMenuBar;

  /// Constructs the configured Device Sync coordinator after startup has
  /// opened and migrated the database. W13 supplies the endpoint/configuration
  /// surface; omitting this keeps Device Sync disabled.
  final Future<SyncCoordinator?> Function(CompendiumRepositories repositories)?
  syncCoordinatorFactory;

  /// The same production factory as [syncCoordinatorFactory], exposed as an
  /// object (rather than the bound `.call` closure above) so
  /// `_CompendiumAppState` can assign its `onBeforeAppliedInvalidation` hook
  /// once `SyncController` exists (that factory is built in `main`, before
  /// this widget's state does). `null` in every test: they inject their own
  /// [syncCoordinatorFactory] and construct a [SyncCoordinator] directly, so
  /// this hook never applies to them.
  final ConfiguredSyncCoordinatorFactory? productionSyncCoordinatorFactory;

  /// Reports whether the connection is metered for *Sync only on Wi-Fi*
  /// (spec §6.12). Injected in widget tests, where the platform channel does
  /// not answer under fake async.
  final SyncNetworkClassifier syncNetworkClassifier;

  /// The delay between a local change and the automatic pass it triggers.
  /// Widget tests override this to something small; production uses the
  /// documented default.
  final Duration syncDebounce;

  /// Test seam for the pairing screen's create/connect probe; production
  /// builds a live [SyncHttpClient] against the endpoint the form supplies.
  final SyncPairingProbeFactory? syncPairingProbeFactory;

  /// Coordinates final draft persistence before ordinary application
  /// termination. The reset flow deliberately bypasses this coordinator while
  /// closing the database before deleting it.
  final EditorDraftShutdownController? editorDraftShutdownController;

  /// Where the update downloader's temp directories live (and where the
  /// launch-time sweep looks for stale ones). Defaults to the platform temp
  /// directory; a test injects one to observe the sweep.
  final Future<Directory> Function()? updateTemporaryDirectoryProvider;

  /// Initial value for the history preference notifier. Exposed for widget
  /// tests that need to verify replacement resets a stale in-memory value.
  @visibleForTesting
  final bool initialRequirePerformedForHistory;

  /// Data-safety preflight run as the *first* bootstrap step, before anything
  /// forces the database open (see `migration_guard.dart`): it guards against
  /// opening a file written by a newer build (throws [DatabaseDowngradeError],
  /// routed to the [AppBootstrap] error screen) and snapshots the file before a
  /// pending upgrade migration or an owed one-time repair. It is handed a [SnapshotFailureDecision] seam so
  /// that, when the pre-migration snapshot fails, it can ask the user whether to
  /// proceed without a backup or abort (issue #442) — the app supplies
  /// [_CompendiumAppState._confirmProceedWithoutBackup], which pumps a blocking
  /// consent dialog on the root navigator. Injected from [main]; left `null` in
  /// tests that don't exercise it (the step is then skipped), mirroring
  /// [integrityCheck].
  final Future<void> Function(SnapshotFailureDecision onSnapshotFailure)?
  migrationPreflight;

  /// Run once `ensureMigrated` has succeeded: every one-time repair is done,
  /// so the snapshot [migrationPreflight] pinned for an outstanding repair
  /// debt is released into the ordinary rotation now, not on the next launch,
  /// where a newer build owing a new repair would otherwise find the old pin
  /// and not pin its own first copy. Best effort: a failure is logged, and the
  /// next launch's preflight releases it if that launch owes no repair (one
  /// that owes a new repair keeps the stale pin and pins nothing new). Injected
  /// from [main]; left `null` in tests that don't exercise it.
  final Future<void> Function()? releaseRepairSnapshotPin;

  /// Once-per-launch data-integrity probe (`PRAGMA quick_check`), run after the
  /// first frame so a large database does not delay the first screen. Returns
  /// `true` when the database is healthy; `false` triggers a (non-fatal)
  /// corruption warning. Defaults to [CompendiumDatabase.quickCheck]; injected
  /// in tests to exercise the warning path.
  final Future<bool> Function()? integrityCheck;

  /// Save/share seam used by the overdue-backup reminder banner's Export backup
  /// action. Defaults to [saveBackupToFile]; injected in tests so no real
  /// file/share plugin is invoked, mirroring the General settings section.
  final BackupSaver? backupSaver;

  /// Local, offline crash-log sink for global error capture (issue #458). The
  /// startup integrity probe routes a *thrown* failure here so a real
  /// underlying fault is capturable in the field. Injected from [main]; left
  /// `null` in tests that don't exercise it (the routing is then a no-op),
  /// mirroring [integrityCheck].
  final CrashLogSink? crashReporter;

  /// One-time first-run collection seed, run during bootstrap right after the
  /// schema migration so the app never opens to a completely empty collection
  /// (seeds "The Baby Rose" by David Kaynor on a fresh, empty install, and
  /// stores the settings only a new install starts with; a no-op on every later
  /// launch — see [SeedService]). Injected from [main]; left
  /// `null` in tests that don't exercise it (the step is then skipped), so a
  /// seed failure is non-fatal to startup, mirroring [integrityCheck].
  final Future<void> Function(
    CompendiumRepositories repos,
    Future<void> Function() onNewInstall,
  )?
  seedInitialCollection;

  /// This installation's device-backup marker, which start-up uses to
  /// recognise a library restored from a device backup and stop it syncing as
  /// the device it came from ([checkRestoredCopy], sync-spec §3.3). Injected
  /// from [main] on Android and iOS; `null` on other platforms and in tests
  /// that don't exercise it, and the check is then skipped.
  final NoBackupMarker? noBackupMarker;

  /// Delivers a shared [CompendiumArchive] file the OS handed the app (AirDrop /
  /// "Open with" / a share intent), including whether native code staged an
  /// app-owned copy for Dart to remove after intake (issue #298, receive side).
  /// Injected from [main] with a real [IncomingFileChannel]; left `null` in
  /// tests that don't exercise intake, which disables the wiring entirely
  /// (no platform-channel traffic), and can be given a fake channel to drive
  /// intake without the OS.
  final IncomingFileChannel? incomingFileChannel;

  /// Reads the bytes of an incoming shared file for [ArchiveIntakeService].
  /// Defaults to the service's disk reader (which enforces the size cap before
  /// reading). Injected in widget tests so intake runs entirely in-memory with
  /// no real file I/O — real disk reads would be started inside the test's
  /// faked-time zone and never complete. Left `null` in production.
  final ArchiveByteReader? incomingFileReader;

  /// Deletes an app-owned incoming staging copy after intake. Defaults to the
  /// asynchronous filesystem deleter in production; injected in widget tests
  /// so cleanup does not depend on real I/O completing inside fake async.
  @visibleForTesting
  final Future<void> Function(String path)? incomingFileDeleter;

  /// Program-page fetcher handed to the [ContraDbProgramImportScreen] opened
  /// from a shared URL (issue #343), so the screen's auto-fetch can be driven
  /// without real network in widget tests. Defaults to `null` in production,
  /// where the screen uses its own network-backed `fetchImportUrl`.
  final UrlFetcher? incomingUrlFetcher;

  /// Fetches the feed for the startup calendar import (#2353). Defaults to
  /// `null`, i.e. [fetchCalendarFeed]; injected in widget tests so the run
  /// makes no network request.
  @visibleForTesting
  final CalendarFeedFetcher? calendarStartupFetcher;

  /// Test-only override for the wall clock used by the startup soft-delete
  /// sweep (see [_bootstrap]). Defaults to `null`, i.e. `DateTime.now()` in
  /// production; widget tests inject a fixed instant so the retention-window
  /// purge assertions don't depend on real wall-clock timing (issue #459
  /// de-flake). It only affects the sweep's `now`; it does not touch the
  /// single-snapshot purge design in [DanceRepository.purgeDeleted].
  final DateTime Function()? nowOverride;

  /// Creates a fresh database facade after an in-process reset. The default
  /// opens the on-device database; the seam keeps reset lifecycle tests
  /// independent from platform storage.
  final AppData Function() appDataFactory;

  /// Creates the window service for replacement databases. When omitted,
  /// replacement services use the production [WindowService] constructor.
  final WindowService Function(SettingsRepository settings)?
  windowServiceFactory;

  /// Resolves the database file used by the reset flow.
  final Future<File> Function() databaseFileResolver;

  /// Deletes the database file during reset.
  final Future<ResetResult> Function(File dbFile) databaseResetter;

  @override
  State<CompendiumApp> createState() => _CompendiumAppState();
}

class _CompendiumAppState extends State<CompendiumApp>
    implements AppScopeTypesSource {
  late AppData _appData;
  late WindowService _windowService;
  late Future<void> _bootstrap;
  late final EditorDraftShutdownController _editorDraftShutdownController;

  /// Determinate progress of the post-migration derived-index rebuild, surfaced
  /// on the [AppBootstrap] loading screen so a large-collection rebuild shows a
  /// progress bar instead of appearing hung (#440). `null` until (and unless) a
  /// rebuild is actually owed; set from [_startupSequence] via the
  /// `onDerivedRebuildProgress` callback that [CompendiumRepositories.ensureMigrated]
  /// forwards to the repository.
  final ValueNotifier<DerivedRebuildProgress?> _derivedRebuildProgress =
      ValueNotifier<DerivedRebuildProgress?>(null);
  final ValueNotifier<DialectsByForm> _dialectNotifier = ValueNotifier(
    DialectsByForm.defaults,
  );
  final _themeNotifier = PreferenceNotifier<AppThemeSelection>(
    key: kAppThemeKey,
    defaultValue: AppThemeSelection.system,
    // The stored value is untrusted (issue #609): a non-string or an unknown
    // name degrades to the System default.
    decode: (Object? v) =>
        AppThemeSelection.forName(v is String ? v : null) ??
        AppThemeSelection.system,
    encode: (v) => v.name,
  );
  // The constructor seam only seeds the first frame; reset and load go through
  // the literal `false` default, so this is `late final` to read the widget.
  late final _requirePerformedForHistoryNotifier = PreferenceNotifier<bool>(
    key: kRequirePerformedForHistoryKey,
    defaultValue: false,
    initialValue: widget.initialRequirePerformedForHistory,
    decode: (Object? v) => v is bool ? v : false,
    encode: (v) => v,
  );
  final _collectionTileFieldsNotifier =
      PreferenceNotifier<Set<CollectionTileField>>(
        key: kCollectionTileVisibleFieldsKey,
        defaultValue: CollectionTileField.all,
        decode: CollectionTileFieldsScope.decodeStored,
        encode: (v) => v.map((f) => f.toJson()).toList(),
      );
  final _danceShareFieldsNotifier = PreferenceNotifier<Set<DanceShareField>>(
    key: kProgramDanceShareFieldsKey,
    defaultValue: DanceShareField.allExceptTunes,
    decode: DanceShareFieldsScope.decodeStored,
    encode: (v) => v.map((f) => f.toJson()).toList(),
  );
  final _collectionHiddenFacetsNotifier = PreferenceNotifier<Set<String>>(
    key: kCollectionHiddenFacetsKey,
    defaultValue: const <String>{},
    decode: CollectionFacetsScope.decodeStored,
    encode: CollectionFacetsScope.encode,
  );
  final _requireEventDateForHistoryNotifier = PreferenceNotifier<bool>(
    key: kRequireEventDateForHistoryKey,
    defaultValue: false,
    decode: (Object? v) => v is bool ? v : false,
    encode: (v) => v,
  );
  // The four performance-tracking toggles. Recency-requires-performed has no
  // default of its own: null follows the global setting until the caller sets it.
  final _recencyRequireEventDateNotifier = PreferenceNotifier<bool>(
    key: kRecencyRequireEventDateKey,
    defaultValue: true,
    decode: (Object? v) => v is bool ? v : true,
    encode: (v) => v,
  );
  final _recencyRequirePerformedNotifier = PreferenceNotifier<bool?>(
    key: kRecencyRequirePerformedKey,
    defaultValue: null,
    decode: (Object? v) => v is bool ? v : null,
    encode: (v) => v,
  );
  final _historyOrderIgnoreUndatedNotifier = PreferenceNotifier<bool>(
    key: kHistoryOrderIgnoreUndatedKey,
    defaultValue: false,
    decode: (Object? v) => v is bool ? v : false,
    encode: (v) => v,
  );
  final _historyOrderIgnoreUnperformedNotifier = PreferenceNotifier<bool>(
    key: kHistoryOrderIgnoreUnperformedKey,
    defaultValue: false,
    decode: (Object? v) => v is bool ? v : false,
    encode: (v) => v,
  );
  final _trackHistoryForAllCallersNotifier = PreferenceNotifier<bool>(
    key: kTrackHistoryForAllCallersKey,
    defaultValue: false,
    decode: (Object? v) => v is bool ? v : false,
    encode: (v) => v,
  );
  // Live so Collection's caller-scoped counts follow an edit or a synced change
  // without a restart (PRES-4). Trimmed on read, as the resolver trims it.
  final _defaultProgramCallerNotifier = PreferenceNotifier<String>(
    key: kDefaultProgramCallerKey,
    defaultValue: '',
    decode: (Object? v) => v is String ? v.trim() : '',
    encode: (v) => v,
  );
  final _venueCallCountNotifier = PreferenceNotifier<int>(
    key: kVenueCallCountKey,
    defaultValue: kVenueCallCountDefault,
    decode: venueCallCountFromStored,
    encode: (v) => v,
  );
  final _sortIgnoreArticlesNotifier = PreferenceNotifier<bool>(
    key: kSortIgnoreArticlesKey,
    defaultValue: true,
    decode: (Object? v) => v is bool ? v : true,
    encode: (v) => v,
  );
  // Tri-state (issue #447): null = unset → follow the OS-level Reduce Motion
  // preference (MediaQuery.disableAnimations); true/false = explicit in-app
  // override. Resolved to an effective bool by ReduceMotionScope.of.
  final _reduceMotionNotifier = PreferenceNotifier<bool?>(
    key: kReduceMotionKey,
    defaultValue: null,
    decode: (Object? v) => v is bool ? v : null,
    encode: (v) => v,
  );
  final _verboseFigureRenderingNotifier = PreferenceNotifier<bool>(
    key: kVerboseFigureRenderingKey,
    defaultValue: false,
    decode: (Object? v) => v is bool ? v : false,
    encode: (v) => v,
  );
  final _canonicalDiscouragedTermsNotifier = PreferenceNotifier<bool>(
    key: kCanonicalDiscouragedTermsKey,
    defaultValue: true,
    decode: (Object? v) => v is bool ? v : true,
    encode: (v) => v,
  );
  final _decimalTurnsNotifier = PreferenceNotifier<bool>(
    key: kDecimalTurnsKey,
    defaultValue: false,
    decode: (Object? v) => v is bool ? v : false,
    encode: (v) => v,
  );
  final _capitalizeFiguresNotifier = PreferenceNotifier<bool>(
    key: kCapitalizeFiguresKey,
    defaultValue: false,
    decode: (Object? v) => v is bool ? v : false,
    encode: (v) => v,
  );
  final _numberedPartHeadingsNotifier = PreferenceNotifier<bool>(
    key: kNumberedPartHeadingsKey,
    defaultValue: false,
    decode: (Object? v) => v is bool ? v : false,
    encode: (v) => v,
  );
  final _figureCountFormatContraNotifier = figureCountFormatNotifier(
    DanceForm.contra,
  );
  final _figureCountFormatSquareNotifier = figureCountFormatNotifier(
    DanceForm.square,
  );
  final _figureCountFormatEcdNotifier = figureCountFormatNotifier(
    DanceForm.ecd,
  );
  final _showGlossaryNotifier = PreferenceNotifier<bool>(
    key: kShowGlossaryKey,
    defaultValue: false,
    decode: (Object? v) => v is bool ? v : false,
    encode: (v) => v,
  );
  final _showCustomFiguresNotifier = PreferenceNotifier<bool>(
    key: kShowCustomFiguresKey,
    defaultValue: false,
    decode: (Object? v) => v is bool ? v : false,
    encode: (v) => v,
  );
  final _showRepertoireNotifier = PreferenceNotifier<bool>(
    key: kShowRepertoireDashboardKey,
    defaultValue: false,
    decode: (Object? v) => v is bool ? v : false,
    encode: (v) => v,
  );
  final _checkChoreographyNotifier = PreferenceNotifier<bool>(
    key: kCheckChoreographyKey,
    defaultValue: false,
    decode: (Object? v) => v is bool ? v : false,
    encode: (v) => v,
  );
  final _suggestionsEnabledNotifier = PreferenceNotifier<bool>(
    key: kSuggestionsEnabledKey,
    defaultValue: false,
    decode: (Object? v) => v is bool ? v : false,
    encode: (v) => v,
  );
  final _eventRulesEnabledNotifier = PreferenceNotifier<bool>(
    key: kEventRulesEnabledKey,
    defaultValue: false,
    decode: (Object? v) => v is bool ? v : false,
    encode: (v) => v,
  );
  final _eventRulesCheckPerformSwapNotifier = PreferenceNotifier<bool>(
    key: kEventRulesCheckPerformSwapKey,
    defaultValue: true,
    decode: (Object? v) => v is bool ? v : true,
    encode: (v) => v,
  );
  final _weekendsAndSeriesNotifier = PreferenceNotifier<bool>(
    key: kWeekendsAndSeriesEnabledKey,
    defaultValue: false,
    decode: (Object? v) => v is bool ? v : false,
    encode: (v) => v,
  );
  final _suggestionsInPerformSwapNotifier = PreferenceNotifier<bool>(
    key: kSuggestionsInPerformSwapKey,
    defaultValue: false,
    decode: (Object? v) => v is bool ? v : false,
    encode: (v) => v,
  );
  final _suggestionSettingsNotifier =
      PreferenceNotifier<SuggestionSettingsRead>(
        key: kSuggestionSettingsKey,
        defaultValue: (settings: SuggestionSettings.defaults, isNewer: false),
        decode: decodeSuggestionSettings,
        encode: encodeSuggestionSettings,
      );
  final _callingCardSettingsNotifier = PreferenceNotifier<CallingCardSettings>(
    key: kCallingCardSettingsKey,
    defaultValue: CallingCardSettings.defaults,
    decode: CallingCardSettings.fromJson,
    encode: (v) => v.toJson(),
  );
  final _keepRemarksNotifier = PreferenceNotifier<bool>(
    key: kKeepBracketedRemarksKey,
    defaultValue: false,
    decode: (Object? v) => v is bool ? v : false,
    encode: (v) => v,
  );
  final _aggressiveBeatsUpdateNotifier = PreferenceNotifier<bool>(
    key: kAggressiveBeatsUpdateKey,
    defaultValue: false,
    decode: (Object? v) => v is bool ? v : false,
    encode: (v) => v,
  );
  final _confirmBeforeDeleteNotifier = PreferenceNotifier<bool>(
    key: kConfirmBeforeDeleteKey,
    defaultValue: false,
    decode: (Object? v) => v is bool ? v : false,
    encode: (v) => v,
  );
  final _undoPromptSecondsNotifier = PreferenceNotifier<int>(
    key: kUndoPromptSecondsKey,
    defaultValue: kUndoPromptDefaultSeconds,
    decode: undoPromptSecondsFromStored,
    encode: (v) => v,
  );
  final _venueEntityModeNotifier = PreferenceNotifier<bool>(
    key: kVenueEntityModeKey,
    defaultValue: false,
    decode: (Object? v) => v is bool ? v : false,
    encode: (v) => v,
  );
  final _autoCommitProgramChangesNotifier = PreferenceNotifier<bool>(
    key: kAutoCommitProgramChangesKey,
    defaultValue: false,
    decode: (Object? v) => v is bool ? v : false,
    encode: (v) => v,
  );
  final _colourDanceThemeNotifier = PreferenceNotifier<bool>(
    key: kColourDanceThemeKey,
    defaultValue: false,
    decode: (Object? v) => v is bool ? v : false,
    encode: (v) => v,
  );
  final _danceSidePanelNotifier = PreferenceNotifier<bool>(
    key: kDanceSidePanelKey,
    defaultValue: false,
    decode: (Object? v) => v is bool ? v : false,
    encode: (v) => v,
  );
  final _setListColorCodingNotifier = PreferenceNotifier<bool>(
    key: kSetListColorCodingKey,
    defaultValue: true,
    decode: (Object? v) => v is bool ? v : true,
    encode: (v) => v,
  );

  /// Desktop-only: lay the shell's navigation across the top instead of down
  /// the left. Absent means off, the rail this app has always used.
  final _horizontalTopNavNotifier = PreferenceNotifier<bool>(
    key: kHorizontalTopNavKey,
    defaultValue: false,
    decode: (Object? v) => v is bool ? v : false,
    encode: (v) => v,
  );

  /// How large the horizontal navigation bar draws its tabs. Absent, or a
  /// size this build does not know, means full size, the rail's scale.
  final _horizontalTopNavSizeNotifier = PreferenceNotifier<TopNavSize>(
    key: kHorizontalTopNavSizeKey,
    defaultValue: TopNavSize.full,
    decode: TopNavSize.decode,
    encode: (v) => v.name,
  );
  final _showPerformedTogglesNotifier = PreferenceNotifier<bool>(
    key: kShowPerformedTogglesKey,
    defaultValue: true,
    decode: (Object? v) => v is bool ? v : true,
    encode: (v) => v,
  );
  final _repeatedDanceNotifier = PreferenceNotifier<RepeatedDanceHandling>(
    key: kRepeatedDanceHandlingKey,
    defaultValue: RepeatedDanceHandling.add,
    decode: RepeatedDanceHandling.fromStored,
    encode: (v) => v.name,
  );
  final _showProgramPayNotifier = PreferenceNotifier<bool>(
    key: kShowProgramPayKey,
    defaultValue: true,
    decode: (Object? v) => v is bool ? v : true,
    encode: (v) => v,
  );
  final _markAllSetsStatusNotifier = PreferenceNotifier<bool>(
    key: kMarkAllSetsStatusKey,
    defaultValue: true,
    decode: (Object? v) => v is bool ? v : true,
    encode: (v) => v,
  );
  final _shareSetListTitleNotifier = PreferenceNotifier<bool>(
    key: kShareSetListIncludeTitleKey,
    defaultValue: true,
    decode: (Object? v) => v is bool ? v : true,
    encode: (v) => v,
  );
  final _shareSetListCallerBandNotifier = PreferenceNotifier<bool>(
    key: kShareSetListIncludeCallerBandKey,
    defaultValue: true,
    decode: (Object? v) => v is bool ? v : true,
    encode: (v) => v,
  );
  final _shareSetListDateVenueNotifier = PreferenceNotifier<bool>(
    key: kShareSetListIncludeDateVenueKey,
    defaultValue: true,
    decode: (Object? v) => v is bool ? v : true,
    encode: (v) => v,
  );
  final _matrixExactBeatCollisionNotifier = PreferenceNotifier<bool>(
    key: kMatrixExactBeatCollisionKey,
    defaultValue: true,
    decode: (Object? v) => v is bool ? v : true,
    encode: (v) => v,
  );
  final _programMatrixColumnsNotifier = PreferenceNotifier<MatrixColumnConfig>(
    key: kProgramMatrixColumnsKey,
    defaultValue: MatrixColumnConfig.empty,
    // A malformed blob falls back to empty (issue #935).
    decode: (Object? v) =>
        MatrixColumnConfig.tryDecode(v) ?? MatrixColumnConfig.empty,
    encode: (v) => v.toJson(),
  );
  final _dateFormatNotifier = DateFormatPreferenceNotifier();
  final _firstDayOfWeekNotifier = PreferenceNotifier<FirstDayOfWeekPref>(
    key: kFirstDayOfWeekKey,
    defaultValue: FirstDayOfWeekPref.system,
    decode: firstDayOfWeekPrefFromStored,
    encode: (v) => v.token,
  );

  /// The user's chosen app-interface locale; `null` follows the system locale.
  /// Drives `MaterialApp.locale` directly, so it is included in the
  /// [Listenable.merge] below and the app re-renders in the selected language
  /// live when it changes. Loaded (and validated against
  /// [AppLocalizations.supportedLocales]) in [_loadPreferences].
  final _localeNotifier = PreferenceNotifier<Locale?>(
    key: kLocaleKey,
    defaultValue: null,
    // The stored tag is untrusted (OWASP): only a supported locale resolves.
    decode: (Object? v) =>
        localeFromStored(v, AppLocalizations.supportedLocales),
    encode: localeToTag,
  );

  /// App-level "tap a tag → show the Collection filtered to it" coordinator
  /// (issue #414). Provided via [CollectionFilterScope] above the root
  /// navigator so pushed detail routes can reach it.
  final CollectionFilterController _collectionFilterController =
      CollectionFilterController();
  late CustomThemesController _customThemes;
  late FormationColorsController _formationColors;
  late DialectLibraries _dialectLibrary;

  /// Owns the user's shorthand → figure(s) mappings (issue #420), consulted by
  /// the free-text entry path. Loaded during bootstrap; exposed via
  /// [ShorthandMappingsScope].
  late ShorthandMappingsController _shorthandMappings;
  late WordingLessonsController _wordingLessons;
  late UserFiguresController _userFigures;

  /// Owns the user's personal walkthrough snippet library (#411): per-figure
  /// step descriptions keyed by figure signature. Loaded during bootstrap;
  /// exposed via [WalkthroughSnippetLibraryScope].
  late WalkthroughSnippetLibraryController _walkthroughSnippets;

  /// Owns the update-check preferences and latest check result (ADR-002 §4/§5).
  /// Loaded during bootstrap; the auto-check (opt-in, default off) is kicked off
  /// once per launch after preferences load.
  late UpdateController _updateController;
  late SyncController _syncController;

  /// Starts a Device Sync pass when the app returns to the foreground (spec
  /// §6.12). The rate limit and the §6.12 gate are the controller's
  /// ([SyncController.onAppResumed]); this only forwards the event. Reads
  /// [_syncController] at the event, so a controller rebuilt by
  /// [_replaceDatabaseBackedServices] is the one asked.
  late final AppLifecycleListener _syncLifecycleListener;

  /// Writes editor drafts still waiting on their autosave debounce when the
  /// app is hidden or paused (PLAT-19). On Android and iOS that is the last
  /// chance before the OS may suspend or kill the process; there is no window
  /// close there to flush them.
  late final AppLifecycleListener _draftLifecycleListener;
  StreamSubscription<Set<TableUpdate>>? _syncChangeSubscription;
  SyncCoordinator? _syncCoordinator;
  Future<void>? _syncCoordinatorDisposeFuture;
  Future<void>? _syncWriterTail;

  /// `true` for the span between a writer boundary ([_runSyncWriter] or
  /// [_runSyncRecordWriter]) claiming exclusivity (just before disposing — or,
  /// for a record writer, holding — whatever coordinator exists) and its own
  /// `operation()` returning. Cleared in the writer's `finally` *before*
  /// that same `finally` calls the writer's post-operation reconfigure, not
  /// after that reconfigure completes: the hazard this flag closes is a sync
  /// pass running concurrently with the writer's `operation()` itself (e.g. a
  /// backup restore's raw writes), and that hazard is over the instant
  /// `operation()` returns, so the flag does not need to — and does not —
  /// survive into the writer's own reconfigure.
  ///
  /// A sync reconfiguration ([_configureSyncCoordinatorNow]) that resolves its
  /// factory while this is true must not install (or start a pass on) the
  /// coordinator it just built: the writer already owns exclusivity, and the
  /// writer's own `finally` reconfigures once it is safe (a record writer
  /// does too: the reconfigure's dispose took its held coordinator, so it has
  /// none to put back). Without this check,
  /// a reconfigure still awaiting `factory(...)` when a writer starts finds
  /// nothing to dispose (the coordinator isn't installed yet), so the
  /// writer's operation (e.g. a backup restore) can run concurrently with a
  /// pass the just-resolved factory starts — the race spec §6.11 forbids.
  bool _syncWriterExclusive = false;
  bool _shutdownRequested = false;

  /// Set when closing begins, so the app can say it is closing rather than
  /// sit unresponsive while drafts are saved and sync finishes.
  final ValueNotifier<bool> _closingNotifier = ValueNotifier(false);

  /// The writer operation that is running, from just after its last
  /// [_shutdownRequested] check until it returns. Shutdown waits for it whole:
  /// it writes through this app's own connection, often in several
  /// transactions. A writer that has not reached its operation yet sees
  /// [_shutdownRequested] and throws before writing anything, so shutdown
  /// does not wait for it, nor for the sync pass it may be waiting on.
  Future<void>? _syncWriterOperation;

  /// Result of the once-per-launch [_runIntegrityCheck]. `false` means the
  /// `PRAGMA quick_check` probe failed, so the ready app surfaces a (non-fatal)
  /// corruption warning. Guarded by [_corruptionBannerShown] so the banner is
  /// only shown once per successful bootstrap.
  bool _dataIntegrityOk = true;
  bool _corruptionBannerShown = false;

  /// Guards the once-per-launch overdue-backup reminder banner (DAT-05). "Not
  /// now" dismisses it for this launch only; nothing is persisted.
  bool _backupReminderShown = false;

  /// Completes once the deferred integrity probe has either passed or (on
  /// failure) has posted its warning banner, so the backup reminder is always
  /// queued *behind* the more important corruption warning rather than ahead
  /// of it. Replaced on each bootstrap run.
  Completer<void> _integrityGate = Completer<void>();

  /// The reminder banner's own controller, so closing it never hides a
  /// different banner that has since become current. Cleared when it closes.
  ScaffoldFeatureController<MaterialBanner, MaterialBannerClosedReason>?
  _backupReminderBanner;

  /// `true` when the once-per-launch integrity probe *threw* (as opposed to
  /// returning `false`). Kept distinct so the advisory banner can tell the user
  /// the check couldn't complete rather than reporting a definitive failure
  /// (issue #458). Reset on each bootstrap run.
  bool _integrityProbeThrew = false;

  /// Routes shared-file imports (issue #298) to a screen and surfaces
  /// snackbars: a global navigator + messenger so the incoming-file handler can
  /// open the imported program and report results from outside the widget tree.
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();

  /// Lets the root-level Ctrl/Cmd-K action reach the shell (tab switching and
  /// the palette-result routing stay the shell's).
  final GlobalKey<AppShellState> _shellKey = GlobalKey<AppShellState>();

  /// Tracks the live route stack so Perform is detected even when a dialog or
  /// sheet of Perform's own is on top of it.
  final PerformRouteObserver _performObserver = PerformRouteObserver();

  /// Opens global search from any route, except while performing a program.
  void _openGlobalSearch() {
    if (_performObserver.performing) return;
    _shellKey.currentState?.openSearch();
  }

  /// The root action for an app-wide command of the keyboard map and the
  /// macOS menu bar (PLAT-7, PLAT-8). Like Ctrl-K, it does nothing while a
  /// program or dance is being performed, so a stray key mid-event cannot
  /// cover the card or ask to leave.
  CallbackAction<T> _shellCommand<T extends Intent>(
    void Function(AppShellState shell) run,
  ) => CallbackAction<T>(
    onInvoke: (_) {
      if (_performObserver.performing) return null;
      final shell = _shellKey.currentState;
      if (shell != null) run(shell);
      return null;
    },
  );

  static bool get _isDesktop => switch (defaultTargetPlatform) {
    TargetPlatform.windows ||
    TargetPlatform.macOS ||
    TargetPlatform.linux => true,
    TargetPlatform.android ||
    TargetPlatform.iOS ||
    TargetPlatform.fuchsia => false,
  };

  /// Goes back one step for Esc, Ctrl/Cmd-W, the menu bar's Close and a
  /// mouse's Back button ([GoBackIntent]).
  ///
  /// First it offers a dismiss to whatever is open, as Esc's default binding
  /// would ([_offerDismiss]): a text field's toolbar, an autocomplete's
  /// options, a drawer, a menu, or a sheet or dialog that a tap outside would
  /// close. Failing that, a page leaves through [NavigatorState.maybePop],
  /// which consults its `PopScope` exactly as the system back gesture does, so
  /// an editor with unsaved changes asks first and Perform asks before it
  /// closes unless its confirmation is turned off. A dialog that does not close on a tap outside stays: it is
  /// waiting for an answer.
  void _goBack() {
    final focused = FocusManager.instance.primaryFocus?.context;
    if (focused != null && _offerDismiss(focused)) return;
    final navigator = _navigatorKey.currentState;
    if (navigator == null) return;
    Route<dynamic>? top;
    navigator.popUntil((route) {
      top = route;
      return true;
    });
    if (top is PageRoute) unawaited(navigator.maybePop());
  }

  /// Offers a dismiss to the nearest `DismissIntent` action above [context],
  /// and returns whether something acted on it.
  ///
  /// Flutter's own dispatch cannot answer that. A text field and an
  /// autocomplete handle `DismissIntent` by closing their toolbar or options
  /// when one is showing, and otherwise pass the intent on to the next action
  /// above them. On a page, the chain ends at an action that is disabled
  /// (the Scaffold's drawer, with no drawer open, or the page route's own),
  /// and a disabled action still stops the key. So Esc, bound to
  /// `DismissIntent` as Flutter binds it, would do nothing in a text field.
  ///
  /// This sends [_DismissProbe] instead. It is a `DismissIntent`, so every
  /// action treats it as one, but when an action passes it on, the lookup goes
  /// by its own type and lands on the root's [_DismissProbeAction], which
  /// continues the chain from where it was passed on. A chain that ends at a
  /// disabled action, or at none, is one where nothing was open.
  bool _offerDismiss(BuildContext context) {
    final action = Actions.maybeFind<Intent>(
      context,
      intent: const DismissIntent(),
    );
    if (action == null) return false;
    bool? passedOnAndHandled;
    _dismissProbes.add((from) => passedOnAndHandled = _offerDismiss(from));
    try {
      final (enabled, _) = Actions.of(
        context,
      ).invokeActionIfEnabled(action, const _DismissProbe(), context);
      if (!enabled) return false;
    } finally {
      _dismissProbes.removeLast();
    }
    return passedOnAndHandled ?? true;
  }

  /// Continuations for the [_DismissProbe]s in flight, innermost last.
  final List<ValueChanged<BuildContext>> _dismissProbes = [];

  final GlobalKey<ScaffoldMessengerState> _messengerKey =
      GlobalKey<ScaffoldMessengerState>();

  /// Subscription to files delivered while the app is running. Null when no
  /// [CompendiumApp.incomingFileChannel] was injected (intake disabled).
  StreamSubscription<IncomingFile>? _incomingFileSub;

  /// Subscription to URLs shared into the app while it is running (issue #343).
  /// Null when no [CompendiumApp.incomingFileChannel] was injected.
  StreamSubscription<String>? _incomingUrlSub;

  /// App-owned staging paths still being processed. Disposal may race with
  /// validation or the review route, so cleanup is idempotently shared by both
  /// the intake future and [dispose].
  final Set<String> _ownedIncomingPaths = <String>{};
  bool _incomingIntakeDisposed = false;

  bool _incomingDanceImporting = false;

  /// Guards the one-time cold-start file check so it runs only once, after the
  /// ready UI is first shown.
  bool _initialFileChecked = false;

  @override
  void initState() {
    super.initState();
    _editorDraftShutdownController =
        widget.editorDraftShutdownController ?? EditorDraftShutdownController();
    _windowService = widget.windowService;
    _initializeDatabaseBackedServices(widget.appData);
    _syncLifecycleListener = AppLifecycleListener(onResume: _onAppResumed);
    _draftLifecycleListener = AppLifecycleListener(
      onHide: _flushPendingEditorDrafts,
      onPause: _flushPendingEditorDrafts,
    );
    widget.applicationShutdownController?.replaceCloseApp(_closeForShutdown);
    // Listen for files opened while the app is running (AirDrop / "Open with"
    // on an already-launched app). The cold-start file is pulled once the ready
    // UI is shown (see [_buildReadyApp]). No-op when intake is not wired.
    final channel = widget.incomingFileChannel;
    if (channel != null) {
      channel.start();
      _incomingFileSub = channel.files.listen(_handleIncomingFile);
      _incomingUrlSub = channel.urls.listen(_handleIncomingUrl);
    }
    _bootstrap = _runBootstrap();
  }

  void _initializeDatabaseBackedServices(AppData appData) {
    _appData = appData;
    _customThemes = CustomThemesController(_appData.repositories.settings);
    _formationColors = FormationColorsController(
      _appData.repositories.settings,
    );
    // The dialect libraries (one per dance form) own dialect state; each
    // form's active dialect flows out through [_dialectNotifier] (read by every
    // ActiveDialectScope consumer) via [_syncActiveDialect].
    _dialectLibrary = DialectLibraries(
      _appData.repositories.settings,
      programs: _appData.repositories.programs,
    );
    _dialectLibrary.addListener(_syncActiveDialect);
    _shorthandMappings = ShorthandMappingsController(
      _appData.repositories.settings,
    );
    _wordingLessons = WordingLessonsController(
      _appData.repositories.wordingLessons,
      keepRemarks: _keepRemarksNotifier,
    );
    _userFigures = UserFiguresController(_appData.repositories.userGlossary);
    _walkthroughSnippets = WalkthroughSnippetLibraryController(
      _appData.repositories.settings,
    );
    _updateController = UpdateController(
      _appData.repositories.settings,
      onMacosShutdown: _windowService.closeForUpdate,
      temporaryDirectoryProvider: widget.updateTemporaryDirectoryProvider,
    );
    _syncedSettingsReload = SyncedSettingsReload(
      reload: () async {
        // A reload a database replacement overtook has nothing left to load
        // into: the controllers it would reach are disposed.
        if (!mounted || !identical(appData, _appData)) return;
        await _loadPreferences(includeDeviceState: false);
      },
      // Any read on the main connection will do: see [SyncedSettingsReload].
      fence: () => _guardedControllerLoad(
        'sync.settings_reload_fence',
        () => appData.repositories.settings.contains(kShorthandMappingsKey),
      ),
    );
    _syncController = SyncController(
      settings: _appData.repositories.settings,
      coordinator: () => _syncCoordinator,
      reconfigure: _configureSyncCoordinator,
      syncLocal: _appData.repositories.syncLocal,
      runExclusive: _runSyncWriter,
      pairingProbeFactory: widget.syncPairingProbeFactory,
      classifier: widget.syncNetworkClassifier,
      debounce: widget.syncDebounce,
      onSettingsApplied: () => unawaited(_reloadSyncedSettings()),
    );
    // The production coordinator invalidates the main connection's live
    // queries before its pass's own `coordinator.trigger()` call returns
    // (issue: post-apply invalidation scheduling a redundant pass); route
    // that signal through the controller so it can tell its own
    // invalidation apart from a genuine local edit landing in the same
    // instant, rather than scheduling a pointless follow-up pass after every
    // pass that applied anything.
    widget.productionSyncCoordinatorFactory?.onBeforeAppliedInvalidation =
        _syncController.expectSyncAppliedInvalidation;
    // Each attach mints a device ID inside the factory; that write is sync
    // bookkeeping, not an edit that should schedule a second pass.
    widget.productionSyncCoordinatorFactory?.onBeforeDeviceIdMinted =
        _syncController.expectOwnSettingsWrite;
    // Local writes schedule one debounced automatic pass (spec §6.12). Settings
    // rows are reported separately because shareable preferences are sync
    // records too, while the controller's own bookkeeping writes to that table
    // must not re-trigger a pass.
    _syncChangeSubscription = _appData.repositories.db.tableUpdates().listen((
      updates,
    ) {
      final tables = {for (final u in updates) u.table};
      if (tables.contains('settings')) {
        _syncedSettingsReload.noteSettingsWrite();
      }
      _syncController.notifyTableUpdates(tables);
    });
  }

  void _replaceDatabaseBackedServices() {
    // Controllers retain their SettingsRepository, so they must be recreated
    // with the replacement database rather than reusing closed repositories.
    //
    // Every preference notifier is reset to its default synchronously here,
    // before the replacement bootstrap has read the stored values back, so on
    // Retry or Reset the recovery screen can briefly re-theme to the system
    // theme and English until the bootstrap applies them. Accepted: the screen
    // is transient and nothing is lost, only shown in defaults for that moment.
    _resetAppPreferenceNotifiers();
    _windowService.dispose();
    _customThemes.dispose();
    _formationColors.dispose();
    _dialectLibrary.removeListener(_syncActiveDialect);
    _dialectLibrary.dispose();
    _shorthandMappings.dispose();
    _wordingLessons.dispose();
    _userFigures.dispose();
    _walkthroughSnippets.dispose();
    _updateController.dispose();
    unawaited(_syncChangeSubscription?.cancel());
    _syncController.dispose();
    _syncCoordinator = null;

    final appData = widget.appDataFactory();
    _windowService =
        widget.windowServiceFactory?.call(appData.repositories.settings) ??
        WindowService(
          appData.repositories.settings,
          onClose:
              widget.applicationShutdownController?.close ?? _closeForShutdown,
        );
    _initializeDatabaseBackedServices(appData);
    widget.applicationShutdownController?.replaceCloseApp(_closeForShutdown);
  }

  Future<void> _disposeSyncCoordinator() {
    final existing = _syncCoordinatorDisposeFuture;
    if (existing != null) return existing;

    final coordinator = _syncCoordinator;
    _syncCoordinator = null;
    _syncController.attachCoordinator(null);
    final future = Future<void>.sync(() async {
      await coordinator?.dispose();
    });
    _syncCoordinatorDisposeFuture = future;
    future
        .whenComplete(() => _clearSyncCoordinatorDisposeFuture(future))
        .ignore();
    return future;
  }

  /// The writer boundary for a restore or an import: disposes the
  /// coordinator, awaiting its in-flight pass, runs [operation], then rebuilds
  /// the coordinator from current settings with an app-start pass (spec §6.11).
  Future<T> _runSyncWriter<T>(Future<T> Function() operation) =>
      _runSyncWriterBoundary(operation, keepCoordinator: false);

  /// The writer boundary for a write that changes records the way an ordinary
  /// local edit does — a sync review-queue resolution — rather than replacing
  /// the library or the sync configuration.
  ///
  /// It is serialized with every other writer and, once its operation has
  /// started, awaited by shutdown, and the operation still starts only after
  /// the in-flight pass has finished: the
  /// coordinator is held ([SyncCoordinator.hold]), so no pass starts until the
  /// operation returns. A trigger arriving meanwhile — including one that
  /// read the coordinator before the hold — is deferred, not refused, and
  /// runs on [SyncCoordinator.release]. But the coordinator is kept rather
  /// than rebuilt, and no pass of the writer's own follows: a rebuild would
  /// start a full pass the next resolve then had to wait for, and would
  /// discard its session state, so a declined "replace the collection" prompt
  /// came back. The write's own table events schedule the usual debounced
  /// pass. If a reconfigure or shutdown disposed the held coordinator
  /// meanwhile, this falls back to [_runSyncWriter]'s rebuild.
  Future<T> _runSyncRecordWriter<T>(Future<T> Function() operation) =>
      _runSyncWriterBoundary(operation, keepCoordinator: true);

  Future<T> _runSyncWriterBoundary<T>(
    Future<T> Function() operation, {
    required bool keepCoordinator,
  }) async {
    final prior = _syncWriterTail;
    final release = Completer<void>();
    final tail = release.future;
    _syncWriterTail = tail;
    try {
      if (prior != null) await prior;
      if (_shutdownRequested) {
        throw StateError('cannot start a database writer during shutdown');
      }
      // Claimed before disposing so a reconfigure whose factory is still
      // resolving cannot install a coordinator (or start a pass) once it
      // returns — it must find `_syncWriterExclusive` true and back off. See
      // the field doc for the race this closes.
      _syncWriterExclusive = true;
      SyncCoordinator? held;
      try {
        if (keepCoordinator) {
          held = await _holdSyncCoordinator();
        } else {
          await _disposeSyncCoordinator();
        }
        if (_shutdownRequested) {
          throw StateError('cannot start a database writer during shutdown');
        }
        return await _trackSyncWriterOperation(operation);
      } finally {
        // Released before the writer's own reconfigure so that call — unlike
        // one racing in from outside — is free to install its coordinator.
        _syncWriterExclusive = false;
        if (!_shutdownRequested && mounted) {
          if (held != null && identical(_syncCoordinator, held)) {
            // Still installed, so nothing disposed it: let it run again,
            // starting any trigger it deferred.
            held.release();
          } else {
            await _configureSyncCoordinator();
          }
        }
      }
    } finally {
      if (!release.isCompleted) release.complete();
      if (identical(_syncWriterTail, tail)) _syncWriterTail = null;
    }
  }

  /// Holds the live coordinator and waits for its running pass to finish, for
  /// [_runSyncRecordWriter]. Returns it, or `null` when none is installed.
  /// Called with [_syncWriterExclusive] already set, so no reconfigure can
  /// install another while this waits. The coordinator stays installed, so
  /// a trigger, or a decline of the replacement prompt, still reaches it.
  /// [_disposeSyncCoordinator] disposes it as usual if a reconfigure or
  /// shutdown supersedes it, which the writer sees as it no longer being
  /// installed.
  Future<SyncCoordinator?> _holdSyncCoordinator() async {
    final disposing = _syncCoordinatorDisposeFuture;
    if (disposing != null) await disposing;
    final coordinator = _syncCoordinator;
    if (coordinator == null) return null;
    await coordinator.hold();
    return coordinator;
  }

  void _clearSyncCoordinatorDisposeFuture(Future<void> future) {
    if (identical(_syncCoordinatorDisposeFuture, future)) {
      _syncCoordinatorDisposeFuture = null;
    }
  }

  void _flushPendingEditorDrafts() {
    if (_shutdownRequested) return;
    unawaited(_editorDraftShutdownController.flushPending());
  }

  /// Runs [operation] as the current [_syncWriterOperation]. Call it
  /// synchronously after the last [_shutdownRequested] check.
  Future<T> _trackSyncWriterOperation<T>(Future<T> Function() operation) async {
    final running = Completer<void>();
    final tracked = running.future;
    _syncWriterOperation = tracked;
    try {
      return await operation();
    } finally {
      running.complete();
      if (identical(_syncWriterOperation, tracked)) {
        _syncWriterOperation = null;
      }
    }
  }

  /// Closes the app's database for a window close or an OS terminate.
  ///
  /// The order matters (FAIL-12). A writer already inside its operation is
  /// waited for whole, because it writes through this connection. Editor
  /// drafts are flushed next, before anything waits on the network, so a
  /// caller who gives up and kills the app still keeps them. Only then is the
  /// sync pass waited for, and only for [CompendiumApp.shutdownSyncPassWait].
  Future<void> _closeForShutdown() async {
    _shutdownRequested = true;
    if (mounted) _closingNotifier.value = true;
    final operation = _syncWriterOperation;
    if (operation != null) await operation;
    await _editorDraftShutdownController.flushAll();
    await _awaitSyncPassForShutdown();
    await _appData.close();
  }

  /// Disposes the sync coordinator, waiting for its running pass for at most
  /// [CompendiumApp.shutdownSyncPassWait]. Past the bound, the dispose carries
  /// on unawaited; see [kShutdownSyncPassWait] for why that is safe.
  Future<void> _awaitSyncPassForShutdown() async {
    final dispose = _disposeSyncCoordinator();
    try {
      await dispose.timeout(widget.shutdownSyncPassWait);
    } on TimeoutException catch (error, stackTrace) {
      // Not a fault: the caller asked to close and the pass is still on the
      // network. Logged so a slow close is diagnosable.
      logCaughtErrorTypeOnly(
        error,
        stackTrace,
        source: 'main.shutdown_sync_wait',
      );
      dispose.ignore();
    }
  }

  /// Every settings-backed preference, in one place: the reset and the load
  /// iterate this list, so a preference listed here cannot be left out of
  /// either. (The dialect is not here: it comes from the dialect library, not a
  /// settings key.)
  late final List<PreferenceNotifier<Object?>> _preferences = [
    _requirePerformedForHistoryNotifier,
    _requireEventDateForHistoryNotifier,
    _recencyRequireEventDateNotifier,
    _recencyRequirePerformedNotifier,
    _historyOrderIgnoreUndatedNotifier,
    _historyOrderIgnoreUnperformedNotifier,
    _trackHistoryForAllCallersNotifier,
    _defaultProgramCallerNotifier,
    _sortIgnoreArticlesNotifier,
    _reduceMotionNotifier,
    _verboseFigureRenderingNotifier,
    _canonicalDiscouragedTermsNotifier,
    _decimalTurnsNotifier,
    _capitalizeFiguresNotifier,
    _numberedPartHeadingsNotifier,
    _figureCountFormatContraNotifier,
    _figureCountFormatSquareNotifier,
    _figureCountFormatEcdNotifier,
    _showGlossaryNotifier,
    _showCustomFiguresNotifier,
    _showRepertoireNotifier,
    _checkChoreographyNotifier,
    _suggestionsEnabledNotifier,
    _eventRulesEnabledNotifier,
    _eventRulesCheckPerformSwapNotifier,
    _weekendsAndSeriesNotifier,
    _suggestionsInPerformSwapNotifier,
    _suggestionSettingsNotifier,
    _callingCardSettingsNotifier,
    _aggressiveBeatsUpdateNotifier,
    _keepRemarksNotifier,
    _confirmBeforeDeleteNotifier,
    _undoPromptSecondsNotifier,
    _venueEntityModeNotifier,
    _autoCommitProgramChangesNotifier,
    _colourDanceThemeNotifier,
    _danceSidePanelNotifier,
    _setListColorCodingNotifier,
    _horizontalTopNavNotifier,
    _horizontalTopNavSizeNotifier,
    _showPerformedTogglesNotifier,
    _repeatedDanceNotifier,
    _showProgramPayNotifier,
    _markAllSetsStatusNotifier,
    _shareSetListTitleNotifier,
    _shareSetListCallerBandNotifier,
    _shareSetListDateVenueNotifier,
    _matrixExactBeatCollisionNotifier,
    _themeNotifier,
    _collectionTileFieldsNotifier,
    _danceShareFieldsNotifier,
    _collectionHiddenFacetsNotifier,
    _venueCallCountNotifier,
    _programMatrixColumnsNotifier,
    _dateFormatNotifier,
    _firstDayOfWeekNotifier,
    _localeNotifier,
  ];

  void _resetAppPreferenceNotifiers() {
    _dialectNotifier.value = DialectsByForm.defaults;
    for (final p in _preferences) {
      p.reset();
    }
  }

  void _startBootstrap() {
    _corruptionBannerShown = false;
    _backupReminderShown = false;
    _backupReminderBanner = null;
    _integrityGate = Completer<void>();
    // The deferred probe re-runs after this bootstrap succeeds; clear any
    // verdict from a previous database so it cannot raise a stale banner.
    _dataIntegrityOk = true;
    _integrityProbeThrew = false;
    // Let AppBootstrap subscribe before running a replacement bootstrap, so a
    // synchronously failing preflight is still delivered to its recovery UI.
    final bootstrap = Completer<void>();
    _bootstrap = bootstrap.future;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      try {
        await _runBootstrap();
        bootstrap.complete();
      } on Object catch (error, stackTrace) {
        // diagnostics: silent — already logged (main.bootstrap) by
        // `_runBootstrap`; the FutureBuilder surfaces it in the recovery UI.
        bootstrap.completeError(error, stackTrace);
      }
    });
  }

  /// Runs [_startupSequence], recording any failure in the crash log (source
  /// `main.bootstrap`) exactly once before rethrowing it to the recovery UI.
  Future<void> _runBootstrap() async {
    // A shared file stays staged until the next share, as the receiving app
    // may not have read it when the share sheet closed; delete what the last
    // run left. Once per process (later calls do nothing), at the first
    // attempt and not the first success: the recovery screen a failed
    // bootstrap shows can share a recovery copy, and a Reset then bootstraps
    // again while that copy may still be being read. It reads no database.
    // Local and silent, like the sweeps at the end of a bootstrap.
    if (!kIsWeb) {
      unawaited(clearLeftoverSharedFiles(platform: defaultTargetPlatform));
    }
    try {
      await _startupSequence();
    } on Object catch (error, stackTrace) {
      logCaughtError(error, stackTrace, source: 'main.bootstrap');
      rethrow;
    }
  }

  /// Mirrors each form's resolved active dialect into [_dialectNotifier] so
  /// every `ActiveDialectScope` consumer sees changes live.
  void _syncActiveDialect() {
    _dialectNotifier.value = _dialectLibrary.active;
  }

  /// Handles a shared [CompendiumArchive] file (issue #298, receive side) the OS
  /// handed the app, routing it through the same import review/consent screen the
  /// manual imports use (issue #432) — nothing is committed until the user
  /// confirms.
  ///
  /// The file is **untrusted input**: [ArchiveIntakeService] enforces the size
  /// cap, validates that the file is a readable archive, and never throws — a
  /// bad file resolves to a rejection message shown in a snackbar and **writes
  /// nothing** (fail closed). A valid bundle is decoded Dart-side *before* any UI renders,
  /// then handed to [ImportReviewScreen], which previews it, applies per-entity
  /// dispositions, and commits (dances + programs + venues) only on the user's
  /// confirmation — showing the import result, with Undo, afterwards.
  Future<void> _handleIncomingFile(IncomingFile incomingFile) async {
    _trackOwnedIncomingFile(incomingFile);
    if (_incomingIntakeDisposed) {
      await _cleanupOwnedIncomingFile(incomingFile.path);
      return;
    }
    try {
      // Native refused to stage an over-cap file, or a desktop open named a
      // file the app won't read: there is no path to read or delete, so
      // surface the same rejection intake would have produced.
      final rejection = incomingFile.rejection;
      if (rejection != null) {
        if (!mounted) return;
        _showIncomingFileRejection(switch (rejection) {
          IncomingFileRejection.tooLarge =>
            ArchiveIntakeRejectionReason.tooLarge,
          IncomingFileRejection.unreadable =>
            ArchiveIntakeRejectionReason.unreadable,
        });
        return;
      }
      final intake = ArchiveIntakeService(readBytes: widget.incomingFileReader);
      final validation = await intake.validateFromPath(incomingFile.path);
      if (!mounted) return;

      if (validation.isRejected) {
        _showIncomingFileRejection(validation.reason!);
        return;
      }

      await _navigatorKey.currentState?.push(
        MaterialPageRoute<void>(
          builder: (_) => ImportReviewScreen(
            sources: defaultImportSources(),
            sharedBundle: SharedBundleImport(
              json: validation.json!,
              archive: validation.archive!,
              entityCount: validation.entityCount,
            ),
          ),
        ),
      );
    } finally {
      // Lets the next coalesced desktop open through (PLAT-3).
      widget.incomingFileChannel?.fileHandled(incomingFile);
      await _cleanupOwnedIncomingFile(incomingFile.path);
    }
  }

  void _showIncomingFileRejection(ArchiveIntakeRejectionReason reason) =>
      _showIncomingRejection(
        (l10n) => archiveIntakeRejectionMessage(l10n, reason),
      );

  /// Shows an incoming share's refusal; [message] picks the wording, which
  /// differs for a file and for a dance code (#2335).
  void _showIncomingRejection(String Function(AppLocalizations l10n) message) {
    final messenger = _messengerKey.currentState;
    final messengerContext = _messengerKey.currentContext;
    if (messenger == null ||
        messengerContext == null ||
        !messengerContext.mounted) {
      return;
    }
    final l10n = AppLocalizations.of(messengerContext);
    messenger.showSnackBar(
      SnackBar(
        key: const ValueKey('shared-import-error'),
        content: Text(message(l10n)),
      ),
    );
  }

  void _trackOwnedIncomingFile(IncomingFile incomingFile) {
    if (incomingFile.appOwned) _ownedIncomingPaths.add(incomingFile.path);
  }

  Future<void> _cleanupOwnedIncomingFile(String path) async {
    if (!_ownedIncomingPaths.remove(path)) return;
    await _deleteIncomingFile(path);
  }

  Future<void> _deleteIncomingFile(String path) async {
    try {
      final deleter = widget.incomingFileDeleter;
      if (deleter != null) {
        await deleter(path);
        return;
      }
      final stagedFile = File(path);
      if (await stagedFile.exists()) {
        await stagedFile.delete();
      }
    } on Object catch (error, stackTrace) {
      logCaughtErrorTypeOnly(
        error,
        stackTrace,
        source: 'main._handleIncomingFile.cleanup',
      );
    }
  }

  /// Handles a URL shared into the app from the OS share sheet / an
  /// `ACTION_SEND` intent (issue #343) — e.g. a supported ContraDB program or
  /// single-dance page shared from Safari or Chrome.
  ///
  /// The raw string is **untrusted OS input**: any app or user can share any
  /// string here. It is OWASP-validated at this ingest boundary by
  /// [extractSharedContraDbProgramUrl] / [extractSharedDanceLink] — which pull
  /// exactly one `https` URL token out of the payload (Chrome/Samsung Internet
  /// share a bare URL; Firefox shares `"title\nurl"`), then require a
  /// source-allowlisted program or dance-page shape *before* it reaches an
  /// import pipeline. A bad share surfaces a generic snackbar (never echoing
  /// the raw input) and never navigates or writes.
  ///
  /// A `ccdance:` link (issue #2335) is routed first, to
  /// [_handleIncomingDanceLink]: it carries a dance, not a page to fetch.
  Future<void> _handleIncomingUrl(String raw) async {
    if (looksLikeDanceLink(raw)) {
      await _handleIncomingDanceLink(raw);
      return;
    }
    String? programUrl;
    SharedDanceLink? danceLink;
    try {
      programUrl = extractSharedContraDbProgramUrl(raw);
    } on UrlFetchException {
      try {
        danceLink = extractSharedDanceLink(raw);
      } on UrlFetchException catch (_, danceStackTrace) {
        const error = UrlFetchException(
          UrlFetchFailureReason.unsupportedSharedLink,
        );
        logCaughtError(
          error,
          danceStackTrace,
          source: 'main._handleIncomingUrl',
        );
        if (!mounted) return;
        final navContext = _navigatorKey.currentContext;
        if (navContext == null || !navContext.mounted) return;
        _messengerKey.currentState?.showSnackBar(
          SnackBar(
            key: const ValueKey('shared-url-import-error'),
            content: Text(
              importErrorMessage(AppLocalizations.of(navContext), error),
            ),
          ),
        );
        return;
      }
    }

    if (danceLink != null) {
      await _openIncomingDancePreview(danceLink);
      return;
    }

    if (!mounted || programUrl == null) return;
    await _navigatorKey.currentState?.push(
      MaterialPageRoute<void>(
        builder: (_) => ContraDbProgramImportScreen(
          initialUrl: programUrl,
          programFetcher: widget.incomingUrlFetcher,
        ),
      ),
    );
  }

  /// Opens a dance link (issue #2335) — the `ccdance://` link in a dance's QR
  /// code, handed over by the phone's camera app — in the same import review
  /// an opened share file gets ([_handleIncomingFile]). Nothing is written
  /// until the user commits, and the result offers Undo.
  ///
  /// The link is **untrusted input**: any web page or app can open one.
  /// [validateDanceLink] caps its length and inflated size before reading it,
  /// then validates the archive as a file's bytes are. A link that cannot be
  /// read, or an archive intake refuses, gets a snackbar that never echoes the
  /// link. No network is involved.
  Future<void> _handleIncomingDanceLink(String raw) async {
    if (_incomingIntakeDisposed) return;
    final ArchiveIntakeValidation validation;
    try {
      validation = await validateDanceLink(raw);
    } on DanceLinkException catch (e, stackTrace) {
      // Log-safe: the exception carries only its typed failure, never the link.
      logCaughtError(e, stackTrace, source: 'main._handleIncomingDanceLink');
      if (!mounted) return;
      final messengerContext = _messengerKey.currentContext;
      if (messengerContext == null || !messengerContext.mounted) return;
      _messengerKey.currentState?.showSnackBar(
        SnackBar(
          key: const ValueKey('dance-link-error'),
          content: Text(
            danceLinkRefusalMessage(
              AppLocalizations.of(messengerContext),
              e.failure,
            ),
          ),
        ),
      );
      return;
    }
    if (!mounted) return;
    if (validation.isRejected) {
      _showIncomingRejection(
        (l10n) => danceLinkIntakeRejectionMessage(l10n, validation.reason!),
      );
      return;
    }
    await _navigatorKey.currentState?.push(
      MaterialPageRoute<void>(
        builder: (_) => ImportReviewScreen(
          sources: defaultImportSources(),
          sharedBundle: SharedBundleImport(
            json: validation.json!,
            archive: validation.archive!,
            entityCount: validation.entityCount,
          ),
        ),
      ),
    );
  }

  Future<void> _beginIncomingReimport(DanceDetailData detail) async {
    final context = _navigatorKey.currentContext;
    if (context == null || !context.mounted) return;
    await DanceReimportCoordinator(
      repos: _appData.repositories,
      callersBox: CallersBoxOnline(jsonFetcher: widget.incomingUrlFetcher),
      contraDb: ContraDbOnline(htmlFetcher: widget.incomingUrlFetcher),
    ).open(context, detail);
  }

  Future<void> _openIncomingDancePreview(SharedDanceLink link) async {
    final navigator = _navigatorKey.currentState;
    final navContext = _navigatorKey.currentContext;
    if (navigator == null || navContext == null || !navContext.mounted) return;

    final OnlineSearchService service;
    final OnlineSearchResultRow result;
    switch (link.source) {
      case SharedDanceSource.callersBox:
        service = CallersBoxOnline(jsonFetcher: widget.incomingUrlFetcher);
        result = OnlineSearchResultRow(
          source: OnlineSource.callersBox,
          id: link.id,
          name: '',
          author: '',
          formation: '',
        );
      case SharedDanceSource.contraDb:
        service = ContraDbOnline(htmlFetcher: widget.incomingUrlFetcher);
        result = OnlineSearchResultRow(
          source: OnlineSource.contraDb,
          id: link.id,
          name: '',
          author: '',
          formation: '',
        );
    }

    showDialog<void>(
      context: navContext,
      barrierDismissible: false,
      builder: (_) => const Center(
        child: CircularProgressIndicator(
          key: ValueKey('incoming-dance-preview-loading'),
        ),
      ),
      animationStyle: AppMotion.styleFor(navContext),
    );

    late OnlinePreview preview;
    try {
      preview = await service.loadPreview(_appData.repositories, result);
    } on UrlFetchException catch (e, stackTrace) {
      // UrlFetchException is log-safe by construction (typed reason + status/
      // timeout fields only, never a URL or raw prose — see
      // `import_io.dart`'s `UrlFetchException` doc), so it's always logged
      // here regardless of whether there's a mounted surface to also show it.
      logCaughtError(e, stackTrace, source: 'main._openIncomingDancePreview');
      if (!mounted || !navContext.mounted) return;
      navigator.pop();
      _messengerKey.currentState?.showSnackBar(
        SnackBar(
          content: Text(importErrorMessage(AppLocalizations.of(navContext), e)),
        ),
      );
      return;
    } catch (e, stackTrace) {
      logCaughtErrorTypeOnly(
        e,
        stackTrace,
        source: 'main._openIncomingDancePreview',
      );
      if (!mounted || !navContext.mounted) return;
      navigator.pop();
      _messengerKey.currentState?.showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(
              navContext,
            ).onlineLoadError(service.source.label),
          ),
        ),
      );
      return;
    }

    if (!mounted) return;
    navigator.pop();
    final imported = await navigator.push<OnlineImportResult>(
      MaterialPageRoute<OnlineImportResult>(
        builder: (_) => DanceDetailScreen.preview(
          data: preview.detail,
          onImport: () => _importIncomingDance(service, preview),
        ),
      ),
    );
    if (!mounted || !navContext.mounted || imported == null) return;
    final danceId = imported.danceId;
    Route<void>? landed;
    if (imported.danceCount == 1 && danceId != null) {
      landed = MaterialPageRoute<void>(
        builder: (_) => DanceDetailScreen(
          danceId: danceId,
          onReimport: _beginIncomingReimport,
        ),
      );
      // Not awaited: the confirmation, and its Undo, belong on the dance's
      // page, not after the user has left it (INTAKE-5).
      unawaited(navigator.push(landed));
    }
    final messenger = _messengerKey.currentState;
    if (messenger == null) return;
    showOnlineImportSnackBar(
      messenger,
      l10n: AppLocalizations.of(navContext),
      result: imported,
      repos: _appData.repositories,
      accessibleNavigation: MediaQuery.accessibleNavigationOf(navContext),
      onDanceRemoved: () {
        final route = landed;
        if (route != null && route.isCurrent) navigator.removeRoute(route);
      },
    );
  }

  Future<void> _importIncomingDance(
    OnlineSearchService service,
    OnlinePreview preview,
  ) async {
    if (_incomingDanceImporting) return;
    _incomingDanceImporting = true;
    final navigator = _navigatorKey.currentState;
    final navContext = _navigatorKey.currentContext;
    if (navigator == null || navContext == null || !navContext.mounted) {
      _incomingDanceImporting = false;
      return;
    }
    final l10n = AppLocalizations.of(navContext);
    try {
      final imported = await resolveAndImportOnline(
        navContext,
        service: service,
        repos: _appData.repositories,
        preview: preview,
        l10n: l10n,
      );
      if (imported == null || !mounted) return; // cancelled, or gone
      if (mounted && navigator.canPop()) navigator.pop(imported);
    } on UrlFetchException catch (e, stackTrace) {
      logCaughtError(e, stackTrace, source: 'main._importIncomingDance');
      if (mounted) {
        _messengerKey.currentState?.showSnackBar(
          SnackBar(content: Text(importErrorMessage(l10n, e))),
        );
      }
    } catch (e, stackTrace) {
      logCaughtErrorTypeOnly(
        e,
        stackTrace,
        source: 'main._importIncomingDance',
      );
      if (mounted) {
        _messengerKey.currentState?.showSnackBar(
          SnackBar(content: Text(l10n.onlineImportError)),
        );
      }
    } finally {
      _incomingDanceImporting = false;
    }
  }

  /// Consent seam for the pre-migration snapshot guard (issue #442). Passed to
  /// [runMigrationPreflight] and invoked *only* when the automatic pre-upgrade
  /// backup fails. Because the preflight is the very first bootstrap step — the
  /// full app UI doesn't exist yet — this pumps a blocking dialog on the root
  /// navigator (over the bootstrap loading screen) that spells out the
  /// data-loss risk and names the likely cause, then returns the user's
  /// explicit choice: `true` to migrate without a backup, `false` (the safe
  /// default) to abort startup. Returning `false` makes the guard throw
  /// [MigrationSnapshotAborted], which the [AppBootstrap] terminal screen
  /// renders — so no schema change happens until the user decides.
  Future<bool> _confirmProceedWithoutBackup(SnapshotFailure failure) async {
    // The root navigator's overlay may not be mounted for the first frame yet
    // (the snapshot can fail before the app has settled). Wait for it; if it
    // never becomes available there is no way to ask, so fail closed.
    await WidgetsBinding.instance.endOfFrame;
    final context = _navigatorKey.currentContext;
    if (context == null || !context.mounted) return false;

    final l10n = AppLocalizations.of(context);
    final proceed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => PopScope(
        canPop: false,
        child: AlertDialog(
          icon: const Icon(Icons.warning_amber_outlined),
          title: Text(l10n.migrationSnapshotConsentTitle),
          content: Text(migrationSnapshotConsentBody(l10n, failure)),
          actions: [
            // Safest choice is the default: Quit, autofocused so a keyboard
            // Enter/confirm aborts rather than proceeding without a backup.
            TextButton(
              autofocus: true,
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(l10n.migrationSnapshotConsentQuit),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(l10n.migrationSnapshotConsentProceed),
            ),
          ],
        ),
      ),
      animationStyle: AppMotion.styleFor(context),
    );
    // A dismissed dialog (blocked above, but belt-and-braces) is the safe
    // default: decline, so the guard fails closed.
    return proceed ?? false;
  }

  Future<void> _startupSequence() async {
    // Data-safety preflight, before anything opens the database (Phase 7):
    // move a database an earlier build left in a legacy location into place,
    // refuse to open a file written by a newer build (routes to the error
    // screen) and snapshot the file before a pending upgrade migration or a
    // one-time repair `ensureMigrated` still owes. Runs first so no drift
    // open — including the window restore below — precedes it.
    if (widget.migrationPreflight != null) {
      await widget.migrationPreflight!(_confirmProceedWithoutBackup);
    }
    // Restore the last-known desktop window size/position (no-op off desktop).
    // This reads the persisted frame, which forces the database open, so it
    // runs here — inside the bootstrapped future gated by [AppBootstrap] —
    // rather than before `runApp`. A corrupt/locked database therefore surfaces
    // on the error/retry screen instead of throwing out of `main` and leaving a
    // blank window with no way to recover (Stage 1.6).
    await _windowService.initialize();
    // Reset progress at the start of each attempt (retry re-runs this) so a
    // prior run's final value never lingers on the loading screen.
    _derivedRebuildProgress.value = null;
    await _appData.repositories.ensureMigrated(
      onDerivedRebuildProgress: (progress) =>
          _derivedRebuildProgress.value = progress,
      // A pass that does not stop startup (the borrowed-figure upgrade)
      // reports what it could not do here. A dance it could not write waits
      // for its next save or the next sync pass that applies a dance; only a
      // pass that throws outright runs again at the next open.
      onRecoverableError: (error, stack) =>
          logCaughtError(error, stack, source: 'startup.ensure_migrated'),
    );
    try {
      await widget.releaseRepairSnapshotPin?.call();
    } catch (error, stackTrace) {
      // Never fatal: a stale pin keeps one extra copy, and until a launch owing
      // nothing releases it, stops a newer repair debt pinning its own.
      logCaughtError(error, stackTrace, source: 'startup.release_snapshot_pin');
    }
    // First-run seed (issue: "first launch is never empty"): insert exactly one
    // seed dance on a fresh, empty install so the collection is never empty,
    // store the settings only a new install starts with, and never again
    // thereafter (idempotent via a settings latch; safe to skip
    // for an already-populated collection). Best-effort: a failure to load the
    // bundled seed asset must not brick startup, so it is caught and swallowed
    // here (advisory, like the integrity probe below) rather than routed to the
    // error/retry screen. The seam is null in tests that don't exercise it.
    if (widget.seedInitialCollection != null) {
      try {
        await widget.seedInitialCollection!(
          _appData.repositories,
          _storeNewInstallSettings,
        );
      } catch (error, stackTrace) {
        // Intentionally non-fatal: the app still opens (empty at worst), and
        // the seed latch stays unset so a later launch can retry. Log the
        // failure (like the backup/export paths) so a missing or invalid
        // bundled asset is diagnosable in the field rather than silent.
        if (kDebugMode) {
          debugPrint('First-run seed failed: $error\n$stackTrace');
        }
        logCaughtError(error, stackTrace, source: 'main.first-run-seed');
      }
    }
    // Finish any permanent delete the user already chose (LIFE-2): erase the
    // item, or blank it if Device Sync published it. This is the user's own
    // decision rather than an expiry, so it runs whatever the retention
    // setting. It catches items marked by a build that predates blanking, on
    // this device or a peer. A failure is logged and retried next launch.
    final sweepNow = (widget.nowOverride ?? () => DateTime.now().toUtc())();
    try {
      await _appData.repositories.dances.removePermanentlyDeleted(
        now: sweepNow,
      );
    } catch (error, stackTrace) {
      logCaughtError(error, stackTrace, source: 'startup.permanent_dances');
    }
    try {
      await _appData.repositories.programs.removePermanentlyDeleted(
        now: sweepNow,
      );
    } catch (error, stackTrace) {
      logCaughtError(error, stackTrace, source: 'startup.permanent_programs');
    }
    // Resolve the configured soft-delete retention window (ROADMAP G.4),
    // defaulting to 30 days when unset. A `null` window means "never
    // auto-purge", so the startup sweep is skipped entirely.
    //
    // An unreadable setting must not block startup, but it must not fall back to
    // the 30-day default either: a user who chose "never" would then have
    // deleted items purged that they meant to keep. So a failed read skips the
    // sweep for this launch (the same as "never") and is logged.
    Duration? retention;
    try {
      retention = softDeleteRetentionFromStored(
        await _appData.repositories.settings.get(kSoftDeleteRetentionKey),
      );
    } catch (error, stackTrace) {
      logCaughtError(
        error,
        stackTrace,
        source: 'startup.soft_delete_retention_read',
      );
    }
    if (retention != null) {
      // Share one `now` so dances and programs are swept against the same
      // cutoff. Both honor the retention promise shown in their Recently-Deleted
      // screens ("Auto-deleted in N days"); previously only dances were purged,
      // so soft-deleted programs accumulated forever (Stage 1.2).
      //
      // Housekeeping must not block opening: a purge is a write transaction,
      // so a full disk or a file another process holds makes it throw, and the
      // library is still readable. Each failure is logged and skipped, as the
      // seed is, and the other kind is still swept. Nothing is lost by
      // skipping; the next launch sweeps again.
      final now = (widget.nowOverride ?? () => DateTime.now().toUtc())();
      try {
        await _appData.repositories.dances.purgeDeleted(
          now: now,
          retention: retention,
        );
      } catch (error, stackTrace) {
        logCaughtError(error, stackTrace, source: 'startup.purge_dances');
      }
      try {
        await _appData.repositories.programs.purgeDeleted(
          now: now,
          retention: retention,
        );
      } catch (error, stackTrace) {
        logCaughtError(error, stackTrace, source: 'startup.purge_programs');
      }
    }
    // Before anything reads the Device Sync settings, so a library restored
    // from a device backup never starts syncing as the device it came from.
    await _checkRestoredCopy();
    await _loadPreferences();
    await _configureSyncCoordinator();
    // Read now: the pass the configure above started, if sync is on.
    final launchSync = _syncStartPass;
    // Kick off the automatic background update check once per launch. It is a
    // no-op unless the user opted in (default off) and never blocks startup or
    // surfaces an error — fire-and-forget per the ADR-002 §5 privacy contract.
    unawaited(_updateController.maybeAutoCheck());
    // The opt-in startup calendar import (#2353): off by default, at most
    // once per launch (this tail runs once per successful bootstrap), silent
    // on failure. A no-op, fetching nothing, unless the user turned it on and
    // set an address. With Device Sync on, it waits (bounded) for that
    // launch's pass, so drafts another device imported are known first.
    unawaited(_runCalendarStartup(launchSync: launchSync));
    // Housekeeping, not part of the opt-in check: delete update-download temp
    // directories left from earlier runs (a successful download keeps its
    // installer on purpose, so they would otherwise pile up). Local, silent,
    // and age-guarded, so it needs no consent and cannot touch a live download.
    unawaited(_updateController.sweepStaleDownloads());
    // A camera photo is deleted the moment it is read (#2336); on Android,
    // also delete one the system left when it closed the app mid-photo.
    // Local and silent, like the sweep above.
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      unawaited(deleteLeftoverCapturedPhotos());
    }
    // Scheduled only here, at the success tail, so a failed attempt that Retry
    // re-runs never queues a probe and each successful bootstrap probes once.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_runDeferredIntegrityProbe());
    });
    if (_restoredCopyNoticePending) {
      unawaited(_showRestoredCopyNotice());
    }
  }

  /// Set when [_checkRestoredCopy] turned Device Sync off, until the notice
  /// saying why has been shown. A field rather than a local, so a bootstrap
  /// that fails after the check and is retried still shows it: the retry's
  /// own check finds an ordinary start.
  bool _restoredCopyNoticePending = false;

  /// Runs [checkRestoredCopy] where the platform keeps a device-backup marker.
  /// Never fatal: a failure is logged and the app starts as it would have
  /// without the check, with Device Sync as it was.
  Future<void> _checkRestoredCopy() async {
    final marker = widget.noBackupMarker;
    if (marker == null) return;
    try {
      final outcome = await checkRestoredCopy(
        _appData.repositories.settings,
        marker,
      );
      if (outcome == RestoredCopyOutcome.restoredSyncTurnedOff) {
        _restoredCopyNoticePending = true;
      }
    } catch (error, stackTrace) {
      logCaughtError(error, stackTrace, source: 'startup.restored_copy_check');
    }
  }

  /// Says, once, why Device Sync is off on a library restored from a device
  /// backup. After the first frame, so the messenger and its localizations
  /// exist.
  Future<void> _showRestoredCopyNotice() async {
    await WidgetsBinding.instance.endOfFrame;
    final messenger = _messengerKey.currentState;
    final shownContext = _navigatorKey.currentContext;
    if (!mounted ||
        messenger == null ||
        shownContext == null ||
        !shownContext.mounted) {
      return;
    }
    _restoredCopyNoticePending = false;
    messenger.showSnackBar(
      SnackBar(
        key: const ValueKey('restored-copy-sync-notice'),
        content: Text(AppLocalizations.of(shownContext).syncRestoredCopyNotice),
        duration: const Duration(seconds: 15),
        showCloseIcon: true,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  /// The startup calendar import's once-per-launch gate (#2353): a failed
  /// reset re-runs the bootstrap tail, which must not fetch again.
  final CalendarStartupGate _calendarStartupGate = CalendarStartupGate();

  /// Runs the startup calendar import (#2353), after the first frame so the
  /// navigator and its localizations exist, and says what it found, if
  /// anything: never a dialog, and nothing at all on failure (Settings ▸
  /// Program ▸ Calendar records it). [launchSync] is this launch's Device
  /// Sync pass, if any; see [awaitLaunchSyncForCalendarStartup].
  Future<void> _runCalendarStartup({Future<void>? launchSync}) async {
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    await _calendarStartupGate.runOnce(() async {
      final repositories = _appData.repositories;
      // Before the clock, the language and the run's own settings reads, so
      // all of them are as they are once the wait ends.
      await awaitLaunchSyncForCalendarStartup(
        repositories.settings,
        launchSync,
      );
      // A reset, a writer boundary (restore, import) or a close can be what
      // ended the wait, by disposing the coordinator: skip this launch's run
      // rather than write beside it.
      if (!mounted ||
          _shutdownRequested ||
          _syncWriterExclusive ||
          !identical(repositories, _appData.repositories)) {
        return;
      }
      final navContext = _navigatorKey.currentContext;
      if (navContext == null || !navContext.mounted) return;
      final l10n = AppLocalizations.of(navContext);
      final CalendarStartupOutcome outcome;
      try {
        final now = clock.now();
        outcome = await runCalendarStartup(
          repositories,
          fetcher: widget.calendarStartupFetcher ?? fetchCalendarFeed,
          now: now.toUtc(),
          today: DateTime(now.year, now.month, now.day),
          untitledTitle: l10n.calendarImportUntitled,
        );
      } catch (error, stackTrace) {
        logCaughtError(error, stackTrace, source: 'main._runCalendarStartup');
        return;
      }
      final messenger = _messengerKey.currentState;
      final shownContext = _navigatorKey.currentContext;
      if (!mounted ||
          messenger == null ||
          shownContext == null ||
          !shownContext.mounted) {
        return;
      }
      presentCalendarStartupOutcome(
        outcome: outcome,
        messenger: messenger,
        performing: _performObserver.performingChanges,
        l10n: AppLocalizations.of(shownContext),
        accessibleNavigation: MediaQuery.accessibleNavigationOf(shownContext),
        repositories: repositories,
        openReview: () => _navigatorKey.currentState?.push(
          MaterialPageRoute<void>(
            builder: (_) => CalendarImportScreen(
              prefetchedBody: outcome is CalendarStartupFound
                  ? outcome.body
                  : null,
              prefetchedUrl: outcome is CalendarStartupFound
                  ? outcome.url
                  : null,
            ),
          ),
        ),
        openProgram: (id) => _navigatorKey.currentState?.push(
          MaterialPageRoute<void>(
            builder: (_) => ProgramSummaryScreen(programId: id),
          ),
        ),
      );
    });
  }

  /// Once-per-launch integrity probe (SQLite `PRAGMA quick_check`, per
  /// `docs/design/storage.md` "Durability"), run after the first frame so a
  /// large database does not delay the first screen. A failure is advisory —
  /// the app is already open, and [_buildReadyApp] surfaces a corruption
  /// warning so the user can restore from a backup (Stage 1.7). A thrown probe
  /// (not just a `false` result) is treated as a failed check too, so it warns
  /// rather than routing to the error/retry screen. (This is deliberately
  /// distinct from a DB-open failure during the window restore in
  /// [_startupSequence], which stays fatal.)
  Future<void> _runDeferredIntegrityProbe() async {
    var ok = true;
    var threw = false;
    try {
      ok = await _runIntegrityCheck();
    } catch (error, stackTrace) {
      // The probe *threw* — an I/O error, a locked DB, a corruption-adjacent
      // fault — which is distinct from a probe that merely *returned* false.
      // Log it (mirroring the first-run-seed path) and route it into the local
      // crash-log sink so a real underlying fault is capturable in the field
      // rather than silently collapsing into the generic advisory banner. The
      // `_integrityProbeThrew` flag preserves the "threw" vs "returned false"
      // distinction for that banner.
      ok = false;
      threw = true;
      if (kDebugMode) {
        debugPrint('Integrity probe threw: $error\n$stackTrace');
      }
      logCaughtError(error, stackTrace, source: 'integrity-probe');
    }
    if (!mounted || ok) {
      _completeIntegrityGate();
      return;
    }
    // setState so [_buildReadyApp] raises the banner on the next build; that
    // banner's post-frame callback completes the gate.
    setState(() {
      _integrityProbeThrew = threw;
      _dataIntegrityOk = false;
    });
  }

  void _completeIntegrityGate() {
    if (!_integrityGate.isCompleted) _integrityGate.complete();
  }

  /// Reconfigurations run one at a time, in request order. An enable that is
  /// still resolving its factory cannot then install a coordinator after a
  /// later disable has already returned, and the last request always wins.
  Future<void> _syncConfigureTail = Future<void>.value();

  /// [startPass] is false only for pairing, which runs and observes its own
  /// single pass (see [SyncController.completePairing]). Every other caller
  /// wants the ordinary unawaited app-start trigger at the end of
  /// [_configureSyncCoordinatorNow].
  Future<void> _configureSyncCoordinator({bool startPass = true}) {
    final run = _syncConfigureTail.then(
      (_) => _configureSyncCoordinatorNow(startPass: startPass),
    );
    _syncConfigureTail = run.catchError((Object error, StackTrace stackTrace) {
      logCaughtError(error, stackTrace, source: 'main.sync-configure-queue');
    });
    return run;
  }

  /// The pass the latest configure started, or null when it started none.
  /// The bootstrap tail reads it for the startup calendar import (#2353).
  Future<void>? _syncStartPass;

  Future<void> _configureSyncCoordinatorNow({required bool startPass}) async {
    _syncStartPass = null;
    await _disposeSyncCoordinator();

    final factory = widget.syncCoordinatorFactory;
    if (factory == null || !mounted || _shutdownRequested) return;
    SyncCoordinator? coordinator;
    try {
      coordinator = await factory(_appData.repositories);
    } on Object catch (error, stackTrace) {
      logCaughtError(error, stackTrace, source: 'main.sync-configure');
      return;
    }
    if (!mounted || _shutdownRequested || _syncWriterExclusive) {
      // A writer boundary (backup restore / shared-archive import / sync
      // review-queue resolution) claimed
      // exclusivity while `factory(...)` above was still resolving. Installing
      // this coordinator now — even without starting a pass — would let a
      // concurrent trigger (e.g. "Sync Now") reach it mid-write. Dispose it
      // unused; the writer's own `finally` reconfigures once it is done.
      await coordinator?.dispose();
      return;
    }
    _syncCoordinator = coordinator;
    _syncController.attachCoordinator(coordinator);
    if (coordinator == null || !startPass) return;
    final pass = _runSyncStart();
    _syncStartPass = pass;
    unawaited(pass);
  }

  void _onAppResumed() {
    if (_shutdownRequested) return;
    unawaited(_runSyncResume());
  }

  Future<void> _runSyncResume() async {
    try {
      await _syncController.onAppResumed();
    } on Object catch (error, stackTrace) {
      logCaughtError(error, stackTrace, source: 'main.sync-resume');
    }
  }

  Future<void> _runSyncStart() async {
    try {
      await _syncController.onAppStart();
    } on Object catch (error, stackTrace) {
      logCaughtError(error, stackTrace, source: 'main.sync-app-start');
    }
  }

  /// Stores the settings a new installation starts with that differ from their
  /// unset value, so a library from before such a setting keeps what it did.
  /// One stored already, by a launch whose seed failed, is left alone.
  Future<void> _storeNewInstallSettings() async {
    final settings = _appData.repositories.settings;
    if (await settings.contains(kRepeatedDanceHandlingKey)) return;
    _repeatedDanceNotifier.value = RepeatedDanceHandling.ask;
    await _repeatedDanceNotifier.persist(settings);
  }

  /// Loads every persisted preference and app-local controller from the
  /// `settings` table into the live notifiers/controllers. Extracted from the
  /// startup sequence so a backup restore (ROADMAP G.5) can re-run exactly this
  /// step — via [reloadFromSettings] — to refresh the UI without a relaunch,
  /// and so can a sync pass that applied `settings` rows (#1828, via
  /// [_reloadSyncedSettings], without the device-state controllers).
  ///
  /// Two phases: every read is awaited into a local first (each guarded, so one
  /// unreadable key leaves that preference at its default instead of failing
  /// startup), then a single synchronous block resets the notifiers and applies
  /// every decoded value. There is no `await` between the reset and the last
  /// assignment, so no frame is built between them: a restore never renders the
  /// default theme or language while the reads are in flight. (Synchronous
  /// notifier listeners still see the reset values for the instant before the
  /// restored ones are assigned.)
  ///
  /// [includeDeviceState] `false` leaves out the update and Device Sync
  /// controllers: none of their keys is classified `shareable`, so no sync
  /// pass carries them and a reload after one has nothing to refresh there.
  Future<void> _loadPreferences({bool includeDeviceState = true}) async {
    // Phase 1: read everything.
    // Load every dance form's dialect library (custom dialects + active-name
    // ref), migrating any legacy single-dialect blob one time. A failure
    // leaves the Larks/Robins default; it is logged because the load can also
    // write.
    await _guardedControllerLoad(
      'startup.dialect_library_load',
      _dialectLibrary.load,
    );
    // Every settings-backed preference (key, default and decoder live on each
    // [PreferenceNotifier]). Every read is guarded, so one unreadable key leaves
    // that preference at its default. The stored values are untrusted: a
    // restored backup can smuggle any JSON type under a key, and each decoder
    // degrades a wrong-typed value to its default. Reduce-motion is tri-state
    // (issue #447, WCAG 2.3.3): a stored `bool` is an explicit in-app override,
    // an absent key leaves it `null` so the scope follows the OS-level Reduce
    // Motion setting.
    final storedPreferences = <Object?>[
      for (final p in _preferences)
        await p.read(_appData.repositories.settings),
    ];
    // Locally-saved custom themes (and the active one), the per-formation label
    // colour overrides (issue #367), the shorthand → figure(s) mappings (issue
    // #420), the lines the caller has explained (ADR-015), the personal
    // walkthrough snippet library (#411), the update-check preferences and the
    // sync settings. Each decodes defensively; a failed or corrupt load degrades
    // to that controller's empty/default state.
    await _guardedControllerLoad(
      'startup.custom_themes_load',
      _customThemes.load,
    );
    await _guardedControllerLoad(
      'startup.formation_colors_load',
      _formationColors.load,
    );
    await _guardedControllerLoad(
      'startup.shorthand_mappings_load',
      _shorthandMappings.load,
    );
    await _guardedControllerLoad(
      'startup.wording_lessons_load',
      _wordingLessons.load,
    );
    await _guardedControllerLoad(
      'startup.walkthrough_snippets_load',
      _walkthroughSnippets.load,
    );
    await _guardedControllerLoad(
      'startup.user_figures_start',
      _userFigures.start,
    );
    if (includeDeviceState) {
      await _guardedControllerLoad(
        'startup.update_load',
        _updateController.load,
      );
      await _guardedControllerLoad('startup.sync_load', _syncController.load);
    }
    // Phase 2: reset, then apply every decoded value. Synchronous — no `await`
    // from here to the end of the method.
    _resetAppPreferenceNotifiers();
    _dialectNotifier.value = _dialectLibrary.active;
    for (var i = 0; i < _preferences.length; i++) {
      _preferences[i].applyStored(storedPreferences[i]);
    }
  }

  /// Runs a controller's `load()` so a failure does not fail startup (or a
  /// backup restore). Each controller's `load()` is transactional — it reads
  /// everything before it changes state — so a failure leaves the controller
  /// exactly as it was (its defaults at startup, its pre-restore state on a
  /// restore), never a mix. Logged, not silent: some loads also write (the
  /// dialect library's first-run migration), and a swallowed write failure
  /// should still be diagnosable.
  Future<void> _guardedControllerLoad(
    String source,
    Future<void> Function() load,
  ) async {
    try {
      await load();
    } catch (error, stackTrace) {
      logCaughtError(error, stackTrace, source: source);
    }
  }

  /// Re-reads all preferences and app-local controllers from the (freshly
  /// restored) `settings` table so the live UI reflects a backup restore
  /// without a relaunch (ROADMAP G.5). Wired to the backup controls via
  /// [SyncWriterLifecycleScope].
  Future<void> reloadFromSettings() async {
    await _loadPreferences();
    if (mounted) setState(() {});
  }

  /// Reloads the live preferences and controllers after a sync pass wrote
  /// `settings` rows (#1828). See [SyncedSettingsReload] for the coalescing
  /// and the guard against a racing local edit. Created with the
  /// database-backed services, so a replaced database gets its own.
  late SyncedSettingsReload _syncedSettingsReload;

  Future<void> _reloadSyncedSettings() async {
    final appData = _appData;
    final reload = _syncedSettingsReload;
    try {
      await reload.request();
    } on Object catch (error, stackTrace) {
      logCaughtError(error, stackTrace, source: 'sync.settings_reload');
    }
    if (mounted && identical(appData, _appData)) setState(() {});
  }

  @override
  void dispose() {
    _incomingIntakeDisposed = true;
    for (final path in List<String>.of(_ownedIncomingPaths)) {
      unawaited(_cleanupOwnedIncomingFile(path));
    }
    unawaited(_incomingFileSub?.cancel());
    unawaited(_incomingUrlSub?.cancel());
    unawaited(_disposeSyncCoordinator());
    widget.incomingFileChannel?.dispose();
    _closingNotifier.dispose();
    _dialectNotifier.dispose();
    _themeNotifier.dispose();
    _requirePerformedForHistoryNotifier.dispose();
    _requireEventDateForHistoryNotifier.dispose();
    _recencyRequireEventDateNotifier.dispose();
    _recencyRequirePerformedNotifier.dispose();
    _historyOrderIgnoreUndatedNotifier.dispose();
    _historyOrderIgnoreUnperformedNotifier.dispose();
    _collectionTileFieldsNotifier.dispose();
    _danceShareFieldsNotifier.dispose();
    _collectionHiddenFacetsNotifier.dispose();
    _trackHistoryForAllCallersNotifier.dispose();
    _defaultProgramCallerNotifier.dispose();
    _venueCallCountNotifier.dispose();
    _sortIgnoreArticlesNotifier.dispose();
    _reduceMotionNotifier.dispose();
    _verboseFigureRenderingNotifier.dispose();
    _canonicalDiscouragedTermsNotifier.dispose();
    _decimalTurnsNotifier.dispose();
    _capitalizeFiguresNotifier.dispose();
    _numberedPartHeadingsNotifier.dispose();
    _figureCountFormatContraNotifier.dispose();
    _figureCountFormatSquareNotifier.dispose();
    _figureCountFormatEcdNotifier.dispose();
    _showGlossaryNotifier.dispose();
    _showCustomFiguresNotifier.dispose();
    _showRepertoireNotifier.dispose();
    _checkChoreographyNotifier.dispose();
    _suggestionsEnabledNotifier.dispose();
    _eventRulesEnabledNotifier.dispose();
    _eventRulesCheckPerformSwapNotifier.dispose();
    _weekendsAndSeriesNotifier.dispose();
    _suggestionsInPerformSwapNotifier.dispose();
    _suggestionSettingsNotifier.dispose();
    _callingCardSettingsNotifier.dispose();
    _aggressiveBeatsUpdateNotifier.dispose();
    _keepRemarksNotifier.dispose();
    _confirmBeforeDeleteNotifier.dispose();
    _undoPromptSecondsNotifier.dispose();
    _venueEntityModeNotifier.dispose();
    _autoCommitProgramChangesNotifier.dispose();
    _colourDanceThemeNotifier.dispose();
    _danceSidePanelNotifier.dispose();
    _setListColorCodingNotifier.dispose();
    _horizontalTopNavNotifier.dispose();
    _horizontalTopNavSizeNotifier.dispose();
    _showPerformedTogglesNotifier.dispose();
    _repeatedDanceNotifier.dispose();
    _showProgramPayNotifier.dispose();
    _markAllSetsStatusNotifier.dispose();
    _shareSetListTitleNotifier.dispose();
    _shareSetListCallerBandNotifier.dispose();
    _shareSetListDateVenueNotifier.dispose();
    _matrixExactBeatCollisionNotifier.dispose();
    _programMatrixColumnsNotifier.dispose();
    _dateFormatNotifier.dispose();
    _firstDayOfWeekNotifier.dispose();
    _localeNotifier.dispose();
    _derivedRebuildProgress.dispose();
    _collectionFilterController.dispose();
    _customThemes.dispose();
    _formationColors.dispose();
    _dialectLibrary.removeListener(_syncActiveDialect);
    _dialectLibrary.dispose();
    _shorthandMappings.dispose();
    _wordingLessons.dispose();
    _userFigures.dispose();
    _walkthroughSnippets.dispose();
    _updateController.dispose();
    unawaited(_syncChangeSubscription?.cancel());
    _syncLifecycleListener.dispose();
    _draftLifecycleListener.dispose();
    _syncController.dispose();
    _windowService.dispose();
    super.dispose();
  }

  /// Runs the once-per-launch data-integrity probe, using the injected
  /// [CompendiumApp.integrityCheck] when provided (tests) or the database's
  /// [CompendiumDatabase.quickCheck] otherwise.
  Future<bool> _runIntegrityCheck() =>
      (widget.integrityCheck ?? _appData.db.quickCheck)();

  /// Retry from the generic startup-error screen. Rebuilds the database-backed
  /// world (as the reset path does, minus the file deletion) because a failed
  /// database open is cached by the drift connection and would rethrow on every
  /// later query against the same [AppData].
  Future<void> _retry() async {
    // Retry stays tappable while the teardown below awaits; a second call would
    // replace the replacement `AppData` without closing it and run the startup
    // sequence twice.
    if (_retrying) return;
    _retrying = true;
    try {
      await _retryReopen();
    } finally {
      _retrying = false;
    }
  }

  bool _retrying = false;

  Future<void> _retryReopen() async {
    await _disposeSyncCoordinator();
    try {
      await _appData.close();
    } on Object catch (_) {
      // diagnostics: silent — closing a connection whose open failed rethrows
      // that same cached failure, which `_runBootstrap` already logged; it must
      // not stop Retry from reopening a fresh connection.
    }
    if (!mounted) return;
    setState(() {
      _replaceDatabaseBackedServices();
      _startBootstrap();
    });
  }

  /// Back up + reset action for the below-floor recovery screen (issue #841).
  ///
  /// Delegates the fail-closed snapshot logic to [performBackUpAndReset] (see
  /// `migration_guard.dart`): if the snapshot fails, shows a failure dialog and
  /// returns without wiping. Only wipes after the snapshot succeeds and the user
  /// confirms a second dialog.
  Future<void> _backUpAndReset(DatabaseBelowFloorError error) async {
    await WidgetsBinding.instance.endOfFrame;
    final context = _navigatorKey.currentContext;
    if (context == null || !context.mounted) return;

    final l10n = AppLocalizations.of(context);
    final dbFile = await widget.databaseFileResolver();
    final snapshotDir = Directory(
      p.join(dbFile.parent.path, kDatabaseBackupsDirName),
    );

    final result = await performBackUpAndReset(
      dbFile: dbFile,
      snapshotDir: snapshotDir,
      fileVersion: error.fileVersion,
      appVersion: kAppVersion,
      platform:
          '${Platform.operatingSystem} ${Platform.operatingSystemVersion}',
      bridgeTag: error.bridgeTag,
    );

    if (result is BackUpFailed) {
      if (!context.mounted) return;
      final causeText = snapshotCauseSentence(l10n, result.cause);
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: const Icon(Icons.warning_amber_outlined),
          title: Text(l10n.migrationBelowFloorBackupFailedTitle),
          content: Text(
            causeText.isEmpty
                ? l10n.migrationBelowFloorBackupFailedBody
                : '${l10n.migrationBelowFloorBackupFailedBody} $causeText',
          ),
          actions: [
            TextButton(
              autofocus: true,
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(l10n.commonOk),
            ),
          ],
        ),
        animationStyle: AppMotion.styleFor(context),
      );
      return; // Snapshot failed: do NOT wipe.
    }

    // Snapshot written — confirm then wipe. On desktop the dialog shows where
    // the files were saved. On Android, iPhone and iPad that folder is private
    // to the app, so the dialog says so and offers to share a scrubbed copy of
    // the backup instead (pre-release audit finding F-01).
    if (!context.mounted) return;
    final ready = result as BackUpReady;
    final onPhoneOrTablet =
        belowFloorRouteFor(defaultTargetPlatform) != BelowFloorRoute.desktop;
    final pathLines = StringBuffer(l10n.migrationBelowFloorResetConfirmBody);
    if (onPhoneOrTablet) {
      pathLines
        ..write('\n\n')
        ..write(l10n.migrationBelowFloorBackupKeptInApp);
    } else {
      pathLines
        ..write('\n\n')
        ..write(l10n.migrationBelowFloorBackupSavedAt(ready.snapshotFile.path));
      if (ready.diagnosticLogFile != null) {
        pathLines
          ..write('\n')
          ..write(
            l10n.migrationBelowFloorDiagnosticLogSavedAt(
              ready.diagnosticLogFile!.path,
            ),
          );
      }
    }
    var sharingBackup = false;
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => PopScope(
        canPop: false,
        child: AlertDialog(
          icon: const Icon(Icons.warning_amber_outlined),
          title: Text(l10n.migrationBelowFloorResetConfirmTitle),
          content: Text(pathLines.toString()),
          actions: [
            TextButton(
              autofocus: true,
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(l10n.commonCancel),
            ),
            if (onPhoneOrTablet)
              // Disabled while a share is being prepared, so a second tap
              // cannot overwrite the copy the first is sharing.
              StatefulBuilder(
                builder: (buttonContext, setButtonState) => TextButton(
                  key: const ValueKey('below-floor-share-backup'),
                  onPressed: sharingBackup
                      ? null
                      : () async {
                          setButtonState(() => sharingBackup = true);
                          try {
                            await _shareRecoveryCopy(
                              ready.snapshotFile,
                              _shareOriginOf(buttonContext),
                            );
                          } finally {
                            if (buttonContext.mounted) {
                              setButtonState(() => sharingBackup = false);
                            }
                          }
                        },
                  child: Text(l10n.migrationBelowFloorShareBackup),
                ),
              ),
            FilledButton(
              style: destructiveFilledButtonStyle(Theme.of(ctx).colorScheme),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(l10n.migrationBelowFloorResetConfirmAction),
            ),
          ],
        ),
      ),
      animationStyle: AppMotion.styleFor(context),
    );
    if (confirmed != true) return;

    await _doReset(dbFile, l10n);
  }

  /// "Share a copy of your data" on the below-floor recovery screen (Android,
  /// iPhone and iPad): shares a scrubbed copy of the live database.
  Future<void> _shareRecoveryCopyOfLibrary(
    DatabaseBelowFloorError error,
    Rect? origin,
  ) async {
    final dbFile = await widget.databaseFileResolver();
    await _shareRecoveryCopy(dbFile, origin);
  }

  /// Shares a scrubbed recovery copy of [source] (`recovery_copy.dart`): the
  /// live database from the recovery screen, or the snapshot "Back up + reset"
  /// just wrote, from its confirmation dialog. The source is never changed. If
  /// the copy cannot be made, nothing is shared; if the share sheet fails, the
  /// copy was made but not handed over. A dialog says which.
  Future<void> _shareRecoveryCopy(File source, Rect? origin) async {
    final File copy;
    try {
      copy = await prepareRecoveryCopy(source: source);
    } on Object catch (e, st) {
      logCaughtErrorTypeOnly(e, st, source: 'main.prepareRecoveryCopy');
      final l10n = _currentL10n();
      if (l10n == null) return;
      await _showRecoveryCopyFailure(
        l10n.migrationBelowFloorShareCopyFailedTitle,
        l10n.migrationBelowFloorShareCopyFailedBody,
      );
      return;
    }
    try {
      await shareRecoveryCopyFile(copy, origin: origin);
    } on Object catch (e, st) {
      logCaughtErrorTypeOnly(e, st, source: 'main.shareRecoveryCopyFile');
      final l10n = _currentL10n();
      if (l10n == null) return;
      await _showRecoveryCopyFailure(
        l10n.migrationBelowFloorShareSheetFailedTitle,
        l10n.migrationBelowFloorShareSheetFailedBody,
      );
    }
  }

  AppLocalizations? _currentL10n() {
    final context = _navigatorKey.currentContext;
    if (context == null || !context.mounted) return null;
    return AppLocalizations.of(context);
  }

  Future<void> _showRecoveryCopyFailure(String title, String body) async {
    final context = _navigatorKey.currentContext;
    if (context == null || !context.mounted) return;
    final l10n = AppLocalizations.of(context);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.warning_amber_outlined),
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(l10n.commonOk),
          ),
        ],
      ),
      animationStyle: AppMotion.styleFor(context),
    );
  }

  /// The on-screen rectangle of the widget [context] belongs to, which the
  /// iPad share sheet anchors to; `null` before layout.
  static Rect? _shareOriginOf(BuildContext context) {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  /// Reset only action for the below-floor recovery screen (issue #841).
  ///
  /// The `error` parameter is unused here but matches the callback type
  /// (`void Function(DatabaseBelowFloorError)`) shared with [_backUpAndReset],
  /// so both slots on [AppBootstrap] accept the same signature.
  Future<void> _resetOnly(DatabaseBelowFloorError error) async {
    await WidgetsBinding.instance.endOfFrame;
    final context = _navigatorKey.currentContext;
    if (context == null || !context.mounted) return;

    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => PopScope(
        canPop: false,
        child: AlertDialog(
          icon: const Icon(Icons.warning_amber_outlined),
          title: Text(l10n.migrationBelowFloorResetConfirmTitle),
          content: Text(l10n.migrationBelowFloorResetOnlyConfirmBody),
          actions: [
            TextButton(
              autofocus: true,
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(l10n.commonCancel),
            ),
            FilledButton(
              style: destructiveFilledButtonStyle(Theme.of(ctx).colorScheme),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(l10n.migrationBelowFloorResetOnly),
            ),
          ],
        ),
      ),
      animationStyle: AppMotion.styleFor(context),
    );
    if (confirmed != true) return;

    final dbFile = await widget.databaseFileResolver();
    await _doReset(dbFile, l10n);
  }

  /// Settings ▸ Experimental ▸ Developer options ▸ reset: deletes the database
  /// and restarts on an empty one, as a first launch would. Returns whether the
  /// database was actually deleted.
  ///
  /// The user has already confirmed in the Settings dialog, so unlike the
  /// below-floor recovery actions this asks nothing. It takes its own place in
  /// the writer queue and holds [_syncWriterExclusive], so a restore, import or
  /// review resolve already queued finishes first and nothing queued later, nor
  /// a reconfigure, can touch the database while it is closed and deleted. It
  /// skips the boundary's usual rebuild of the coordinator: [_doReset] replaces
  /// the whole database-backed runtime. Pushed routes are popped first so none
  /// outlives the services it was built on.
  Future<bool> _resetToCleanInstall() async {
    final context = _navigatorKey.currentContext;
    if (context == null || !context.mounted || _shutdownRequested) return false;
    final l10n = AppLocalizations.of(context);
    final prior = _syncWriterTail;
    final release = Completer<void>();
    final tail = release.future;
    _syncWriterTail = tail;
    try {
      if (prior != null) await prior;
      if (!mounted || _shutdownRequested) return false;
      _syncWriterExclusive = true;
      // Shutdown waits for the whole reset, as it did for every writer before
      // its sync wait was bounded: the reset closes and deletes the database.
      return await _trackSyncWriterOperation(() async {
        _navigatorKey.currentState?.popUntil((route) => route.isFirst);
        await WidgetsBinding.instance.endOfFrame;
        // Open editors persist their draft into the database on the way out;
        // do it while the connection is still open rather than racing the
        // close.
        await _editorDraftShutdownController.flushAll();
        final dbFile = await widget.databaseFileResolver();
        return _doReset(dbFile, l10n);
      });
    } finally {
      _syncWriterExclusive = false;
      if (!release.isCompleted) release.complete();
      if (identical(_syncWriterTail, tail)) _syncWriterTail = null;
    }
  }

  /// Wipes the database file and reopens a fresh one, restarting the bootstrap
  /// sequence so the app opens to a clean state.
  ///
  /// Delegates to [performReset] (see `migration_guard.dart`) for an injectable,
  /// testable deletion seam. On [ResetFailed], the database file is still
  /// present: reopen it and restart bootstrap so the user lands back on the
  /// recovery screen rather than a blank one.
  Future<bool> _doReset(File dbFile, AppLocalizations l10n) async {
    // Close the database before deleting its file so the OS (particularly
    // Windows) does not hold a lock that prevents deletion.
    await _disposeSyncCoordinator();
    await _appData.close();
    final result = await widget.databaseResetter(dbFile);
    if (result is ResetFailed) {
      // Deletion failed: the file is intact. Reopen so the app is not left
      // with a closed database, then surface the error.
      if (mounted) {
        setState(() {
          _replaceDatabaseBackedServices();
          _startBootstrap();
        });
        final context = _navigatorKey.currentContext;
        // Shown, not awaited: the developer reset runs inside the span
        // shutdown waits for, and the closing overlay would cover this
        // dialog's button, so a close while it is open would never finish.
        // Not shown at all once closing has begun. While the dialog is up,
        // the below-floor resets have returned, and the developer reset has
        // released the writer queue and Settings has shown its failure
        // snackbar. Both are safe: the database is already reopened, as on
        // the success path.
        if (context != null && context.mounted && !_shutdownRequested) {
          final dialog = showDialog<void>(
            context: context,
            builder: (ctx) => AlertDialog(
              icon: const Icon(Icons.error_outline),
              title: Text(l10n.migrationBelowFloorWipeFailedTitle),
              content: Text(l10n.migrationBelowFloorWipeFailedBody),
              actions: [
                TextButton(
                  autofocus: true,
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: Text(l10n.commonOk),
                ),
              ],
            ),
            animationStyle: AppMotion.styleFor(context),
          );
          unawaited(dialog);
        }
      }
      return false;
    }
    if (!mounted) return false;
    // Deletion succeeded — reopen a fresh database-backed runtime and restart
    // bootstrap.
    setState(() {
      _replaceDatabaseBackedServices();
      _startBootstrap();
    });
    return true;
  }

  /// Content shown once the bootstrap future succeeds. When the integrity probe
  /// failed, schedules a one-time dismissible warning banner (the app still
  /// opens — the failure is advisory).
  Widget _buildReadyApp(BuildContext context) {
    if (!_dataIntegrityOk && !_corruptionBannerShown) {
      _corruptionBannerShown = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) {
          _completeIntegrityGate();
          return;
        }
        final messenger = ScaffoldMessenger.of(context);
        final l10n = AppLocalizations.of(context);
        messenger.showMaterialBanner(
          MaterialBanner(
            content: Text(
              _integrityProbeThrew
                  ? l10n.startupIntegrityCheckIncomplete
                  : l10n.startupIntegrityCheckFailed,
            ),
            leading: const Icon(Icons.warning_amber_outlined),
            actions: [
              TextButton(
                onPressed: messenger.hideCurrentMaterialBanner,
                child: Text(l10n.updateBannerDismiss),
              ),
            ],
          ),
        );
        _completeIntegrityGate();
      });
    }
    // Cold start: the app may have been launched to open a shared file. Pull it
    // once now that the ready UI is shown, so the imported program opens over
    // the app shell (not the loading screen). No-op when intake isn't wired.
    //
    // On the first build the backup reminder is chained after this intake
    // settles, in the same post-frame callback. A rebuild while the intake is
    // still running can raise it sooner, through the branch below; the
    // once-per-launch latch keeps it from showing twice.
    final channel = widget.incomingFileChannel;
    if (channel != null && !_initialFileChecked) {
      _initialFileChecked = true;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        await _runColdStartIntake(channel);
        if (!context.mounted) return;
        await _maybeShowBackupReminder(context);
      });
    } else if (!_backupReminderShown) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _maybeShowBackupReminder(context),
      );
    }
    return AppShell(key: _shellKey);
  }

  /// Shows, once per launch, a [MaterialBanner] when the user's chosen backup
  /// reminder cadence says a backup is overdue (DAT-05). [_buildReadyApp]
  /// schedules it after the first ready frame, chained after the cold-start
  /// intake when one runs (a rebuild during the intake can schedule it sooner).
  /// A settings read failure shows nothing. "Not now" hides it for this launch
  /// only; no snooze is persisted.
  Future<void> _maybeShowBackupReminder(BuildContext context) async {
    if (_backupReminderShown) return;
    _backupReminderShown = true;
    // Wait for the deferred integrity probe (it runs after the first frame) so
    // a failing probe's warning is current before the reminder is queued.
    final gate = _integrityGate;
    await gate.future;
    if (!mounted || !context.mounted || !identical(gate, _integrityGate)) {
      return;
    }
    final bool overdue;
    try {
      final settings = _appData.repositories.settings;
      final cadence = backupReminderCadenceFromStored(
        await settings.get(kBackupReminderCadenceKey),
      );
      if (cadence == BackupReminderCadence.off) return;
      final lastBackupAt = lastBackupAtFromStored(
        await settings.get(kLastBackupAtKey),
      );
      overdue = isBackupOverdue(
        cadence: cadence,
        lastBackupAt: lastBackupAt,
        now: DateTime.now(),
      );
    } on Object {
      // diagnostics: silent — advisory reminder; a settings read failure just
      // shows nothing and must never break startup.
      return;
    }
    if (!overdue || !mounted || !context.mounted) return;
    final messenger = _messengerKey.currentState;
    if (messenger == null) return;
    final l10n = AppLocalizations.of(context);
    final controller = messenger.showMaterialBanner(
      MaterialBanner(
        key: const ValueKey('backup-reminder-banner'),
        content: Text(l10n.backupReminderBannerText),
        leading: const Icon(Icons.backup_outlined),
        actions: [
          TextButton(
            onPressed: () => _exportFromBackupReminder(l10n),
            child: Text(l10n.backupReminderBannerExport),
          ),
          TextButton(
            onPressed: () => _backupReminderBanner?.close(),
            child: Text(l10n.backupReminderBannerNotNow),
          ),
        ],
      ),
    );
    _backupReminderBanner = controller;
    unawaited(
      controller.closed.whenComplete(() {
        if (identical(_backupReminderBanner, controller)) {
          _backupReminderBanner = null;
        }
      }),
    );
  }

  bool _backupReminderExporting = false;

  Future<void> _exportFromBackupReminder(AppLocalizations l10n) async {
    if (_backupReminderExporting) return;
    _backupReminderExporting = true;
    final messenger = _messengerKey.currentState;
    try {
      final delivered = await exportBackupNow(
        _appData.repositories,
        widget.backupSaver ?? saveBackupToFile,
        DateTime.now(),
      );
      if (!delivered || !mounted) return;
      _backupReminderBanner?.close();
      messenger?.showSnackBar(SnackBar(content: Text(l10n.backupExported)));
    } on Object catch (e, st) {
      logCaughtError(e, st, source: 'main.backupReminderExport');
      messenger?.showSnackBar(
        SnackBar(content: Text(backupExportFailureMessage(l10n, e))),
      );
    } finally {
      _backupReminderExporting = false;
    }
  }

  Future<void> _runColdStartIntake(IncomingFileChannel channel) async {
    if (!mounted) return;
    final file = await channel.initialFile();
    if (!mounted) {
      if (file != null) {
        _trackOwnedIncomingFile(file);
        await _cleanupOwnedIncomingFile(file.path);
      }
      return;
    }
    if (file != null) await _handleIncomingFile(file);
    if (!mounted) return;
    // Cold start via a shared URL (issue #343): pull it once too. Files and
    // URLs are mutually exclusive for a single launch, so at most one of
    // these does anything.
    final url = await channel.initialUrl();
    if (mounted && url != null) await _handleIncomingUrl(url);
  }

  /// The widget types of [_appScopeWrappers], outermost first, read from the
  /// real list so `test/app_scopes_test.dart` checks what is actually mounted
  /// rather than a copy of it.
  @override
  List<Type> get appScopeTypes => [
    for (final wrap in _appScopeWrappers())
      wrap(const SizedBox.shrink()).runtimeType,
  ];

  /// The preference/controller scopes mounted above the navigator, outermost
  /// first. `build` folds them (reversed) onto the `MaterialApp.builder` child.
  /// New scopes are added here and to the expected list in
  /// `test/app_scopes_test.dart`.
  List<Widget Function(Widget child)> _appScopeWrappers() => [
    (child) =>
        RepositoriesScope(repositories: _appData.repositories, child: child),
    (child) => UpdateScope(controller: _updateController, child: child),
    (child) => SyncScope(controller: _syncController, child: child),
    (child) => AppThemeScope(notifier: _themeNotifier, child: child),
    (child) => CustomThemesScope(controller: _customThemes, child: child),
    (child) => FormationColorsScope(controller: _formationColors, child: child),
    (child) => DialectLibraryScope(libraries: _dialectLibrary, child: child),
    (child) =>
        ShorthandMappingsScope(controller: _shorthandMappings, child: child),
    (child) => WordingLessonsScope(controller: _wordingLessons, child: child),
    (child) => UserFiguresScope(controller: _userFigures, child: child),
    (child) => WalkthroughSnippetLibraryScope(
      controller: _walkthroughSnippets,
      child: child,
    ),
    (child) =>
        ActiveDialectScope.byForm(dialects: _dialectNotifier, child: child),
    (child) => RequirePerformedForHistoryScope(
      notifier: _requirePerformedForHistoryNotifier,
      child: child,
    ),
    (child) => RequireEventDateForHistoryScope(
      notifier: _requireEventDateForHistoryNotifier,
      child: child,
    ),
    (child) => RecencyRequireEventDateScope(
      notifier: _recencyRequireEventDateNotifier,
      child: child,
    ),
    (child) => RecencyRequirePerformedScope(
      notifier: _recencyRequirePerformedNotifier,
      child: child,
    ),
    (child) => HistoryOrderIgnoreUndatedScope(
      notifier: _historyOrderIgnoreUndatedNotifier,
      child: child,
    ),
    (child) => HistoryOrderIgnoreUnperformedScope(
      notifier: _historyOrderIgnoreUnperformedNotifier,
      child: child,
    ),
    (child) => CollectionTileFieldsScope(
      notifier: _collectionTileFieldsNotifier,
      child: child,
    ),
    (child) => DanceShareFieldsScope(
      notifier: _danceShareFieldsNotifier,
      child: child,
    ),
    (child) => TrackHistoryForAllCallersScope(
      notifier: _trackHistoryForAllCallersNotifier,
      child: child,
    ),
    (child) => DefaultProgramCallerScope(
      notifier: _defaultProgramCallerNotifier,
      child: child,
    ),
    (child) =>
        VenueCallCountScope(notifier: _venueCallCountNotifier, child: child),
    (child) => SortIgnoreArticlesScope(
      notifier: _sortIgnoreArticlesNotifier,
      child: child,
    ),
    (child) => ReduceMotionScope(notifier: _reduceMotionNotifier, child: child),
    (child) => VerboseFigureRenderingScope(
      notifier: _verboseFigureRenderingNotifier,
      child: child,
    ),
    (child) => CanonicalDiscouragedTermsScope(
      notifier: _canonicalDiscouragedTermsNotifier,
      child: child,
    ),
    (child) => DecimalTurnsScope(notifier: _decimalTurnsNotifier, child: child),
    (child) => CapitalizeFiguresScope(
      notifier: _capitalizeFiguresNotifier,
      child: child,
    ),
    (child) => NumberedPartHeadingsScope(
      notifier: _numberedPartHeadingsNotifier,
      child: child,
    ),
    (child) => FigureCountFormatScope(
      contra: _figureCountFormatContraNotifier,
      square: _figureCountFormatSquareNotifier,
      ecd: _figureCountFormatEcdNotifier,
      child: child,
    ),
    (child) => ShowGlossaryScope(notifier: _showGlossaryNotifier, child: child),
    (child) => ShowCustomFiguresScope(
      notifier: _showCustomFiguresNotifier,
      child: child,
    ),
    (child) =>
        ShowRepertoireScope(notifier: _showRepertoireNotifier, child: child),
    (child) => CheckChoreographyScope(
      notifier: _checkChoreographyNotifier,
      child: child,
    ),
    (child) => SuggestionsEnabledScope(
      notifier: _suggestionsEnabledNotifier,
      child: child,
    ),
    (child) => EventRulesEnabledScope(
      notifier: _eventRulesEnabledNotifier,
      child: child,
    ),
    (child) => EventRulesCheckPerformSwapScope(
      notifier: _eventRulesCheckPerformSwapNotifier,
      child: child,
    ),
    (child) => WeekendsAndSeriesScope(
      notifier: _weekendsAndSeriesNotifier,
      child: child,
    ),
    (child) => SuggestionsInPerformSwapScope(
      notifier: _suggestionsInPerformSwapNotifier,
      child: child,
    ),
    (child) => SuggestionSettingsScope(
      notifier: _suggestionSettingsNotifier,
      child: child,
    ),
    (child) => CallingCardSettingsScope(
      notifier: _callingCardSettingsNotifier,
      child: child,
    ),
    (child) => KeepRemarksScope(notifier: _keepRemarksNotifier, child: child),
    (child) => AggressiveBeatsUpdateScope(
      notifier: _aggressiveBeatsUpdateNotifier,
      child: child,
    ),
    (child) => ConfirmBeforeDeleteScope(
      notifier: _confirmBeforeDeleteNotifier,
      child: child,
    ),
    (child) => ColourDanceThemeScope(
      notifier: _colourDanceThemeNotifier,
      child: child,
    ),
    (child) =>
        DanceSidePanelScope(notifier: _danceSidePanelNotifier, child: child),
    (child) => SetListColorCodingScope(
      notifier: _setListColorCodingNotifier,
      child: child,
    ),
    (child) => HorizontalTopNavScope(
      notifier: _horizontalTopNavNotifier,
      child: child,
    ),
    (child) =>
        TopNavSizeScope(notifier: _horizontalTopNavSizeNotifier, child: child),
    (child) => ShowPerformedTogglesScope(
      notifier: _showPerformedTogglesNotifier,
      child: child,
    ),
    (child) =>
        RepeatedDanceScope(notifier: _repeatedDanceNotifier, child: child),
    (child) =>
        ShowProgramPayScope(notifier: _showProgramPayNotifier, child: child),
    (child) => MarkAllSetsStatusScope(
      notifier: _markAllSetsStatusNotifier,
      child: child,
    ),
    (child) => ShareSetListTitleScope(
      notifier: _shareSetListTitleNotifier,
      child: child,
    ),
    (child) => ShareSetListCallerBandScope(
      notifier: _shareSetListCallerBandNotifier,
      child: child,
    ),
    (child) => ShareSetListDateVenueScope(
      notifier: _shareSetListDateVenueNotifier,
      child: child,
    ),
    (child) => MatrixCollisionModeScope(
      notifier: _matrixExactBeatCollisionNotifier,
      child: child,
    ),
    (child) => ProgramMatrixColumnConfigScope(
      notifier: _programMatrixColumnsNotifier,
      child: child,
    ),
    (child) => DateFormatScope(notifier: _dateFormatNotifier, child: child),
    (child) =>
        FirstDayOfWeekScope(notifier: _firstDayOfWeekNotifier, child: child),
    (child) => LocaleScope(notifier: _localeNotifier, child: child),
    (child) => EditorDraftShutdownScope(
      controller: _editorDraftShutdownController,
      child: child,
    ),
    (child) => SyncWriterLifecycleScope(
      runWrite: _runSyncWriter,
      runRecordWrite: _runSyncRecordWriter,
      resetToCleanInstall: _resetToCleanInstall,
      onRestored: reloadFromSettings,
      child: child,
    ),
    (child) => CollectionFilterScope(
      controller: _collectionFilterController,
      child: child,
    ),
    (child) =>
        VenueEntityModeScope(notifier: _venueEntityModeNotifier, child: child),
    (child) => ProgramAutoCommitScope(
      notifier: _autoCommitProgramChangesNotifier,
      child: child,
    ),
    (child) => CollectionFacetsScope(
      notifier: _collectionHiddenFacetsNotifier,
      child: child,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    // The theme depends on two sources — the built-in selection and the active
    // custom theme — and both are MaterialApp properties, so the MaterialApp
    // must rebuild when either changes. The locale is likewise a MaterialApp
    // property (drives `locale:`), so it joins the merge too.
    // Above MaterialApp: the Undo prompt reads it from the
    // ScaffoldMessenger's context. The app's messenger (AppScaffoldMessenger)
    // sits inside the builder, under the folded scopes, so this would also be
    // found there; it stays here because widget tests mount it above a bare
    // MaterialApp, whose stock messenger is above the builder.
    return UndoPromptDurationScope(
      notifier: _undoPromptSecondsNotifier,
      child: ListenableBuilder(
        listenable: Listenable.merge([
          _themeNotifier,
          _customThemes,
          _localeNotifier,
          // `themeAnimationStyle` and the `MediaQuery` override below both read it.
          _reduceMotionNotifier,
        ]),
        builder: (context, _) {
          final selection = _themeNotifier.value;
          final activeCustom = _customThemes.active;
          // Wiring cases (`ux-modernization.md` §4 / §4A / §4B):
          //  • custom active — a locally-saved custom theme wins over the
          //                    built-in selection; pin its scheme into both slots.
          //  • system        — follow the OS via themeMode, Hearth light/dark.
          //  • highContrast  — force the outline-driven HC theme into both slots.
          //  • pinned        — any other built-in selection pins one concrete
          //                    scheme into both slots.
          final ThemeData lightTheme;
          final ThemeData darkTheme;
          final ThemeMode themeMode;
          if (activeCustom != null) {
            final pinned = AppTheme.fromScheme(activeCustom.toScheme());
            lightTheme = pinned;
            darkTheme = pinned;
            themeMode = activeCustom.themeMode;
          } else {
            themeMode = selection.themeMode;
            if (selection == AppThemeSelection.system) {
              lightTheme = AppTheme.light;
              darkTheme = AppTheme.dark;
            } else if (selection.isHighContrast) {
              lightTheme = AppTheme.highContrast;
              darkTheme = AppTheme.highContrast;
            } else {
              final pinned = AppTheme.fromScheme(selection.scheme!);
              lightTheme = pinned;
              darkTheme = pinned;
            }
          }

          ThemeData reduceMotion(ThemeData theme) =>
              _reduceMotionNotifier.value == true
              ? AppTheme.withoutMotion(theme)
              : theme;

          return MaterialApp(
            onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
            locale: _localeNotifier.value,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            localeListResolutionCallback: (locales, supported) =>
                resolveSystemLocale(locales, supported),
            scrollBehavior: const AppScrollBehavior(),
            navigatorKey: _navigatorKey,
            navigatorObservers: [_performObserver],
            // Replacing these drops Flutter's defaults (arrows, Escape, …), so
            // spread them back in.
            // Esc in [appShortcuts] replaces the default's binding; see
            // [_goBack].
            shortcuts: {
              ...WidgetsApp.defaultShortcuts,
              ...searchShortcuts,
              ...appShortcuts,
            },
            actions: {
              ...WidgetsApp.defaultActions,
              OpenSearchIntent: CallbackAction<OpenSearchIntent>(
                onInvoke: (_) {
                  _openGlobalSearch();
                  return null;
                },
              ),
              // No root action for [SaveIntent]: only an editor saves.
              NewDanceIntent: _shellCommand<NewDanceIntent>(
                (s) => s.newDance(),
              ),
              ImportDancesIntent: _shellCommand<ImportDancesIntent>(
                (s) => s.importDances(),
              ),
              OpenSettingsIntent: _shellCommand<OpenSettingsIntent>(
                (s) => s.showSettings(),
              ),
              OpenGuideIntent: _shellCommand<OpenGuideIntent>(
                (s) => s.showGuide(),
              ),
              FocusSearchIntent: _shellCommand<FocusSearchIntent>(
                (s) => s.focusSearch(),
              ),
              GoBackIntent: CallbackAction<GoBackIntent>(
                onInvoke: (_) {
                  _goBack();
                  return null;
                },
              ),
              _DismissProbe: _DismissProbeAction(_dismissProbes),
            },
            // With the in-app Reduce motion switch on, every theme slot drops
            // page transitions and the expansion-tile animation.
            // The OS setting needs no help here: route and expansion
            // controllers already shorten themselves when the platform asks.
            theme: reduceMotion(lightTheme),
            darkTheme: reduceMotion(darkTheme),
            highContrastTheme: reduceMotion(AppTheme.highContrast),
            highContrastDarkTheme: reduceMotion(AppTheme.highContrast),
            themeMode: themeMode,
            // The in-app Reduce motion switch, when set, wins over the OS in both
            // directions. Flutter's own `AnimationController`s read the OS flag
            // from the platform, not from `MediaQuery`, so what this can reach is
            // the theme cross-fade (an explicit "on" turns it off here; with the
            // switch unset the framework already follows the OS) and everything
            // that reads `MediaQuery.disableAnimations`, such as animated images.
            themeAnimationStyle: _reduceMotionNotifier.value == true
                ? AnimationStyle.noAnimation
                : null,
            builder: (context, child) {
              // The data layer opens native file dialogs without a context; give
              // it the strings for the language now showing.
              FileDialogLabels.bind(AppLocalizations.of(context));
              final override = _reduceMotionNotifier.value;
              final scoped = _appScopeWrappers().reversed.fold<Widget>(
                // The app's own messenger, not MaterialApp's (which sits
                // above this builder, with no Scaffold under it now): it folds
                // repeats of a plain notice into one.
                AppScaffoldMessenger(key: _messengerKey, child: child!),
                (inner, wrap) => wrap(inner),
              );
              // Always present, so the tree keeps one shape whatever the switch says.
              final media = MediaQuery.of(context);
              final app = MediaQuery(
                data: override == null
                    ? media
                    : media.copyWith(disableAnimations: override),
                // Inside the override, so the closing overlay sees the in-app
                // Reduce motion switch and shows a still icon for its spinner.
                child: AppClosingOverlay(
                  closing: _closingNotifier,
                  child: Listener(
                    // A mouse's Back button goes back, as Esc does (PLAT-7).
                    // Desktop only: Android also turns that button into its
                    // system back, which would go back a second time.
                    onPointerDown: (event) {
                      if (_isDesktop &&
                          event.kind == PointerDeviceKind.mouse &&
                          event.buttons & kBackMouseButton != 0) {
                        _goBack();
                      }
                    },
                    // Above every route, so dialogs and sheets get the ring
                    // too.
                    child: FocusRingLayer(child: scoped),
                  ),
                ),
              );
              return widget.installPlatformMenuBar
                  ? AppMenuBar(child: app)
                  : app;
            },
            home: AppBootstrap(
              future: _bootstrap,
              onRetry: _retry,
              onBackUpAndReset: _backUpAndReset,
              onResetOnly: _resetOnly,
              onShareRecoveryCopy: _shareRecoveryCopyOfLibrary,
              builder: _buildReadyApp,
              rebuildProgress: _derivedRebuildProgress,
            ),
          );
        },
      ),
    );
  }
}

/// The dismiss [_CompendiumAppState._offerDismiss] sends. Being a
/// [DismissIntent], it is handled as one; being its own type, it is found by
/// [_DismissProbeAction] alone when an action passes it on.
class _DismissProbe extends DismissIntent {
  const _DismissProbe();
}

/// Receives a [_DismissProbe] that an action passed on, with the context it
/// was passed on from, and hands both to the innermost probe in flight.
class _DismissProbeAction extends ContextAction<_DismissProbe> {
  _DismissProbeAction(this._probes);

  final List<ValueChanged<BuildContext>> _probes;

  @override
  Object? invoke(_DismissProbe intent, [BuildContext? context]) {
    if (_probes.isNotEmpty && context != null) _probes.last(context);
    return null;
  }
}
