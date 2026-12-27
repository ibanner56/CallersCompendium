import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_app/src/widgets/app_dropdown_field.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/app_theme_scope.dart';
import 'package:compendium_app/src/data/capitalize_figures_scope.dart';
import 'package:compendium_app/src/data/confirm_before_delete_scope.dart';
import 'package:compendium_app/src/data/undo_prompt_duration_scope.dart';
import 'package:compendium_app/src/data/custom_themes_controller.dart';
import 'package:compendium_app/src/data/custom_themes_scope.dart';
import 'package:compendium_app/src/data/decimal_turns_scope.dart';
import 'package:compendium_app/src/data/numbered_part_headings_scope.dart';
import 'package:compendium_app/src/data/reduce_motion_scope.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/data/verbose_figure_rendering_scope.dart';
import 'package:compendium_app/src/screens/settings_screen.dart';
import 'package:compendium_app/src/screens/reference_manager_screen.dart';
import 'package:compendium_app/src/screens/tag_manager_screen.dart';

import 'support/test_repositories.dart';
import 'support/l10n_harness.dart';

/// Pumps the [SettingsScreen] with the accessibility scopes wired (seeded from
/// the persisted keys) and opens [section] (General unless given).
Future<void> _pumpGeneral(
  WidgetTester tester,
  CompendiumRepositories repos, {
  String section = 'general',
}) async {
  // Tall enough that every General toggle renders without scrolling — a
  // ListView only builds children within its viewport + cache extent, so a
  // short surface can leave a lower toggle (e.g. general-decimal-turns)
  // unbuilt and `ensureVisible` unable to find it at all (issue #962 added
  // the Programs section above these toggles, pushing them further down).
  // Matches the convention already used by settings_screen_test.dart.
  await tester.binding.setSurfaceSize(const Size(1200, 2600));
  addTearDown(() => tester.binding.setSurfaceSize(null));

  final dialect = ValueNotifier<Dialect>(Dialect.larksRobins);
  final theme = ValueNotifier<AppThemeSelection>(AppThemeSelection.system);
  final customThemes = CustomThemesController(repos.settings);
  await customThemes.load();
  final reduceMotion = ValueNotifier<bool>(
    await repos.settings.get(kReduceMotionKey) == true,
  );
  final verboseFigures = ValueNotifier<bool>(
    await repos.settings.get(kVerboseFigureRenderingKey) == true,
  );
  final confirmDelete = ValueNotifier<bool>(
    await repos.settings.get(kConfirmBeforeDeleteKey) == true,
  );
  final decimalTurns = ValueNotifier<bool>(
    await repos.settings.get(kDecimalTurnsKey) == true,
  );
  final capitalizeFigures = ValueNotifier<bool>(
    await repos.settings.get(kCapitalizeFiguresKey) == true,
  );
  final numberedPartHeadings = ValueNotifier<bool>(
    await repos.settings.get(kNumberedPartHeadingsKey) == true,
  );
  final undoSeconds = ValueNotifier<int>(
    undoPromptSecondsFromStored(
      await repos.settings.get(kUndoPromptSecondsKey),
    ),
  );
  addTearDown(undoSeconds.dispose);
  addTearDown(dialect.dispose);
  addTearDown(theme.dispose);
  addTearDown(customThemes.dispose);
  addTearDown(reduceMotion.dispose);
  addTearDown(verboseFigures.dispose);
  addTearDown(confirmDelete.dispose);
  addTearDown(decimalTurns.dispose);
  addTearDown(capitalizeFigures.dispose);
  addTearDown(numberedPartHeadings.dispose);

  await tester.pumpWidget(
    RepositoriesScope(
      repositories: repos,
      child: UndoPromptDurationScope(
        notifier: undoSeconds,
        child: MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: AppThemeScope(
            notifier: theme,
            child: CustomThemesScope(
              controller: customThemes,
              child: ActiveDialectScope(
                notifier: dialect,
                child: ReduceMotionScope(
                  notifier: reduceMotion,
                  child: VerboseFigureRenderingScope(
                    notifier: verboseFigures,
                    child: DecimalTurnsScope(
                      notifier: decimalTurns,
                      child: CapitalizeFiguresScope(
                        notifier: capitalizeFigures,
                        child: NumberedPartHeadingsScope(
                          notifier: numberedPartHeadings,
                          child: ConfirmBeforeDeleteScope(
                            notifier: confirmDelete,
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
      ),
    ),
  );
  await tester.pumpAndSettle();

  await tester.tap(find.byKey(ValueKey('settings-nav-$section')));
  await tester.pumpAndSettle();
}

bool _switchValue(WidgetTester tester, String key) =>
    tester.widget<SwitchListTile>(find.byKey(ValueKey(key))).value;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const keys = {
    'general-reduce-motion': kReduceMotionKey,
    'general-verbose-figures': kVerboseFigureRenderingKey,
    'general-decimal-turns': kDecimalTurnsKey,
    // In Settings ▸ Collection ▸ Dances since #2325, beside the other Dances
    // settings.
    'collection-capitalize-figures': kCapitalizeFiguresKey,
    'collection-numbered-part-headings': kNumberedPartHeadingsKey,
    'general-confirm-before-delete': kConfirmBeforeDeleteKey,
  };

  /// The section [widgetKey] lives in.
  String sectionOf(String widgetKey) =>
      widgetKey.startsWith('collection-') ? 'collection' : 'general';

  testWidgets('Library › Tags opens the Tags manager (D-N2-3)', (tester) async {
    await _pumpGeneral(tester, openTestRepositories(), section: 'collection');

    final entry = find.byKey(const ValueKey('collection-library-tags'));
    await tester.ensureVisible(entry);
    await tester.pumpAndSettle();
    await tester.tap(entry);
    await tester.pumpAndSettle();

    expect(find.byType(TagManagerScreen), findsOneWidget);
  });

  for (final (key, title) in [
    ('collection-library-authors', 'Authors'),
    ('collection-library-sources', 'Sources'),
  ]) {
    testWidgets('Library › $title opens the $title manager (D-N2-3)', (
      tester,
    ) async {
      await _pumpGeneral(tester, openTestRepositories(), section: 'collection');

      final entry = find.byKey(ValueKey(key));
      await tester.ensureVisible(entry);
      await tester.pumpAndSettle();
      await tester.tap(entry);
      await tester.pumpAndSettle();

      expect(find.byType(ReferenceManagerScreen), findsOneWidget);
      expect(
        find.descendant(of: find.byType(AppBar), matching: find.text(title)),
        findsOneWidget,
      );
    });
  }

  testWidgets('all accessibility switches render and default off', (
    tester,
  ) async {
    final repos = openTestRepositories();

    for (final widgetKey in keys.keys) {
      await _pumpGeneral(tester, repos, section: sectionOf(widgetKey));
      final finder = find.byKey(ValueKey(widgetKey));
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      expect(finder, findsOneWidget, reason: '$widgetKey should render');
      expect(
        _switchValue(tester, widgetKey),
        isFalse,
        reason: '$widgetKey defaults off',
      );
    }
  });

  keys.forEach((widgetKey, settingsKey) {
    testWidgets('toggling $widgetKey persists $settingsKey', (tester) async {
      final repos = openTestRepositories();
      await _pumpGeneral(tester, repos, section: sectionOf(widgetKey));

      final finder = find.byKey(ValueKey(widgetKey));
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();

      expect(_switchValue(tester, widgetKey), isTrue);
      expect(await repos.settings.get(settingsKey), isTrue);
    });

    testWidgets('$widgetKey reflects the persisted value on reload', (
      tester,
    ) async {
      final repos = openTestRepositories();
      await repos.settings.set(settingsKey, true);

      await _pumpGeneral(tester, repos, section: sectionOf(widgetKey));

      final finder = find.byKey(ValueKey(widgetKey));
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      expect(_switchValue(tester, widgetKey), isTrue);
    });
  });

  testWidgets('the Undo prompt setting shows its default and saves a choice', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await _pumpGeneral(tester, repos);

    final dropdown = find.byKey(const ValueKey('general-undo-prompt-seconds'));
    await tester.ensureVisible(dropdown);
    expect(
      tester.widget<AppDropdownField<int>>(dropdown).initialValue,
      kUndoPromptDefaultSeconds,
    );

    // Exactly kUndoPromptSecondOptions' choices and "until closed", in
    // order, spelled out so a change to the list is a visible test change.
    expect(
      tester
          .widget<AppDropdownField<int>>(dropdown)
          .entries
          .map((item) => item.value)
          .toList(),
      [2, 5, 10, 15, kUndoPromptUntilDismissed],
    );
    await tester.tap(dropdown);
    await tester.pumpAndSettle();
    for (final label in [
      '2 seconds',
      '5 seconds',
      '10 seconds',
      '15 seconds',
      'Until I close it',
    ]) {
      expect(find.text(label), findsWidgets, reason: label);
    }
    await tester.tap(find.text('Until I close it').last);
    await tester.pumpAndSettle();

    expect(
      tester.widget<AppDropdownField<int>>(dropdown).initialValue,
      kUndoPromptUntilDismissed,
    );
    expect(
      await repos.settings.get(kUndoPromptSecondsKey),
      kUndoPromptUntilDismissed,
    );
  });
}
