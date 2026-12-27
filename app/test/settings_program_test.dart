import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_app/src/widgets/app_dropdown_field.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/app_theme_scope.dart';
import 'package:compendium_app/src/data/custom_themes_controller.dart';
import 'package:compendium_app/src/data/custom_themes_scope.dart';
import 'package:compendium_app/src/data/event_rules_scope.dart';
import 'package:compendium_app/src/screens/settings/event_rules_screen.dart';
import 'package:compendium_app/src/data/matrix_collision_mode_scope.dart';
import 'package:compendium_app/src/data/program_auto_commit_scope.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/data/require_event_date_for_history_scope.dart';
import 'package:compendium_app/src/data/require_performed_for_history_scope.dart';
import 'package:compendium_app/src/data/mark_all_sets_status_scope.dart';
import 'package:compendium_app/src/data/set_list_share_scope.dart';
import 'package:compendium_app/src/data/repeated_dance_scope.dart';
import 'package:compendium_app/src/data/show_performed_toggles_scope.dart';
import 'package:compendium_app/src/data/show_program_pay_scope.dart';
import 'package:compendium_app/src/data/track_history_for_all_callers_scope.dart';
import 'package:compendium_app/src/data/venue_call_count_scope.dart';
import 'package:compendium_app/src/data/venue_entity_mode_scope.dart';
import 'package:compendium_app/src/screens/settings_screen.dart';
import 'package:compendium_app/src/screens/settings/matrix_column_editor_screen.dart';

import 'support/finders.dart';
import 'support/test_repositories.dart';
import 'support/tracking_settings.dart';
import 'support/l10n_harness.dart';
import 'support/screen_size.dart';
import 'support/text_scale.dart';

