import 'package:material_ui/material_ui.dart';

/// Contrast-safe [ColorScheme] derivation for the UX-6 theme gallery
/// (`docs/design/ux-modernization.md` §4A).
///
/// The gallery ships ~10 IDE-inspired palettes. Rather than hand-authoring
/// 30 role hexes per palette and hoping each pair clears WCAG, we take each
/// palette's *identity* colors (surface, foreground, three accents) and derive
/// a full [ColorScheme] whose text/non-text pairs pass **WCAG 2.2 AA by
/// construction**: foreground and accent tones are nudged toward the nearest
/// contrast pole until they clear the required ratio. This is verified
/// exhaustively by `test/theme/palette_contrast_test.dart`.
///
/// Policy (per §4A): *preserve the identity hue, tune the tone.* Accent colors
/// (primary/secondary/tertiary/error and their containers) are adjusted in HSL
/// by lightness only, so hue is preserved — Solarized still reads as Solarized.
/// Neutral foregrounds (onSurface/onSurfaceVariant/outline) are instead blended
/// straight toward the nearest contrast pole (black/white); that can shift a
/// slightly-tinted grey toward true neutral, which is the desired result for
/// body text and borders.
///
/// Pure data + math (no widgets); consumed by [AppTheme] via the theme
/// selection resolvers in `data/app_theme_scope.dart`.
class GalleryPalettes {
  const GalleryPalettes._();

  // The ratios colours are tuned to: WCAG AA's 4.5 for body text and icons and
  // 3.0 for large text and non-text UI (borders), plus a little. A colour is
  // tuned in floating point but painted, and copied into a custom theme, at 8
  // bits a channel, and that rounding takes up to about 0.04 off a ratio.
  // These are the smallest hundredths at which every pair still clears its bar
  // as painted.
  static const double _text = 4.54;
  static const double _nonText = 3.04;

  // ---- Light palettes -----------------------------------------------------

  /// Vitesse Light (antfu.theme-vitesse) — a popular modern-minimal light:
  /// off-white paper with muted sage-green, teal, and dusty-rose accents.
  static final ColorScheme vitesseLight = _build(
    brightness: Brightness.light,
    surface: const Color(0xFFFFFFFF),
    onSurface: const Color(0xFF393A34),
    primary: const Color(0xFF1C6B48),
    secondary: const Color(0xFF2993A3),
    tertiary: const Color(0xFF7759B6),
    error: const Color(0xFFAB5959),
  );

  /// Bluloco Light (uloco.bluloco-light) — crisp cool-neutral canvas with vivid
  /// jewel-tone accents; the high-saturation counterpoint to the pastel-heavy
  /// light set.
  static final ColorScheme blulocoLight = _build(
    brightness: Brightness.light,
    surface: const Color(0xFFF9F9F9),
    onSurface: const Color(0xFF383A42),
    primary: const Color(0xFF275FE4),
    secondary: const Color(0xFF23974A),
    tertiary: const Color(0xFF823FF1),
    error: const Color(0xFFD52753),
  );

  // ---- Dark palettes ------------------------------------------------------

  /// One Dark Pro — inspired, contrast-tuned.
  static final ColorScheme oneDarkPro = _build(
    brightness: Brightness.dark,
    surface: const Color(0xFF282C34),
    onSurface: const Color(0xFFABB2BF),
    primary: const Color(0xFF61AFEF),
    secondary: const Color(0xFF98C379),
    tertiary: const Color(0xFFE5C07B),
    error: const Color(0xFFE06C75),
  );

  /// Monokai — tuned to match One Monokai (azemoh): Monokai's syntax accents
  /// on One Dark's charcoal canvas, contrast-tuned.
  static final ColorScheme monokai = _build(
    brightness: Brightness.dark,
    surface: const Color(0xFF282C34),
    onSurface: const Color(0xFFABB2BF),
    primary: const Color(0xFFE06C75),
    secondary: const Color(0xFF98C379),
    tertiary: const Color(0xFFC678DD),
    error: const Color(0xFFF44747),
  );

  // ---- Community favorites — dark -----------------------------------------

