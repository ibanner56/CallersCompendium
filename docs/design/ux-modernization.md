# Design: UX modernization — visual design system & interaction polish

*New initiative (not previously on the roadmap), drafted 2026-07-13. Conforms to
[research/accessibility-baseline.md](../research/accessibility-baseline.md) and
upgrades the screens defined in [design/ux.md](ux.md) without re-scoping their
information architecture. Visual approach: **Refined Material 3** — stay native,
add a real design-system layer. No heavy third-party UI kit.*

*Status: built. The tokens and theme (`app/lib/src/theme/`), the bundled
Fraunces and Atkinson Hyperlegible fonts, the theme gallery (§4A), custom
themes (§4B) and the sectioned Settings (§4C) all ship. §0's summary, the
"before" text of §3 and §4, and all of §5 to §8 describe the app as it was, or
the change as planned, when this was drafted. Where they differ from
[ux.md](ux.md), §1 or §4A to §4C, those win.*

## 0. Summary & decisions

The app is functional but visually unfinished: the entire theme is two inline
lines in `app/lib/main.dart` —
`ThemeData(useMaterial3: true, colorSchemeSeed: Colors.indigo)` for light and the
same seed for dark. There are no design tokens, no custom typography, no
component/density styling, and the light/**dark**/**high-contrast** trio promised
in `ux.md` is missing its high-contrast theme. Dense, form-heavy screens (dance
editor, facet panel, advanced query builder, program builder, matrix) inherit
default Material styling and read as cluttered.

This document is the contract for fixing that. Decisions locked with the tech
lead:

| Decision | Choice |
|---|---|
| Visual approach | Refined Material 3, native, no third-party UI kit |
| Brand palette | **"Blue Hour"** — cool daylight/petrol canvas with warm lantern-amber accents (evolved from the original warm "Hearth") |
| Typography | **Fraunces** (display/headings) + **Atkinson Hyperlegible** (body/UI/Perform) |
| Fonts delivery | Bundled offline as `pubspec.yaml` assets — **no `google_fonts`** runtime fetch (local-first) |
| High-contrast | One dark-based HC theme, **shared with Phase 5 Perform mode** |
| Theme selection | User-selectable: System / Light / Dark / High-contrast |
| Theme gallery (net-new) | Beyond System/Light/Dark/HC, a curated set of **IDE-inspired palettes** (Solarized, Atom One, Monokai, One Dark Pro, Noctis…). Each is a full, contrast-validated `ColorScheme` that bakes in its own contrast **and** background darkness ("omega": true-black / deep / charcoal / grey). Users pick a whole theme — **no separate contrast/omega sliders.** Extends the §4 switcher (see §4A). |

*Considered alternative:* palette "Fiddle & Brass" (garnet / forest / brass) —
bolder and more saturated, but its garnet primary visually competes with the red
`error` role, so Hearth was chosen for calmer long-session legibility and to keep
green free to mean "ready/valid".

## 1. Design-system foundation

### 1a. Color tokens — palette "Blue Hour" *(default)*

Full `ColorScheme`s (not just a seed — a seed cannot reliably hit the 7:1 Perform
target). Every pairing below was validated with WCAG contrast math; ratios are
targets to re-confirm in a contrast test during UX-0. The default evolved from
the original warm "Hearth" palette to **"Blue Hour"**: a cool daylight/petrol
canvas with a shared warm lantern-amber accent family, so light and dark read as
one identity.

**Light** *(cool daylight canvas, warm amber accents)*

| Role | Hex | On-color | Ratio |
|---|---|---|---|
| primary | `#9A5312` (amber) | `#FFFFFF` | 5.80 |
| primaryContainer | `#FFDCC2` | `#331200` | 13.26 |
| secondary | `#8C4A43` (dusty rose) | `#FFFFFF` | 6.61 |
| secondaryContainer | `#FFDAD3` | `#3A0906` | 13.28 |
| tertiary | `#6E5A16` (wheat-gold) | `#FFFFFF` | 6.69 |
| tertiaryContainer | `#F5E7A8` | `#221B00` | 13.78 |
| error | `#BA1A1A` | `#FFFFFF` | 6.46 |
| surface / onSurface | `#F4F6FA` | `#1A222C` | 14.83 |
| onSurfaceVariant | `#48515C` | (on surface) | 7.44 |
| surfaceContainerHighest | `#E3E8EF` | (on surface) | 13.03 |
| outline (borders, ≥3:1) | `#727C87` | — | 3.92 |

**Dark** *(default "Blue Hour" — deep petrol-indigo canvas with warm lantern-amber accents)*

| Role | Hex | On-color | Ratio |
|---|---|---|---|
| primary | `#FFB784` | `#4A2400` | 8.01 |
| primaryContainer | `#6B3D12` | `#FFDCC2` | 7.07 |
| secondary | `#E4A9A0` | `#45201C` | 7.10 |
| secondaryContainer | `#5E332E` | `#FFDAD3` | 8.16 |
| tertiary | `#D8C98A` | `#382F09` | 8.01 |
| tertiaryContainer | `#4F461F` | `#F5E7A8` | 7.57 |
| error | `#FFB4AB` | `#690005` | 7.72 |
| surface / onSurface | `#121A24` | `#E7ECF1` | 14.73 |
| onSurfaceVariant | `#B4C1CE` | (on surface) | 9.56 |
| surfaceContainerHighest | `#253241` | (on surface) | 10.96 |
| outline (borders, ≥3:1) | `#7B8896` | — | 4.84 |

**Soft Dark** *(Default group — a dimmed sibling of Dark for lit rooms)*

Same warm lantern-amber accents and content colors as Dark, on a lighter,
softer petrol-slate canvas — the same relationship GitHub Dark has to its
dimmed variant. Only the surface band and outline-on-surface shift; every
accent/container pair is inherited from Dark and unchanged. All pairs clear AA.

| Role | Hex | On-color / vs | Ratio |
|---|---|---|---|
| surface / onSurface | `#1E2A38` | `#E7ECF1` | 12.24 |
| onSurfaceVariant | `#B4C1CE` | (on surface) | 7.94 |
| surfaceContainerHighest | `#303D4C` | (on surface) | 9.31 |
| outline (borders, ≥3:1) | `#7B8896` | (on surface) | 4.02 |
| primary (focus ring, ≥3:1) | `#FFB784` | (on surface) | 8.56 |

### 1b. High-contrast / Perform tokens (shared, dark-based, target ≥7:1)

High-contrast defeats tonal/elevation cues, so components in this theme are
**outline-driven** (real borders) with a high-visibility focus ring. This theme
is co-owned with Phase 5 Perform mode.

