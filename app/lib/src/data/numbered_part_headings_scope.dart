import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/widgets.dart';

/// Persisted-settings key for the "Show numbered headings one way" display
/// toggle. Stored as a `bool`; unset means off (the default).
const String kNumberedPartHeadingsKey = 'numbered_part_headings';

/// Exposes the "Show numbered headings one way" display setting as a live
/// [ValueNotifier] to the widget tree (ADR-014 §3.2).
///
/// When `true`, a heading such as `Second Figure` or `II` reads `Part 2`
/// wherever a dance is shown to be read: its page, Perform and print. Off (the
/// default), every heading has the author's words. The words stored never
/// change, so what shows or passes on the words themselves takes no notice of
/// this: the editor, a comparison of two versions, and a text or spreadsheet
/// export, which can be read back.
class NumberedPartHeadingsScope extends InheritedNotifier<ValueNotifier<bool>> {
  const NumberedPartHeadingsScope({
    super.key,
    required ValueNotifier<bool> notifier,
    required super.child,
  }) : super(notifier: notifier);

  /// Whether numbered headings read `Part 2`. Registers a rebuild dependency.
  /// `false` with no [NumberedPartHeadingsScope] above, the product default.
  static bool of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<NumberedPartHeadingsScope>()
          ?.notifier
          ?.value ??
      false;

  /// The notifier, to change the setting. Doesn't register a rebuild
  /// dependency.
  static ValueNotifier<bool> notifierOf(BuildContext context) {
    final scope = context
        .getInheritedWidgetOfExactType<NumberedPartHeadingsScope>();
    if (scope == null) {
      throw FlutterError(
        'NumberedPartHeadingsScope.notifierOf() called with a context that has '
        'no NumberedPartHeadingsScope ancestor.',
      );
    }
    return scope.notifier!;
  }

  /// [figures] as this setting has them shown.
  static List<Figure> figuresFor(BuildContext context, List<Figure> figures) =>
      of(context) ? withNumberedPartHeadings(figures) : figures;
}
