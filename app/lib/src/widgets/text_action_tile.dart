import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_spacing.dart';

/// A [ListTile] that ends in a labelled button, and optionally an icon button.
///
/// `ListTile.trailing` keeps its natural width, so a long label at large text
/// (German "Wiederherstellen") leaves the title nothing. This measures the
/// label and keeps the button in the trailing slot while the text still gets
/// [minTextWidthPerTextScale]; otherwise the buttons go on their own line below
/// the text, at the row's trailing edge.
///
/// `SettingsActionRow` does not measure: it stacks below a fixed row width for
/// the text size, which a phone held upright never reaches.
class TextActionTile extends StatefulWidget {
  const TextActionTile({
    required this.title,
    required this.label,
    required this.onPressed,
    this.buttonKey,
    this.leading,
    this.subtitle,
    this.iconAction,
    this.filled = false,
    super.key,
  });

  /// The least width the text keeps beside the buttons, per unit of text scale:
  /// room for one long word of a title.
  static const double minTextWidthPerTextScale = 96;

  /// `ListTile`'s own padding (16 before, 24 after), the gap before trailing
  /// (16), and a leading icon with its gap (24 + 16).
  static const double _tilePadding = 56;
  static const double _leadingWidth = 40;

  static const double _minButtonWidth = 64;
  static const double _textButtonPadding = 24;
  static const double _filledButtonPadding = 48;

  final Widget title;
  final Widget? subtitle;

  /// An icon at the default size.
  final Widget? leading;

  /// The button's text.
  final String label;
  final VoidCallback? onPressed;
  final Key? buttonKey;

  /// An [IconButton] after the labelled one.
  final Widget? iconAction;

  /// Whether the button is a [FilledButton], for a row whose action is the one
  /// to take, rather than a [TextButton].
  final bool filled;

  @override
  State<TextActionTile> createState() => _TextActionTileState();
}

class _TextActionTileState extends State<TextActionTile> {
  // Global, so the buttons keep their state, and the keyboard focus, when a
  // rotation or a new text size moves them between the two layouts.
  final _buttonSlot = GlobalKey();
  final _iconSlot = GlobalKey();

  bool _fitsInline(BuildContext context, double width) {
    final themed = widget.filled
        ? FilledButtonTheme.of(context).style
        : TextButtonTheme.of(context).style;
    var style =
        themed?.textStyle?.resolve(const {}) ??
        Theme.of(context).textTheme.labelLarge;
    if (MediaQuery.boldTextOf(context)) {
      style = style?.copyWith(fontWeight: FontWeight.bold);
    }
    final scaler = MediaQuery.textScalerOf(context);
    final painter = TextPainter(
      text: TextSpan(text: widget.label, style: style),
      textScaler: scaler,
      textDirection: Directionality.of(context),
      maxLines: 1,
    )..layout();
    final button = math.max(
      TextActionTile._minButtonWidth,
      painter.width +
          (widget.filled
              ? TextActionTile._filledButtonPadding
              : TextActionTile._textButtonPadding),
    );
    painter.dispose();
    final text =
        width -
        TextActionTile._tilePadding -
        (widget.leading == null ? 0 : TextActionTile._leadingWidth) -
        button -
        (widget.iconAction == null ? 0 : kMinInteractiveDimension);
    return text >=
        TextActionTile.minTextWidthPerTextScale * math.max(1, scaler.scale(1));
  }

  @override
  Widget build(BuildContext context) {
    final TextActionTile(:leading, :title, :subtitle) = widget;
    final label = Text(widget.label);
    final button = KeyedSubtree(
      key: _buttonSlot,
      child: widget.filled
          ? FilledButton(
              key: widget.buttonKey,
              onPressed: widget.onPressed,
              child: label,
            )
          : TextButton(
              key: widget.buttonKey,
              onPressed: widget.onPressed,
              child: label,
            ),
    );
    final iconAction = widget.iconAction == null
        ? null
        : KeyedSubtree(key: _iconSlot, child: widget.iconAction!);
    return LayoutBuilder(
      builder: (context, constraints) {
        if (_fitsInline(context, constraints.maxWidth)) {
          return ListTile(
            leading: leading,
            title: title,
            subtitle: subtitle,
            trailing: iconAction == null
                ? button
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [button, iconAction],
                  ),
          );
        }
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ListTile(leading: leading, title: title, subtitle: subtitle),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                0,
                AppSpacing.md,
                AppSpacing.xs,
              ),
              // A Wrap, so a label as wide as the row pushes the icon to the
              // next line instead of overflowing.
              child: Wrap(
                alignment: WrapAlignment.end,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [button, ?iconAction],
              ),
            ),
          ],
        );
      },
    );
  }
}
