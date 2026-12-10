import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/app_theme_scope.dart';
import 'package:compendium_app/src/data/custom_themes_controller.dart';
import 'package:compendium_app/src/data/custom_themes_scope.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/screens/settings_screen.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/finders.dart';
import 'support/test_repositories.dart';
import 'support/l10n_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the Import entry opens the review flow', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 2200));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final repos = openTestRepositories();
    final dialect = ValueNotifier<Dialect>(Dialect.larksRobins);
    final theme = ValueNotifier<AppThemeSelection>(AppThemeSelection.system);
    final customThemes = CustomThemesController(repos.settings);
    await customThemes.load();
    addTearDown(dialect.dispose);
    addTearDown(theme.dispose);
    addTearDown(customThemes.dispose);

    await tester.pumpWidget(
      RepositoriesScope(
        repositories: repos,
        child: AppThemeScope(
          notifier: theme,
          child: CustomThemesScope(
            controller: customThemes,
            child: ActiveDialectScope(
              notifier: dialect,
              child: MaterialApp(
                localizationsDelegates: testLocalizationsDelegates,
                supportedLocales: testSupportedLocales,
                home: SettingsScreen(
                  importPicker: () async => '{"schemaVersion":1}',
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-nav-general')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('import-dances-button')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('import-dances-button')));
    await tester.pumpAndSettle();

    // The review screen is now on top.
    expect(find.byKey(const ValueKey('import-review-appbar')), findsOneWidget);
    expect(find.byKey(const ValueKey('import-choose-file')), findsOneWidget);

    // INTAKE-14: the same sources as the Collection's Import dances,
    // published collections included.
    await tester.tap(find.byKey(const ValueKey('import-source-select')));
    await tester.pumpAndSettle();
    expect(find.text('Published collections'), findsWidgets);
  });

  // UX4-3a: trailing buttons took their natural width from the row and left
  // the title a sliver at large text on a phone.
  testWidgets('Import dances keeps its title readable at 360px, 2x text', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.binding.setSurfaceSize(const Size(360, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final repos = openTestRepositories();
    final dialect = ValueNotifier<Dialect>(Dialect.larksRobins);
    final theme = ValueNotifier<AppThemeSelection>(AppThemeSelection.system);
    final customThemes = CustomThemesController(repos.settings);
    await customThemes.load();
    addTearDown(dialect.dispose);
    addTearDown(theme.dispose);
    addTearDown(customThemes.dispose);

    await tester.pumpWidget(
      RepositoriesScope(
        repositories: repos,
        child: AppThemeScope(
          notifier: theme,
          child: CustomThemesScope(
            controller: customThemes,
            child: ActiveDialectScope(
              notifier: dialect,
              child: MaterialApp(
                localizationsDelegates: testLocalizationsDelegates,
                supportedLocales: testSupportedLocales,
                home: const SettingsScreen(),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-nav-general')));
    await tester.pumpAndSettle();

    final button = find.byKey(const ValueKey('import-dances-button'));
    await tester.scrollUntilVisible(
      button,
      300,
      scrollable: verticalScrollable(),
    );
    await tester.pumpAndSettle();
    final title = tester.getRect(find.text('Import dances').last);
    expect(title.width, greaterThan(150), reason: 'title keeps its width');
    expect(tester.getRect(button).top, greaterThanOrEqualTo(title.bottom));
    for (final key in [
      'reparse-custom-figures-button',
      'backup-export-button',
      'backup-restore-button',
    ]) {
      await tester.scrollUntilVisible(
        find.byKey(ValueKey(key)),
        300,
        scrollable: verticalScrollable(),
      );
      expect(
        tester.getRect(find.byKey(ValueKey(key))).right,
        lessThanOrEqualTo(360),
        reason: key,
      );
    }
  });
}