| Pairing | Hex | Ratio |
|---|---|---|
| onSurface `#FFF3EC` / surface `#0A0705` | body | 18.44 |
| onPrimary `#000000` / primary `#FFD9C9` | actions | 16.02 |
| onSecondary `#000000` / secondary `#B2F1BD` | accents | 16.21 |
| error `#FFB4AB` / surface | alerts | 11.83 |
| focus ring `#FFD54A` / surface (≥3:1) | focus | 14.22 |
| outline `#FFF3EC` / surface (≥3:1) | borders | 18.44 |

**Hover, focus and pressed fills.** A hovered, keyboard-focused or pressed row,
menu entry or text button paints a translucent fill behind its text (`StateFills`, #3104).
Material's own fills pull the background toward the text, so the app computes
one tint for each theme and uses it, at different strengths, for all of them.
The tint is chosen so that text stays at 4.5:1 (7:1 in High contrast) and
borders and status icons at 3:1 under every combination of the fills. A custom
theme's colours that miss their bar at rest are made no worse, unless the theme
mixes dark text on some backgrounds with pale text on others: then only its main
text is safe.

- **Colour** (maintainer, 2026-12-25): the theme's own background colour,
  deepened. Where that would be too faint to notice (Light, Noctis) or the
  background is gray, it is the focus ring's colour. High contrast always uses
  its ring's.
- **Strength** (maintainer, 2026-12-25): "Medium" of the three compared. Every
  theme aims for the same visible difference (CIEDE2000 8.5 for focus), and
  gets less where its text leaves no room.

Snackbar buttons and buttons on notices and banners sit on other backgrounds,
so they get a tint computed for theirs (`StateFills.on`). Material's
`SnackBarAction` cannot be given one, so the app uses `AppSnackBarAction`.

Buttons with a fill of their own have tints of their own too:

- **Solid buttons** (Save, Delete, the marked dance start) light up in a shade
  of their own colour, deeper under a pale label and paler under a dark one
  (`StateFills.solid`; maintainer, 2026-12-25, chosen over a tint like the
  pale fills', which turned them gray in some themes).
- **Pale fills** (tonal buttons, a selected segment, the online search toggle
  while on, the floating button) get a tint computed for their background
  (`StateFills.on`). A selected segment does not share the unselected one's,
  which made the two look alike.

Icon buttons, menu buttons and unselected segments take the rows' tint. Buttons
that Material builds and colours itself keep Material's fills. Action icons in
an app bar stay at 3.3:1 or better, over the 3:1 an icon needs. These fall below
3:1 in some themes while hovered, focused and pressed together:

- the date picker's month arrows (most themes) and its pencil (half of them)
- the time picker's keyboard button (five themes)
- a snackbar's close button (two themes, at 2.9:1 or better)

A button inside a hovered row lies on two hover fills, which the tint is not
computed for: pressed, its label falls just short in four themes (4.48:1; in
High contrast, just short of 7:1).
`state_fills_contrast_test.dart` holds every bundled theme to these bars.

**Keyboard focus.** The focus fill changes a control's colour more than its
brightness, and is too faint to find across a room. `FocusRingLayer` draws the theme's `focusRing` at
`focusRingWidth` (2px primary; 3px yellow `#FFD54A` in HC) as an outline 2px outside the
keyboard-focused control, above every route, for every control including those
whose Material themes cannot draw one (list tiles, navigation rail/bar,
checkboxes, switches, radios). Text fields keep their own focused border
instead. `palette_contrast_test.dart` holds the ring to 3:1 against every
surface tier in every scheme.

**Motion.** `AppMotion` names the five animation durations in use
(120 / 200 / 250 / 500 / 1400 ms). With the in-app Reduce motion switch on, the
theme swaps in instant page transitions and an instant `ExpansionTile`, and
every `showDialog` / `showModalBottomSheet` call passes
`AppMotion.styleFor(context)` (a source-scan test enforces it), since dialogs
and sheets have no theme hook for their animation. Flutter's `showDatePicker`
takes no animation style, so the app opens the date picker through
`showAppDatePicker`, which builds the same `DatePickerDialog` and passes the
style; the scan also rejects the bare picker helpers. On iOS and macOS the
instant page transition is the Cupertino one at zero duration, because the
edge swipe back lives in that transition builder.

### 1c. Typography

- **Display / headings: Fraunces** — a warm optical-size serif; character
  without kitsch. Variable font (opsz/wght).
- **Body / UI / Perform: Atkinson Hyperlegible** — designed by the Braille
  Institute for low-vision legibility. Directly serves the older-caller audience
  and the accessibility baseline; crisp small, scales without bound in Perform.

- **A diagram's picture: DejaVu Sans Mono** (`AppTypography.diagram`), on
  screen and in print. Its columns must line up, so every character needs one
  width, and it has the arrows, box lines and music notes that pictures use. The
  app bundles a subset, under the Bitstream Vera license. (An implementation
  choice for [#3333](https://github.com/ibanner56/CallersCompendium/issues/3333),
  not the maintainer's. Rejected: the device's own fixed-width font, which
  differs from one device to the next and isn't there for print.)

Proposed M3 `TextTheme` (sizes in logical px):

| Style | Family / weight | display | headline | title | body | label |
|---|---|---|---|---|---|---|
| large | — | 57 Fraunces w600 | 32 Fraunces | 22 Atkinson w700 | 16 Atkinson w400 | 14 Atkinson w700 |
| medium | — | 45 | 28 | 16 | 14 | 12 |
| small | — | 36 | 24 | 14 | 12 | 11 |

Atkinson Hyperlegible ships at 400 and 700 only, so its styles use exactly
those weights (labels 700, Perform body 400). Screen titles in the app bar,
empty-state titles and dialog titles use Fraunces, with app-bar titles leading
rather than centred on every platform.

Perform mode uses its own scale: Atkinson w400, a 24 px body and 28 px section
headers, multiplied by the caller's size (**no upper bound**) or fitted to the
card by auto-size. Bold follows the device setting. Font and line spacing are
fixed, as `accessibility-baseline.md` allows.

### 1d. Spacing, density, shape, elevation

- **Spacing:** 4px base grid — tokens `space` 4 / 8 / 12 / 16 / 24 / 32 / 48, plus a 2 for optical insets (`AppSpacing.xxxs`). `EdgeInsets` takes tokens, never number literals, and corner radii take `AppShapes`; `app/test/theme/spacing_literals_test.dart` and `radius_tokens_test.dart` fail on a literal, and `tools/codemod/spacing_tokens.py` rewrites them.
- **Density:** desktop lists/tables/matrix use `VisualDensity.compact`; touch
  surfaces use comfortable density; selected adaptively by platform.
- **Shape:** corner radii 8 / 12 / 16, dialogs 28.
- **Elevation:** prefer tonal `surfaceContainer` tiers over drop shadows (M3
  idiom). App bars keep the canvas colour when content scrolls under them (no
  scrolled-under tint). Every scheme, built-in and gallery, defines the full
  ladder — Lowest, Low, default, High, Highest, Dim, Bright — so cards and
  bottom sheets (Low), popup and anchored menus and nav bars (default), dialogs
  (High) and filled inputs (Highest) each sit on their own tone instead of
  falling back to `surface`; the wide-layout autocomplete option list sits on
  the menu tier too, and the date and time pickers on the dialog tier. The HC
  theme keeps the tiers and adds a visible outline to cards, dialogs, bottom
  sheets, popup menus, anchored (`MenuAnchor`) menus, autocomplete option
  lists, the date and time pickers, icon buttons, and the menu of every
  dropdown. Every dropdown is a `DropdownMenu`, through the shared
  `AppDropdownField`: a form field's closed field takes the app's filled input
  theme, and a list row's trailing control (Settings rows, the dialect
  editor's Add pickers, the advanced query's match and figure pickers) is its
  `compact` variant, the value and an arrow over a thin underline with no
  filled box. A compact field has no label of its own on screen. A Settings
  row's or the advanced query's carries the name shown beside it as its
  `semanticLabel`, so its semantics node holds the name with the value, not
  the value alone (#2906); the dialect editor's Add pickers are named by their
  hint instead. A source-scan test lists every dropdown with no name of its
  own.
  No plain `DropdownButton` is left: Flutter paints its menu with
  a fixed decoration that no theme can outline, and a source-scan test keeps
  it out.

### 1e. Structure — new `app/lib/src/theme/`

Replaces the two inline lines in `main.dart`:

- `color_schemes.dart` — `const ColorScheme`s (light / dark / soft dark / high-contrast).
- `app_typography.dart` — `TextTheme` + font-family constants.
- `app_spacing.dart`, `app_shapes.dart` — spacing/shape tokens.
- `component_themes.dart` — sub-themes for FilledButton/OutlinedButton, Chip,
  Card, ListTile, **InputDecoration**, NavigationRail/NavigationBar, Dialog.
- `app_theme_extension.dart` — a `ThemeExtension` for semantic tokens M3 lacks
  (see §2); always paired with icon+text, never color-only.
- `app_theme.dart` — assembles `AppTheme.light` / `.dark` / `.highContrast`;
  consumed by `main.dart`; theme mode driven from Settings (§4).

## 2. Semantic extension tokens (`AppThemeExtension`)

Mapped onto palette roles so they auto-adapt across light/dark/HC. **Every token
pairs color with an icon + text label** — no color-only meaning
(accessibility-baseline "Perceivable"). Keyed to the **actual** domain enums in
`compendium_core` (verified against the code):

**`ProgramStatus` — `{ draft, finalized, performed }`** (already rendered as
icon+text by `program_status_chip.dart`; tokens add theme-driven color):

- `statusDraft` → onSurfaceVariant, eased by `_chipSafe` (below) + `edit_note_outlined` "Draft"
- `statusFinalized` → a "done" green + `check_circle_outline` "Finalized": the
  palette's secondary when it is already green-to-cyan, otherwise a green
  derived from primary's saturation and lightness, made to clear 3:1 as an icon
  (`AppThemeExtension._doneColor`). Secondary alone failed in Blue Hour, where it
  is a dusty rose; primary alone failed in High contrast, Monokai and Gruvbox,
  where it is red or orange — either way a finished program read like a warning.
  `status_chip_contrast_test.dart` holds every bundled palette to it: Finalized
  at least 60° in hue from Broken and 30° from Performed.
- `statusPerformed` → tertiary, eased by `_chipSafe` + `event_available_outlined` "Performed"

**`DanceStatus` — `{ active, deprecated, broken, draft, variation }`** (already icon+text in
`dance_list_tile.dart`):

- `statusActive` → no chip (default)
- `statusDeprecated` → onSurfaceVariant, eased by `_chipSafe` + `history_toggle_off` "Deprecated"
- `statusBroken` → error, eased by `_chipSafe` + `report_problem_outlined` "Broken".
  Everforest Light (and a custom theme copied from it, until a role Broken is
  derived from is edited) keeps a hand-picked coral, #DE524A, instead:
  `GalleryPalettes.statusBrokenFor`.

- `draft` → statusDeprecated + `edit_note_outlined` "Draft"
- `variation` → statusDeprecated + `alt_route` "Variation"

`AppThemeExtension._chipSafe` eases each status token (Finalized's green
included) toward the surface only as far as the chip's `onSurface` label needs
to clear AA on the token's 10% tint, laid over the canvas, a card or sheet
(`surfaceContainerLow`), or the dance details card (`surfaceContainer`, which
also carries menus and navigation bars; #3082). The token stays at least 3:1
against those three as a border. A token can still fall just under 3:1 against
its own tint, so the icon is drawn in `AppThemeExtension.statusIconColor`: the
token moved toward `onSurface` only as far as it needs to clear 3:1 on the tint
over the canvas and `surfaceContainerLow`, and the token itself wherever it
already does. Only what sits on the dance details card, the choreography
check's strip and the dance status banner, asks for the icon to clear 3:1 over
`surfaceContainer` too (`onContainer`); for every other icon that tier is left out, since it would
darken icons (Finalized's green, the Archived chip's outline) on chips that
never sit there. `palette_contrast_test.dart` checks the label, icon and border
in every scheme. Chips on dialogs are not covered.

**Other semantic tokens:**

- `dialectAccent` → tertiary hue for the underline on recognized dialect terms
  in text fields (`LingoTextEditingController`).
- `perform*` → `performSurface` / `performOnSurface` / `performAccent` /
  `performFocus` = the HC tokens in §1b.

> Correction from an earlier draft: the invented `inProgress` / `ready` /
> `conflict` / `archived` statuses do **not** exist in the model and were dropped.

## 3. Fonts — `app/pubspec.yaml` registration

The existing `assets/fonts/Roboto-VariableFont.ttf` entry is a raw **asset**, not
a registered font family, so `fontFamily: 'Roboto'` won't reliably resolve to the
bundled asset until it's registered — depending on platform/system fonts it may
instead pick up a system Roboto or the platform default. We establish the
convention (keeping Roboto as a documented fallback):

```yaml
flutter:
  fonts:
    - family: Fraunces                 # display / headings (serif, OFL)
      fonts:
        - asset: assets/fonts/Fraunces-VariableFont.ttf
    - family: AtkinsonHyperlegible     # body / UI / Perform (OFL, low-vision)
      fonts:
        - asset: assets/fonts/AtkinsonHyperlegible-Regular.ttf
        - asset: assets/fonts/AtkinsonHyperlegible-Bold.ttf
          weight: 700
        - asset: assets/fonts/AtkinsonHyperlegible-Italic.ttf
          style: italic
    - family: Roboto                   # fallback
      fonts:
        - asset: assets/fonts/Roboto-VariableFont.ttf
```

Atkinson ships static weights; Fraunces is variable (opsz/wght) — drive headings
via `FontVariation`, or register named instances for fixed weights.

## 4. Theme-switcher wiring (net-new)

Verified in code: `settings_screen.dart` currently hosts only the dialect
`RadioGroup`; there is no `ThemeMode` selector. We copy the existing dialect
pattern exactly. Because high-contrast is not a `ThemeMode` value, model four
explicit selections:

```dart
enum AppThemeSelection { system, light, dark, highContrast }
```

- `app/lib/src/data/app_theme_scope.dart`: `AppThemeScope extends
  InheritedNotifier<ValueNotifier<AppThemeSelection>>` — placed **alongside the
  existing `ActiveDialectScope`** (verified to live in `src/data/`), not under
  `src/theme/`. The `src/theme/` foundation (tokens, `ColorScheme`s, `AppTheme`)
  stays presentation-only; the scope is runtime app state, so it belongs with the
  other data scopes.
- Persist via `repos.settings.set(kAppThemeKey, …)`, load on boot — mirrors
  `kActiveDialectKey` + `_onDialectChanged`. Define a `const String kAppThemeKey =
  'theme_mode';` in `src/data/settings_keys.dart` rather than a bare string
  literal.
- `main.dart` `MaterialApp`:
  ```dart
  theme: AppTheme.light,
  darkTheme: AppTheme.dark,
  highContrastTheme: AppTheme.highContrast,      // bonus: OS a11y HC flag
  highContrastDarkTheme: AppTheme.highContrast,
  themeMode: selection.toThemeMode(),            // system / light / dark
  // when selection == highContrast: force theme + darkTheme = AppTheme.highContrast
  ```
  The `AppThemeScope` slots into the existing `builder:` next to
  `ActiveDialectScope`.
- `settings_screen.dart`: add an **"Appearance"** section — a `RadioGroup`
  (System / Light / Dark / High-contrast), each option labelled + described, with
  a small live preview swatch. Our in-app selector is the source of truth; the OS
  high-contrast flag is a bonus path, not the only route to HC.

## 4A. Theme gallery — palette picker (net-new; extends §4)

The default Blue Hour palette + System/Light/Dark/High-contrast (§4) covers the
baseline, but callers coming from code editors expect their favorite look. This
section adds a **theme gallery**: a curated set of selectable palettes inspired
by the most-used IDE themes. Each gallery palette bakes in its own brightness,
contrast character, and **background darkness ("omega")** — true-black vs
deep-saturated vs warm-charcoal vs blue-grey vs paper-white. The user selects a
*whole theme*; there are **no separate contrast or omega sliders** (that
complexity is pre-resolved by curating the set).

This is purely additive to the UX-0 foundation shipping in **PR #45** — it
reuses `AppColorSchemes`, `AppTheme`, `AppThemeScope`, and the Settings
"Appearance" plumbing rather than introducing a parallel system.

### 4A.1 Model — extend, don't replace

Grow the existing `AppThemeSelection` (§4) from a 4-value *mode* enum into a
small **palette registry**. `system` stays special (follows the OS light/dark
setting using the Blue Hour family); every other value pins one specific,
contrast-validated `ColorScheme`.

```dart
enum AppThemeSelection {
  system,               // follow OS → Blue Hour light/dark (unchanged)
  light,                // Blue Hour light (unchanged)
  dark,                 // Blue Hour dark  (unchanged)
  softDark,             // Blue Hour dark on a softer, lighter canvas (Default group)
  highContrast,         // ≥7:1, shared with Perform (unchanged)
  // Gallery palettes (§4A) — light.
  blulocoLight, githubLight,
  catppuccinLatte, gruvboxLight, everforestLight, rosePineDawn,
  ayuLight, tokyoNightLight, nordLight, kanagawaLotus,
  noctisLilac, vitesseLight,
  // Gallery palettes (§4A) — dark.
  oneDarkPro, monokai, noctis, dracula, nord,
  tokyoNight, gruvboxDark, catppuccinMocha, githubDark,
  everforestDark, rosePine, ayuMirage, cutiePro, pinkAsHeck,
  zenburn, shadesOfPurple, catppuccinFrappe, synthwave84,
}
```

- **Persistence is backward-compatible.** The stored value is still the enum
  `.name` under `kAppThemeKey` (`'theme_mode'`), so existing
  `system`/`light`/`dark`/`highContrast` selections keep resolving; new palettes
  are simply new names.
- Each value gains three resolvers used by the wiring + settings UI:
  `Brightness get brightness`, `ColorScheme get scheme` (from an extended
  `AppColorSchemes`, or a `paletteSchemes` map), and a `group` for the gallery UI
  (System · Default · Light · Dark).
- **No per-palette bespoke code.** `AppTheme._build(ColorScheme)` (§1e, #45)
  already turns *any* `ColorScheme` into full `ThemeData` (typography, adaptive
  density, visible focus, and the `AppThemeExtension` semantic tokens), so a new
  palette is "one validated `ColorScheme` + one enum entry."

### 4A.2 `main.dart` wiring — generalize the high-contrast special-case

UX-0 (#45) special-cases high-contrast by forcing both `theme`/`darkTheme` to
`AppTheme.highContrast` with `themeMode: dark`. Generalize that single branch:

- `system` → `theme: AppTheme.light`, `darkTheme: AppTheme.dark`,
  `themeMode: system` (today's behavior).
- any pinned palette → build its `ThemeData` once, set it on **both** `theme`
  and `darkTheme`, and set `themeMode` from `selection.brightness`
  (light palette ⇒ `ThemeMode.light`, dark palette ⇒ `ThemeMode.dark`).

The `highContrastTheme`/`highContrastDarkTheme` slots and the OS high-contrast
path stay exactly as in §4.

### 4A.3 The initial gallery

Anchor ("identity") colors below make each palette recognizable; the **full
30-role `ColorScheme` per palette is derived and WCAG-validated during
implementation** (§4A.4), the same process that produced Hearth in §1a. Exact
per-role hex against each source palette is an implementation deliverable.

| Palette | Mode | Background — "omega" | Foreground | Signature accents | Inspired by |
|---|---|---|---|---|---|
| **Blue Hour** *(default, ships in UX-0)* | light+dark+HC | `#F4F6FA` / `#121A24` | `#1A222C` / `#E7ECF1` | light: amber `#9A5312` · dusty-rose `#8C4A43` · wheat-gold `#6E5A16` — dark: lantern-amber `#FFB784` · dusty-rose `#E4A9A0` · wheat-gold `#D8C98A` | house palette (§1a/§1b) |
| Bluloco Light | light | `#F9F9F9` cool-neutral | `#383A42` | `#275FE4` `#23974A` `#823FF1` `#D52753` | Bluloco Light (uloco) |
| One Dark Pro | dark | `#282C34` blue-grey | `#ABB2BF` | *(refined One Dark accents)* | One Dark Pro |
| Monokai | dark | `#282C34` charcoal | `#ABB2BF` | `#E06C75` `#98C379` `#C678DD` `#F44747` | One Monokai (azemoh) — Monokai syntax on One Dark's canvas |

*(Noctis is now a single dark entry in the Dark section; Noctis Lilac is a single light entry in the Light section — see the "Noctis" note below.)*

**Expanded gallery (UX-7).** Following UX-6, the gallery was widened with the
most-requested industry/hobbyist favorites, spanning the hue spectrum in both
modes. Each is derived + AA-validated by the same `GalleryPalettes._build`
process (`app/lib/src/theme/palette_schemes.dart`), so
adding one is just "identity colors + one enum entry":

| Palette | Mode | Background | Signature hue | Inspired by |
|---|---|---|---|---|
| GitHub Light | light | `#FFFFFF` | neutral blue | GitHub |
| Catppuccin Latte | light | `#EFF1F5` | pastel mauve | Catppuccin |
| Gruvbox Light | light | `#FBF1C7` | warm amber | Gruvbox |
| Everforest Light | light | `#FDF6E3` | soft green | Everforest |
| Rosé Pine Dawn | light | `#FAF4ED` | rose / iris | Rosé Pine |
| Ayu Light | light | `#FAFAFA` | bright amber | Ayu |
| Tokyo Night Light | light | `#E1E2E7` | crisp indigo | Tokyo Night (Day) |
| Nord Light | light | `#ECEFF4` | arctic blue | Nord (Snow Storm) |
| Kanagawa Lotus | light | `#F2ECBC` | sumi-e ink | Kanagawa (Lotus) |
| Dracula | dark | `#282A36` | purple / pink | Dracula |
| Nord | dark | `#2E3440` | arctic blue | Nord |
| Tokyo Night | dark | `#1A1B26` | neon indigo | Tokyo Night |
| Gruvbox Dark | dark | `#282828` | warm amber | Gruvbox |
| Catppuccin Mocha | dark | `#1E1E2E` | pastel mauve | Catppuccin |
| GitHub Dark | dark | `#0D1117` | neutral blue | GitHub |
| Everforest Dark | dark | `#2D353B` | soft green | Everforest |
| Rosé Pine | dark | `#191724` | rose / iris | Rosé Pine |
| Ayu Mirage | dark | `#1F2430` | amber / slate | Ayu |
| Cutie Pro | dark | `#181818` | pink pastel | Cutie Pro |
| Pink as Heck | dark | `#2B111B` | hot pink | Pink as Heck |
| Vitesse Light | light | `#FFFFFF` | muted sage / teal | Vitesse (antfu) |
| Zenburn | dark | `#3F3F3F` | low-contrast warm grey | Zenburn |
| Shades of Purple | dark | `#2D2B55` | gold on indigo | Shades of Purple |
| Catppuccin Frappé | dark | `#303446` | pastel mauve / blue-gray | Catppuccin |
| Synthwave '84 | dark | `#262335` | neon on retro purple | Synthwave '84 |

**Gallery curation.** After the UX-7 expansion the dark set grew redundant, so
it was trimmed by removing palettes that perceptually overlapped a more iconic
sibling (measured by weighted CIELAB ΔE across surface + accents): the One Dark
canvas was collapsed to **One Dark Pro** + **Monokai** (dropping Atom One Dark,
One Dark Pro Darker, One Candy Dark); **Catppuccin** to **Mocha** (dropping
Frappé, Macchiato); **GitHub** to **GitHub Dark** (dropping Soft Dark); the
muted-greens to **Everforest** + **Zenburn** (dropping Matcha); the pink cluster
to **Cutie Pro** + **Pink as Heck** (dropping Cute Pink Dark); plus **Night Owl**
(overlaps GitHub Dark / Tokyo Night) and **Material Dark** (the generic M3
baseline in a crowded lavender group). The surviving set preserves every hue
lead and canvas-darkness band.

**Default redesign + gallery re-curation.** The default palette was re-cut from
warm "Hearth" to **Blue Hour** — a cooler, dustier, more muted pastel story on
both light and dark slots (§1a). Alongside it the gallery was re-curated: the
**Noctis** family (11 variants) was collapsed to two representatives — **Noctis**
(the signature deep-teal dark, folded into the Dark section) and **Noctis Lilac**
(the distinctive lilac light, folded into the Light section) — since the other
nine differed only by canvas while sharing identical accents. To hold the gallery
at 12 light / 18 dark: **Solarized Dark** was dropped as the second teal-canvas
dark (Palenight kept at the time; later swapped for Catppuccin Frappé — see
below), which orphaned **Solarized Light**; and **Atom One Light**
was orphaned when Atom One Dark was cut earlier. Both orphaned lights were removed
and replaced by **Noctis Lilac** (lilac/lavender gap) and **Bluloco Light** (a
vivid high-saturation light the pastel-heavy set lacked).

**Material Light → Vitesse Light.** With **Material Dark** already cut in the
trim (generic M3 baseline in a crowded lavender group), **Material Light** was
left as an orphaned M3 baseline whose lilac/mauve character is now covered by
Noctis Lilac + Catppuccin Latte. It was replaced by **Vitesse Light** (antfu) —
a popular modern-minimal light with muted sage-green / teal / dusty-rose accents
that fills a crisp cool-light niche. The light gallery holds at 12.

**Palenight → Catppuccin Frappé.** The lavender-primary dark group still carried
four near-neighbours (Catppuccin Mocha, Dracula, Rosé Pine, Palenight). **Palenight**
was the least distinct: a blue-grey canvas with a purple lead whose niche is fully
covered by **Catppuccin Frappé** — the lighter blue-gray Catppuccin (`#303446`) that
had been dropped in the original trim. Re-adding Frappé restores a lighter-canvas
pastel dark and reunites it with **Mocha** (deeper `#1E1E2E`) as a two-brightness
Catppuccin pair, while **Dracula** (iconic high-saturation) and **Rosé Pine**
(rose / iris) keep their distinct identities. The dark gallery holds at 18.

**Light additions.** To balance the trimmed dark set, three popular light
palettes joined the gallery: **Tokyo Night Light** (Day) mirrors the dark Tokyo
Night with a crisp indigo daylight canvas; **Nord Light** (Snow Storm) fills the
cool desaturated-blue gap; and **Kanagawa Lotus** brings an on-trend warm sumi-e
paper with ink accents.

**Noctis.** The [Noctis](https://github.com/liviuschera/noctis) family originally
shipped as 11 variants in a dedicated gallery section. Because the eight darks
shared one accent set (differing only by canvas) and the three lights another,
the family was collapsed to two representatives that carry its signature
mint-green / warm-pink / gold syntax accents:

| Palette | Mode | Background | Foreground | Section |
|---|---|---|---|---|
| Noctis | dark | `#052529` deep teal | `#B2CACD` | Dark |
| Noctis Lilac | light | `#F2F1F8` lilac | `#0C006B` | Light |

Shared accents: mint-green `#49E9A6` (light `#00B368`) · warm-pink `#DF769B`
(light `#FF5792`) · gold `#D5971A` (light `#A88C00`) · red `#E34E1C`
(light `#FF4000`).

The standalone Noctis section is dissolved; both survivors fold into the
regular Dark and Light groups. A true-black AMOLED entry can be added later if
requested; it's a natural extension of the same registry.

### 4A.4 Accessibility contract (non-negotiable)

- **Every gallery palette clears the same bar as Blue Hour**: WCAG 2.2 **AA** per
  `research/accessibility-baseline.md` — body text ≥ 4.5:1, large text &
  non-text UI ≥ 3:1 — validated by the same contrast test used for §1a during
  implementation. Beyond the on-color pairs, `palette_contrast_test.dart`
  holds every selectable scheme to: onSurface, onSurfaceVariant, primary,
  secondary, tertiary and error as text (4.5:1) on the surface and on every
  surface-container tier (cards, menus, dialogs, the filled-input fill); the
  input and chip border (`outline`) at 3:1 on the same tiers; the SnackBar
  action (`inversePrimary`) on `inverseSurface`; and the set-list formation
  accents at 3:1 on the surface and card tier. The test measures colours as
  painted, at 8 bits a channel; gallery colours are derived in floating point,
  so they are tuned slightly above each bar (4.54 and 3.04) to still clear it
  once rounded. The same text and borders are
  held to the same bars while a control is hovered, focused or pressed (§1b).
  User-made custom themes are checked only by the theme editor's advisory
  badges (§4B).
- Several famous themes are **below AA on some pairings** (Solarized is
  intentionally low-contrast; Monokai comments; low-emphasis text on many dark
  themes). Policy: **preserve the identity hue, tune the tone** until the pairing
  reaches AA. We never ship a text role below AA to stay "pixel-accurate" to a
  source theme; identity is in the hues, not the exact luminance.
- **Gallery choice does not reach Perform's stage theme.** While the stage theme
  is on (the default), Perform is wrapped in `AppTheme.highContrast`
  (`PerformStageTheme`) whatever theme is selected, so it keeps ≥7:1. A caller
  who turns the stage theme off gets the app's own theme there: AA for a gallery
  palette, unchecked for a custom one (§4B). High-contrast
  remains its own gallery entry and the OS high-contrast route (§4) is unchanged.
- **No color-only meaning**, still. Palettes only re-tint the §2 semantic tokens
  via `AppThemeExtension.fromColorScheme`; every status/badge keeps its icon +
  text channel.

### 4A.5 Settings UX — from radio list to swatch gallery

The §4 four-item `RadioGroup` doesn't scale to ~12 palettes. Replace the
Appearance body with a **grouped swatch gallery**:

- Labeled sections — **System · Default · Light · Dark** — each a wrap
  of selectable **preview cards**.
- Each card renders a **mini live sample over that palette's real background**: a
  surface tile, a Fraunces heading + Atkinson body line, three accent chips, and
  a focus-ring demo — so contrast and "omega" are visible *before* selecting.
- Preserve single-selection radio semantics: one selected at a time, each card
  exposes name/role/state, keyboard-traversable in visual order, with a visible
  focus indicator (accessibility-baseline). Selection is instant and persisted
  via `_onThemeSelected` in `screens/theme_screen.dart` (live `AppThemeScope`
  notifier + background `repos.settings.set`).

**Its own screen, with search (issue #2228).** At 35 built-in themes the
gallery outgrew the Appearance page: everything below it sat several screens
down. Appearance now holds one **Theme** row, with the theme in use under its
title (the maintainer's choice, so the row says what it opens). It opens
`ThemeScreen` (`screens/theme_screen.dart`), laid out like the Venues manager:
a **Search themes…** box over the gallery, which keeps the sections and order
above, with saved custom themes after them under their own heading (left
out while there are none), and a floating **+ Custom theme** button that starts
a new one (§4B). A search drops the headings and shows just the matching cards
in one run, in the same order. A theme is found by its name, its section, its
brightness, or a few hand-picked keywords — color and character words
(`AppThemeKeyword`, assigned in `AppThemeSelection.keywords`), each resolved to
localized synonyms by `appThemeKeywordTerms`. Every word of the query must match
(a name anywhere inside, a keyword from its start), case- and accent-folded by
`foldForSearch`; `data/theme_search.dart` holds the matcher. The search box
takes focus on arrival where `HardwareKeyboardPresence` says a keyboard is
likely, and a live-region count above the results (and the no-match message)
tells a screen reader how many themes match as the search changes.

### 4A.6 Attribution & licensing

- **Solarized** — an **MIT-licensed** palette (Ethan Schoonover). Neither variant
  is in the gallery any more (§4A.3), so there is nothing to credit.
- **Monokai / Atom One / One Dark Pro / Noctis** — names and looks associated
  with their authors and editors. We ship **"inspired by" palettes** — our own
  contrast-tuned `ColorScheme`s — credit the inspiration, and avoid implying
  endorsement. If a specific name is a concern, use a descriptive house name with
  an "inspired by X" subtitle.

### 4A.7 Scope & sequencing

- **Depends on UX-0 (PR #45)** landing (the registry, `AppTheme`,
  `AppThemeScope`, and the Appearance switcher it extends).
- Lands as its own roadmap step **UX-6 — Theme gallery** (§7). Independent of the
  UX-2→UX-5 component work, but benefits from UX-2's shared component sub-themes
  so the preview cards render faithfully.

## 4B. Custom themes — copy, edit & save locally (net-new; extends §4A)

Beyond the built-in gallery, users can **copy any theme, tune every color, and
save it on-device**. Custom themes were first personal to the install; they now
travel with the other settings under Device Sync, as one whole-collection key
(`custom_themes` in `syncWholeCollectionSettingKeys`, `sync_merge.dart`).

### 4B.1 Model & precedence

- `CustomTheme` (`data/custom_theme.dart`) — `{id, name, brightness, Map<String,int> roles}`.
  Rather than mirror the ~30 `ColorScheme` getters, it stores an editable
  **role key → packed ARGB int** map and builds a full scheme via
  `toScheme()` = `ColorScheme.{light,dark}().copyWith(...)`, so any untouched
  role keeps a valid default. JSON uses `Color.toARGB32()` / `Color(int)`.
- A single source of truth (`CustomThemeRoles`) lists every editable role, how
  they group in the editor, and which foreground/background **contrast pairs**
  get a live badge — keeping the model, editor UI, and tests in lockstep.
- `CustomThemesController` (`ChangeNotifier`, backed by `SettingsRepository`
  keys `custom_themes` + `active_custom_theme`) owns the saved list and the
  active id. **Precedence is custom-wins:** a custom theme is active iff
  `activeId != null`. Selecting a built-in clears it; selecting/saving a custom
  sets it.
- `main.dart` resolves the custom theme first (pin its scheme into both slots,
  mode from its brightness), then falls back to the §4/§4A built-in logic.

### 4B.2 Editing & the AA contract

- The editor (`screens/theme_editor_screen.dart`) exposes **all major roles**
  (primary/secondary/tertiary/error + their containers, surfaces & containers,
  outline & effects) via a dependency-free color dialog (hex field + R/G/B
  sliders) and a live preview.
- WCAG contrast is surfaced with per-pair **pass/fail badges** (`theme/wcag.dart`),
  but is **warn-but-allow-save** — the user may intentionally ship a
  low-contrast palette; the editor flags it rather than blocking. (This is the
  one place the otherwise non-negotiable §4A.4 AA guarantee is advisory, and
  only for user-authored themes.)
- Surfaces on the Theme screen (§4A.5): the floating **+ Custom theme** button
  copies the current theme, and each saved card under **Custom themes** can be
  edited, duplicated or deleted.

## 4C. Settings — sectioned master–detail (net-new; extends §4/§4A/§4B)

As Appearance grew (gallery + custom themes) and Dialect is set to expand, the
single scrolling Settings page became unwieldy. Settings is now a **master–detail
shell** (`screens/settings_screen.dart`):

- A `SettingsSection` enum (`screens/settings/settings_section.dart`; first
  **Appearance** and **Dialect**; now twelve sections, General to About, in
  the order [settings.md](../user/settings.md#finding-settings) lists) is the
  single source of truth for the sidebar; adding a page is one enum value plus
  its content in `_content`.
- A search bar above the panes finds a setting by name across every section
  (`settings_search.dart`: a hand-maintained index, because the sections other
  than the open one are not mounted), and Ctrl/Cmd-F focuses it. Choosing a
  result opens the section that holds it, opens any collapsed group the row sits
  in and scrolls the row into view (`settings_reveal.dart`, which finds the row
  by its title, or by its key where a pane repeats that title, and each group by
  its key), and a row a section shows only in some states is offered only
  while it is there.
- **Wide (≥ 900 px of window width, the app-wide split width in
  `theme/app_breakpoints.dart`):** a left sidebar list + a content pane side by side
  (`_SettingsSidebar`), selection shown by the highlighted tile **and** a filled
  icon (never color alone). **Narrow:** the sidebar is a list whose rows push the
  section as its own page with a back-navigable app bar.
- Each section is its own widget under `screens/settings/` (`AppearanceSection`,
  `DialectSection`, …) that owns its own loading; the shell picks the section and hands it
  the callbacks it needs, and the theme and the dialects reach their panes through their scopes
  (`AppThemeScope`, `DialectLibraryScope`).

## 5. Component direction — before → after

### 5.1 Collection — `collection_shell` / `dance_list_screen` / `dance_list_tile` / `facet_panel`

```
BEFORE                              AFTER
[ search box............ ]          [ 🔍 Search dances    ⌘K ] [☰ Filters] [⇅ Sort]
□ Reel  □ Jig  □ 32-bar             ── Filters (grouped, collapsible, count badges) ──
Dance A - reel - 32                 ▸ Form (3)  ▸ Level (4)  ▸ Length (2)   [Clear ✕]
Dance B - jig - 48                  ┌───────────────────────────────────────────┐
...flat rows, no hierarchy          │ ◐  Midsummer Night                    ★    │
                                    │    32-bar · Improper · Intermediate        │
                                    └───────────────────────────────────────────┘
```

- `dance_list_tile` is today a plain `ListTile` (default-styled title + a `Wrap`
  of icon+text `Chip`s for formation/level/status/tags). **Delta:** themed
  `titleMedium` (Fraunces), a leading form-type avatar, compact density. The
  chips already pair icon+text, so no a11y channel is missing.
- `facet_panel` is today flat `Column`s of `FilterChip`s (`_FacetSection`) plus
  `_TextFieldFacet` / `_NumberFieldFacet`. **Delta:** wrap each section in an
  `ExpansionTile` with a count badge and add a sticky "Clear filters" bar. The
  `advanced_query_builder` opens in a right-hand sheet; active query summarized as
  chips. `move_autocomplete` gets a styled overlay with a keyboard-highlight row.

### 5.2 Collection detail — `dance_detail_screen` / `figure_table`

```
BEFORE                              AFTER
Title                               ┌ Overview ─────────────┐  header: displaySmall (Fraunces)
key: value                          │ form · level · length  │  on a surfaceContainer card
Figures:                            └────────────────────────┘
A1 balance & swing 8                ┌ Figures ──────────────┐  aligned/monospace beat counts
A2 ...                              │ A1 · Balance & swing · 8│  row separators (outlineVariant)
                                    │ A2 · Circle left ¾  · 6 │  dialect terms: tertiary underline+badge
```

### 5.3 Dance editor — `dance_editor_screen` / `figure_list_editor` / `figure_param_editors` / `move_autocomplete`

```
BEFORE                              AFTER
label [__________]                  ── Details ──  (section header + helper text)
label [__________]                  Name        [ filled input, 12dp radius, focus ring ]
figures:                            ── Figures ──                              [+ Add figure]
[ move ] [ n ]                      ⠿ A1  [Balance & swing ▾]  count[8]  ⋮   ← 24px drag target
(dense, unlabeled)                  ⠿ A2  [Circle left ▾]      count[6]  ⋮
```

- **Verified:** there is **no** shared `InputDecorationTheme`. `dance_editor_screen`
  has ~17 local `const InputDecoration(...)` (several with a bare
  `OutlineInputBorder()`); `figure_param_editors` has 3 more. A single
  app-level `InputDecorationTheme` in `component_themes.dart` unifies all of them
  at once (filled, 12dp radius, visible focus) — high leverage, low risk.
- Reorderable figure rows keep the drag handle **plus** move-up/down + cut/paste
  (WCAG 2.5.7), with 24px+ targets.

### 5.4 Program builder — `program_editor_screen` / `program_slot_list_editor` / `program_matrix_table` / `program_status_chip`

```
BEFORE                              AFTER
Program X                           Program X   [◐ Draft]  [Export ▾]   ← status chip icon+text
1 Dance A                           ┌ 1 · ⠿ Dance A ── reel · 32 ──── ✎ ✕ ┐  slot cards + ordinal
2 Dance B                           ├ 2 · ⠿ Dance B ── jig · 48 ───── ✎ ✕ ┤
[ matrix: raw grid ]                └───────────────────────────────────┘
                                    Matrix ▸ themed (headers + legend already present), compact density
```

- **Verified:** `program_matrix_table` is a custom `Container`-cell grid (not
  `DataTable`) that already colors cells from `theme.colorScheme`, marks
  first-figure with a **star icon** + present with a **check icon** (icon+color,
  not color-only), and **already implements pinned row/column headers** (a
  four-quadrant layout with mirrored `ScrollController`s) **and a legend**
  (`_Legend`). It will auto-adapt to Hearth. **Delta is theming/polish only:**
  apply the §1/§2 tokens, tighten to the compact density (§1d), and restyle the
  existing headers/legend — no structural or behavioral change to the grid.
- `program_status_chip` already maps `ProgramStatus` to icon+text; it gains
  theme-driven color from the §2 tokens. `collection_picker` becomes a
  searchable right-hand sheet reusing the Collection filter panel.

## 6. Shell / navigation polish — `app_shell.dart`

Within the `ux.md` IA (no re-scoping): style the `NavigationRail` (wide, ≥720px since the
breakpoints were unified in `theme/app_breakpoints.dart`)
and `NavigationBar` (narrow) with a pill selected-indicator and themed
icon/label treatment, and add a persistent global-search affordance wired to
**Ctrl/Cmd-K**. Settings stays reachable from each screen's app bar as today.

## 7. Phased implementation plan (drop-in roadmap "Phase UX")

Each step carries accessibility acceptance criteria drawn from
`accessibility-baseline.md`.

- **UX-0 — Foundation.** Create `app/lib/src/theme/`; light + dark `ColorScheme`s;
  typography (bundle + register fonts); spacing/shape; wire `main.dart` and add
  the Settings "Appearance" switcher. *AC: visible focus on every interactive
  element; no visual regressions; light/dark selectable; text scaling to 200%
  without clipping.*
- **UX-1 — High-contrast (co-designed with Phase 5).** HC theme, outline-driven,
  ≥7:1; high-visibility focus ring. *AC: 7:1 verified on Perform/HC text; focus
  ring ≥3px; no color-only meaning.*
- **UX-2 — Component theming.** Buttons, chips, cards, list tiles, the shared
  `InputDecorationTheme`, dialogs, nav sub-themes. *AC: interactive targets ≥24px;
  every status/badge pairs icon + text.*
- **UX-3 — Collection + Dance editor refinement.** Tiles, facet `ExpansionTile`s,
  editor sections. *AC: keyboard traversal order = visual order; 200% text scale
  without clipping; keyboard-first figure entry preserved.*
- **UX-4 — Program builder + matrix.** Slot cards, matrix legend/sticky
  headers/density. *AC: status conveyed non-color; matrix remains AT-navigable as
  a table with pinned headers keyboard-reachable.*
- **UX-5 — Shell / adaptive polish + Cmd-K + desktop keyboard map.** *AC: the
  desktop keyboard map in `ux.md` "Information architecture" (save, new dance,
  search, Settings, back; mouse Back; right-click on list rows) and the macOS
  menu bar (PLAT-7, PLAT-8); global search shortcut; focus visible
  throughout.*
- **UX-6 — Theme gallery (palette picker).** IDE-inspired palettes (§4A) as
  contrast-validated `ColorScheme`s; extend `AppThemeSelection` + `AppColorSchemes`;
  generalize the `main.dart` theme-slot wiring; swap the Settings Appearance
  radio list for a grouped swatch gallery with live previews. Depends on UX-0.
  *AC: every palette passes WCAG 2.2 AA (4.5:1 text / 3:1 large & non-text);
  Perform mode still ≥7:1 regardless of selection; gallery is keyboard-navigable
  with visible focus; no color-only meaning.*

**Sequencing:** UX-0 and UX-1 land **before/with Phase 5 (Perform mode)** so
Perform inherits the tokens and shares the high-contrast theme; UX-2→UX-5 follow.
Perform and Imports screens built later inherit the system for free.

## 8. Code-verification appendix

Confirmed directly against the current source before writing this doc:

- `main.dart` theme is the two inline seed lines; `MaterialApp` at lines ~78–96
  has `theme:`/`darkTheme:` and a `builder:` wrapping `RepositoriesScope` +
  `ActiveDialectScope` — clean insertion points for `AppTheme` and `AppThemeScope`.
- `settings_screen.dart` hosts only the dialect `RadioGroup`; the theme switcher
  is net-new; the `kActiveDialectKey` + `_onDialectChanged` + `repos.settings.set`
  pattern is the template to copy.
- No shared `InputDecorationTheme`; ~20 ad-hoc `InputDecoration`s across the dance
  editor and figure param editors.
- `program_matrix_table` uses `Container` cells colored from `colorScheme`, with
  star/check icons for first/present (already not color-only).
- `program_status_chip` and `dance_list_tile` already pair icon+text for status.
- No `google_fonts` dependency; Roboto is bundled only as a raw asset.

## 9. Roadmap integration

*Written before the work started; it has since shipped (see the status line
at the top) without a roadmap phase of its own.* This work is **not currently on the roadmap** and is net-new. It should be added
as its own "Phase UX" (items UX-0…UX-6 above), sequenced so UX-0/UX-1 land with
Phase 5 Performance mode. Deliverables to follow this doc: annotated
before/after mockups committed under `docs/design/wireframes/` (optional), and
per-step implementation issues carrying the acceptance criteria above. UX-6 (the
theme gallery, §4A) is optional polish that can slot in any time after UX-0.