  /// Dracula — inspired, contrast-tuned (purple / pink).
  static final ColorScheme dracula = _build(
    brightness: Brightness.dark,
    surface: const Color(0xFF282A36),
    onSurface: const Color(0xFFF8F8F2),
    primary: const Color(0xFFBD93F9),
    secondary: const Color(0xFF50FA7B),
    tertiary: const Color(0xFFFFB86C),
    error: const Color(0xFFFF5555),
  );

  /// Nord — inspired, contrast-tuned (arctic blue).
  static final ColorScheme nord = _build(
    brightness: Brightness.dark,
    surface: const Color(0xFF2E3440),
    onSurface: const Color(0xFFD8DEE9),
    primary: const Color(0xFF88C0D0),
    secondary: const Color(0xFFA3BE8C),
    tertiary: const Color(0xFFEBCB8B),
    error: const Color(0xFFBF616A),
  );

  /// Tokyo Night — inspired, contrast-tuned (indigo).
  static final ColorScheme tokyoNight = _build(
    brightness: Brightness.dark,
    surface: const Color(0xFF1A1B26),
    onSurface: const Color(0xFFA9B1D6),
    primary: const Color(0xFF7AA2F7),
    secondary: const Color(0xFF9ECE6A),
    tertiary: const Color(0xFFE0AF68),
    error: const Color(0xFFF7768E),
  );

  /// Gruvbox Dark — inspired, contrast-tuned (warm retro amber).
  static final ColorScheme gruvboxDark = _build(
    brightness: Brightness.dark,
    surface: const Color(0xFF282828),
    onSurface: const Color(0xFFEBDBB2),
    primary: const Color(0xFFFE8019),
    secondary: const Color(0xFFB8BB26),
    tertiary: const Color(0xFFFABD2F),
    error: const Color(0xFFFB4934),
  );

  /// Catppuccin Mocha — inspired, contrast-tuned (pastel mauve).
  static final ColorScheme catppuccinMocha = _build(
    brightness: Brightness.dark,
    surface: const Color(0xFF1E1E2E),
    onSurface: const Color(0xFFCDD6F4),
    primary: const Color(0xFFCBA6F7),
    secondary: const Color(0xFFA6E3A1),
    tertiary: const Color(0xFFF9E2AF),
    error: const Color(0xFFF38BA8),
  );

  /// GitHub Dark — inspired, contrast-tuned (neutral blue).
  static final ColorScheme githubDark = _build(
    brightness: Brightness.dark,
    surface: const Color(0xFF0D1117),
    onSurface: const Color(0xFFC9D1D9),
    primary: const Color(0xFF58A6FF),
    secondary: const Color(0xFF3FB950),
    tertiary: const Color(0xFFD29922),
    error: const Color(0xFFF85149),
  );

  /// Cutie Pro — inspired by the "cute af" dark pastel theme (jezzy-star),
  /// warm charcoal with a pink-magenta lead and teal/coral accents.
  static final ColorScheme cutiePro = _build(
    brightness: Brightness.dark,
    surface: const Color(0xFF181818),
    onSurface: const Color(0xFFD5D0C9),
    primary: const Color(0xFFD286B7),
    secondary: const Color(0xFF42D9C5),
    tertiary: const Color(0xFFF58669),
    error: const Color(0xFFF56E7F),
  );

  /// Pink as Heck — inspired by shoobah's theme: hot pink on a deep berry
  /// canvas, with a mint-green and amber accent for range.
  static final ColorScheme pinkAsHeck = _build(
    brightness: Brightness.dark,
    surface: const Color(0xFF2B111B),
    onSurface: const Color(0xFFFF5C8D),
    primary: const Color(0xFFFF5C8D),
    secondary: const Color(0xFF37E884),
    tertiary: const Color(0xFFE5AC40),
    error: const Color(0xFFF44747),
  );

  /// Zenburn — inspired by Jani Nurminen's classic low-contrast theme: muted
  /// olive-green and soft accents on a signature warm grey.
  static final ColorScheme zenburn = _build(
    brightness: Brightness.dark,
    surface: const Color(0xFF3F3F3F),
    onSurface: const Color(0xFFDCDCCC),
    primary: const Color(0xFF7F9F7F),
    secondary: const Color(0xFF8CD0D3),
    tertiary: const Color(0xFFF0DFAF),
    error: const Color(0xFFCC9393),
  );