/// Pumps the [SettingsScreen] and opens the Program section, wiring every scope
/// the Program pane reads (venues, matrix-collision, and the two calling-history
/// notifiers). The Program section is where issue #935 relocated these controls
/// from General; later phases attach the matrix column editor here.
Future<ValueNotifier<bool>> _pumpProgram(
  WidgetTester tester,
  CompendiumRepositories repos, {
  bool initialExactBeatCollision = true,
  bool initialAutoCommit = false,
  Size surface = const Size(1200, 2000),
  double textScale = 1,
  void Function(ValueNotifier<bool> autoCommit, ValueNotifier<int> venueCalls)?
  onScopeNotifiers,
  ValueNotifier<bool>? requireEventDate,
  ValueNotifier<bool>? eventRules,
}) async {
  await setScreenSize(tester, surface);

  final dialect = ValueNotifier<Dialect>(Dialect.larksRobins);
  final theme = ValueNotifier<AppThemeSelection>(AppThemeSelection.system);
  final venueMode = ValueNotifier<bool>(false);
  final exactBeatCollision = ValueNotifier<bool>(initialExactBeatCollision);
  final requirePerformed = ValueNotifier<bool>(false);
  final eventDate = requireEventDate ?? ValueNotifier<bool>(false);
  if (requireEventDate == null) addTearDown(eventDate.dispose);
  final trackAllCallers = ValueNotifier<bool>(false);
  final showPerformedToggles = ValueNotifier<bool>(true);
  final showProgramPay = ValueNotifier<bool>(true);
  final repeatedDances = ValueNotifier(RepeatedDanceHandling.ask);
  final markAllSetsStatus = ValueNotifier<bool>(true);
  final shareTitle = ValueNotifier<bool>(true);
  final shareCallerBand = ValueNotifier<bool>(true);
  final shareDateVenue = ValueNotifier<bool>(true);
  final autoCommit = ValueNotifier<bool>(initialAutoCommit);
  final venueCalls = ValueNotifier<int>(kVenueCallCountDefault);
  onScopeNotifiers?.call(autoCommit, venueCalls);
  addTearDown(venueCalls.dispose);
  final customThemes = CustomThemesController(repos.settings);
  await customThemes.load();
  addTearDown(dialect.dispose);
  addTearDown(theme.dispose);
  addTearDown(venueMode.dispose);
  addTearDown(exactBeatCollision.dispose);
  addTearDown(requirePerformed.dispose);
  addTearDown(trackAllCallers.dispose);
  addTearDown(showPerformedToggles.dispose);
  addTearDown(showProgramPay.dispose);
  addTearDown(repeatedDances.dispose);
  addTearDown(markAllSetsStatus.dispose);
  addTearDown(shareTitle.dispose);
  addTearDown(shareCallerBand.dispose);
  addTearDown(shareDateVenue.dispose);
  addTearDown(autoCommit.dispose);
  addTearDown(customThemes.dispose);

  await tester.pumpWidget(
    TrackingScopes(
      child: MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        builder: (context, child) => RepositoriesScope(
          repositories: repos,
          child: AppThemeScope(
            notifier: theme,
            child: CustomThemesScope(
              controller: customThemes,
              child: ActiveDialectScope(
                notifier: dialect,
                child: VenueEntityModeScope(
                  notifier: venueMode,
                  child: MatrixCollisionModeScope(
                    notifier: exactBeatCollision,
                    child: RequirePerformedForHistoryScope(
                      notifier: requirePerformed,
                      child: RequireEventDateForHistoryScope(
                        notifier: eventDate,
                        child: TrackHistoryForAllCallersScope(
                          notifier: trackAllCallers,
                          child: ProgramAutoCommitScope(
                            notifier: autoCommit,
                            child: VenueCallCountScope(
                              notifier: venueCalls,
                              child:
                                  (textScaleBuilder(
                                    textScale,
                                  )?.call(context, child)) ??
                                  child!,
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
        home: EventRulesEnabledScope(
          notifier: eventRules ?? ValueNotifier(false),
          child: ShowPerformedTogglesScope(
            notifier: showPerformedToggles,
            child: MarkAllSetsStatusScope(
              notifier: markAllSetsStatus,
              child: ShareSetListTitleScope(
                notifier: shareTitle,
                child: ShareSetListCallerBandScope(
                  notifier: shareCallerBand,
                  child: ShareSetListDateVenueScope(
                    notifier: shareDateVenue,
                    child: ShowProgramPayScope(
                      notifier: showProgramPay,
                      child: RepeatedDanceScope(
                        notifier: repeatedDances,
                        child: const SettingsScreen(),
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
  await tester.pumpAndSettle();

  await tester.tap(find.byKey(const ValueKey('settings-nav-program')));
  await tester.pumpAndSettle();
  return exactBeatCollision;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Manage rules is linked from Program only while Event rules is '
      'on, and the switch itself is not here (#2340)', (tester) async {
    final repos = openTestRepositories();
    final eventRules = ValueNotifier(false);
    addTearDown(eventRules.dispose);
    await _pumpProgram(tester, repos, eventRules: eventRules);
    final link = find.byKey(const ValueKey('program-manage-event-rules'));
    expect(link, findsNothing);
    expect(
      find.byKey(const ValueKey('experimental-event-rules')),
      findsNothing,
    );

    eventRules.value = true;
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      link,
      200,
      scrollable: verticalScrollable(),
    );
    expect(find.text('Manage rules'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('experimental-event-rules')),
      findsNothing,
    );
    await tester.tap(link);
    await tester.pumpAndSettle();
    expect(find.byType(EventRulesScreen), findsOneWidget);
  });

  testWidgets('Program venue call count survives 360 dp wide at 1.3x text', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await _pumpProgram(
      tester,
      repos,
      surface: const Size(360, 1400),
      textScale: 1.3,
    );
    expect(tester.takeException(), isNull);
    for (final key in const ['program-venue-call-count']) {
      await tester.scrollUntilVisible(
        find.byKey(ValueKey(key)),
        200,
        scrollable: verticalScrollable(),
        // #3116 moved this row below the dating settings, past the default
        // 50 steps at this width and text size.
        maxScrolls: 200,
      );
      await tester.pumpAndSettle();
      // A dropdown inside a ListTile's trailing slot cannot wrap.
      expect(
        find.descendant(
          of: find.byType(ListTile),
          matching: find.byKey(ValueKey(key)),
        ),
        findsNothing,
        reason: key,
      );
      final box = tester.getRect(find.byKey(ValueKey(key)));
      expect(box.left, greaterThanOrEqualTo(0), reason: key);
      expect(box.right, lessThanOrEqualTo(360), reason: key);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('Program pane renders all four relocated subsections', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await _pumpProgram(tester, repos);

    // Venues
    expect(
      find.byKey(const ValueKey('general-venue-entity-mode')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('general-manage-venues')), findsOneWidget);
    // Programs (matrix collision)
    expect(
      find.byKey(const ValueKey('general-matrix-exact-beat-collision')),
      findsOneWidget,
    );
    // Performance (auto-size)
    expect(
      find.byKey(const ValueKey('settings-auto-size-perform')),
      findsOneWidget,
    );
    // Calling history (below the fold: the list builds lazily)
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('general-track-history-for-all-callers')),
      200,
      scrollable: verticalScrollable(),
    );
    expect(
      find.byKey(const ValueKey('general-require-performed-for-history')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('general-track-history-for-all-callers')),
      findsOneWidget,
    );
    // Controls on a program sit last among the calling history groups
    // (#3116).
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('general-show-performed-toggles')),
      200,
      scrollable: verticalScrollable(),
    );
    expect(
      find.byKey(const ValueKey('general-show-performed-toggles')),
      findsOneWidget,
    );
  });

  testWidgets('Repeated dances shows its choice, and another persists', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await _pumpProgram(tester, repos);
    final menu = find.byKey(const ValueKey('program-repeated-dances'));
    await tester.scrollUntilVisible(
      menu,
      200,
      scrollable: verticalScrollable(),
    );
    expect(
      find.descendant(of: menu, matching: find.text('Ask first')),
      findsWidgets,
    );
    await tester.tap(menu);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark in the list').last);
    await tester.pumpAndSettle();
    expect(await repos.settings.get(kRepeatedDanceHandlingKey), 'mark');
    expect(
      RepeatedDanceScope.of(tester.element(menu)),
      RepeatedDanceHandling.mark,
    );
  });

  testWidgets('"Show mark-performed toggles" defaults on, and flipping it '
      'persists', (tester) async {
    final repos = openTestRepositories();
    await _pumpProgram(tester, repos);

    final tile = find.byKey(const ValueKey('general-show-performed-toggles'));
    await tester.scrollUntilVisible(
      tile,
      200,
      scrollable: verticalScrollable(),
    );
    expect(tester.widget<SwitchListTile>(tile).value, isTrue);
    expect(find.text('Show mark-performed toggles'), findsOneWidget);

    await tester.tap(tile);
    await tester.pumpAndSettle();

    expect(tester.widget<SwitchListTile>(tile).value, isFalse);
    expect(await repos.settings.get(kShowPerformedTogglesKey), isFalse);
  });

  testWidgets('"Show pay" defaults on, and flipping it persists without '
      'writing any program (#2355)', (tester) async {
    final repos = openTestRepositories();
    final created = DateTime.utc(2026, 1, 1);
    await repos.programs.create(
      Program(
        id: 'p1',
        title: 'Night',
        payMinorUnits: 25000,
        payCurrency: 'USD',
        createdAt: created,
        updatedAt: created,
      ),
    );
    Future<List<(String, DateTime, int?, String?)>> programs() async => [
      for (final p in await repos.programs.listAll(includeDeleted: true))
        (p.id, p.updatedAt, p.payMinorUnits, p.payCurrency),
    ];
    final before = await programs();
    expect(before, hasLength(1));
    await _pumpProgram(tester, repos);

    final tile = find.byKey(const ValueKey('settings-show-program-pay'));
    await tester.scrollUntilVisible(
      tile,
      200,
      scrollable: verticalScrollable(),
    );
    expect(tester.widget<SwitchListTile>(tile).value, isTrue);
    expect(find.text('Show pay'), findsOneWidget);

    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(tile).value, isFalse);
    expect(await repos.settings.get(kShowProgramPayKey), isFalse);
    expect(await programs(), before);

    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(await repos.settings.get(kShowProgramPayKey), isTrue);
    expect(await programs(), before);
  });

  testWidgets('the four tracking toggles show their defaults and persist', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await _pumpProgram(tester, repos);

    final defaults = {
      'general-recency-require-event-date': (true, kRecencyRequireEventDateKey),
      'general-recency-require-performed': (false, kRecencyRequirePerformedKey),
      'general-history-order-ignore-undated': (
        false,
        kHistoryOrderIgnoreUndatedKey,
      ),
      'general-history-order-ignore-unperformed': (
        false,
        kHistoryOrderIgnoreUnperformedKey,
      ),
    };
    for (final entry in defaults.entries) {
      final (initial, settingKey) = entry.value;
      final tile = find.byKey(ValueKey(entry.key));
      await tester.scrollUntilVisible(
        tile,
        200,
        scrollable: verticalScrollable(),
      );
      await tester.ensureVisible(tile);
      await tester.pumpAndSettle();
      expect(
        tester.widget<SwitchListTile>(tile).value,
        initial,
        reason: entry.key,
      );
      // Nothing is stored until the caller flips it.
      expect(await repos.settings.get(settingKey), isNull, reason: entry.key);
      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(tile).value, !initial);
      expect(await repos.settings.get(settingKey), !initial);
    }
    // The descriptions say the new rows never change the counts.
    expect(find.textContaining('never the counts'), findsWidgets);
  });

  testWidgets('"Mark all performed sets the status" defaults on, and '
      'flipping it persists', (tester) async {
    final repos = openTestRepositories();
    await _pumpProgram(tester, repos);

    final tile = find.byKey(const ValueKey('general-mark-all-sets-status'));
    await tester.scrollUntilVisible(
      tile,
      200,
      scrollable: verticalScrollable(),
    );
    // The search bar shortens the pane, so this row starts below the viewport:
    // the scroll `ensureVisible` starts has to settle before the tap lands.
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(tile).value, isTrue);
    expect(find.text('Mark all performed sets the status'), findsOneWidget);

    await tester.tap(tile);
    await tester.pumpAndSettle();

    expect(tester.widget<SwitchListTile>(tile).value, isFalse);
    expect(await repos.settings.get(kMarkAllSetsStatusKey), isFalse);
  });

  testWidgets('Sharing toggles default on, are labelled, and each persists '
      'its own key', (tester) async {
    final repos = openTestRepositories();
    await _pumpProgram(tester, repos);

    // Sharing sits under Programs, above Performance.
    expect(find.text('Sharing'), findsOneWidget);
    for (final (key, label, storeKey) in [
      (
        'settings-share-set-list-title',
        'Include program title when sharing a set list',
        kShareSetListIncludeTitleKey,
      ),
      (
        'settings-share-set-list-caller-band',
        'Include caller and band when sharing a set list',
        kShareSetListIncludeCallerBandKey,
      ),
      (
        'settings-share-set-list-date-venue',
        'Include date, times and venue when sharing a set list',
        kShareSetListIncludeDateVenueKey,
      ),
    ]) {
      final tile = find.byKey(ValueKey(key));
      await tester.scrollUntilVisible(
        tile,
        200,
        scrollable: verticalScrollable(),
      );
      expect(tester.widget<SwitchListTile>(tile).value, isTrue);
      expect(find.text(label), findsOneWidget);
      expect(await repos.settings.get(storeKey), isNull);

      await tester.tap(tile);
      await tester.pumpAndSettle();

      expect(tester.widget<SwitchListTile>(tile).value, isFalse);
      expect(await repos.settings.get(storeKey), isFalse);
    }
  });

  testWidgets('matrix-columns entry point opens the editor screen', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await _pumpProgram(tester, repos);

    final entry = find.byKey(
      const ValueKey('program-configure-matrix-columns'),
    );
    expect(entry, findsOneWidget);
    await tester.ensureVisible(entry);
    await tester.tap(entry);
    await tester.pumpAndSettle();

    expect(find.byType(MatrixColumnEditorScreen), findsOneWidget);
  });

  testWidgets('auto-size Perform toggle defaults on and is AT-reachable', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final repos = openTestRepositories();

    await _pumpProgram(tester, repos);

    final toggle = find.byKey(const ValueKey('settings-auto-size-perform'));
    expect(toggle, findsOneWidget);
    expect(
      tester.widget<SwitchListTile>(toggle).value,
      isTrue,
      reason: 'auto-size defaults on (ROADMAP G.1)',
    );
    // The switch is reachable and toggleable by assistive tech.
    expect(
      tester.getSemantics(
        find.descendant(of: toggle, matching: find.byType(Switch)),
      ),
      isSemantics(
        hasToggledState: true,
        isToggled: true,
        hasTapAction: true,
        isEnabled: true,
      ),
    );

    handle.dispose();
  });

  testWidgets(
    'individual Perform timer toggle defaults on, is accessible, and persists',
    (tester) async {
      final handle = tester.ensureSemantics();
      final repos = openTestRepositories();

      await _pumpProgram(tester, repos);

      final toggle = find.byKey(
        const ValueKey('settings-show-individual-perform-timer'),
      );

      expect(toggle, findsOneWidget);
      expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
      expect(
        tester.getSemantics(
          find.descendant(of: toggle, matching: find.byType(Switch)),
        ),
        isSemantics(
          hasToggledState: true,
          isToggled: true,
          hasTapAction: true,
          isEnabled: true,
        ),
      );

      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
      expect(await repos.settings.get(kShowIndividualPerformTimerKey), isFalse);

      handle.dispose();
    },
  );

  testWidgets(
    'confirm-before-leaving-Perform toggle defaults on, is accessible, and '
    'persists',
    (tester) async {
      final handle = tester.ensureSemantics();
      final repos = openTestRepositories();

      await _pumpProgram(tester, repos);

      final toggle = find.byKey(
        const ValueKey('settings-confirm-perform-exit'),
      );

      expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
      expect(find.text('Confirm before leaving Perform mode'), findsOneWidget);
      expect(
        tester.getSemantics(
          find.descendant(of: toggle, matching: find.byType(Switch)),
        ),
        isSemantics(
          hasToggledState: true,
          isToggled: true,
          hasTapAction: true,
          isEnabled: true,
        ),
      );

      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
      expect(await repos.settings.get(kConfirmPerformExitKey), isFalse);

      handle.dispose();
    },
  );

  testWidgets('confirm-before-leaving-Perform toggle shows a stored off', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.settings.set(kConfirmPerformExitKey, false);

    await _pumpProgram(tester, repos);

    final toggle = find.byKey(const ValueKey('settings-confirm-perform-exit'));
    expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
  });

  testWidgets(
    'program caller notes toggle defaults on, is accessible, and persists',
    (tester) async {
      final handle = tester.ensureSemantics();
      final repos = openTestRepositories();

      await _pumpProgram(tester, repos);

      final toggle = find.byKey(
        const ValueKey('settings-show-program-slot-caller-notes'),
      );
      expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
      expect(
        tester.getSemantics(
          find.descendant(of: toggle, matching: find.byType(Switch)),
        ),
        isSemantics(
          hasToggledState: true,
          isToggled: true,
          hasTapAction: true,
          isEnabled: true,
        ),
      );

      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(await repos.settings.get(kShowProgramSlotCallerNotesKey), isFalse);
      handle.dispose();
    },
  );

  testWidgets('program auto-commit toggle defaults off and is AT-reachable', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final repos = openTestRepositories();

    await _pumpProgram(tester, repos);

    final toggle = find.byKey(
      const ValueKey('settings-auto-commit-program-changes'),
    );
    expect(toggle, findsOneWidget);
    expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
    expect(
      tester.getSemantics(
        find.descendant(of: toggle, matching: find.byType(Switch)),
      ),
      isSemantics(
        hasToggledState: true,
        isToggled: false,
        hasTapAction: true,
        isEnabled: true,
      ),
    );

    handle.dispose();
  });

  testWidgets('Program section reflects a restored auto-commit and venue call '
      'count without reopening', (tester) async {
    final repos = openTestRepositories();
    late ValueNotifier<bool> autoCommit;
    late ValueNotifier<int> venueCalls;
    await _pumpProgram(
      tester,
      repos,
      onScopeNotifiers: (a, v) {
        autoCommit = a;
        venueCalls = v;
      },
    );
    final toggle = find.byKey(
      const ValueKey('settings-auto-commit-program-changes'),
    );
    final dropdown = find.byKey(const ValueKey('program-venue-call-count'));
    // Read the toggle before scrolling down: the list builds lazily, and with
    // the search bar above the panes the dropdown is far enough below it that
    // the toggle leaves the built range on the way.
    expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
    await tester.scrollUntilVisible(
      dropdown,
      200,
      scrollable: verticalScrollable(),
    );
    expect(
      tester.widget<AppDropdownField<int>>(dropdown).initialValue,
      kVenueCallCountDefault,
    );

    // What `reloadFromSettings` does after a restore: the live notifiers change.
    autoCommit.value = true;
    venueCalls.value = 8;
    await tester.pumpAndSettle();

    expect(tester.widget<AppDropdownField<int>>(dropdown).initialValue, 8);
    // The list builds lazily and the tracking rows below the dropdown lengthen
    // it, so bring the toggle back into view before reading it.
    await tester.scrollUntilVisible(
      toggle,
      -200,
      scrollable: verticalScrollable(),
    );
    expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
  });

  testWidgets('toggling program auto-commit persists the setting', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await _pumpProgram(tester, repos);

    await tester.tap(
      find.byKey(const ValueKey('settings-auto-commit-program-changes')),
    );
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<SwitchListTile>(
            find.byKey(const ValueKey('settings-auto-commit-program-changes')),
          )
          .value,
      isTrue,
    );
    expect(await repos.settings.get(kAutoCommitProgramChangesKey), isTrue);
  });

  testWidgets('Require an event date defaults off; toggling it flips the live '
      'scope and persists the setting (F6)', (tester) async {
    final repos = openTestRepositories();
    final requireEventDate = ValueNotifier<bool>(false);
    addTearDown(requireEventDate.dispose);
    await _pumpProgram(tester, repos, requireEventDate: requireEventDate);

    final toggle = find.byKey(
      const ValueKey('general-require-event-date-for-history'),
    );
    await tester.scrollUntilVisible(
      toggle,
      200,
      scrollable: verticalScrollable(),
    );
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
    expect(
      find.text('Require an event date for calling history'),
      findsOneWidget,
    );

    await tester.tap(toggle);
    await tester.pumpAndSettle();

    expect(requireEventDate.value, isTrue);
    expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
    expect(await repos.settings.get(kRequireEventDateForHistoryKey), isTrue);

    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(requireEventDate.value, isFalse);
    expect(await repos.settings.get(kRequireEventDateForHistoryKey), isFalse);
  });

  testWidgets('toggling auto-size off persists the setting', (tester) async {
    final repos = openTestRepositories();

    await _pumpProgram(tester, repos);

    await tester.tap(find.byKey(const ValueKey('settings-auto-size-perform')));
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<SwitchListTile>(
            find.byKey(const ValueKey('settings-auto-size-perform')),
          )
          .value,
      isFalse,
    );
    expect(await repos.settings.get(kAutoSizePerformKey), isFalse);
  });

  testWidgets(
    'matrix-collision toggle still round-trips through its notifier',
    (tester) async {
      final repos = openTestRepositories();
      final notifier = await _pumpProgram(tester, repos);

      await tester.tap(
        find.byKey(const ValueKey('general-matrix-exact-beat-collision')),
      );
      await tester.pumpAndSettle();

      expect(
        tester
            .widget<SwitchListTile>(
              find.byKey(const ValueKey('general-matrix-exact-beat-collision')),
            )
            .value,
        isFalse,
      );
      expect(notifier.value, isFalse);
      expect(await repos.settings.get(kMatrixExactBeatCollisionKey), isFalse);
    },
  );
}
