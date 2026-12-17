import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../theme/app_spacing.dart';

/// Which dance rows have their chip line opened past "+N more" (#3095).
///
/// Held in memory by the screen that lists the rows, by dance ID, so an
/// opened row stays open when the list scrolls it away and back, re-sorts or
/// filters, and no other row opens in its place. Nothing is saved: a new
/// screen starts with every row folded.
class DanceRowExpansion extends ChangeNotifier {
  final Set<String> _open = {};

  /// Whether [danceId]'s row shows all of its chips.
  bool isExpanded(String danceId) => _open.contains(danceId);

  void setExpanded(String danceId, bool expanded) {
    final changed = expanded ? _open.add(danceId) : _open.remove(danceId);
    if (changed) notifyListeners();
  }
}

/// One chip on a dance row's chip line, with what the line needs to fold it.
class DanceRowChip {
  const DanceRowChip({
    required this.label,
    required this.spoken,
    required this.hasAvatar,
    required this.chip,
  });

  /// The chip's visible label text, measured to decide whether it fits.
  final String label;

  /// What "+N more" says for this chip while it is folded away.
  final String spoken;

  /// Whether the chip draws an avatar (an icon before its label).
  final bool hasAvatar;

  final Widget chip;
}

/// The chips you act on, on one line (#3095): whatever does not fit folds
/// into "+N more", which opens the line in place; "Show less" folds it again.
///
/// Which chips fit is measured from their labels at the current text size,
/// so at the default size the folded line never takes a second line. When
/// even the first chip and "+N more" cannot share one (very large text on a
/// phone), the line wraps rather than clipping. The chips keep their order:
/// the first never folds.
///
/// Whether the line is open is kept by dance ID, so it follows the dance and
/// not the row's position: in [expansion] when the screen gives one, which
/// outlives the row; otherwise in the line's own state, so a row given
/// another dance shows that dance's state, folded until it is opened.
class DanceRowChipLine extends StatefulWidget {
  const DanceRowChipLine({
    super.key,
    required this.danceId,
    required this.danceTitle,
    required this.chips,
    this.expansion,
  });

  final String danceId;
  final String danceTitle;
  final List<DanceRowChip> chips;
  final DanceRowExpansion? expansion;

  /// Gap between chips, along the line and between lines.
  static const double spacing = AppSpacing.xs;
  static const double runSpacing = AppSpacing.xxs;

  /// The width a chip built with the theme's defaults takes besides its
  /// label's text: the chip's own padding (8 each side, the border inside it),
  /// the label padding (8 each side at the default text size, 4 from twice
  /// it), the border, and an avatar's square box, as tall as the label's
  /// line. `dance_list_tile_layout_test.dart` checks it against laid-out
  /// chips of every kind on the line, in every shipped theme and at 1x, 1.3x
  /// and 2x text.
  static double chromeWidth({
    required double scale,
    required double borderWidth,
    required double labelLineHeight,
    required bool hasAvatar,
  }) {
    final labelPadding = 8 - 4 * (scale - 1).clamp(0.0, 1.0);
    return 16 +
        2 * labelPadding +
        2 * borderWidth +
        (hasAvatar ? math.max(16, labelLineHeight) : 0);
  }

  /// The width "+N more" and "Show less" take besides their label's text:
  /// they are padded 4 each side and their labels 4 each side at any text
  /// size, as the "+N more" of the row of active criteria is, plus the
  /// border.
  static double actionChromeWidth({required double borderWidth}) =>
      4.0 * AppSpacing.xxs + 2 * borderWidth;

  @override
  State<DanceRowChipLine> createState() => _DanceRowChipLineState();
}

class _DanceRowChipLineState extends State<DanceRowChipLine> {
  DanceRowExpansion? _ownExpansion;
  final FocusNode _moreFocus = FocusNode(debugLabel: 'dance row +N more');
  final FocusNode _lessFocus = FocusNode(debugLabel: 'dance row Show less');

  DanceRowExpansion get _expansion =>
      widget.expansion ?? (_ownExpansion ??= DanceRowExpansion());

  @override
  void dispose() {
    _ownExpansion?.dispose();
    _moreFocus.dispose();
    _lessFocus.dispose();
    super.dispose();
  }

