import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/app_theme_scope.dart';
import 'package:compendium_app/src/data/calling_card_settings_scope.dart';
import 'package:compendium_app/src/data/confirm_before_delete_scope.dart';
import 'package:compendium_app/src/data/custom_themes_controller.dart';
import 'package:compendium_app/src/data/custom_themes_scope.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/export/csv_export.dart';
import 'package:compendium_app/src/screens/dance_list_screen.dart';
import 'package:compendium_app/src/widgets/dance_export_actions.dart'
    show PdfLayouter;

import 'l10n_harness.dart';

/// Pumps [DanceListScreen] under the app scopes the batch-edit tests need.
/// [confirmBeforeDelete] is the *Confirm before delete* setting;
/// [callingCards] is Settings › Experimental › Calling cards, and
/// [callingCardsPdfLayouter] stands in for the print dialog.
Future<void> pumpBatchScreen(
  WidgetTester tester,
  CompendiumRepositories repos, {
  bool confirmBeforeDelete = false,
  CsvExportDelivery csvExportDelivery = const CsvExportDelivery(),
  CallingCardSettings callingCards = CallingCardSettings.defaults,
  PdfLayouter? callingCardsPdfLayouter,
}) async {
  await tester.binding.setSurfaceSize(const Size(1200, 3000));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final notifier = ValueNotifier<Dialect>(Dialect.larksRobins);
  addTearDown(notifier.dispose);
  final themeNotifier = ValueNotifier<AppThemeSelection>(
    AppThemeSelection.system,
  );
  addTearDown(themeNotifier.dispose);
  final confirmNotifier = ValueNotifier<bool>(confirmBeforeDelete);
  addTearDown(confirmNotifier.dispose);
  final callingCardsNotifier = ValueNotifier(callingCards);
  addTearDown(callingCardsNotifier.dispose);
  final customThemes = CustomThemesController(repos.settings);
  await customThemes.load();
  addTearDown(customThemes.dispose);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      builder: (context, child) => RepositoriesScope(
        repositories: repos,
        child: AppThemeScope(
          notifier: themeNotifier,
          child: CustomThemesScope(
            controller: customThemes,
            child: ConfirmBeforeDeleteScope(
              notifier: confirmNotifier,
              child: CallingCardSettingsScope(
                notifier: callingCardsNotifier,
                child: ActiveDialectScope(notifier: notifier, child: child!),
              ),
            ),
          ),
        ),
      ),
      home: DanceListScreen(
        csvExportDelivery: csvExportDelivery,
        callingCardsPdfLayouter: callingCardsPdfLayouter,
      ),
    ),
  );
  await tester.pumpAndSettle();
}
