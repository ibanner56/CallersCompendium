import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_app/src/widgets/app_dropdown_field.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:compendium_app/l10n/app_localizations.dart';
import 'package:compendium_app/src/app_metadata.dart'
    show kProjectEmail, kTranslationFeedbackFormUrl;
import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/app_theme_scope.dart';
import 'package:compendium_app/src/data/custom_date_pattern.dart';
import 'package:compendium_app/src/data/custom_themes_controller.dart';
import 'package:compendium_app/src/data/custom_themes_scope.dart';
import 'package:compendium_app/src/data/date_format_scope.dart';
import 'package:compendium_app/src/data/first_day_of_week_scope.dart';
import 'package:compendium_app/src/data/locale_scope.dart';
import 'package:compendium_app/src/data/regional_formats.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/diagnostics/crash_reporter.dart';
import 'package:compendium_app/src/diagnostics/error_log.dart';
import 'package:compendium_app/src/screens/settings_screen.dart';

import 'support/fake_url_launcher.dart';
import 'support/test_repositories.dart';
import 'support/l10n_harness.dart';
import 'support/screen_size.dart';
import 'support/text_scale.dart';

/// The live notifiers the General section's Language and Formats controls read
/// and mutate, seeded (with validation) from persisted settings — mirroring how
/// `main.dart` wires them so the section behaves in tests exactly as it does in
/// the running app.
typedef _RegionalNotifiers = ({
  ValueNotifier<Locale?> locale,
  ValueNotifier<DateFormatSetting> dateFormat,
  ValueNotifier<FirstDayOfWeekPref> firstDayOfWeek,
});

