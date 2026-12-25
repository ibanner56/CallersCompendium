import 'package:flutter/gestures.dart' show GestureBinding, PointerDownEvent;
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart' show HardwareKeyboard, KeyDownEvent;
import 'package:material_ui/material_ui.dart';

import '../theme/app_breakpoints.dart';
import '../theme/app_spacing.dart';
import '../theme/state_fills.dart';

/// A screen's labelled floating button ("New dance", "Edit"), which folds to
/// its icon alone in a short window ([AppBreakpoints.isShort]): a phone in
/// landscape, where the extended button would cover the rows' trailing
/// buttons with only a few rows on screen. It also folds wherever the
/// extended button would be wider than the space it floats in less a
/// [kFloatingActionButtonMargin] on each side and the horizontal safe-area
/// insets (#3153): at large text, or with a long translation, in a narrow
/// window or pane, which it would otherwise run off.
///
/// Folded, the label moves into the tooltip, so the button keeps its name for
/// a screen reader and on long press; extended, the visible label is the name
/// and no tooltip repeats it. [semanticLabel], when given, is the name a
/// screen reader speaks instead of [label] (and the folded tooltip): for a
/// short visible label that needs a fuller spoken one. It should contain
/// [label], so speech input can still find the button by what it shows.
///
/// A row that takes keyboard focus under the button is scrolled clear of it
/// ([FabFocusClearance], #3122), so the button never hides what has focus.
Widget adaptiveExtendedFab(
  BuildContext context, {
  required Key key,
  required Object heroTag,
  required VoidCallback? onPressed,
  required Widget icon,
  required String label,
  String? semanticLabel,
}) {
  final short = AppBreakpoints.isShort(context);
  // Read above the Scaffold: it strips the padding from its floating
  // button's slot, but still places the button clear of the insets. The
  // view padding's sides are the padding's, and a keyboard opening (which
  // changes only the padding's bottom) does not rebuild the screen for it.
  final insets = MediaQuery.viewPaddingOf(context);
  // Scaffold compares its floating button's key to animate one button into
  // another, so the wrapper carries one derived from the button's own, which
  // stays on the button for the finders that read it.
  return FabFocusClearance(
    key: ValueKey<(Type, Key)>((FabFocusClearance, key)),
    // Scaffold lays its floating button out loosely within its own size, so
    // the builder sees the width the button floats in: a pane's, in a split.
    child: LayoutBuilder(
      builder: (context, constraints) {
        final folded =
            short ||
            !_extendedFits(
              context,
              label,
              constraints.maxWidth - insets.left - insets.right,
            );
        final theme = Theme.of(context);
        // Material takes the pressed highlight from the theme's, which is
        // made for rows.
        return Theme(
          data: theme.copyWith(
            highlightColor: StateFills.onFab(theme.colorScheme).pressed,
          ),
          child: FloatingActionButton.extended(
            key: key,
            heroTag: heroTag,
            onPressed: onPressed,
            isExtended: !folded,
            tooltip: folded ? (semanticLabel ?? label) : null,
            icon: icon,
            label: Text(label, semanticsLabel: semanticLabel),
          ),
        );
      },
    ),
  );
}

/// Material 3's horizontal padding for an extended floating button with an
/// icon, 16 at the start and 20 at the end
/// (`FloatingActionButton.extendedPadding`). Material's own layout, which the
/// fold must measure, not a spacing of the app's, so not an [AppSpacing] token.
const double _m3ExtendedPaddingWithIcon = 16 + 20;

/// Whether the extended button, an icon and [label] in the current text
/// scale, locale and weight (Bold Text included), fits [available] (the width
/// it floats in, less the horizontal safe-area insets) less a
/// [kFloatingActionButtonMargin] on each side.
///
/// Measured as [FloatingActionButton.extended] lays itself out: its padding,
/// icon, the gap and the label on one line, from the theme's values and
/// Material 3's defaults where the theme sets none.
bool _extendedFits(BuildContext context, String label, double available) {
  if (!available.isFinite) return true;
  final theme = Theme.of(context);
  final fabTheme = theme.floatingActionButtonTheme;
  final direction = Directionality.of(context);
  final padding =
      fabTheme.extendedPadding?.resolve(direction).horizontal ??
      _m3ExtendedPaddingWithIcon;
  final iconSize = fabTheme.iconSize ?? 24;
  final spacing = fabTheme.extendedIconLabelSpacing ?? 8;
  var style = fabTheme.extendedTextStyle ?? theme.textTheme.labelLarge;
  // As Text draws it.
  if (MediaQuery.boldTextOf(context)) {
    style = (style ?? const TextStyle()).merge(
      const TextStyle(fontWeight: FontWeight.bold),
    );
  }
  final painter = TextPainter(
    text: TextSpan(text: label, style: style),
    textDirection: direction,
    textScaler: MediaQuery.textScalerOf(context),
    locale: Localizations.maybeLocaleOf(context),
    maxLines: 1,
  )..layout();
  final width = padding + iconSize + spacing + painter.width;
  painter.dispose();
  return width <= available - 2 * kFloatingActionButtonMargin;
}

