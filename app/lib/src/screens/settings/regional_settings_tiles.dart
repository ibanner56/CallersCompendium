// Part of the Settings screen: the General section's Language and Formats groups.
import 'package:material_ui/material_ui.dart';

import '../../app_metadata.dart'
    show kProjectEmail, kTranslationFeedbackFormUrl;
import '../../data/date_format_scope.dart';
import '../../data/custom_date_pattern.dart';
import '../../data/first_day_of_week_scope.dart';
import '../../data/locale_scope.dart';
import '../../data/regional_formats.dart';
import '../../data/persisted_preference.dart';
import '../../data/repositories_scope.dart';
import '../../../l10n/app_localizations.dart';
import '../../theme/app_spacing.dart';
import '../../utils/launch_external_url.dart';
import '../../widgets/section_header.dart';
import '../../widgets/settings_dropdown_row.dart';
import '../../widgets/app_dropdown_field.dart';

/// The Language and Formats groups at the top of the General settings section
/// (ROADMAP G.8): the app-language selector with the links for correcting a
/// translation, the date-format preference, and the first-day-of-week preference. They were once their own "Language &
/// region" section.
///
/// Owns the writes for all three live controls and reads their live scopes so
/// the UI (and the rest of the app) re-renders immediately when a value
/// changes. First-day-of-week is honored by the "this week" header strip on
/// the Programs list (`WeekdayHeaderStrip`) — see `docs/dev/localization.md`.
/// Lays its rows out in a [Column] for [GeneralSection]'s list to hold, as
/// [CalendarSettingsTiles] does for the Program section.
class RegionalSettingsTiles extends StatefulWidget {
  const RegionalSettingsTiles({super.key});

  @override
  State<RegionalSettingsTiles> createState() => _RegionalSettingsTilesState();
}

class _RegionalSettingsTilesState extends State<RegionalSettingsTiles> {
  /// Holds the in-progress custom date pattern (issue #584). Seeded once from
  /// the persisted setting; the field is only shown when Custom is selected.
  late final TextEditingController _customPatternController;
  bool _seededCustomPattern = false;

  @override
  void initState() {
    super.initState();
    _customPatternController = TextEditingController();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Seed the custom-pattern field once from the persisted setting so a
    // previously-entered pattern is shown for editing when the screen opens.
    if (!_seededCustomPattern) {
      final setting = DateFormatScope.of(context);
      if (setting.pref == DateFormatPref.custom &&
          setting.customPattern != null) {
        _customPatternController.text = setting.customPattern!;
      }
      _seededCustomPattern = true;
    }
  }

  @override
  void dispose() {
    _customPatternController.dispose();
    super.dispose();
  }

  // Instant-notifier-then-persist: flip the live notifier so dependent UI
  // re-renders immediately, then persist the stable token (and, for the custom
  // variant, the raw pattern under its own key). Rendering/parsing resolve an
  // invalid custom pattern back to the system default, so a half-typed value
  // never activates a broken format — only the settings screen surfaces it.
  Future<void> _applySetting(DateFormatSetting setting) async {
    DateFormatScope.notifierOf(context).value = setting;
    final repos = RepositoriesScope.of(context);
    await persistSetting(repos.settings, kDateFormatKey, setting.pref.token);
    if (setting.pref == DateFormatPref.custom) {
      await persistSetting(
        repos.settings,
        kDateFormatCustomPatternKey,
        setting.customPattern ?? '',
      );
    }
  }

  Future<void> _onDateFormatPrefChanged(DateFormatPref pref) async {
    if (pref == DateFormatPref.custom) {
      // Preserve whatever the user last typed when they re-select Custom.
      await _applySetting(
        DateFormatSetting(
          DateFormatPref.custom,
          customPattern: _customPatternController.text,
        ),
      );
    } else {
      await _applySetting(DateFormatSetting(pref));
    }
  }

  Future<void> _onCustomPatternChanged(String value) async {
    await _applySetting(
      DateFormatSetting(DateFormatPref.custom, customPattern: value),
    );
  }

  Future<void> _onLocaleChanged(Locale? value) async {
    // Changing the locale notifier drives MaterialApp.locale, so the whole app
    // re-renders in the selected language live.
    LocaleScope.notifierOf(context).value = value;
    final repos = RepositoriesScope.of(context);
    // Persist the BCP-47 tag; empty string means "follow system" and is
    // validated back to null on load (see localeFromStored).
    await persistSetting(repos.settings, kLocaleKey, localeToTag(value));
  }

