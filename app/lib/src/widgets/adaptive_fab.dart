import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_breakpoints.dart';
import '../theme/app_spacing.dart';

/// A screen's labelled floating button ("New dance", "Edit"), which folds to
/// its icon alone in a short window ([AppBreakpoints.isShort]): a phone in
/// landscape, where the extended button would cover the rows' trailing
/// buttons with only a few rows on screen.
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
  return FabFocusClearance(
    child: FloatingActionButton.extended(
      key: key,
      heroTag: heroTag,
      onPressed: onPressed,
      isExtended: !short,
      tooltip: short ? (semanticLabel ?? label) : null,
      icon: icon,
      label: Text(label, semanticsLabel: semanticLabel),
    ),
  );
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
/// one) or on the button itself is left alone.
class FabFocusClearance extends StatefulWidget {
  const FabFocusClearance({super.key, required this.child});

  final Widget child;

  @override
  State<FabFocusClearance> createState() => _FabFocusClearanceState();
}

class _FabFocusClearanceState extends State<FabFocusClearance> {
  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_onFocusChange);
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_onFocusChange);
    super.dispose();
  }

  void _onFocusChange() {
    if (FocusManager.instance.highlightMode != FocusHighlightMode.traditional) {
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
    if (!mounted || node != FocusManager.instance.primaryFocus) return;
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
    if (scrollable == null ||
        scrollable.axisDirection != AxisDirection.down) {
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
  Widget build(BuildContext context) => widget.child;
}
