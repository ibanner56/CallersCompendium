import 'package:material_ui/material_ui.dart';

import '../theme/app_spacing.dart';

/// A snackbar's content: a message, then a button that goes to the page it is
/// about (#3128).
///
/// Used in place of [SnackBarAction], whose label never wraps and so runs off
/// a phone at large text. The button drops under the message here and wraps.
/// Without an action the snackbar also closes by itself, and `AppScaffoldMessenger`
/// folds a repeat of it: unlike an Undo, the link does the same thing each time.
class NoticeWithLink extends StatefulWidget {
  const NoticeWithLink({
    super.key,
    required this.message,
    required this.linkLabel,
    required this.onPressed,
  });

  final String message;
  final String linkLabel;

  /// Runs once, after the snackbar has been told to close.
  final VoidCallback onPressed;

  @override
  State<NoticeWithLink> createState() => _NoticeWithLinkState();
}

class _NoticeWithLinkState extends State<NoticeWithLink> {
  bool _pressed = false;

  void _press() {
    if (_pressed) return;
    _pressed = true;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    widget.onPressed();
  }

  @override
  Widget build(BuildContext context) => Wrap(
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: AppSpacing.sm,
    children: [
      Text(widget.message),
      TextButton(
        style: TextButton.styleFrom(
          foregroundColor: Theme.of(context).colorScheme.inversePrimary,
        ),
        onPressed: _press,
        child: Text(widget.linkLabel),
      ),
    ],
  );
}
