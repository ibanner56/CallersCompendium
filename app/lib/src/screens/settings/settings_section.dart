import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';

/// The selectable sections in Settings. Declaration order is sidebar order; add
/// a value (and its content in `SettingsScreen`'s `_content`) to add a page.
///
/// Public because the settings search indexes a row by its section
/// (`settings_search.dart`), and the shell reaches the search through
/// `SettingsCommands`.
enum SettingsSection {
  general(Icons.tune_outlined, Icons.tune),
  collection(Icons.style_outlined, Icons.style),
  program(Icons.event_note_outlined, Icons.event_note),
  glossary(Icons.menu_book_outlined, Icons.menu_book),
  appearance(Icons.palette_outlined, Icons.palette),
  dialect(Icons.groups_outlined, Icons.groups),
  regional(Icons.translate_outlined, Icons.translate),
  defaults(Icons.settings_suggest_outlined, Icons.settings_suggest),
  deviceSync(Icons.phonelink_outlined, Icons.phonelink),
  updates(Icons.update_outlined, Icons.update),
  diagnostics(Icons.bug_report_outlined, Icons.bug_report),
  experimental(Icons.psychology_outlined, Icons.psychology),
  about(Icons.info_outline, Icons.info);

  const SettingsSection(this.icon, this.selectedIcon);

  final IconData icon;
  final IconData selectedIcon;

  /// The sidebar/list icon. The icons match the app's navigation, including
  /// Collection's card stack flipped vertically as `AppShell` draws it, so it
  /// reads differently from the Glossary's book at a glance.
  Widget iconWidget({bool selected = false}) {
    final widget = Icon(selected ? selectedIcon : icon);
    return this == collection
        ? Transform.flip(flipY: true, child: widget)
        : widget;
  }
}

/// The localized sidebar/app-bar label for [section].
///
/// Every section title is sourced from the ARB (`AppLocalizations`) so the
/// section navigation renders in the selected UI language.
String settingsSectionLabel(BuildContext context, SettingsSection section) =>
    settingsSectionLabelOf(AppLocalizations.of(context), section);

/// [settingsSectionLabel] without a `BuildContext`, for the search index and
/// its tests.
String settingsSectionLabelOf(AppLocalizations l10n, SettingsSection section) =>
    switch (section) {
      SettingsSection.general => l10n.settingsGeneralTitle,
      SettingsSection.collection => l10n.settingsCollectionTitle,
      SettingsSection.program => l10n.settingsProgramTitle,
      SettingsSection.glossary => l10n.settingsGlossaryTitle,
      SettingsSection.appearance => l10n.settingsAppearanceTitle,
      SettingsSection.dialect => l10n.settingsDialectTitle,
      SettingsSection.regional => l10n.settingsLanguageRegionTitle,
      SettingsSection.defaults => l10n.settingsDefaultsTitle,
      SettingsSection.deviceSync => l10n.settingsSyncHeader,
      SettingsSection.updates => l10n.settingsUpdatesTitle,
      SettingsSection.diagnostics => l10n.settingsDiagnosticsTitle,
      SettingsSection.experimental => l10n.settingsExperimentalTitle,
      SettingsSection.about => l10n.settingsAboutTitle,
    };
