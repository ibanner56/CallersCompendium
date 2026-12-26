import 'package:material_ui/material_ui.dart';

/// Typography for the design system (§1c). Two bundled, offline OFL families,
/// and a third for a diagram's picture ([diagramFamily]):
///
/// - [displayFamily] **Fraunces** — a warm optical-size serif used for display
///   and headline styles. Variable (opsz/wght); weight is requested via the
///   normal [TextStyle.fontWeight] pipeline.
/// - [bodyFamily] **Atkinson Hyperlegible** — designed by the Braille Institute
///   for low-vision legibility; used for titles, body, labels, and Perform.
///
/// Font families are registered in `app/pubspec.yaml`. Roboto stays bundled as
/// a documented fallback.
///
/// Atkinson Hyperlegible is bundled at 400 and 700 only (plus italic), so its
/// styles ask for exactly those weights. The labels asked for
/// 600 and the Perform body for 500, weights with no file behind them, so
/// what was drawn depended on the engine's nearest-weight fallback. They now
/// name the nearest bundled weight under the CSS matching rule (600 → 700,
/// 500 → 400). Fraunces is a variable font and takes any weight.
class AppTypography {
  const AppTypography._();

  static const String displayFamily = 'Fraunces';
  static const String bodyFamily = 'AtkinsonHyperlegible';

  /// **DejaVu Sans Mono**, for a diagram's picture and nothing else (ADR-012
  /// §3.4). It is bundled, where any other fixed-width text takes the system's
  /// font, because the picture lines up only when one font has every character:
  /// a system's lacks the ♫ or an arrow on some devices, and the font that
  /// stands in for it has another width. The subset holds Latin, Greek and
  /// Cyrillic letters, punctuation, arrows, box drawing, geometric shapes and
  /// notes.
  static const String diagramFamily = 'DejaVuSansMono';

  /// A diagram's picture at the size of [base], the text around it: every
  /// character the same width, with rows close enough for lines drawn from
  /// one to the next to meet.
  static TextStyle? diagram(TextStyle? base) => base?.copyWith(
    fontFamily: diagramFamily,
    fontFamilyFallback: const ['monospace', 'Menlo', 'Consolas', 'Courier New'],
    fontStyle: FontStyle.normal,
    fontWeight: FontWeight.w400,
    letterSpacing: 0,
    height: 1.2,
  );

  /// Families to fall back to when a glyph is missing, in order.
  static const List<String> _fallback = <String>['Roboto'];

