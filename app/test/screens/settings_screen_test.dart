import 'dart:async';
import 'dart:convert';

import 'package:compendium_app/src/widgets/text_action_tile.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:drift/drift.dart' as drift;
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey, SystemChannels;
import 'package:flutter_test/flutter_test.dart';

import 'package:compendium_app/l10n/app_localizations.dart';
import 'package:compendium_app/l10n/app_localizations_en.dart';
import 'package:compendium_app/src/data/confirm_before_delete_scope.dart';
import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/backup_document.dart'
    show
        defaultBackupCodecRunner,
        runBackupCodecInline,
        runBackupCodecOnIsolate;
import 'package:compendium_app/src/data/backup_io.dart';
import 'package:compendium_app/src/data/app_theme_scope.dart';
import 'package:compendium_app/src/data/custom_theme.dart';
import 'package:compendium_app/src/data/custom_themes_controller.dart';
import 'package:compendium_app/src/data/custom_themes_scope.dart';
import 'package:compendium_app/src/data/canonical_discouraged_terms_scope.dart';
import 'package:compendium_app/src/data/dialect_library_controller.dart';
import 'package:compendium_app/src/data/dialect_library_scope.dart';
import 'package:compendium_app/src/data/display_defaults.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/data/require_performed_for_history_scope.dart';

import '../support/tracking_settings.dart';

import 'package:compendium_app/src/data/shorthand_mappings_controller.dart';
import 'package:compendium_app/src/data/shorthand_mappings_scope.dart';
import 'package:compendium_app/src/data/show_custom_figures_scope.dart';
import 'package:compendium_app/src/data/show_glossary_scope.dart';
import 'package:compendium_app/src/data/show_program_pay_scope.dart';
import 'package:compendium_app/src/data/sort_ignore_articles_scope.dart';
import 'package:compendium_app/src/data/sync_writer_lifecycle_scope.dart';
import 'package:compendium_app/src/data/track_history_for_all_callers_scope.dart';
import 'package:compendium_app/src/data/walkthrough_snippet_library_controller.dart';
import 'package:compendium_app/src/data/walkthrough_snippet_library_scope.dart';
import 'package:compendium_app/src/data/wording_lessons_controller.dart';
import 'package:compendium_app/src/data/wording_lessons_scope.dart';
import 'package:compendium_app/src/diagnostics/crash_reporter.dart';
import 'package:compendium_app/src/diagnostics/error_log.dart';
import 'package:compendium_app/src/screens/glossary/custom_figures_screen.dart';
import 'package:compendium_app/src/screens/explained_lines_screen.dart';
import 'package:compendium_app/src/screens/settings/device_sync_section.dart';
import 'package:compendium_app/src/screens/settings/settings_search.dart';
import 'package:compendium_app/src/screens/settings/settings_section.dart';
import 'package:compendium_app/src/screens/settings_screen.dart';
import 'package:compendium_app/src/screens/settings/experimental_section.dart';
import 'package:compendium_app/src/screens/settings/sync_notice_labels.dart'
    show kSyncNoticeNamedLimit;
import 'package:compendium_app/src/screens/settings/sync_devices_screen.dart'
    show SyncDevicesScreen;
import 'package:compendium_app/src/screens/settings/sync_pairing_screen.dart';
import 'package:compendium_app/src/sync/sync_controller.dart';
import 'package:compendium_app/src/sync/sync_coordinator.dart';
import 'package:compendium_app/src/sync/sync_http_client.dart';
import 'package:compendium_app/src/sync/sync_network.dart';
import 'package:compendium_app/src/sync/sync_scope.dart';
import 'package:compendium_app/src/update/install_kind.dart';
import 'package:compendium_app/src/update/update_controller.dart';
import 'package:compendium_app/src/update/update_scope.dart';
import 'package:compendium_app/src/widgets/notice_card.dart';
import 'package:compendium_app/src/widgets/calling_history_explanation.dart';
import 'package:compendium_app/src/widgets/section_header.dart';

import '../support/controllable_sync_transport.dart';
import '../support/noop_sync_transport.dart';
import '../support/fail_once_interceptor.dart';
import '../support/test_repositories.dart';
import '../support/finders.dart';
import '../support/l10n_harness.dart';

import 'package:compendium_app/src/screens/shorthand_mappings_screen.dart';
import 'package:compendium_app/src/screens/theme_editor_screen.dart';
import 'package:compendium_app/src/theme/app_breakpoints.dart';
import 'package:compendium_app/src/widgets/hardware_keyboard_presence.dart';

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

final class _SyncNetwork implements SyncNetworkClassifier {
  SyncNetworkKind kind = SyncNetworkKind.unmetered;
  @override
  Future<SyncNetworkKind> current() async => kind;
}

/// A sync-local repository whose every transaction fails, so the local half of
/// a wipe can be made to fail after the server half has already succeeded.
final class _FailingSyncLocal extends SyncLocalRepository {
  _FailingSyncLocal(super.db);

  @override
  Future<T> transaction<T>(
    Future<T> Function(SyncLocalTransaction transaction) action,
  ) => Future<T>.error(StateError('local clear failed'));
}

final _syncNetwork = _SyncNetwork();
SyncCoordinator? _syncCoordinator;
SyncPairingProbeFactory? _pairingProbeFactory;
SyncDeviceAdminFactory? _deviceAdminFactory;

/// A [SettingsRepository] whose reads of the Device Sync keys throw while
/// [failing] is set, so a test can make `SyncController.load()` fail at startup
/// or later (as after a backup restore).
class _ControllableSyncSettings extends SettingsRepository {
  _ControllableSyncSettings(super.db);

  bool failing = false;

  @override
  Future<Object?> get(String key) async {
    if (failing && key.startsWith('sync_')) {
      throw StateError('unreadable: $key');
    }
    return super.get(key);
  }
}

Future<
  ({
    CompendiumRepositories repos,
    _ControllableSyncSettings syncSettings,
    ValueNotifier<Dialect> notifier,
    DialectLibraryController dialectLibrary,
    DialectLibraries dialectLibraries,
    ValueNotifier<AppThemeSelection> themeNotifier,
    CustomThemesController customThemes,
    ValueNotifier<bool> requirePerformedNotifier,
    ValueNotifier<bool> sortIgnoreArticlesNotifier,
    ValueNotifier<bool> trackHistoryForAllCallersNotifier,
  })