  void _setExpanded(bool expanded) {
    _expansion.setExpanded(widget.danceId, expanded);
    // The chip that was pressed is replaced by its opposite: focus follows.
    final next = expanded ? _lessFocus : _moreFocus;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && next.context != null) next.requestFocus();
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.chips.isEmpty) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: _expansion,
      builder: (context, _) => LayoutBuilder(builder: _buildLine),
    );
  }

  Widget _buildLine(BuildContext context, BoxConstraints constraints) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final chips = widget.chips;
    final style =
        ChipTheme.of(context).labelStyle ?? theme.textTheme.labelLarge;
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    final shape = ChipTheme.of(context).shape;
    final border = shape is OutlinedBorder ? shape.side.width : 1.0;
    final scale = scaler.scale(style?.fontSize ?? 14) / (style?.fontSize ?? 14);

    double chipWidth(
      String label, {
      required bool hasAvatar,
      bool action = false,
    }) {
      final painter = TextPainter(
        text: TextSpan(text: label, style: style),
        textDirection: direction,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final width =
          painter.width +
          (action
              ? DanceRowChipLine.actionChromeWidth(borderWidth: border)
              : DanceRowChipLine.chromeWidth(
                  scale: scale,
                  borderWidth: border,
                  labelLineHeight: painter.height,
                  hasAvatar: hasAvatar,
                ));
      painter.dispose();
      return width.ceilToDouble();
    }

    final expanded = _expansion.isExpanded(widget.danceId);
    final widths = [
      for (final c in chips) chipWidth(c.label, hasAvatar: c.hasAvatar),
    ];
    const gap = DanceRowChipLine.spacing;
    double need(int shown) {
      var total = 0.0;
      for (var i = 0; i < shown; i++) {
        total += widths[i];
      }
      var count = shown;
      if (shown < chips.length) {
        total += chipWidth(
          l10n.danceRowMore(chips.length - shown),
          hasAvatar: false,
          action: true,
        );
        count++;
      }
      return total + gap * math.max(0, count - 1);
    }

    final available = constraints.maxWidth;
    var shown = 1;
    for (var n = chips.length; n >= 1; n--) {
      if (need(n) <= available) {
        shown = n;
        break;
      }
    }
    final folds = shown < chips.length;

    final children = <Widget>[];
    if (!folds || !expanded) {
      for (var i = 0; i < shown; i++) {
        children.add(chips[i].chip);
      }
      if (folds) {
        final hidden = chips.sublist(shown);
        final names = [
          for (final c in hidden) c.spoken,
        ].join(l10n.commonListSeparator);
        children.add(
          _LineActionChip(
            key: ValueKey('dance-row-more-${widget.danceId}'),
            label: l10n.danceRowMore(hidden.length),
            semanticsLabel: l10n.danceRowMoreSemantics(
              hidden.length,
              widget.danceTitle,
              names,
            ),
            tooltip: names,
            focusNode: _moreFocus,
            onPressed: () => _setExpanded(true),
          ),
        );
      }
    } else {
      for (final c in chips) {
        children.add(c.chip);
      }
      children.add(
        _LineActionChip(
          key: ValueKey('dance-row-less-${widget.danceId}'),
          label: l10n.danceRowShowLess,
          semanticsLabel: l10n.danceRowShowLessSemantics(widget.danceTitle),
          focusNode: _lessFocus,
          onPressed: () => _setExpanded(false),
        ),
      );
    }
    return Wrap(
      key: ValueKey('dance-row-chips-${widget.danceId}'),
      spacing: gap,
      runSpacing: DanceRowChipLine.runSpacing,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: children,
    );
  }
}

/// "+N more" and "Show less": open or fold the line, nothing else.
class _LineActionChip extends StatelessWidget {
  const _LineActionChip({
    super.key,
    required this.label,
    required this.semanticsLabel,
    required this.focusNode,
    required this.onPressed,
    this.tooltip,
  });

  final String label;
  final String semanticsLabel;
  final String? tooltip;
  final FocusNode focusNode;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    // One node: the label, button role and tap action are read together.
    // Keyboard focus and activation come from the chip.
    Widget chip = ActionChip(
      focusNode: focusNode,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxs),
      labelPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxs),
      materialTapTargetSize: MaterialTapTargetSize.padded,
      label: Text(label, maxLines: 1),
      onPressed: onPressed,
    );
    if (tooltip case final message?) {
      chip = Tooltip(message: message, excludeFromSemantics: true, child: chip);
    }
    return Semantics(
      button: true,
      label: semanticsLabel,
      onTap: onPressed,
      excludeSemantics: true,
      child: chip,
    );
  }
}
