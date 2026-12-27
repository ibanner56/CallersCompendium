import 'package:flutter/widgets.dart';

/// Persisted-settings key for what the program builder does when a dance is
/// added that the program already holds. Stores a [RepeatedDanceHandling]'s
/// `.name`; unset, or anything else, means [RepeatedDanceHandling.add].
///
/// A new installation stores [RepeatedDanceHandling.ask] on its first launch
/// (`SeedService`'s `onNewInstall`), so a library that predates the setting keeps adding without
/// a question. The maintainer chose the three behaviours and "ask first" for
/// new installs (2026-12-27).
const String kRepeatedDanceHandlingKey = 'repeated_dance_handling';

/// What the program builder does with a dance the program already holds. The
/// Collection's add-to-program sheet asks whatever this says (N3-4,
/// `docs/design/add-to-program-sheet.md` §4.3).
enum RepeatedDanceHandling {
  /// Asks before adding it again.
  ask,

  /// Adds it, and marks every slot that holds a repeated dance in the
  /// builder's list.
  mark,

  /// Adds it. The picker's own marker and count are the only sign.
  add;

  /// The handling stored as [stored], which is untrusted.
  static RepeatedDanceHandling fromStored(Object? stored) {
    for (final value in values) {
      if (value.name == stored) return value;
    }
    return add;
  }
}

/// Exposes the "Repeated dances" setting as a live [ValueNotifier] to the
/// widget tree.
class RepeatedDanceScope
    extends InheritedNotifier<ValueNotifier<RepeatedDanceHandling>> {
  const RepeatedDanceScope({
    super.key,
    required ValueNotifier<RepeatedDanceHandling> notifier,
    required super.child,
  }) : super(notifier: notifier);

  /// The setting's value. Registers a rebuild dependency.
  /// [RepeatedDanceHandling.add], the unset value, with no scope above.
  static RepeatedDanceHandling of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<RepeatedDanceScope>()
          ?.notifier
          ?.value ??
      RepeatedDanceHandling.add;

  /// The notifier, to change the setting. Doesn't register a rebuild
  /// dependency.
  static ValueNotifier<RepeatedDanceHandling> notifierOf(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<RepeatedDanceScope>();
    if (scope == null) {
      throw FlutterError(
        'RepeatedDanceScope.notifierOf() called with a context that has no '
        'RepeatedDanceScope ancestor.',
      );
    }
    return scope.notifier!;
  }
}