>
_pumpSettings(
  WidgetTester tester, {
  Dialect? initialDialect,
  AppThemeSelection? initialTheme,
  bool initialRequirePerformed = false,
  bool initialSortIgnoreArticles = true,
  bool initialTrackHistoryForAllCallers = false,
  Size surfaceSize = const Size(1000, 2600),
  BackupSaver? backupSaver,

  /// The sidebar section to open once pumped (side-by-side layout), such as
  /// `'appearance'`. Settings opens on General.
  String? section,

  /// Replaces the sync-local repository the controller writes through, so a
  /// test can make the local half of a wipe fail after the server half has
  /// already succeeded.
  SyncLocalRepository Function(CompendiumRepositories)? syncLocalOverride,

  /// Makes the Device Sync controller's settings reads throw, as at a startup
  /// where the settings table could not be read.
  bool syncSettingsUnreadable = false,

  /// Wires a [ShowGlossaryScope] around the screen when given.
  ValueNotifier<bool>? showGlossary,

  /// Turns "Confirm before delete" on for the screen.
  bool confirmBeforeDelete = false,

  /// Wires a [WordingLessonsScope] around the screen when given.
  WordingLessonsController? wordingLessons,

  /// Wires a [ShowCustomFiguresScope] around the screen when given.
  ValueNotifier<bool>? showCustomFigures,

  ValueNotifier<bool>? showProgramPay,

  /// Provides a [SyncWriterLifecycleScope] with this reset hook when given.
  Future<bool> Function()? resetToCleanInstall,

  /// How the app copy was installed, so a test can make the Updates section
  /// the store copy a mobile build is (no check, no beta channel). Defaults to
  /// the real detection, which is a standard copy in a test.
  InstallKind? installKind,

  /// Wraps the in-memory database's executor, so a test can fail one query.
  drift.QueryInterceptor? interceptor,

  /// The app language, and the text scale, when a test needs other than
  /// English at 1x.
  Locale? locale,
  double textScale = 1,
  bool historyHelpEntry = false,
  ValueNotifier<bool>? historyHelpShown,
}) async {
  final repos = interceptor == null
      ? openTestRepositories()
      : CompendiumRepositories(
          openWidgetTestDatabase(
            executor: NativeDatabase.memory().interceptWith(interceptor),
          ),
          contraTaxonomy,
        );
  await repos.ensureMigrated();

  // The dialect library owns dialect state; the notifier read by
  // ActiveDialectScope consumers is driven from it (mirroring main.dart).
  final dialectLibrary = DialectLibraryController(repos.settings);
  await dialectLibrary.load();
  if (initialDialect != null) {
    if (dialectLibrary.isPreset(initialDialect.name)) {
      await dialectLibrary.setActive(initialDialect.name);
    } else {
      await dialectLibrary.upsert(initialDialect);
      await dialectLibrary.setActive(initialDialect.name);
    }
  }
  final notifier = ValueNotifier<Dialect>(dialectLibrary.active);
  void syncDialect() => notifier.value = dialectLibrary.active;
  dialectLibrary.addListener(syncDialect);
  final dialectLibraries = DialectLibraries.withContra(dialectLibrary);
  await dialectLibraries.forForm(DanceForm.ecd).load();
  await dialectLibraries.forForm(DanceForm.square).load();

  final themeNotifier = ValueNotifier<AppThemeSelection>(
    initialTheme ?? AppThemeSelection.system,
  );
  final customThemes = CustomThemesController(repos.settings);
  await customThemes.load();
  final shorthandMappings = ShorthandMappingsController(repos.settings);
  await shorthandMappings.load();
  final walkthroughSnippets = WalkthroughSnippetLibraryController(
    repos.settings,
  );
  await walkthroughSnippets.load();
  final requirePerformedNotifier = ValueNotifier<bool>(initialRequirePerformed);
  final sortIgnoreArticlesNotifier = ValueNotifier<bool>(
    initialSortIgnoreArticles,
  );
  final trackHistoryForAllCallersNotifier = ValueNotifier<bool>(
    initialTrackHistoryForAllCallers,
  );
  final canonicalDiscouragedTermsNotifier = ValueNotifier<bool>(true);
  final confirmBeforeDeleteNotifier = ValueNotifier<bool>(confirmBeforeDelete);
  addTearDown(confirmBeforeDeleteNotifier.dispose);
  final updateController = UpdateController(
    repos.settings,
    installKind: installKind,
  );
  await updateController.load();
  final syncSettings = _ControllableSyncSettings(repos.db)
    ..failing = syncSettingsUnreadable;
  final syncController = SyncController(
    settings: syncSettings,
    syncLocal: syncLocalOverride?.call(repos) ?? repos.syncLocal,
    coordinator: () => _syncCoordinator,
    reconfigure: ({bool startPass = true}) async {},
    pairingProbeFactory: _pairingProbeFactory,
    deviceAdminFactory: _deviceAdminFactory,
    classifier: _syncNetwork,
  );
  try {
    await syncController.load();
  } on StateError {
    // The injected unreadable-settings case; the controller records it.
    if (!syncSettingsUnreadable) rethrow;
  }

  await tester.binding.setSurfaceSize(surfaceSize);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  addTearDown(notifier.dispose);
  addTearDown(() {
    dialectLibrary.removeListener(syncDialect);
    dialectLibraries.dispose();
    dialectLibrary.dispose();
  });
  addTearDown(themeNotifier.dispose);
  addTearDown(customThemes.dispose);
  addTearDown(shorthandMappings.dispose);
  addTearDown(walkthroughSnippets.dispose);
  addTearDown(requirePerformedNotifier.dispose);
  addTearDown(sortIgnoreArticlesNotifier.dispose);
  addTearDown(trackHistoryForAllCallersNotifier.dispose);
  addTearDown(canonicalDiscouragedTermsNotifier.dispose);
  addTearDown(updateController.dispose);
  addTearDown(syncController.dispose);

  await tester.pumpWidget(
    TrackingScopes(
      child: MaterialApp(
        locale: locale,
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        builder: (context, innerChild) {
          final scoped = resetToCleanInstall == null
              ? innerChild
              : SyncWriterLifecycleScope(
                  resetToCleanInstall: resetToCleanInstall,
                  child: innerChild!,
                );
          final payScoped = showProgramPay == null
              ? scoped
              : ShowProgramPayScope(notifier: showProgramPay, child: scoped!);
          final lessonsScoped = wordingLessons == null
              ? payScoped
              : WordingLessonsScope(
                  controller: wordingLessons,
                  child: payScoped!,
                );
          final child = textScale == 1
              ? lessonsScoped
              : MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(textScaler: TextScaler.linear(textScale)),
                  child: lessonsScoped!,
                );
          return RepositoriesScope(
            repositories: repos,
            child: AppThemeScope(
              notifier: themeNotifier,
              child: CustomThemesScope(
                controller: customThemes,
                child: DialectLibraryScope(
                  libraries: dialectLibraries,
                  child: ActiveDialectScope(
                    notifier: notifier,
                    child: RequirePerformedForHistoryScope(
                      notifier: requirePerformedNotifier,
                      child: TrackHistoryForAllCallersScope(
                        notifier: trackHistoryForAllCallersNotifier,
                        child: CanonicalDiscouragedTermsScope(
                          notifier: canonicalDiscouragedTermsNotifier,
                          child: SortIgnoreArticlesScope(
                            notifier: sortIgnoreArticlesNotifier,
                            child: UpdateScope(
                              controller: updateController,
                              child: SyncScope(
                                controller: syncController,
                                child: ShorthandMappingsScope(
                                  controller: shorthandMappings,
                                  child: WalkthroughSnippetLibraryScope(
                                    controller: walkthroughSnippets,
                                    child: ConfirmBeforeDeleteScope(
                                      notifier: confirmBeforeDeleteNotifier,
                                      child: showGlossary == null
                                          ? child!
                                          : ShowGlossaryScope(
                                              notifier: showGlossary,
                                              child: showCustomFigures == null
                                                  ? child!
                                                  : ShowCustomFiguresScope(
                                                      notifier:
                                                          showCustomFigures,
                                                      child: child!,
                                                    ),
                                            ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
        home: historyHelpEntry
            ? Builder(
                builder: (context) => Scaffold(
                  body: ValueListenableBuilder(
                    valueListenable:
                        historyHelpShown ?? const AlwaysStoppedAnimation(true),
                    builder: (context, shown, _) => shown
                        ? Builder(
                            builder: (context) => TextButton(
                              onPressed: () => showCallingHistoryExplanation(
                                context,
                                performedOnly: initialRequirePerformed,
                                requireEventDate: false,
                                trackAllCallers:
                                    initialTrackHistoryForAllCallers,
                              ),
                              child: const Text('History help'),
                            ),
                          )
                        : const SizedBox(),
                  ),
                ),
              )
            : SettingsScreen(backupSaver: backupSaver),
      ),
    ),
  );
  await tester.pumpAndSettle();
  if (section != null) {
    await tester.tap(find.byKey(ValueKey('settings-nav-$section')));
    await tester.pumpAndSettle();
  }
  return (
    repos: repos,
    syncSettings: syncSettings,
    notifier: notifier,
    dialectLibrary: dialectLibrary,
    dialectLibraries: dialectLibraries,
    themeNotifier: themeNotifier,
    customThemes: customThemes,
    requirePerformedNotifier: requirePerformedNotifier,
    sortIgnoreArticlesNotifier: sortIgnoreArticlesNotifier,
    trackHistoryForAllCallersNotifier: trackHistoryForAllCallersNotifier,
  );
}

/// Opens Settings ▸ Appearance ▸ Theme from an open Appearance section.
Future<void> _openThemeScreen(WidgetTester tester) async {
  final theme = find.byKey(const ValueKey('appearance-theme'));
  await tester.ensureVisible(theme);
  await tester.pumpAndSettle();
  await tester.tap(theme);
  await tester.pumpAndSettle();
}

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

/// Opens Settings ▸ Device Sync from the section list.
Future<void> _openDeviceSync(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('settings-nav-deviceSync')));
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // testWidgets' fake async never delivers a worker isolate's reply, so the
  // backup codec runs inline here (production runs it on an isolate).
  setUp(() => defaultBackupCodecRunner = runBackupCodecInline);
  tearDown(() => defaultBackupCodecRunner = runBackupCodecOnIsolate);

  for (final width in [400.0, 1200.0]) {
    testWidgets('history help reveals settings and returns ($width)', (
      tester,
    ) async {
      final harness = await _pumpSettings(
        tester,
        surfaceSize: Size(width, 900),
        historyHelpEntry: true,
      );
      await tester.tap(find.text('History help'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.tap(find.text('Calling history settings'));
      await tester.pumpAndSettle();
      final target = find.byKey(
        const ValueKey('general-require-performed-for-history'),
      );
      expect(target.hitTestable(), findsOneWidget);
      expect(tester.widget<SwitchListTile>(target).value, isFalse);
      expect(harness.requirePerformedNotifier.value, isFalse);
      if (width >= 1200) {
        await tester.tap(find.byKey(const ValueKey('settings-nav-collection')));
        await tester.pumpAndSettle();
        await tester.pump();
        expect(target, findsNothing, reason: 'initial target opens only once');
      } else {
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('settings-nav-program')),
          findsOneWidget,
        );
        await tester.pump();
        expect(target, findsNothing, reason: 'Back does not reopen the target');
      }
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('History help'), findsOneWidget);
      expect(harness.requirePerformedNotifier.value, isFalse);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Calling history settings still opens when what opened the '
      'explanation has gone, as a list row can (#3101)', (tester) async {
    final shown = ValueNotifier(true);
    addTearDown(shown.dispose);
    await _pumpSettings(
      tester,
      historyHelpEntry: true,
      historyHelpShown: shown,
    );
    await tester.tap(find.text('History help'));
    await tester.pumpAndSettle();
    shown.value = false;
    await tester.pumpAndSettle();
    expect(find.text('History help'), findsNothing);
    await tester.tap(find.text('Calling history settings'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
  });

  group('SettingsScreen — General & Program settings (G.2)', () {
    // Section content only shows once its sidebar entry is picked (side-by-side
    // layout shows only the selected section). The calling-history toggles moved
    // to the Program section (issue #935), and sort-ignore, with the rest of
    // the Dances settings, to the Collection section (#2325).
    Future<void> openCollection(WidgetTester tester) async {
      await tester.tap(find.byKey(const ValueKey('settings-nav-collection')));
      await tester.pumpAndSettle();
    }

    Future<void> openProgram(WidgetTester tester) async {
      await tester.tap(find.byKey(const ValueKey('settings-nav-program')));
      await tester.pumpAndSettle();
    }

    // Opens the Program section and scrolls its lazy list until [target]
    // is built and on screen.
    Future<void> openProgramAt(WidgetTester tester, Finder target) async {
      await openProgram(tester);
      final scrollable = find
          .ancestor(
            of: find.byKey(const ValueKey('settings-perform-swap-defaults')),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(target, 200, scrollable: scrollable);
      await tester.pumpAndSettle();
    }

    const toggleKey = ValueKey('general-require-performed-for-history');

    for (final locale in AppLocalizations.supportedLocales) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('delete confirmation explanation names its exceptions '
            '(${locale.languageCode}, ${scale}x)', (tester) async {
          await _pumpSettings(
            tester,
            section: 'general',
            surfaceSize: scale == 1
                ? const Size(1024, 768)
                : const Size(390, 844),
            locale: locale,
            textScale: scale,
          );
          final semantics = tester.ensureSemantics();
          final tile = find.byKey(
            const ValueKey('general-confirm-before-delete'),
          );
          await tester.scrollUntilVisible(
            tile,
            150,
            scrollable: find
                .descendant(
                  of: find.byType(ListView).last,
                  matching: find.byType(Scrollable),
                )
                .first,
          );
          await tester.pumpAndSettle();
          final toggle = tester.widget<SwitchListTile>(tile);
          expect(toggle.value, isFalse);
          final subtitle = toggle.subtitle! as Text;
          final copy = subtitle.data!;
          if (locale.languageCode == 'en') {
            expect(copy, contains('saved items'));
            expect(copy, contains('Difficulty levels and swipe deletes'));
            expect(copy, contains('skip this prompt'));
            expect(
              copy,
              contains("Deletes that can't be undone always ask first"),
            );
            expect(copy, isNot(contains('anything you can undo')));
          }
          expect(
            tester.getSemantics(tile).getSemanticsData().label,
            contains(copy),
          );
          final paragraph = tester.renderObject<RenderParagraph>(
            find.byWidget(subtitle),
          );
          expect(paragraph.didExceedMaxLines, isFalse);
          expect(tester.takeException(), isNull);
          semantics.dispose();
        });
      }
    }

    for (final locale in AppLocalizations.supportedLocales) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('sharing explanation is complete with Show pay on or off '
            '(${locale.languageCode}, ${scale}x)', (tester) async {
          final showProgramPay = ValueNotifier(true);
          addTearDown(showProgramPay.dispose);
          await _pumpSettings(
            tester,
            section: 'program',
            surfaceSize: const Size(1024, 768),
            locale: locale,
            textScale: scale,
            showProgramPay: showProgramPay,
          );
          final semantics = tester.ensureSemantics();
          final scrollable = verticalScrollable();
          final pay = find.byKey(const ValueKey('settings-show-program-pay'));
          await tester.scrollUntilVisible(pay, 200, scrollable: scrollable);
          await tester.pumpAndSettle();

          for (final showPay in [true, false]) {
            expect(tester.widget<SwitchListTile>(pay).value, showPay);
            for (final key in [
              'settings-share-set-list-title',
              'settings-share-set-list-caller-band',
              'settings-share-set-list-date-venue',
            ]) {
              final tile = find.byKey(ValueKey(key));
              await tester.scrollUntilVisible(
                tile,
                200,
                scrollable: scrollable,
              );
              await tester.pumpAndSettle();
              final text = find
                  .descendant(of: tile, matching: find.byType(Text))
                  .last;
              final subtitle = tester.widget<Text>(text).data!;
              if (locale.languageCode == 'en') {
                expect(subtitle, contains('set-list text'));
                expect(subtitle, contains('files omit pay'));
                expect(subtitle, contains('Perform dialect'));
                expect(subtitle, isNot(contains('everything')));
              }
              expect(
                tester.getSemantics(tile).getSemanticsData().label,
                contains(subtitle),
              );
              expect(
                tester.renderObject<RenderParagraph>(text).didExceedMaxLines,
                isFalse,
              );
              expect(tester.takeException(), isNull);
            }
            if (showPay) {
              await tester.scrollUntilVisible(
                pay,
                -200,
                scrollable: scrollable,
              );
              await tester.pumpAndSettle();
              await Scrollable.ensureVisible(
                tester.element(pay),
                alignment: 0.5,
              );
              await tester.pumpAndSettle();
              await tester.tap(pay);
              await tester.pumpAndSettle();
            }
          }
          semantics.dispose();
        });
      }
    }

    // Issue #3116 (audit F2): the calling history settings sit in three groups
    // — what counts, how to date and sort, controls on a program — with every
    // row keeping its key and its default. A row in the wrong group would put
    // a setting under a heading that misdescribes it, which is the defect.
    testWidgets('calling history settings are in their three groups (#3116)', (
      tester,
    ) async {
      // Tall enough that the lazy list builds the whole Program pane.
      await _pumpSettings(tester, surfaceSize: const Size(1000, 9000));
      await openProgram(tester);

      const groups = <String, List<(String, bool)>>{
        'Calling history: what counts': [
          ('general-require-performed-for-history', false),
          ('general-require-event-date-for-history', false),
          ('general-track-history-for-all-callers', false),
        ],
        'Calling history: how to date and sort': [
          ('general-recency-require-event-date', true),
          ('general-recency-require-performed', false),
          ('general-history-order-ignore-undated', false),
          ('general-history-order-ignore-unperformed', false),
          ('general-venue-call-count', false),
        ],
        'Calling history: controls on a program': [
          ('general-show-performed-toggles', true),
          ('general-mark-all-sets-status', true),
        ],
      };
      final headerYs = [
        for (final e in find.byType(SectionHeader).evaluate())
          tester.getTopLeft(find.byElementPredicate((x) => x == e)).dy,
      ]..sort();
      var previous = double.negativeInfinity;
      for (final MapEntry(key: heading, value: rows) in groups.entries) {
        final header = find.widgetWithText(SectionHeader, heading);
        expect(header, findsOneWidget, reason: heading);
        final headerY = tester.getTopLeft(header).dy;
        expect(headerY, greaterThan(previous), reason: '$heading order');
        // The next section header after this one bounds the group.
        final nextHeaderY = headerYs.firstWhere(
          (y) => y > headerY,
          orElse: () => double.infinity,
        );
        var rowY = headerY;
        for (final (key, defaultValue) in rows) {
          final row = find.byKey(ValueKey(key));
          expect(row, findsOneWidget, reason: key);
          final y = tester.getTopLeft(row).dy;
          expect(y, greaterThan(rowY), reason: '$key order under $heading');
          expect(y, lessThan(nextHeaderY), reason: '$key under $heading');
          rowY = y;
          final widget = tester.widget(row);
          if (widget is SwitchListTile) {
            expect(widget.value, defaultValue, reason: '$key default');
          }
        }
        previous = rowY;
      }
      // The old headings are gone, so no row sits under a misleading one.
      expect(find.text('Recency and history order'), findsNothing);
      expect(
        find.widgetWithText(SectionHeader, 'Calling history'),
        findsNothing,
      );
    });

    test('calling history search targets keep their ids, in pane order '
        '(#3116)', () {
      const expected = [
        'program.requirePerformedForHistory',
        'program.requireEventDateForHistory',
        'program.trackHistoryForAllCallers',
        'program.recencyRequireEventDate',
        'program.recencyRequirePerformed',
        'program.historyOrderIgnoreUndated',
        'program.historyOrderIgnoreUnperformed',
        'program.venueCallCount',
        'program.showPerformedToggles',
        'program.markAllSetsStatus',
      ];
      final ids = [for (final e in settingsSearchIndex) e.id];
      final positions = [for (final id in expected) ids.indexOf(id)];
      expect(positions, isNot(contains(-1)));
      expect(positions, orderedEquals([...positions]..sort()));
      expect(positions.last - positions.first, expected.length - 1);
    });

    testWidgets('require-performed toggle is present and off by default', (
      tester,
    ) async {
      await _pumpSettings(tester);
      await openProgram(tester);

      expect(find.byKey(toggleKey), findsOneWidget);
      final toggle = tester.widget<SwitchListTile>(find.byKey(toggleKey));
      expect(toggle.value, isFalse);
    });

    testWidgets('reflects the initial setting value', (tester) async {
      await _pumpSettings(tester, initialRequirePerformed: true);
      await openProgram(tester);

      final toggle = tester.widget<SwitchListTile>(find.byKey(toggleKey));
      expect(toggle.value, isTrue);
    });

    testWidgets('turning it on updates the notifier and persists the setting', (
      tester,
    ) async {
      final harness = await _pumpSettings(tester);
      await openProgram(tester);

      await tester.tap(find.byKey(toggleKey));
      await tester.pumpAndSettle();

      expect(harness.requirePerformedNotifier.value, isTrue);
      expect(
        await harness.repos.settings.get(kRequirePerformedForHistoryKey),
        isTrue,
      );
      final toggle = tester.widget<SwitchListTile>(find.byKey(toggleKey));
      expect(toggle.value, isTrue);
    });

    testWidgets(
      'turning it off updates the notifier and persists the setting',
      (tester) async {
        final harness = await _pumpSettings(
          tester,
          initialRequirePerformed: true,
        );
        await openProgram(tester);

        await tester.tap(find.byKey(toggleKey));
        await tester.pumpAndSettle();

        expect(harness.requirePerformedNotifier.value, isFalse);
        expect(
          await harness.repos.settings.get(kRequirePerformedForHistoryKey),
          isFalse,
        );
      },
    );

    testWidgets('the toggle exposes accessible switch semantics', (
      tester,
    ) async {
      await _pumpSettings(tester);
      await openProgram(tester);

      final handle = tester.ensureSemantics();
      expect(
        tester.getSemantics(
          find.descendant(
            of: find.byKey(toggleKey),
            matching: find.byType(Switch),
          ),
        ),
        isSemantics(
          hasToggledState: true,
          isToggled: false,
          hasTapAction: true,
          hasEnabledState: true,
          isEnabled: true,
        ),
      );
      handle.dispose();
    });

    const trackAllCallersKey = ValueKey(
      'general-track-history-for-all-callers',
    );

    testWidgets('track-all-callers toggle is present and off by default', (
      tester,
    ) async {
      await _pumpSettings(tester);
      await openProgramAt(tester, find.byKey(trackAllCallersKey));

      expect(find.byKey(trackAllCallersKey), findsOneWidget);
      final toggle = tester.widget<SwitchListTile>(
        find.byKey(trackAllCallersKey),
      );
      expect(toggle.value, isFalse);
    });

    testWidgets('track-all-callers reflects the initial setting value', (
      tester,
    ) async {
      await _pumpSettings(tester, initialTrackHistoryForAllCallers: true);
      await openProgramAt(tester, find.byKey(trackAllCallersKey));

      final toggle = tester.widget<SwitchListTile>(
        find.byKey(trackAllCallersKey),
      );
      expect(toggle.value, isTrue);
    });

    testWidgets(
      'turning track-all-callers on updates the notifier and persists',
      (tester) async {
        final harness = await _pumpSettings(tester);
        await openProgramAt(tester, find.byKey(trackAllCallersKey));

        await tester.ensureVisible(find.byKey(trackAllCallersKey));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(trackAllCallersKey));
        await tester.pumpAndSettle();

        expect(harness.trackHistoryForAllCallersNotifier.value, isTrue);
        expect(
          await harness.repos.settings.get(kTrackHistoryForAllCallersKey),
          isTrue,
        );
        final toggle = tester.widget<SwitchListTile>(
          find.byKey(trackAllCallersKey),
        );
        expect(toggle.value, isTrue);
      },
    );

    testWidgets(
      'turning track-all-callers off updates the notifier and persists',
      (tester) async {
        final harness = await _pumpSettings(
          tester,
          initialTrackHistoryForAllCallers: true,
        );
        await openProgramAt(tester, find.byKey(trackAllCallersKey));

        await tester.ensureVisible(find.byKey(trackAllCallersKey));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(trackAllCallersKey));
        await tester.pumpAndSettle();

        expect(harness.trackHistoryForAllCallersNotifier.value, isFalse);
        expect(
          await harness.repos.settings.get(kTrackHistoryForAllCallersKey),
          isFalse,
        );
      },
    );

    const sortToggleKey = ValueKey('collection-sort-ignore-articles');

    testWidgets('sort-ignore-articles toggle is present and on by default', (
      tester,
    ) async {
      await _pumpSettings(tester);
      await openCollection(tester);

      expect(find.byKey(sortToggleKey), findsOneWidget);
      final toggle = tester.widget<SwitchListTile>(find.byKey(sortToggleKey));
      expect(toggle.value, isTrue);
    });

    testWidgets('reflects the initial sort-ignore-articles value', (
      tester,
    ) async {
      await _pumpSettings(tester, initialSortIgnoreArticles: false);
      await openCollection(tester);

      final toggle = tester.widget<SwitchListTile>(find.byKey(sortToggleKey));
      expect(toggle.value, isFalse);
    });

    testWidgets('turning it off updates the notifier and persists', (
      tester,
    ) async {
      final harness = await _pumpSettings(tester);
      await openCollection(tester);

      await tester.tap(find.byKey(sortToggleKey));
      await tester.pumpAndSettle();

      expect(harness.sortIgnoreArticlesNotifier.value, isFalse);
      expect(await harness.repos.settings.get(kSortIgnoreArticlesKey), isFalse);
      final toggle = tester.widget<SwitchListTile>(find.byKey(sortToggleKey));
      expect(toggle.value, isFalse);
    });
  });

  group('SettingsScreen — dialect library manager', () {
    // In the side-by-side layout only the selected section's content is shown,
    // so dialect tests must first select the Dialect section.
    Future<void> openDialect(WidgetTester tester) async {
      await tester.tap(find.byKey(const ValueKey('settings-nav-dialect')));
      await tester.pumpAndSettle();
    }

    testWidgets('dance details gate is off and child default is disabled', (
      tester,
    ) async {
      await _pumpSettings(tester);
      await openDialect(tester);

      final gate = find.byKey(const ValueKey('dialect-canonical-figure-text'));
      final child = find.byKey(
        const ValueKey('dialect-dance-detail-canonical'),
      );
      expect(gate, findsOneWidget);
      expect(child, findsOneWidget);
      expect(tester.widget<SwitchListTile>(gate).value, isFalse);
      expect(tester.widget<SwitchListTile>(child).onChanged, isNull);
      expect(
        find.textContaining('When Canonical figure text is on'),
        findsOneWidget,
      );
    });

    testWidgets('canonical discouraged-term display is on by default', (
      tester,
    ) async {
      await _pumpSettings(tester);
      await openDialect(tester);

      final toggle = find.byKey(
        const ValueKey('dialect-canonical-discouraged-terms'),
      );
      expect(toggle, findsOneWidget);
      expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
    });

    testWidgets('canonical discouraged-term display toggles and persists', (
      tester,
    ) async {
      final ctx = await _pumpSettings(tester);
      await openDialect(tester);

      final toggle = find.byKey(
        const ValueKey('dialect-canonical-discouraged-terms'),
      );
      await tester.tap(toggle);
      await tester.pumpAndSettle();

      expect(
        await ctx.repos.settings.get(kCanonicalDiscouragedTermsKey),
        isFalse,
      );
      expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
    });

    testWidgets('enabling the gate enables and persists the child default', (
      tester,
    ) async {
      final ctx = await _pumpSettings(tester);
      await openDialect(tester);

      final gate = find.byKey(const ValueKey('dialect-canonical-figure-text'));
      final child = find.byKey(
        const ValueKey('dialect-dance-detail-canonical'),
      );
      await tester.tap(gate);
      await tester.pumpAndSettle();
      expect(await ctx.repos.settings.get(kCanonicalFigureTextKey), isTrue);
      expect(tester.widget<SwitchListTile>(child).onChanged, isNotNull);

      await tester.tap(child);
      await tester.pumpAndSettle();
      expect(
        await ctx.repos.settings.get(kDefaultDanceDetailRenderingKey),
        DanceDetailRendering.canonical.name,
      );
    });

    // Free-text entry was a switch here, off by default, that also enabled the
    // shorthands row; one an earlier version left off does nothing now.
    testWidgets('there is no Free-text entry switch, and Figure shorthands and '
        'Walkthrough snippets are always enabled', (tester) async {
      final ctx = await _pumpSettings(tester);
      await ctx.repos.settings.set(kFreeTextEntryKey, false);
      await openDialect(tester);

      final shorthands = find.byKey(
        const ValueKey('dialect-figure-shorthands'),
      );
      final walkthroughs = find.byKey(
        const ValueKey('dialect-walkthrough-snippets'),
      );
      expect(find.text('Free-text entry'), findsNothing);
      expect(shorthands, findsOneWidget);
      expect(walkthroughs, findsOneWidget);
      expect(tester.widget<ListTile>(shorthands).enabled, isTrue);
      expect(tester.widget<ListTile>(walkthroughs).enabled, isTrue);

      await tester.tap(
        find.byKey(const ValueKey('dialect-canonical-figure-text')),
      );
      await tester.pumpAndSettle();
      expect(await ctx.repos.settings.get(kCanonicalFigureTextKey), isTrue);
      expect(tester.widget<ListTile>(shorthands).enabled, isTrue);
      expect(tester.widget<ListTile>(walkthroughs).enabled, isTrue);

      await tester.tap(shorthands);
      await tester.pumpAndSettle();
      expect(find.byType(ShorthandMappingsScreen), findsOneWidget);
    });

    testWidgets('Learned figures says how many there are, and opens them', (
      tester,
    ) async {
      final repos = openTestRepositories();
      final lessons = WordingLessonsController(repos.wordingLessons);
      addTearDown(lessons.dispose);
      await _pumpSettings(tester, wordingLessons: lessons);
      await openDialect(tester);
      final row = find.byKey(const ValueKey('dialect-explained-lines'));
      Finder text(String text) =>
          find.descendant(of: row, matching: find.text(text));
      expect(text('Learned figures'), findsOneWidget);
      expect(
        text("Figures you've taught the app to understand"),
        findsOneWidget,
      );

      await lessons.teach(
        text: 'zork',
        figures: [Figure(move: 'swing')],
        form: DanceForm.contra,
      );
      await tester.pumpAndSettle();
      expect(text('1 learned figure'), findsOneWidget);
      await tester.ensureVisible(row);
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(find.byType(ExplainedLinesScreen), findsOneWidget);
    });

    testWidgets('renders every preset as a read-only row with a badge', (
      tester,
    ) async {
      await _pumpSettings(tester);
      await openDialect(tester);

      for (final preset in Dialect.presets) {
        expect(
          find.byKey(ValueKey('dialect-tile-${preset.name}')),
          findsOneWidget,
          reason: 'Expected a row for ${preset.name}',
        );
        expect(
          find.byKey(ValueKey('dialect-preset-badge-${preset.name}')),
          findsOneWidget,
          reason: 'Expected a preset badge for ${preset.name}',
        );
      }
    });

    for (final locale in const [Locale('de'), Locale('nl'), Locale('da')]) {
      testWidgets('a preset row fits a 320 dp screen at 2x text in $locale', (
        tester,
      ) async {
        await _pumpSettings(
          tester,
          locale: locale,
          textScale: 2,
          surfaceSize: const Size(320, 4000),
        );
        await tester.tap(find.byKey(const ValueKey('settings-nav-dialect')));
        await tester.pumpAndSettle();
        final badge = find.byKey(
          ValueKey('dialect-preset-badge-${Dialect.presets.first.name}'),
        );
        await tester.scrollUntilVisible(
          badge,
          200,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.pumpAndSettle();
        expect(badge, findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('only role-neutral presets are offered (no gendered presets)', (
      tester,
    ) async {
      await _pumpSettings(tester);
      await openDialect(tester);

      final names = Dialect.presets.map((d) => d.name).toSet();
      expect(names, isNot(contains('Gents/Ladies')));
      expect(names, isNot(contains('Ladles/Gentlespoons')));
      expect(find.text('Gents/Ladies'), findsNothing);
      expect(find.text('Men/Women'), findsNothing);
    });

    testWidgets('default active selection is the app default (Larks/Robins)', (
      tester,
    ) async {
      await _pumpSettings(tester);
      await openDialect(tester);

      final group = tester.widget<RadioGroup<String>>(
        find.byType(RadioGroup<String>),
      );
      expect(group.groupValue, equals(Dialect.larksRobins.name));
    });

    testWidgets('setting a preset active updates the notifier + persists', (
      tester,
    ) async {
      final ctx = await _pumpSettings(tester);
      await openDialect(tester);

      final tile = find.byKey(
        ValueKey('dialect-tile-${Dialect.leadsFollows.name}'),
      );
      await tester.ensureVisible(tile);
      await tester.tap(tile);
      await tester.pumpAndSettle();

      expect(ctx.dialectLibrary.activeName, equals(Dialect.leadsFollows.name));
      // The bridge mirrors it into the ActiveDialectScope notifier.
      expect(ctx.notifier.value, equals(Dialect.leadsFollows));
      // Persisted as the active-name ref.
      expect(
        await ctx.repos.settings.get(kActiveDialectRefKey),
        equals(Dialect.leadsFollows.name),
      );
    });

    testWidgets('New dialect prompts for a name, opens the editor, and saves', (
      tester,
    ) async {
      final ctx = await _pumpSettings(tester);
      await openDialect(tester);

      await tester.tap(find.byKey(const ValueKey('new-dialect')));
      await tester.pumpAndSettle();

      // Name dialog: accept the default name.
      await tester.enterText(
        find.byKey(const ValueKey('dialect-name-field')),
        'My dialect',
      );
      await tester.tap(find.byKey(const ValueKey('dialect-name-confirm')));
      await tester.pumpAndSettle();

      // Editor route: save immediately.
      expect(find.byKey(const ValueKey('dialect-editor-save')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('dialect-editor-save')));
      await tester.pumpAndSettle();

      expect(ctx.dialectLibrary.customByName('My dialect'), isNotNull);
      expect(
        find.byKey(const ValueKey('dialect-tile-My dialect')),
        findsOneWidget,
      );
    });

    testWidgets('each dance type has its own active dialect', (tester) async {
      final ctx = await _pumpSettings(tester);
      await openDialect(tester);

      final english = find.byKey(const ValueKey('dialect-form-ecd'));
      await tester.ensureVisible(english);
      await tester.tap(english);
      await tester.pumpAndSettle();
      final tile = find.byKey(
        ValueKey('dialect-tile-${Dialect.leadsFollows.name}'),
      );
      await tester.ensureVisible(tile);
      await tester.tap(tile);
      await tester.pumpAndSettle();

      expect(
        ctx.dialectLibraries.forForm(DanceForm.ecd).activeName,
        Dialect.leadsFollows.name,
      );
      expect(
        await ctx.repos.settings.get(kActiveDialectRefEcdKey),
        Dialect.leadsFollows.name,
      );
      expect(ctx.dialectLibrary.active, Dialect.larksRobins);
      expect(await ctx.repos.settings.get(kActiveDialectRefKey), isNull);
    });

    testWidgets('a dialect name with a gendered word is kept as typed', (
      tester,
    ) async {
      final ctx = await _pumpSettings(tester);
      await openDialect(tester);

      await tester.tap(find.byKey(const ValueKey('new-dialect')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('dialect-name-field')),
        'Gents & Ladies',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('dialect-name-confirm')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('dialect-editor-save')));
      await tester.pumpAndSettle();

      expect(ctx.dialectLibrary.customDialects.map((d) => d.name), [
        'Gents & Ladies',
      ]);
    });

    testWidgets('Duplicate from another type copies a contra dialect', (
      tester,
    ) async {
      final ctx = await _pumpSettings(tester);
      final mine = Dialect(
        name: 'Positional',
        roles: const {'role1': RoleTerm('Left'), 'role2': RoleTerm('Right')},
        moves: const {'swing': 'twirl'},
      );
      await ctx.dialectLibrary.upsert(mine);
      await openDialect(tester);

      final english = find.byKey(const ValueKey('dialect-form-ecd'));
      await tester.ensureVisible(english);
      await tester.tap(english);
      await tester.pumpAndSettle();
      final button = find.byKey(const ValueKey('duplicate-dialect-other-form'));
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
      // Only the other types' own dialects are offered: the presets are the
      // same for every type, and "Duplicate from…" offers them already.
      expect(
        find.byWidgetPredicate(
          (w) =>
              w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith(
                'dialect-duplicate-other-source-',
              ),
        ),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(
          const ValueKey('dialect-duplicate-other-source-contra-Positional'),
        ),
      );
      await tester.pumpAndSettle();

      final ecd = ctx.dialectLibraries.forForm(DanceForm.ecd);
      // Copied under its own name, so a program that names it applies it to
      // English dances too; contra keeps its own.
      expect(ecd.customByName('Positional'), mine);
      expect(ctx.dialectLibrary.customByName('Positional'), mine);
      expect(
        find.byKey(const ValueKey('dialect-tile-Positional')),
        findsOneWidget,
      );
      // A copy does not change the active dialect.
      expect(ecd.active, Dialect.larksRobins);
    });

    testWidgets('a canceled New dialect leaves nothing behind', (tester) async {
      final ctx = await _pumpSettings(tester);
      await openDialect(tester);

      await tester.tap(find.byKey(const ValueKey('new-dialect')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('dialect-name-confirm')));
      await tester.pumpAndSettle();

      // Cancel the editor via the system back button.
      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(ctx.dialectLibrary.customDialects, isEmpty);
    });

    testWidgets('Duplicate from a preset creates a custom copy', (
      tester,
    ) async {
      final ctx = await _pumpSettings(tester);
      await openDialect(tester);

      await tester.tap(find.byKey(const ValueKey('duplicate-dialect')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(
          ValueKey('dialect-duplicate-source-${Dialect.leadsFollows.name}'),
        ),
      );
      await tester.pumpAndSettle();

      final copyName = '${Dialect.leadsFollows.name} (copy)';
      expect(ctx.dialectLibrary.customByName(copyName), isNotNull);
      expect(find.byKey(ValueKey('dialect-tile-$copyName')), findsOneWidget);
      // A duplicate does not change the active dialect.
      expect(ctx.dialectLibrary.active, equals(Dialect.larksRobins));
    });

    testWidgets('presets are not editable in place (offer duplicate instead)', (
      tester,
    ) async {
      await _pumpSettings(tester);
      await openDialect(tester);

      await tester.tap(
        find.byKey(ValueKey('dialect-menu-${Dialect.larksRobins.name}')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Duplicate to customize'), findsOneWidget);
      expect(find.text('Edit terms'), findsNothing);
    });

    testWidgets('a tap outside keeps a dialect name once it is edited', (
      tester,
    ) async {
      final ctx = await _pumpSettings(tester);
      await ctx.dialectLibrary.upsert(Dialect(name: 'Old name'));
      await openDialect(tester);
      await tester.pumpAndSettle();
      const field = ValueKey('dialect-name-field');

      await tester.tap(find.byKey(const ValueKey('dialect-menu-Old name')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rename'));
      await tester.pumpAndSettle();

      // Untouched, the barrier still closes it.
      await tester.tapAt(const Offset(4, 4));
      await tester.pumpAndSettle();
      expect(find.byKey(field), findsNothing);

      await tester.tap(find.byKey(const ValueKey('dialect-menu-Old name')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rename'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(field), 'New name');
      await tester.pump();
      await tester.tapAt(const Offset(4, 4));
      await tester.pumpAndSettle();
      expect(find.byKey(field), findsOneWidget);
      expect(find.text('New name'), findsOneWidget);
    });

    testWidgets('renaming a custom dialect updates the list + active pointer', (
      tester,
    ) async {
      final ctx = await _pumpSettings(tester);
      await ctx.dialectLibrary.upsert(Dialect(name: 'Old name'));
      await ctx.dialectLibrary.setActive('Old name');
      await openDialect(tester);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('dialect-menu-Old name')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rename'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey('dialect-name-field')),
        'New name',
      );
      await tester.tap(find.byKey(const ValueKey('dialect-name-confirm')));
      await tester.pumpAndSettle();

      expect(ctx.dialectLibrary.customByName('Old name'), isNull);
      expect(ctx.dialectLibrary.customByName('New name'), isNotNull);
      expect(ctx.dialectLibrary.activeName, equals('New name'));
      expect(
        find.byKey(const ValueKey('dialect-tile-New name')),
        findsOneWidget,
      );
    });

    testWidgets('deleting a custom dialect removes it at once, with Undo', (
      tester,
    ) async {
      final ctx = await _pumpSettings(tester);
      await ctx.dialectLibrary.upsert(Dialect(name: 'Doomed'));
      await ctx.dialectLibrary.setActive('Doomed');
      await openDialect(tester);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('dialect-menu-Doomed')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      // No dialog: "Confirm before delete" is off by default.
      expect(find.byType(AlertDialog), findsNothing);

      expect(ctx.dialectLibrary.customByName('Doomed'), isNull);
      expect(find.byKey(const ValueKey('dialect-tile-Doomed')), findsNothing);
      // Active falls back to the app default.
      expect(ctx.dialectLibrary.active, equals(Dialect.larksRobins));
      // The delete is acknowledged by name (B10).
      expect(find.text('"Doomed" deleted.'), findsOneWidget);

      // Undo brings it back, active again.
      await tester.tap(find.byKey(const ValueKey('dialect-delete-undo')));
      await tester.pumpAndSettle();
      expect(ctx.dialectLibrary.customByName('Doomed'), isNotNull);
      expect(ctx.dialectLibrary.activeName, 'Doomed');
      expect(find.byKey(const ValueKey('dialect-tile-Doomed')), findsOneWidget);
    });

    testWidgets('with Confirm before delete on, Cancel keeps the dialect', (
      tester,
    ) async {
      final ctx = await _pumpSettings(tester, confirmBeforeDelete: true);
      await ctx.dialectLibrary.upsert(Dialect(name: 'Keeper'));
      await openDialect(tester);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('dialect-menu-Keeper')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('confirm-delete-cancel')));
      await tester.pumpAndSettle();

      expect(ctx.dialectLibrary.customByName('Keeper'), isNotNull);
      expect(find.byKey(const ValueKey('dialect-tile-Keeper')), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('editing a custom dialect terms round-trips through upsert', (
      tester,
    ) async {
      final ctx = await _pumpSettings(tester);
      await ctx.dialectLibrary.upsert(Dialect(name: 'Mine'));
      await openDialect(tester);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('dialect-menu-Mine')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit terms'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey('dialect-role1-singular')),
        'Jay',
      );
      await tester.tap(find.byKey(const ValueKey('dialect-editor-save')));
      await tester.pumpAndSettle();

      final saved = ctx.dialectLibrary.customByName('Mine');
      expect(saved, isNotNull);
      expect(saved!.roles['role1']!.singular, equals('Jay'));
      // The name is preserved (edit terms never renames).
      expect(saved.name, equals('Mine'));
    });

    testWidgets('the editor saves a gendered role term as typed', (
      tester,
    ) async {
      final ctx = await _pumpSettings(tester);
      await ctx.dialectLibrary.upsert(Dialect(name: 'Mine'));
      await openDialect(tester);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('dialect-menu-Mine')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit terms'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('dialect-role1-singular')),
        'Gent',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('dialect-editor-save')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('dialect-editor-save')), findsNothing);
      expect(
        ctx.dialectLibrary.customByName('Mine')!.roles['role1']!.singular,
        'Gent',
      );
    });

    testWidgets(
      'Duplicate from another type says when there is nothing to copy',
      (tester) async {
        final ctx = await _pumpSettings(tester);
        await openDialect(tester);

        final button = find.byKey(
          const ValueKey('duplicate-dialect-other-form'),
        );
        await tester.ensureVisible(button);
        await tester.tap(button);
        await tester.pumpAndSettle();

        expect(
          find.text(
            AppLocalizationsEn().settingsDialectDuplicateFromOtherFormEmpty,
          ),
          findsOneWidget,
        );
        await tester.tapAt(Offset.zero);
        await tester.pumpAndSettle();
        expect(ctx.dialectLibrary.customDialects, isEmpty);
      },
    );

    Future<void> openEditorWithEdit(WidgetTester tester, String name) async {
      await tester.tap(find.byKey(ValueKey('dialect-menu-$name')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit terms'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('dialect-role1-singular')),
        'Jay',
      );
    }

    testWidgets('saving after the dialect was renamed elsewhere adds no second '
        'dialect and says so', (tester) async {
      final ctx = await _pumpSettings(tester);
      await ctx.dialectLibrary.upsert(Dialect(name: 'Mine'));
      await openDialect(tester);
      await tester.pumpAndSettle();
      await openEditorWithEdit(tester, 'Mine');

      await ctx.dialectLibrary.rename('Mine', 'Yours');
      await tester.tap(find.byKey(const ValueKey('dialect-editor-save')));
      await tester.pumpAndSettle();

      expect(ctx.dialectLibrary.customDialects.map((d) => d.name), ['Yours']);
      expect(ctx.dialectLibrary.customByName('Yours')!.roles, isEmpty);
      expect(
        find.textContaining('your changes were not saved'),
        findsOneWidget,
      );
    });

    testWidgets('saving after the dialect was deleted elsewhere does not '
        'bring it back', (tester) async {
      final ctx = await _pumpSettings(tester);
      await ctx.dialectLibrary.upsert(Dialect(name: 'Mine'));
      await openDialect(tester);
      await tester.pumpAndSettle();
      await openEditorWithEdit(tester, 'Mine');

      await ctx.dialectLibrary.delete('Mine');
      await tester.tap(find.byKey(const ValueKey('dialect-editor-save')));
      await tester.pumpAndSettle();

      expect(ctx.dialectLibrary.customDialects, isEmpty);
      expect(
        find.textContaining('your changes were not saved'),
        findsOneWidget,
      );
    });

    testWidgets('saving an invalid dialect surfaces issues and stays open', (
      tester,
    ) async {
      final ctx = await _pumpSettings(tester);
      await ctx.dialectLibrary.upsert(Dialect(name: 'Mine'));
      await openDialect(tester);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('dialect-menu-Mine')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit terms'));
      await tester.pumpAndSettle();

      // Two roles mapping to the same term is an ambiguous collision.
      await tester.enterText(
        find.byKey(const ValueKey('dialect-role1-singular')),
        'Same',
      );
      await tester.enterText(
        find.byKey(const ValueKey('dialect-role2-singular')),
        'Same',
      );
      await tester.tap(find.byKey(const ValueKey('dialect-editor-save')));
      await tester.pumpAndSettle();

      // The editor stays open with the issue surfaced; nothing was saved.
      expect(
        find.byKey(const ValueKey('dialect-validation-error')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('dialect-editor-save')), findsOneWidget);
      expect(ctx.dialectLibrary.customByName('Mine')!.roles, isEmpty);

      // Resolving the collision lets the save go through.
      await tester.enterText(
        find.byKey(const ValueKey('dialect-role2-singular')),
        'Other',
      );
      await tester.tap(find.byKey(const ValueKey('dialect-editor-save')));
      await tester.pumpAndSettle();

      final saved = ctx.dialectLibrary.customByName('Mine')!;
      expect(saved.roles['role1']!.singular, equals('Same'));
      expect(saved.roles['role2']!.singular, equals('Other'));
    });
  });

  group('SettingsScreen — theme selection', () {
    testWidgets('renders a preview card for every theme option', (
      tester,
    ) async {
      await _pumpSettings(tester, section: 'appearance');
      await _openThemeScreen(tester);

      for (final option in AppThemeSelection.values) {
        final card = find.byKey(ValueKey('theme-${option.name}'));
        expect(
          card,
          findsOneWidget,
          reason: 'Expected preview card for ${option.name}',
        );
        // The option's label is shown inside its own card.
        expect(
          find.descendant(of: card, matching: find.text(option.label)),
          findsOneWidget,
          reason: 'Expected label inside card for ${option.name}',
        );
      }
    });

    testWidgets('phone width: built-in cards sit in two columns', (
      tester,
    ) async {
      await _pumpSettings(tester, surfaceSize: const Size(390, 844));
      await tester.tap(find.byKey(const ValueKey('settings-nav-appearance')));
      await tester.pumpAndSettle();
      await _openThemeScreen(tester);

      Rect rect(AppThemeSelection o) =>
          tester.getRect(find.byKey(ValueKey('theme-${o.name}')));
      final light = rect(AppThemeSelection.light);
      final dark = rect(AppThemeSelection.dark);
      final soft = rect(AppThemeSelection.softDark);
      final contrast = rect(AppThemeSelection.highContrast);

      // Light and Dark share a row, Soft dark and High contrast the next.
      expect(light.top, dark.top);
      expect(light.left, lessThan(dark.left));
      expect(soft.top, contrast.top);
      expect(soft.top, greaterThan(light.top));
      // Two columns use the row: the pair spans most of the 390 pt screen,
      // not the ~60% a single 220 pt card leaves.
      expect(dark.right - light.left, greaterThan(390 * 0.8));
      expect(tester.takeException(), isNull);
    });

    testWidgets('a 360 pt phone also gets two columns', (tester) async {
      await _pumpSettings(tester, surfaceSize: const Size(360, 800));
      await tester.tap(find.byKey(const ValueKey('settings-nav-appearance')));
      await tester.pumpAndSettle();
      await _openThemeScreen(tester);

      final light = tester.getRect(
        find.byKey(ValueKey('theme-${AppThemeSelection.light.name}')),
      );
      final dark = tester.getRect(
        find.byKey(ValueKey('theme-${AppThemeSelection.dark.name}')),
      );
      expect(light.top, dark.top);
      expect(tester.takeException(), isNull);
    });

    testWidgets('large text on a phone: cards go full width, no overflow', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await _pumpSettings(tester, surfaceSize: const Size(390, 844));
      await tester.tap(find.byKey(const ValueKey('settings-nav-appearance')));
      await tester.pumpAndSettle();
      await _openThemeScreen(tester);

      final light = tester.getRect(
        find.byKey(ValueKey('theme-${AppThemeSelection.light.name}')),
      );
      final dark = tester.getRect(
        find.byKey(ValueKey('theme-${AppThemeSelection.dark.name}')),
      );
      expect(dark.top, greaterThan(light.top));
      expect(light.width, greaterThan(390 * 0.8));
      expect(tester.takeException(), isNull);

      // The gallery builds lazily, so only the cards scrolled to are laid out
      // and could overflow: scroll the whole of it, checking at each step.
      final list = find.byKey(const ValueKey('theme-list'));
      final position = tester
          .state<ScrollableState>(
            find.descendant(of: list, matching: find.byType(Scrollable)),
          )
          .position;
      expect(position.maxScrollExtent, greaterThan(0));
      while (position.pixels < position.maxScrollExtent) {
        await tester.drag(list, const Offset(0, -600));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      expect(
        find.byKey(ValueKey('theme-${AppThemeSelection.values.last.name}')),
        findsOneWidget,
        reason: 'scrolled to the last card',
      );
    });

    testWidgets('wide pane keeps the 220 pt cards', (tester) async {
      await _pumpSettings(tester, section: 'appearance');
      await _openThemeScreen(tester);

      final light = tester.getRect(
        find.byKey(ValueKey('theme-${AppThemeSelection.light.name}')),
      );
      expect(light.width, 220);
    });

    testWidgets('the active option shows a non-color-only selected state', (
      tester,
    ) async {
      await _pumpSettings(
        tester,
        section: 'appearance',
        initialTheme: AppThemeSelection.dark,
      );
      await _openThemeScreen(tester);

      // Selection must not rely on color alone: the active card also renders a
      // check icon and a "Selected" label.
      final selectedCard = find.byKey(
        ValueKey('theme-${AppThemeSelection.dark.name}'),
      );
      expect(
        find.descendant(
          of: selectedCard,
          matching: find.byIcon(Icons.check_circle),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: selectedCard, matching: find.text('Selected')),
        findsOneWidget,
      );

      // And an unselected card shows neither.
      final otherCard = find.byKey(
        ValueKey('theme-${AppThemeSelection.light.name}'),
      );
      expect(
        find.descendant(
          of: otherCard,
          matching: find.byIcon(Icons.check_circle),
        ),
        findsNothing,
      );
    });

    testWidgets('selecting a theme updates the notifier live', (tester) async {
      final ctx = await _pumpSettings(
        tester,
        section: 'appearance',
        initialTheme: AppThemeSelection.system,
      );
      await _openThemeScreen(tester);

      final card = find.byKey(
        ValueKey('theme-${AppThemeSelection.highContrast.name}'),
      );
      await tester.ensureVisible(card);
      await tester.tap(card);
      await tester.pumpAndSettle();

      expect(ctx.themeNotifier.value, equals(AppThemeSelection.highContrast));
    });

    testWidgets('selecting a theme persists to SettingsRepository', (
      tester,
    ) async {
      final ctx = await _pumpSettings(
        tester,
        section: 'appearance',
        initialTheme: AppThemeSelection.system,
      );
      await _openThemeScreen(tester);

      final card = find.byKey(ValueKey('theme-${AppThemeSelection.dark.name}'));
      await tester.ensureVisible(card);
      await tester.tap(card);
      await tester.pumpAndSettle();

      final stored = await ctx.repos.settings.get(kAppThemeKey) as String?;
      expect(stored, equals(AppThemeSelection.dark.name));
    });

    testWidgets('round-trip: stored name is restored to correct selection', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.ensureMigrated();
      await repos.settings.set(kAppThemeKey, AppThemeSelection.light.name);

      final name = await repos.settings.get(kAppThemeKey) as String?;
      final selection = AppThemeSelection.forName(name);

      expect(selection, equals(AppThemeSelection.light));
    });

    testWidgets('default-when-unset resolves to null (System default)', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.ensureMigrated();

      final name = await repos.settings.get(kAppThemeKey) as String?;
      final selection =
          AppThemeSelection.forName(name) ?? AppThemeSelection.system;

      expect(selection, equals(AppThemeSelection.system));
    });

    test('themeMode mapping is correct for each selection', () {
      expect(AppThemeSelection.system.themeMode, ThemeMode.system);
      expect(AppThemeSelection.light.themeMode, ThemeMode.light);
      expect(AppThemeSelection.dark.themeMode, ThemeMode.dark);
      // High-contrast forces the dark slot (both theme slots are high-contrast).
      expect(AppThemeSelection.highContrast.themeMode, ThemeMode.dark);
      expect(AppThemeSelection.highContrast.isHighContrast, isTrue);
      expect(AppThemeSelection.light.isHighContrast, isFalse);
      // Gallery palettes follow their pinned scheme's brightness.
      expect(AppThemeSelection.blulocoLight.themeMode, ThemeMode.light);
      expect(AppThemeSelection.monokai.themeMode, ThemeMode.dark);
    });

    test(
      'inGroup orders gallery sections A→Z and the Default group by canvas',
      () {
        // Gallery sections (Light/Dark) list alphabetically by label.
        for (final group in [AppThemeGroup.light, AppThemeGroup.dark]) {
          final labels = AppThemeSelection.inGroup(
            group,
          ).map((s) => s.label).toList();
          final sorted = [...labels]
            ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
          expect(
            labels,
            equals(sorted),
            reason: '${group.label} gallery section should be alphabetical',
          );
        }
        // The Default group uses a curated order (Light, Dark, Soft dark, High
        // contrast) rather than alphabetical.
        expect(
          AppThemeSelection.inGroup(
            AppThemeGroup.defaultHearth,
          ).map((s) => s.label),
          equals(['Light', 'Dark', 'Soft dark', 'High contrast']),
        );
      },
    );

    test('gallery grouping and brightness resolvers are correct', () {
      expect(AppThemeSelection.system.group, AppThemeGroup.system);
      expect(AppThemeSelection.light.group, AppThemeGroup.defaultHearth);
      expect(AppThemeSelection.highContrast.group, AppThemeGroup.defaultHearth);
      expect(AppThemeSelection.blulocoLight.group, AppThemeGroup.light);
      expect(AppThemeSelection.noctis.group, AppThemeGroup.dark);
      expect(AppThemeSelection.monokai.brightness, Brightness.dark);
      expect(AppThemeSelection.noctisLilac.brightness, Brightness.light);
    });

    testWidgets('selecting a gallery palette persists and updates live', (
      tester,
    ) async {
      final ctx = await _pumpSettings(
        tester,
        section: 'appearance',
        initialTheme: AppThemeSelection.system,
      );
      await _openThemeScreen(tester);

      final card = find.byKey(
        ValueKey('theme-${AppThemeSelection.monokai.name}'),
      );
      await tester.ensureVisible(card);
      await tester.tap(card);
      await tester.pumpAndSettle();

      expect(ctx.themeNotifier.value, equals(AppThemeSelection.monokai));
      final stored = await ctx.repos.settings.get(kAppThemeKey) as String?;
      expect(stored, equals(AppThemeSelection.monokai.name));
    });

    testWidgets('gallery renders labeled group headings', (tester) async {
      await _pumpSettings(tester, section: 'appearance');
      await _openThemeScreen(tester);
      for (final group in AppThemeGroup.values) {
        expect(
          find.text(group.label),
          findsWidgets,
          reason: 'Expected a "${group.label}" section heading',
        );
      }
    });
  });

  group('SettingsScreen — custom themes', () {
    // The Theme screen's list scrolls, so the custom themes can sit below the
    // fold. Scroll the list — located via the always-built System card — until
    // [target] is on screen.
    Future<void> revealInAppearance(WidgetTester tester, Finder target) async {
      final scrollable = find
          .ancestor(
            of: find.byKey(ValueKey('theme-${AppThemeSelection.system.name}')),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(target, 300, scrollable: scrollable);
      await tester.pumpAndSettle();
    }

    testWidgets('with none saved: no Custom themes heading, and the floating '
        'Custom theme button', (tester) async {
      await _pumpSettings(tester, section: 'appearance');
      await _openThemeScreen(tester);
      final button = find.byKey(const ValueKey('new-custom-theme'));
      expect(button, findsOneWidget);
      expect(
        find.descendant(of: button, matching: find.text('Custom theme')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('theme-group-custom')), findsNothing);
    });

    testWidgets('Custom theme opens the editor seeded from the theme in use, '
        'and saving makes the new theme active', (tester) async {
      final ctx = await _pumpSettings(
        tester,
        section: 'appearance',
        initialTheme: AppThemeSelection.dracula,
      );
      await _openThemeScreen(tester);
      await tester.tap(find.byKey(const ValueKey('new-custom-theme')));
      await tester.pumpAndSettle();
      expect(find.byType(ThemeEditorScreen), findsOneWidget);
      final editor = tester.widget<ThemeEditorScreen>(
        find.byType(ThemeEditorScreen),
      );
      expect(
        editor.initial.roles,
        CustomTheme.rolesFromScheme(AppThemeSelection.dracula.scheme!),
      );
      Navigator.of(
        tester.element(find.byType(ThemeEditorScreen)),
      ).pop(editor.initial);
      await tester.pumpAndSettle();

      expect(ctx.customThemes.themes, hasLength(1));
      expect(ctx.customThemes.activeId, ctx.customThemes.themes.single.id);
      expect(find.byKey(const ValueKey('theme-group-custom')), findsOneWidget);
    });

    testWidgets('a theme made with Custom theme is scrolled into view', (
      tester,
    ) async {
      // A short window, so the custom section at the end of the list starts
      // far below the fold.
      final ctx = await _pumpSettings(
        tester,
        section: 'appearance',
        surfaceSize: const Size(1000, 700),
      );
      await _openThemeScreen(tester);
      await tester.tap(find.byKey(const ValueKey('new-custom-theme')));
      await tester.pumpAndSettle();
      final editor = tester.widget<ThemeEditorScreen>(
        find.byType(ThemeEditorScreen),
      );
      Navigator.of(
        tester.element(find.byType(ThemeEditorScreen)),
      ).pop(editor.initial);
      await tester.pumpAndSettle();

      final id = ctx.customThemes.themes.single.id;
      expect(find.byKey(ValueKey('custom-$id')).hitTestable(), findsOneWidget);
    });

    testWidgets('the Custom theme button says it makes a new one', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pumpSettings(tester, section: 'appearance');
      await _openThemeScreen(tester);
      expect(
        tester.getSemantics(find.byKey(const ValueKey('new-custom-theme'))),
        isSemantics(
          label: 'New custom theme',
          isButton: true,
          hasTapAction: true,
        ),
      );
      handle.dispose();
    });

    testWidgets('renders a card for each saved custom theme', (tester) async {
      final ctx = await _pumpSettings(tester, section: 'appearance');
      await _openThemeScreen(tester);
      final created = await ctx.customThemes.duplicate(
        name: 'Test Theme',
        brightness: Brightness.dark,
        roles: CustomTheme.rolesFromScheme(const ColorScheme.dark()),
      );
      await tester.pumpAndSettle();
      await revealInAppearance(
        tester,
        find.byKey(ValueKey('custom-${created.id}')),
      );

      expect(find.byKey(ValueKey('custom-${created.id}')), findsOneWidget);
      expect(find.text('Test Theme'), findsOneWidget);
    });

    testWidgets('selecting a custom card activates it and clears built-in', (
      tester,
    ) async {
      final ctx = await _pumpSettings(
        tester,
        section: 'appearance',
        initialTheme: AppThemeSelection.monokai,
      );
      await _openThemeScreen(tester);
      final created = await ctx.customThemes.duplicate(
        name: 'Test Theme',
        brightness: Brightness.light,
        roles: CustomTheme.rolesFromScheme(const ColorScheme.light()),
      );
      await tester.pumpAndSettle();

      final card = find.byKey(ValueKey('custom-${created.id}'));
      await revealInAppearance(tester, card);
      await tester.tap(card);
      await tester.pumpAndSettle();

      expect(ctx.customThemes.hasActive, isTrue);
      expect(ctx.customThemes.activeId, created.id);
      final storedActive =
          await ctx.repos.settings.get('active_custom_theme') as String?;
      expect(storedActive, created.id);
    });

    testWidgets('selecting a built-in theme clears the active custom theme', (
      tester,
    ) async {
      final ctx = await _pumpSettings(tester, section: 'appearance');
      await _openThemeScreen(tester);
      final created = await ctx.customThemes.duplicate(
        name: 'Test Theme',
        brightness: Brightness.dark,
        roles: CustomTheme.rolesFromScheme(const ColorScheme.dark()),
      );
      await ctx.customThemes.setActive(created.id);
      await tester.pumpAndSettle();
      expect(ctx.customThemes.hasActive, isTrue);

      final builtIn = find.byKey(
        ValueKey('theme-${AppThemeSelection.monokai.name}'),
      );
      await tester.ensureVisible(builtIn);
      await tester.tap(builtIn);
      await tester.pumpAndSettle();

      expect(ctx.customThemes.hasActive, isFalse);
      expect(ctx.themeNotifier.value, AppThemeSelection.monokai);
    });

    Future<void> chooseDelete(WidgetTester tester, String themeId) async {
      final menu = find.byKey(ValueKey('custom-menu-$themeId'));
      await revealInAppearance(tester, menu);
      await tester.tap(menu);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
    }

    testWidgets('deleting a custom theme removes it, says so by name, and '
        'Undo brings it back', (tester) async {
      final ctx = await _pumpSettings(tester, section: 'appearance');
      await _openThemeScreen(tester);
      final created = await ctx.customThemes.duplicate(
        name: 'Doomed Theme',
        brightness: Brightness.dark,
        roles: CustomTheme.rolesFromScheme(const ColorScheme.dark()),
      );
      await tester.pumpAndSettle();

      await chooseDelete(tester, created.id);
      // No dialog: "Confirm before delete" is off by default.
      expect(find.byType(AlertDialog), findsNothing);

      expect(ctx.customThemes.byId(created.id), isNull);
      expect(find.byKey(ValueKey('custom-${created.id}')), findsNothing);
      expect(find.text('"Doomed Theme" deleted.'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('custom-theme-delete-undo')));
      await tester.pumpAndSettle();
      expect(ctx.customThemes.byId(created.id), isNotNull);
      expect(find.byKey(ValueKey('custom-${created.id}')), findsOneWidget);
    });

    testWidgets('Undo keeps a built-in theme chosen after the delete', (
      tester,
    ) async {
      final ctx = await _pumpSettings(tester, section: 'appearance');
      await _openThemeScreen(tester);
      final created = await ctx.customThemes.duplicate(
        name: 'Doomed Theme',
        brightness: Brightness.dark,
        roles: CustomTheme.rolesFromScheme(const ColorScheme.dark()),
      );
      await ctx.customThemes.setActive(created.id);
      await tester.pumpAndSettle();

      final before = ctx.themeNotifier.value;
      await chooseDelete(tester, created.id);
      expect(ctx.customThemes.activeId, isNull);
      // While the Undo prompt is up, the user picks High contrast in the
      // gallery and then goes back to the theme they had: a choice all the
      // same, though the selection ends where it started.
      for (final pick in [AppThemeSelection.highContrast, before]) {
        final card = find.byKey(ValueKey('theme-${pick.name}'));
        await revealInAppearance(tester, card);
        await tester.tap(card);
        await tester.pumpAndSettle();
      }
      expect(ctx.themeNotifier.value, before);

      await tester.tap(find.byKey(const ValueKey('custom-theme-delete-undo')));
      await tester.pumpAndSettle();

      expect(ctx.customThemes.byId(created.id), isNotNull);
      expect(ctx.customThemes.activeId, isNull);
    });

    testWidgets('Undo makes a deleted active theme active again', (
      tester,
    ) async {
      final ctx = await _pumpSettings(tester, section: 'appearance');
      await _openThemeScreen(tester);
      final created = await ctx.customThemes.duplicate(
        name: 'Doomed Theme',
        brightness: Brightness.dark,
        roles: CustomTheme.rolesFromScheme(const ColorScheme.dark()),
      );
      await ctx.customThemes.setActive(created.id);
      await tester.pumpAndSettle();

      await chooseDelete(tester, created.id);
      await tester.tap(find.byKey(const ValueKey('custom-theme-delete-undo')));
      await tester.pumpAndSettle();

      expect(ctx.customThemes.activeId, created.id);
    });

    testWidgets('with Confirm before delete on, Cancel keeps the theme', (
      tester,
    ) async {
      final ctx = await _pumpSettings(
        tester,
        section: 'appearance',
        confirmBeforeDelete: true,
      );
      await _openThemeScreen(tester);
      final created = await ctx.customThemes.duplicate(
        name: 'Keeper Theme',
        brightness: Brightness.dark,
        roles: CustomTheme.rolesFromScheme(const ColorScheme.dark()),
      );
      await tester.pumpAndSettle();

      await chooseDelete(tester, created.id);
      await tester.tap(find.byKey(const ValueKey('confirm-delete-cancel')));
      await tester.pumpAndSettle();

      expect(ctx.customThemes.byId(created.id), isNotNull);
      expect(find.byKey(ValueKey('custom-${created.id}')), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
    });
  });

  group('Theme screen — Appearance entry and search', () {
    /// The `theme-<name>` keys of the built-in cards on screen, in order.
    List<String> shownBuiltIns(WidgetTester tester) => [
      for (final element
          in find
              .byWidgetPredicate(
                (w) =>
                    w.key is ValueKey<String> &&
                    (w.key! as ValueKey<String>).value.startsWith('theme-') &&
                    AppThemeSelection.forName(
                          (w.key! as ValueKey<String>).value.substring(6),
                        ) !=
                        null,
              )
              .evaluate())
        (element.widget.key! as ValueKey<String>).value.substring(6),
    ];

    Future<void> search(WidgetTester tester, String query) async {
      await tester.enterText(find.byKey(const ValueKey('theme-search')), query);
      await tester.pumpAndSettle();
    }

    final headings = [
      for (final g in AppThemeGroup.values) ValueKey('theme-group-${g.name}'),
    ];

    testWidgets('the Appearance row names the theme in use and opens the '
        'Theme screen', (tester) async {
      final ctx = await _pumpSettings(
        tester,
        section: 'appearance',
        initialTheme: AppThemeSelection.catppuccinMocha,
      );
      final row = find.byKey(const ValueKey('appearance-theme'));
      final tile = tester.widget<ListTile>(row);
      // A fixed title says what the row opens; the theme in use sits under it.
      expect((tile.title! as Text).data, 'Theme');
      expect((tile.subtitle! as Text).data, 'Catppuccin Mocha');
      expect((tile.leading! as Icon).icon, Icons.brightness_6_outlined);
      // The gallery itself is no longer inline in Appearance.
      expect(
        find.byKey(ValueKey('theme-${AppThemeSelection.light.name}')),
        findsNothing,
      );

      // A custom theme wins while active, so the row names it instead.
      final created = await ctx.customThemes.duplicate(
        name: 'Barn Dance',
        brightness: Brightness.dark,
        roles: CustomTheme.rolesFromScheme(const ColorScheme.dark()),
      );
      await ctx.customThemes.setActive(created.id);
      await tester.pumpAndSettle();
      expect(
        (tester.widget<ListTile>(row).subtitle! as Text).data,
        'Barn Dance',
      );

      await _openThemeScreen(tester);
      expect(find.byKey(const ValueKey('theme-search')), findsOneWidget);
      expect(find.text('Search themes…'), findsOneWidget);
    });

    testWidgets(
      'unsearched, the themes keep their gallery order and headings',
      (tester) async {
        await _pumpSettings(tester, section: 'appearance');
        await _openThemeScreen(tester);
        for (final heading in headings) {
          expect(find.byKey(heading), findsOneWidget, reason: '$heading');
        }
        expect(shownBuiltIns(tester), [
          for (final g in AppThemeGroup.values)
            for (final s in AppThemeSelection.inGroup(g)) s.name,
        ]);
        // Each heading sits above its own cards.
        expect(
          tester.getTopLeft(find.byKey(const ValueKey('theme-group-dark'))).dy,
          lessThan(
            tester
                .getTopLeft(
                  find.byKey(
                    ValueKey('theme-${AppThemeSelection.dracula.name}'),
                  ),
                )
                .dy,
          ),
        );
      },
    );

    testWidgets('a search by name drops the headings and shows only the '
        'matches', (tester) async {
      await _pumpSettings(tester, section: 'appearance');
      await _openThemeScreen(tester);
      await search(tester, 'nord');
      for (final heading in headings) {
        expect(find.byKey(heading), findsNothing, reason: '$heading');
      }
      expect(
        find.byKey(const ValueKey('theme-search-results')),
        findsOneWidget,
      );
      expect(shownBuiltIns(tester), [
        AppThemeSelection.nordLight.name,
        AppThemeSelection.nord.name,
      ]);
    });

    testWidgets('a color word finds the themes tagged with it', (tester) async {
      await _pumpSettings(tester, section: 'appearance');
      await _openThemeScreen(tester);
      await search(tester, 'purple');
      final shown = shownBuiltIns(tester);
      expect(shown, contains(AppThemeSelection.dracula.name));
      expect(shown, contains(AppThemeSelection.catppuccinLatte.name));
      expect(shown, isNot(contains(AppThemeSelection.gruvboxDark.name)));
    });

    testWidgets('a synonym finds the same themes as its keyword', (
      tester,
    ) async {
      await _pumpSettings(tester, section: 'appearance');
      await _openThemeScreen(tester);
      await search(tester, 'purple');
      final purple = shownBuiltIns(tester);
      await search(tester, 'lavender');
      expect(shownBuiltIns(tester), purple);
    });

    testWidgets('two words narrow together: "dark purple"', (tester) async {
      await _pumpSettings(tester, section: 'appearance');
      await _openThemeScreen(tester);
      await search(tester, 'dark purple');
      final shown = shownBuiltIns(tester);
      expect(shown, contains(AppThemeSelection.dracula.name));
      expect(shown, isNot(contains(AppThemeSelection.catppuccinLatte.name)));
    });

    testWidgets('accents need not be typed', (tester) async {
      await _pumpSettings(tester, section: 'appearance');
      await _openThemeScreen(tester);
      await search(tester, 'frappe');
      expect(shownBuiltIns(tester), [AppThemeSelection.catppuccinFrappe.name]);
    });

    testWidgets('a saved custom theme is found by its name', (tester) async {
      final ctx = await _pumpSettings(tester, section: 'appearance');
      await _openThemeScreen(tester);
      final created = await ctx.customThemes.duplicate(
        name: 'Barn Dance',
        brightness: Brightness.light,
        roles: CustomTheme.rolesFromScheme(const ColorScheme.light()),
      );
      await tester.pumpAndSettle();
      await search(tester, 'barn');
      expect(find.byKey(ValueKey('custom-${created.id}')), findsOneWidget);
      expect(shownBuiltIns(tester), isEmpty);
      expect(find.byKey(const ValueKey('theme-group-custom')), findsNothing);
    });

    testWidgets('the search box takes focus on arrival where a keyboard is '
        'assumed (desktop)', (tester) async {
      HardwareKeyboardPresence.debugReset();
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      try {
        await _pumpSettings(tester, section: 'appearance');
        await _openThemeScreen(tester);
        final field = tester.widget<EditableText>(
          find.descendant(
            of: find.byKey(const ValueKey('theme-search')),
            matching: find.byType(EditableText),
          ),
        );
        expect(field.focusNode.hasFocus, isTrue);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });

    testWidgets('on a phone the search box waits for a tap, so no on-screen '
        'keyboard covers the gallery', (tester) async {
      HardwareKeyboardPresence.debugReset();
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      try {
        await _pumpSettings(tester, section: 'appearance');
        await _openThemeScreen(tester);
        final field = tester.widget<EditableText>(
          find.descendant(
            of: find.byKey(const ValueKey('theme-search')),
            matching: find.byType(EditableText),
          ),
        );
        expect(field.focusNode.hasFocus, isFalse);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });

    testWidgets('a tablet whose hardware keyboard has been used focuses the '
        'search box too', (tester) async {
      HardwareKeyboardPresence.debugReset();
      addTearDown(HardwareKeyboardPresence.debugReset);
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      try {
        await _pumpSettings(tester, section: 'appearance');
        // The app shell starts the listener at launch; this harness has no
        // shell, so start it here, as the shell would.
        HardwareKeyboardPresence.ensureListening();
        // A letter key only a hardware keyboard sends.
        await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
        await tester.pumpAndSettle();
        await _openThemeScreen(tester);
        final field = tester.widget<EditableText>(
          find.descendant(
            of: find.byKey(const ValueKey('theme-search')),
            matching: find.byType(EditableText),
          ),
        );
        expect(field.focusNode.hasFocus, isTrue);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });

    // Pre-release audit finding F-12: a keyboard seen once must not be
    // assumed forever. Leaving the app and coming back forgets it, so a
    // tablet whose keyboard was detached meanwhile is a phone again.
    testWidgets('after the app is left and opened again, a tablet whose '
        'keyboard was used waits for a key before it focuses the search box', (
      tester,
    ) async {
      HardwareKeyboardPresence.debugReset();
      addTearDown(HardwareKeyboardPresence.debugReset);
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      Future<void> lifecycle(List<AppLifecycleState> states) async {
        for (final state in states) {
          tester.binding.handleAppLifecycleStateChanged(state);
        }
        await tester.pump();
      }

      bool searchFocused() => tester
          .widget<EditableText>(
            find.descendant(
              of: find.byKey(const ValueKey('theme-search')),
              matching: find.byType(EditableText),
            ),
          )
          .focusNode
          .hasFocus;
      try {
        await _pumpSettings(tester, section: 'appearance');
        HardwareKeyboardPresence.ensureListening();
        await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
        await tester.pumpAndSettle();

        // A trip to the system's control centre is not leaving the app.
        await lifecycle(const [
          AppLifecycleState.inactive,
          AppLifecycleState.resumed,
        ]);
        await _openThemeScreen(tester);
        expect(searchFocused(), isTrue);
        await tester.pageBack();
        await tester.pumpAndSettle();

        await lifecycle(const [
          AppLifecycleState.inactive,
          AppLifecycleState.hidden,
          AppLifecycleState.paused,
          AppLifecycleState.hidden,
          AppLifecycleState.inactive,
          AppLifecycleState.resumed,
        ]);
        await _openThemeScreen(tester);
        expect(searchFocused(), isFalse);
        await tester.pageBack();
        await tester.pumpAndSettle();

        // A keyboard used again is assumed again.
        await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
        await tester.pumpAndSettle();
        await _openThemeScreen(tester);
        expect(searchFocused(), isTrue);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });

    testWidgets('a search announces how many themes match', (tester) async {
      final handle = tester.ensureSemantics();
      await _pumpSettings(tester, section: 'appearance');
      await _openThemeScreen(tester);
      // No count until there is a search to count.
      expect(find.byKey(const ValueKey('theme-result-count')), findsNothing);
      await search(tester, 'nord');
      final count = find.byKey(const ValueKey('theme-result-count'));
      expect(tester.widget<Text>(count).data, '2 themes');
      expect(
        tester.getSemantics(count),
        isSemantics(label: '2 themes', isLiveRegion: true),
      );
      await search(tester, 'frappe');
      expect(tester.widget<Text>(count).data, '1 theme');
      handle.dispose();
    });

    testWidgets('no match is announced too', (tester) async {
      final handle = tester.ensureSemantics();
      await _pumpSettings(tester, section: 'appearance');
      await _openThemeScreen(tester);
      await search(tester, 'zzzz');
      expect(
        tester.getSemantics(find.text('No themes match your search.')),
        isSemantics(label: 'No themes match your search.', isLiveRegion: true),
      );
      handle.dispose();
    });

    testWidgets('no match says so, and clearing brings the headings back', (
      tester,
    ) async {
      await _pumpSettings(tester, section: 'appearance');
      await _openThemeScreen(tester);
      await search(tester, 'zzzz');
      expect(find.byKey(const ValueKey('theme-no-matches')), findsOneWidget);
      expect(find.text('No themes match your search.'), findsOneWidget);
      expect(shownBuiltIns(tester), isEmpty);

      await tester.tap(find.byKey(const ValueKey('theme-search-clear')));
      await tester.pumpAndSettle();
      for (final heading in headings) {
        expect(find.byKey(heading), findsOneWidget, reason: '$heading');
      }
    });

    testWidgets('selecting a search result applies it', (tester) async {
      final ctx = await _pumpSettings(tester, section: 'appearance');
      await _openThemeScreen(tester);
      await search(tester, 'monokai');
      await tester.tap(
        find.byKey(ValueKey('theme-${AppThemeSelection.monokai.name}')),
      );
      await tester.pumpAndSettle();
      expect(ctx.themeNotifier.value, AppThemeSelection.monokai);
    });
  });

  group('SettingsScreen — section navigation', () {
    testWidgets('sidebar renders a nav item for every section', (tester) async {
      await _pumpSettings(tester);
      expect(
        find.byKey(const ValueKey('settings-nav-appearance')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('settings-nav-dialect')),
        findsOneWidget,
      );
    });

    testWidgets('the sidebar lists every section in its documented order, '
        'Collection between General and Program (#2325), and Glossary & '
        'custom figures after Program', (tester) async {
      await _pumpSettings(tester, surfaceSize: const Size(500, 1400));
      const order = [
        'general',
        'collection',
        'program',
        'glossary',
        'appearance',
        'dialect',
        'defaults',
        'updates',
        'experimental',
        'diagnostics',
        'about',
      ];
      final tops = [
        for (final name in order)
          tester.getTopLeft(find.byKey(ValueKey('settings-nav-$name'))).dy,
      ];
      for (var i = 1; i < tops.length; i++) {
        expect(tops[i], greaterThan(tops[i - 1]), reason: order[i]);
      }
    });

    testWidgets('Collection and Glossary rows use the navigation\'s icons: '
        'Collection\'s card stack flipped vertically, Glossary\'s book', (
      tester,
    ) async {
      await _pumpSettings(tester, surfaceSize: const Size(500, 1400));
      final collection = find.byKey(const ValueKey('settings-nav-collection'));
      final flipped = find.descendant(
        of: collection,
        matching: find.byWidgetPredicate(
          (w) =>
              w is Transform &&
              w.transform.storage[5] == -1 &&
              w.transform.storage[0] == 1,
        ),
      );
      expect(flipped, findsOneWidget);
      expect(
        find.descendant(
          of: flipped,
          matching: find.byIcon(Icons.style_outlined),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('settings-nav-glossary')),
          matching: find.byIcon(Icons.menu_book_outlined),
        ),
        findsOneWidget,
      );
      // In the side-by-side sidebar, selected, it is the filled stack, still
      // flipped.
      await tester.binding.setSurfaceSize(const Size(1000, 1400));
      await tester.pumpAndSettle();
      await tester.tap(collection);
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.descendant(
            of: collection,
            matching: find.byWidgetPredicate(
              (w) => w is Transform && w.transform.storage[5] == -1,
            ),
          ),
          matching: find.byIcon(Icons.style),
        ),
        findsOneWidget,
      );
      // No other row is flipped.
      expect(
        find.byWidgetPredicate(
          (w) => w is Transform && w.transform.storage[5] == -1,
        ),
        findsOneWidget,
      );
    });

    testWidgets('navigation preserves section order, content, and icon pairs', (
      tester,
    ) async {
      await _pumpSettings(tester, surfaceSize: const Size(500, 900));
      final program = find.byKey(const ValueKey('settings-nav-program'));
      final diagnostics = find.byKey(
        const ValueKey('settings-nav-diagnostics'),
      );
      final experimental = find.byKey(
        const ValueKey('settings-nav-experimental'),
      );
      final about = find.byKey(const ValueKey('settings-nav-about'));

      expect(program, findsOneWidget);
      expect(experimental, findsOneWidget);
      expect(
        tester.getTopLeft(experimental).dy,
        lessThan(tester.getTopLeft(diagnostics).dy),
      );
      expect(
        tester.getTopLeft(diagnostics).dy,
        lessThan(tester.getTopLeft(about).dy),
      );
      expect(
        find.descendant(
          of: program,
          matching: find.byIcon(Icons.event_note_outlined),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: experimental,
          matching: find.byIcon(Icons.psychology_outlined),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('settings-nav-updates')),
          matching: find.byIcon(Icons.update_outlined),
        ),
        findsOneWidget,
      );

      await tester.binding.setSurfaceSize(const Size(1000, 2600));
      await tester.pumpAndSettle();

      await tester.tap(program);
      await tester.pumpAndSettle();

      expect(
        find.descendant(of: program, matching: find.byIcon(Icons.event_note)),
        findsOneWidget,
      );
      expect(find.text('Venues'), findsOneWidget);

      await tester.tap(experimental);
      await tester.pumpAndSettle();

      expect(
        find.text(
          'New features may appear here while they are still in development. '
          'These features are experimental and their results may be mixed.',
        ),
        findsOneWidget,
      );
      // The pane has no "Experimental" heading of its own; its subtitle is
      // the first thing at the top.
      expect(find.widgetWithText(SectionHeader, 'Experimental'), findsNothing);
      expect(
        find.descendant(
          of: experimental,
          matching: find.byIcon(Icons.psychology),
        ),
        findsOneWidget,
      );

      final updates = find.byKey(const ValueKey('settings-nav-updates'));
      await tester.tap(updates);
      await tester.pumpAndSettle();

      expect(
        find.descendant(of: updates, matching: find.byIcon(Icons.update)),
        findsOneWidget,
      );
    });

    testWidgets('General, first in the sidebar, is shown by default', (
      tester,
    ) async {
      await _pumpSettings(tester);
      // General is selected in the sidebar and its content is mounted.
      expect(
        tester
            .widget<ListTile>(
              find.byKey(const ValueKey('settings-nav-general')),
            )
            .selected,
        isTrue,
      );
      expect(
        find.byKey(const ValueKey('general-reduce-motion')),
        findsOneWidget,
      );
      // No other section is selected, and Appearance's Theme row is not
      // mounted until its section is chosen.
      for (final tile in tester.widgetList<ListTile>(
        find.byWidgetPredicate(
          (w) =>
              w is ListTile &&
              w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith('settings-nav-'),
        ),
      )) {
        expect(
          tile.selected,
          tile.key == const ValueKey('settings-nav-general'),
          reason: '${tile.key}',
        );
      }
      expect(find.byKey(const ValueKey('appearance-theme')), findsNothing);
    });

    for (final (width, sideBySide) in [
      (AppBreakpoints.split - 1, false),
      (AppBreakpoints.split, true),
    ]) {
      testWidgets('shown on its own, ${width.toInt()} px wide, side by side: '
          '$sideBySide', (tester) async {
        await _pumpSettings(tester, surfaceSize: Size(width, 1400));
        expect(
          find.byKey(const ValueKey('general-reduce-motion')),
          sideBySide ? findsOneWidget : findsNothing,
        );
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('settings-nav-general')),
            matching: find.byIcon(Icons.chevron_right),
          ),
          sideBySide ? findsNothing : findsOneWidget,
        );
      });
    }

    for (final scale in [1.0, 2.0]) {
      testWidgets('no sidebar label breaks inside a word at ${scale}x text', (
        tester,
      ) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await _pumpSettings(tester);

        final tiles = find.byWidgetPredicate(
          (w) =>
              w is ListTile &&
              w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith('settings-nav-'),
        );
        final sideBySide = find
            .byKey(const ValueKey('general-reduce-motion'))
            .evaluate()
            .isNotEmpty;
        if (scale == 2.0) {
          // The longest word cannot fit the widest sidebar: one pane instead.
          expect(sideBySide, isFalse);
        }
        for (final tile in tiles.evaluate()) {
          final paragraph = tester.renderObject<RenderParagraph>(
            find.descendant(
              of: find.byWidget(tile.widget),
              matching: find.byType(Text),
            ),
          );
          final label = paragraph.text.toPlainText();
          for (final word in label.split(' ')) {
            final painter = TextPainter(
              text: TextSpan(text: word, style: paragraph.text.style),
              textDirection: TextDirection.ltr,
              textScaler: paragraph.textScaler,
            )..layout();
            expect(
              paragraph.constraints.maxWidth,
              greaterThanOrEqualTo(painter.width),
              reason: '"$word" of "$label" must fit on its line',
            );
            painter.dispose();
          }
        }
      });
    }

    testWidgets('every sidebar label fits on one line', (tester) async {
      // The test font draws every glyph as wide as the font size, so text is
      // scaled down until the longest label, "Glossary & custom figures",
      // fits within the sidebar's cap (at 0.5 its 25 glyphs plus the tile's
      // chrome land exactly on the 280 px cap and wrap); a fixed 180 px
      // sidebar still wraps it.
      tester.platformDispatcher.textScaleFactorTestValue = 0.45;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await _pumpSettings(tester);

      double labelHeight(String section) => tester
          .getSize(
            find.descendant(
              of: find.byKey(ValueKey('settings-nav-$section')),
              matching: find.byType(Text),
            ),
          )
          .height;
      final oneLine = labelHeight('general');
      for (final section in [
        'collection',
        'program',
        'glossary',
        'appearance',
        'dialect',
        'defaults',
        'updates',
        'experimental',
        'diagnostics',
        'about',
      ]) {
        expect(labelHeight(section), oneLine, reason: section);
      }
    });

    testWidgets('selecting Dialect swaps the content pane', (tester) async {
      await _pumpSettings(tester);
      await tester.tap(find.byKey(const ValueKey('settings-nav-dialect')));
      await tester.pumpAndSettle();

      // Now dialect tiles are shown and Appearance's Theme row is gone.
      expect(
        find.byKey(ValueKey('dialect-tile-${Dialect.larksRobins.name}')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('appearance-theme')), findsNothing);
    });

    testWidgets('narrow layout pushes a detail page that updates live', (
      tester,
    ) async {
      final ctx = await _pumpSettings(
        tester,
        initialDialect: Dialect.larksRobins,
        surfaceSize: const Size(500, 900),
      );

      // Narrow layout: tapping a nav row pushes the section as its own page.
      await tester.tap(find.byKey(const ValueKey('settings-nav-dialect')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(ValueKey('dialect-tile-${Dialect.leadsFollows.name}')),
        findsOneWidget,
      );

      // Selecting a dialect on the pushed page must update it live (the route
      // depends on ActiveDialectScope, so the notifier change rebuilds it).
      await tester.tap(
        find.byKey(ValueKey('dialect-tile-${Dialect.leadsFollows.name}')),
      );
      await tester.pumpAndSettle();
      expect(ctx.notifier.value, Dialect.leadsFollows);

      final group = tester.widget<RadioGroup<String>>(
        find.byType(RadioGroup<String>),
      );
      expect(group.groupValue, Dialect.leadsFollows.name);
    });
  });

  group('SectionHeader — shared widget', () {
    testWidgets('settings sections render via the shared SectionHeader', (
      tester,
    ) async {
      // Taller than the default so Appearance's second header is still built:
      // the search bar above the panes takes a band of the viewport.
      await _pumpSettings(
        tester,
        section: 'appearance',
        surfaceSize: const Size(1000, 2800),
      );

      // The Appearance section's headers are rendered
      // by the shared SectionHeader (extracted from this screen so the dance
      // editor can reuse the identical style).
      expect(find.widgetWithText(SectionHeader, 'Theme'), findsOneWidget);
      expect(find.widgetWithText(SectionHeader, 'Easter eggs'), findsOneWidget);
    });
    group('SettingsScreen — Device Sync (ADR-004/W13)', () {
      Future<void> openDeviceSync(WidgetTester tester) =>
          _openDeviceSync(tester);

      setUp(() {
        _syncNetwork.kind = SyncNetworkKind.unmetered;
        _syncCoordinator = null;
        _pairingProbeFactory = null;
      });

      testWidgets('has its own section between Defaults and Updates, and '
          'Experimental no longer holds it', (tester) async {
        await _pumpSettings(tester);
        final nav = find.byKey(const ValueKey('settings-nav-deviceSync'));
        expect(nav, findsOneWidget);
        expect(
          find.descendant(
            of: nav,
            matching: find.byIcon(Icons.phonelink_outlined),
          ),
          findsOneWidget,
        );
        double top(String section) =>
            tester.getTopLeft(find.byKey(ValueKey('settings-nav-$section'))).dy;
        expect(top('defaults'), lessThan(top('deviceSync')));
        expect(top('deviceSync'), lessThan(top('updates')));

        // Its own page: the switch is in view with sync off, with no group
        // to open first.
        await _openDeviceSync(tester);
        expect(
          find.byKey(const ValueKey('sync-enabled-toggle')),
          findsOneWidget,
        );
        // Out of the Experimental pane, the page says so itself.
        expect(
          find.text(
            'Device Sync is experimental, so it may change before it '
            'becomes a regular feature.',
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(of: nav, matching: find.byIcon(Icons.phonelink)),
          findsOneWidget,
          reason: 'the filled icon marks the selected section',
        );

        await tester.tap(
          find.byKey(const ValueKey('settings-nav-experimental')),
        );
        await tester.pumpAndSettle();
        // Scoped to the Experimental pane's own text, so a leftover group
        // there is caught whatever its keys, open or collapsed (a collapsed
        // group still shows its heading).
        final pane = find.byType(ExperimentalSection);
        expect(pane, findsOneWidget);
        for (final text in ['Device Sync', 'Turn on Device Sync']) {
          expect(
            find.descendant(of: pane, matching: find.text(text)),
            findsNothing,
            reason: text,
          );
        }
      });

      testWidgets('shows its status while sync is on', (tester) async {
        final harness = await _pumpSettings(tester);
        await harness.repos.settings.set('sync_enabled', true);
        await SyncScope.of(tester.element(find.byType(SettingsScreen))).load();
        await _openDeviceSync(tester);

        expect(find.byKey(const ValueKey('sync-status')), findsOneWidget);
      });

      testWidgets('is off by default and shows no status until turned on', (
        tester,
      ) async {
        final harness = await _pumpSettings(tester);
        await openDeviceSync(tester);

        expect(
          tester
              .widget<SwitchListTile>(
                find.byKey(const ValueKey('sync-enabled-toggle')),
              )
              .value,
          isFalse,
        );
        expect(find.byKey(const ValueKey('sync-status')), findsNothing);
        expect(find.byKey(const ValueKey('sync-now')), findsNothing);
        expect(await harness.repos.settings.get('sync_enabled'), isNull);
      });

      testWidgets('says so when the saved sync settings could not be read, '
          'even though sync is off', (tester) async {
        await _pumpSettings(tester, syncSettingsUnreadable: true);
        await openDeviceSync(tester);

        expect(
          find.byKey(const ValueKey('sync-settings-unreadable')),
          findsOneWidget,
        );
        expect(
          tester
              .widget<SwitchListTile>(
                find.byKey(const ValueKey('sync-enabled-toggle')),
              )
              .value,
          isFalse,
        );
      });

      testWidgets(
        'a load that fails later (a backup restore) shows the notice on '
        'the open section',
        (tester) async {
          final harness = await _pumpSettings(tester);
          await _openDeviceSync(tester);
          expect(
            find.byKey(const ValueKey('sync-settings-unreadable')),
            findsNothing,
          );

          harness.syncSettings.failing = true;
          final controller = SyncScope.of(
            tester.element(find.byType(SettingsScreen)),
          );
          await expectLater(controller.load(), throwsStateError);
          await tester.pumpAndSettle();

          expect(
            find.byKey(const ValueKey('sync-settings-unreadable')),
            findsOneWidget,
          );
        },
      );

      testWidgets('shows no unreadable-settings notice when the read works', (
        tester,
      ) async {
        await _pumpSettings(tester);
        await openDeviceSync(tester);

        expect(
          find.byKey(const ValueKey('sync-settings-unreadable')),
          findsNothing,
        );
      });

      testWidgets('turning it on persists consent and shows WiFi-only on', (
        tester,
      ) async {
        final harness = await _pumpSettings(tester);
        await openDeviceSync(tester);

        await tester.tap(find.byKey(const ValueKey('sync-enabled-toggle')));
        await tester.pumpAndSettle();

        expect(await harness.repos.settings.get('sync_enabled'), isTrue);
        expect(find.text('Sync only on Wi-Fi'), findsOneWidget);
        final wifi = tester.widget<SwitchListTile>(
          find.widgetWithText(SwitchListTile, 'Sync only on Wi-Fi'),
        );
        expect(wifi.value, isTrue);
        expect(find.text('Not connected to a store yet.'), findsOneWidget);
      });

      testWidgets('exclude-imports is off by default and persists when toggled '
          '(ADR-004/W13 PR3)', (tester) async {
        final harness = await _pumpSettings(tester);
        await openDeviceSync(tester);
        await tester.tap(find.byKey(const ValueKey('sync-enabled-toggle')));
        await tester.pumpAndSettle();

        final toggle = find.byKey(
          const ValueKey('sync-exclude-imports-toggle'),
        );
        expect(
          tester.widget<SwitchListTile>(toggle).value,
          isFalse,
          reason: 'off by default (spec §6.1)',
        );
        expect(
          await harness.repos.settings.get('sync_exclude_imports'),
          isNull,
        );

        await tester.tap(toggle);
        await tester.pumpAndSettle();

        expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
        expect(
          await harness.repos.settings.get('sync_exclude_imports'),
          isTrue,
        );
      });

      // Spec §6.1 requires BOTH consequences of sync_exclude_imports to be
      // surfaced at the setting rather than left to be discovered. The
      // subtitle carried only the first for as long as the toggle existed.
      testWidgets(
        'the exclude-imports subtitle states both §6.1 consequences: turning '
        'it on removes nothing, turning it off republishes',
        (tester) async {
          await _pumpSettings(tester);
          await openDeviceSync(tester);
          await tester.tap(find.byKey(const ValueKey('sync-enabled-toggle')));
          await tester.pumpAndSettle();

          final subtitle = tester
              .widget<Text>(
                find.descendant(
                  of: find.byKey(const ValueKey('sync-exclude-imports-toggle')),
                  matching: find.textContaining('Off by default'),
                ),
              )
              .data!;
          expect(subtitle, contains('Nothing is removed from your other'));
          expect(
            subtitle,
            contains('turning it off uploads the skipped dances again'),
          );
        },
      );

      /// Brings the section up already attached to [endpoint], the way a
      /// device that paired in an earlier session starts.
      Future<CompendiumRepositories> pumpAttached(
        WidgetTester tester, {
        required String endpoint,
      }) async {
        final harness = await _pumpSettings(tester);
        await harness.repos.settings.set(
          'sync_id',
          'alpha-bravo-charlie-delta',
        );
        await harness.repos.settings.set('sync_endpoint', endpoint);
        final controller = SyncScope.of(
          tester.element(find.byType(SettingsScreen)),
        );
        await controller.setEnabled(true);
        await controller.load();
        await openDeviceSync(tester);
        return harness.repos;
      }

      // ADR-004 requires the endpoint shown un-abstracted as a URL in
      // Settings whether or not it is the default. Before this, a device on
      // the default server saw no address on the section at all.
      testWidgets(
        'a device paired to the default server shows that server as a URL',
        (tester) async {
          await pumpAttached(tester, endpoint: kDefaultSyncEndpoint);

          expect(find.byKey(const ValueKey('sync-endpoint')), findsOneWidget);
          expect(
            find.text('Syncing with https://athenaeum.callerscompendium.com/'),
            findsOneWidget,
          );
          // Not flagged as custom: the default server is not a trust decision
          // the user made.
          expect(
            find.byKey(const ValueKey('sync-custom-endpoint')),
            findsNothing,
          );
        },
      );

      testWidgets(
        'a custom server is still flagged prominently, and as a URL (spec §8)',
        (tester) async {
          await pumpAttached(tester, endpoint: 'https://sync.example.test/');

          final tile = find.byKey(const ValueKey('sync-custom-endpoint'));
          expect(tile, findsOneWidget);
          expect(
            find.text(
              'Syncing with a custom server: https://sync.example.test/',
            ),
            findsOneWidget,
          );
          expect(find.byKey(const ValueKey('sync-endpoint')), findsNothing);
          final card = tester.widget<NoticeCard>(
            find.descendant(of: tile, matching: find.byType(NoticeCard)),
          );
          expect(
            card.kind,
            NoticeKind.error,
            reason: 'a custom endpoint keeps its prominent §8 treatment',
          );
        },
      );

      // ADR-004 names the count as *the* mitigation for a merge the user is
      // never shown, so it cannot live only in the pairing dialog: three of
      // the four fresh-attach paths have no dialog at all.
      testWidgets(
        'a fresh attach that merged duplicates reports the count on the '
        'status surface, and it survives a later pass that merged none',
        (tester) async {
          final repos = await pumpAttached(
            tester,
            endpoint: kDefaultSyncEndpoint,
          );
          var merges = 3;
          _syncCoordinator = SyncCoordinator(
            syncId: 'configured',
            deviceId: 'device',
            store: CompendiumSyncCoordinatorStore(repos),
            transport: NoopSyncCoordinatorTransport(),
            passOperation: ({initialStore}) async => SyncPassResult(
              SyncPassStatus.completed,
              duplicateCount: merges,
            ),
          );
          addTearDown(_syncCoordinator!.dispose);

          expect(
            find.byKey(const ValueKey('sync-merged-duplicates')),
            findsNothing,
            reason: 'nothing has attached yet',
          );

          await tester.tap(find.byKey(const ValueKey('sync-now')));
          await tester.pumpAndSettle();

          expect(
            find.byKey(const ValueKey('sync-merged-duplicates')),
            findsOneWidget,
          );
          expect(
            find.text('Found and merged 3 duplicate dances.'),
            findsOneWidget,
          );

          // An ordinary pass reports zero (it runs
          // refreshDanceAmbiguityReviews, which hard-codes it), so a zero says
          // nothing about whether the earlier merge happened. The count must
          // outlive the pass that produced it.
          merges = 0;
          await tester.tap(find.byKey(const ValueKey('sync-now')));
          await tester.pumpAndSettle();

          expect(
            find.text('Found and merged 3 duplicate dances.'),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'disconnecting drops the merged-duplicates count with the store it '
        'belongs to',
        (tester) async {
          final repos = await pumpAttached(
            tester,
            endpoint: kDefaultSyncEndpoint,
          );
          _syncCoordinator = SyncCoordinator(
            syncId: 'configured',
            deviceId: 'device',
            store: CompendiumSyncCoordinatorStore(repos),
            transport: NoopSyncCoordinatorTransport(),
            passOperation: ({initialStore}) async => const SyncPassResult(
              SyncPassStatus.completed,
              duplicateCount: 4,
            ),
          );
          addTearDown(_syncCoordinator!.dispose);
          await tester.tap(find.byKey(const ValueKey('sync-now')));
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('sync-merged-duplicates')),
            findsOneWidget,
          );

          await tester.tap(find.byKey(const ValueKey('sync-disconnect')));
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey('sync-disconnect-confirm')),
          );
          await tester.pumpAndSettle();

          expect(
            find.byKey(const ValueKey('sync-merged-duplicates')),
            findsNothing,
          );
        },
      );

      testWidgets('the not-a-backup disclosure is on the status surface', (
        tester,
      ) async {
        await _pumpSettings(tester);
        await openDeviceSync(tester);
        await tester.tap(find.byKey(const ValueKey('sync-enabled-toggle')));
        await tester.pumpAndSettle();

        final status = find.byKey(const ValueKey('sync-status'));
        final disclosure = find.byKey(const ValueKey('sync-not-a-backup'));
        expect(status, findsOneWidget);
        expect(disclosure, findsOneWidget);
        expect(
          tester.widget<Text>(disclosure).data,
          contains('Sync is not a backup'),
        );
      });

      testWidgets('warns as the disuse expiry approaches', (tester) async {
        final harness = await _pumpSettings(tester);
        await harness.repos.settings.set('sync_id', 'correct horse battery');
        final controller = SyncScope.of(
          tester.element(find.byType(SettingsScreen)),
        );
        await controller.setEnabled(true);
        await harness.repos.settings.set(
          'sync_last_success_at',
          DateTime.now()
              .toUtc()
              .subtract(const Duration(days: 22))
              .toIso8601String(),
        );
        await controller.load();
        await openDeviceSync(tester);

        expect(
          find.byKey(const ValueKey('sync-expiry-warning')),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('sync-not-a-backup')), findsOneWidget);
      });

      testWidgets(
        'a manual sync on a metered connection explains and routes to '
        'the WiFi setting',
        (tester) async {
          final harness = await _pumpSettings(tester);
          await harness.repos.settings.set('sync_id', 'correct horse battery');
          final controller = SyncScope.of(
            tester.element(find.byType(SettingsScreen)),
          );
          await controller.setEnabled(true);
          await controller.load();
          _syncCoordinator = SyncCoordinator(
            syncId: 'configured',
            deviceId: 'device',
            store: CompendiumSyncCoordinatorStore(harness.repos),
            transport: NoopSyncCoordinatorTransport(),
            passOperation: ({initialStore}) async =>
                throw StateError('a metered manual sync must not run a pass'),
          );
          addTearDown(_syncCoordinator!.dispose);
          _syncNetwork.kind = SyncNetworkKind.metered;
          await openDeviceSync(tester);

          await tester.tap(find.byKey(const ValueKey('sync-now')));
          await tester.pumpAndSettle();

          expect(
            find.textContaining('Sync only on Wi-Fi is on'),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'a request to show the WiFi setting scrolls it back into view from '
        'the bottom of a short page',
        (tester) async {
          // A short page scrolled to its foot puts the switch well past any
          // lazy list's cache extent: routing must not depend on the switch
          // having been built.
          final harness = await _pumpSettings(tester);
          await harness.repos.settings.set('sync_id', 'correct horse battery');
          final controller = SyncScope.of(
            tester.element(find.byType(SettingsScreen)),
          );
          await controller.setEnabled(true);
          await controller.load();
          await openDeviceSync(tester);
          await tester.binding.setSurfaceSize(const Size(1000, 420));
          await tester.pumpAndSettle();

          final wifi = find.text('Sync only on Wi-Fi');
          final page = find.descendant(
            of: find.byType(DeviceSyncSection),
            matching: find.byType(Scrollable),
          );
          await tester.scrollUntilVisible(
            find.byKey(const ValueKey('sync-wipe')),
            100,
            scrollable: page.first,
          );
          await tester.pumpAndSettle();
          expect(wifi.hitTestable(), findsNothing, reason: 'scrolled away');

          // What a manual attempt on a metered connection does (the test
          // above taps Sync now for it): ask the page to show the switch.
          controller.wifiSettingRequests.value++;
          await tester.pumpAndSettle();

          expect(wifi.hitTestable(), findsOneWidget);
        },
      );

      testWidgets(
        'keeps its last row clear of the bottom safe area, as the other '
        'panes do',
        (tester) async {
          final harness = await _pumpSettings(tester);
          // A home indicator or gesture bar: 34 logical pixels.
          tester.view.padding = FakeViewPadding(
            bottom: 34 * tester.view.devicePixelRatio,
          );
          addTearDown(tester.view.resetPadding);
          await harness.repos.settings.set('sync_id', 'correct horse battery');
          await harness.repos.settings.set(
            'sync_endpoint',
            'https://sync.example.test/',
          );
          await harness.repos.settings.set('sync_device_id', 'this_device');
          final controller = SyncScope.of(
            tester.element(find.byType(SettingsScreen)),
          );
          await controller.setEnabled(true);
          await controller.load();
          await openDeviceSync(tester);
          await tester.binding.setSurfaceSize(const Size(1000, 420));
          await tester.pumpAndSettle();

          final page = find
              .descendant(
                of: find.byType(DeviceSyncSection),
                matching: find.byType(Scrollable),
              )
              .first;
          final position = tester.state<ScrollableState>(page).position;
          position.jumpTo(position.maxScrollExtent);
          await tester.pumpAndSettle();

          final last = find.byKey(const ValueKey('sync-wipe'));
          expect(
            tester.getBottomLeft(last).dy,
            lessThanOrEqualTo(tester.getBottomLeft(page).dy - 34),
          );
        },
      );

      testWidgets(
        'a failed pass is shown, and an earlier last-synced time is not lost',
        (tester) async {
          final harness = await _pumpSettings(tester);
          await harness.repos.settings.set('sync_id', 'correct horse battery');
          final controller = SyncScope.of(
            tester.element(find.byType(SettingsScreen)),
          );
          await controller.setEnabled(true);
          await controller.load();
          var shouldFail = false;
          _syncCoordinator = SyncCoordinator(
            syncId: 'configured',
            deviceId: 'device',
            store: CompendiumSyncCoordinatorStore(harness.repos),
            transport: NoopSyncCoordinatorTransport(),
            passOperation: ({initialStore}) async => shouldFail
                ? const SyncPassResult(SyncPassStatus.failed)
                : const SyncPassResult(SyncPassStatus.completed),
          );
          addTearDown(_syncCoordinator!.dispose);
          await openDeviceSync(tester);

          // A completed pass first, to establish a last-synced time.
          await tester.tap(find.byKey(const ValueKey('sync-now')));
          await tester.pumpAndSettle();
          expect(find.textContaining('Last synced'), findsOneWidget);

          // A failed pass must replace the stale "last synced" headline —
          // not be silently absorbed by it — while still naming the earlier
          // success separately.
          shouldFail = true;
          await tester.tap(find.byKey(const ValueKey('sync-now')));
          await tester.pumpAndSettle();

          expect(find.text('Last sync failed.'), findsOneWidget);
          expect(
            find.byKey(const ValueKey('sync-status-last-success')),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'a stale-epoch pass reports the store changed, not a stale success',
        (tester) async {
          final harness = await _pumpSettings(tester);
          await harness.repos.settings.set('sync_id', 'correct horse battery');
          final controller = SyncScope.of(
            tester.element(find.byType(SettingsScreen)),
          );
          await controller.setEnabled(true);
          await controller.load();
          _syncCoordinator = SyncCoordinator(
            syncId: 'configured',
            deviceId: 'device',
            store: CompendiumSyncCoordinatorStore(harness.repos),
            transport: NoopSyncCoordinatorTransport(),
            passOperation: ({initialStore}) async =>
                const SyncPassResult(SyncPassStatus.staleEpoch),
          );
          addTearDown(_syncCoordinator!.dispose);
          await openDeviceSync(tester);

          await tester.tap(find.byKey(const ValueKey('sync-now')));
          await tester.pumpAndSettle();

          expect(find.textContaining('was replaced'), findsOneWidget);
        },
      );

      testWidgets(
        'a store that no longer exists is explained without claiming a '
        'cause the server did not give',
        (tester) async {
          final harness = await _pumpSettings(tester);
          await harness.repos.settings.set('sync_id', 'correct horse battery');
          final controller = SyncScope.of(
            tester.element(find.byType(SettingsScreen)),
          );
          await controller.setEnabled(true);
          await controller.load();
          _syncCoordinator = SyncCoordinator(
            syncId: 'configured',
            deviceId: 'device',
            store: CompendiumSyncCoordinatorStore(harness.repos),
            transport: NoopSyncCoordinatorTransport(),
            passOperation: ({initialStore}) async =>
                const SyncPassResult(SyncPassStatus.replacementRequired),
          );
          addTearDown(_syncCoordinator!.dispose);
          await openDeviceSync(tester);

          await tester.tap(find.byKey(const ValueKey('sync-now')));
          await tester.pumpAndSettle();

          expect(find.textContaining('may have expired'), findsOneWidget);
        },
      );

      testWidgets(
        'a phrase no store has ever answered to is reported as not found, '
        'not as expired',
        (tester) async {
          final harness = await _pumpSettings(tester);
          await harness.repos.settings.set('sync_id', 'correct horse battery');
          final controller = SyncScope.of(
            tester.element(find.byType(SettingsScreen)),
          );
          await controller.setEnabled(true);
          await controller.load();
          _syncCoordinator = SyncCoordinator(
            syncId: 'configured',
            deviceId: 'device',
            store: CompendiumSyncCoordinatorStore(harness.repos),
            transport: NoopSyncCoordinatorTransport(),
            passOperation: ({initialStore}) async =>
                const SyncPassResult(SyncPassStatus.firstTimeStoreRequired),
          );
          addTearDown(_syncCoordinator!.dispose);
          await openDeviceSync(tester);

          await tester.tap(find.byKey(const ValueKey('sync-now')));
          await tester.pumpAndSettle();

          // §6.2 keeps a never-seen phrase apart from a store that has gone:
          // nothing existed to expire, so the expiry wording would explain a
          // store that was never there.
          expect(find.textContaining('No store has this'), findsOneWidget);
          expect(find.textContaining('may have expired'), findsNothing);
        },
      );

      // A *report* is defined by the spec as a user-visible, non-blocking
      // notice that outlasts the pass which raised it
      // (docs/design/sync-spec.md:46). The engine raises twelve codes and the
      // isolate ships them across intact, but nothing in `app/lib` read
      // `SyncPassResult.reports`, so a pass that ended `completed` while
      // holding a permanent equal-`updatedAt` divergence looked exactly like
      // a clean sync (#1349 finding 1).
      group('pass reports (spec §2 "report", §6.3, §6.4)', () {
        /// Pairs the device, turns sync on, and installs a coordinator whose
        /// pass returns whatever [result] currently holds, so a test can walk
        /// a sequence of passes through the real controller and widget rather
        /// than an inline fake of either.
        Future<
          ({
            SyncController controller,
            List<int> passes,
            CompendiumRepositories repos,
          })
        >
        pumpPassing(
          WidgetTester tester,
          SyncPassResult Function() result, {
          String? endpoint,
        }) async {
          final harness = await _pumpSettings(tester);
          await harness.repos.settings.set('sync_id', 'correct horse battery');
          if (endpoint != null) {
            await harness.repos.settings.set(kSyncEndpointKey, endpoint);
          }
          final controller = SyncScope.of(
            tester.element(find.byType(SettingsScreen)),
          );
          await controller.setEnabled(true);
          await controller.load();
          final passes = <int>[];
          _syncCoordinator = SyncCoordinator(
            syncId: 'configured',
            deviceId: 'device',
            store: CompendiumSyncCoordinatorStore(harness.repos),
            transport: NoopSyncCoordinatorTransport(),
            passOperation: ({initialStore}) async {
              passes.add(1);
              return result();
            },
          );
          addTearDown(_syncCoordinator!.dispose);
          await openDeviceSync(tester);
          return (controller: controller, passes: passes, repos: harness.repos);
        }

        Future<void> syncNow(WidgetTester tester) async {
          await tester.tap(find.byKey(const ValueKey('sync-now')));
          await tester.pumpAndSettle();
        }

        const tie = SyncReport(
          code: SyncReportCode.equalUpdatedAt,
          kind: SyncRecordKind.dance,
          recordId: 'dance-1',
          message: 'Different record bodies have the same updatedAt.',
        );
        const divergence = ValueKey('sync-notice-divergence');

        testWidgets('an equal-updatedAt tie on a completed pass is shown '
            'beside the status', (tester) async {
          var result = const SyncPassResult(
            SyncPassStatus.completed,
            reports: [tie],
          );
          await pumpPassing(tester, () => result);
          await syncNow(tester);

          expect(find.byKey(divergence), findsOneWidget);
          // The pass completed, so the headline is still the success line: a
          // report names a condition, it does not fail the pass.
          expect(find.textContaining('Last synced'), findsOneWidget);
        });

        testWidgets('the notice survives the next pass that raises the same '
            'condition, and is shown once', (tester) async {
          var result = const SyncPassResult(
            SyncPassStatus.completed,
            reports: [tie],
          );
          await pumpPassing(tester, () => result);
          await syncNow(tester);
          await syncNow(tester);

          expect(find.byKey(divergence), findsOneWidget);
        });

        testWidgets('the notice stops being shown once a completed pass no '
            'longer raises it', (tester) async {
          var result = const SyncPassResult(
            SyncPassStatus.completed,
            reports: [tie],
          );
          await pumpPassing(tester, () => result);
          await syncNow(tester);
          expect(find.byKey(divergence), findsOneWidget);

          result = const SyncPassResult(SyncPassStatus.completed);
          await syncNow(tester);

          expect(find.byKey(divergence), findsNothing);
        });

        testWidgets('a notice outlives a pass that failed before it could '
            're-check the condition', (tester) async {
          var result = const SyncPassResult(
            SyncPassStatus.completed,
            reports: [tie],
          );
          await pumpPassing(tester, () => result);
          await syncNow(tester);

          // A pass that never reached the merge raises nothing; clearing on
          // it would retract a standing divergence for an unrelated network
          // failure, which is the same class of silence as #1349 itself.
          result = const SyncPassResult(SyncPassStatus.failed);
          await syncNow(tester);

          expect(find.byKey(divergence), findsOneWidget);
          expect(find.text('Last sync failed.'), findsOneWidget);
        });

        testWidgets('a local creation kept from a peer deletion is surfaced '
            '(§6.4)', (tester) async {
          var result = const SyncPassResult(
            SyncPassStatus.completed,
            reports: [
              SyncReport(
                code: SyncReportCode.unseenLocalCreation,
                kind: SyncRecordKind.program,
                recordId: 'program-1',
                message: 'A locally-created record would be resolved out.',
              ),
            ],
          );
          await pumpPassing(tester, () => result);
          await syncNow(tester);

          expect(
            find.byKey(const ValueKey('sync-notice-keptLocalCreation')),
            findsOneWidget,
          );
        });

        testWidgets('every code that skips a record reaches the '
            'skipped-record notice', (tester) async {
          const codes = [
            SyncReportCode.quarantinedRecord,
            SyncReportCode.unresolvedBlob,
            SyncReportCode.nonCanonicalWireBody,
            SyncReportCode.invalidClassification,
            SyncReportCode.malformedRecord,
            SyncReportCode.blobIdentityMismatch,
            SyncReportCode.unresolvedReference,
          ];
          var result = const SyncPassResult(SyncPassStatus.completed);
          await pumpPassing(tester, () => result);

          for (final code in codes) {
            result = SyncPassResult(
              SyncPassStatus.completed,
              // Every code in this group describes an *inbound* record, so
              // each carries the peer it came from. `quarantinedRecord`
              // without one is a different condition entirely — see the
              // local-quarantine test below.
              reports: [
                SyncReport(code: code, message: 'skipped', peerId: 'peer-1'),
              ],
            );
            await syncNow(tester);
            expect(
              find.byKey(const ValueKey('sync-notice-skippedRecord')),
              findsOneWidget,
              reason: '$code must reach the skipped-record notice',
            );
          }
        });

        // `quarantinedRecord` is raised for two different conditions and
        // `peerId` is the only thing that tells them apart: an inbound record
        // held back (peer id set), and a local row peer-only repair could not
        // rescue, withheld from publication with its dependents (peer id
        // null). Showing "records from another device … check their app
        // version" for the local case is the reported defect in miniature —
        // sending the user to the wrong device.
        testWidgets('a locally quarantined record is not reported as another '
            "device's skipped record", (tester) async {
          var result = const SyncPassResult(
            SyncPassStatus.completed,
            reports: [
              SyncReport(
                code: SyncReportCode.quarantinedRecord,
                kind: SyncRecordKind.dance,
                recordId: 'dance-9',
                message:
                    'Record remained quarantined after peer-only timestamp '
                    'repair; 2 database-FK dependents withheld.',
              ),
            ],
          );
          await pumpPassing(tester, () => result);
          await syncNow(tester);

          expect(
            find.byKey(const ValueKey('sync-notice-quarantinedLocal')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('sync-notice-skippedRecord')),
            findsNothing,
            reason: 'nothing was received, so nothing was skipped',
          );
          expect(
            find.textContaining('another device'),
            findsNothing,
            reason: 'the remedy is this device, not another one',
          );
        });

        testWidgets('a suspect peer clock is surfaced', (tester) async {
          var result = const SyncPassResult(
            SyncPassStatus.completed,
            reports: [
              SyncReport(
                code: SyncReportCode.clockSuspect,
                message: 'Every peer timestamp exceeded the clock window.',
              ),
            ],
          );
          await pumpPassing(tester, () => result);
          await syncNow(tester);

          expect(
            find.byKey(const ValueKey('sync-notice-clock')),
            findsOneWidget,
          );
        });

        testWidgets('an inbound update deferred by a concurrent local edit is '
            'surfaced', (tester) async {
          var result = const SyncPassResult(
            SyncPassStatus.completed,
            reports: [
              SyncReport(
                code: SyncReportCode.concurrentLocalChange,
                kind: SyncRecordKind.dance,
                recordId: 'dance-2',
                message: 'Local record changed while sync was preparing.',
              ),
            ],
          );
          await pumpPassing(tester, () => result);
          await syncNow(tester);

          expect(
            find.byKey(const ValueKey('sync-notice-deferredInbound')),
            findsOneWidget,
          );
        });

        testWidgets('a device that is syncing but not taking changes gets '
            'a needs-you notice of its own, naming it by tag', (tester) async {
          SyncReport refused(String peerId, String recordId) => SyncReport(
            code: SyncReportCode.unreflectedPublication,
            kind: SyncRecordKind.dance,
            recordId: recordId,
            peerId: peerId,
            message: 'Published twice since without the record.',
          );
          var result = SyncPassResult(
            SyncPassStatus.completed,
            reports: [
              refused('7c02LmQx9aZ0', 'dance-3'),
              refused('7c02LmQx9aZ0', 'dance-4'),
              refused('Hk3pWq0aZZb1', 'dance-3'),
            ],
          );
          await pumpPassing(tester, () => result);
          await syncNow(tester);

          expect(
            find.byKey(const ValueKey('sync-notice-unreflectedPublication')),
            findsNothing,
            reason: 'one notice per device, never one for all of them',
          );
          const first = ValueKey('sync-notice-unreflectedPublication-7c02Lm');
          expect(find.byKey(first), findsOneWidget);
          expect(
            find.byKey(
              const ValueKey('sync-notice-unreflectedPublication-Hk3pWq'),
            ),
            findsOneWidget,
          );
          expect(
            find.text(
              "Device 7c02Lm is syncing but isn't taking 2 changes from this "
              "device. They're safe here. That device may need an app update, or this device's "
              "date and time may be wrong.",
            ),
            findsOneWidget,
          );
          expect(
            find.byKey(
              const ValueKey(
                'sync-notice-unreflectedPublication-7c02Lm-needs-you',
              ),
            ),
            findsOneWidget,
            reason: 'needs-you is a text label, not only a colour',
          );
          expect(
            find.descendant(
              of: find.byKey(first),
              matching: find.byIcon(Icons.warning_amber_outlined),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: find.byKey(first),
              matching: find.byKey(
                const ValueKey(
                  'sync-notice-unreflectedPublication-7c02Lm-peers',
                ),
              ),
            ),
            findsNothing,
            reason: 'the text already names the one device',
          );
        });

        testWidgets('a device holding back new data gets a notice of its own, '
            'as information, with the way to the device list (#709)', (
          tester,
        ) async {
          var result = const SyncPassResult(
            SyncPassStatus.completed,
            reports: [
              SyncReport(
                code: SyncReportCode.withheldAwaitingDevices,
                peerId: '7c02LmQx9aZ0',
                message:
                    'Holding back test.v1 until device 7c02LmQx9aZ0 '
                    'advertises it.',
              ),
            ],
          );
          await pumpPassing(tester, () => result);
          await syncNow(tester);

          const notice = ValueKey('sync-notice-awaitingDeviceUpdate-7c02Lm');
          expect(find.byKey(notice), findsOneWidget);
          expect(
            find.byKey(
              const ValueKey(
                'sync-notice-awaitingDeviceUpdate-7c02Lm-needs-you',
              ),
            ),
            findsNothing,
            reason: 'nothing is lost: information, not needs-you',
          );
          const action = ValueKey(
            'sync-notice-awaitingDeviceUpdate-7c02Lm-action',
          );
          await tester.ensureVisible(find.byKey(action));
          await tester.tap(find.byKey(action));
          await tester.pumpAndSettle();
          expect(find.byType(SyncDevicesScreen), findsOneWidget);
        });

        testWidgets('two conditions in one pass each get their own notice', (
          tester,
        ) async {
          var result = const SyncPassResult(
            SyncPassStatus.completed,
            reports: [
              tie,
              SyncReport(
                code: SyncReportCode.clockSuspect,
                message: 'Every peer timestamp exceeded the clock window.',
              ),
            ],
          );
          await pumpPassing(tester, () => result);
          await syncNow(tester);

          expect(find.byKey(divergence), findsOneWidget);
          expect(
            find.byKey(const ValueKey('sync-notice-clock')),
            findsOneWidget,
          );
        });

        // "Edit one of them" is only actionable if the user can tell which
        // ones: the notice names them as this device stores them, and says so
        // when this device has no such record rather than dropping it.
        testWidgets('a notice names the records it is about', (tester) async {
          late SyncPassResult result;
          final pumped = await pumpPassing(tester, () => result);
          final tagId = await pumped.repos.tags.upsert(
            Tag(id: 'tag-1', name: 'Contra corners'),
          );
          result = SyncPassResult(
            SyncPassStatus.completed,
            reports: [
              SyncReport(
                code: SyncReportCode.equalUpdatedAt,
                kind: SyncRecordKind.tag,
                recordId: tagId,
                message: 'tie',
              ),
              const SyncReport(
                code: SyncReportCode.equalUpdatedAt,
                kind: SyncRecordKind.dance,
                recordId: 'not-on-this-device',
                message: 'tie',
              ),
            ],
          );
          await syncNow(tester);

          expect(
            tester
                .widget<Text>(
                  find.byKey(const ValueKey('sync-notice-divergence-records')),
                )
                .data,
            'Affects: Tag "Contra corners", Dance not on this device',
          );
        });

        testWidgets('a notice counts the records it does not name', (
          tester,
        ) async {
          final result = SyncPassResult(
            SyncPassStatus.completed,
            reports: [
              for (var i = 0; i < kSyncNoticeNamedLimit + 2; i++)
                SyncReport(
                  code: SyncReportCode.malformedRecord,
                  kind: SyncRecordKind.setting,
                  recordId: 'setting-$i',
                  peerId: i.isEven ? 'peer-a' : 'peer-b',
                  message: 'skipped',
                ),
            ],
          );
          await pumpPassing(tester, () => result);
          await syncNow(tester);

          final records = tester
              .widget<Text>(
                find.byKey(const ValueKey('sync-notice-skippedRecord-records')),
              )
              .data!;
          expect(records, endsWith('and 2 more'));
          expect(find.text('From 2 other devices.'), findsOneWidget);
        });

        // "Last sync failed." alone leaves the user nothing to act on or
        // report; the cause, its advice and the step and status to quote do.
        testWidgets('a failure the user must act on explains its cause and '
            'what to quote, as a warning', (tester) async {
          const result = SyncPassResult(
            SyncPassStatus.failed,
            failure: SyncFailure(
              SyncFailureCause.rejected,
              step: SyncFailureStep.upload,
              statusCode: 422,
            ),
          );
          await pumpPassing(tester, () => result);
          await syncNow(tester);

          expect(find.text('Last sync failed.'), findsOneWidget);
          expect(
            find.byKey(const ValueKey('sync-status-needs-you')),
            findsOneWidget,
          );
          expect(
            find.text(
              'The sync server refused what this device sent. This version of '
              'the app is newer than the sync server. Your changes are saved '
              'here and will sync once the server is updated.',
            ),
            findsOneWidget,
          );
          expect(
            find.text(
              "Details: Stopped while uploading this device's changes. "
              'Server status code: 422.',
            ),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('sync-status-copy-details')),
            findsOneWidget,
          );
        });

        testWidgets('a refusal from a server the user runs asks them to update '
            'it', (tester) async {
          const result = SyncPassResult(
            SyncPassStatus.failed,
            failure: SyncFailure(SyncFailureCause.rejected, statusCode: 400),
          );
          await pumpPassing(
            tester,
            () => result,
            endpoint: 'https://sync.example.test/',
          );
          await syncNow(tester);

          expect(
            find.textContaining(
              'Update your sync server to match this version of the app.',
            ),
            findsOneWidget,
          );
          expect(
            find.textContaining('newer than the sync server'),
            findsNothing,
          );
        });

        // A dropped connection used to look exactly like a refused one: the
        // error icon and colour, a reason and advice. It clears by itself and
        // is retried by itself, so it reads as a calm status instead.
        testWidgets('a failure that clears by itself is a calm status, with '
            'its details kept and nothing to copy', (tester) async {
          const result = SyncPassResult(
            SyncPassStatus.failed,
            failure: SyncFailure(
              SyncFailureCause.serverError,
              step: SyncFailureStep.publish,
              statusCode: 503,
            ),
          );
          final pumped = await pumpPassing(tester, () => result);
          await syncNow(tester);

          expect(
            find.text('Waiting to sync. Your changes are saved here.'),
            findsOneWidget,
          );
          expect(find.text('Last sync failed.'), findsNothing);
          expect(
            find.byKey(const ValueKey('sync-status-calm')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('sync-status-failure-explanation')),
            findsNothing,
          );
          expect(
            find.text(
              "Details: Stopped while publishing this device's changes. "
              'Server status code: 503.',
            ),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('sync-status-copy-details')),
            findsNothing,
          );
          final icon = tester.widget<Icon>(
            find.byKey(const ValueKey('sync-status-calm')),
          );
          expect(icon.color, isNull, reason: 'no error colour');
          // The failure armed the automatic retry. Turning sync off cancels
          // it, so no timer outlives the test.
          await pumped.controller.setEnabled(false);
        });

        // A large first download meets the server's rate limit part-way
        // (spec §6.3 step 5). It used to report every record not yet fetched
        // as skipped, which read as a version mismatch between devices; now
        // the pass stops as a temporary failure and says nothing was skipped.
        testWidgets('a download stopped by the rate limit is the calm line, '
            'with no skipped-records notice', (tester) async {
          const result = SyncPassResult(
            SyncPassStatus.failed,
            failure: SyncFailure(
              SyncFailureCause.rateLimited,
              step: SyncFailureStep.download,
              statusCode: 429,
              retryAfter: Duration(seconds: 60),
              progressed: true,
            ),
          );
          final pumped = await pumpPassing(tester, () => result);
          await syncNow(tester);

          expect(
            find.text('Waiting to sync. Your changes are saved here.'),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('sync-status-calm')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('sync-status-needs-you')),
            findsNothing,
          );
          expect(
            find.textContaining("couldn't be used and were skipped"),
            findsNothing,
          );
          expect(
            find.text(
              'Details: Stopped while downloading from your other devices. '
              'Server status code: 429.',
            ),
            findsOneWidget,
          );
          expect(pumped.controller.notices, isEmpty);
          expect(pumped.controller.pendingRetryDelay, isNotNull);
          await pumped.controller.setEnabled(false);
        });

        testWidgets('Copy details copies the short code, and only the code', (
          tester,
        ) async {
          String? clipboardText;
          tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            (call) async {
              if (call.method == 'Clipboard.setData') {
                clipboardText = (call.arguments as Map)['text'] as String?;
              }
              return null;
            },
          );
          addTearDown(
            () => tester.binding.defaultBinaryMessenger
                .setMockMethodCallHandler(SystemChannels.platform, null),
          );
          const result = SyncPassResult(
            SyncPassStatus.failed,
            failure: SyncFailure(
              SyncFailureCause.storeFull,
              step: SyncFailureStep.upload,
              statusCode: 507,
            ),
          );
          await pumpPassing(tester, () => result);
          await syncNow(tester);

          await tester.tap(
            find.byKey(const ValueKey('sync-status-copy-details')),
          );
          await tester.pumpAndSettle();

          expect(clipboardText, 'SYNC-STORE-FULL upload 507');
          expect(
            find.byKey(const ValueKey('sync-details-copied')),
            findsOneWidget,
          );
        });

        testWidgets('a nearly full store warns, and offers to stop syncing '
            'imported dances only while that is off', (tester) async {
          const result = SyncPassResult(
            SyncPassStatus.completed,
            quota: SyncStoreQuota(
              blobs: 81,
              bytes: 0,
              maxBlobs: 100,
              maxBytes: 100,
            ),
          );
          final pumped = await pumpPassing(tester, () => result);
          expect(
            find.byKey(const ValueKey('sync-quota-warning')),
            findsNothing,
          );
          await syncNow(tester);

          expect(find.text('Your sync store is almost full.'), findsOneWidget);
          expect(
            find.byKey(const ValueKey('sync-quota-copy-details')),
            findsOneWidget,
          );
          final action = find.byKey(
            const ValueKey('sync-quota-exclude-imports'),
          );
          expect(action, findsOneWidget);
          expect(pumped.controller.excludeImports, isFalse);

          await tester.ensureVisible(action);
          await tester.tap(action);
          await tester.pumpAndSettle();

          expect(pumped.controller.excludeImports, isTrue);
          expect(
            find.byKey(const ValueKey('sync-quota-exclude-imports')),
            findsNothing,
          );
          expect(find.text('Your sync store is almost full.'), findsOneWidget);
        });

        testWidgets('a store below the threshold shows no warning', (
          tester,
        ) async {
          const result = SyncPassResult(
            SyncPassStatus.completed,
            quota: SyncStoreQuota(
              blobs: 79,
              bytes: 79,
              maxBlobs: 100,
              maxBytes: 100,
            ),
          );
          await pumpPassing(tester, () => result);
          await syncNow(tester);

          expect(
            find.byKey(const ValueKey('sync-quota-warning')),
            findsNothing,
          );
        });

        testWidgets('a newer-version notice that a peer\'s unreadable list also '
            'raised gives no count, which would understate it', (tester) async {
          const result = SyncPassResult(
            SyncPassStatus.completed,
            reports: [
              SyncReport(
                code: SyncReportCode.newerWireVersion,
                kind: SyncRecordKind.dance,
                recordId: 'd1',
                peerId: 'peer-a',
                message: 'Blob uses a newer wire version.',
              ),
              SyncReport(
                code: SyncReportCode.newerWireVersion,
                peerId: 'peer-b',
                message: 'Peer manifest uses a newer wire version.',
              ),
            ],
          );
          await pumpPassing(tester, () => result);
          await syncNow(tester);

          expect(
            find.text(
              'Another device is using a newer version of the app. Update the '
              'app on this device to receive its changes.'
              ' Editing something here that it changed, before you update, may '
              'discard its changes.',
            ),
            findsOneWidget,
          );
          expect(find.textContaining('receive 1 dance'), findsNothing);
        });

        testWidgets('a peer on a newer app version is a needs-you notice that '
            'counts what is waiting and can be copied', (tester) async {
          final result = SyncPassResult(
            SyncPassStatus.completed,
            reports: [
              for (final id in ['d1', 'd2', 'd3'])
                SyncReport(
                  code: SyncReportCode.newerWireVersion,
                  kind: SyncRecordKind.dance,
                  recordId: id,
                  peerId: 'peer-a',
                  message: 'Blob uses a newer wire version.',
                ),
            ],
          );
          await pumpPassing(tester, () => result);
          await syncNow(tester);

          expect(
            find.text(
              'Another device is using a newer version of the app. Update the '
              'app on this device to receive 3 dances.'
              ' Editing them here before you update may discard the other '
              "device's changes to them.",
            ),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('sync-notice-newerVersion-needs-you')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('sync-notice-newerVersion-copy-details')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('sync-notice-skippedRecord')),
            findsNothing,
            reason: 'not the generic "check your other devices" notice',
          );
        });

        testWidgets('records refused for a field this build does not know '
            'are counted by kind in the newer-version notice, apart from '
            'records skipped for other reasons', (tester) async {
          // The case that prompted it: a newer build added fields to programs,
          // and the one notice this device showed listed every skipped
          // record, dances included, under "check your other devices".
          final result = SyncPassResult(
            SyncPassStatus.completed,
            reports: [
              for (final id in ['p1', 'p2'])
                SyncReport(
                  code: SyncReportCode.newerRecordFields,
                  kind: SyncRecordKind.program,
                  recordId: id,
                  peerId: 'peer-a',
                  message: 'Blob carries a field this build does not know.',
                ),
              const SyncReport(
                code: SyncReportCode.newerRecordFields,
                kind: SyncRecordKind.setting,
                recordId: 'a_new_setting',
                peerId: 'peer-a',
                message: 'Blob carries a field this build does not know.',
              ),
              const SyncReport(
                code: SyncReportCode.unresolvedReference,
                kind: SyncRecordKind.dance,
                recordId: 'd1',
                peerId: 'peer-a',
                message: 'Reference could not be resolved.',
              ),
            ],
          );
          await pumpPassing(tester, () => result);
          await syncNow(tester);

          expect(
            find.text(
              'Another device is using a newer version of the app. Update the '
              'app on this device to receive 2 programs, 1 setting.'
              ' Editing them here before you update may discard the other '
              "device's changes to them.",
            ),
            findsOneWidget,
          );
          final newerRecords = tester.widget<Text>(
            find.byKey(const ValueKey('sync-notice-newerVersion-records')),
          );
          expect(newerRecords.data, isNot(contains('Dance')));
          final skippedRecords = tester.widget<Text>(
            find.byKey(const ValueKey('sync-notice-skippedRecord-records')),
          );
          expect(skippedRecords.data, contains('Dance'));
          expect(skippedRecords.data, isNot(contains('Program')));
        });

        testWidgets('records carrying details kept for a newer version are '
            'information, not a warning', (tester) async {
          final result = SyncPassResult(
            SyncPassStatus.completed,
            reports: [
              for (final id in ['p1', 'p2'])
                SyncReport(
                  code: SyncReportCode.keptNewerFields,
                  kind: SyncRecordKind.program,
                  recordId: id,
                  message: 'Carries fields kept for a newer version.',
                ),
            ],
          );
          await pumpPassing(tester, () => result);
          await syncNow(tester);

          expect(
            find.text(
              'Kept for a newer version of the app: 2 programs. These still '
              "sync, with details this version can't show. Update the app on "
              'this device to see them.',
            ),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('sync-notice-keptNewerFields-needs-you')),
            findsNothing,
          );
          expect(
            find.byKey(const ValueKey('sync-notice-newerVersion')),
            findsNothing,
            reason: 'kept records are not waiting for anything',
          );
        });

        testWidgets('a notice needs no gesture to clear and gates no later '
            'pass (spec line 46)', (tester) async {
          var result = const SyncPassResult(
            SyncPassStatus.completed,
            reports: [tie],
          );
          final pumped = await pumpPassing(tester, () => result);
          await syncNow(tester);

          final notice = find.byKey(divergence);
          expect(
            find.descendant(of: notice, matching: find.byType(InkWell)),
            findsNothing,
            reason: 'a report is not a prompt',
          );
          expect(
            find.descendant(of: notice, matching: find.byType(IconButton)),
            findsNothing,
            reason: 'there is nothing to clear',
          );

          result = const SyncPassResult(SyncPassStatus.completed);
          await syncNow(tester);

          expect(pumped.passes.length, 2, reason: 'reporting gates no pass');
          expect(find.byKey(divergence), findsNothing);
        });
      });

      // Declining a replacement pauses the coordinator; every automatic
      // trigger then answers `paused` without running a pass. With no arm for
      // it the status surface fell back to "Last synced <old date>", which is
      // the one thing that is certainly not true (#1349 finding 2).
      group('paused after a declined replacement (spec §6.3 step 1)', () {
        testWidgets('an automatic trigger after declining still says sync is '
            'paused, not that it last synced', (tester) async {
          final harness = await _pumpSettings(tester);
          await harness.repos.settings.set('sync_id', 'correct horse battery');
          final controller = SyncScope.of(
            tester.element(find.byType(SettingsScreen)),
          );
          await controller.setEnabled(true);
          await controller.load();
          var result = const SyncPassResult(SyncPassStatus.completed);
          _syncCoordinator = SyncCoordinator(
            syncId: 'configured',
            deviceId: 'device',
            store: CompendiumSyncCoordinatorStore(harness.repos),
            transport: NoopSyncCoordinatorTransport(),
            passOperation: ({initialStore}) async => result,
          );
          addTearDown(_syncCoordinator!.dispose);
          // As `main.dart` does when it builds a coordinator: without it the
          // controller never learns a replacement is pending and the real
          // dialog never opens.
          controller.attachCoordinator(_syncCoordinator);
          await openDeviceSync(tester);

          // One success first, so the stale line the bug fell back to is
          // actually available to fall back to.
          await tester.tap(find.byKey(const ValueKey('sync-now')));
          await tester.pumpAndSettle();
          expect(find.textContaining('Last synced'), findsOneWidget);

          result = const SyncPassResult(SyncPassStatus.replacementRequired);
          await tester.tap(find.byKey(const ValueKey('sync-now')));
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey('sync-replacement-cancel')),
          );
          await tester.pumpAndSettle();

          // An automatic trigger: the coordinator answers `paused` without
          // running a pass, and that answer is what overwrote the decline's
          // own explanation.
          await controller.onAppStart();
          await tester.pumpAndSettle();

          // Asserted on the headline itself, not merely somewhere on screen:
          // the defect was the headline reverting to "Last synced <old date>"
          // while the store it names is gone.
          final status = tester.widget<ListTile>(
            find.byKey(const ValueKey('sync-status')),
          );
          expect(
            (status.title! as Text).data,
            contains('Sync is paused'),
            reason: 'the headline must not fall back to "Last synced <date>"',
          );
          // The earlier success is still named, separately, as it is for
          // every other non-success status.
          expect(
            find.byKey(const ValueKey('sync-status-last-success')),
            findsOneWidget,
          );
        });

        testWidgets('a manual sync decides again and clears the paused line', (
          tester,
        ) async {
          final harness = await _pumpSettings(tester);
          await harness.repos.settings.set('sync_id', 'correct horse battery');
          final controller = SyncScope.of(
            tester.element(find.byType(SettingsScreen)),
          );
          await controller.setEnabled(true);
          await controller.load();
          var result = const SyncPassResult(SyncPassStatus.replacementRequired);
          _syncCoordinator = SyncCoordinator(
            syncId: 'configured',
            deviceId: 'device',
            store: CompendiumSyncCoordinatorStore(harness.repos),
            transport: NoopSyncCoordinatorTransport(),
            passOperation: ({initialStore}) async => result,
          );
          addTearDown(_syncCoordinator!.dispose);
          controller.attachCoordinator(_syncCoordinator);
          await openDeviceSync(tester);

          await tester.tap(find.byKey(const ValueKey('sync-now')));
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey('sync-replacement-cancel')),
          );
          await tester.pumpAndSettle();
          await controller.onAppStart();
          await tester.pumpAndSettle();
          expect(find.textContaining('Sync is paused'), findsOneWidget);

          result = const SyncPassResult(SyncPassStatus.completed);
          await tester.tap(find.byKey(const ValueKey('sync-now')));
          await tester.pumpAndSettle();

          expect(find.textContaining('Sync is paused'), findsNothing);
          expect(find.textContaining('Last synced'), findsOneWidget);
        });
      });

      group('the sync phrase on the status surface', () {
        const phrase = 'alpha-bravo-charlie-delta';
        const mask =
            '••••-••••'
            '-••••-••••';

        Future<SyncController> pumpPaired(
          WidgetTester tester, {
          String syncId = phrase,
        }) async {
          final harness = await _pumpSettings(tester);
          await harness.repos.settings.set('sync_id', syncId);
          final controller = SyncScope.of(
            tester.element(find.byType(SettingsScreen)),
          );
          await controller.setEnabled(true);
          await controller.load();
          await openDeviceSync(tester);
          return controller;
        }

        testWidgets('is the first row under Status, masked until asked for', (
          tester,
        ) async {
          await pumpPaired(tester);

          final row = find.byKey(const ValueKey('sync-id'));
          expect(row, findsOneWidget);
          expect(
            tester.getTopLeft(row).dy,
            lessThan(
              tester.getTopLeft(find.byKey(const ValueKey('sync-status'))).dy,
            ),
            reason: 'it opens the Status section',
          );
          expect(
            tester
                .widget<Text>(find.byKey(const ValueKey('sync-id-value')))
                .data,
            mask,
          );
          expect(find.text(phrase), findsNothing);
          expect(find.byKey(const ValueKey('sync-id-caution')), findsOneWidget);
          // The same §8 capability the pairing flow discloses. This tile shows
          // the phrase itself, so it must not describe it as less than it
          // is — and the user guide's account of this tile names all three.
          final caution = tester
              .widget<Text>(find.byKey(const ValueKey('sync-id-caution')))
              .data!;
          expect(caution, contains('read everything you sync'));
          expect(caution, contains('delete any of it on every connected'));
          expect(caution, contains('delete the whole store from the server'));
        });

        testWidgets('Show reveals it and hides it again', (tester) async {
          await pumpPaired(tester);

          await tester.tap(find.byKey(const ValueKey('sync-id-reveal')));
          await tester.pumpAndSettle();
          expect(
            tester
                .widget<Text>(find.byKey(const ValueKey('sync-id-value')))
                .data,
            phrase,
          );

          await tester.tap(find.byKey(const ValueKey('sync-id-reveal')));
          await tester.pumpAndSettle();
          expect(
            tester
                .widget<Text>(find.byKey(const ValueKey('sync-id-value')))
                .data,
            mask,
          );
        });

        testWidgets('copies the phrase without putting it on screen', (
          tester,
        ) async {
          String? clipboardText;
          tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            (call) async {
              if (call.method == 'Clipboard.setData') {
                clipboardText = (call.arguments as Map)['text'] as String?;
              }
              return null;
            },
          );
          addTearDown(
            () => tester.binding.defaultBinaryMessenger
                .setMockMethodCallHandler(SystemChannels.platform, null),
          );
          await pumpPaired(tester);

          await tester.tap(find.byKey(const ValueKey('sync-id-copy')));
          await tester.pumpAndSettle();

          expect(clipboardText, phrase);
          expect(
            tester
                .widget<Text>(find.byKey(const ValueKey('sync-id-value')))
                .data,
            mask,
            reason: 'copying is the whole point; revealing is not required',
          );
          expect(find.byKey(const ValueKey('sync-id-copied')), findsOneWidget);
        });

        testWidgets('a revealed phrase is re-masked when the phrase changes '
            'underneath it', (tester) async {
          final controller = await pumpPaired(tester);
          await tester.tap(find.byKey(const ValueKey('sync-id-reveal')));
          await tester.pumpAndSettle();
          expect(find.text(phrase), findsOneWidget);

          // Detaching and attaching to a different store must not leave the
          // new store's phrase on screen because the old one was revealed.
          await controller.detach();
          await tester.pumpAndSettle();
          await controller.completePairing(
            'echo-foxtrot-golf-hotel',
            Uri.parse(kDefaultSyncEndpoint),
          );
          await tester.pumpAndSettle();

          expect(
            tester
                .widget<Text>(find.byKey(const ValueKey('sync-id-value')))
                .data,
            mask,
          );
          expect(find.text('echo-foxtrot-golf-hotel'), findsNothing);
        });

        testWidgets('lays out on a phone-width screen', (tester) async {
          // Two trailing buttons beside a label that is far longer in every
          // other locale is exactly the shape that overflows on a narrow
          // screen, and Experimental is a pane a caller opens on a phone.
          final harness = await _pumpSettings(
            tester,
            surfaceSize: const Size(360, 1400),
          );
          await harness.repos.settings.set('sync_id', phrase);
          final controller = SyncScope.of(
            tester.element(find.byType(SettingsScreen)),
          );
          await controller.setEnabled(true);
          await controller.load();
          await openDeviceSync(tester);

          expect(find.byKey(const ValueKey('sync-id')), findsOneWidget);
          expect(tester.takeException(), isNull);
        });

        testWidgets('is absent until a store is connected', (tester) async {
          await _pumpSettings(tester);
          await openDeviceSync(tester);
          await tester.tap(find.byKey(const ValueKey('sync-enabled-toggle')));
          await tester.pumpAndSettle();

          expect(find.byKey(const ValueKey('sync-id')), findsNothing);
        });
      });

      group('disconnect (spec glossary: detach)', () {
        late List<String> requests;

        // The peer published after this device did: only a manifest written
        // strictly after this device's own counts as carrying its entries.
        SyncManifest manifest(String deviceId) => SyncManifest(
          deviceId: deviceId,
          epoch: 'epoch-1',
          writtenAt: deviceId == 'this_device'
              ? DateTime.utc(2026, 9, 20)
              : DateTime.utc(2026, 9, 21),
          records: {
            SyncRecordKind.setting: {'a': List.filled(64, '1').join()},
          },
        );

        setUp(() {
          requests = [];
          _syncNetwork.kind = SyncNetworkKind.unmetered;
          // Detach's clean-up talks to the store being left. Both devices
          // carry the same entry, so it is safe to remove this one's.
          _deviceAdminFactory = (syncId, endpoint, {requestTimeout}) =>
              SyncDeviceAdmin(
                getStore: ({required previouslyUsed}) async {
                  requests.add('GET store');
                  return SyncStoreResult(
                    response: SyncHttpResponse(
                      statusCode: 200,
                      kind: SyncResponseKind.success,
                      headers: const {},
                      body: utf8.encode(
                        jsonEncode({
                          'epoch': 'epoch-1',
                          'devices': ['this_device', 'peer_a'],
                        }),
                      ),
                    ),
                  );
                },
                getManifest: (deviceId) async {
                  requests.add('GET $deviceId');
                  return SyncHttpResponse(
                    statusCode: 200,
                    kind: SyncResponseKind.success,
                    headers: const {},
                    body: encodeSyncManifestUtf8(manifest(deviceId)),
                  );
                },
                deleteManifest: (deviceId) async {
                  requests.add('DELETE $deviceId');
                  return const SyncHttpResponse(
                    statusCode: 204,
                    kind: SyncResponseKind.success,
                    headers: {},
                    body: [],
                  );
                },
                deleteStore: () async => throw StateError('not a wipe'),
              );
        });

        tearDown(() => _deviceAdminFactory = null);

        Future<CompendiumRepositories> pumpPaired(WidgetTester tester) async {
          final harness = await _pumpSettings(tester);
          await harness.repos.settings.set(
            'sync_id',
            'alpha-bravo-charlie-delta',
          );
          await harness.repos.settings.set(
            'sync_endpoint',
            'https://sync.example.test/',
          );
          await harness.repos.settings.set('sync_device_id', 'this_device');
          final controller = SyncScope.of(
            tester.element(find.byType(SettingsScreen)),
          );
          await controller.setEnabled(true);
          await controller.load();
          await openDeviceSync(tester);
          return harness.repos;
        }

        testWidgets('is offered only while paired', (tester) async {
          await _pumpSettings(tester);
          await openDeviceSync(tester);
          await tester.tap(find.byKey(const ValueKey('sync-enabled-toggle')));
          await tester.pumpAndSettle();
          expect(find.byKey(const ValueKey('sync-disconnect')), findsNothing);
        });

        testWidgets('cancelling changes nothing', (tester) async {
          final repos = await pumpPaired(tester);
          await tester.tap(find.byKey(const ValueKey('sync-disconnect')));
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('sync-disconnect-dialog')),
            findsOneWidget,
          );
          await tester.tap(
            find.byKey(const ValueKey('sync-disconnect-cancel')),
          );
          await tester.pumpAndSettle();

          expect(find.byKey(const ValueKey('sync-disconnect')), findsOneWidget);
          expect(
            await repos.settings.get('sync_id'),
            'alpha-bravo-charlie-delta',
          );
        });

        testWidgets('confirming forgets the phrase, offers Connect again, and '
            'leaves sync turned on', (tester) async {
          final repos = await pumpPaired(tester);
          await tester.tap(find.byKey(const ValueKey('sync-disconnect')));
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey('sync-disconnect-confirm')),
          );
          await tester.pumpAndSettle();

          expect(await repos.settings.contains('sync_id'), isFalse);
          expect(find.byKey(const ValueKey('sync-disconnect')), findsNothing);
          expect(
            // In the row that keeps room for its text at large text sizes.
            find.ancestor(
              of: find.byKey(const ValueKey('sync-connect')),
              matching: find.byType(TextActionTile),
            ),
            findsOneWidget,
          );
          expect(await repos.settings.get('sync_enabled'), isTrue);
          expect(find.text('Not connected to a store yet.'), findsOneWidget);
        });

        testWidgets('the dialog says when this device is removed from the '
            'store, and confirming removes it once the others have '
            'everything', (tester) async {
          await pumpPaired(tester);
          await tester.tap(find.byKey(const ValueKey('sync-disconnect')));
          await tester.pumpAndSettle();
          expect(
            find.textContaining(
              'Disconnecting removes this device from the sync store if your '
              'other devices already have everything from it. If they '
              "don't, it stays listed under Other devices until you remove "
              'it there.',
            ),
            findsOneWidget,
          );
          expect(requests, isEmpty, reason: 'nothing is sent before confirm');

          await tester.tap(
            find.byKey(const ValueKey('sync-disconnect-confirm')),
          );
          await tester.pumpAndSettle();

          expect(requests, [
            'GET store',
            'GET this_device',
            'GET peer_a',
            'DELETE this_device',
          ]);
        });
      });

      group('Developer options (reset database)', () {
        late List<String> events;
        late SyncResponseKind removeKind;
        late bool pairedAtReset;
        late bool sawSyncRowAtReset;
        late bool resetResult;
        late CompendiumRepositories repos;

        const resetTile = ValueKey('developer-reset-database');
        const confirmButton = ValueKey('developer-reset-confirm');
        const checkbox = ValueKey('developer-reset-understood');

        setUp(() {
          events = [];
          removeKind = SyncResponseKind.success;
          pairedAtReset = false;
          sawSyncRowAtReset = false;
          resetResult = true;
          _syncNetwork.kind = SyncNetworkKind.unmetered;
          _syncCoordinator = null;
          _pairingProbeFactory = null;
          _deviceAdminFactory = (syncId, endpoint, {requestTimeout}) =>
              SyncDeviceAdmin(
                getStore: ({required previouslyUsed}) async =>
                    throw StateError('only this device is removed'),
                getManifest: (deviceId) async =>
                    throw StateError('only this device is removed'),
                deleteManifest: (deviceId) async {
                  events.add('DELETE $deviceId');
                  return SyncHttpResponse(
                    statusCode: removeKind == SyncResponseKind.success
                        ? 204
                        : 500,
                    kind: removeKind,
                    headers: const {},
                    body: const [],
                  );
                },
                deleteStore: () async => throw StateError('not a wipe'),
              );
        });

        tearDown(() => _deviceAdminFactory = null);

        Future<void> pump(WidgetTester tester, {bool paired = false}) async {
          final harness = await _pumpSettings(
            tester,
            resetToCleanInstall: () async {
              events.add('reset');
              final controller = SyncScope.of(
                tester.element(find.byType(SettingsScreen)),
              );
              pairedAtReset = controller.paired;
              sawSyncRowAtReset = await repos.settings.contains('sync_id');
              return resetResult;
            },
          );
          repos = harness.repos;
          if (paired) {
            await repos.settings.set('sync_id', 'alpha-bravo-charlie-delta');
            await repos.settings.set(
              'sync_endpoint',
              'https://sync.example.test/',
            );
            await repos.settings.set('sync_device_id', 'this_device');
            final controller = SyncScope.of(
              tester.element(find.byType(SettingsScreen)),
            );
            await controller.setEnabled(true);
            await controller.load();
          }
          await tester.tap(
            find.byKey(const ValueKey('settings-nav-experimental')),
          );
          await tester.pumpAndSettle();
        }

        Future<void> openDialog(WidgetTester tester) async {
          await tester.ensureVisible(
            find.byKey(const ValueKey('developer-options-section')),
          );
          await tester.tap(
            find.byKey(const ValueKey('developer-options-section')),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(resetTile));
          await tester.pumpAndSettle();
        }

        testWidgets('is a collapsed section, closed until opened', (
          tester,
        ) async {
          await pump(tester);

          expect(find.text('Developer options'), findsOneWidget);
          expect(find.byKey(resetTile), findsNothing);

          await tester.ensureVisible(
            find.byKey(const ValueKey('developer-options-section')),
          );
          await tester.tap(
            find.byKey(const ValueKey('developer-options-section')),
          );
          await tester.pumpAndSettle();
          expect(find.byKey(resetTile), findsOneWidget);
        });

        testWidgets('confirm stays disabled until the checkbox is ticked, and '
            'cancelling resets nothing', (tester) async {
          await pump(tester);
          await openDialog(tester);

          FilledButton confirm() =>
              tester.widget<FilledButton>(find.byKey(confirmButton));
          expect(confirm().onPressed, isNull);

          await tester.tap(find.byKey(checkbox));
          await tester.pumpAndSettle();
          expect(confirm().onPressed, isNotNull);

          await tester.tap(find.byKey(checkbox));
          await tester.pumpAndSettle();
          expect(confirm().onPressed, isNull, reason: 'unticking re-disables');

          await tester.tap(
            find.byKey(const ValueKey('developer-reset-cancel')),
          );
          await tester.pumpAndSettle();
          expect(events, isEmpty);
          expect(
            find.byKey(const ValueKey('developer-reset-dialog')),
            findsNothing,
          );
        });

        testWidgets('not connected to a store: resets without any request', (
          tester,
        ) async {
          await pump(tester);
          await openDialog(tester);
          expect(
            find.textContaining('connected to a Device Sync store'),
            findsNothing,
            reason: 'the sync note is only for a connected device',
          );
          await tester.tap(find.byKey(checkbox));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(confirmButton));
          await tester.pumpAndSettle();

          expect(events, ['reset']);
        });

        testWidgets('connected: removes itself from the store before the '
            'wipe, while it still holds the credentials', (tester) async {
          await pump(tester, paired: true);
          await openDialog(tester);
          expect(
            find.textContaining('connected to a Device Sync store'),
            findsOneWidget,
          );
          await tester.tap(find.byKey(checkbox));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(confirmButton));
          await tester.pumpAndSettle();

          expect(events, ['DELETE this_device', 'reset']);
          expect(pairedAtReset, isFalse);
          expect(
            sawSyncRowAtReset,
            isFalse,
            reason: 'the attachment is forgotten, not left to be wiped blind',
          );
        });

        testWidgets('a reset that does not delete the database says so', (
          tester,
        ) async {
          resetResult = false;
          await pump(tester);
          await openDialog(tester);
          await tester.tap(find.byKey(checkbox));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(confirmButton));
          await tester.pumpAndSettle();

          expect(events, ['reset']);
          expect(
            find.textContaining("Couldn't reset the database"),
            findsOneWidget,
          );
        });

        testWidgets('connected but the store cannot be reached: nothing is '
            'reset and the device stays connected', (tester) async {
          removeKind = SyncResponseKind.serverError;
          await pump(tester, paired: true);
          await openDialog(tester);
          await tester.tap(find.byKey(checkbox));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(confirmButton));
          await tester.pumpAndSettle();

          expect(events, ['DELETE this_device'], reason: 'no reset');
          expect(
            find.textContaining("Couldn't remove this device"),
            findsOneWidget,
          );
          expect(
            await repos.settings.get('sync_id'),
            'alpha-bravo-charlie-delta',
          );
          expect(
            tester.widget<ListTile>(find.byKey(resetTile)).enabled,
            isTrue,
            reason: 'the user can try again',
          );
        });
      });

      group('device management (spec §3.3, glossary wipe)', () {
        late List<String> removed;
        late int wipes;
        late SyncResponseKind wipeKind;
        late SyncResponseKind listKind;
        late SyncResponseKind removeKind;

        SyncHttpResponse response(SyncResponseKind kind, {String? body}) =>
            SyncHttpResponse(
              statusCode: kind == SyncResponseKind.success ? 204 : 500,
              kind: kind,
              headers: const {},
              body: body == null ? const [] : utf8.encode(body),
            );

        setUp(() {
          removed = [];
          wipes = 0;
          wipeKind = SyncResponseKind.success;
          listKind = SyncResponseKind.success;
          removeKind = SyncResponseKind.success;
          _syncNetwork.kind = SyncNetworkKind.unmetered;
          _syncCoordinator = null;
          _pairingProbeFactory = null;
          // The server reports this device too; the surface must not.
          _deviceAdminFactory = (syncId, endpoint, {requestTimeout}) =>
              SyncDeviceAdmin(
                getStore: ({required previouslyUsed}) async => SyncStoreResult(
                  response: response(
                    listKind,
                    body: jsonEncode({
                      'epoch': 'epoch-1',
                      'devices': ['this_device', 'peer_a'],
                    }),
                  ),
                ),
                getManifest: (deviceId) async =>
                    response(SyncResponseKind.notFound),
                deleteManifest: (deviceId) async {
                  removed.add(deviceId);
                  return response(removeKind);
                },
                deleteStore: () async {
                  wipes++;
                  return response(wipeKind);
                },
              );
        });

        tearDown(() => _deviceAdminFactory = null);

        Future<CompendiumRepositories> pumpPaired(
          WidgetTester tester, {
          SyncLocalRepository Function(CompendiumRepositories)?
          syncLocalOverride,
          drift.QueryInterceptor? interceptor,
        }) async {
          final harness = await _pumpSettings(
            tester,
            syncLocalOverride: syncLocalOverride,
            interceptor: interceptor,
          );
          await harness.repos.settings.set(
            'sync_id',
            'alpha-bravo-charlie-delta',
          );
          await harness.repos.settings.set(
            'sync_endpoint',
            'https://sync.example.test/',
          );
          await harness.repos.settings.set('sync_device_id', 'this_device');
          final controller = SyncScope.of(
            tester.element(find.byType(SettingsScreen)),
          );
          await controller.setEnabled(true);
          await controller.load();
          await openDeviceSync(tester);
          return harness.repos;
        }

        testWidgets('a failed conflict check says so, and Retry checks again', (
          tester,
        ) async {
          final failer = FailOnceInterceptor('review_queue')..arm();
          await pumpPaired(tester, interceptor: failer);

          expect(
            failer.fired,
            isTrue,
            reason: 'the injected failure must fire',
          );
          expect(
            find.byKey(const ValueKey('sync-conflicts-error')),
            findsOneWidget,
          );
          expect(
            find.text("Couldn't check for conflicts. Try again."),
            findsOneWidget,
          );

          await tester.tap(find.byKey(const ValueKey('sync-conflicts-retry')));
          await tester.pumpAndSettle();

          expect(
            find.byKey(const ValueKey('sync-conflicts-error')),
            findsNothing,
            reason: 'the retry succeeded, and there are no conflicts to show',
          );
        });

        testWidgets('neither action is offered until a store is connected', (
          tester,
        ) async {
          await _pumpSettings(tester);
          await openDeviceSync(tester);
          await tester.tap(find.byKey(const ValueKey('sync-enabled-toggle')));
          await tester.pumpAndSettle();

          expect(find.byKey(const ValueKey('sync-devices')), findsNothing);
          expect(find.byKey(const ValueKey('sync-wipe')), findsNothing);
        });

        testWidgets('both are disabled while a pass is running', (
          tester,
        ) async {
          final gate = Completer<void>();
          // Released here as well as at the end of the body: an assertion
          // below throws out of the test, and a pass still waiting on this
          // gate would then hang the suite to its ten-minute timeout instead
          // of reporting which expectation failed.
          addTearDown(() {
            if (!gate.isCompleted) gate.complete();
          });
          final repos = await pumpPaired(tester);
          _syncCoordinator = SyncCoordinator(
            syncId: 'configured',
            deviceId: 'this_device',
            store: CompendiumSyncCoordinatorStore(repos),
            transport: NoopSyncCoordinatorTransport(),
            passOperation: ({initialStore}) async {
              await gate.future;
              return const SyncPassResult(SyncPassStatus.completed);
            },
          );
          addTearDown(_syncCoordinator!.dispose);

          await tester.tap(find.byKey(const ValueKey('sync-now')));
          await tester.pump();

          // Sampled while the pass is in flight, asserted once it has
          // finished. Asserting here instead would throw with the pass still
          // waiting on the gate, and the suite would reach its ten-minute
          // timeout rather than reporting which tile was wrong.
          final enabledMidPass = {
            for (final key in ['sync-devices', 'sync-wipe'])
              key: tester.widget<ListTile>(find.byKey(ValueKey(key))).enabled,
          };

          gate.complete();
          await tester.pumpAndSettle();

          for (final entry in enabledMidPass.entries) {
            expect(
              entry.value,
              isFalse,
              reason: '${entry.key} must not be tappable mid-pass',
            );
          }
        });

        testWidgets('each device is shown by a short tag, with when it last '
            'shared changes and what is waiting for it', (tester) async {
          final repos = await pumpPaired(tester);
          final writtenAt = DateTime.now().subtract(const Duration(days: 3));
          _syncCoordinator = SyncCoordinator(
            syncId: 'configured',
            deviceId: 'this_device',
            store: CompendiumSyncCoordinatorStore(repos),
            transport: NoopSyncCoordinatorTransport(),
            passOperation: ({initialStore}) async => SyncPassResult(
              SyncPassStatus.completed,
              peers: [
                SyncPeerSummary(
                  peerId: 'peer_a',
                  writtenAt: writtenAt.toUtc(),
                  waitingCount: 4,
                ),
              ],
            ),
          );
          addTearDown(_syncCoordinator!.dispose);
          await tester.tap(find.byKey(const ValueKey('sync-now')));
          await tester.pumpAndSettle();

          await tester.tap(find.byKey(const ValueKey('sync-devices')));
          await tester.pumpAndSettle();

          expect(find.text('Device peer_a'), findsOneWidget);
          expect(find.text('This device: this_d'), findsOneWidget);
          expect(
            tester
                .widget<Text>(
                  find.byKey(const ValueKey('sync-device-last-shared-peer_a')),
                )
                .data,
            'Last shared changes 3 days ago',
          );
          expect(
            find.text('4 changes from this device are waiting for it.'),
            findsOneWidget,
          );
          expect(
            find.textContaining(RegExp(r'\d:\d\d')),
            findsNothing,
            reason: 'rounded to the day: never a time of day',
          );
        });

        testWidgets('the list shows the other devices and never this one', (
          tester,
        ) async {
          await pumpPaired(tester);
          await tester.tap(find.byKey(const ValueKey('sync-devices')));
          await tester.pumpAndSettle();

          expect(
            find.byKey(const ValueKey('sync-device-peer_a')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('sync-device-this_device')),
            findsNothing,
            reason: "the caller's own id is in `devices` and must be excluded",
          );
          expect(
            find.byKey(const ValueKey('sync-devices-caution')),
            findsOneWidget,
          );
        });

        testWidgets('cancelling a removal requests nothing', (tester) async {
          await pumpPaired(tester);
          await tester.tap(find.byKey(const ValueKey('sync-devices')));
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey('sync-device-remove-peer_a')),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('sync-device-remove-dialog')),
            findsOneWidget,
          );

          await tester.tap(
            find.byKey(const ValueKey('sync-device-remove-cancel')),
          );
          await tester.pumpAndSettle();

          expect(removed, isEmpty);
          expect(
            find.byKey(const ValueKey('sync-device-peer_a')),
            findsOneWidget,
          );
        });

        testWidgets('confirming a removal deletes exactly that peer', (
          tester,
        ) async {
          await pumpPaired(tester);
          await tester.tap(find.byKey(const ValueKey('sync-devices')));
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey('sync-device-remove-peer_a')),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey('sync-device-remove-confirm')),
          );
          await tester.pumpAndSettle();

          expect(removed, ['peer_a']);
        });

        testWidgets('cancelling the wipe sends nothing and stays connected', (
          tester,
        ) async {
          final repos = await pumpPaired(tester);
          await tester.tap(find.byKey(const ValueKey('sync-wipe')));
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('sync-wipe-dialog')),
            findsOneWidget,
          );

          await tester.tap(find.byKey(const ValueKey('sync-wipe-cancel')));
          await tester.pumpAndSettle();

          expect(wipes, 0);
          expect(
            await repos.settings.get('sync_id'),
            'alpha-bravo-charlie-delta',
          );
          expect(find.byKey(const ValueKey('sync-wipe')), findsOneWidget);
        });

        testWidgets('confirming the wipe deletes the store and disconnects '
            'this device too', (tester) async {
          final repos = await pumpPaired(tester);
          await tester.tap(find.byKey(const ValueKey('sync-wipe')));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('sync-wipe-confirm')));
          await tester.pumpAndSettle();

          expect(wipes, 1);
          expect(
            await repos.settings.contains('sync_id'),
            isFalse,
            reason:
                'a device left attached would be offered the §6.3 replacement '
                'dialog for the store it just destroyed',
          );
          expect(find.byKey(const ValueKey('sync-connect')), findsOneWidget);
          expect(find.byKey(const ValueKey('sync-wipe')), findsNothing);
          expect(await repos.settings.get('sync_enabled'), isTrue);
        });

        testWidgets('a wipe the server refuses says so and stays connected', (
          tester,
        ) async {
          wipeKind = SyncResponseKind.serverError;
          final repos = await pumpPaired(tester);
          await tester.tap(find.byKey(const ValueKey('sync-wipe')));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('sync-wipe-confirm')));
          await tester.pumpAndSettle();

          expect(wipes, 1);
          expect(
            await repos.settings.get('sync_id'),
            'alpha-bravo-charlie-delta',
          );
          expect(
            find.byKey(const ValueKey('sync-wipe-failed')),
            findsOneWidget,
          );
          // The DELETE may have been processed before the response was lost,
          // so this must not tell the user nothing changed and so invite a
          // retry of something irreversible that already happened.
          expect(
            find.textContaining("couldn't confirm it was deleted"),
            findsOneWidget,
          );
          expect(find.textContaining('Nothing was changed'), findsNothing);
          // And why, so the user can tell a server fault from their own.
          expect(
            find.textContaining(
              'The sync server ran into a problem of its own.',
            ),
            findsOneWidget,
          );
        });

        testWidgets('a device list that fails to load says why, and what to '
            'quote', (tester) async {
          listKind = SyncResponseKind.serverError;
          await pumpPaired(tester);
          await tester.tap(find.byKey(const ValueKey('sync-devices')));
          await tester.pumpAndSettle();

          expect(
            tester
                .widget<Text>(find.byKey(const ValueKey('sync-devices-failed')))
                .data,
            startsWith(
              "Couldn't load the device list. The sync server ran into a "
              'problem of its own.',
            ),
          );
          expect(
            tester
                .widget<Text>(
                  find.byKey(const ValueKey('sync-devices-failed-details')),
                )
                .data,
            'Details: Server status code: 500.',
          );
        });

        testWidgets('a removal the server refuses says why', (tester) async {
          removeKind = SyncResponseKind.serverError;
          await pumpPaired(tester);
          await tester.tap(find.byKey(const ValueKey('sync-devices')));
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey('sync-device-remove-peer_a')),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey('sync-device-remove-confirm')),
          );
          await tester.pumpAndSettle();

          expect(
            find.text(
              "Couldn't remove that device. It is still connected; try "
              'again. The sync server ran into a problem of its own.',
            ),
            findsOneWidget,
          );
        });

        testWidgets('a wipe whose local clear fails says the store is gone, '
            'not that it failed', (tester) async {
          final repos = await pumpPaired(
            tester,
            syncLocalOverride: (repos) => _FailingSyncLocal(repos.db),
          );
          await tester.tap(find.byKey(const ValueKey('sync-wipe')));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('sync-wipe-confirm')));
          await tester.pumpAndSettle();

          expect(wipes, 1, reason: 'the store really was deleted');
          expect(
            find.byKey(const ValueKey('sync-wipe-detach-failed')),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: find.byType(AlertDialog),
              matching: find.text('Store deleted, this device still connected'),
            ),
            findsOneWidget,
            reason: 'a dialog, not a snackbar that disappears',
          );
          expect(
            find.byKey(const ValueKey('sync-wipe-failed')),
            findsNothing,
            reason:
                'reporting a plain failure would invite a retry of a deletion '
                'that cannot be undone and has already happened',
          );
          expect(
            find.textContaining('The store was deleted from the server'),
            findsOneWidget,
          );
          // Still attached, and the surface must not pretend otherwise.
          expect(
            await repos.settings.get('sync_id'),
            'alpha-bravo-charlie-delta',
          );
        });

        testWidgets('the removal dialog does not claim the device stops '
            'syncing', (tester) async {
          await pumpPaired(tester);
          await tester.tap(find.byKey(const ValueKey('sync-devices')));
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey('sync-device-remove-peer_a')),
          );
          await tester.pumpAndSettle();

          // Deleting a manifest frees the device slot; it does not disconnect
          // the device, which republishes on its next pass (the coordinator
          // puts its manifest at the end of every one).
          expect(
            find.textContaining(
              'publish its list again the next time it syncs',
            ),
            findsOneWidget,
          );
          expect(
            find.textContaining('it stops syncing'),
            findsNothing,
            reason: 'removal does not stop the removed device syncing',
          );
        });
      });

      testWidgets(
        'a crashing sync pass is reported as failed, not an unhandled error',
        (tester) async {
          final harness = await _pumpSettings(tester);
          await harness.repos.settings.set('sync_id', 'correct horse battery');
          final controller = SyncScope.of(
            tester.element(find.byType(SettingsScreen)),
          );
          await controller.setEnabled(true);
          await controller.load();
          _syncCoordinator = SyncCoordinator(
            syncId: 'configured',
            deviceId: 'device',
            store: CompendiumSyncCoordinatorStore(harness.repos),
            transport: NoopSyncCoordinatorTransport(),
            passOperation: ({initialStore}) async =>
                throw StateError('sync isolate crashed'),
          );
          addTearDown(_syncCoordinator!.dispose);
          await openDeviceSync(tester);

          await tester.tap(find.byKey(const ValueKey('sync-now')));
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.text('Last sync failed.'), findsOneWidget);
        },
      );
    });

    group('SyncPairingScreen (ADR-004/W13 PR2)', () {
      Future<void> openDeviceSync(WidgetTester tester) =>
          _openDeviceSync(tester);

      Future<void> enableAndOpenPairing(
        WidgetTester tester, {
        BackupSaver? backupSaver,
      }) async {
        await _pumpSettings(tester, backupSaver: backupSaver);
        await openDeviceSync(tester);
        await tester.tap(find.byKey(const ValueKey('sync-enabled-toggle')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('sync-connect')));
        await tester.pumpAndSettle();
      }

      setUp(() {
        _syncNetwork.kind = SyncNetworkKind.unmetered;
        _syncCoordinator = null;
        _pairingProbeFactory = null;
      });

      testWidgets('the connect button opens the create-or-connect choice, '
          'never inferring either (spec §6.14 item 5)', (tester) async {
        await enableAndOpenPairing(tester);

        expect(
          find.byKey(const ValueKey('sync-pairing-create')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('sync-pairing-connect')),
          findsOneWidget,
        );
      });

      testWidgets(
        'the completion dialog reports the real fresh-attach duplicate '
        'count once the first pass has actually run',
        (tester) async {
          _pairingProbeFactory = (syncId, endpoint) => SyncPairingProbe(
            getStore: ({required previouslyUsed}) async =>
                throw UnimplementedError(),
            createStore: () async => const SyncHttpResponse(
              statusCode: 201,
              kind: SyncResponseKind.created,
              headers: {},
              body: [],
            ),
          );
          final harness = await _pumpSettings(tester);
          await harness.repos.ensureMigrated();
          _syncCoordinator = SyncCoordinator(
            syncId: 'configured',
            deviceId: 'device',
            store: CompendiumSyncCoordinatorStore(harness.repos),
            transport: NoopSyncCoordinatorTransport(),
            passOperation: ({initialStore}) async => const SyncPassResult(
              SyncPassStatus.completed,
              duplicateCount: 2,
            ),
          );
          addTearDown(_syncCoordinator!.dispose);
          await openDeviceSync(tester);
          await tester.tap(find.byKey(const ValueKey('sync-enabled-toggle')));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('sync-connect')));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('sync-pairing-create')));
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey('sync-pairing-backup-skip')),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('sync-pairing-continue')));
          await tester.pumpAndSettle();

          expect(
            find.text('Found and merged 2 duplicate dances.'),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'creating shows the sharing and no-recovery disclosures, offers a '
        'skippable backup, and reports success once connected',
        (tester) async {
          var createCalls = 0;
          _pairingProbeFactory = (syncId, endpoint) => SyncPairingProbe(
            getStore: ({required previouslyUsed}) async =>
                throw UnimplementedError('create must not GET'),
            createStore: () async {
              createCalls++;
              return const SyncHttpResponse(
                statusCode: 201,
                kind: SyncResponseKind.created,
                headers: {},
                body: [],
              );
            },
          );
          await enableAndOpenPairing(tester);
          await tester.tap(find.byKey(const ValueKey('sync-pairing-create')));
          await tester.pumpAndSettle();

          expect(
            find.byKey(const ValueKey('sync-pairing-sharing-disclosure')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('sync-pairing-credential-disclosure')),
            findsOneWidget,
          );
          expect(find.text('Sharing is not collaboration'), findsOneWidget);
          expect(
            find.text('There is no copy of this phrase, and no taking it back'),
            findsOneWidget,
          );
          // Each disclosure is a boxed notice, like the notices elsewhere, and
          // the one that warns of something irreversible is a warning.
          for (final key in [
            'sync-pairing-sharing-disclosure',
            'sync-pairing-bearer-disclosure',
            'sync-pairing-credential-disclosure',
          ]) {
            expect(
              find.descendant(
                of: find.byKey(ValueKey(key)),
                matching: find.byType(NoticeCard),
              ),
              findsOneWidget,
              reason: key,
            );
          }
          expect(
            tester
                .widget<NoticeCard>(
                  find.descendant(
                    of: find.byKey(
                      const ValueKey('sync-pairing-bearer-disclosure'),
                    ),
                    matching: find.byType(NoticeCard),
                  ),
                )
                .kind,
            NoticeKind.warning,
          );

          await tester.tap(
            find.byKey(const ValueKey('sync-pairing-backup-skip')),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('sync-pairing-continue')));
          await tester.pumpAndSettle();

          expect(createCalls, 1);
          expect(
            find.byKey(const ValueKey('sync-pairing-complete-dialog')),
            findsOneWidget,
          );
          expect(find.text('Connected'), findsOneWidget);

          await tester.tap(
            find.byKey(const ValueKey('sync-pairing-complete-ok')),
          );
          await tester.pumpAndSettle();

          // Back on Settings: paired, and the sync ID is persisted.
          expect(
            find.byKey(const ValueKey('sync-pairing-create')),
            findsNothing,
          );
          expect(find.text('Connected. Not synced yet.'), findsOneWidget);
        },
      );

      testWidgets(
        'backing out while the probe is in flight leaves the disposed state '
        'alone when the probe then fails',
        (tester) async {
          // `dispose` force-closes the probe's client, so a back-out fails the
          // in-flight request *immediately*; the failure branch must not call
          // setState on the unmounted screen (which throws, and lands in the
          // diagnostics log as a spurious "crash"). A widget test's ambient
          // error sink is a no-op (`logCaughtError` short-circuits until
          // `installCaughtErrorLog` runs), so a recording sink is installed
          // here specifically to catch a regression that reintroduces the
          // logging call ahead of (or without) the `mounted` guard.
          final sink = _RecordingSink();
          installCaughtErrorLog(sink);
          addTearDown(resetCaughtErrorLogForTesting);
          final gate = Completer<void>();
          _pairingProbeFactory = (syncId, endpoint) => SyncPairingProbe(
            getStore: ({required previouslyUsed}) async =>
                throw UnimplementedError('create must not GET'),
            createStore: () async {
              await gate.future;
              throw StateError('connection closed');
            },
          );
          await enableAndOpenPairing(tester);
          await tester.tap(find.byKey(const ValueKey('sync-pairing-create')));
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey('sync-pairing-backup-skip')),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('sync-pairing-continue')));
          await tester.pump();

          // Back out mid-probe.
          await tester.pageBack();
          await tester.pumpAndSettle();
          expect(find.byType(SyncPairingScreen), findsNothing);

          gate.complete();
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(
            sink.sources,
            isEmpty,
            reason:
                'the probe failure landed after dispose; it must not reach '
                'the diagnostics log',
          );
        },
      );

      testWidgets(
        'creating a phrase that is already in use reports it and starts '
        'nothing (spec §6.14 item 5)',
        (tester) async {
          _pairingProbeFactory = (syncId, endpoint) => SyncPairingProbe(
            getStore: ({required previouslyUsed}) async =>
                throw UnimplementedError('create must not GET'),
            createStore: () async => const SyncHttpResponse(
              statusCode: 409,
              kind: SyncResponseKind.conflict,
              headers: {},
              body: [],
            ),
          );
          final harness = await _pumpSettings(tester);
          await openDeviceSync(tester);
          await tester.tap(find.byKey(const ValueKey('sync-enabled-toggle')));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('sync-connect')));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('sync-pairing-create')));
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey('sync-pairing-backup-skip')),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('sync-pairing-continue')));
          await tester.pumpAndSettle();

          expect(
            find.text(
              'That phrase is already in use by another store. Generate a '
              'different one.',
            ),
            findsOneWidget,
          );
          expect(await harness.repos.settings.get('sync_id'), isNull);
        },
      );

      testWidgets(
        'connecting to a phrase with no store reports it and never creates '
        'one (spec §6.2 step 2, §6.14 item 5)',
        (tester) async {
          var getStoreCalls = 0;
          var createStoreCalls = 0;
          _pairingProbeFactory = (syncId, endpoint) => SyncPairingProbe(
            getStore: ({required previouslyUsed}) async {
              getStoreCalls++;
              expect(
                previouslyUsed,
                isFalse,
                reason: 'a fresh pairing attempt has no local baseline',
              );
              return SyncStoreResult(
                response: const SyncHttpResponse(
                  statusCode: 404,
                  kind: SyncResponseKind.notFound,
                  headers: {},
                  body: [],
                ),
                missingKind: SyncStoreMissingKind.firstTime,
              );
            },
            createStore: () async {
              createStoreCalls++;
              throw StateError('connect must never POST');
            },
          );
          final harness = await _pumpSettings(tester);
          await openDeviceSync(tester);
          await tester.tap(find.byKey(const ValueKey('sync-enabled-toggle')));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('sync-connect')));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('sync-pairing-connect')));
          await tester.pumpAndSettle();
          await tester.enterText(
            find.byKey(const ValueKey('sync-pairing-phrase-field')),
            'alpha-bravo-charlie-delta',
          );
          await tester.tap(
            find.byKey(const ValueKey('sync-pairing-backup-skip')),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('sync-pairing-continue')));
          await tester.pumpAndSettle();

          expect(getStoreCalls, 1);
          expect(createStoreCalls, 0);
          expect(
            find.text(
              "No store has that phrase. Check it against the other device "
              "and try again.",
            ),
            findsOneWidget,
          );
          expect(await harness.repos.settings.get('sync_id'), isNull);
        },
      );

      testWidgets('offers a generated phrase that carries no weakness '
          'warning, and lets the user replace it', (tester) async {
        await enableAndOpenPairing(tester);
        await tester.tap(find.byKey(const ValueKey('sync-pairing-create')));
        await tester.pumpAndSettle();

        final field = tester.widget<TextField>(
          find.byKey(const ValueKey('sync-pairing-phrase')),
        );
        final generated = field.controller!.text;
        expect(SyncId.tryParse(generated), isNotNull);
        expect(generated.split('-'), hasLength(4));
        expect(
          find.byKey(const ValueKey('sync-pairing-weak-phrase-warning')),
          findsNothing,
        );

        await tester.enterText(
          find.byKey(const ValueKey('sync-pairing-phrase')),
          'password-qwerty-dragon-monkey',
        );
        await tester.pump();
        expect(
          find.byKey(const ValueKey('sync-pairing-weak-phrase-warning')),
          findsOneWidget,
          reason: 'spec §8 requires an advisory warning below the reference',
        );

        await tester.tap(find.byKey(const ValueKey('sync-pairing-regenerate')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('sync-pairing-weak-phrase-warning')),
          findsNothing,
        );
      });

      testWidgets('creates with a weak chosen phrase anyway: the warning never '
          'blocks (spec §8)', (tester) async {
        String? created;
        _pairingProbeFactory = (syncId, endpoint) {
          created = syncId;
          return SyncPairingProbe(
            getStore: ({required previouslyUsed}) async =>
                throw StateError('create must not GET'),
            createStore: () async => const SyncHttpResponse(
              statusCode: 201,
              kind: SyncResponseKind.created,
              headers: {},
              body: [],
            ),
          );
        };
        final harness = await _pumpSettings(tester);
        await openDeviceSync(tester);
        await tester.tap(find.byKey(const ValueKey('sync-enabled-toggle')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('sync-connect')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('sync-pairing-create')));
        await tester.pumpAndSettle();
        // Mixed case and padding: the stored ID is the normalised one.
        await tester.enterText(
          find.byKey(const ValueKey('sync-pairing-phrase')),
          '  Password-QWERTY-Dragon-Monkey  ',
        );
        await tester.pump();
        expect(
          find.byKey(const ValueKey('sync-pairing-weak-phrase-warning')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const ValueKey('sync-pairing-backup-skip')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('sync-pairing-continue')));
        await tester.pumpAndSettle();

        expect(created, 'password-qwerty-dragon-monkey');
        expect(
          await harness.repos.settings.get('sync_id'),
          'password-qwerty-dragon-monkey',
        );
      });

      testWidgets('a chosen phrase that is not four words is rejected before '
          'any network call', (tester) async {
        var probeBuilt = false;
        _pairingProbeFactory = (syncId, endpoint) {
          probeBuilt = true;
          throw StateError('must not be reached for an invalid phrase');
        };
        await enableAndOpenPairing(tester);
        await tester.tap(find.byKey(const ValueKey('sync-pairing-create')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('sync-pairing-phrase')),
          'only-three-words',
        );
        await tester.tap(
          find.byKey(const ValueKey('sync-pairing-backup-skip')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('sync-pairing-continue')));
        await tester.pumpAndSettle();

        expect(probeBuilt, isFalse);
        expect(
          find.text("That doesn't look like a complete sync phrase."),
          findsOneWidget,
        );
      });

      testWidgets('an incomplete phrase is rejected before any network call', (
        tester,
      ) async {
        var probeBuilt = false;
        _pairingProbeFactory = (syncId, endpoint) {
          probeBuilt = true;
          throw StateError('must not be reached for an invalid phrase');
        };
        await enableAndOpenPairing(tester);
        await tester.tap(find.byKey(const ValueKey('sync-pairing-connect')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('sync-pairing-phrase-field')),
          'only-three-words',
        );
        await tester.tap(
          find.byKey(const ValueKey('sync-pairing-backup-skip')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('sync-pairing-continue')));
        await tester.pumpAndSettle();

        expect(probeBuilt, isFalse);
        expect(
          find.text("That doesn't look like a complete sync phrase."),
          findsOneWidget,
        );
      });

      testWidgets('the server field is pre-filled with the default and shows '
          'no custom-server warning for it, in both modes', (tester) async {
        await enableAndOpenPairing(tester);
        for (final mode in ['sync-pairing-create', 'sync-pairing-connect']) {
          await tester.tap(find.byKey(ValueKey(mode)));
          await tester.pumpAndSettle();

          final field = tester.widget<TextField>(
            find.byKey(const ValueKey('sync-pairing-endpoint-field')),
          );
          expect(field.controller!.text, kDefaultSyncEndpoint, reason: mode);
          expect(
            find.byKey(const ValueKey('sync-pairing-custom-endpoint-warning')),
            findsNothing,
            reason: mode,
          );
          await tester.pageBack();
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('sync-connect')));
          await tester.pumpAndSettle();
        }
      });

      testWidgets('changing the server to another host warns and names it '
          '(spec §8)', (tester) async {
        await enableAndOpenPairing(tester);
        await tester.tap(find.byKey(const ValueKey('sync-pairing-connect')));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const ValueKey('sync-pairing-endpoint-field')),
          'https://sync.example.test/',
        );
        await tester.pump();

        expect(
          find.byKey(const ValueKey('sync-pairing-custom-endpoint-warning')),
          findsOneWidget,
        );
        expect(find.text('Custom server: sync.example.test'), findsOneWidget);

        await tester.enterText(
          find.byKey(const ValueKey('sync-pairing-endpoint-field')),
          kDefaultSyncEndpoint,
        );
        await tester.pump();
        expect(
          find.byKey(const ValueKey('sync-pairing-custom-endpoint-warning')),
          findsNothing,
        );
      });

      testWidgets('a server address that fails entry validation is rejected '
          'before any network call', (tester) async {
        var probeBuilt = false;
        _pairingProbeFactory = (syncId, endpoint) {
          probeBuilt = true;
          throw StateError('must not be reached for an invalid endpoint');
        };
        await enableAndOpenPairing(tester);
        await tester.tap(find.byKey(const ValueKey('sync-pairing-create')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('sync-pairing-backup-skip')),
        );
        await tester.pumpAndSettle();

        // Plaintext to a non-loopback host, and an https address carrying a
        // query: the one message must be accurate for both.
        for (final rejected in [
          'http://sync.example.test/',
          'https://sync.example.test/?q=1',
        ]) {
          await tester.enterText(
            find.byKey(const ValueKey('sync-pairing-endpoint-field')),
            rejected,
          );
          await tester.tap(find.byKey(const ValueKey('sync-pairing-continue')));
          await tester.pumpAndSettle();

          expect(probeBuilt, isFalse, reason: rejected);
          expect(
            find.text(
              "That isn't a valid server address. Use an https:// address "
              'with no username, ? or # part (plain http:// works only for '
              'localhost or 127.0.0.1).',
            ),
            findsOneWidget,
            reason: rejected,
          );
        }
      });

      testWidgets('connecting to a custom server probes that server, persists '
          'it, and keeps it on the status surface', (tester) async {
        Uri? probedEndpoint;
        _pairingProbeFactory = (syncId, endpoint) {
          probedEndpoint = endpoint;
          return SyncPairingProbe(
            getStore: ({required previouslyUsed}) async =>
                const SyncStoreResult(
                  response: SyncHttpResponse(
                    statusCode: 200,
                    kind: SyncResponseKind.success,
                    headers: {},
                    body: [],
                  ),
                ),
            createStore: () async =>
                throw StateError('connect must never POST'),
          );
        };
        final harness = await _pumpSettings(tester);
        await openDeviceSync(tester);
        await tester.tap(find.byKey(const ValueKey('sync-enabled-toggle')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('sync-custom-endpoint')),
          findsNothing,
        );
        await tester.tap(find.byKey(const ValueKey('sync-connect')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('sync-pairing-connect')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('sync-pairing-phrase-field')),
          'alpha-bravo-charlie-delta',
        );
        await tester.enterText(
          find.byKey(const ValueKey('sync-pairing-endpoint-field')),
          'https://sync.example.test/',
        );
        await tester.tap(
          find.byKey(const ValueKey('sync-pairing-backup-skip')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('sync-pairing-continue')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('sync-pairing-complete-ok')),
        );
        await tester.pumpAndSettle();

        expect(probedEndpoint, Uri.parse('https://sync.example.test/'));
        expect(
          await harness.repos.settings.get('sync_endpoint'),
          'https://sync.example.test/',
        );
        // The whole URL, not the bare host: ADR-004 requires the endpoint
        // shown un-abstracted as a URL in Settings.
        expect(
          find.text('Syncing with a custom server: https://sync.example.test/'),
          findsOneWidget,
        );
        // The custom tile, not the plain one: §8's prominent treatment is what
        // separates them, so a custom server rendered as an ordinary endpoint
        // would be a regression this assertion has to see.
        expect(find.byKey(const ValueKey('sync-endpoint')), findsNothing);
      });

      testWidgets(
        'a transport failure while creating is reported, not left to crash '
        'the button callback',
        (tester) async {
          _pairingProbeFactory = (syncId, endpoint) => SyncPairingProbe(
            getStore: ({required previouslyUsed}) async =>
                throw UnimplementedError(),
            createStore: () async =>
                throw const SyncTransportException('simulated timeout'),
          );
          await enableAndOpenPairing(tester);
          await tester.tap(find.byKey(const ValueKey('sync-pairing-create')));
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey('sync-pairing-backup-skip')),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('sync-pairing-continue')));
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          // Named as a timeout, not a generic outage: the remedy differs.
          expect(
            find.text(
              'The sync server took too long to answer. A slow or unsteady '
              'connection is the usual cause. Try again when the connection '
              'is stronger.',
            ),
            findsOneWidget,
          );
        },
      );

      // A refused phrase used to read "isn't available right now", which no
      // amount of waiting fixes; the step and status are there to quote.
      testWidgets('a refused create names the cause, step and status', (
        tester,
      ) async {
        _pairingProbeFactory = (syncId, endpoint) => SyncPairingProbe(
          getStore: ({required previouslyUsed}) async =>
              throw UnimplementedError(),
          createStore: () async => const SyncHttpResponse(
            statusCode: 403,
            kind: SyncResponseKind.invalidSyncId,
            headers: {},
            body: [],
          ),
        );
        await enableAndOpenPairing(tester);
        await tester.tap(find.byKey(const ValueKey('sync-pairing-create')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('sync-pairing-backup-skip')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('sync-pairing-continue')));
        await tester.pumpAndSettle();

        expect(
          find.text(
            "The sync server didn't accept this device's sync phrase. Check "
            'the phrase against the one on your other device, and check that '
            'the server address is right.\n'
            'Details: Stopped while creating the store. Server status code: '
            '403.',
          ),
          findsOneWidget,
        );
      });

      testWidgets(
        'the backup offer never starts automatically: skip exports nothing, '
        'accept exports exactly once (spec §6.14 item 3)',
        (tester) async {
          var exportCalls = 0;
          Future<bool> saver(String json, String name) async {
            exportCalls++;
            return true;
          }

          _pairingProbeFactory = (syncId, endpoint) => SyncPairingProbe(
            getStore: ({required previouslyUsed}) async =>
                throw UnimplementedError(),
            createStore: () async => const SyncHttpResponse(
              statusCode: 201,
              kind: SyncResponseKind.created,
              headers: {},
              body: [],
            ),
          );
          await enableAndOpenPairing(tester, backupSaver: saver);
          await tester.tap(find.byKey(const ValueKey('sync-pairing-create')));
          await tester.pumpAndSettle();

          // The backup offer is shown but nothing has been exported yet.
          expect(exportCalls, 0);

          await tester.tap(
            find.byKey(const ValueKey('sync-pairing-backup-accept')),
          );
          await tester.pumpAndSettle();

          expect(exportCalls, 1);
        },
      );

      testWidgets('a backup too large to export says so, with the sizes, not '
          'the generic failure', (tester) async {
        Future<bool> saver(String json, String name) async =>
            throw const BackupExportTooLargeException(
              sizeBytes: 60 * 1024 * 1024,
              maxBytes: 50 * 1024 * 1024,
            );

        _pairingProbeFactory = (syncId, endpoint) => SyncPairingProbe(
          getStore: ({required previouslyUsed}) async =>
              throw UnimplementedError(),
          createStore: () async => const SyncHttpResponse(
            statusCode: 201,
            kind: SyncResponseKind.created,
            headers: {},
            body: [],
          ),
        );
        await enableAndOpenPairing(tester, backupSaver: saver);
        await tester.tap(find.byKey(const ValueKey('sync-pairing-create')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('sync-pairing-backup-accept')),
        );
        await tester.pumpAndSettle();

        expect(
          find.text(AppLocalizationsEn().backupExportTooLarge('60.0', '50.0')),
          findsOneWidget,
        );
        expect(
          find.text(AppLocalizationsEn().backupExportFailed),
          findsNothing,
        );
      });

      testWidgets(
        'a backup with no room to replace the old one says so, not the '
        'generic failure',
        (tester) async {
          Future<bool> saver(String json, String name) async =>
              throw const BackupDiskFullException(
                requiredBytes: 31 * 1024 * 1024,
                availableBytes: 12 * 1024 * 1024,
              );

          _pairingProbeFactory = (syncId, endpoint) => SyncPairingProbe(
            getStore: ({required previouslyUsed}) async =>
                throw UnimplementedError(),
            createStore: () async => const SyncHttpResponse(
              statusCode: 201,
              kind: SyncResponseKind.created,
              headers: {},
              body: [],
            ),
          );
          await enableAndOpenPairing(tester, backupSaver: saver);
          await tester.tap(find.byKey(const ValueKey('sync-pairing-create')));
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey('sync-pairing-backup-accept')),
          );
          await tester.pumpAndSettle();

          expect(
            find.text(
              AppLocalizationsEn().backupExportDiskFull('31.0', '12.0'),
            ),
            findsOneWidget,
          );
          expect(
            find.text(AppLocalizationsEn().backupExportFailed),
            findsNothing,
          );
        },
      );

      testWidgets(
        'skipping the backup offer exports nothing (spec §6.14 item 3)',
        (tester) async {
          var exportCalls = 0;
          Future<bool> saver(String json, String name) async {
            exportCalls++;
            return true;
          }

          _pairingProbeFactory = (syncId, endpoint) => SyncPairingProbe(
            getStore: ({required previouslyUsed}) async =>
                throw UnimplementedError(),
            createStore: () async => const SyncHttpResponse(
              statusCode: 201,
              kind: SyncResponseKind.created,
              headers: {},
              body: [],
            ),
          );
          await enableAndOpenPairing(tester, backupSaver: saver);
          await tester.tap(find.byKey(const ValueKey('sync-pairing-create')));
          await tester.pumpAndSettle();

          await tester.tap(
            find.byKey(const ValueKey('sync-pairing-backup-skip')),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('sync-pairing-continue')));
          await tester.pumpAndSettle();

          expect(exportCalls, 0);
        },
      );

      testWidgets('a rapid double tap on backup accept starts only one export '
          '(spec §6.14 item 3)', (tester) async {
        var exportCalls = 0;
        final gate = Completer<bool>();
        Future<bool> saver(String json, String name) {
          exportCalls++;
          return gate.future;
        }

        _pairingProbeFactory = (syncId, endpoint) => SyncPairingProbe(
          getStore: ({required previouslyUsed}) async =>
              throw UnimplementedError(),
          createStore: () async => const SyncHttpResponse(
            statusCode: 201,
            kind: SyncResponseKind.created,
            headers: {},
            body: [],
          ),
        );
        await enableAndOpenPairing(tester, backupSaver: saver);
        await tester.tap(find.byKey(const ValueKey('sync-pairing-create')));
        await tester.pumpAndSettle();

        final accept = find.byKey(const ValueKey('sync-pairing-backup-accept'));
        await tester.tap(accept);
        await tester.pump();
        // The first export is still pending on `gate`; a second tap while
        // the button is disabled must have no effect.
        await tester.tap(accept);
        await tester.pump();

        gate.complete(true);
        await tester.pumpAndSettle();

        expect(exportCalls, 1);
      });

      // ---------------------------------------------------------------
      // Issue #1350: disclosures and completion copy.
      // ---------------------------------------------------------------

      /// Installs a create probe that always succeeds. Must be called BEFORE
      /// `_pumpSettings`: the controller captures the factory when it is
      /// constructed, so a factory installed later is never consulted and the
      /// screen falls through to a real `SyncHttpClient`.
      void stubCreateProbe() {
        _pairingProbeFactory = (syncId, endpoint) => SyncPairingProbe(
          getStore: ({required previouslyUsed}) async =>
              throw UnimplementedError('create must not GET'),
          createStore: () async => const SyncHttpResponse(
            statusCode: 201,
            kind: SyncResponseKind.created,
            headers: {},
            body: [],
          ),
        );
      }

      /// Drives the create path from the create-or-connect choice to the
      /// completion dialog, so each guard below differs only in what the §6.12
      /// gate and the coordinator do with the first pass.
      Future<void> createToCompletion(WidgetTester tester) async {
        await tester.tap(find.byKey(const ValueKey('sync-pairing-create')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('sync-pairing-backup-skip')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('sync-pairing-continue')));
        await tester.pumpAndSettle();
      }

      /// A coordinator whose single pass ends at [status], carrying [
      /// duplicateCount] fresh-attach merges.
      void stubCoordinator(
        CompendiumRepositories repos, {
        SyncPassStatus status = SyncPassStatus.completed,
        int duplicateCount = 0,
        SyncFailure? failure,
      }) {
        _syncCoordinator = SyncCoordinator(
          syncId: 'configured',
          deviceId: 'device',
          store: CompendiumSyncCoordinatorStore(repos),
          transport: NoopSyncCoordinatorTransport(),
          passOperation: ({initialStore}) async => SyncPassResult(
            status,
            duplicateCount: duplicateCount,
            failure: failure,
          ),
        );
        addTearDown(_syncCoordinator!.dispose);
      }

      testWidgets(
        'both pairing paths state that any phrase-holder can read, change or '
        'delete records and delete the store (spec §8 threat model)',
        (tester) async {
          await enableAndOpenPairing(tester);

          for (final path in const ['create', 'connect']) {
            await tester.tap(find.byKey(ValueKey('sync-pairing-$path')));
            await tester.pumpAndSettle();

            expect(
              find.byKey(const ValueKey('sync-pairing-bearer-disclosure')),
              findsOneWidget,
              reason: 'the §8 disclosure is missing on the $path path',
            );
            final body = tester
                .widget<Text>(
                  find.descendant(
                    of: find.byKey(
                      const ValueKey('sync-pairing-bearer-disclosure'),
                    ),
                    matching: find.textContaining('can open that library'),
                  ),
                )
                .data!;
            // All three things it lets someone do, named. Neither
            // neighbouring card covers deletion or the store-wide wipe, which
            // is the whole finding.
            expect(body, contains('read everything you sync'));
            expect(body, contains('change or delete any of it'));
            expect(body, contains('delete the whole thing from the server'));
            // The framing is load-bearing, not decoration: a phrase described
            // as a password implies an account that could reset or revoke it,
            // and neither exists.
            expect(body, contains('not a password'));

            await tester.pageBack();
            await tester.pumpAndSettle();
            await tester.tap(find.byKey(const ValueKey('sync-connect')));
            await tester.pumpAndSettle();
          }
        },
      );

      testWidgets(
        'the create path warns that a phrase the user types must not contain '
        'personal information, and still connects',
        (tester) async {
          stubCreateProbe();
          final harness = await _pumpSettings(tester);
          await openDeviceSync(tester);
          await tester.tap(find.byKey(const ValueKey('sync-enabled-toggle')));
          await tester.pumpAndSettle();
          stubCoordinator(harness.repos);
          await tester.tap(find.byKey(const ValueKey('sync-connect')));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('sync-pairing-create')));
          await tester.pumpAndSettle();

          // Present before anything is typed: a warning that waits for the
          // user to replace the phrase arrives after they have already put
          // their name in it.
          expect(
            find.byKey(const ValueKey('sync-pairing-personal-info-warning')),
            findsOneWidget,
          );

          await tester.enterText(
            find.byKey(const ValueKey('sync-pairing-phrase')),
            'jane-smith-march-1984',
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('sync-pairing-personal-info-warning')),
            findsOneWidget,
          );

          // Advisory, never blocking: the phrase above still connects.
          await tester.tap(
            find.byKey(const ValueKey('sync-pairing-backup-skip')),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('sync-pairing-continue')));
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('sync-pairing-complete-dialog')),
            findsOneWidget,
          );
          expect(
            await harness.repos.settings.get('sync_id'),
            'jane-smith-march-1984',
          );
        },
      );

      // Both variants, because the old dialog chose *between* the duplicate
      // line and the body line — so a not-a-backup statement bolted onto one
      // branch would still leave the other non-conforming.
      for (final duplicates in const [0, 2]) {
        testWidgets(
          'the completion dialog says sync is not a backup when the first '
          'attach merged $duplicates duplicates (spec §6.14 item 3)',
          (tester) async {
            stubCreateProbe();
            final harness = await _pumpSettings(tester);
            await openDeviceSync(tester);
            await tester.tap(find.byKey(const ValueKey('sync-enabled-toggle')));
            await tester.pumpAndSettle();
            stubCoordinator(harness.repos, duplicateCount: duplicates);
            await tester.tap(find.byKey(const ValueKey('sync-connect')));
            await tester.pumpAndSettle();
            await createToCompletion(tester);

            expect(
              find.byKey(const ValueKey('sync-pairing-complete-not-backup')),
              findsOneWidget,
            );
            expect(
              find.descendant(
                of: find.byKey(const ValueKey('sync-pairing-complete-dialog')),
                matching: find.textContaining('Sync is not a backup'),
              ),
              findsOneWidget,
            );
            expect(
              find.byKey(const ValueKey('sync-pairing-complete-duplicates')),
              duplicates > 0 ? findsOneWidget : findsNothing,
            );
            if (duplicates > 0) {
              expect(
                find.text('Found and merged 2 duplicate dances.'),
                findsOneWidget,
              );
            }
          },
        );
      }

      // completePairing awaits the first pass, so by the time this dialog is
      // on screen that pass has finished, failed, or never started. Each of
      // the four says which; none says a sync is in progress.
      for (final variant
          in const <
            ({
              String name,
              SyncNetworkKind network,
              SyncPassStatus? status,
              String expected,
            })
          >[
            (
              name: 'a completed first pass',
              network: SyncNetworkKind.unmetered,
              status: SyncPassStatus.completed,
              expected:
                  'Your library is connected, and the first sync has finished.',
            ),
            (
              name: 'a failed first pass',
              network: SyncNetworkKind.unmetered,
              status: SyncPassStatus.failed,
              expected:
                  'Your library is connected, but the first sync didn\'t '
                  'finish. It will try again on its own.',
            ),
            (
              name: 'a first pass deferred as metered',
              network: SyncNetworkKind.metered,
              status: null,
              expected:
                  'Your library is connected. The first sync is waiting for '
                  'Wi-Fi, because Sync only on Wi-Fi is on.',
            ),
            (
              name: 'a first pass deferred while offline',
              network: SyncNetworkKind.offline,
              status: null,
              expected:
                  'Your library is connected. The first sync will run once '
                  "you're back online.",
            ),
          ]) {
        testWidgets(
          'the completion dialog reports ${variant.name} and never claims a '
          'sync is running',
          (tester) async {
            stubCreateProbe();
            final harness = await _pumpSettings(tester);
            await openDeviceSync(tester);
            await tester.tap(find.byKey(const ValueKey('sync-enabled-toggle')));
            await tester.pumpAndSettle();
            if (variant.status case final status?) {
              stubCoordinator(harness.repos, status: status);
            } else {
              // A suppressed attempt never reaches the coordinator; the
              // coordinator exists so the gate is the only thing stopping it.
              stubCoordinator(harness.repos);
            }
            _syncNetwork.kind = variant.network;
            await tester.tap(find.byKey(const ValueKey('sync-connect')));
            await tester.pumpAndSettle();
            await createToCompletion(tester);

            expect(
              find.byKey(const ValueKey('sync-pairing-complete-dialog')),
              findsOneWidget,
            );
            final state = tester
                .widget<Text>(
                  find.byKey(const ValueKey('sync-pairing-complete-state')),
                )
                .data!;
            expect(state, variant.expected);
            expect(state, isNot(contains('running now')));
          },
        );
      }

      // Pairing succeeded, but "it will try again" is no help when the cause
      // is one retrying will not clear, so the dialog says what stopped the
      // first sync — with the Details line its advice tells the user to quote.
      testWidgets('the completion dialog says why a failed first pass failed', (
        tester,
      ) async {
        stubCreateProbe();
        final harness = await _pumpSettings(tester);
        await openDeviceSync(tester);
        await tester.tap(find.byKey(const ValueKey('sync-enabled-toggle')));
        await tester.pumpAndSettle();
        stubCoordinator(
          harness.repos,
          status: SyncPassStatus.failed,
          failure: const SyncFailure(
            SyncFailureCause.serverError,
            step: SyncFailureStep.upload,
            statusCode: 502,
          ),
        );
        _syncNetwork.kind = SyncNetworkKind.unmetered;
        await tester.tap(find.byKey(const ValueKey('sync-connect')));
        await tester.pumpAndSettle();
        await createToCompletion(tester);

        expect(
          tester
              .widget<Text>(
                find.byKey(const ValueKey('sync-pairing-complete-state')),
              )
              .data,
          "Your library is connected, but the first sync didn't finish. It "
          'will try again on its own. The sync server ran into a problem of '
          'its own. Nothing is wrong with this device or your library. Wait '
          'a while and try again. If it keeps happening, let whoever runs the '
          'server know, and quote the details shown here. Details: Stopped '
          "while uploading this device's changes. Server status code: "
          '502.',
        );
        // The transient failure armed the automatic retry the dialog promises;
        // turning sync off cancels it, so no timer outlives the test.
        await SyncScope.of(
          tester.element(find.byType(SettingsScreen, skipOffstage: false)),
        ).setEnabled(false);
      });

      testWidgets(
        'a pairing whose coordinator could not be built says nothing has '
        'synced yet rather than reporting a finished sync',
        (tester) async {
          stubCreateProbe();
          await enableAndOpenPairing(tester);
          // _syncCoordinator stays null, so `trigger` answers notPaired.
          await createToCompletion(tester);

          expect(
            tester
                .widget<Text>(
                  find.byKey(const ValueKey('sync-pairing-complete-state')),
                )
                .data,
            'Your library is connected. The first sync hasn\'t run yet; it '
            'will run the next time this device syncs.',
          );
        },
      );
    });

    group('Replacement dialog (ADR-004/W13 PR2, spec §6.14 item 6)', () {
      Future<void> openDeviceSync(WidgetTester tester) =>
          _openDeviceSync(tester);

      setUp(() {
        _syncNetwork.kind = SyncNetworkKind.unmetered;
        _syncCoordinator = null;
        _pairingProbeFactory = null;
      });

      testWidgets(
        'explains the missing store without asserting a cause, and confirm '
        'issues exactly one POST while cancel issues none',
        (tester) async {
          final transport = ControllableSyncTransport();
          final harness = await _pumpSettings(tester);
          await harness.repos.settings.set('sync_id', 'configured-store-id-x');
          final controller = SyncScope.of(
            tester.element(find.byType(SettingsScreen)),
          );
          await controller.setEnabled(true);
          await controller.load();

          _syncCoordinator = SyncCoordinator(
            syncId: 'configured',
            deviceId: 'device',
            store: CompendiumSyncCoordinatorStore(harness.repos),
            transport: transport,
            passOperation: ({initialStore}) async {
              if (transport.createStoreCalls == 0) {
                return const SyncPassResult(SyncPassStatus.replacementRequired);
              }
              return const SyncPassResult(SyncPassStatus.completed);
            },
          );
          addTearDown(_syncCoordinator!.dispose);
          controller.attachCoordinator(_syncCoordinator);
          await openDeviceSync(tester);

          await tester.tap(find.byKey(const ValueKey('sync-now')));
          await tester.pumpAndSettle();

          expect(
            find.byKey(const ValueKey('sync-replacement-dialog')),
            findsOneWidget,
          );
          final body = tester
              .widget<Text>(
                find.descendant(
                  of: find.byKey(const ValueKey('sync-replacement-dialog')),
                  matching: find.textContaining('may have expired'),
                ),
              )
              .data!;
          expect(body, contains('or it may have been removed'));

          // Cancel: no POST, and the dialog can reappear later.
          await tester.tap(
            find.byKey(const ValueKey('sync-replacement-cancel')),
          );
          await tester.pumpAndSettle();
          expect(transport.createStoreCalls, 0);
          expect(
            find.byKey(const ValueKey('sync-replacement-dialog')),
            findsNothing,
          );

          await tester.tap(find.byKey(const ValueKey('sync-now')));
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('sync-replacement-dialog')),
            findsOneWidget,
          );

          // Confirm: exactly one POST even if the dialog were tapped twice.
          await tester.tap(
            find.byKey(const ValueKey('sync-replacement-confirm')),
          );
          await tester.pumpAndSettle();
          expect(transport.createStoreCalls, 1);
          expect(
            find.byKey(const ValueKey('sync-replacement-dialog')),
            findsNothing,
            reason: 'a completed Reconnect does not ask again',
          );
        },
      );

      // The store can be missing because a device deleted it, so the natural
      // tap must not re-create a store at the same address. Setting up a new
      // phrase is the primary (filled, last) action; Reconnect stays as the
      // second one, and the cancel stays first.
      testWidgets(
        'puts setting up a new phrase first and Reconnect second; the new '
        'phrase disconnects and opens pairing without any POST',
        (tester) async {
          final transport = ControllableSyncTransport();
          final harness = await _pumpSettings(tester);
          await harness.repos.settings.set('sync_id', 'configured-store-id-n');
          final controller = SyncScope.of(
            tester.element(find.byType(SettingsScreen)),
          );
          await controller.setEnabled(true);
          await controller.load();

          _syncCoordinator = SyncCoordinator(
            syncId: 'configured',
            deviceId: 'device',
            store: CompendiumSyncCoordinatorStore(harness.repos),
            transport: transport,
            passOperation: ({initialStore}) async =>
                const SyncPassResult(SyncPassStatus.replacementRequired),
          );
          addTearDown(_syncCoordinator!.dispose);
          controller.attachCoordinator(_syncCoordinator);
          await openDeviceSync(tester);

          await tester.tap(find.byKey(const ValueKey('sync-now')));
          await tester.pumpAndSettle();
          final dialog = find.byKey(const ValueKey('sync-replacement-dialog'));
          expect(dialog, findsOneWidget);

          final actions = tester.widget<AlertDialog>(dialog).actions!;
          expect(actions.map((a) => a.key).toList(), const [
            ValueKey('sync-replacement-cancel'),
            ValueKey('sync-replacement-confirm'),
            ValueKey('sync-replacement-new-phrase'),
          ]);
          expect(
            actions.whereType<FilledButton>().map((a) => a.key).toList(),
            const [ValueKey('sync-replacement-new-phrase')],
            reason: 'the new phrase is the only primary action',
          );
          expect(
            find.descendant(
              of: find.byKey(const ValueKey('sync-replacement-new-phrase')),
              matching: find.text('Set up with a new phrase'),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: find.byKey(const ValueKey('sync-replacement-confirm')),
              matching: find.text('Reconnect'),
            ),
            findsOneWidget,
          );

          await tester.tap(
            find.byKey(const ValueKey('sync-replacement-new-phrase')),
          );
          await tester.pumpAndSettle();

          expect(
            transport.createStoreCalls,
            0,
            reason: 'nothing is re-created at the missing address',
          );
          expect(await harness.repos.settings.contains('sync_id'), isFalse);
          expect(controller.paired, isFalse);
          expect(controller.replacementPending, isFalse);
          expect(find.byType(SyncPairingScreen), findsOneWidget);
          expect(dialog, findsNothing);
        },
      );

      // The maintainer-settled rule (#1351): a `409` on the replacement `POST`
      // means a store with this phrase exists now, so the device adopts it —
      // no second POST, no re-prompt, no extra tap. Moving Reconnect to the
      // second button must not change that.
      testWidgets(
        'Reconnect still adopts the store on a 409, with one POST and no '
        're-prompt',
        (tester) async {
          final transport = ControllableSyncTransport()
            ..createStoreResponse = const SyncHttpResponse(
              statusCode: 409,
              kind: SyncResponseKind.conflict,
              headers: {},
              body: [],
            );
          final harness = await _pumpSettings(tester);
          await harness.repos.settings.set('sync_id', 'configured-store-id-c');
          final controller = SyncScope.of(
            tester.element(find.byType(SettingsScreen)),
          );
          await controller.setEnabled(true);
          await controller.load();

          _syncCoordinator = SyncCoordinator(
            syncId: 'configured',
            deviceId: 'device',
            store: CompendiumSyncCoordinatorStore(harness.repos),
            transport: transport,
            passOperation: ({initialStore}) async {
              if (transport.createStoreCalls == 0) {
                return const SyncPassResult(SyncPassStatus.replacementRequired);
              }
              return const SyncPassResult(SyncPassStatus.completed);
            },
          );
          addTearDown(_syncCoordinator!.dispose);
          controller.attachCoordinator(_syncCoordinator);
          await openDeviceSync(tester);

          await tester.tap(find.byKey(const ValueKey('sync-now')));
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey('sync-replacement-confirm')),
          );
          await tester.pumpAndSettle();

          expect(transport.createStoreCalls, 1);
          expect(controller.lastResult?.status, SyncPassStatus.completed);
          expect(controller.replacementPending, isFalse);
          expect(controller.paired, isTrue);
          expect(
            find.byKey(const ValueKey('sync-replacement-dialog')),
            findsNothing,
            reason: 'no re-prompt after adopting',
          );

          await tester.tap(find.byKey(const ValueKey('sync-now')));
          await tester.pumpAndSettle();
          expect(transport.createStoreCalls, 1, reason: 'no second POST');
          expect(
            find.byKey(const ValueKey('sync-replacement-dialog')),
            findsNothing,
          );
        },
      );

      // The decision stays pending until the Reconnect completes, and the
      // controller notifies in between. A dialog shown then stayed on screen
      // after a success, where Not now paused the sync that had just
      // recovered. It stays closed while the attempt runs, and comes back
      // only for an attempt that did not complete.
      testWidgets(
        'the dialog stays closed while a Reconnect runs, and does not come '
        'back after it completes',
        (tester) async {
          final transport = ControllableSyncTransport();
          final release = Completer<void>();
          // Released on failure too, so a red run ends instead of hanging on
          // the held pass.
          addTearDown(() {
            if (!release.isCompleted) release.complete();
          });
          final harness = await _pumpSettings(tester);
          await harness.repos.settings.set('sync_id', 'configured-store-id-f');
          final controller = SyncScope.of(
            tester.element(find.byType(SettingsScreen)),
          );
          await controller.setEnabled(true);
          await controller.load();

          _syncCoordinator = SyncCoordinator(
            syncId: 'configured',
            deviceId: 'device',
            store: CompendiumSyncCoordinatorStore(harness.repos),
            transport: transport,
            passOperation: ({initialStore}) async {
              if (transport.createStoreCalls == 0) {
                return const SyncPassResult(SyncPassStatus.replacementRequired);
              }
              await release.future;
              return const SyncPassResult(SyncPassStatus.completed);
            },
          );
          addTearDown(_syncCoordinator!.dispose);
          controller.attachCoordinator(_syncCoordinator);
          await openDeviceSync(tester);

          await tester.tap(find.byKey(const ValueKey('sync-now')));
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey('sync-replacement-confirm')),
          );
          await tester.pumpAndSettle();

          expect(controller.confirmingReplacement, isTrue);
          expect(controller.replacementPending, isTrue);
          expect(
            find.byKey(const ValueKey('sync-replacement-dialog')),
            findsNothing,
            reason: 'not asked again about the attempt in flight',
          );

          release.complete();
          await tester.pumpAndSettle();
          expect(controller.confirmingReplacement, isFalse);
          expect(controller.replacementPending, isFalse);
          expect(
            find.byKey(const ValueKey('sync-replacement-dialog')),
            findsNothing,
          );
        },
      );

      // The gate has to run before the controller takes `_inFlight` and
      // notifies, because this dialog re-shows itself on any notification
      // while the decision is pending — and it is barrier-dismissible-false,
      // so a reopened dialog covers both the routing snackbar and the *Sync
      // only on Wi-Fi* tile the user is being sent to. A controller unit test
      // cannot see that; this one can.
      testWidgets(
        'confirming on a metered connection routes to the WiFi setting '
        'instead of reopening the dialog',
        (tester) async {
          final transport = ControllableSyncTransport();
          final harness = await _pumpSettings(tester);
          await harness.repos.settings.set('sync_id', 'configured-store-id-z');
          final controller = SyncScope.of(
            tester.element(find.byType(SettingsScreen)),
          );
          await controller.setEnabled(true);
          await controller.load();

          _syncCoordinator = SyncCoordinator(
            syncId: 'configured',
            deviceId: 'device',
            store: CompendiumSyncCoordinatorStore(harness.repos),
            transport: transport,
            passOperation: ({initialStore}) async =>
                const SyncPassResult(SyncPassStatus.replacementRequired),
          );
          addTearDown(_syncCoordinator!.dispose);
          controller.attachCoordinator(_syncCoordinator);
          await openDeviceSync(tester);

          await tester.tap(find.byKey(const ValueKey('sync-now')));
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('sync-replacement-dialog')),
            findsOneWidget,
          );

          _syncNetwork.kind = SyncNetworkKind.metered;
          await tester.tap(
            find.byKey(const ValueKey('sync-replacement-confirm')),
          );
          await tester.pumpAndSettle();

          expect(transport.createStoreCalls, 0);
          expect(
            find.byKey(const ValueKey('sync-replacement-dialog')),
            findsNothing,
            reason:
                'the dialog must stay closed, or the setting it routes to is '
                'unreachable behind it',
          );
          expect(
            find.textContaining('Sync only on Wi-Fi is on'),
            findsOneWidget,
          );
          expect(
            controller.replacementPending,
            isTrue,
            reason: 'the decision is deferred, not resolved',
          );

          // And when the user does what they were routed to do, the dialog
          // comes back to be answered — without claiming the deferred tap
          // failed. A deferral runs no pass, so the only result on the
          // controller is still the one that raised the dialog; reporting it
          // here would blame the user's own WiFi-only setting on the store.
          // `setWifiOnly` is exactly what the WiFi-only tile's `onChanged`
          // calls; the tile carries a GlobalKey rather than a ValueKey, so it
          // is driven here through the same callback.
          await controller.setWifiOnly(false);
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('sync-replacement-dialog')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('sync-replacement-failed')),
            findsNothing,
            reason: 'nothing was sent, so nothing failed',
          );
        },
      );

      testWidgets(
        'a failed confirmation explains the dialog that comes straight back',
        (tester) async {
          final transport = ControllableSyncTransport()
            ..createStoreResponse = const SyncHttpResponse(
              statusCode: 500,
              kind: SyncResponseKind.serverError,
              headers: {},
              body: [],
            );
          final harness = await _pumpSettings(tester);
          await harness.repos.settings.set('sync_id', 'configured-store-id-w');
          final controller = SyncScope.of(
            tester.element(find.byType(SettingsScreen)),
          );
          await controller.setEnabled(true);
          await controller.load();

          _syncCoordinator = SyncCoordinator(
            syncId: 'configured',
            deviceId: 'device',
            store: CompendiumSyncCoordinatorStore(harness.repos),
            transport: transport,
            passOperation: ({initialStore}) async =>
                const SyncPassResult(SyncPassStatus.replacementRequired),
          );
          addTearDown(_syncCoordinator!.dispose);
          controller.attachCoordinator(_syncCoordinator);
          await openDeviceSync(tester);

          await tester.tap(find.byKey(const ValueKey('sync-now')));
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('sync-replacement-failed')),
            findsNothing,
            reason: 'nothing has been attempted yet',
          );

          await tester.tap(
            find.byKey(const ValueKey('sync-replacement-confirm')),
          );
          await tester.pumpAndSettle();

          expect(
            find.byKey(const ValueKey('sync-replacement-dialog')),
            findsOneWidget,
            reason: 'a failure leaves the decision pending, so it comes back',
          );
          expect(
            find.byKey(const ValueKey('sync-replacement-failed')),
            findsOneWidget,
            reason:
                'and without this line the reappearing dialog reads as the '
                'tap having been ignored',
          );
        },
      );

      // A confirmation can end at a status that is neither `completed` nor
      // `failed`, and every one of them leaves the decision pending and brings
      // the dialog back looking exactly like an ignored tap. These are the two
      // reachable ones, guarded separately because a predicate written against
      // `failed` alone passes the test above while leaving both races silent.
      for (final (name, status, why) in <(String, SyncPassStatus, String)>[
        (
          'a stale epoch',
          SyncPassStatus.staleEpoch,
          "the fresh attach's continuation had its manifest PUT answered 409",
        ),
        (
          'the store disappearing again',
          SyncPassStatus.replacementRequired,
          'the store this device just created was gone again by the '
              'continuation',
        ),
      ]) {
        testWidgets('$name during a confirmation is explained too', (
          tester,
        ) async {
          final transport = ControllableSyncTransport();
          final harness = await _pumpSettings(tester);
          await harness.repos.settings.set(
            'sync_id',
            'configured-store-id-$name',
          );
          final controller = SyncScope.of(
            tester.element(find.byType(SettingsScreen)),
          );
          await controller.setEnabled(true);
          await controller.load();

          _syncCoordinator = SyncCoordinator(
            syncId: 'configured',
            deviceId: 'device',
            store: CompendiumSyncCoordinatorStore(harness.repos),
            transport: transport,
            passOperation: ({initialStore}) async =>
                transport.createStoreCalls == 0
                ? const SyncPassResult(SyncPassStatus.replacementRequired)
                : SyncPassResult(status),
          );
          addTearDown(_syncCoordinator!.dispose);
          controller.attachCoordinator(_syncCoordinator);
          await openDeviceSync(tester);

          await tester.tap(find.byKey(const ValueKey('sync-now')));
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey('sync-replacement-confirm')),
          );
          await tester.pumpAndSettle();

          expect(controller.lastResult?.status, status);
          expect(
            find.byKey(const ValueKey('sync-replacement-dialog')),
            findsOneWidget,
            reason: 'only a completed confirmation resolves the decision',
          );
          expect(
            find.byKey(const ValueKey('sync-replacement-failed')),
            findsOneWidget,
            reason: why,
          );
        });
      }

      testWidgets(
        'a replacement already pending when the section first builds still '
        'shows the dialog, without a during-build assertion',
        (tester) async {
          final transport = ControllableSyncTransport();
          final harness = await _pumpSettings(tester);
          await harness.repos.settings.set('sync_id', 'configured-store-id-y');
          final controller = SyncScope.of(
            tester.element(find.byType(SettingsScreen)),
          );
          await controller.setEnabled(true);
          await controller.load();

          _syncCoordinator = SyncCoordinator(
            syncId: 'configured',
            deviceId: 'device',
            store: CompendiumSyncCoordinatorStore(harness.repos),
            transport: transport,
            passOperation: ({initialStore}) async =>
                const SyncPassResult(SyncPassStatus.replacementRequired),
          );
          addTearDown(_syncCoordinator!.dispose);
          controller.attachCoordinator(_syncCoordinator);

          // Make the decision pending before DeviceSyncSection has ever been
          // built for this controller — the app is still on Appearance.
          await controller.syncNow();
          expect(controller.replacementPending, isTrue);

          await openDeviceSync(tester);

          expect(tester.takeException(), isNull);
          expect(
            find.byKey(const ValueKey('sync-replacement-dialog')),
            findsOneWidget,
          );
        },
      );

      // Issue #1350: a replacement is a fresh attach against a store the user
      // has just agreed to create, so it merges duplicates exactly as pairing
      // does — and it has no completion dialog of its own to say so.
      testWidgets(
        'a confirmed replacement that merged duplicates reports the count on '
        'the status surface',
        (tester) async {
          final transport = ControllableSyncTransport();
          final harness = await _pumpSettings(tester);
          await harness.repos.settings.set('sync_id', 'configured-store-id-m');
          final controller = SyncScope.of(
            tester.element(find.byType(SettingsScreen)),
          );
          await controller.setEnabled(true);
          await controller.load();

          _syncCoordinator = SyncCoordinator(
            syncId: 'configured',
            deviceId: 'device',
            store: CompendiumSyncCoordinatorStore(harness.repos),
            transport: transport,
            passOperation: ({initialStore}) async {
              if (transport.createStoreCalls == 0) {
                return const SyncPassResult(SyncPassStatus.replacementRequired);
              }
              return const SyncPassResult(
                SyncPassStatus.completed,
                duplicateCount: 7,
              );
            },
          );
          addTearDown(_syncCoordinator!.dispose);
          controller.attachCoordinator(_syncCoordinator);
          await openDeviceSync(tester);

          await tester.tap(find.byKey(const ValueKey('sync-now')));
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey('sync-replacement-confirm')),
          );
          await tester.pumpAndSettle();

          expect(
            find.byKey(const ValueKey('sync-merged-duplicates')),
            findsOneWidget,
          );
          expect(
            find.text('Found and merged 7 duplicate dances.'),
            findsOneWidget,
          );
        },
      );

      // The stale-epoch auto-join is the fresh attach with no user action at
      // all behind it: the pass simply discovers the store was replaced and
      // re-attaches. Nothing reported its merges before this.
      testWidgets(
        'a stale-epoch auto-join that merged duplicates reports the count '
        'without the user having confirmed anything',
        (tester) async {
          final harness = await _pumpSettings(tester);
          await harness.repos.settings.set('sync_id', 'configured-store-id-s');
          final controller = SyncScope.of(
            tester.element(find.byType(SettingsScreen)),
          );
          await controller.setEnabled(true);
          await controller.load();

          var passes = 0;
          _syncCoordinator = SyncCoordinator(
            syncId: 'configured',
            deviceId: 'device',
            store: CompendiumSyncCoordinatorStore(harness.repos),
            transport: NoopSyncCoordinatorTransport(),
            passOperation: ({initialStore}) async {
              passes++;
              // Pass 1 finds the epoch moved on; pass 2 is the fresh attach
              // the coordinator does on its own, which merges.
              return passes == 1
                  ? const SyncPassResult(SyncPassStatus.staleEpoch)
                  : const SyncPassResult(
                      SyncPassStatus.completed,
                      duplicateCount: 5,
                    );
            },
          );
          addTearDown(_syncCoordinator!.dispose);
          controller.attachCoordinator(_syncCoordinator);
          await openDeviceSync(tester);

          await tester.tap(find.byKey(const ValueKey('sync-now')));
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('sync-merged-duplicates')),
            findsNothing,
            reason: 'the stale-epoch pass itself merged nothing',
          );

          await tester.tap(find.byKey(const ValueKey('sync-now')));
          await tester.pumpAndSettle();

          expect(
            find.text('Found and merged 5 duplicate dances.'),
            findsOneWidget,
          );
        },
      );
    });
  });

  group('SettingsScreen — Glossary & custom figures (issues #695, #709)', () {
    Future<void> openGlossarySection(WidgetTester tester) async {
      await tester.tap(find.byKey(const ValueKey('settings-nav-glossary')));
      await tester.pumpAndSettle();
    }

    testWidgets('the Show glossary switch shows the setting off', (
      tester,
    ) async {
      final show = ValueNotifier<bool>(false);
      addTearDown(show.dispose);
      await _pumpSettings(tester, showGlossary: show);
      await openGlossarySection(tester);
      expect(
        tester
            .widget<SwitchListTile>(
              find.byKey(const ValueKey('glossary-show-glossary')),
            )
            .value,
        isFalse,
      );
    });

    testWidgets('turning it on updates the live setting and persists it', (
      tester,
    ) async {
      final show = ValueNotifier<bool>(false);
      addTearDown(show.dispose);
      final harness = await _pumpSettings(tester, showGlossary: show);
      await openGlossarySection(tester);

      await tester.tap(find.byKey(const ValueKey('glossary-show-glossary')));
      await tester.pumpAndSettle();
      expect(show.value, isTrue);
      expect(await harness.repos.settings.get(kShowGlossaryKey), isTrue);

      await tester.tap(find.byKey(const ValueKey('glossary-show-glossary')));
      await tester.pumpAndSettle();
      expect(show.value, isFalse);
      expect(await harness.repos.settings.get(kShowGlossaryKey), isFalse);
    });

    testWidgets('has its own Settings section, and Experimental no longer '
        'holds its switches', (tester) async {
      await _pumpSettings(tester);
      await openGlossarySection(tester);
      expect(
        find.byKey(const ValueKey('glossary-show-glossary')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('glossary-show-custom-figures')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('settings-nav-experimental')));
      await tester.pumpAndSettle();
      // Scoped to the Experimental pane's own text, so a leftover group there
      // is caught whatever its keys, open or collapsed (a collapsed group
      // still shows its heading).
      final pane = find.byType(ExperimentalSection);
      expect(pane, findsOneWidget);
      for (final text in [
        'Show glossary',
        'Glossary & custom figures',
        'Glossary and Custom Figures',
      ]) {
        expect(
          find.descendant(of: pane, matching: find.text(text)),
          findsNothing,
          reason: text,
        );
      }
    });

    testWidgets('Custom Figures is independent of Show glossary: switchable '
        'with the Glossary off', (tester) async {
      final show = ValueNotifier<bool>(false);
      addTearDown(show.dispose);
      final custom = ValueNotifier<bool>(true);
      addTearDown(custom.dispose);
      await _pumpSettings(
        tester,
        showGlossary: show,
        showCustomFigures: custom,
      );
      await openGlossarySection(tester);

      SwitchListTile tile() => tester.widget<SwitchListTile>(
        find.byKey(const ValueKey('glossary-show-custom-figures')),
      );
      expect(tile().onChanged, isNotNull, reason: 'not tied to the Glossary');
      expect(tile().value, isTrue);
    });

    testWidgets('the Your figures row opens the Custom Figures screen while '
        'Custom Figures is on, with the Glossary off, and is disabled '
        'while it is off', (tester) async {
      final show = ValueNotifier<bool>(false);
      addTearDown(show.dispose);
      final custom = ValueNotifier<bool>(false);
      addTearDown(custom.dispose);
      await _pumpSettings(
        tester,
        showGlossary: show,
        showCustomFigures: custom,
      );
      await openGlossarySection(tester);

      const rowKey = ValueKey('glossary-custom-figures-open');
      expect(tester.widget<ListTile>(find.byKey(rowKey)).onTap, isNull);

      custom.value = true;
      await tester.pumpAndSettle();
      expect(tester.widget<ListTile>(find.byKey(rowKey)).onTap, isNotNull);

      await tester.tap(find.byKey(rowKey));
      await tester.pumpAndSettle();
      expect(find.byType(CustomFiguresScreen), findsOneWidget);
      expect(
        find.byKey(const ValueKey('custom-figures-empty')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('custom-figures-empty-add')),
        findsOneWidget,
      );
    });

    testWidgets('turning Custom Figures off updates the live setting and '
        'persists it (#709)', (tester) async {
      final show = ValueNotifier<bool>(true);
      addTearDown(show.dispose);
      final custom = ValueNotifier<bool>(false);
      addTearDown(custom.dispose);
      final harness = await _pumpSettings(
        tester,
        showGlossary: show,
        showCustomFigures: custom,
      );
      await openGlossarySection(tester);

      await tester.tap(
        find.byKey(const ValueKey('glossary-show-custom-figures')),
      );
      await tester.pumpAndSettle();
      expect(custom.value, isTrue);
      expect(await harness.repos.settings.get(kShowCustomFiguresKey), isTrue);

      await tester.tap(
        find.byKey(const ValueKey('glossary-show-custom-figures')),
      );
      await tester.pumpAndSettle();
      expect(custom.value, isFalse);
      expect(await harness.repos.settings.get(kShowCustomFiguresKey), isFalse);
    });
  });

  group('SettingsScreen — search', () {
    const searchField = ValueKey('settings-search');

    testWidgets('a saved search named like a Collection group heading does '
        'not stand in for the heading when that result is chosen', (
      tester,
    ) async {
      final harness = await _pumpSettings(
        tester,
        surfaceSize: const Size(1000, 600),
      );
      for (final name in [
        'Collection card fields',
        'Shared dance fields',
        'Collection filters',
      ]) {
        await harness.repos.savedSearches.create(
          name: name,
          spec: SavedSearchSpec.fromPanelState(
            CollectionPanelState(text: name),
            today: DateTime.utc(2026, 12, 15),
          ).value!,
        );
      }
      final l10n = AppLocalizations.of(
        tester.element(find.byType(SettingsScreen)),
      );
      final cases = <(String, String, String)>[
        (
          l10n.settingsDefaultsCollectionCardHeader,
          'collection.cardFields',
          'collection-card-fields-header',
        ),
        (
          l10n.settingsDefaultsShareFieldsHeader,
          'collection.shareFields',
          'collection-share-fields-header',
        ),
        (
          l10n.settingsDefaultsCollectionFiltersHeader,
          'collection.filters',
          'collection-filters-header',
        ),
      ];
      for (final (label, id, headerKey) in cases) {
        await tester.enterText(find.byKey(searchField), label);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(ValueKey('settings-search-result-$id')));
        await tester.pumpAndSettle();

        final header = find.byKey(ValueKey(headerKey));
        expect(header, findsOneWidget, reason: id);
        expect(header.hitTestable(), findsOneWidget, reason: id);
        // Back to the search bar for the next one.
        await tester.tap(find.byKey(searchField));
        await tester.pumpAndSettle();
      }
    });

    for (final width in [390.0, 1000.0]) {
      testWidgets(
        'localized Collection card fields search reveals its controls at '
        '$width dp',
        (tester) async {
          await _pumpSettings(
            tester,
            surfaceSize: Size(width, 600),
            locale: const Locale('de'),
          );
          final l10n = AppLocalizations.of(
            tester.element(find.byType(SettingsScreen)),
          );
          expect(
            find.byKey(const ValueKey('collection-tile-field-authors')),
            findsNothing,
          );
          await tester.enterText(
            find.byKey(searchField),
            l10n.settingsDefaultsCollectionCardHeader,
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(
              const ValueKey('settings-search-result-collection.cardFields'),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            find.text(l10n.settingsDefaultsCollectionCardHeader).hitTestable(),
            findsOneWidget,
          );
          expect(
            find
                .byKey(const ValueKey('collection-tile-field-authors'))
                .hitTestable(),
            findsOneWidget,
          );
        },
      );
    }

    for (final locale in const [Locale('en'), Locale('de')]) {
      for (final width in [390.0, 1000.0]) {
        for (final (id, form, labelOf)
            in <(String, String, String Function(AppLocalizations))>[
              (
                'figureCounts',
                'contra',
                (l) => l.settingsFigureCountFormatHeader,
              ),
              ('figureCountsContra', 'contra', (l) => l.commonDanceFormContra),
              ('figureCountsSquare', 'square', (l) => l.commonDanceFormSquare),
              ('figureCountsEcd', 'ecd', (l) => l.commonDanceFormEcd),
            ]) {
          testWidgets(
            'Figure counts search reveals $id at $width dp in $locale',
            (tester) async {
              final harness = await _pumpSettings(
                tester,
                surfaceSize: Size(width, 600),
                locale: locale,
              );
              // Keep each form's reveal offset distinct, rather than clamped
              // to the bottom of an otherwise empty Collection section.
              for (var i = 0; i < 12; i++) {
                await harness.repos.savedSearches.create(
                  name: 'Search $i',
                  spec: SavedSearchSpec.fromPanelState(
                    CollectionPanelState(text: 'dance $i'),
                    today: DateTime.utc(2026, 12, 15),
                  ).value!,
                );
              }
              final l10n = AppLocalizations.of(
                tester.element(find.byType(SettingsScreen)),
              );
              await tester.enterText(find.byKey(searchField), labelOf(l10n));
              await tester.pumpAndSettle();
              final result = find.byKey(
                ValueKey('settings-search-result-collection.$id'),
              );
              expect(result, findsOneWidget);
              await tester.ensureVisible(result);
              await tester.tap(result);
              await tester.pumpAndSettle();

              final row = find.byKey(ValueKey('collection-figure-count-$form'));
              final field = find.byKey(
                ValueKey('collection-figure-count-$form-field'),
              );
              expect(field.hitTestable(), findsOneWidget);
              final box = tester.renderObject<RenderBox>(row);
              final position = Scrollable.of(tester.element(row)).position;
              final target = RenderAbstractViewport.of(
                box,
              ).getOffsetToReveal(box, 0.2).offset;
              expect(
                target,
                allOf(
                  greaterThan(position.minScrollExtent),
                  lessThan(position.maxScrollExtent),
                ),
                reason: 'the fixture must not clamp different targets together',
              );
              expect(
                position.pixels,
                closeTo(target, 1),
                reason:
                    'the chosen form row, not just its heading or neighbour, '
                    'must be the scroll target',
              );
              final restingRect = tester.getRect(row);
              await tester.pump(const Duration(seconds: 1));
              expect(tester.getRect(row), restingRect);
              await tester.tap(field);
              await tester.pumpAndSettle();
              expect(
                find
                    .byKey(ValueKey('collection-figure-count-$form-beats'))
                    .hitTestable(),
                findsOneWidget,
              );
            },
          );
        }
      }
    }

    testWidgets('a setting name in another section is listed with its '
        'section', (tester) async {
      await _pumpSettings(tester);

      await tester.enterText(find.byKey(searchField), 'Reduce motion');
      await tester.pumpAndSettle();

      final result = find.byKey(
        const ValueKey('settings-search-result-general.reduceMotion'),
      );
      expect(result, findsOneWidget);
      expect(
        find.descendant(of: result, matching: find.text('Reduce motion')),
        findsOneWidget,
      );
      // The section it lives in, as the row's subtitle.
      expect(
        find.descendant(of: result, matching: find.text('General')),
        findsOneWidget,
      );
    });

    testWidgets('choosing a result selects the section that holds it', (
      tester,
    ) async {
      await _pumpSettings(tester);

      await tester.enterText(find.byKey(searchField), 'Reduce motion');
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(
          const ValueKey('settings-search-result-general.reduceMotion'),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        tester
            .widget<ListTile>(
              find.byKey(const ValueKey('settings-nav-general')),
            )
            .selected,
        isTrue,
      );
      // The query is cleared, so the normal navigation is back.
      expect(find.byKey(searchField), findsOneWidget);
      expect(
        find.byKey(
          const ValueKey('settings-search-result-general.reduceMotion'),
        ),
        findsNothing,
      );
    });

    testWidgets('on the narrow layout a result opens its section page', (
      tester,
    ) async {
      await _pumpSettings(tester, surfaceSize: const Size(500, 900));

      await tester.enterText(find.byKey(searchField), 'dark mode');
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('settings-search-result-appearance.theme')),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('settings-nav-appearance')),
        findsNothing,
      );
      expect(find.text('Appearance'), findsOneWidget);
    });

    testWidgets('a query with no match says so', (tester) async {
      await _pumpSettings(tester);

      await tester.enterText(find.byKey(searchField), 'zzzz-no-setting');
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('settings-search-no-matches')),
        findsOneWidget,
      );
    });

    testWidgets('the clear button restores the section navigation', (
      tester,
    ) async {
      await _pumpSettings(tester);

      await tester.enterText(find.byKey(searchField), 'Reduce motion');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('settings-search-clear')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('settings-nav-general')),
        findsOneWidget,
      );
      expect(
        find.byKey(
          const ValueKey('settings-search-result-general.reduceMotion'),
        ),
        findsNothing,
      );
    });

    testWidgets('the search box has a name that stays when it is filled', (
      tester,
    ) async {
      await _pumpSettings(tester);
      final semantics = tester.ensureSemantics();

      // A hint would vanish with the first typed character, leaving the filled
      // box unnamed on screen and to a screen reader (WCAG 3.3.2, 4.1.2).
      expect(find.bySemanticsLabel('Search settings'), findsOneWidget);
      await tester.enterText(find.byKey(searchField), 'Reduce motion');
      await tester.pumpAndSettle();
      expect(find.text('Search settings'), findsOneWidget);
      expect(find.bySemanticsLabel('Search settings'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('a store copy lists its store note, not the update check', (
      tester,
    ) async {
      await _pumpSettings(tester, installKind: InstallKind.store);

      await tester.enterText(find.byKey(searchField), 'update');
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('settings-search-result-updates.store')),
        findsOneWidget,
      );
      // The Updates section a store copy shows has neither row, so the search
      // must not offer them.
      expect(
        find.byKey(const ValueKey('settings-search-result-updates.checkNow')),
        findsNothing,
      );
      expect(
        find.byKey(
          const ValueKey('settings-search-result-updates.betaChannel'),
        ),
        findsNothing,
      );
    });

    testWidgets('Device Sync\'s store rows are offered only while this device '
        'is connected', (tester) async {
      final harness = await _pumpSettings(tester);
      final controller = SyncScope.of(
        tester.element(find.byType(SettingsScreen)),
      );
      const disconnect = ValueKey(
        'settings-search-result-deviceSync.disconnect',
      );

      await tester.enterText(find.byKey(searchField), 'disconnect');
      await tester.pumpAndSettle();
      // Not connected: Device Sync has no such row, so it is not offered.
      expect(find.byKey(disconnect), findsNothing);

      await harness.repos.settings.set('sync_id', 'alpha-bravo-charlie-delta');
      await harness.repos.settings.set(
        'sync_endpoint',
        'https://sync.example.test/',
      );
      await harness.repos.settings.set('sync_device_id', 'this_device');
      await controller.setEnabled(true);
      await controller.load();
      await tester.pumpAndSettle();

      // Connected: the results follow the state while the query stays typed.
      expect(find.byKey(disconnect), findsOneWidget);

      // And choosing it, on a window too short to show the row at first,
      // brings the row near the foot of the page into view.
      await tester.binding.setSurfaceSize(const Size(1000, 420));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(disconnect));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('sync-disconnect')).hitTestable(),
        findsOneWidget,
      );
      // The row was below the fold: choosing it scrolled the page.
      final page = find
          .descendant(
            of: find.byType(DeviceSyncSection),
            matching: find.byType(Scrollable),
          )
          .first;
      expect(
        tester.state<ScrollableState>(page).position.pixels,
        greaterThan(0),
      );
    });

    testWidgets('the custom date pattern is not offered while Date format is '
        'not Custom', (tester) async {
      // The harness has no DateFormatScope, so Date format reads as System,
      // where the General section does not show the pattern field.
      await _pumpSettings(tester);

      await tester.enterText(find.byKey(searchField), 'pattern');
      await tester.pumpAndSettle();

      expect(
        find.byKey(
          const ValueKey('settings-search-result-general.customDatePattern'),
        ),
        findsNothing,
      );
    });

    testWidgets('every result opens its row on screen, opening the groups '
        'around it', (tester) async {
      // A short window, so most rows start below the fold or inside a group
      // that starts closed (Defaults' Program and Authoring groups, and every
      // Experimental group, whose features are off here).
      await _pumpSettings(tester, surfaceSize: const Size(1000, 700));
      final l10n = AppLocalizations.of(
        tester.element(find.byType(SettingsScreen)),
      );
      final sidebarEdge = tester
          .getTopRight(find.byKey(const ValueKey('settings-nav-general')))
          .dx;
      final missed = <String>[];
      var opened = 0;
      for (final entry in settingsSearchIndex) {
        final label = entry.label(l10n);
        await tester.enterText(find.byKey(searchField), label);
        await tester.pumpAndSettle();
        final result = find.byKey(
          ValueKey('settings-search-result-${entry.id}'),
        );
        // Rows this harness's state does not show (a connected device, an
        // update found) are not offered, which other tests pin.
        if (!entry.isVisible(tester.element(find.byType(SettingsScreen)))) {
          expect(result, findsNothing, reason: entry.id);
          continue;
        }
        await tester.scrollUntilVisible(
          result,
          100,
          scrollable: find
              .ancestor(of: result, matching: find.byType(Scrollable))
              .first,
        );
        await tester.tap(result);
        opened++;
        // Wait on the row itself, with a frame deadline: Diagnostics reads
        // the real crash log, which never completes under fake async, so its
        // spinner keeps the tree from settling. Until the results list is
        // gone, its own row for this entry would match.
        // A text field's title is its floating label, which a hit test at
        // its centre reaches as the field: probe the field instead.
        bool shownInPane(Element row) {
          final self = find.byElementPredicate((e) => e == row);
          final field = find.ancestor(
            of: self,
            matching: find.byType(TextField),
          );
          final probe = field.evaluate().isEmpty ? self : field.first;
          return probe.hitTestable().evaluate().isNotEmpty &&
              tester.getCenter(probe).dx > sidebarEdge;
        }

        // The row itself: by its key where its title is not unique in the
        // pane (the next test holds every other title to one match).
        final rowKey = entry.rowKey;
        final target = rowKey == null
            ? find.text(label)
            : find.byKey(ValueKey(rowKey));
        Iterable<Element> inPane() => target.evaluate().where(shownInPane);
        for (
          var frame = 0;
          frame < 300 && (result.evaluate().isNotEmpty || inPane().isEmpty);
          frame++
        ) {
          await tester.pump(const Duration(milliseconds: 50));
        }
        // Let any expansion or scroll animation finish, then judge where the
        // row came to rest: on screen, and still there a second later, so a
        // reveal still sweeping the pane does not pass by chance.
        Rect? rest() {
          final rows = inPane().toList();
          return rows.length == 1
              ? tester.getRect(find.byElementPredicate((e) => e == rows.single))
              : null;
        }

        for (var frame = 0; frame < 20; frame++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
        final settled = rest();
        for (var frame = 0; frame < 20; frame++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
        if (settled == null || rest() != settled) missed.add(entry.id);
        // Each group listed is one the row really sits in (or heads).
        for (final group in entry.groups) {
          final around = find.ancestor(
            of: target,
            matching: find.byKey(ValueKey(group)),
            // A heading row lists its own group last.
            matchRoot: true,
          );
          if (around.evaluate().isEmpty) missed.add('${entry.id} ($group)');
        }
      }
      expect(opened, greaterThan(100), reason: 'the loop chose few results');
      expect(
        missed,
        isEmpty,
        reason: 'choosing these results left their row off screen',
      );
    });

    testWidgets('every result names one row in its pane, with every group '
        'open', (tester) async {
      // The reveal stops at the first row it finds by the result's title, so
      // a title that a pane shows twice (a share field named like a card
      // field, a switch under a heading of the same name) would land on the
      // wrong row while the test above still saw the label on screen. A pane
      // taller than any section builds all of its rows at once.
      await _pumpSettings(tester, surfaceSize: const Size(1000, 40000));
      final l10n = AppLocalizations.of(
        tester.element(find.byType(SettingsScreen)),
      );
      final sidebarEdge = tester
          .getTopRight(find.byKey(const ValueKey('settings-nav-general')))
          .dx;
      // Diagnostics' spinner never settles under fake async: pump frames.
      Future<void> pumpFrames() async {
        for (var frame = 0; frame < 10; frame++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
      }

      final ambiguous = <String>[];
      var checked = 0;
      for (final section in SettingsSection.values) {
        await tester.tap(find.byKey(ValueKey('settings-nav-${section.name}')));
        await pumpFrames();
        // Open every group, then the groups those reveal.
        for (var pass = 0; pass < 5; pass++) {
          var opened = false;
          for (final group in find.byType(Expansible).evaluate().toList()) {
            group.visitChildElements((child) {
              final controller = ExpansibleController.maybeOf(child);
              if (controller != null && !controller.isExpanded) {
                controller.expand();
                opened = true;
              }
            });
          }
          if (!opened) break;
          await pumpFrames();
        }
        final screen = tester.element(find.byType(SettingsScreen));
        for (final entry in settingsSearchIndex) {
          if (entry.section != section || !entry.isVisible(screen)) continue;
          final rowKey = entry.rowKey;
          final matches = rowKey == null
              ? find.text(entry.label(l10n))
              : find.byKey(ValueKey(rowKey));
          final inPane = matches.evaluate().where(
            (row) =>
                tester.getTopLeft(find.byElementPredicate((e) => e == row)).dx >
                sidebarEdge,
          );
          checked++;
          if (inPane.length != 1) {
            ambiguous.add('${entry.id} (${inPane.length} matches)');
          }
        }
      }
      expect(checked, greaterThan(100), reason: 'the loop checked few rows');
      expect(
        ambiguous,
        isEmpty,
        reason:
            'these results do not name exactly one row in their pane: give '
            'each a rowKey',
      );
    });

    testWidgets('on the narrow layout a result opens its section page at the '
        'row, inside its group', (tester) async {
      await _pumpSettings(tester, surfaceSize: const Size(500, 800));

      await tester.enterText(find.byKey(searchField), 'Reset database');
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(
          const ValueKey(
            'settings-search-result-experimental.developerResetDatabase',
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Developer options starts closed and sits at the end of Experimental.
      expect(find.text('Reset database').hitTestable(), findsOneWidget);
    });

    testWidgets('a copy that updates itself lists the check and the beta '
        'channel, not the store note', (tester) async {
      await _pumpSettings(tester, installKind: InstallKind.standard);

      await tester.enterText(find.byKey(searchField), 'update');
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('settings-search-result-updates.checkNow')),
        findsOneWidget,
      );
      expect(
        find.byKey(
          const ValueKey('settings-search-result-updates.betaChannel'),
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('settings-search-result-updates.store')),
        findsNothing,
      );
    });
  });

  // #3157 F-05 (maintainer, option a): no two results of one query read alike.
  group('SettingsScreen — search results read apart', () {
    const searchField = ValueKey('settings-search');

    for (final locale in AppLocalizations.supportedLocales) {
      testWidgets('no two results of a query read alike, by text or by '
          'screen-reader label (${locale.languageCode})', (tester) async {
        await _pumpSettings(
          tester,
          surfaceSize: const Size(1000, 12000),
          locale: locale,
        );
        final semantics = tester.ensureSemantics();
        final l10n = AppLocalizations.of(
          tester.element(find.byType(SettingsScreen)),
        );
        // A section's name matches every setting in it, so one query per
        // section puts every pair of settings that can share a query on screen
        // together. The labels are the ones the index holds twice or more in a
        // section: the queries a caller types to look for such a setting.
        final labelsInSection = <String, Set<String>>{};
        for (final entry in settingsSearchIndex) {
          final key = '${entry.section.name}|${entry.label(l10n)}';
          labelsInSection.putIfAbsent(key, () => {}).add(entry.id);
        }
        final queries = <String>{
          for (final section in SettingsSection.values)
            settingsSectionLabelOf(l10n, section),
          for (final e in labelsInSection.entries)
            if (e.value.length > 1) e.key.split('|').last,
        };
        final collisions = <String>[];
        for (final query in queries) {
          await tester.enterText(find.byKey(searchField), query);
          await tester.pumpAndSettle();
          final reads = <String, List<String>>{};
          for (final result
              in find
                  .byWidgetPredicate(
                    (w) =>
                        w.key is ValueKey<String> &&
                        (w.key! as ValueKey<String>).value.startsWith(
                          'settings-search-result-',
                        ),
                  )
                  .evaluate()) {
            final tile = result.widget as ListTile;
            final id = (tile.key! as ValueKey<String>).value.substring(
              'settings-search-result-'.length,
            );
            final shown =
                '${(tile.title! as Text).data} / '
                '${(tile.subtitle! as Text).data}';
            final spoken = tester
                .getSemantics(find.byWidget(tile))
                .getSemanticsData()
                .label;
            reads.putIfAbsent('text: $shown', () => []).add(id);
            reads.putIfAbsent('spoken: $spoken', () => []).add(id);
          }
          for (final e in reads.entries) {
            if (e.value.length > 1) {
              collisions.add(
                '${locale.languageCode} "$query": ${e.key} -> ${e.value}',
              );
            }
          }
        }
        expect(collisions, isEmpty);
        semantics.dispose();
      });
    }
  });

  group('SettingsScreen — search result subtitles at large text', () {
    const searchField = ValueKey('settings-search');
    for (final locale in [
      const Locale('en'),
      const Locale('fr'),
      const Locale('de'),
    ]) {
      for (final scale in [1.0, 2.0, 2.35, 2.76, 3.12]) {
        for (final width in [390.0, 1000.0]) {
          testWidgets(
            'group named in full and spoken without the arrow, 48 dp tall, no overflow '
            '(${locale.languageCode}, ${scale}x, $width dp)',
            (tester) async {
              await _pumpSettings(
                tester,
                surfaceSize: Size(width, 6000),
                locale: locale,
                textScale: scale,
              );
              final l10n = AppLocalizations.of(
                tester.element(find.byType(SettingsScreen)),
              );
              final semantics = tester.ensureSemantics();
              await tester.enterText(
                find.byKey(searchField),
                l10n.settingsGeneralLibraryAuthorsTitle,
              );
              await tester.pumpAndSettle();
              for (final id in [
                'collection.authors',
                'collection.cardAuthors',
                'collection.shareAuthors',
              ]) {
                final tile = find.byKey(ValueKey('settings-search-result-$id'));
                expect(tile, findsOneWidget, reason: id);
                expect(tester.getSize(tile).height, greaterThanOrEqualTo(48));
                final subtitle = find.descendant(
                  of: tile,
                  matching: find.textContaining('\u25B8'),
                );
                expect(subtitle, findsOneWidget, reason: id);
                // The subtitle has no line cap, so it wraps rather than clips: its
                // text is whole, and what a screen reader gets has no arrow.
                final spoken = tester.getSemantics(tile).label;
                expect(spoken, isNot(contains('\u25B8')), reason: id);
                expect(spoken, contains(', '), reason: id);
              }
              expect(tester.takeException(), isNull);
              semantics.dispose();
            },
          );
        }
      }
    }
  });

  // #3122 F22 (maintainer, option A): a result chosen with the keyboard moves
  // the keyboard focus to its setting; one chosen with a tap or click leaves
  // focus where it was.
  group('SettingsScreen — focus after a search result', () {
    const searchField = ValueKey('settings-search');

    /// Whether the keyboard focus is on the row titled [title].
    bool focusIsOn(WidgetTester tester, String title) {
      final focused = FocusManager.instance.primaryFocus;
      final row = find.text(title).hitTestable();
      if (focused == null || row.evaluate().isEmpty) return false;
      // A control, not a page's focus scope, whose rect would hold any row.
      if (focused is FocusScopeNode) return false;
      return focused.rect.contains(tester.getCenter(row.first)) &&
          focused.rect.height < 200;
    }

    bool searchHasFocus(WidgetTester tester) => tester
        .widget<TextField>(find.byKey(searchField, skipOffstage: false))
        .focusNode!
        .hasFocus;

    Future<void> chooseWithKeyboard(WidgetTester tester, String id) async {
      final result = find.byKey(ValueKey('settings-search-result-$id'));
      Focus.of(
        tester.element(
          find.descendant(of: result, matching: find.byType(Text)).first,
        ),
      ).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
    }

    for (final width in [1000.0, 390.0]) {
      testWidgets('Enter on a result moves focus to its setting at $width dp', (
        tester,
      ) async {
        await _pumpSettings(tester, surfaceSize: Size(width, 700));
        final l10n = AppLocalizations.of(
          tester.element(find.byType(SettingsScreen)),
        );
        await tester.tap(find.byKey(searchField));
        await tester.enterText(find.byKey(searchField), 'reduce motion');
        await tester.pumpAndSettle();
        await chooseWithKeyboard(tester, 'general.reduceMotion');

        expect(searchHasFocus(tester), isFalse);
        expect(
          focusIsOn(tester, l10n.settingsGeneralReduceMotionTitle),
          isTrue,
          reason: '${FocusManager.instance.primaryFocus}',
        );
      });
    }

    // A heading with no control of its own: focus widens from the heading,
    // and must land on a control at or below it, on screen, never on one
    // above it that the reveal scrolled away.
    // The row the reveal lands on: the heading, or the entry's keyed row.
    for (final (id, heading, rowKey)
        in <(String, String Function(AppLocalizations), String?)>[
          (
            'collection.savedSearches',
            (l) => l.settingsSavedSearchesHeader,
            null,
          ),
          ('program.matrixColumns', (l) => l.settingsMatrixColumnsHeader, null),
          (
            'collection.figureCounts',
            (l) => l.settingsFigureCountFormatHeader,
            'collection-figure-count-contra',
          ),
          ('appearance.theme', (l) => l.settingsAppearanceThemeHeader, null),
          ('dialect.library', (l) => l.settingsDialectHeader, null),
        ]) {
      testWidgets('Enter on the heading result $id focuses a control at or '
          'below it', (tester) async {
        await _pumpSettings(tester, surfaceSize: const Size(1000, 600));
        final l10n = AppLocalizations.of(
          tester.element(find.byType(SettingsScreen)),
        );
        await tester.enterText(find.byKey(searchField), heading(l10n));
        await tester.pumpAndSettle();
        await chooseWithKeyboard(tester, id);

        // Where the pane shows no control at or below the heading (no saved
        // searches yet), focus stays in Search rather than going unseen.
        if (searchHasFocus(tester)) {
          expect(id, 'collection.savedSearches');
          return;
        }
        final focused = FocusManager.instance.primaryFocus!;
        expect(focused, isNot(isA<FocusScopeNode>()));
        final title = rowKey != null
            ? find.byKey(ValueKey(rowKey))
            : find.text(heading(l10n)).hitTestable();
        expect(title, findsWidgets);
        final top = tester.getRect(title.last).top;
        expect(
          focused.rect.bottom,
          greaterThan(top),
          reason: 'focus ${focused.rect} is above the heading at $top',
        );
        expect(focused.rect.top, greaterThanOrEqualTo(0));
        expect(focused.rect.bottom, lessThanOrEqualTo(600));
      });
    }

    testWidgets('Enter on a result far down a section moves focus there', (
      tester,
    ) async {
      await _pumpSettings(tester, surfaceSize: const Size(1000, 600));
      final l10n = AppLocalizations.of(
        tester.element(find.byType(SettingsScreen)),
      );
      await tester.enterText(
        find.byKey(searchField),
        l10n.settingsGeneralSoftDeleteRetentionTitle,
      );
      await tester.pumpAndSettle();
      await chooseWithKeyboard(tester, 'general.deletedItemsRetention');

      expect(searchHasFocus(tester), isFalse);
      expect(FocusManager.instance.primaryFocus, isNot(isA<FocusScopeNode>()));
      // The row's control is its dropdown, beside the title.
      final dropdown = tester.getRect(
        find.byKey(const ValueKey('general-soft-delete-retention')),
      );
      expect(
        dropdown.contains(FocusManager.instance.primaryFocus!.rect.center),
        isTrue,
        reason: '${FocusManager.instance.primaryFocus} outside $dropdown',
      );
    });

    testWidgets('a tapped result leaves focus in Search', (tester) async {
      await _pumpSettings(tester, surfaceSize: const Size(1000, 700));
      final l10n = AppLocalizations.of(
        tester.element(find.byType(SettingsScreen)),
      );
      await tester.tap(find.byKey(searchField));
      await tester.enterText(find.byKey(searchField), 'reduce motion');
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(
          const ValueKey('settings-search-result-general.reduceMotion'),
        ),
      );
      await tester.pumpAndSettle();

      expect(searchHasFocus(tester), isTrue);
      expect(focusIsOn(tester, l10n.settingsGeneralReduceMotionTitle), isFalse);
    });

    testWidgets('"gents" and "ladies" find the dialect list and are never '
        'shown', (tester) async {
      await _pumpSettings(tester, surfaceSize: const Size(1000, 700));
      final l10n = AppLocalizations.of(
        tester.element(find.byType(SettingsScreen)),
      );
      final hidden = find.textContaining(
        RegExp(r'\b(gents?|gentlemen|ladies)\b', caseSensitive: false),
      );
      for (final query in ['gents', 'ladies']) {
        await tester.enterText(find.byKey(searchField), query);
        await tester.pumpAndSettle();
        final result = find.byKey(
          const ValueKey('settings-search-result-dialect.library'),
        );
        expect(result, findsOneWidget, reason: query);
        expect(
          find.descendant(
            of: result,
            matching: find.text(l10n.settingsDialectHeader),
          ),
          findsOneWidget,
        );
        // The query is in the search box; nothing else reads it.
        expect(
          hidden,
          findsNWidgets(1),
          reason: 'only the search field holds "$query"',
        );
        await tester.tap(result);
        await tester.pumpAndSettle();
        expect(hidden, findsNothing, reason: query);
        expect(find.text(l10n.settingsDialectHeader), findsWidgets);
      }
    });
  });
}

/// Records the `source` of every logged caught error.
class _RecordingSink implements CrashLogSink {
  final List<String> sources = [];

  @override
  void record(Object error, StackTrace? stack, {required String source}) =>
      sources.add(source);
}
