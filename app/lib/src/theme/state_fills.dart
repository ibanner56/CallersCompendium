import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'app_theme_extension.dart';
import 'color_schemes.dart';
import 'oklch.dart';
import 'wcag.dart';

/// The translucent fills a control paints behind its text while it is hovered,
/// has keyboard focus, or is pressed (#3104).
///
/// All four are one tint at different strengths. Material's own fills are the
/// text's colour, or a gray, and pull the background toward the text: a
/// palette tuned to read at 4.5:1 at rest fell to as little as 1.3:1 while a
/// row was held. The tint here is searched for instead, so that under every
/// combination of the fills:
///
/// * text that reads at 4.5:1 at rest still does (7:1 in High
///   contrast, for text that reads at 7:1 there);
/// * borders and status icons that read at 3:1 still do;
/// * a colour already under its bar (a custom theme's) gets no worse, unless
///   it is on the wrong side of its background to begin with (paler than a
///   pale one).
///
/// A custom theme can make that impossible, with dark text on some
/// backgrounds and pale text on others. Its main text is then still safe, and
/// the text on the other side can lose contrast.
///
/// Among the tints that do, it takes the one whose keyboard-focus fill looks
/// closest to [_target] away from the background, so the fills are about as
/// visible in every theme. Where a palette leaves no room for that, the fill
/// is as visible as it can be. The hue is the background's own, or the focus
/// ring's where the background's would come out too faint ([_faint]), where
/// the background is gray, and in High contrast.
///
/// `state_fills_contrast_test.dart` holds every bundled theme to the bars.
@immutable
class StateFills {
  const StateFills._({
    required this.hover,
    required this.focus,
    required this.pressed,
  });

  final Color hover;
  final Color focus;

  /// Both the pressed highlight and the ripple under it.
  final Color pressed;

