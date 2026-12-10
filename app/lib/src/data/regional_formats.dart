/// App-only regional-format preferences (ROADMAP G.8).
///
/// Ahead of full app i18n (which we do NOT ship here), this exposes the cheap,
/// genuinely-useful regional piece: how program event dates render. The
/// preference is persisted via `SettingsRepository` as a stable string token.
///
/// The key, enum, and resolver below are Flutter-free pure functions so they
/// can be unit-tested directly. Only [formatEventDate] touches Flutter, and only
/// for the `system` default, where it follows the device's region.
library;

import 'dart:ui' show Locale, PlatformDispatcher;

import 'package:material_ui/material_ui.dart'
    show BuildContext, MaterialLocalizations, MediaQuery;
import 'package:intl/intl.dart' show DateFormat, Intl;

import '../../l10n/app_localizations.dart';
import 'custom_date_pattern.dart';

/// Key used to persist the program-event-date format preference (ROADMAP G.8).
///
/// Stored as a stable string token: one of `system` (the default),
/// `ymd`, `dmy`, `mdy`, or `custom`. Absent/unset or an unrecognized value ⇒
/// [DateFormatPref.system].
const String kDateFormatKey = 'date_format';

/// Key used to persist the raw user-entered pattern for [DateFormatPref.custom]
/// (issue #584). Stored as an untrusted string; it is only ever consumed
/// through the defensive [parseCustomDatePattern], which rejects anything that
/// is null/empty/over-long/unrecognized so a corrupted value can never leave
/// dates rendering or parsing in an unexpected way.
const String kDateFormatCustomPatternKey = 'date_format_custom';

/// How program event dates render on screen.
enum DateFormatPref {
  /// Follow the device's region: its numeric date (see
  /// [formatEventDate]).
  system('system'),

  /// ISO-like year-month-day, e.g. `2026-07-15`.
  ymd('ymd'),

  /// Day/month/year, e.g. `15/07/2026`.
  dmy('dmy'),

  /// Month/day/year, e.g. `07/15/2026`.
  mdy('mdy'),

  /// A user-entered pattern (issue #584); the raw pattern is persisted
  /// separately under [kDateFormatCustomPatternKey].
  custom('custom');

  const DateFormatPref(this.token);

  /// The stable token persisted via `SettingsRepository`.
  final String token;
}

/// The resolved date-format preference plus, for [DateFormatPref.custom], the
/// raw user-entered pattern (issue #584).
///
/// This is the single value that flows through `DateFormatScope` and into every
/// render/parse call site, so a custom pattern reaches display formatting and
/// title date detection without extra plumbing. The raw pattern is untrusted
/// and is always validated at the point of use via [parseCustomDatePattern];
/// [effectivePattern] exposes the validated result (or `null` when invalid).
class DateFormatSetting {
  const DateFormatSetting(this.pref, {this.customPattern});

  /// The system default: no fixed pattern, defers to the platform locale.
  static const DateFormatSetting system = DateFormatSetting(
    DateFormatPref.system,
  );

  /// The selected preference.
  final DateFormatPref pref;

  /// The raw, untrusted pattern string for [DateFormatPref.custom]; `null` for
  /// every other preference.
  final String? customPattern;

  /// The validated custom pattern, or `null` when [pref] is not
  /// [DateFormatPref.custom] or the raw pattern is invalid. Callers treat a
  /// `null` here as "fall back to system".
  CustomDatePattern? get effectivePattern => pref == DateFormatPref.custom
      ? parseCustomDatePattern(customPattern)
      : null;

  /// True when [pref] is [DateFormatPref.custom] but the raw pattern does not
  /// validate — the state the settings screen surfaces as an inline warning
  /// while the app degrades to the system default.
  bool get hasInvalidCustomPattern =>
      pref == DateFormatPref.custom && effectivePattern == null;

  @override
  bool operator ==(Object other) =>
      other is DateFormatSetting &&
      other.pref == pref &&
      other.customPattern == customPattern;

  @override
  int get hashCode => Object.hash(pref, customPattern);