  /// The app [TextTheme]: Fraunces for display/headline, Atkinson for
  /// title/body/label. Sizes follow §1c. Colors are left null so the theme's
  /// [ColorScheme] drives them (keeps light/dark/high-contrast correct).
  static const TextTheme textTheme = TextTheme(
    displayLarge: TextStyle(
      fontFamily: displayFamily,
      fontFamilyFallback: _fallback,
      fontSize: 57,
      fontWeight: FontWeight.w600,
      height: 1.12,
    ),
    displayMedium: TextStyle(
      fontFamily: displayFamily,
      fontFamilyFallback: _fallback,
      fontSize: 45,
      fontWeight: FontWeight.w600,
      height: 1.16,
    ),
    displaySmall: TextStyle(
      fontFamily: displayFamily,
      fontFamilyFallback: _fallback,
      fontSize: 36,
      fontWeight: FontWeight.w600,
      height: 1.22,
    ),
    headlineLarge: TextStyle(
      fontFamily: displayFamily,
      fontFamilyFallback: _fallback,
      fontSize: 32,
      fontWeight: FontWeight.w500,
      height: 1.25,
    ),
    headlineMedium: TextStyle(
      fontFamily: displayFamily,
      fontFamilyFallback: _fallback,
      fontSize: 28,
      fontWeight: FontWeight.w500,
      height: 1.29,
    ),
    headlineSmall: TextStyle(
      fontFamily: displayFamily,
      fontFamilyFallback: _fallback,
      fontSize: 24,
      fontWeight: FontWeight.w500,
      height: 1.33,
    ),
    titleLarge: TextStyle(
      fontFamily: bodyFamily,
      fontFamilyFallback: _fallback,
      fontSize: 22,
      fontWeight: FontWeight.w700,
      height: 1.27,
    ),
    titleMedium: TextStyle(
      fontFamily: bodyFamily,
      fontFamilyFallback: _fallback,
      fontSize: 16,
      fontWeight: FontWeight.w700,
      height: 1.50,
      letterSpacing: 0.15,
    ),
    titleSmall: TextStyle(
      fontFamily: bodyFamily,
      fontFamilyFallback: _fallback,
      fontSize: 14,
      fontWeight: FontWeight.w700,
      height: 1.43,
      letterSpacing: 0.1,
    ),
    bodyLarge: TextStyle(
      fontFamily: bodyFamily,
      fontFamilyFallback: _fallback,
      fontSize: 16,
      fontWeight: FontWeight.w400,
      height: 1.50,
      letterSpacing: 0.15,
    ),
    bodyMedium: TextStyle(
      fontFamily: bodyFamily,
      fontFamilyFallback: _fallback,
      fontSize: 14,
      fontWeight: FontWeight.w400,
      height: 1.43,
      letterSpacing: 0.25,
    ),
    bodySmall: TextStyle(
      fontFamily: bodyFamily,
      fontFamilyFallback: _fallback,
      fontSize: 12,
      fontWeight: FontWeight.w400,
      height: 1.33,
      letterSpacing: 0.4,
    ),
    labelLarge: TextStyle(
      fontFamily: bodyFamily,
      fontFamilyFallback: _fallback,
      fontSize: 14,
      fontWeight: FontWeight.w700,
      height: 1.43,
      letterSpacing: 0.1,
    ),
    labelMedium: TextStyle(
      fontFamily: bodyFamily,
      fontFamilyFallback: _fallback,
      fontSize: 12,
      fontWeight: FontWeight.w700,
      height: 1.33,
      letterSpacing: 0.5,
    ),
    labelSmall: TextStyle(
      fontFamily: bodyFamily,
      fontFamilyFallback: _fallback,
      fontSize: 11,
      fontWeight: FontWeight.w700,
      height: 1.45,
      letterSpacing: 0.5,
    ),
  );

  /// Perform-mode distance-read scale (§1c: "Body / UI / **Perform**: Atkinson
  /// Hyperlegible … scales without bound in Perform"). Perform is the most
  /// accessibility-critical surface, so its distance-read text — the figure
  /// rows, section headers, and calling notes — renders in [bodyFamily]
  /// Atkinson Hyperlegible, the low-vision face, rather than the [displayFamily]
  /// Fraunces serif the headline styles use elsewhere. The dance title keeps
  /// Fraunces for brand identity.
  ///
  /// Sizes/weights/heights deliberately mirror the headline styles these
  /// replace (`headlineMedium` / `headlineSmall`) so layout, the auto-size fit
  /// search, and the A-/A+ size controls are unchanged — only the type face
  /// differs. Like [textTheme] they carry no [TextStyle.color], so the active
  /// [ColorScheme] still drives contrast; merge them over a themed headline
  /// style (e.g. `headlineSmall.merge(performBody)`) to keep its resolved color.

  /// Perform section headers (phrase labels A1/A2/B1… and "Calling notes");
  /// mirrors [TextTheme.headlineMedium] in Atkinson Hyperlegible.
  static const TextStyle performSectionHeader = TextStyle(
    fontFamily: bodyFamily,
    fontFamilyFallback: _fallback,
    fontSize: 28,
    fontWeight: FontWeight.w400,
    height: 1.29,
  );

  /// Perform distance-read body (figure-row text, calling-notes text, header
  /// meta and author lines); mirrors [TextTheme.headlineSmall] in Atkinson
  /// Hyperlegible.
  static const TextStyle performBody = TextStyle(
    fontFamily: bodyFamily,
    fontFamilyFallback: _fallback,
    fontSize: 24,
    fontWeight: FontWeight.w400,
    height: 1.33,
  );

  /// App-bar titles: the display face at the
  /// size Material gives a top app bar's title, so a screen's name reads as
  /// a heading rather than as one more label.
  static const TextStyle screenTitle = TextStyle(
    fontFamily: displayFamily,
    fontFamilyFallback: _fallback,
    fontSize: 22,
    fontWeight: FontWeight.w600,
    height: 1.27,
  );
}