  /// The fills as a [ButtonStyle.overlayColor].
  WidgetStateProperty<Color?> get overlay =>
      WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.pressed)) return pressed;
        if (states.contains(WidgetState.hovered)) return hover;
        if (states.contains(WidgetState.focused)) return focus;
        return null;
      });

  /// The fills for controls on [scheme]'s canvas, cards, sheets, dialogs and
  /// fields, and on its selection fill.
  factory StateFills.forScheme(
    ColorScheme scheme,
    AppThemeExtension ext, {
    bool highContrast = false,
  }) => _cached((scheme, ext.focusRing, highContrast), () {
    final bar = highContrast ? _aaaText : Wcag.aaText;
    return _search(
      background: scheme.surface,
      text: scheme.onSurface,
      accent: ext.focusRing,
      highContrast: highContrast,
      grounds: [
        for (final tier in [
          scheme.surface,
          scheme.surfaceContainerLowest,
          scheme.surfaceContainerLow,
          scheme.surfaceContainer,
          scheme.surfaceContainerHigh,
          scheme.surfaceContainerHighest,
        ])
          _Ground(tier, [
            (scheme.onSurface, bar),
            (scheme.onSurfaceVariant, bar),
            (scheme.primary, bar),
            (scheme.secondary, bar),
            (scheme.tertiary, bar),
            (scheme.error, bar),
            (scheme.outline, Wcag.aaNonText),
          ]),
        _Ground(scheme.secondaryContainer, [
          (scheme.onSecondaryContainer, bar),
        ]),
        // A status chip in a row: its own tint lies over the row's fills.
        for (final tier in [scheme.surface, scheme.surfaceContainerLow])
          for (final token in {
            ext.statusDraft,
            ext.statusFinalized,
            ext.statusPerformed,
            ext.statusDeprecated,
            ext.statusBroken,
          })
            _Ground(
              tier,
              [
                (scheme.onSurface, bar),
                (
                  AppThemeExtension.statusIconColor(token, scheme),
                  Wcag.aaNonText,
                ),
              ],
              over: token.withValues(alpha: AppThemeExtension.statusTintAlpha),
            ),
      ],
    );
  });

  /// The fills for a button labelled in [text] on one [background] of
  /// [scheme]'s that [StateFills.forScheme] does not cover, such as a
  /// snackbar's.
  factory StateFills.on(
    ColorScheme scheme, {
    required Color background,
    required Color text,
  }) => _cached((scheme, background, text), () {
    // `OnSelectionFill` changes the outline alone.
    final highContrast =
        scheme.copyWith(outline: AppColorSchemes.highContrast.outline) ==
        AppColorSchemes.highContrast;
    return _search(
      background: background,
      text: text,
      accent: text,
      highContrast: highContrast,
      grounds: [
        // High contrast's snackbar label is under 7:1 at rest, and held to
        // 4.5:1 so that its fills can be seen at all.
        _Ground(background, [
          (
            text,
            highContrast && Wcag.contrastRatio(text, background) >= _aaaText
                ? _aaaText
                : Wcag.aaText,
          ),
        ]),
      ],
    );
  });

  /// The fills for a button that is a solid [background] of its own, labelled
  /// in [text]: a shade of its own color, deeper under a pale label and paler
  /// under a dark one. Moving away from the label only adds contrast, so
  /// nothing is searched for but strength ([_target]). Where the background is
  /// already too near black or white for that to show, [StateFills.on].
  factory StateFills.solid(
    ColorScheme scheme, {
    required Color background,
    required Color text,
  }) => _cached(('solid', scheme, background, text), () {
    final dark = background.computeLuminance() < text.computeLuminance();
    final own = toOklch(background);
    final end = dark ? 0.0 : 1.0;
    StateFills at(double way) => StateFills._of(
      fromOklch(
        own.lightness + (end - own.lightness) * way,
        own.chroma,
        own.hue,
      ),
      dark: dark,
      strength: 1,
    );
    double seen(StateFills fills) =>
        colorDifference(background, Color.alphaBlend(fills.focus, background));
    var low = 0.0, high = 1.0;
    for (var i = 0; i < 9; i++) {
      final middle = (low + high) / 2;
      if (seen(at(middle)) >= _target) {
        high = middle;
      } else {
        low = middle;
      }
    }
    final fills = at(high);
    return seen(fills) >= _faint
        ? fills
        : StateFills.on(scheme, background: background, text: text);
  });

  /// The fills of a filled button.
  factory StateFills.onPrimary(ColorScheme scheme) => StateFills.solid(
    scheme,
    background: scheme.primary,
    text: scheme.onPrimary,
  );

  /// The fills of a tonal button or a selected segment.
  factory StateFills.onSelection(ColorScheme scheme) => StateFills.on(
    scheme,
    background: scheme.secondaryContainer,
    text: scheme.onSecondaryContainer,
  );

  /// The fills of a floating action button.
  factory StateFills.onFab(ColorScheme scheme) => StateFills.on(
    scheme,
    background: scheme.primaryContainer,
    text: scheme.onPrimaryContainer,
  );

  static const double _aaaText = 7;

  /// How far the keyboard-focus fill should look from the background
  /// ([colorDifference]). The maintainer chose this strength ("Medium"), and
  /// the choice of hue, from renders of every theme (#3104, 2026-12-25).
  /// High contrast asks for more and gets what 7:1 leaves, except on a
  /// [StateFills.solid] button, which aims for the same as every theme.
  static const double _target = 8.5;
  static const double _highContrastTarget = 18;

  /// Below this the background's own hue is too faint to use.
  static const double _faint = 4;

  /// Less chroma than this is a gray, with no hue worth keeping.
  static const double _gray = 0.004;

  static const double _maxChroma = 0.26;
  static const double _chromaStep = 0.02;

  /// Opacities at full strength, and the fractions of them tried when a
  /// palette needs less.
  static const _onDark = (hover: 0.20, focus: 0.38, pressed: 0.20);
  static const _onLight = (hover: 0.30, focus: 0.55, pressed: 0.30);
  static const _strengths = [1.0, 0.85, 0.7, 0.55, 0.4, 0.3];

  static StateFills _search({
    required Color background,
    required Color text,
    required Color accent,
    required bool highContrast,
    required List<_Ground> grounds,
  }) {
    final dark = background.computeLuminance() < text.computeLuminance();
    final target = highContrast ? _highContrastTarget : _target;

    ({StateFills fills, double seen})? inHueOf(Color source) {
      final hue = toOklch(source);
      return _inHue(
        hue: hue.hue,
        maxChroma: hue.chroma > _gray ? _maxChroma : 0,
        dark: dark,
        background: background,
        from: toOklch(text).lightness,
        target: target,
        grounds: grounds,
      );
    }

    final own = highContrast || toOklch(background).chroma <= _gray
        ? null
        : inHueOf(background);
    if (own != null && own.seen >= _faint) return own.fills;
    final accented = inHueOf(accent);
    if (accented != null && accented.seen > (own?.seen ?? 0)) {
      return accented.fills;
    }
    if (own != null) return own.fills;
    // Nothing keeps every pair (a custom theme with text on both sides of its
    // backgrounds): black under light text, white under dark, which never
    // costs the theme's main text anything. It does cost text on the other
    // side, so it is as weak as any fill gets.
    return StateFills._of(
      dark ? const Color(0xFF000000) : const Color(0xFFFFFFFF),
      dark: dark,
      strength: _strengths.last,
    );
  }

  /// The passing tint of one hue whose focus fill is closest to [target], and
  /// how visible that fill is; null when none passes.
  static ({StateFills fills, double seen})? _inHue({
    required double hue,
    required double maxChroma,
    required bool dark,
    required Color background,
    required double from,
    required double target,
    required List<_Ground> grounds,
  }) {
    ({StateFills fills, double seen})? best;
    var bestMiss = double.infinity;
    final chromas = maxChroma == 0
        ? const [0.0]
        : [
            for (var i = 1; i <= (maxChroma / _chromaStep).round(); i++)
              i * _chromaStep,
          ];
    for (final strength in _strengths) {
      for (final chroma in chromas) {
        StateFills at(double lightness) => StateFills._of(
          fromOklch(lightness, chroma, hue),
          dark: dark,
          strength: strength,
        );
        bool passes(StateFills fills) => grounds.every((g) => g.holds(fills));

        // The lightness nearest the text that passes. Away from the text is
        // black on a dark theme and white on a light one.
        final away = dark ? 0.0 : 1.0;
        var fills = at(from);
        if (!passes(fills)) {
          var low = 0.0, high = 1.0;
          for (var i = 0; i < 9; i++) {
            final middle = (low + high) / 2;
            if (passes(at(from + (away - from) * middle))) {
              high = middle;
            } else {
              low = middle;
            }
          }
          fills = at(from + (away - from) * high);
          if (!passes(fills)) continue;
        }
        final seen = colorDifference(
          background,
          Color.alphaBlend(fills.focus, background),
        );
        final miss = (seen - target).abs();
        if (miss < bestMiss - 0.05) {
          bestMiss = miss;
          best = (fills: fills, seen: seen);
        }
      }
      if (bestMiss < 0.5) break;
    }
    return best;
  }

  factory StateFills._of(
    Color tint, {
    required bool dark,
    required double strength,
  }) {
    final full = dark ? _onDark : _onLight;
    Color at(double alpha) =>
        tint.withAlpha((alpha * strength * 255).round().clamp(0, 255));
    return StateFills._(
      hover: at(full.hover),
      focus: at(full.focus),
      pressed: at(full.pressed),
    );
  }

  // The app builds its theme inside a builder, and a search takes a few
  // milliseconds, so the results are kept. The limit is for a dance page
  // colored by its title, where every title is a scheme of its own.
  static final Map<Object, StateFills> _cache = {};
  static const int _cacheLimit = 32;

  static StateFills _cached(Object key, StateFills Function() search) {
    if (_cache[key] case final fills?) return fills;
    if (_cache.length >= _cacheLimit) _cache.remove(_cache.keys.first);
    return _cache[key] = search();
  }

  @override
  bool operator ==(Object other) =>
      other is StateFills &&
      other.hover == hover &&
      other.focus == focus &&
      other.pressed == pressed;

  @override
  int get hashCode => Object.hash(hover, focus, pressed);
}