  /// Shades of Purple — inspired by Ahmad Awais's theme: a bold gold lead on
  /// deep indigo, with hot-pink and cyan accents.
  static final ColorScheme shadesOfPurple = _build(
    brightness: Brightness.dark,
    surface: const Color(0xFF2D2B55),
    onSurface: const Color(0xFFE1DEFC),
    primary: const Color(0xFFFAD000),
    secondary: const Color(0xFFFF628C),
    tertiary: const Color(0xFF9EFFFF),
    error: const Color(0xFFF44747),
  );

  /// Catppuccin Frappé — the lighter blue-gray member of the Catppuccin family:
  /// a mauve lead on a soft blue-gray base, with green and warm-yellow accents.
  static final ColorScheme catppuccinFrappe = _build(
    brightness: Brightness.dark,
    surface: const Color(0xFF303446),
    onSurface: const Color(0xFFC6D0F5),
    primary: const Color(0xFFCA9EE6),
    secondary: const Color(0xFFA6D189),
    tertiary: const Color(0xFFE5C890),
    error: const Color(0xFFE78284),
  );

  /// Synthwave '84 — inspired by Robb Owen's theme: glowing neon pink on deep
  /// retro purple, with cyan and electric-yellow accents.
  static final ColorScheme synthwave84 = _build(
    brightness: Brightness.dark,
    surface: const Color(0xFF262335),
    onSurface: const Color(0xFFF8F8F2),
    primary: const Color(0xFFFF7EDB),
    secondary: const Color(0xFF36F9F6),
    tertiary: const Color(0xFFFEDE5D),
    error: const Color(0xFFFE4450),
  );

  /// Everforest Dark — inspired, contrast-tuned (soft green).
  static final ColorScheme everforestDark = _build(
    brightness: Brightness.dark,
    surface: const Color(0xFF2D353B),
    onSurface: const Color(0xFFD3C6AA),
    primary: const Color(0xFFA7C080),
    secondary: const Color(0xFF7FBBB3),
    tertiary: const Color(0xFFDBBC7F),
    error: const Color(0xFFE67E80),
  );

  /// Rosé Pine — inspired, contrast-tuned (muted rose / iris).
  static final ColorScheme rosePine = _build(
    brightness: Brightness.dark,
    surface: const Color(0xFF191724),
    onSurface: const Color(0xFFE0DEF4),
    primary: const Color(0xFFC4A7E7),
    secondary: const Color(0xFF9CCFD8),
    tertiary: const Color(0xFFEBBCBA),
    error: const Color(0xFFEB6F92),
  );

  /// Ayu Mirage — inspired, contrast-tuned (amber / orange).
  static final ColorScheme ayuMirage = _build(
    brightness: Brightness.dark,
    surface: const Color(0xFF1F2430),
    onSurface: const Color(0xFFCBCCC6),
    primary: const Color(0xFFFFCC66),
    secondary: const Color(0xFFBAE67E),
    tertiary: const Color(0xFF73D0FF),
    error: const Color(0xFFFF6666),
  );

  // ---- Community favorites — light ----------------------------------------

  /// GitHub Light — inspired, contrast-tuned (neutral).
  static final ColorScheme githubLight = _build(
    brightness: Brightness.light,
    surface: const Color(0xFFFFFFFF),
    onSurface: const Color(0xFF24292F),
    primary: const Color(0xFF0969DA),
    secondary: const Color(0xFF1A7F37),
    tertiary: const Color(0xFF9A6700),
    error: const Color(0xFFCF222E),
  );

  /// Catppuccin Latte — inspired, contrast-tuned (pastel light).
  static final ColorScheme catppuccinLatte = _build(
    brightness: Brightness.light,
    surface: const Color(0xFFEFF1F5),
    onSurface: const Color(0xFF4C4F69),
    primary: const Color(0xFF8839EF),
    secondary: const Color(0xFF40A02B),
    tertiary: const Color(0xFFDF8E1D),
    error: const Color(0xFFD20F39),
  );

