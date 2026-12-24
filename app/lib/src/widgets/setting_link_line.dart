import 'package:material_ui/material_ui.dart';

import '../theme/app_spacing.dart';

/// A short line saying how far a control reaches, then a text button that
/// opens the setting behind it (#3128). The button drops under the text when
/// the two don't fit side by side.
class SettingLinkLine extends StatelessWidget {
  const SettingLinkLine({
    super.key,
    required this.text,
    required this.linkLabel,
    required this.linkKey,
    required this.onPressed,
  });

  final String text;
  final String linkLabel;
  final Key linkKey;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: AppSpacing.sm,
        children: [
          Text(
            text,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          TextButton(
            key: linkKey,
            onPressed: onPressed,
            child: Text(linkLabel),
          ),
        ],
      ),
    );
  }
}

/// A heading inside a popup menu. Unlike a disabled menu item, which some
/// screen readers skip, it is plain text marked as a header, and the keyboard
/// passes over it.
class PopupMenuHeading extends PopupMenuEntry<Never> {
  const PopupMenuHeading({super.key, required this.text});

  final String text;

  /// An estimate: the menu uses it only to line up a chosen initial value.
  @override
  double get height => kMinInteractiveDimension;

  @override
  bool represents(void value) => false;

  @override
  State<PopupMenuHeading> createState() => _PopupMenuHeadingState();
}

class _PopupMenuHeadingState extends State<PopupMenuHeading> {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      child: Semantics(
        header: true,
        child: Text(
          widget.text,
          style: theme.textTheme.titleSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}