/// The style for a [TextButton] or [MenuItemButton] labelled in [foreground]
/// rather than the theme's `primary`.
///
/// Used in place of `TextButton.styleFrom(foregroundColor: …)`, which also
/// sets the button's hover, focus and pressed fills to a tint of its label and
/// so drops the theme's [StateFills]. [fills] are for a button on a background
/// of its own ([StateFills.on]); without them the theme's apply.
ButtonStyle textButtonStyleIn(Color foreground, {StateFills? fills}) =>
    ButtonStyle(
      foregroundColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.disabled) ? null : foreground,
      ),
      overlayColor: fills?.overlay,
    );

/// The style for an [IconButton] in [foreground] rather than the theme's
/// `onSurfaceVariant`, for the reason [textButtonStyleIn] gives. A null
/// [foreground] leaves the theme's.
///
/// Used in place of `IconButton(color: …)`, which sets the fills the same way.
ButtonStyle iconButtonStyleIn(Color? foreground, {StateFills? fills}) =>
    ButtonStyle(
      foregroundColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.disabled) ? null : foreground,
      ),
      overlayColor: fills?.overlay,
    );

/// The style for a [PopupMenuButton] shown as an icon. It gives its button a
/// color of its own, which would drop the icon button theme's fills.
/// Pass a [context] from inside the app bar for a menu there, so that it matches
/// the icons beside it. Give a `Builder` used for that a key: without one, an
/// action added before it gives the menu a new state, which drops an open menu's
/// choice and the keyboard focus.
ButtonStyle menuButtonStyle(BuildContext context) =>
    ButtonStyle(overlayColor: IconButtonTheme.of(context).style?.overlayColor);

