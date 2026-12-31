import 'package:flutter/widgets.dart';

import 'wording_lessons_controller.dart';

/// Gives the widget tree the [WordingLessonsController]: the lines the caller
/// has explained (ADR-015).
class WordingLessonsScope extends InheritedNotifier<WordingLessonsController> {
  const WordingLessonsScope({
    super.key,
    required WordingLessonsController controller,
    required super.child,
  }) : super(notifier: controller);

  /// The controller for a widget that shows what the lessons say, which is
  /// rebuilt at their changes; null outside a scoped tree.
  static WordingLessonsController? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<WordingLessonsScope>()
      ?.notifier;

  /// The controller for reading and changing lessons, without rebuilding at
  /// their changes, or null outside a scoped tree, where no line is explained.
  static WordingLessonsController? maybeReadOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<WordingLessonsScope>()?.notifier;
}
