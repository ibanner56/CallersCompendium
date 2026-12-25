import 'package:material_ui/material_ui.dart';

import '../theme/state_fills.dart';

/// The app's [SnackBarAction]: Material's, except that its hover, focus and
/// pressed fills keep its label readable (#3104).
///
/// Material's own paints a tint of the label behind the label, with no theme
/// or parameter to change it, which took the label under 4.5:1 in every
/// bundled theme. This is a [SnackBarAction] so that [SnackBar] lays it out,
/// measures it and keeps the snackbar open for it as usual;
/// `state_fills_scan_test.dart` keeps Material's out of the app.
class AppSnackBarAction extends SnackBarAction {
  const AppSnackBarAction({
    super.key,
    required super.label,
    required super.onPressed,
  });

  @override
  State<SnackBarAction> createState() => _AppSnackBarActionState();
}

class _AppSnackBarActionState extends State<SnackBarAction> {
  bool _pressed = false;

  void _press() {
    if (_pressed) return;
    setState(() => _pressed = true);
    widget.onPressed();
    ScaffoldMessenger.of(
      context,
    ).hideCurrentSnackBar(reason: SnackBarClosedReason.action);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return TextButton(
      style: snackBarButtonStyle(scheme).copyWith(
        // Not dimmed once pressed: it is on its way out with the snackbar.
        foregroundColor: WidgetStatePropertyAll(scheme.inversePrimary),
      ),
      onPressed: _pressed ? null : _press,
      child: Text(widget.label),
    );
  }
}
