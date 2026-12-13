import 'package:flutter/widgets.dart';

/// Persisted-settings key for the "Dance details beside the figures"
/// Appearance toggle (#2231). Stored as a `bool`; unset means off, the default.
const String kDanceSidePanelKey = 'dance_details_side_panel';

/// Exposes the "Dance details beside the figures" Appearance setting (#2231)
/// as a live [ValueNotifier] to the widget tree.
///
/// When `true`, a dance's page and its editor, given room
/// ([AppBreakpoints.sidePanel]), show the figures in one pane and the rest of
/// the dance beside them: dance detail its calling notes, walkthrough, tunes,
/// Barnes books, links, sources, custom fields and calling history; the editor
/// its Title above the figures, and the setup panel, Notes and More details
/// beside them. When `false` (the default), or without the room, each is one
/// column, as before. Descendants that call [DanceSidePanelScope.of] rebuild
/// when the setting changes.
class DanceSidePanelScope extends InheritedNotifier<ValueNotifier<bool>> {
  const DanceSidePanelScope({
    super.key,
    required ValueNotifier<bool> notifier,
    required super.child,
  }) : super(notifier: notifier);

  /// Whether a dance's details sit beside its figures where there is room.
  /// Registers a rebuild dependency. `false` (the off-by-default behaviour)
  /// without a [DanceSidePanelScope] ancestor.
  static bool of(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<DanceSidePanelScope>();
    return scope?.notifier?.value ?? false;
  }

  /// The underlying notifier, to change the setting. Registers no dependency.
  static ValueNotifier<bool> notifierOf(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<DanceSidePanelScope>();
    if (scope == null) {
      throw FlutterError(
        'DanceSidePanelScope.notifierOf() called with a context that has '
        'no DanceSidePanelScope ancestor.',
      );
    }
    return scope.notifier!;
  }
}