  @override
  String toString() =>
      'DateFormatSetting(${pref.token}, customPattern: $customPattern)';
}

/// Resolves a persisted settings value into a [DateFormatPref].
///
/// Defensive by design: `null`, a non-string, or an unrecognized token all fall
/// back to [DateFormatPref.system], so a corrupted stored value can never leave
/// dates rendering in an unexpected fixed pattern.
DateFormatPref dateFormatPrefFromStored(Object? stored) {
  if (stored is String) {
    for (final pref in DateFormatPref.values) {
      if (pref.token == stored) return pref;
    }
  }
  return DateFormatPref.system;
}

/// Resolves the persisted preference token and raw custom pattern into a
/// [DateFormatSetting] (issue #584).
///
/// Defensive by design: [prefStored] is resolved via [dateFormatPrefFromStored]
/// (unknown ⇒ system). When it resolves to [DateFormatPref.custom] the raw
/// [patternStored] is carried through **only** when it is a non-empty string
/// within the length cap; a `null`, non-string, empty, or over-long value drops
/// the setting all the way back to [DateFormatSetting.system] so a corrupted
/// custom value can never leave dates rendering or parsing unexpectedly. (A
/// short-but-unparseable pattern is still carried so the settings screen can
/// show it back to the user with the inline warning; consumers treat it as
/// system via [DateFormatSetting.effectivePattern].)
DateFormatSetting dateFormatSettingFromStored(
  Object? prefStored,
  Object? patternStored,
) {
  final pref = dateFormatPrefFromStored(prefStored);
  if (pref != DateFormatPref.custom) return DateFormatSetting(pref);
  if (patternStored is! String ||
      patternStored.isEmpty ||
      patternStored.length > kMaxCustomDatePatternLength) {
    return DateFormatSetting.system;
  }
  return DateFormatSetting(DateFormatPref.custom, customPattern: patternStored);
}

/// Builds the localized [MonthNames] table used to render written-out month
/// tokens (`MMM`/`MMMM`, issue #632).
///
/// Reuses the app's existing localized abbreviated month strings
/// (`danceEditorMonth*`, already translated for every shipped locale) for the
/// abbreviated (`MMM`) names, and the dedicated `monthFull*` strings for the
/// full (`MMMM`) names. Both lists are January-first (index `0` = January).
MonthNames monthNamesFromL10n(AppLocalizations l10n) => MonthNames(
  abbreviated: [
    l10n.danceEditorMonthJan,
    l10n.danceEditorMonthFeb,
    l10n.danceEditorMonthMar,
    l10n.danceEditorMonthApr,
    l10n.danceEditorMonthMay,
    l10n.danceEditorMonthJun,
    l10n.danceEditorMonthJul,
    l10n.danceEditorMonthAug,
    l10n.danceEditorMonthSep,
    l10n.danceEditorMonthOct,
    l10n.danceEditorMonthNov,
    l10n.danceEditorMonthDec,
  ],
  full: [
    l10n.monthFullJanuary,
    l10n.monthFullFebruary,
    l10n.monthFullMarch,
    l10n.monthFullApril,
    l10n.monthFullMay,
    l10n.monthFullJune,
    l10n.monthFullJuly,
    l10n.monthFullAugust,
    l10n.monthFullSeptember,
    l10n.monthFullOctober,
    l10n.monthFullNovember,
    l10n.monthFullDecember,
  ],
);

