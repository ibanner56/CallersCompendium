import 'package:material_ui/material_ui.dart';

import 'app_theme_extension.dart';

/// Re-colours the focus ring and the outlines of the buttons under [child]
/// with [color], for controls drawn on a fill (`secondaryContainer`, the
/// selection fill) instead of on the canvas (#3136).
///
/// A button's outline is the scheme's `outline` and its keyboard-focus ring is
/// the theme's focus-ring colour; both are tuned against the canvas. On the
/// selection fill High contrast's pale mint puts them at 1.19:1 and 1.09:1,
/// and a few gallery palettes fall under 3:1 too. [color] is the fill's own
/// foreground (`onSecondaryContainer`), the colour its text already takes, so
/// no palette colour changes and no new colour is introduced.
///
/// Only a border that is the theme's outline or focus-ring colour is
/// re-coloured (dimmed to 38 % when the control is disabled, as Material dims
/// a disabled control); other borders are left as the theme set them.
/// Everything else about the button styles, including widths, shapes and
/// sizes, is kept.
///
/// The focus ring is carried by an [OnSelectionFillScope], which is not a
/// theme, so a menu opened from a control here (Flutter carries the [Theme]
/// into a route, but not this) keeps the ring the surrounding theme gives its
/// own surface. The button borders do travel in the [Theme], which a menu has
/// none of; show a dialog or sheet from a context above this widget.
///
/// Pass [ring] false for a control whose focus ring is drawn *outside* the
/// fill (its own fill, on the canvas around it): its ring stays in the theme's
/// colour, tuned for the canvas, and only its borders change.
class OnSelectionFill extends StatelessWidget {
  const OnSelectionFill({
    super.key,
    required this.color,
    required this.child,
    this.ring = true,
  });

  /// The colour for outlines and the focus ring: the fill's foreground.
  final Color color;

  /// Whether the focus ring takes [color] too.
  final bool ring;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final themed = Theme(
      // The ring is not in the theme: see the class comment.
      data: onSelectionFillTheme(Theme.of(context), color),
      child: child,
    );
    return ring ? OnSelectionFillScope(color: color, child: themed) : themed;
  }
}

/// The focus-ring colour for controls under an [OnSelectionFill]; read by
/// `FocusRingLayer`, which draws the ring.
class OnSelectionFillScope extends InheritedWidget {
  const OnSelectionFillScope({
    super.key,
    required this.color,
    required super.child,
  });

  final Color color;

  /// The ring colour in effect for [context], or null outside any fill.
  static Color? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<OnSelectionFillScope>()?.color;

  @override
  bool updateShouldNotify(OnSelectionFillScope old) => color != old.color;
}

/// [theme] with its button outlines in [color]; see
/// [OnSelectionFill].
ThemeData onSelectionFillTheme(ThemeData theme, Color color) {
  final scheme = theme.colorScheme;
  final ext = theme.extension<AppThemeExtension>();
  final replaced = {scheme.outline, ?ext?.focusRing};
  final dimmed = color.withValues(alpha: 0.38);

  BorderSide? recolor(BorderSide? side, Set<WidgetState> states) =>
      side != null && replaced.contains(side.color)
      ? side.copyWith(
          color: states.contains(WidgetState.disabled) ? dimmed : color,
        )
      : side;

  ButtonStyle? restyle(ButtonStyle? style, {bool fallbackOutline = false}) {
    final side = style?.side;
    if (side == null) {
      if (!fallbackOutline) return style;
      // Material's own outlined button: an outline in `outline`, dimmed to a
      // faint onSurface when disabled.
      return (style ?? const ButtonStyle()).copyWith(
        side: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? BorderSide(color: scheme.onSurface.withValues(alpha: 0.12))
              : BorderSide(color: color),
        ),
      );
    }
    return style!.copyWith(
      side: WidgetStateProperty.resolveWith((s) => recolor(side.resolve(s), s)),
    );
  }

  return theme.copyWith(
    colorScheme: scheme.copyWith(outline: color),
    filledButtonTheme: FilledButtonThemeData(
      style: restyle(theme.filledButtonTheme.style),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: restyle(theme.outlinedButtonTheme.style, fallbackOutline: true),
    ),
    textButtonTheme: TextButtonThemeData(
      style: restyle(theme.textButtonTheme.style),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: restyle(theme.iconButtonTheme.style),
    ),
  );
}
