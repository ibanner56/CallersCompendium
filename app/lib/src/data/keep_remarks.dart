import 'package:flutter/widgets.dart';

import 'persisted_preference.dart';
import 'repositories_scope.dart';
import 'wording_lessons_controller.dart';

/// Persisted-settings key for "Keep words in brackets as a note" in Settings ▸
/// Dialect ▸ Learned figures (ADR-015 §5). Stored as a `bool`; unset means off
/// (the default): the caller is asked about each such line.
const String kKeepBracketedRemarksKey = 'keep_bracketed_remarks';

/// Provides the notifier of [kKeepBracketedRemarksKey], for changing the setting.
/// What reads lines has it from [WordingLessonsController.keepRemarks].
class KeepRemarksScope extends InheritedNotifier<ValueNotifier<bool>> {
  const KeepRemarksScope({
    super.key,
    required ValueNotifier<bool> notifier,
    required super.child,
  }) : super(notifier: notifier);

  /// The notifier, without a rebuild when it changes.
  static ValueNotifier<bool> notifierOf(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<KeepRemarksScope>();
    if (scope == null) {
      throw FlutterError(
        'KeepRemarksScope.notifierOf() called with a context that has no '
        'KeepRemarksScope ancestor.',
      );
    }
    return scope.notifier!;
  }
}

/// Turns the setting to [value], and stores it.
Future<void> setKeepRemarks(BuildContext context, {required bool value}) {
  final settings = RepositoriesScope.of(context).settings;
  KeepRemarksScope.notifierOf(context).value = value;
  return persistSetting(settings, kKeepBracketedRemarksKey, value);
}
