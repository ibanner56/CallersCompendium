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
/// re-coloured; other borders and a disabled control's dimmed outline are left
/// as the theme set them. Everything else about the button styles, including
/// widths, shapes and sizes, is kept.
class OnSelectionFill extends StatelessWidget {
  const OnSelectionFill({super.key, required this.color, required this.child});

  /// The colour for outlines and the focus ring: the fill's foreground.
  final Color color;

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Theme(data: onSelectionFillTheme(Theme.of(context), color), child: child);
}

/// [theme] with its focus ring and button outlines in [color]; see
/// [OnSelectionFill].
ThemeData onSelectionFillTheme(ThemeData theme, Color color) {
  final scheme = theme.colorScheme;
  final ext = theme.extension<AppThemeExtension>();
  final replaced = {scheme.outline, ?ext?.focusRing};

  BorderSide? recolor(BorderSide? side) => side != null &&
          replaced.contains(side.color)
      ? side.copyWith(color: color)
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
      side: WidgetStateProperty.resolveWith((s) => recolor(side.resolve(s))),
    );
  }

  return theme.copyWith(
    colorScheme: scheme.copyWith(outline: color),
    extensions: [
      for (final e in theme.extensions.values)
        if (e is AppThemeExtension) e.copyWith(focusRing: color) else e,
    ],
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