/// Pumps the [SettingsScreen] with the Language and Formats scopes wired (each
/// seeded from its persisted key, validated), the l10n delegates installed, and
/// opens the General section, where those controls live. Returns the live
/// notifiers so tests can assert that a control change flows through to
/// app-wide state.
Future<_RegionalNotifiers> _pumpRegional(
  WidgetTester tester,
  CompendiumRepositories repos, {
  Size surface = const Size(1200, 1200),
  double textScale = 1,
  Locale? appLocale,
}) async {
  await setScreenSize(tester, surface);

  final dialect = ValueNotifier<Dialect>(Dialect.larksRobins);
  final theme = ValueNotifier<AppThemeSelection>(AppThemeSelection.system);
  final customThemes = CustomThemesController(repos.settings);
  await customThemes.load();
  final dateFormat = ValueNotifier<DateFormatSetting>(
    dateFormatSettingFromStored(
      await repos.settings.get(kDateFormatKey),
      await repos.settings.get(kDateFormatCustomPatternKey),
    ),
  );
  final firstDayOfWeek = ValueNotifier<FirstDayOfWeekPref>(
    firstDayOfWeekPrefFromStored(await repos.settings.get(kFirstDayOfWeekKey)),
  );
  final locale = ValueNotifier<Locale?>(
    localeFromStored(
      await repos.settings.get(kLocaleKey),
      AppLocalizations.supportedLocales,
    ),
  );
  addTearDown(dialect.dispose);
  addTearDown(theme.dispose);
  addTearDown(customThemes.dispose);
  addTearDown(dateFormat.dispose);
  addTearDown(firstDayOfWeek.dispose);
  addTearDown(locale.dispose);

  // The scopes sit above the Navigator (as in the real app) so a narrow
  // surface, where a section opens as a pushed route, still reaches them.
  await tester.pumpWidget(
    MaterialApp(
      locale: appLocale,
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      builder: (context, child) {
        final scaled = textScaleBuilder(textScale)?.call(context, child);
        return RepositoriesScope(
          repositories: repos,
          child: AppThemeScope(
            notifier: theme,
            child: CustomThemesScope(
              controller: customThemes,
              child: ActiveDialectScope(
                notifier: dialect,
                child: DateFormatScope(
                  notifier: dateFormat,
                  child: FirstDayOfWeekScope(
                    notifier: firstDayOfWeek,
                    child: LocaleScope(
                      notifier: locale,
                      child: scaled ?? child!,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
      home: const SettingsScreen(),
    ),
  );
  await tester.pumpAndSettle();

  await tester.tap(find.byKey(const ValueKey('settings-nav-general')));
  await tester.pumpAndSettle();

  return (
    locale: locale,
    dateFormat: dateFormat,
    firstDayOfWeek: firstDayOfWeek,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('renders three live controls (language, date format, first '
      'day of week)', (tester) async {
    final repos = openTestRepositories();
    await _pumpRegional(tester, repos);

    expect(find.byKey(const ValueKey('regional-language')), findsOneWidget);
    expect(find.byKey(const ValueKey('regional-date-format')), findsOneWidget);
    // First day of week is now a live dropdown (ROADMAP G.8: honored by the
    // Programs list's "this week" header strip) rather than a disabled row.
    final tile = tester.widget<ListTile>(
      find.byKey(const ValueKey('regional-first-day-of-week')),
    );
    expect(tile.enabled, isTrue);
    expect(
      find.byKey(const ValueKey('regional-first-day-of-week-dropdown')),
      findsOneWidget,
    );
    expect(find.text('Coming soon'), findsNothing);
  });

  testWidgets(
    'The Language and Formats groups render without overflow at 360x640 and 1.3x '
    'text',
    (tester) async {
      final repos = openTestRepositories();
      await _pumpRegional(
        tester,
        repos,
        surface: const Size(360, 640),
        textScale: 1.3,
      );

      expect(tester.takeException(), isNull);
      for (final key in const [
        'regional-language',
        'regional-date-format',
        'regional-first-day-of-week-dropdown',
      ]) {
        await tester.ensureVisible(find.byKey(ValueKey(key)));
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
    },
  );

  for (final appLocale in AppLocalizations.supportedLocales) {
    testWidgets(
      'Correct a translation opens the feedback form and an email, at '
      '360x640 and 2x text (${appLocale.languageCode})',
      (tester) async {
        final launcher = installFakeUrlLauncher();
        final semantics = tester.ensureSemantics();
        final repos = openTestRepositories();
        await _pumpRegional(
          tester,
          repos,
          surface: const Size(360, 640),
          textScale: 2,
          appLocale: appLocale,
        );
        final l10n = await AppLocalizations.delegate.load(appLocale);

        final form = find.byKey(
          const ValueKey('regional-translation-feedback'),
        );
        final email = find.byKey(const ValueKey('regional-translation-email'));
        for (final (row, text) in [
          (form, l10n.settingsTranslationFeedbackSubtitle),
          (email, l10n.appBootstrapEmailLink(kProjectEmail)),
        ]) {
          await tester.ensureVisible(row);
          await tester.pumpAndSettle();
          expect(
            find.descendant(of: row, matching: find.text(text)),
            findsOneWidget,
          );
          expect(
            tester.getSemantics(row),
            isSemantics(hasTapAction: true, isFocusable: true),
          );
          await tester.tap(row);
          await tester.pumpAndSettle();
        }
        expect(tester.takeException(), isNull);
        expect(launcher.launchedUrls, [
          kTranslationFeedbackFormUrl,
          'mailto:$kProjectEmail',
        ]);
        semantics.dispose();
      },
    );
  }

  test('the translation feedback form URL decodes to what the form shows', () {
    // That the form and its field exist, and that the website links to the same
    // URL, is checked by tools/site/test_render_user_docs.py, which also runs
    // for a change to only those files.
    final parameters = Uri.parse(kTranslationFeedbackFormUrl).queryParameters;
    expect(parameters, {
      'template': 'general_feedback.yml',
      'title': '[Translation]: ',
      'goal': 'Correct a translation. Language: ',
    });
  });

  testWidgets('the date-format dropdown shows the persisted value', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.settings.set(kDateFormatKey, DateFormatPref.ymd.token);
    await _pumpRegional(tester, repos);

    expect(
      tester
          .widget<AppDropdownField<DateFormatPref>>(
            find.byKey(const ValueKey('regional-date-format')),
          )
          .initialValue,
      DateFormatPref.ymd,
    );
  });

  testWidgets('changing the date format persists its key and updates state', (
    tester,
  ) async {
    final repos = openTestRepositories();
    final notifiers = await _pumpRegional(tester, repos);

    await tester.tap(find.byKey(const ValueKey('regional-date-format')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Year-month-day (2026-07-15)').last);
    await tester.pumpAndSettle();

    expect(await repos.settings.get(kDateFormatKey), DateFormatPref.ymd.token);
    expect(notifiers.dateFormat.value, DateFormatSetting(DateFormatPref.ymd));
  });

  testWidgets('selecting Custom reveals the pattern field + legend and a valid '
      'pattern persists and takes effect (#584)', (tester) async {
    final repos = openTestRepositories();
    final notifiers = await _pumpRegional(tester, repos);

    await tester.tap(find.byKey(const ValueKey('regional-date-format')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Custom…').last);
    await tester.pumpAndSettle();

    // The pattern field and its always-visible token legend are revealed.
    expect(
      find.byKey(const ValueKey('regional-date-format-custom-pattern')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('regional-date-format-custom-legend')),
      findsOneWidget,
    );
    // The custom token persists immediately on selection.
    expect(
      await repos.settings.get(kDateFormatKey),
      DateFormatPref.custom.token,
    );

    // Typing a valid pattern persists it and drives the live setting.
    await tester.enterText(
      find.byKey(const ValueKey('regional-date-format-custom-pattern')),
      'MM.DD.YY',
    );
    await tester.pumpAndSettle();
    expect(await repos.settings.get(kDateFormatCustomPatternKey), 'MM.DD.YY');
    expect(
      notifiers.dateFormat.value,
      DateFormatSetting(DateFormatPref.custom, customPattern: 'MM.DD.YY'),
    );
    expect(notifiers.dateFormat.value.effectivePattern, isNotNull);
  });

  testWidgets('a written-out month pattern validates and the legend documents '
      'MMM/MMMM (#632)', (tester) async {
    final repos = openTestRepositories();
    final notifiers = await _pumpRegional(tester, repos);

    await tester.tap(find.byKey(const ValueKey('regional-date-format')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Custom…').last);
    await tester.pumpAndSettle();

    // The legend now documents the written-out month tokens.
    final legend = tester.widget<Text>(
      find.byKey(const ValueKey('regional-date-format-custom-legend')),
    );
    expect(legend.data, contains('MMM'));
    expect(legend.data, contains('MMMM'));

    // A written-out month pattern is accepted (validates to a real pattern).
    await tester.enterText(
      find.byKey(const ValueKey('regional-date-format-custom-pattern')),
      'dd MMM yyyy',
    );
    await tester.pumpAndSettle();
    expect(
      await repos.settings.get(kDateFormatCustomPatternKey),
      'dd MMM yyyy',
    );
    final pattern = notifiers.dateFormat.value.effectivePattern;
    expect(pattern, isNotNull);
    expect(pattern!.monthStyle, MonthStyle.abbreviated);
  });

  testWidgets('an invalid stored custom pattern shows the inline warning and '
      'stays effective-system until corrected (#584)', (tester) async {
    final repos = openTestRepositories();
    await repos.settings.set(kDateFormatKey, DateFormatPref.custom.token);
    await repos.settings.set(kDateFormatCustomPatternKey, 'nope');
    final notifiers = await _pumpRegional(tester, repos);

    const warning =
        "Unrecognized pattern — using the system default until it's corrected.";
    expect(find.text(warning), findsOneWidget);
    expect(notifiers.dateFormat.value.hasInvalidCustomPattern, isTrue);
    expect(notifiers.dateFormat.value.effectivePattern, isNull);

    // Correcting the pattern clears the warning and validates.
    await tester.enterText(
      find.byKey(const ValueKey('regional-date-format-custom-pattern')),
      'yyyy-MM-dd',
    );
    await tester.pumpAndSettle();
    expect(find.text(warning), findsNothing);
    expect(notifiers.dateFormat.value.effectivePattern, isNotNull);
  });

  testWidgets('a persisted valid custom pattern loads into the dropdown and '
      'field (#584)', (tester) async {
    final repos = openTestRepositories();
    await repos.settings.set(kDateFormatKey, DateFormatPref.custom.token);
    await repos.settings.set(kDateFormatCustomPatternKey, 'MM.DD.YY');
    final notifiers = await _pumpRegional(tester, repos);

    expect(
      tester
          .widget<AppDropdownField<DateFormatPref>>(
            find.byKey(const ValueKey('regional-date-format')),
          )
          .initialValue,
      DateFormatPref.custom,
    );
    expect(
      tester
          .widget<TextField>(
            find.byKey(const ValueKey('regional-date-format-custom-pattern')),
          )
          .controller
          ?.text,
      'MM.DD.YY',
    );
    expect(notifiers.dateFormat.value.effectivePattern, isNotNull);
  });

  testWidgets('the language dropdown defaults to System default (null)', (
    tester,
  ) async {
    final repos = openTestRepositories();
    final notifiers = await _pumpRegional(tester, repos);

    expect(
      tester
          .widget<AppDropdownField<Locale?>>(
            find.byKey(const ValueKey('regional-language')),
          )
          .initialValue,
      isNull,
    );
    expect(notifiers.locale.value, isNull);
    // A null value renders the dropdown's hint, so the closed button must still
    // display the localized "System default" label rather than being blank.
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('regional-language')),
        matching: find.text('System default'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('selecting a language persists its tag and updates the notifier '
      'live', (tester) async {
    final repos = openTestRepositories();
    final notifiers = await _pumpRegional(tester, repos);

    await tester.tap(find.byKey(const ValueKey('regional-language')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('English').last);
    await tester.pumpAndSettle();

    // Persisted as a BCP-47 tag and reflected in the live notifier.
    expect(await repos.settings.get(kLocaleKey), 'en');
    expect(notifiers.locale.value, const Locale('en'));
    expect(
      tester
          .widget<AppDropdownField<Locale?>>(
            find.byKey(const ValueKey('regional-language')),
          )
          .initialValue,
      const Locale('en'),
    );
  });

  testWidgets('a persisted locale tag is validated and shown on load', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.settings.set(kLocaleKey, 'en');
    final notifiers = await _pumpRegional(tester, repos);

    expect(notifiers.locale.value, const Locale('en'));
    expect(
      tester
          .widget<AppDropdownField<Locale?>>(
            find.byKey(const ValueKey('regional-language')),
          )
          .initialValue,
      const Locale('en'),
    );
  });

  testWidgets('a garbage persisted locale tag falls back to System default', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.settings.set(kLocaleKey, 'zz-not-a-locale');
    final notifiers = await _pumpRegional(tester, repos);

    // Unknown tag ⇒ null (follow system), never throws or selects it.
    expect(notifiers.locale.value, isNull);
  });

  testWidgets('the first-day-of-week dropdown shows the persisted value', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.settings.set(
      kFirstDayOfWeekKey,
      FirstDayOfWeekPref.monday.token,
    );
    final notifiers = await _pumpRegional(tester, repos);

    expect(
      tester
          .widget<AppDropdownField<FirstDayOfWeekPref>>(
            find.byKey(const ValueKey('regional-first-day-of-week-dropdown')),
          )
          .initialValue,
      FirstDayOfWeekPref.monday,
    );
    expect(notifiers.firstDayOfWeek.value, FirstDayOfWeekPref.monday);
  });

  testWidgets('changing the first-day-of-week dropdown persists its key and '
      'updates state live', (tester) async {
    final repos = openTestRepositories();
    final notifiers = await _pumpRegional(tester, repos);

    // Defaults to System default until changed.
    expect(notifiers.firstDayOfWeek.value, FirstDayOfWeekPref.system);

    await tester.tap(
      find.byKey(const ValueKey('regional-first-day-of-week-dropdown')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sunday').last);
    await tester.pumpAndSettle();

    expect(
      await repos.settings.get(kFirstDayOfWeekKey),
      FirstDayOfWeekPref.sunday.token,
    );
    expect(notifiers.firstDayOfWeek.value, FirstDayOfWeekPref.sunday);
    expect(
      tester
          .widget<AppDropdownField<FirstDayOfWeekPref>>(
            find.byKey(const ValueKey('regional-first-day-of-week-dropdown')),
          )
          .initialValue,
      FirstDayOfWeekPref.sunday,
    );
  });

  testWidgets('a garbage persisted first-day-of-week token falls back to '
      'System default', (tester) async {
    final repos = openTestRepositories();
    await repos.settings.set(kFirstDayOfWeekKey, 'not-a-real-day');
    final notifiers = await _pumpRegional(tester, repos);

    expect(notifiers.firstDayOfWeek.value, FirstDayOfWeekPref.system);
    expect(
      tester
          .widget<AppDropdownField<FirstDayOfWeekPref>>(
            find.byKey(const ValueKey('regional-first-day-of-week-dropdown')),
          )
          .initialValue,
      FirstDayOfWeekPref.system,
    );
  });

  testWidgets('a failed settings.set from a settings handler is logged, not '
      'thrown', (tester) async {
    final sources = <String>[];
    installCaughtErrorLog(_RecordingSink(sources));
    addTearDown(resetCaughtErrorLogForTesting);
    final failing = openTestRepositoriesWithFailingSettings();
    final notifiers = await _pumpRegional(tester, failing.repos);

    await tester.tap(find.byKey(const ValueKey('regional-date-format')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Year-month-day (2026-07-15)').last);
    await tester.pumpAndSettle();

    // The write failed: no unhandled async error, one logged entry, and the
    // live value still flipped first.
    expect(tester.takeException(), isNull);
    expect(sources, hasLength(1));
    expect(sources.single, contains('persist'));
    expect(notifiers.dateFormat.value, DateFormatSetting(DateFormatPref.ymd));
  });
}

class _RecordingSink implements CrashLogSink {
  _RecordingSink(this.sources);
  final List<String> sources;

  @override
  void record(Object error, StackTrace? stack, {required String source}) {
    sources.add(source);
  }
}