/// The hover, focus and pressed fills of a tonal [FilledButton], which would
/// otherwise take the filled button's, made for another background.
ButtonStyle tonalButtonStyle(ColorScheme scheme) =>
    ButtonStyle(overlayColor: StateFills.onSelection(scheme).overlay);

/// The style for a text button on a snackbar.
ButtonStyle snackBarButtonStyle(ColorScheme scheme) => textButtonStyleIn(
  scheme.inversePrimary,
  fills: StateFills.on(
    scheme,
    background: scheme.inverseSurface,
    text: scheme.inversePrimary,
  ),
);

/// One background the fills are laid on, and the colours read on it.
///
/// Works in 8-bit channels, as the screen does: a ratio that passes unrounded
/// can fall just under its bar once painted.
class _Ground {
  _Ground(Color color, List<(Color, double)> read, {Color? over})
    : _base = _channels(color),
      _over = over == null ? null : _channels(over),
      _overAlpha = over?.a ?? 0 {
    final rest = _luminanceOf(_base[0], _base[1], _base[2]);
    final body = read.first.$1.computeLuminance();
    for (final (color, bar) in read) {
      final own = Color(color.toARGB32()).computeLuminance();
      final ratio = (math.max(own, rest) + 0.05) / (math.min(own, rest) + 0.05);
      if (ratio < bar && (own > rest) != (body > rest)) continue;
      final need = math.min(bar, ratio);
      if (own > rest) {
        _brightest = math.min(_brightest, (own + 0.05) / need - 0.05);
      } else {
        _darkest = math.max(_darkest, need * (own + 0.05) - 0.05);
      }
    }
  }

  final List<int> _base;
  final List<int>? _over;
  final double _overAlpha;

  /// The luminances between which everything on this background still reads.
  double _darkest = double.negativeInfinity;
  double _brightest = double.infinity;

  /// Whether everything on this background still reads under every
  /// combination of [fills]. Material lays hover and focus down first, then
  /// the ripple, then the pressed highlight; the ripple may have faded.
  ///
  /// Starts from the deepest stacks, which fail first: this runs thousands of
  /// times in a search.
  bool holds(StateFills fills) {
    final tint = _channels(fills.hover);
    final h = fills.hover.a, f = fills.focus.a, p = fills.pressed.a;
    return _holdsUnder(tint, h, f, p) &&
        _holdsUnder(tint, f, h, p) &&
        _holdsUnder(tint, f, 0, p) &&
        _holdsUnder(tint, h, 0, p) &&
        _holdsUnder(tint, 0, 0, p);
  }

  /// The fills [first] and [second], then none, one or two of [press].
  bool _holdsUnder(List<int> tint, double first, double second, double press) {
    int laid(int channel, double alpha, int under) =>
        (tint[channel] * alpha + under * (1 - alpha)).round();
    var r = laid(0, second, laid(0, first, _base[0]));
    var g = laid(1, second, laid(1, first, _base[1]));
    var b = laid(2, second, laid(2, first, _base[2]));
    for (var presses = 0; ; presses++) {
      final luminance = _luminanceOf(r, g, b);
      if (luminance < _darkest - 1e-9 || luminance > _brightest + 1e-9) {
        return false;
      }
      if (presses == 2) return true;
      r = laid(0, press, r);
      g = laid(1, press, g);
      b = laid(2, press, b);
    }
  }

  /// The luminance of a painted background, under [_over] when there is one.
  double _luminanceOf(int r, int g, int b) {
    final over = _over;
    if (over == null) {
      return 0.2126 * _linear[r] + 0.7152 * _linear[g] + 0.0722 * _linear[b];
    }
    int seen(int channel, int under) =>
        (over[channel] * _overAlpha + under * (1 - _overAlpha)).round();
    return 0.2126 * _linear[seen(0, r)] +
        0.7152 * _linear[seen(1, g)] +
        0.0722 * _linear[seen(2, b)];
  }

  static List<int> _channels(Color color) {
    final argb = color.toARGB32();
    return [(argb >> 16) & 0xFF, (argb >> 8) & 0xFF, argb & 0xFF];
  }

  static final List<double> _linear = [
    for (var i = 0; i < 256; i++)
      i / 255 <= 0.04045
          ? i / 255 / 12.92
          : math.pow((i / 255 + 0.055) / 1.055, 2.4).toDouble(),
  ];
}
