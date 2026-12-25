import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoPageTransitionsBuilder;
import 'package:material_ui/material_ui.dart';

import 'app_theme_extension.dart';
import 'app_typography.dart';
import 'color_schemes.dart';
import 'component_themes.dart';
import 'state_fills.dart';

/// Assembles the app's [ThemeData] from the design-system foundation:
/// palette "Hearth" [ColorScheme]s, the Fraunces/Atkinson [TextTheme],
/// adaptive density, the hover, focus and pressed fills ([StateFills]), the
/// shared component
/// sub-themes ([ComponentThemes]), and the semantic [AppThemeExtension] (which
/// carries the spacing/shape/status/focus-ring tokens for widgets to read).
///
/// This replaces the two inline seed lines that previously lived in
/// `main.dart`. Component treatments (buttons, chips, cards, list tiles, the
/// shared `InputDecorationTheme`, dialogs, nav) are defined once in
/// [ComponentThemes] and driven from the tokens (UX-2, §5).
///
/// The **high-contrast** theme is a special case: because HC deliberately
/// defeats tonal/elevation cues, its components are *outline-driven* (real
/// borders) with a high-visibility ≥3px focus ring (`#FFD54A`) per UX-1
/// (`ux-modernization.md` §1b, §7). That variation lives in [ComponentThemes].
class AppTheme {
  const AppTheme._();

  static ThemeData get light => _build(AppColorSchemes.light);
  static ThemeData get dark => _build(AppColorSchemes.dark);
  static ThemeData get highContrast =>
      _build(AppColorSchemes.highContrast, highContrast: true);

  /// Builds the app [ThemeData] for any [scheme] — used by the UX-6 theme
  /// gallery, whose palettes each pin a concrete [ColorScheme]
  /// (`docs/design/ux-modernization.md` §4A). Gallery palettes are standard
  /// (non-high-contrast) themes; only the built-in "High contrast" selection
  /// uses the outline-driven variation via [highContrast].
  static ThemeData fromScheme(ColorScheme scheme) => _build(scheme);

  /// [theme] with page transitions and the [ExpansionTile] animation turned
  /// off, for the in-app Reduce motion switch. Dialogs and
  /// bottom sheets have no theme hook for their animation, so each call site
  /// passes `AppMotion.styleFor(context)` instead.
  ///
  /// iOS and macOS keep the Cupertino builder at zero duration rather than a
  /// bare instant one, because the edge swipe back lives in that builder.
  /// Pushes and completed swipes are instant; a swipe let go before halfway
  /// still slides the page back, a motion the user started.
  static ThemeData withoutMotion(ThemeData theme) => theme.copyWith(
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: <TargetPlatform, PageTransitionsBuilder>{
        TargetPlatform.android: _NoTransitionsBuilder(),
        TargetPlatform.iOS: _InstantCupertinoTransitionsBuilder(),
        TargetPlatform.macOS: _InstantCupertinoTransitionsBuilder(),
        TargetPlatform.windows: _NoTransitionsBuilder(),
        TargetPlatform.linux: _NoTransitionsBuilder(),
        TargetPlatform.fuchsia: _NoTransitionsBuilder(),
      },
    ),
    expansionTileTheme: theme.expansionTileTheme.copyWith(
      expansionAnimationStyle: AnimationStyle.noAnimation,
    ),
  );

  static ThemeData _build(ColorScheme scheme, {bool highContrast = false}) {
    final textTheme = AppTypography.textTheme.apply(
      bodyColor: scheme.onSurface,
      displayColor: scheme.onSurface,
      decorationColor: scheme.onSurface,
    );

    final extension = AppThemeExtension.fromColorScheme(
      scheme,
      highContrast: highContrast,
    );

    final fills = StateFills.forScheme(
      scheme,
      extension,
      highContrast: highContrast,
    );

    final components = ComponentThemes.forScheme(
      scheme,
      extension,
      fills: fills,
      highContrast: highContrast,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      textTheme: textTheme,
      // Compact on desktop, comfortable on touch — chosen per platform.
      visualDensity: VisualDensity.adaptivePlatformDensity,
      // What a row paints behind its text while hovered, focused or pressed.
      // FocusRingLayer, not the focus fill, is what makes keyboard focus easy
      // to find.
      hoverColor: fills.hover,
      focusColor: fills.focus,
      highlightColor: fills.pressed,
      splashColor: fills.pressed,
      cardTheme: components.card,
      dialogTheme: components.dialog,
      inputDecorationTheme: components.input,
      dividerTheme: components.divider,
      filledButtonTheme: components.filledButton,
      outlinedButtonTheme: components.outlinedButton,
      textButtonTheme: components.textButton,
      chipTheme: components.chip,
      listTileTheme: components.listTile,
      navigationRailTheme: components.navigationRail,
      navigationBarTheme: components.navigationBar,
      snackBarTheme: components.snackBar,
      bottomSheetTheme: components.bottomSheet,
      popupMenuTheme: components.popupMenu,
      menuTheme: components.menu,
      menuButtonTheme: components.menuButton,
      appBarTheme: components.appBar,
      floatingActionButtonTheme: components.floatingActionButton,
      iconButtonTheme: components.iconButton,
      segmentedButtonTheme: components.segmentedButton,
      expansionTileTheme: components.expansionTile,
      tooltipTheme: components.tooltip,
      dropdownMenuTheme: components.dropdownMenu,
      progressIndicatorTheme: components.progressIndicator,
      switchTheme: components.switchTheme,
      checkboxTheme: components.checkbox,
      datePickerTheme: components.datePicker,
      timePickerTheme: components.timePicker,
      extensions: <ThemeExtension<dynamic>>[extension],
    );
  }
}

/// A page transition that shows the new route at once.
class _NoTransitionsBuilder extends PageTransitionsBuilder {
  const _NoTransitionsBuilder();

  @override
  Duration get transitionDuration => Duration.zero;

  @override
  Duration get reverseTransitionDuration => Duration.zero;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => child;
}

/// The Cupertino page transition at zero duration: the page appears at once,
/// but the builder still installs the edge swipe back.
class _InstantCupertinoTransitionsBuilder
    extends CupertinoPageTransitionsBuilder {
  const _InstantCupertinoTransitionsBuilder();

  @override
  Duration get transitionDuration => Duration.zero;

  @override
  Duration get reverseTransitionDuration => Duration.zero;
}
