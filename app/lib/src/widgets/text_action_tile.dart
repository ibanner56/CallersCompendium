import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_spacing.dart';

/// A [ListTile] that ends in a labelled button, and optionally an icon button.
///
/// `ListTile.trailing` keeps its natural width, so a long label at large text
/// (German "Wiederherstellen") leaves the title nothing, and past the row's
/// width the tile cannot lay out at all. This measures the label and keeps the
/// button in the trailing slot while the text still gets
/// [minTextWidthPerTextScale]; otherwise the buttons go on their own line below
/// the text, at the row's trailing edge.
///
/// For a row that should look like a plain [ListTile] on a phone at normal text
/// size. `SettingsActionRow` stacks by the row's width alone, so on a phone it
/// always does.
class TextActionTile extends StatelessWidget {
  const TextActionTile({
    required this.title,
    required this.label,
    required this.onPressed,
    this.buttonKey,
    this.leading,
    this.subtitle,
    this.iconAction,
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
  static const double _buttonPadding = 24;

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

  bool _fitsInline(BuildContext context, double width) {
    var style =
        TextButtonTheme.of(context).style?.textStyle?.resolve(const {}) ??
        Theme.of(context).textTheme.labelLarge;
    if (MediaQuery.boldTextOf(context)) {
      style = style?.copyWith(fontWeight: FontWeight.bold);
    }
    final scaler = MediaQuery.textScalerOf(context);
    final painter = TextPainter(
      text: TextSpan(text: label, style: style),
      textScaler: scaler,
      textDirection: Directionality.of(context),
      maxLines: 1,
    )..layout();
    final button = math.max(_minButtonWidth, painter.width + _buttonPadding);
    painter.dispose();
    final text =
        width -
        _tilePadding -
        (leading == null ? 0 : _leadingWidth) -
        button -
        (iconAction == null ? 0 : kMinInteractiveDimension);
    return text >= minTextWidthPerTextScale * math.max(1, scaler.scale(1));
  }

  @override
  Widget build(BuildContext context) {
    final button = TextButton(
      key: buttonKey,
      onPressed: onPressed,
      child: Text(label),
    );
    final iconAction = this.iconAction;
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
