import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/foundation.dart'
    show debugDefaultTargetPlatformOverride;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/app_theme_scope.dart';
import 'package:compendium_app/src/data/custom_themes_controller.dart';
import 'package:compendium_app/src/data/custom_themes_scope.dart';
import 'package:compendium_app/src/data/horizontal_top_nav_scope.dart';
import 'package:compendium_app/src/data/dance_side_panel_scope.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/data/set_list_color_coding_scope.dart';
import 'package:compendium_app/src/screens/settings_screen.dart';
import 'package:compendium_app/src/screens/tag_manager_screen.dart';

import 'package:compendium_app/l10n/app_localizations.dart';

import 'support/test_repositories.dart';
import 'support/l10n_harness.dart';

/// Pumps the [SettingsScreen] (Appearance is the default section) with the
/// scopes it depends on, including a [SetListColorCodingScope] seeded from
/// [initialColorCoding].
Future<ValueNotifier<bool>> _pumpAppearance(
  WidgetTester tester,
  CompendiumRepositories repos, {
  bool initialColorCoding = true,
  Locale? locale,
  ValueNotifier<bool>? horizontalTopNav,
  ValueNotifier<TopNavSize>? topNavSize,
  ValueNotifier<bool>? sidePanel,
}) async {
  await tester.binding.setSurfaceSize(const Size(1200, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));

  final dialect = ValueNotifier<Dialect>(Dialect.larksRobins);
  final theme = ValueNotifier<AppThemeSelection>(AppThemeSelection.system);
  final colorCoding = ValueNotifier<bool>(initialColorCoding);
  final topNav = horizontalTopNav ?? ValueNotifier<bool>(false);
  final customThemes = CustomThemesController(repos.settings);
  await customThemes.load();
  addTearDown(dialect.dispose);
  addTearDown(theme.dispose);
  addTearDown(colorCoding.dispose);
  if (horizontalTopNav == null) addTearDown(topNav.dispose);
  final navSize = topNavSize ?? ValueNotifier<TopNavSize>(TopNavSize.full);
  if (topNavSize == null) addTearDown(navSize.dispose);
  addTearDown(customThemes.dispose);

  await tester.pumpWidget(
    RepositoriesScope(
      repositories: repos,
      child: MaterialApp(
        locale: locale,
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        // Above the navigator, so a section pushed as its own page (the
        // one-pane layout, which a long label in another language can force)
        // sees the same scopes.
        builder: (context, child) => AppThemeScope(
          notifier: theme,
          child: CustomThemesScope(
            controller: customThemes,
            child: ActiveDialectScope(
              notifier: dialect,
              child: HorizontalTopNavScope(
                notifier: topNav,
                child: TopNavSizeScope(
                  notifier: navSize,
                  child: SetListColorCodingScope(
                    notifier: colorCoding,
                    child: sidePanel == null
                        ? child!
                        : DanceSidePanelScope(
                            notifier: sidePanel,
                            child: child!,
                          ),
                  ),
                ),
              ),
            ),
          ),
        ),
        home: const SettingsScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('settings-nav-appearance')));
  await tester.pumpAndSettle();
  // The toggle sits below the Theme row and other entries in a lazily-built
  // ListView; scroll it into view so it is built and hit-testable.
  await tester.scrollUntilVisible(
    find.byKey(const ValueKey('appearance-set-list-color-coding')),
    240,
    scrollable: find.byType(Scrollable).last,
  );
  await tester.pumpAndSettle();
  return colorCoding;
}

/// Scrolls the list that holds the row keyed [key] (not whichever Scrollable
/// is last in the tree) until the row is fully on screen and hit-testable.
/// The harness leaves the list scrolled down to Set lists, so a row above
/// that may be off the top; the row is built either way, in the list's cache.
Future<void> _scrollBackTo(WidgetTester tester, Key key) async {
  final row = find.byKey(key, skipOffstage: false);
  await tester.ensureVisible(row);
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('colour-code toggle defaults on and is AT-reachable', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final repos = openTestRepositories();

    await _pumpAppearance(tester, repos);

    final toggle = find.byKey(
      const ValueKey('appearance-set-list-color-coding'),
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

    handle.dispose();
  });

  testWidgets('Tag colours opens the Tags manager (D-N2-3)', (tester) async {
    await _pumpAppearance(tester, openTestRepositories());

    final entry = find.byKey(const ValueKey('appearance-tag-colours'));
    await tester.scrollUntilVisible(
      entry,
      240,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(entry);
    await tester.pumpAndSettle();

    expect(find.byType(TagManagerScreen), findsOneWidget);
  });

  testWidgets('toggling colour-coding off persists and flips the scope', (
    tester,
  ) async {
    final repos = openTestRepositories();

    final notifier = await _pumpAppearance(tester, repos);

    await tester.tap(
      find.byKey(const ValueKey('appearance-set-list-color-coding')),
    );
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<SwitchListTile>(
            find.byKey(const ValueKey('appearance-set-list-color-coding')),
          )
          .value,
      isFalse,
    );
    expect(notifier.value, isFalse);
    expect(await repos.settings.get(kSetListColorCodingKey), isFalse);
  });

  testWidgets('the horizontal navigation toggle is desktop-only', (
    tester,
  ) async {
    // The test binding's default platform is a phone, where there is no left
    // rail to move; offering the toggle there would be a control with no
    // effect.
    await _pumpAppearance(tester, openTestRepositories());

    expect(
      find.byKey(const ValueKey('appearance-horizontal-top-nav')),
      findsNothing,
    );
    expect(find.byKey(const ValueKey('appearance-top-nav-size')), findsNothing);
  });

  testWidgets('toggling the horizontal navigation bar persists and flips the '
      'scope', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    final topNav = ValueNotifier<bool>(false);
    addTearDown(topNav.dispose);
    try {
      final repos = openTestRepositories();
      await _pumpAppearance(tester, repos, horizontalTopNav: topNav);

      final toggle = find.byKey(
        const ValueKey('appearance-horizontal-top-nav'),
      );
      await _scrollBackTo(
        tester,
        const ValueKey('appearance-horizontal-top-nav'),
      );
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(toggle).value, isFalse);

      await tester.tap(toggle);
      await tester.pumpAndSettle();

      expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
      expect(topNav.value, isTrue);
      expect(await repos.settings.get(kHorizontalTopNavKey), isTrue);
    } finally {
      // Cleared before the body returns: the binding checks foundation debug
      // variables before any addTearDown callback runs.
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('the navigation bar size is disabled while the bar is off, and '
      'persists and flips the scope once it is on', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    final topNav = ValueNotifier<bool>(false);
    addTearDown(topNav.dispose);
    final topNavSize = ValueNotifier<TopNavSize>(TopNavSize.full);
    addTearDown(topNavSize.dispose);
    try {
      final repos = openTestRepositories();
      await _pumpAppearance(
        tester,
        repos,
        horizontalTopNav: topNav,
        topNavSize: topNavSize,
      );

      final sizeTile = find.byKey(const ValueKey('appearance-top-nav-size'));
      await _scrollBackTo(tester, const ValueKey('appearance-top-nav-size'));
      await tester.pumpAndSettle();
      final compact = find.byKey(
        const ValueKey('appearance-top-nav-size-compact'),
      );
      final segments = find.descendant(
        of: sizeTile,
        matching: find.byType(SegmentedButton<TopNavSize>),
      );
      // Full size is the default, and with the bar off the choice is shown
      // but cannot be changed.
      expect(tester.widget<SegmentedButton<TopNavSize>>(segments).selected, {
        TopNavSize.full,
      });
      expect(
        tester.widget<SegmentedButton<TopNavSize>>(segments).onSelectionChanged,
        isNull,
      );
      await tester.ensureVisible(compact);
      await tester.pumpAndSettle();
      await tester.tap(compact);
      await tester.pumpAndSettle();
      expect(topNavSize.value, TopNavSize.full);
      expect(await repos.settings.get(kHorizontalTopNavSizeKey), isNull);

      final toggle = find.byKey(
        const ValueKey('appearance-horizontal-top-nav'),
      );
      await _scrollBackTo(
        tester,
        const ValueKey('appearance-horizontal-top-nav'),
      );
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      await tester.ensureVisible(compact);
      await tester.pumpAndSettle();
      await tester.tap(compact);
      await tester.pumpAndSettle();

      expect(topNavSize.value, TopNavSize.compact);
      expect(tester.widget<SegmentedButton<TopNavSize>>(segments).selected, {
        TopNavSize.compact,
      });
      expect(
        await repos.settings.get(kHorizontalTopNavSizeKey),
        TopNavSize.compact.name,
      );
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('Dance details beside the figures defaults off, and turning it '
      'on persists and flips the scope (#2231)', (tester) async {
    final repos = openTestRepositories();
    final sidePanel = ValueNotifier(false);
    addTearDown(sidePanel.dispose);
    await _pumpAppearance(tester, repos, sidePanel: sidePanel);
    final toggle = find.byKey(const ValueKey('appearance-dance-side-panel'));
    await tester.scrollUntilVisible(
      toggle,
      240,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
    expect(await repos.settings.get(kDanceSidePanelKey), isNull);

    await tester.tap(toggle);
    await tester.pumpAndSettle();

    expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
    expect(sidePanel.value, isTrue);
    expect(await repos.settings.get(kDanceSidePanelKey), isTrue);
  });

  group('theme gallery labels are localized (CS-47)', () {
    final de = lookupAppLocalizations(const Locale('de'));

    Future<void> pumpDe(WidgetTester tester) async {
      await _pumpAppearance(
        tester,
        openTestRepositories(),
        locale: const Locale('de'),
      );
      // The Theme row sits above the toggle the harness scrolled to; bring the
      // top of the list back and open the Theme screen from it. A tall window
      // builds every card, down to the Dark section.
      tester
          .state<ScrollableState>(find.byType(Scrollable).last)
          .position
          .jumpTo(0);
      await tester.pumpAndSettle();
      await tester.binding.setSurfaceSize(const Size(1200, 3000));
      await tester.tap(find.byKey(const ValueKey('appearance-theme')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('theme-search')), findsOneWidget);
    }

    testWidgets('group headings and generic theme names are German', (
      tester,
    ) async {
      await pumpDe(tester);

      expect(find.text('Light'), findsNothing);
      expect(find.text('High contrast'), findsNothing);
      expect(find.text('Soft dark'), findsNothing);
      expect(find.text(de.appThemeGroupLight), findsWidgets);
      expect(find.text(de.appThemeGroupDark), findsWidgets);
      expect(find.text(de.appThemeLabelHighContrast), findsOneWidget);
      expect(find.text(de.appThemeLabelSoftDark), findsOneWidget);
      // Brand palette names are proper nouns and stay literal.
      expect(find.text('Dracula'), findsOneWidget);
    });

    testWidgets('card semantics read the localized "name. description"', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpDe(tester);

      Finder cardLabel(String label) => find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.label == label,
      );
      expect(
        cardLabel(
          '${de.appThemeLabelHighContrast}. '
          '${de.appThemeDescriptionHighContrast}',
        ),
        findsOneWidget,
      );
      expect(
        cardLabel(
          '${de.appThemeLabelSoftDark}. ${de.appThemeDescriptionSoftDark}',
        ),
        findsOneWidget,
      );
      handle.dispose();
    });
  });
}