  /// Gruvbox Light — inspired, contrast-tuned (warm cream).
  static final ColorScheme gruvboxLight = _build(
    brightness: Brightness.light,
    surface: const Color(0xFFFBF1C7),
    onSurface: const Color(0xFF3C3836),
    primary: const Color(0xFFAF3A03),
    secondary: const Color(0xFF79740E),
    tertiary: const Color(0xFFB57614),
    error: const Color(0xFF9D0006),
  );

  /// Everforest Light — inspired, contrast-tuned (soft green).
  ///
  /// onSurface is a little darker than Everforest's own fg (#5C6A72) so that
  /// it still reads at 4.5:1 under the keyboard-focus overlay on every
  /// surface tier the app draws on, a focused row in a modal sheet included
  /// (`palette_contrast_test.dart`).
  static final ColorScheme everforestLight = _build(
    brightness: Brightness.light,
    surface: const Color(0xFFFDF6E3),
    onSurface: const Color(0xFF525E66),
    primary: const Color(0xFF8DA101),
    secondary: const Color(0xFF35A77C),
    tertiary: const Color(0xFFDFA000),
    error: const Color(0xFFF85552),
  );

  /// Rosé Pine Dawn — inspired, contrast-tuned (light rose / iris).
  static final ColorScheme rosePineDawn = _build(
    brightness: Brightness.light,
    surface: const Color(0xFFFAF4ED),
    onSurface: const Color(0xFF575279),
    primary: const Color(0xFF907AA9),
    secondary: const Color(0xFF56949F),
    tertiary: const Color(0xFFD7827E),
    error: const Color(0xFFB4637A),
  );

  /// Ayu Light — inspired, contrast-tuned (bright amber).
  static final ColorScheme ayuLight = _build(
    brightness: Brightness.light,
    surface: const Color(0xFFFAFAFA),
    onSurface: const Color(0xFF5C6166),
    primary: const Color(0xFFFA8D3E),
    secondary: const Color(0xFF86B300),
    tertiary: const Color(0xFF399EE6),
    error: const Color(0xFFF07171),
  );

  /// Tokyo Night Light (Day) — inspired, contrast-tuned (crisp indigo).
  static final ColorScheme tokyoNightLight = _build(
    brightness: Brightness.light,
    surface: const Color(0xFFE1E2E7),
    onSurface: const Color(0xFF343B58),
    primary: const Color(0xFF2E7DE9),
    secondary: const Color(0xFF587539),
    tertiary: const Color(0xFF9854F1),
    error: const Color(0xFFF52A65),
  );

  /// Nord Light (Snow Storm) — inspired, contrast-tuned (cool arctic).
  static final ColorScheme nordLight = _build(
    brightness: Brightness.light,
    surface: const Color(0xFFECEFF4),
    onSurface: const Color(0xFF2E3440),
    primary: const Color(0xFF5E81AC),
    secondary: const Color(0xFFA3BE8C),
    tertiary: const Color(0xFFB48EAD),
    error: const Color(0xFFBF616A),
  );

  /// Kanagawa Lotus — inspired, contrast-tuned (warm sumi-e paper).
  static final ColorScheme kanagawaLotus = _build(
    brightness: Brightness.light,
    surface: const Color(0xFFF2ECBC),
    onSurface: const Color(0xFF545464),
    primary: const Color(0xFF4D699B),
    secondary: const Color(0xFF6F894E),
    tertiary: const Color(0xFFCC6D00),
    error: const Color(0xFFC84053),
  );

  // ---- Noctis (liviuschera/noctis) ----------------------------------------
  //
  // Two representatives of the Noctis family — its signature accents (mint-green
  // strings, warm-pink keywords, gold functions) over a deep-teal night and a
  // pale-lilac day. Grouped with Dark / Light in the gallery, not a section of
  // their own.

  /// Noctis — the original deep teal night.
  static final ColorScheme noctis = _build(
    brightness: Brightness.dark,
    surface: const Color(0xFF052529),
    onSurface: const Color(0xFFB2CACD),
    primary: const Color(0xFF49E9A6),
    secondary: const Color(0xFFDF769B),
    tertiary: const Color(0xFFD5971A),
    error: const Color(0xFFE34E1C),
  );