/// Keeps what has keyboard focus out from under the floating button [child]
/// (audit F19, #3122; the maintainer kept the floating button, `ux.md`).
///
/// When focus moves while the app is in keyboard highlight mode (a Tab, an
/// arrow key, a shortcut) to something on this button's page whose rect
/// overlaps the button, the nearest vertical scroll view around it is scrolled
/// until it sits [AppSpacing.xs] above the button. Focus from touch does not
/// move the list. Where the list cannot scroll that far (its last rows, which
/// [AppSpacing.fabClearance] usually clears), it scrolls as far as it can,
/// which the maintainer accepted. Focus on another page (a dialog over this
/// one) or on the button itself is left alone, and so is everything while the
/// button is hidden (a tab the shell keeps alive but does not show).
///
/// "From the keyboard" is the highlight mode plus the latest input: a mouse
/// leaves a desktop in keyboard highlight mode, so focus that follows a press
/// of any pointer (a click into a field under the button) moves nothing.
class FabFocusClearance extends StatefulWidget {
  const FabFocusClearance({super.key, required this.child});

  final Widget child;

  @override
  State<FabFocusClearance> createState() => _FabFocusClearanceState();
}

class _FabFocusClearanceState extends State<FabFocusClearance> {
  /// Whether the latest input, app-wide, was a key rather than a pointer
  /// press. True until either arrives, so focus moved by code at start-up
  /// in keyboard highlight mode still counts as the keyboard's.
  static bool _lastInputWasKey = true;
  static bool _tracking = false;

  static void _track() {
    if (_tracking) return;
    _tracking = true;
    HardwareKeyboard.instance.addHandler((event) {
      if (event is KeyDownEvent) _lastInputWasKey = true;
      return false;
    });
    GestureBinding.instance.pointerRouter.addGlobalRoute((event) {
      if (event is PointerDownEvent) _lastInputWasKey = false;
    });
  }

  /// Whether this button is on show: an IndexedStack reports its hidden
  /// children through [Visibility.of]. Read in [build], where depending on it
  /// is allowed.
  bool _visible = true;

  @override
  void initState() {
    super.initState();
    _track();
    FocusManager.instance.addListener(_onFocusChange);
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_onFocusChange);
    super.dispose();
  }

  void _onFocusChange() {
    if (FocusManager.instance.highlightMode != FocusHighlightMode.traditional ||
        !_lastInputWasKey ||
        !_visible) {
      return;
    }
    final node = FocusManager.instance.primaryFocus;
    if (node == null) return;
    // After the frame: a traversal's own scroll into view lands first, and
    // the rects are read once laid out.
    SchedulerBinding.instance.addPostFrameCallback((_) => _clear(node));
    SchedulerBinding.instance.scheduleFrame();
  }

  void _clear(FocusNode node) {
    if (!mounted || !_visible || node != FocusManager.instance.primaryFocus) {
      return;
    }
    final focused = node.context;
    if (focused == null || !focused.mounted) return;
    // The button itself, or something inside it.
    if (focused.findAncestorStateOfType<_FabFocusClearanceState>() == this) {
      return;
    }
    final route = ModalRoute.of(context);
    if (route == null || ModalRoute.of(focused) != route) return;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize || !box.attached) return;
    // The button and the gap kept around it: a focus rect is the control's
    // own, which can be smaller than its touch target.
    final button = (box.localToGlobal(Offset.zero) & box.size).inflate(
      AppSpacing.xs,
    );
    final rect = node.rect;
    if (!rect.overlaps(button)) return;
    final scrollable = Scrollable.maybeOf(focused, axis: Axis.vertical);
    if (scrollable == null || scrollable.axisDirection != AxisDirection.down) {
      return;
    }
    final position = scrollable.position;
    if (!position.hasContentDimensions) return;
    final by = rect.bottom - button.top;
    final target = (position.pixels + by).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if (target != position.pixels) position.jumpTo(target);
  }

  @override
  Widget build(BuildContext context) {
    _visible = Visibility.of(context);
    return widget.child;
  }
}
