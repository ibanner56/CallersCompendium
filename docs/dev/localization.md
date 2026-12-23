# Localization (i18n)

Caller's Compendium is internationalized with Flutter's first-party stack:
[`flutter_localizations`](https://docs.flutter.dev/ui/accessibility-and-internationalization/internationalization)
plus `flutter gen-l10n`. **English is the source locale** — every user-visible
string starts life in the English template and is referenced from code through a
generated, type-safe `AppLocalizations` API. The translations that ship today
are **machine-generated**. Corrections and new languages from people who speak
them are welcome, and neither needs a code change to appear (see
[Contributing a translation](#contributing-a-translation)).

This document is the contract for the string-extraction work: the framework and
every user-facing UI string have landed, and new strings are added to the ARB as
features land. Follow the conventions here so the app stays consistent.

**Extraction status: every UI string the guard can see is extracted.** The
hard-coded-string guard (see [below](#guarding-against-hardcoded-strings))
scans string literals passed as *widget arguments*. It cannot see prose that is
stored in an enum or a value object and read back later, so those labels must
be routed through `AppLocalizations` **by convention**: keep the data type's
English `label` as a stable key/fallback (and sort key), and add a resolver in
the app layer that switches on the stable identity. The theme gallery and the
custom-theme editor are the worked example — `AppThemeGroup`,
`AppThemeSelection` and `CustomThemeRoles` keep English labels, and
`app_theme_labels_l10n.dart` (`appThemeLabel`, `appThemeDescription`,
`themeEditorRoleLabel`, …) resolves them (CS-47, L10N-02). Brand palette names
are proper nouns and stay literal; user-authored names are user data.

Beyond that, the phased extraction (layers 1–6) is finished:
the framework, shared cross-cutting vocabulary (facet domain-value labels), the
import-gap badge, the `(copy)` title suffix, global/shared chrome, the full
**Settings surface**, all secondary screens and editors (custom fields, dialect
editor, theme editor, recently-deleted, ContraDB import, user guide,
figure-shorthand mappings, reparse-custom-figures), the large chrome widgets
(`collection_picker`, `command_palette`, `update_banner`), and the
**venue-management trio** (`venue_manager_screen`, `venue_editor_sheet`,
`venue_picker`) are all localized. New user-facing strings go straight into the
ARB — the guard keeps widget literals that way.

The only remaining hardcoded English is **intentional and permanent**, in one
bucket:

- **English by design but not guard-flagged (documented only, NOT allow-listed).**
  A file can only be allow-listed if the guard actually flags a literal in it —
  the guard fails on an allow-listed file that has nothing to flag. This surface
  routes its English through a construct the guard does not scan, so it is
  documented here but must stay **off** the allow-list:
  - The diagnostics-log export body `_buildExportText` in
    `diagnostics_section.dart` — it assembles an exported text blob, not a
    UI-widget argument, and is a support artifact that intentionally stays
    English so it reads the same for every maintainer.

**Resolved: exported documents now follow the UI language (#529).** The
plain-text and PDF export builders (`export/dance_text.dart`,
`export/program_text.dart` in `compendium_core`, and `export/dance_pdf.dart`,
`export/program_pdf.dart`, `export/program_matrix_pdf.dart` in the app) used to
emit English field labels regardless of the UI locale. They now render in the
active UI language (see **Exports follow the UI language** below), so all three
PDF builders **left** the allow-list.

**Resolved: service/import errors (was a fourth allow-list file group).** The
data/service-layer curated error messages and import-source labels
(`data/backup_document.dart`, `data/callersbox_online.dart`,
`data/contradb_online.dart`, and the closely-related `data/import_io.dart`) were
previously English-by-design pending a **typed-error refactor**. That refactor is
now done: the Flutter-free data layer throws a typed discriminator
(`UrlFetchFailureReason` on `UrlFetchException`, plus typed `statusCode` /
`timeoutSeconds` fields) or an `ImportFileTooLargeException`, and identifies an
import source by `ImportSourceKind` — never English prose. The presentation layer
maps those to localized ARB strings via `data/import_error_labels.dart`
(`importErrorMessage` / `importFileTooLargeMessage` / `importSourceLabel`, the
same "lives under `data/` but imports `AppLocalizations`" pattern as
`online_search_labels.dart`). Opaque lower-layer/server messages (ContraDB batch
errors, `record.error?.message`) map to a **generic** localized string and are
kept only for `kDebugMode` logging — never surfaced (CWE-209). The
`backup_document.dart` `ArchiveError(message:)` literals are internal diagnostics
that are never shown, so they carry an inline `// i18n-ignore` and the file left
the allow-list. As a result the allow-list is now **empty** — only the
diagnostics-log export body remains English by design, and it is not guard-flagged.

A new or corrected translation requires no code change to appear; adding a
locale is purely additive (see
[Contributing a translation](#contributing-a-translation)).

**Translation coverage is complete, and enforced.** All five shipped locales
(`da`, `de`, `fr`, `ja`, `nl`) carry a real translation for every key in the
English template, and a CI ratchet keeps it that way — see
[The coverage ratchet](#the-coverage-ratchet-no-untranslated-strings). Adding a
user-facing string is therefore no longer complete until it is translated, or
knowingly and visibly exempted.

**File-dialog filter names reach the data layer through `FileDialogLabels`.**
The native open/save dialogs are opened from `data/`, which has no
`BuildContext` and is reached through zero-argument test seams, so the filter
names (in functions such as `backupJsonTypeGroup` and `importUsrTypeGroup`)
cannot be resolved where they are built. The root `MaterialApp.builder` binds
the active `AppLocalizations` to `FileDialogLabels` on every build;
until one is bound (unit tests) the English strings are used. The `fileDialogType*` keys are ordinary ARB keys. Labels
that are only a format name (`JSON`, `CSV`, `TXT, MD`, `iCalendar`, or the
upper-cased extension) are not prose, and stay literals.

## How it's wired

- **`app/pubspec.yaml`** declares `flutter_localizations` (SDK) and sets
  `generate: true` under `flutter:`, which turns on `gen-l10n`. Because the app
  also depends on `material_ui`, the generated
  `AppLocalizations.localizationsDelegates` takes its Material, Cupertino and
  Widgets delegates from `material_ui` (`GlobalMaterialLocalizations.delegates`)
  rather than from `flutter_localizations` directly (#2702).
- **`app/l10n.yaml`** configures generation:
  - `arb-dir: lib/l10n` — where the ARB translation files live.
  - `template-arb-file: app_en.arb` — the English source of truth.
  - `output-localization-file: app_localizations.dart`, `output-class: AppLocalizations`.
  - `nullable-getter: false` — `AppLocalizations.of(context)` is **non-null**;
    the delegates are always wired (see below), so callers never null-check it.
- **`app/lib/l10n/app_en.arb`** is the English template and the source of every
  key. Editing it (and running `flutter pub get` / `flutter gen-l10n`) regenerates
  the Dart under `app/lib/l10n/`.
- **`app/lib/l10n/app_localizations*.dart`** are **generated** and **committed**.
  They are `dart format`-clean and analyzer-clean straight out of `gen-l10n` (the
  file carries `// ignore_for_file: type=lint`), so committing them keeps builds
  and tests independent of generation timing. CI regenerates them deterministically
  via `flutter pub get` before analyze/test/build, so the committed copy stays in
  sync. **After editing `app_en.arb`, always regenerate and commit the result.**
- **`app/lib/main.dart`** installs the delegates and the supported-locale list on
  the root `MaterialApp`:
  - `localizationsDelegates: AppLocalizations.localizationsDelegates`
  - `supportedLocales: AppLocalizations.supportedLocales`
  - `locale: _localeNotifier.value` — the chosen app locale (or `null` = follow
    the system), driven live by `LocaleScope`.
  - `onGenerateTitle: (context) => AppLocalizations.of(context).appTitle` — the
    window/task-switcher title comes from the ARB, not a hardcoded string.

### Locale & regional-format state

Three preferences are persisted via `SettingsRepository` and exposed to the tree
as `InheritedNotifier` scopes (mirroring `AppThemeScope`/`DateFormatScope`):

| Preference        | Scope                 | Key (const)            | Stored as            |
| ----------------- | --------------------- | ---------------------- | -------------------- |
| App language      | `LocaleScope`         | `kLocaleKey`           | BCP-47 tag (`en`)    |
| Date format       | `DateFormatScope`     | `kDateFormatKey`       | enum token           |
| First day of week | `FirstDayOfWeekScope` | `kFirstDayOfWeekKey`   | enum token           |

New preference scopes are added to `_appScopeWrappers` in `main.dart` (outermost
first; `build` folds the list onto the navigator) and to the type list in
`app/test/app_scopes_test.dart`.

`DateFormatScope` carries a `DateFormatSetting` (the enum token plus, for the
`custom` variant, a raw user-entered pattern persisted separately under
`kDateFormatCustomPatternKey`). The custom pattern is validated at the point of
use by `parseCustomDatePattern` (`custom_date_pattern.dart`); an
invalid/empty/over-long value resolves to the system default everywhere it is
consumed — on-screen rendering *and* ContraDB title date detection — while the
settings screen surfaces an inline warning. See #584. The pattern also accepts
written-out month tokens — `MMM` (short name) and `MMMM` (full name) — which
render **localized** month names: `formatEventDate` builds a `MonthNames` table
from `AppLocalizations` (`monthNamesFromL10n`, reusing the existing
`danceEditorMonth*` short names and the `monthFull*` full names) and passes it
into the pure formatter. Title-date detection recognizes written months against
the English month-name allowlist it already uses for its month-name tiers. See
#632.

Read a scope with `Scope.of(context)` (registers a rebuild); change it with
`Scope.notifierOf(context)`, then write it with
`persistSetting(settings, key, value)` (`persisted_preference.dart`), which logs a
failed write instead of throwing; flip the notifier first so the UI reacts at
once. Changing `LocaleScope` updates `MaterialApp.locale`,
so the whole app re-renders in the selected language live. The Language and Formats
groups at the top of the General settings section
(`app/lib/src/screens/settings/regional_settings_tiles.dart`) are the UI for all
three.

The settings-backed preferences, including the three locale and regional-format
scopes above (`Locale?`, `DateFormatSetting` and `FirstDayOfWeekPref`), are
`PreferenceNotifier<T>`s (`app/lib/src/data/persisted_preference.dart`), each
owning its settings key, default, decoder and encoder. They are listed once, in
`_preferences` in `app/lib/main.dart`, which both the reset and the load
iterate; a scope still receives its notifier as a plain `ValueNotifier<T>`, so
the scope API above is unchanged. The one exception is the active dialect: it is
persisted by `DialectLibraryController` (`kActiveDialectRefKey`), not by a
`PreferenceNotifier`, and `_resetAppPreferenceNotifiers` resets it by hand.

Handlers do not call `PreferenceNotifier.persist`; each writes through
`persistSetting` itself. So that the encoding still has one owner, a handler's
written value must be spelled exactly as the descriptor's `encode` applied to the
value it just assigned to the notifier (`selection.name` for
`encode: (v) => v.name`). `tools/ci/check_preference_encode.py` (preflight step
`preference-encode`) fails the build otherwise; to change an encoding, change
the descriptor and every handler the checker then names.

### Security: validate every persisted value (OWASP)

Persisted settings are **untrusted input**. Everything read back on startup is
validated before use — a corrupted, unknown, or hostile value must never crash
startup or select an unsupported option:

- **Locale** — `localeFromStored(stored, supported)` never constructs an
  arbitrary `Locale` from the raw string. It only ever returns a locale that is
  actually in `AppLocalizations.supportedLocales`; a non-string, empty, over-long,
  or unrecognized tag resolves to `null` (follow system). Case/separator
  differences are tolerated and a full tag (`en-US`) falls back to a
  language-only match (`en`).
- **Enums** (`DateFormatPref`, `FirstDayOfWeekPref`) — resolved by token via
  `…PrefFromStored`, which falls back to the safe `system` default for `null`, a
  non-string, or an unknown token.
- **Custom date pattern** (#584/#632/#668) — the raw pattern for
  `DateFormatPref.custom` is untrusted free-form input. `parseCustomDatePattern`
  length-caps it (`kMaxCustomDatePatternLength`), allowlists tokens (`yyyy`/`yy`,
  `MM`/`MMM`/`MMMM`, `d`/`dd`) and separators (`-` `/` `.` space `,`), builds
  only matchers that repeat no group, hold no backreference and put no two
  repeats side by side (one separator repeat between two fields, however many
  separators the pattern writes there), so a failed match cannot backtrack
  out of control (ReDoS), never surfaces raw
  error text, and validates produced dates as real calendar dates within
  1900–2100. Written-out month tokens are matched against a **fixed allowlist**
  of the known month names (a finite, regex-escaped alternation — never a free
  regex over the title), so they add no backtracking risk. Anything
  unrecognized resolves to the system default via
  `DateFormatSetting.effectivePattern`.

## Key-naming convention

Keys are **camelCase** and **area-prefixed** so the flat ARB namespace stays
navigable as it grows past a few thousand strings. Every key gets an `@<key>`
metadata block with a `description`; use ICU placeholders/plurals where relevant.

`app/test/l10n/arb_key_convention_test.dart` enforces the mechanical part on
`app_en.arb`: lowerCamelCase keys, a non-empty `description` on every key, no
orphaned `@key` block, and every ICU argument declared and typed in
`@key.placeholders` (and every declared placeholder used, by English or, as
`wholeBars` is by French, by a translation: decision sheet question 69). The
area prefix is
**not** asserted: the leading segments in use are an observation, and listing
them would make each new feature area a failing build.

| Prefix      | Area                                   | Examples                                      |
| ----------- | -------------------------------------- | --------------------------------------------- |
| `app*`      | app-wide identity                      | `appTitle`                                    |
| `nav*`      | top-level navigation labels            | `navCollection`, `navPrograms`, `navSettings` |
| `settings*` | Settings screens                       | `settingsTitle`, `settingsDateFormatTitle`    |
| `common*`   | shared across screens                  | `commonSystemDefault`, `commonCancel`         |

Guidelines:

- Prefer a `common*` key when a string is genuinely shared; don't force-share
  strings that merely happen to match today.
- Name by **meaning**, not by the English text (`commonSystemDefault`, not
  `commonSystemDefaultText`).
- Placeholders are named and typed in the `@key` metadata, e.g.
  `settingsDateFormatSubtitle` takes `{example}`.
- Language names in the selector are **endonyms** (native names) and live in a
  small in-code map (`nativeLanguageName` in `locale_scope.dart`), not the ARB —
  proper nouns read best in their own language and shouldn't be re-translated per
  UI locale.

## Adding a new UI string

1. Add the key and its `@key` metadata (with a `description`, and a typed
   `placeholders` entry for every `{argument}`) to `app/lib/l10n/app_en.arb`,
   following the convention above.
2. Regenerate and format:
   ```sh
   fvm flutter gen-l10n     # (also runs as part of `flutter pub get`)
   fvm dart format .
   ```
3. Use it in a widget: `AppLocalizations.of(context).yourKey`. For a string with
   a placeholder, it's a method: `AppLocalizations.of(context).yourKey(value)`.
   Write quotes and apostrophes straight (`"`, `'`); the quote-style ratchet
   rejects curly ones in English.
4. Commit the updated `app_en.arb` **and** the regenerated
   `app/lib/l10n/app_localizations*.dart`.

In tests, any `MaterialApp` that renders an l10n-dependent widget must wire the
delegates. Use the shared helper `app/test/support/l10n_harness.dart`:

```dart
MaterialApp(
  localizationsDelegates: testLocalizationsDelegates,
  supportedLocales: testSupportedLocales,
  home: ...,
);
```

## Localizing labels defined in the Flutter-free core (ADR-001)

The `packages/compendium_core` package must **not** import Flutter or
`AppLocalizations` (ADR-001, CI-enforced). Fixed vocabularies defined in core
(such as `DanceStatus`, `Formation`, `Progression`, `DanceForm`, and
`FormationShape`) can't carry their own localized display string. Configurable
vocabularies such as `DifficultyLevel` carry user-authored labels, so the
app-side helper localizes only the shipped IDs and returns custom labels
unchanged:

```dart
// app/lib/src/search/facet_labels.dart
String danceLevelLabel(AppLocalizations l10n, DifficultyLevel level) {
  if (level.id == DifficultyLevel.beginnerId &&
      level.label == DifficultyLevel.beginner.label) {
    return l10n.commonDanceLevelBeginner;
  }
  if (level.id == DifficultyLevel.intermediateId &&
      level.label == DifficultyLevel.intermediate.label) {
    return l10n.commonDanceLevelIntermediate;
  }
  if (level.id == DifficultyLevel.advancedId &&
      level.label == DifficultyLevel.advanced.label) {
    return l10n.commonDanceLevelAdvanced;
  }
  return level.label;
}
```

Call it from widgets: `Text(danceLevelLabel(l10n, dance.level))`. This is the
same pattern used by the earlier layers — `collection_query_labels.dart` (L2),
`program_status_labels.dart` (L3), `online_search_labels.dart` (L4).

**Exports follow the UI language (#529).** Exported documents (the plain-text
and PDF builders) render their field labels in the active UI locale, like the
rest of the app. Because the pure-Dart core renderers (`export/dance_text.dart`,
`export/program_text.dart`) must stay Flutter-free (they can't reach
`AppLocalizations`), localization is **injected** rather than looked up: each
renderer/builder accepts a small pure-Dart **label value object** from
`compendium_core/lib/src/export/export_labels.dart` — `DanceExportLabels`,
`ProgramExportLabels`, `ProgramMatrixExportLabels`. Every field has an English
default (const constructor; the count-based fields are `String Function(int)`
tear-offs), so direct core-package callers and unit tests keep getting
byte-identical English with no arguments.

App call sites resolve the localized labels from `AppLocalizations` through
`app/lib/src/export/export_labels_l10n.dart`
(`danceExportLabels(l10n)` / `programExportLabels(l10n)` /
`programMatrixExportLabels(l10n)`) and pass them into the builder. Content
**values** (formation / status / level names) route through the existing
localized helpers in `search/facet_labels.dart` (`formationLabel`,
`danceStatusLabel`, `danceLevelLabel`); dates go through
`formatEventDate` under the user's Date format setting (System follows the
**device region**, `PlatformDispatcher.locale`, as its numeric `yMd` date, so
it carries the year and shows no month names that could mix with the app
language. `resolveDateLocale` picks the `intl` set: the full language-and-region
tag if Flutter ships it (`en_GB`), else the one shipped `_<CC>` variant for the
country (`en_MX` → `es_MX`), else the small `kRegionDateLocales` table for
single-convention countries (`en_DK` → `da`; also the US and Canada, which have
several shipped sets so the single-variant rule skips them), guarded by a drift
test against `intl`'s locale list, else the language's default. `intl` has no region data to
derive this from. An `intl`-unresolvable tag falls back to
`MaterialLocalizations.formatShortDate`. Date symbols for every Flutter-shipped
locale are registered when `GlobalMaterialLocalizations` first loads, so the
region need not match the app language). Never call `AppLocalizations` from a
core renderer, and never add a Flutter dependency to `compendium_core` — inject a
label object instead.

The **diagnostics-log export body** (`_buildExportText` in
`diagnostics_section.dart`) is the one export that stays English: it's a support
artifact meant to read the same for every maintainer. It is not guard-flagged, so
it is documented here but stays **off** the allow-list.

## Guarding against hardcoded strings

A ratchet test — `app/test/l10n/no_hardcoded_ui_strings_test.dart` — runs inside
the ordinary `flutter test` gate (no extra CI step; it mirrors the `dart:io`
file-walking precedent of `test/data/migration_guard_test.dart`). It walks every
`lib/**.dart` file except the generated `lib/l10n/` (so `lib/main.dart` is covered,
and a test asserts it stays covered) and fails if a **string literal** is passed to
a user-facing constructor/argument (`tooltip:`, `labelText:`, `hintText:`,
`helperText:`, `errorText:`, `semanticLabel:`, `message:`, `hint:`, `helpText:`),
or appears at the top level of a `Text(…)` argument list — so `Text(cond ? 'a' : 'b')`
is caught as well as `Text('a')` (grouping parentheses included: `Text((a ? 'x' : 'y'))`). Prose in a localized app must come from `l10n.*`,
so any such literal is a leak. Pure interpolations, numbers, and punctuation
(`'$count'`, `'• '`, `'—'`) are ignored.

**What the guard cannot see.** A literal nested inside another call's arguments
(`Text(f('a'))`), and — more importantly — prose that is stored in a `String` and
displayed later. The update controller's download errors were exactly that (#1396):
literals passed to `_failDownload(...)` and read back through `downloadError`. No
literal-at-a-widget rule can catch this class, so keep such state **typed**: a
controller records a discriminator (`UpdateDownloadFailure`, `UrlFetchFailureReason`)
and the presentation layer maps it through `l10n` when it renders
(`update/update_failure_labels.dart`, `data/import_error_labels.dart`). A
locale-free controller then cannot hold English text, and the message re-localizes
if the language changes while it is on screen.

- **Allow-list.** Files that intentionally keep English literals would live in
  `app/test/l10n/hardcoded_ui_strings_allowlist.dart`. With extraction complete,
  exports now following the UI language (#529), and the service/import errors
  localized via the typed-error refactor, the list is now **empty**.
  The guard also fails if a listed file no longer exists **or no longer has any
  flagged literal**, so the manifest can't rot and a file can't be parked on it
  once it's clean. That last rule is why the English-by-design surface the guard
  doesn't scan (the diagnostics-log export body) is documented above but
  deliberately kept **off** the list.
- **Escape hatch.** For a literal that is intentionally *not* translatable (a
  brand/proper noun, a single-glyph font specimen, a notation token), append
  `// i18n-ignore` to the literal's line. Keep the line ≤ 80 chars so
  `dart format` doesn't wrap the comment onto the next line.

## Contributing a translation

You do **not** need to write code to translate the app.

1. Copy the English template `app/lib/l10n/app_en.arb` to
   `app/lib/l10n/app_<locale>.arb`. The **filename** uses gen-l10n's underscore
   notation: a bare language code (`app_fr.arb`, `app_ja.arb`), a
   language+region (`app_pt_BR.arb`), or a language+script (`app_zh_Hant.arb` —
   `Hant`/`Hans` are *scripts*, not regions). `@@locale` uses the same
   underscore form (step 2). The equivalent **BCP-47 tag**, used by platform
   metadata and the in-app selector, is the same subtags joined with a hyphen:
   `pt-BR`, `zh-Hant`.
2. **Set the file's `"@@locale"`** to the copied locale (e.g. `"pt_BR"` or
   `"zh_Hant"`). The template still carries `"en"`; leaving it unchanged makes
   gen-l10n see conflicting locale metadata and can misfile your translations.
3. **Translate the string values only**, through `arb_translate.py`. Get the
   queue for your locale, translate the values it hands you, and merge them
   back:
   ```bash
   python3 tools/ci/arb_translate.py extract --locale <locale> > batch.json
   # translate each item's "source" into a {"key": "value"} map, then:
   python3 tools/ci/arb_translate.py apply --locale <locale> --input map.json
   ```
   `apply` is what writes each locale `@key` block's `x-sourceSha256` marker,
   recording the English source text the translation came from, so a later
   English edit fails validation until the translation is refreshed. Editing
   `app_<locale>.arb` by hand instead leaves those markers missing and
   `validate` will reject the file, so re-run `apply` for anything you hand-edit
   — and never write or adjust an `x-sourceSha256` value yourself, since a
   marker you set by hand asserts a translation is current without anyone having
   read the English it claims to match. Leave the keys unchanged, and keep every
   ICU placeholder (e.g. `{example}`) and plural form intact — only the
   surrounding words change, except where a string declares a placeholder for
   a language whose grammar needs it (see `validate` below).

   This step means *translate*, not *fill in*. Never leave (or paste) the
   **English** value in a locale ARB to make a key look done: a key carrying
   English is indistinguishable from a translated one, so it drops out of
   `extract`'s queue permanently and is never offered to a translator again. A
   key you simply **omit** falls back to English *and stays queued*, which is
   strictly better. If you are part-way through a language, delete the keys you
   haven't reached rather than leaving them English — and see the
   [coverage ratchet](#the-coverage-ratchet-no-untranslated-strings) for what
   that means for a brand-new locale.
4. Regenerate the localizations. From the repository root:
   ```bash
   fvm flutter pub get               # workspace-wide
   (cd app && fvm flutter gen-l10n)  # l10n.yaml and the Flutter package live under app/
   fvm dart format .
   ```
   Commit your new ARB together with the regenerated `app_localizations*.dart`.
   Before committing, sanity-check the file with the validator CI also runs:
   ```bash
   python3 tools/ci/arb_translate.py validate --locale <locale>
   ```
   It flags stale English-source markers, missing/renamed placeholders,
   mismatched plural arguments, a wrong `@@locale`, and unsafe content before
   the change ever reaches a build.
5. **Platform manifests:** the OS advertises the languages an app supports from
   each platform's own list, so without an entry a contributed language isn't
   offered by the system. Add the locale to every one:
   - iOS: a `CFBundleLocalizations` array in `app/ios/Runner/Info.plist`
     (`<string>fr</string>`, `<string>pt-BR</string>`, …), using the
     **hyphenated BCP-47 tag** (e.g. `fr`, `pt-BR`, `zh-Hant`), not the
     underscore filename form.
   - iOS: translations of the permission prompts in a new
     `app/ios/Runner/<locale>.lproj/InfoPlist.strings` (copy an existing
     language's file) and of the Share Extension's messages in
     `app/ios/ShareExtension/<locale>.lproj/Localizable.strings`. Each file
     must also be added to its variant group in
     `app/ios/Runner.xcodeproj/project.pbxproj`, or it isn't built into the
     app; Xcode does that when you add the localization there.
   - macOS: `CFBundleLocalizations` in `app/macos/Runner/Info.plist`, with the
     same tag form. macOS `knownRegions` in
     `app/macos/Runner.xcodeproj/project.pbxproj` still lists only `en, Base`;
     the plist entry has not been confirmed on a Mac to be enough on its own.
   - Android 13+: a `<locale android:name="…"/>` line in
     `app/android/app/src/main/res/xml/locales_config.xml`, with the same tag
     form.
   - Windows installer: the Inno `[Languages]` section of
     `packaging/windows/CallersCompendium.iss` is keyed by Inno's English
     language name, not a tag. Add a line matching the existing entries, e.g.
     `Name: "brazilianportuguese"; MessagesFile:
     "compiler:Languages\BrazilianPortuguese.isl"` (one line in the file).

   The Dart side needs nothing further: `resolveSystemLocale`
   (`locale_scope.dart`) matches the device's language list against the
   supported locales and falls back to **English** — not `supportedLocales.first`,
   which is alphabetical (`da`) — when none match.
6. That's it — your language automatically appears in **Settings ▸ General ▸
   Language ▸ App language**, shown by its native name, with no code change. If the
   endonym doesn't yet have an entry in `nativeLanguageName` it falls back to the
   locale tag; add your language there for a nicer label.

## Tooling: assisted translation & validation

Two `tools/ci` helpers speed up translating the app and keep contributed
translations safe: a pure-stdlib Python CLI (`arb_translate.py`) and a JSON
glossary (`i18n_glossary.json`) it reads. The CLI has no network access and no
third-party dependencies, and it treats a translated ARB as **untrusted
input** — community pull requests and the online import/sharing features —
validating it in line with OWASP guidance.

### `tools/ci/arb_translate.py`

A model-agnostic pipeline with three subcommands:

- `extract --locale <code>` — prints the keys still missing, blank, or without a
  marker matching the current English source in `app_<code>.arb` as a JSON
  batch. Each entry carries the English source, its
  `sourceHash`, its `description`, its declared placeholders, and any matched
  **glossary** hints (`tools/ci/i18n_glossary.json`). This is the payload a
  translator — human or model — works from.
- `apply --locale <code> --input <map.json>` — merges a `{key: value}` map into
  `app_<code>.arb`, writing translated values plus adjacent `x-sourceSha256`
  source markers in template key order, refusing any key not in the template
  and any non-string value.
- `validate --locale <code>` / `validate --all` — gates a translation against
  `app_en.arb`: keys must be a subset of the template; every message must keep
  the **same ICU arguments/placeholders** as the source (locale-specific plural
  categories such as `zero`/`few`/`many` are allowed, but a dropped, added, or
  renamed placeholder — or a plural→plain change — fails). One exception: a
  translation may also use a placeholder the English `@key` declares though
  the English text does not use it, and one it uses as a plural must be
  declared a number (decision sheet question 69: French counts "1½ mesure"
  from the whole bars, which `danceFigureBars` declares for it as
  `wholeBars`). Each present value's
  `@key.x-sourceSha256` must match the current English source; `@@locale` must
  match the filename; any other copied `@key` metadata must equal the
  template's; and each value passes a content-safety scan (no C0/C1 control
  characters, no bidirectional-override characters — the Trojan-Source vectors
  — and no `javascript:`/`vbscript:`/`data:text/html` URIs). Non-fatal warnings
  cover HTML-looking tags, non-NFC text, and unusually long expansions.
  A plural's singular branch must print the count: gen-l10n compiles `=1{...}`
  to intl's `one:`, which intl takes for exactly 1 *and* for whatever the
  locale's rule calls `one`, so French `=1{1 danse}` printed "1 danse" for 0.
  Write `=1{{count} danse}`, or whatever placeholder the `other` branch
  prints the count with (French bars print `{bars}`); a singular worded
  without a number ("une fois") needs an `=0` branch, which intl takes for 0
  first. The rule is waived for
  locales whose `one` is exactly 1 and, for the `=0` form, accepts it only
  where `one` adds just 0 (`ONE_MEANS_ONLY_ONE` and `ONE_ALSO_ZERO` in
  `arb_translate.py`, from intl's rules); a new locale is checked until its
  rule has been read. `selectordinal` is not checked: its `one` is "1st".

CI runs `validate --all` (and the tool's own `test_arb_translate.py`) in
[`_checks.yml`](../../.github/workflows/_checks.yml) before the Flutter build,
so a malformed or unsafe translation fails the PR.

### The coverage ratchet: no untranslated strings

`tools/ci/check_arb_translation_coverage.py` fails the build if **any** key in
`app_en.arb` has no real translation in **any** `app_<locale>.arb`. Every locale
is complete today, so the baseline is zero and it hard-fails on the first
regression — there is no count to bump.

**It measures something `validate` deliberately does not.** `validate` requires
a locale's keys to be a *subset* of the template, so a **missing** key passes it
by design: absence is the work queue `extract` reads. That is exactly how the
backlog in [#813](https://github.com/ibanner56/CallersCompendium/issues/813)
grew from 40 to 100 unnoticed — `validate --all` reported `OK … 0 warning(s)` the
whole time. The two checks are complementary and neither subsumes the other:
`validate` asks *"is what's here correct and safe"*, the ratchet asks *"is it
all here"*.

The definition of "untranslated" is **imported from `arb_translate.py`** rather
than reimplemented (`message_keys` / `is_translatable`), so the ratchet and the
extractor cannot drift: a key is untranslated when it is **absent**, **not a
string**, or **blank**. Locales are discovered by globbing `app_*.arb`, so a new
language is covered the moment its file lands. The checker exits `2` — not `0` —
if the template is missing or no locale ARBs are found, because a check that
greens out on an empty input set is worse than no check.

On success it prints a per-locale count, so the number appears in **every** CI
run instead of only when someone thinks to run the extractor. If anything is
allow-listed, the summary line says so — a run that passed **by exception** must
not report itself as a run that passed by coverage.

**The allowlist.** `tools/ci/untranslated_allowlist.json` maps
`{"<locale>": {"<key>": "<reason>"}}` and **starts empty**. A string can be
knowingly shipped untranslated, but only by naming it and saying *why*, in a
diff a reviewer sees. It self-cleans, in the same spirit as
`hardcoded_ui_strings_allowlist.dart`: an entry fails the build once its string
is translated, once its key leaves the template, once its locale doesn't exist,
or if its reason is too short to be a reason. So the list cannot rot into a set
of stale excuses.

**Two known limitations, stated rather than hidden:**

1. **A locale value byte-identical to English passes.** This is the
   paste-English anti-pattern above, and it cannot be caught mechanically:
   several hundred values are *legitimately* identical to their English source
   (`appTitle`, `commonOk`, `Formation` in Danish, German and French,
   `September` in Danish and German), so an identical-to-English rule would
   need a several-hundred-entry allowlist on day one. The mitigation is the
   failure annotation, which names this as the wrong fix and explains why — that
   annotation is what a contributor reads at the moment they decide how to go
   green.
2. **A brand-new locale can pass vacuously.** Step 1 of *Contributing a
   translation* is "copy the template", and a copy has zero missing keys, so a
   half-finished new language greens the ratchet while being mostly English.
   Delete the keys you haven't translated yet (see step 3) and the ratchet
   measures your language honestly.

The first is asserted as a test in
`tools/ci/test_check_arb_translation_coverage.py`, so it stays a documented
property rather than becoming a surprise. The second follows from it.

### The quote-style ratchet: straight quotes in English

`app_en.arb` values use straight `"` and `'` (maintainer decision, 2026-10-31).
`tools/ci/check_arb_quote_style.py` fails any new or edited English value with a
curly quote or apostrophe; `python3 tools/ci/arb_quote_style.py --only KEY...`
is the idempotent normaliser that fixes the reported keys. Values only,
English only; the rule, the exemptions and the reasons are in the module docstrings and in the
[style guide](../user/style-guide.md#app-strings-straight-quotes). The
allow-list (`tools/ci/arb_quote_allowlist.json`) is empty,
so a curly mark in English always fails; `--regenerate` would record a
violation instead of fixing it and is never the way to go green.

### The `arb-translate` Copilot extension

`.github/extensions/arb-translate/` wires the pipeline into the Copilot CLI so
the session model can do the actual translating — no third-party translation
API or extra key required. It exposes `arb_translate_plan` (→ `extract`),
`arb_translate_apply` (→ `apply`, then `validate`), and `arb_translate_validate`.
The model is instructed to preserve every placeholder, honor the glossary, and
emit plain text only. After a successful apply, regenerate and commit exactly as
in [Contributing a translation](#contributing-a-translation) (`fvm flutter
gen-l10n`, then `fvm dart format .`).

The glossary (`tools/ci/i18n_glossary.json`) pins the meaning of dance jargon
(`caller`, `set`, `figure`, `program`, `proper`/`improper`, …) and lists proper
nouns to copy verbatim (`Caller's Compendium`, `ContraDB`, license names).
Where a language has settled on one word for an app term (slot, beat, bar,
break, template, …) the term's note names it per locale. Extend it as new
domain terms enter the UI — it improves both assisted and human translations.

Its `register` map says how each language addresses the user, and `extract`
puts the batch locale's line in the payload as `register`. German uses **du**
throughout (the maintainer's answer to question 22 of the pre-release audit's
decision sheet, 2026-11-27); Dutch uses **je** (an agent's call, the majority
voice when a pre-release audit found three strings using *u*); French uses
*vous* and Danish *du*.

Dutch prose quotes are `“…”` and its apostrophes straight (`programma's`),
with a straight `"` only where a string shows syntax the user types. That is
the December 2026 Dutch review's call, an agent's, taken from the majority of
each in the file before it; the alternative it rejected was the typographic
`’`. The same review settled *beweging* for a move, *melodie* for a tune,
*collectie* for the collection and *callerhistorie* for the calling history,
and recorded them in the glossary. The CSV export's tunes column is still
headed *Deuntjes*, and the circle formation is still *Cirkel* though the
community's word is *kring*: the CSV import reads a column or a value by the
name the language gives it now, so changing either would stop a file exported
earlier from being read back.

`app/test/l10n/translation_terms_test.dart` holds the translations to those
choices: no German string may address the user as *Sie*/*Ihr* (a *Sie* that
opens a sentence and means "they" is listed there, key by key), no Dutch one as
*u*, and where the English names a slot, a beat, a level and so on, the
translation must not use the word the language retired. The French
rules also reject an ordinary space before `; : ? !` or inside `« »`, which
lets the mark wrap onto a line of its own, and the narrow U+202F, which no
bundled font can draw: the space there is U+00A0. (A missing space is not
caught.) A French label for *Remove* says *Retirer*; *Supprimer* is kept for
*Delete* and for destroying data, such as wiping the sync store. When a translation
trips it, use the word it names; if the old word is right in that string,
narrow the rule rather than allow-listing the key silently.

What German-speaking contra, English country and square dance groups call
roles, figures and the parts of an evening, with the pages it was read from, is
in [docs/research/german-dance-terms.md](../research/german-dance-terms.md).
Check a German dance term against it before changing one.

## Text the code puts together

A break slot is stored as the English token `Break`
(`Program.breakSlotText`) in every language, and the database, backups, sync,
data exports and event rules read that token. What a person reads shows the
translated `programsBreakSlotLabel` instead: build such text with
`slotDisplayText` / `templateEntryDisplayText`
(`app/lib/src/utils/slot_display_text.dart`), and pass `breakLabel` to
`ProgramExportLabels` for printed and shared set lists. An edit field that
shows the label writes the token back while the label is left as it was
(`storedSlotText`).

Lists and sentences joined in Dart use the UI language's punctuation:
`commonListSeparator` (`, `; Japanese `、`), `commonClauseSeparator` for items
that may contain commas, and `joinSentences` (`app/lib/src/utils/l10n_joins.dart`,
built on `commonSentencePair`) for whole sentences, which Japanese writes with
nothing between. New code shouldn't `join(', ')` or `join(' ')` text a person
reads; older screens that still do (the dance editor, Custom Figures and import
review, among others) have not been converted yet.

## Known limitation: system date pickers

The app's date picker (`showAppDatePicker`, which opens Flutter's
`DatePickerDialog`) takes its **first day of week from the active locale**, so
it always follows the locale, regardless of the app's first-day-of-week
preference. The app builds that dialog itself, so it could wrap it in a
`MaterialLocalizations` override that changes the first day of week; it does
not do so today.

The first-day-of-week preference (ROADMAP G.8) does have a live consumer: the
Programs list's "this week" header strip (`WeekdayHeaderStrip`) column-orders
its seven day cells starting at `FirstDayOfWeekScope.of(context)` (falling back
to the platform locale's `MaterialLocalizations.firstDayOfWeekIndex` for
`FirstDayOfWeekPref.system`, via `orderedWeekdays()` in `regional_formats.dart`).
The First day of week dropdown in the General settings section is live — changing it updates
the strip immediately app-wide, the same instant-notifier-then-persist pattern
as the date-format control.

## Known limitation: the User guide is English only

The bundled guide (`app/assets/docs/user/`, mirrored from `docs/user/`) has one
English set. For any app language other than English, `UserGuideDocView` shows
the `userGuideEnglishOnly` notice above every page — the hub and a page a help
link opens directly alike. Translating the guide is not planned (maintainer
decision `guide-language` = (a), 2026-10-29: a one-line notice).