  /// Noctis Lilac — gentle lilac daylight.
  static final ColorScheme noctisLilac = _build(
    brightness: Brightness.light,
    surface: const Color(0xFFF2F1F8),
    onSurface: const Color(0xFF0C006B),
    primary: const Color(0xFF00B368),
    secondary: const Color(0xFFFF5792),
    tertiary: const Color(0xFFA88C00),
    error: const Color(0xFFFF4000),
  );

  // ---- Derivation ---------------------------------------------------------

  /// Builds a full 30-role [ColorScheme] from a palette's identity colors,
  /// tuning tones so every meaningful pair clears WCAG AA.
  static ColorScheme _build({
    required Brightness brightness,
    required Color surface,
    required Color onSurface,
    required Color primary,
    required Color secondary,
    required Color tertiary,
    required Color error,
  }) {
    final dark = brightness == Brightness.dark;

    // The ink the tiers are mixed toward; [onSurf] below is this, tuned again
    // against the tier furthest toward it.
    final ink = _tuneFg(onSurface, surface, _text);

    // Surface-container tiers: every tier is the
    // surface mixed toward the foreground by a fraction of the Highest step,
    // so cards (Low), menus and nav bars (default), dialogs (High) and filled
    // inputs (Highest) each sit on a distinct tone instead of all falling
    // back to `surface`. Lowest steps the other way, toward the pole away
    // from the foreground (white on a light theme, black on a dark one).
    final highestStep = dark ? 0.14 : 0.10;
    Color tier(double fraction) => _mix(surface, ink, highestStep * fraction);
    final surfaceHighest = tier(1);
    final surfaceHigh = tier(0.75);
    final surfaceContainer = tier(0.50);
    final surfaceLow = tier(0.25);
    final surfaceLowest = _mix(
      surface,
      dark ? const Color(0xFF000000) : const Color(0xFFFFFFFF),
      dark ? 0.30 : 0.60,
    );
    // As in Material 3: Dim is darker than the canvas on a light theme and
    // equals it on a dark one; Bright is the reverse.
    final surfaceDim = dark ? surface : tier(1.25);
    final surfaceBright = dark ? tier(1.25) : surface;

    // Every foreground below sits on the canvas and on the container tiers
    // above it: cards on Low, menus on the default tier, dialogs on High,
    // filled inputs on Highest. The tiers step from the canvas toward the
    // ink, so a colour that clears its bar on both the canvas and Highest
    // clears it on every tier between. Dim (light) and Bright (dark) step
    // further, but neither the app nor Flutter's Material widgets draw on
    // them, and tuning against them would shift the palettes' accents more
    // than any drawn surface needs. The second pass only moves further from
    // the side the first moved away from, so it cannot undo it.
    final inkward = surfaceHighest;
    Color onTiers(Color fg, double target) =>
        _tuneFg(_tuneFg(fg, surface, target), inkward, target);
    Color accentOnTiers(Color c) =>
        _ensureAgainst(_ensureAgainst(c, surface, _text), inkward, _text);

    final onSurf = onTiers(ink, _text);
    // Variant foreground: a touch lower in emphasis but still AA text.
    final onSurfVar = onTiers(_mix(onSurf, surface, 0.30), _text);
    // Borders (input and chip outlines) only need 3:1 (non-text), but on
    // every tier a bordered control can sit on.
    final outline = onTiers(_mix(onSurf, surface, 0.55), _nonText);
    final outlineVariant = _mix(onSurf, surface, 0.75);

    // Every accent is rendered as body-sized text or an icon somewhere
    // (section headers, text buttons, error messages, input labels, the
    // Performed status, dialect badges), on the canvas or a card or dialog,
    // so each needs AA text (4.5:1) on every tier, not just the 3:1
    // non-text bar.
    final p = _accent(accentOnTiers(primary), _text);
    final s = _accent(accentOnTiers(secondary), _text);
    final t = _accent(accentOnTiers(tertiary), _text);
    final e = _accent(accentOnTiers(error), _text);

    final pc = _container(primary, brightness, _text);
    final sc = _container(secondary, brightness, _text);
    final tc = _container(tertiary, brightness, _text);
    final ec = _container(error, brightness, _text);

    return ColorScheme(
      brightness: brightness,
      primary: p.color,
      onPrimary: p.on,
      primaryContainer: pc.color,
      onPrimaryContainer: pc.on,
      secondary: s.color,
      onSecondary: s.on,
      secondaryContainer: sc.color,
      onSecondaryContainer: sc.on,
      tertiary: t.color,
      onTertiary: t.on,
      tertiaryContainer: tc.color,
      onTertiaryContainer: tc.on,
      error: e.color,
      onError: e.on,
      errorContainer: ec.color,
      onErrorContainer: ec.on,
      surface: surface,
      onSurface: onSurf,
      onSurfaceVariant: onSurfVar,
      surfaceContainerLowest: surfaceLowest,
      surfaceContainerLow: surfaceLow,
      surfaceContainer: surfaceContainer,
      surfaceContainerHigh: surfaceHigh,
      surfaceContainerHighest: surfaceHighest,
      surfaceDim: surfaceDim,
      surfaceBright: surfaceBright,
      outline: outline,
      outlineVariant: outlineVariant,
      shadow: const Color(0xFF000000),
      scrim: const Color(0xFF000000),
      inverseSurface: onSurf,
      onInverseSurface: surface,
      // The SnackBar action (Undo) is drawn in inversePrimary on
      // inverseSurface, so it must read as text there; the raw
      // accent was as low as 1:1 on some palettes.
      inversePrimary: _ensureAgainst(primary, onSurf, _text),
    );
  }