/// The shipped date-symbol locale that sets the numeric date order for a
/// country, for countries with no regional variant of their own.
///
/// `intl` carries no region data, so this cannot be derived from its locale
/// list (a "country code equals language code" rule picks Belarusian for
/// Belgium). It is a small table, limited to countries with one dominant date
/// convention; multilingual ones with differing orders (BE, LU) and those with
/// exactly one shipped variant of their own (GB, AU, MX, CH, …) are left to
/// [resolveDateLocale]'s other rules. A drift test checks every value is a
/// locale `intl` ships and no key is dead, i.e. covered by a single shipped
/// `_<CC>` variant.
const Map<String, String> kRegionDateLocales = {
  'DK': 'da',
  'SE': 'sv',
  'NO': 'nb',
  'FI': 'fi',
  'IS': 'is',
  'NL': 'nl',
  'DE': 'de',
  'AT': 'de',
  'FR': 'fr',
  'IT': 'it',
  'ES': 'es',
  'PL': 'pl',
  'CZ': 'cs',
  'SK': 'sk',
  'HU': 'hu',
  'RO': 'ro',
  'BG': 'bg',
  'GR': 'el',
  'HR': 'hr',
  'SI': 'sl',
  'EE': 'et',
  'LV': 'lv',
  'LT': 'lt',
  'TR': 'tr',
  'RU': 'ru',
  'UA': 'uk',
  'BR': 'pt',
  'JP': 'ja',
  'KR': 'ko',
  'CN': 'zh',
  'IL': 'he',
  'AR': 'es',
  'CL': 'es',
  'CO': 'es',
  'PE': 'es',
  'MY': 'ms',
  'ID': 'id',
  'TH': 'th',
  'VN': 'vi',
  // Countries with several shipped variants, which the single-variant rule
  // skips: the US (`en_US`, `es_US`) and Canada (`en_CA`, `fr_CA`, which share
  // one numeric order).
  'US': 'en_US',
  'CA': 'en_CA',
};

/// The `intl` date-symbol locale whose numeric date order [locale] should use,
/// or `null` when `intl` has none for it.
///
/// Prefers the device's own language and region together (`en_GB`, `fr_CA`).
/// When `intl` has no set for that pair and the match falls to the bare
/// language (`en_DK` → `en`, which would read US order in Denmark), the
/// region is looked up instead: the single shipped `<language>_<CC>` variant
/// for that country (`en_MX` → `es_MX`), else [kRegionDateLocales]. A country
/// in neither keeps the language's default. Requires date symbols to be
/// registered (see [formatEventDate]).
String? resolveDateLocale(Locale locale) {
  final tag = locale.toLanguageTag().replaceAll('-', '_');
  final matched = Intl.verifiedLocale(
    tag,
    DateFormat.localeExists,
    onFailure: (_) => '',
  );
  if (matched == null || matched.isEmpty) return null;
  final country = locale.countryCode;
  if (country == null || country.isEmpty) return matched;
  final suffix = '_${country.toUpperCase()}';
  // A region-bearing match (`en_GB`) already honours the country.
  if (matched.toUpperCase().endsWith(suffix)) return matched;
  final regional = DateFormat.allLocalesWithSymbols()
      .where((l) => l.toUpperCase().endsWith(suffix))
      .toList();
  if (regional.length == 1) return regional.single;
  final fromTable = kRegionDateLocales[country.toUpperCase()];
  if (fromTable != null && DateFormat.localeExists(fromTable)) {
    return fromTable;
  }
  return matched;
}

/// Formats a program event [date] for on-screen display per [setting].
///
/// For [DateFormatPref.system] (and any invalid custom pattern) this follows the
/// **device's region** (`PlatformDispatcher.locale`, or [platformLocale] when
/// given), not the app language: an English-UI caller on a phone in Denmark
/// reads `15.7.2026`, whether the phone's language is Danish or English. It
/// uses that region's numeric date (`yMd`, see [resolveDateLocale]), which
/// carries the year (Material's abbreviated medium date omits it, so a
/// printed set list from last season would read like this season's) and has no
/// month names, so the app language and the device's can never mix in one date.
///
/// A country with no regional date set, and not in [kRegionDateLocales]
/// (multilingual ones such as Belgium), uses the device language's default.
///
/// Date symbols for any locale Flutter ships are registered the first time a
/// `GlobalMaterialLocalizations` loads, not only the app's, so the region need
/// not match the app language. A tag `intl` cannot resolve falls back to
/// [material]'s `formatShortDate` (the app language's date).
///
/// For the fixed tokens and a valid custom pattern it uses a dependency-free
/// zero-padded pattern; written-out month tokens (`MMM`/`MMMM`) render
/// localized month names built from [l10n].
String formatEventDate(
  DateTime date,
  DateFormatSetting setting,
  MaterialLocalizations material,
  AppLocalizations l10n, {
  Locale? platformLocale,
}) {
  final fixed = formatDatePattern(
    date,
    setting,
    monthNames: monthNamesFromL10n(l10n),
  );
  if (fixed != null) return fixed;
  final region = resolveDateLocale(
    platformLocale ?? PlatformDispatcher.instance.locale,
  );
  if (region == null) return material.formatShortDate(date);
  return DateFormat.yMd(region).format(date);
}