  // Same instant-notifier-then-persist shape as date format / locale above:
  // flip the live notifier first so FirstDayOfWeekScope dependents (e.g. the
  // Programs list's WeekdayHeaderStrip) re-render immediately, then persist
  // the stable token.
  Future<void> _onFirstDayOfWeekPrefChanged(FirstDayOfWeekPref pref) async {
    FirstDayOfWeekScope.notifierOf(context).value = pref;
    final repos = RepositoriesScope.of(context);
    await persistSetting(repos.settings, kFirstDayOfWeekKey, pref.token);
  }

  @override
  Widget build(BuildContext context) {
    return _RegionalView(
      dateFormat: DateFormatScope.of(context),
      customPatternController: _customPatternController,
      locale: LocaleScope.of(context),
      firstDayOfWeek: FirstDayOfWeekScope.of(context),
      onDateFormatPrefChanged: _onDateFormatPrefChanged,
      onCustomPatternChanged: _onCustomPatternChanged,
      onLocaleChanged: _onLocaleChanged,
      onFirstDayOfWeekPrefChanged: _onFirstDayOfWeekPrefChanged,
    );
  }
}

/// The Language and Formats groups' presentational body (ROADMAP G.8).
///
/// Ships three live controls — the app-language selector, the date-format
/// preference (how program event dates render), and the first-day-of-week
/// preference (honored by the Programs list's "this week" header strip) — and,
/// under the language selector, two links for correcting a translation. All
/// strings come from [AppLocalizations] — this section is the extraction
/// proof for the i18n foundation (PR 1).
class _RegionalView extends StatelessWidget {
  const _RegionalView({
    required this.dateFormat,
    required this.customPatternController,
    required this.locale,
    required this.firstDayOfWeek,
    required this.onDateFormatPrefChanged,
    required this.onCustomPatternChanged,
    required this.onLocaleChanged,
    required this.onFirstDayOfWeekPrefChanged,
  });

  final DateFormatSetting dateFormat;
  final TextEditingController customPatternController;
  final Locale? locale;
  final FirstDayOfWeekPref firstDayOfWeek;
  final ValueChanged<DateFormatPref> onDateFormatPrefChanged;
  final ValueChanged<String> onCustomPatternChanged;
  final ValueChanged<Locale?> onLocaleChanged;
  final ValueChanged<FirstDayOfWeekPref> onFirstDayOfWeekPrefChanged;

  static String _dateFormatLabel(AppLocalizations l10n, DateFormatPref pref) {
    switch (pref) {
      case DateFormatPref.system:
        return l10n.commonSystemDefault;
      case DateFormatPref.ymd:
        return l10n.settingsDateFormatYmd;
      case DateFormatPref.dmy:
        return l10n.settingsDateFormatDmy;
      case DateFormatPref.mdy:
        return l10n.settingsDateFormatMdy;
      case DateFormatPref.custom:
        return l10n.settingsDateFormatCustom;
    }
  }

  static String _firstDayOfWeekLabel(
    AppLocalizations l10n,
    FirstDayOfWeekPref pref,
  ) {
    switch (pref) {
      case FirstDayOfWeekPref.system:
        return l10n.commonSystemDefault;
      case FirstDayOfWeekPref.sunday:
        return l10n.settingsFirstDayOfWeekSunday;
      case FirstDayOfWeekPref.monday:
        return l10n.settingsFirstDayOfWeekMonday;
      case FirstDayOfWeekPref.saturday:
        return l10n.settingsFirstDayOfWeekSaturday;
    }
  }