  // ---- Hand-kept status tokens -------------------------------------------

  /// The Broken status token a palette keeps by hand, in place of the one
  /// `AppThemeExtension.fromColorScheme` derives from its `error`; null for
  /// every palette but Everforest Light.
  ///
  /// Everforest Light's Broken was this coral until its onSurface was
  /// darkened for focused rows; derived from the darker onSurface it would
  /// be the raw error red (#CF0C08). The maintainer chose to keep the coral
  /// (2026-12-18). It still passes through the same easing and contrast
  /// checks as a derived token (`palette_contrast_test.dart`).
  ///
  /// The palette is recognised by the roles a derived Broken depends on, at
  /// 8 bits, rather than by `==`: a custom theme copied from it (which stores
  /// 8-bit roles over Material's defaults) keeps the coral until one of
  /// those roles is edited. A copy made in 1.0 holds the error that palette
  /// had then, one step redder, so that one is recognised too.
  static Color? statusBrokenFor(ColorScheme scheme) {
    final ours = _brokenInputs(everforestLight);
    final theirs = _brokenInputs(scheme);
    for (var i = 0; i < ours.length; i++) {
      if (ours[i] != theirs[i]) return null;
    }
    final error = scheme.error.toARGB32();
    return error == everforestLight.error.toARGB32() ||
            error == _everforestLightErrorIn1_0
        ? const Color(0xFFDE524A)
        : null;
  }

  static const int _everforestLightErrorIn1_0 = 0xFFD00C08;

  /// The roles a derived Broken depends on, besides `error`.
  static List<int> _brokenInputs(ColorScheme s) => [
    s.brightness.index,
    s.onSurface.toARGB32(),
    s.surface.toARGB32(),
    s.surfaceContainerLow.toARGB32(),
    s.surfaceContainer.toARGB32(),
  ];

  // ---- WCAG helpers -------------------------------------------------------

  /// Relative luminance per WCAG 2.x.
  static double _luminance(Color c) => c.computeLuminance();

  /// WCAG contrast ratio between two opaque colors (1..21).
  static double _contrast(Color a, Color b) {
    final la = _luminance(a);
    final lb = _luminance(b);
    final hi = la > lb ? la : lb;
    final lo = la > lb ? lb : la;
    return (hi + 0.05) / (lo + 0.05);
  }

  static Color _mix(Color a, Color b, double t) => Color.lerp(a, b, t)!;

  /// Picks black or white — whichever contrasts more against [bg].
  static Color _pole(Color bg) {
    const black = Color(0xFF0B0B0B);
    const white = Color(0xFFFAFAFA);
    return _contrast(white, bg) >= _contrast(black, bg) ? white : black;
  }