/// Formats a moment for on-screen display: the date as [formatEventDate]
/// shows it under [setting], then the time of day.
///
/// For records the app stamps itself (when a version was last changed, when sync
/// last ran, when a draft was saved), where the date alone does not say which of
/// two edits is later. The date follows the Regional setting and, under the
/// system default, the device's region, so a person who chose `2026-07-15`
/// reads that here too, not a month name in the app's language. The time is in
/// the app's language, in the device's clock: with [use24Hour] (pass
/// [use24HourClockOf]) the 24-hour form, as [formatTimeOfDay] shows a program
/// time (the maintainer's ruling, 2026-11-28), else the app language's own
/// form. The AM/PM marker of a region's own language would put a second
/// language in an English line, so the region does not choose it.
String formatEventDateTime(
  DateTime when,
  DateFormatSetting setting,
  MaterialLocalizations material,
  AppLocalizations l10n, {
  required bool use24Hour,
  Locale? platformLocale,
}) {
  final local = when.toLocal();
  final date = formatEventDate(
    local,
    setting,
    material,
    l10n,
    platformLocale: platformLocale,
  );
  final time =
      (use24Hour
              ? DateFormat.Hm(l10n.localeName)
              : DateFormat.jm(l10n.localeName))
          .format(local);
  return '$date $time';
}

/// Formats a program time, given as minutes after midnight (`0`–`1439`), in
/// the clock the time picker shows (#2350): with [use24Hour] the 24-hour
/// form (`19:30`), else the app language's own 12- or 24-hour form (`7:30 PM`
/// in English, `19:30` in German).
///
/// Pass [use24Hour] from [use24HourClockOf]: the device's 24-hour setting,
/// which Material's time picker follows too (`showAppTimePicker`), so a time
/// picked on a 24-hour dial is not then shown with AM/PM (the maintainer's
/// ruling on pre-release audit finding D1a-02). The minutes are a wall-clock
/// time at the hall, with no time zone, so no conversion is made.
String formatTimeOfDay(
  int minuteOfDay,
  AppLocalizations l10n, {
  required bool use24Hour,
}) =>
    (use24Hour
            ? DateFormat.Hm(l10n.localeName)
            : DateFormat.jm(l10n.localeName))
        .format(DateTime(2000, 1, 1, minuteOfDay ~/ 60, minuteOfDay % 60));

/// Whether the device is set to the 24-hour clock, for [formatTimeOfDay] and
/// [formatEventDateTime].
bool use24HourClockOf(BuildContext context) =>
    MediaQuery.alwaysUse24HourFormatOf(context);

/// Returns the fixed zero-padded pattern for [date] under [setting], or `null`
/// for [DateFormatPref.system] and any invalid custom pattern (which have no
/// fixed pattern and defer to the platform locale). Pure and Flutter-free so the
/// fixed branches are directly unit-testable without a [MaterialLocalizations].
///
/// [monthNames] supplies localized names for written-out month tokens
/// (`MMM`/`MMMM`); when omitted, such tokens degrade to their numeric value (see
/// [formatWithCustomPattern]). The fixed numeric prefs never consult it.
String? formatDatePattern(
  DateTime date,
  DateFormatSetting setting, {
  MonthNames? monthNames,
}) {
  final y = date.year.toString().padLeft(4, '0');
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  switch (setting.pref) {
    case DateFormatPref.system:
      return null;
    case DateFormatPref.ymd:
      return '$y-$m-$d';
    case DateFormatPref.dmy:
      return '$d/$m/$y';
    case DateFormatPref.mdy:
      return '$m/$d/$y';
    case DateFormatPref.custom:
      final pattern = setting.effectivePattern;
      // Invalid/unrecognized custom pattern ⇒ null ⇒ caller falls back to the
      // platform locale (system default), matching the documented contract.
      return pattern == null
          ? null
          : formatWithCustomPattern(date, pattern, monthNames: monthNames);
  }
}

