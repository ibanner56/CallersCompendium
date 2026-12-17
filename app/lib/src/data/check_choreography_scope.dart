import 'package:flutter/widgets.dart';

export 'settings_keys.dart' show kCheckChoreographyKey;

/// Exposes the Experimental "Check choreography" switch (#1031, ADR-008 §5.6)
/// as a live [ValueNotifier] to the widget tree.
///
/// When `true`, a contra dance's details card and the dance editor show what
/// Rubric finds when it dances the figures (`ChoreographyCheckStrip` and
/// `ChoreographyCheckChip`). When `false` (the default) nothing is checked or
/// shown.
///
/// Use [CheckChoreographyScope.notifierOf] to change the setting.
class CheckChoreographyScope extends InheritedNotifier<ValueNotifier<bool>> {
  const CheckChoreographyScope({
    super.key,
    required ValueNotifier<bool> notifier,
    required super.child,
  }) : super(notifier: notifier);

  /// Whether the switch is on. Registers a rebuild dependency. Returns
  /// `false`, the default, when there is no [CheckChoreographyScope] ancestor.
  static bool of(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<CheckChoreographyScope>();
    return scope?.notifier?.value ?? false;
  }

  /// Returns the underlying notifier so callers can change the setting. Does
  /// *not* register a rebuild dependency.
  static ValueNotifier<bool> notifierOf(BuildContext context) {
    final scope = context
        .getInheritedWidgetOfExactType<CheckChoreographyScope>();
    if (scope == null) {
      throw FlutterError(
        'CheckChoreographyScope.notifierOf() called with a context that has no '
        'CheckChoreographyScope ancestor.',
      );
    }
    return scope.notifier!;
  }
}