  static String _languageLabel(AppLocalizations l10n, Locale? locale) =>
      locale == null ? l10n.commonSystemDefault : nativeLanguageName(locale);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // A live example of how today's date renders in the chosen format, shown as
    // the date-format control's subtitle so the choice is concrete. For a valid
    // custom pattern this reflects the pattern; for an invalid one, and for System
    // default, it follows the device's region (not the app language), matching
    // runtime behavior.
    final example = formatEventDate(
      DateTime.now(),
      dateFormat,
      MaterialLocalizations.of(context),
      l10n,
    );
    final isCustom = dateFormat.pref == DateFormatPref.custom;
    // System default + every locale the app ships a translation for. Dropping a
    // new app_<locale>.arb into lib/l10n/ adds it here with no code change.
    final localeOptions = <Locale?>[null, ...AppLocalizations.supportedLocales];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(title: l10n.settingsRegionalLanguageHeader),
        SettingsDropdownRow(
          title: l10n.settingsAppLanguageTitle,
          subtitle: Text(l10n.settingsAppLanguageSubtitle),
          isThreeLine: true,
          dropdownBuilder: (expanded, label) => AppDropdownField<Locale?>(
            compact: true,
            semanticLabel: label,
            fillWidth: expanded,
            key: const ValueKey('regional-language'),
            // Null is System default, an entry like any other.
            value: locale,
            onChanged: onLocaleChanged,
            entries: [
              for (final option in localeOptions)
                AppDropdownEntry<Locale?>(
                  value: option,
                  label: _languageLabel(l10n, option),
                ),
            ],
          ),
        ),
        // Shown in every language, English included: someone who switched back
        // to English because their own language read badly should still see it.
        ListTile(
          key: const ValueKey('regional-translation-feedback'),
          title: Text(l10n.settingsTranslationFeedbackTitle),
          subtitle: Text(l10n.settingsTranslationFeedbackSubtitle),
          trailing: const Icon(Icons.open_in_new),
          isThreeLine: true,
          onTap: () => launchExternalUrl(context, kTranslationFeedbackFormUrl),
        ),
        // For someone without GitHub, as on the startup error screens. The
        // address is the row's own text, so it can be read where no mail app
        // opens.
        ListTile(
          key: const ValueKey('regional-translation-email'),
          title: Text(l10n.appBootstrapEmailLink(kProjectEmail)),
          trailing: const Icon(Icons.mail_outline),
          onTap: () => launchEmail(context, kProjectEmail),
        ),
        SectionHeader(title: l10n.settingsRegionalFormatsHeader),
        SettingsDropdownRow(
          title: l10n.settingsDateFormatTitle,
          subtitle: Text(l10n.settingsDateFormatSubtitle(example)),
          isThreeLine: true,
          dropdownBuilder: (expanded, label) =>
              AppDropdownField<DateFormatPref>(
                compact: true,
                semanticLabel: label,
                fillWidth: expanded,
                key: const ValueKey('regional-date-format'),
                value: dateFormat.pref,
                onChanged: onDateFormatPrefChanged,
                entries: [
                  for (final pref in DateFormatPref.values)
                    AppDropdownEntry(
                      value: pref,
                      label: _dateFormatLabel(l10n, pref),
                    ),
                ],
              ),
        ),
        // Custom pattern editor (issue #584): revealed only when Custom is the
        // selected date format. Always shows the token legend; surfaces an
        // inline warning (no snackbar) whenever the pattern is empty/unknown so
        // the app's fall-back-to-system behavior is explained in context.
        if (isCustom)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              0,
              AppSpacing.md,
              AppSpacing.xs,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  key: const ValueKey('regional-date-format-custom-pattern'),
                  controller: customPatternController,
                  autocorrect: false,
                  enableSuggestions: false,
                  maxLength: kMaxCustomDatePatternLength,
                  decoration: InputDecoration(
                    labelText: l10n.settingsDateFormatCustomPatternLabel,
                    hintText: l10n.settingsDateFormatCustomPatternHint,
                    errorText: dateFormat.hasInvalidCustomPattern
                        ? l10n.settingsDateFormatCustomInvalid
                        : null,
                  ),
                  onChanged: onCustomPatternChanged,
                ),
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xxs),
                  child: Text(
                    l10n.settingsDateFormatCustomLegend,
                    key: const ValueKey('regional-date-format-custom-legend'),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
        // Live control (ROADMAP G.8): honored by the Programs list's "this
        // week" header strip (WeekdayHeaderStrip), which reorders its columns
        // to match the chosen first day of week.
        SettingsDropdownRow(
          tileKey: const ValueKey('regional-first-day-of-week'),
          title: l10n.settingsFirstDayOfWeekTitle,
          subtitle: Text(l10n.settingsFirstDayOfWeekSubtitle),
          isThreeLine: true,
          dropdownBuilder: (expanded, label) =>
              AppDropdownField<FirstDayOfWeekPref>(
                compact: true,
                semanticLabel: label,
                fillWidth: expanded,
                key: const ValueKey('regional-first-day-of-week-dropdown'),
                value: firstDayOfWeek,
                onChanged: onFirstDayOfWeekPrefChanged,
                entries: [
                  for (final pref in FirstDayOfWeekPref.values)
                    AppDropdownEntry(
                      value: pref,
                      label: _firstDayOfWeekLabel(l10n, pref),
                    ),
                ],
              ),
        ),
      ],
    );
  }
}
