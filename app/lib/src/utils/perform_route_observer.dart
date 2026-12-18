import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../widgets/command_palette.dart' show performRouteName;

/// Keeps the navigator's live route stack, so "is a Perform route anywhere in
/// it" does not depend on which route is on top (Perform opens unnamed dialogs
/// and sheets over itself).
///
/// [performing] says so now; [performingChanges] notifies whenever that
/// answer changes, for something that waits until Perform has closed (the
/// startup calendar message, pre-release audit finding E1-09).
class PerformRouteObserver extends NavigatorObserver {
  final List<Route<dynamic>> _routes = [];
  final ValueNotifier<bool> _performing = ValueNotifier(false);

  bool get performing => _performing.value;

  /// Whether a Perform route is in the stack of the app's root navigator, as
  /// the [PerformRouteObserver] registered on it sees it; false when it has
  /// none. For an action below the root that must keep quiet during Perform
  /// as the root's own actions do (`PageSearchScope`).
  static bool performingOf(BuildContext context) {
    final navigator = Navigator.maybeOf(context, rootNavigator: true);
    if (navigator == null) return false;
    return navigator.widget.observers.whereType<PerformRouteObserver>().any(
      (observer) => observer.performing,
    );
  }

  /// Whether a Perform route is in the stack, notifying when that changes.
  ValueListenable<bool> get performingChanges => _performing;

  void _changed() => _performing.value = _routes.any(
    (route) => route.settings.name == performRouteName,
  );

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _routes.add(route);
    _changed();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _routes.remove(route);
    _changed();
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _routes.remove(route);
    _changed();
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    final index = oldRoute == null ? -1 : _routes.indexOf(oldRoute);
    if (index >= 0) {
      if (newRoute == null) {
        _routes.removeAt(index);
      } else {
        _routes[index] = newRoute;
      }
    } else if (newRoute != null) {
      _routes.add(newRoute);
    }
    _changed();
  }
}