  /// Nudges [fg] toward the contrast-raising pole (relative to [bg]) until it
  /// clears [target]. Contrast is monotonic in the blend fraction, so we binary
  /// search the minimum shift that satisfies the target.
  static Color _tuneFg(Color fg, Color bg, double target) {
    if (_contrast(fg, bg) >= target) return fg;
    final pole = _pole(bg);
    var lo = 0.0;
    var hi = 1.0;
    for (var i = 0; i < 24; i++) {
      final mid = (lo + hi) / 2;
      if (_contrast(_mix(fg, pole, mid), bg) >= target) {
        hi = mid;
      } else {
        lo = mid;
      }
    }
    return _mix(fg, pole, hi);
  }

  /// An accent + its on-color, both AA. Keeps the accent's hue: only the
  /// accent's *lightness* shifts (toward the pole opposite its on-color) when
  /// the natural on-color can't reach the target on the raw accent.
  static _Pair _accent(Color base, double target) {
    final on = _pole(base);
    if (_contrast(on, base) >= target) return _Pair(base, on);

    final hsl = HSLColor.fromColor(base);
    // on is light -> darken base; on is dark -> lighten base.
    final darken = on.computeLuminance() > 0.5;
    var lo = 0.0;
    var hi = 1.0;
    double lightnessAt(double f) {
      final l = darken
          ? hsl.lightness * (1 - f)
          : hsl.lightness + (1 - hsl.lightness) * f;
      return l.clamp(0.0, 1.0);
    }

    for (var i = 0; i < 24; i++) {
      final mid = (lo + hi) / 2;
      final c = hsl.withLightness(lightnessAt(mid)).toColor();
      if (_contrast(on, c) >= target) {
        hi = mid;
      } else {
        lo = mid;
      }
    }
    return _Pair(hsl.withLightness(lightnessAt(hi)).toColor(), on);
  }

  /// Shifts [base]'s lightness (hue preserved) toward whichever pole
  /// contrasts more with [bg] until it clears [target] against [bg]. Used to
  /// keep the four accents — which render as text (headers, text buttons,
  /// error messages, badges) and, for primary, as the focus ring — readable
  /// on the canvas and container tiers, and `inversePrimary` readable on the
  /// inverse surface, even when they are otherwise fine as button fills.
  static Color _ensureAgainst(Color base, Color bg, double target) {
    if (_contrast(base, bg) >= target) return base;
    final hsl = HSLColor.fromColor(base);
    // Move toward whichever pole contrasts more with [bg]. Luminance >= 0.5 is
    // not that test: a mid-grey inverse surface (luminance ~0.4) is "dark" by
    // it, yet only darkening the accent can clear 4.5:1 on it.
    final darken = _pole(bg).computeLuminance() < 0.5;
    double lightnessAt(double f) {
      final l = darken
          ? hsl.lightness * (1 - f)
          : hsl.lightness + (1 - hsl.lightness) * f;
      return l.clamp(0.0, 1.0);
    }

    var lo = 0.0;
    var hi = 1.0;
    for (var i = 0; i < 24; i++) {
      final mid = (lo + hi) / 2;
      if (_contrast(hsl.withLightness(lightnessAt(mid)).toColor(), bg) >=
          target) {
        hi = mid;
      } else {
        lo = mid;
      }
    }
    return hsl.withLightness(lightnessAt(hi)).toColor();
  }

  /// A container tone for [base] plus an AA on-color, keeping [base]'s hue.
  static _Pair _container(Color base, Brightness brightness, double target) {
    final dark = brightness == Brightness.dark;
    final hsl = HSLColor.fromColor(base);
    final container = hsl
        .withLightness(dark ? 0.26 : 0.90)
        .withSaturation((hsl.saturation * (dark ? 0.55 : 0.60)).clamp(0.0, 1.0))
        .toColor();
    final onStart = hsl.withLightness(dark ? 0.92 : 0.20).toColor();
    return _Pair(container, _tuneFg(onStart, container, target));
  }
}

/// A color paired with an AA-compliant on-color.
class _Pair {
  const _Pair(this.color, this.on);
  final Color color;
  final Color on;
}