/// Key used to persist the first-day-of-week preference (ROADMAP G.8).
///
/// Stored as a stable string token: one of `system` (the default), `sunday`,
/// `monday`, or `saturday`. Absent/unset or an unrecognized value ⇒
/// [FirstDayOfWeekPref.system].
const String kFirstDayOfWeekKey = 'first_day_of_week';

/// Which day the week starts on in date UIs the app renders itself.
///
/// NOTE: the date picker ([showAppDatePicker], Flutter's `DatePickerDialog`)
/// takes its first day of week from the active locale, and the app does not
/// override it, so this preference does not change the picker. It applies only
/// to date surfaces the app draws directly. See `docs/dev/localization.md`.
enum FirstDayOfWeekPref {
  /// Defer to the platform locale (via `MaterialLocalizations`).
  system('system'),

  /// Start the week on Sunday.
  sunday('sunday'),

  /// Start the week on Monday (ISO-8601).
  monday('monday'),

  /// Start the week on Saturday.
  saturday('saturday');

  const FirstDayOfWeekPref(this.token);

  /// The stable token persisted via `SettingsRepository`.
  final String token;

  /// The [DateTime] weekday constant (Mon=1 … Sun=7) this preference starts the
  /// week on, or `null` for [system] (defer to the platform locale). Provided
  /// so date UIs the app controls can honor the setting without re-deriving it.
  int? get startWeekday => switch (this) {
    FirstDayOfWeekPref.system => null,
    FirstDayOfWeekPref.monday => DateTime.monday,
    FirstDayOfWeekPref.saturday => DateTime.saturday,
    FirstDayOfWeekPref.sunday => DateTime.sunday,
  };
}

/// Resolves a persisted settings value into a [FirstDayOfWeekPref].
///
/// Defensive by design (OWASP: validate untrusted persisted input): `null`, a
/// non-string, or an unrecognized token all fall back to
/// [FirstDayOfWeekPref.system], so a corrupted stored value can never crash or
/// select an out-of-range weekday.
FirstDayOfWeekPref firstDayOfWeekPrefFromStored(Object? stored) {
  if (stored is String) {
    for (final pref in FirstDayOfWeekPref.values) {
      if (pref.token == stored) return pref;
    }
  }
  return FirstDayOfWeekPref.system;
}

/// The seven [DateTime] weekday constants (Mon=1…Sun=7), in the order the week
/// should be drawn under [pref] — the first entry is the week's first day.
///
/// For [FirstDayOfWeekPref.system] this defers to [material]'s
/// `firstDayOfWeekIndex` (an index into `narrowWeekdays`, where `0` = Sunday),
/// matching the fallback [FirstDayOfWeekPref.startWeekday] documents. This is
/// the first real consumer of the preference (ROADMAP G.8): any week-aligned
/// UI the app draws itself can call this instead of re-deriving the ordering.
List<int> orderedWeekdays(
  FirstDayOfWeekPref pref,
  MaterialLocalizations material,
) {
  final start =
      pref.startWeekday ??
      _weekdayFromFirstDayIndex(material.firstDayOfWeekIndex);
  return List<int>.generate(7, (i) => ((start - 1 + i) % 7) + 1);
}

/// Converts a [MaterialLocalizations.firstDayOfWeekIndex] (`0` = Sunday … `6` =
/// Saturday, an index into `narrowWeekdays`) into the matching [DateTime]
/// weekday constant (Mon=1…Sun=7).
int _weekdayFromFirstDayIndex(int index) =>
    index == 0 ? DateTime.sunday : index;
