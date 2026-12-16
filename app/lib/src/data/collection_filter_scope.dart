import 'dart:async';

import 'package:flutter/widgets.dart';

/// A pending "add this tag to the Collection's filter" request (issue #414,
/// FIND-14).
///
/// [seq] is a monotonically increasing token so that tapping the *same* tag
/// twice still counts as a new request — listeners compare the seq they last
/// applied rather than the tag id, so a repeat tap re-triggers navigation and
/// re-adds the tag (e.g. after the user cleared it).
@immutable
class CollectionTagFilterRequest {
  const CollectionTagFilterRequest({required this.tagId, required this.seq});

  /// The id of the tag to filter the Collection list to.
  final String tagId;

  /// Unique, increasing token distinguishing this request from earlier ones.
  final int seq;

  @override
  bool operator ==(Object other) =>
      other is CollectionTagFilterRequest &&
      other.tagId == tagId &&
      other.seq == seq;

  @override
  int get hashCode => Object.hash(tagId, seq);
}

/// Coordinates a "tap a tag → add it to the Collection's filter" action
/// (issue #414, FIND-14) across the app without coupling the tag chips (dance
/// detail, list rows) to the Collection screen or the top-level shell.
///
/// A tag chip calls [filterByTag]. The shell first authorizes leaving pushed
/// pages; only then does the live `DanceListScreen` receive the accepted tag,
/// keeping the rest of the search. Cancelled requests are never published.
class CollectionFilterController extends ChangeNotifier {
  CollectionTagFilterRequest? _pending;
  int _seq = 0;
  Future<bool> Function()? _authorizeNavigation;
  int _guardGeneration = 0;
  bool _requestInFlight = false;

  /// The most recent accepted filter request, or `null` before the first one.
  CollectionTagFilterRequest? get pending => _pending;

  /// Installs the shell's route authorization. Changing its owner invalidates
  /// an outstanding decision, including when the shell is disposed.
  void setNavigationGuard(Future<bool> Function()? authorizeNavigation) {
    _authorizeNavigation = authorizeNavigation;
    _guardGeneration++;
  }

  /// Requests a tag, ignoring repeated taps while an exit decision is open.
  /// Without a shell (e.g. a standalone list), applies the tag directly.
  void filterByTag(String tagId) {
    if (_requestInFlight) return;
    final authorize = _authorizeNavigation;
    if (authorize != null) {
      unawaited(_filterAfterNavigation(tagId, authorize));
      return;
    }
    _publish(tagId);
  }

  Future<void> _filterAfterNavigation(
    String tagId,
    Future<bool> Function() authorize,
  ) async {
    final generation = _guardGeneration;
    _requestInFlight = true;
    try {
      if (await authorize() && generation == _guardGeneration) {
        _publish(tagId);
      }
    } finally {
      _requestInFlight = false;
    }
  }

  void _publish(String tagId) {
    _pending = CollectionTagFilterRequest(tagId: tagId, seq: ++_seq);
    notifyListeners();
  }

  @override
  void dispose() {
    _guardGeneration++;
    _authorizeNavigation = null;
    super.dispose();
  }
}

/// Exposes a [CollectionFilterController] to the widget tree.
///
/// Provided in `main.dart` **above the root [Navigator]** (in
/// `MaterialApp.builder`), so it is reachable both from the Collection screen
/// kept alive in the shell's `IndexedStack` and from a `DanceDetailScreen`
/// pushed as a route on the root navigator.
///
/// Optional by design: [maybeOf] returns `null` in focused widget tests that
/// don't mount it (and in the online-preview detail view, where filtering the
/// local collection is meaningless), so callers must null-check.
class CollectionFilterScope
    extends InheritedNotifier<CollectionFilterController> {
  const CollectionFilterScope({
    super.key,
    required CollectionFilterController controller,
    required super.child,
  }) : super(notifier: controller);

  /// The controller, or `null` when no scope is present.
  static CollectionFilterController? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<CollectionFilterScope>()
      ?.notifier;
}
