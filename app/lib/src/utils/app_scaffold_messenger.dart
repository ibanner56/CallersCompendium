import 'package:material_ui/material_ui.dart';

import '../widgets/notice_with_link.dart';
import 'undo_snack_bar.dart';

/// The app's [ScaffoldMessenger]: the stock one, except that a plain notice
/// is not queued again right behind an identical one.
///
/// A burst of identical notices, such as "Sync decision applied." after
/// several decisions in a row, would otherwise play one after another, each
/// for its full time, saying nothing new. Instead the first stays and the
/// repeats are dropped: [showSnackBar] hands back the controller of the one
/// already there.
///
/// Only a repeat of the *newest* notice still showing or waiting folds. One
/// with a different notice queued after it is shown again, so the notices
/// still read in the order things happened, and the last one read is the
/// latest.
///
/// Only a *plain* notice folds: no action, and [SnackBar.content] a [Text]
/// whose [Text.data] matches exactly, or a [NoticeWithLink] with the same
/// message and link, which goes to the same page each time. Two snackbars count as the same when
/// they would read the same, whatever their keys. A snackbar with an action
/// never folds, because pressing its action acts on one particular thing: an
/// Undo prompt must instead say in its message which record it would bring
/// back (for a deletion, `commonDeletedSnack` quotes the name).
///
/// A notice that is leaving (hidden, removed, timed out, swiped away or
/// cleared) no longer absorbs a new one, so the same message shown again
/// after the first has gone is shown again. A repeat while the first is still
/// on screen does not restart its time: the scaffold's timer is private.
///
/// It also tells the Undo prompts ([showUndoSnackBar]) what the stock one
/// does without saying: snackbars it drops from its queue when it is cleared
/// ([undoPromptsQueueCleared]), the snackbar at the front of its queue and
/// those waiting behind it, each time a snackbar joins the queue or another
/// reaches its front, so that an Undo prompt at the front may give way
/// ([undoPromptsQueueChanged]), why the snackbar showing was first closed,
/// which a second close as it goes out would replace
/// ([undoPromptsSnackBarLeaves]), and its going away, with
/// the messenger above it, where an Undo prompt that is the only way back is
/// offered again ([undoPromptsMessengerGone]).
///
/// Every `ScaffoldMessenger` in `lib/` is one of these
/// (`test/utils/app_scaffold_messenger_test.dart` checks), so the rule holds for
/// every call site without each having to remember it.
class AppScaffoldMessenger extends ScaffoldMessenger {
  const AppScaffoldMessenger({super.key, required super.child});

  @override
  ScaffoldMessengerState createState() => AppScaffoldMessengerState();
}

/// The state behind [AppScaffoldMessenger]. It mirrors the order of the
/// messenger's own snackbar queue, which is private, by watching every call
/// that adds to or takes from it.
class AppScaffoldMessengerState extends ScaffoldMessengerState {
  /// One entry per snackbar shown and not yet closed, oldest (the one on
  /// screen) first, as in the messenger's queue.
  final List<_Shown> _shown = [];

  @override
  ScaffoldFeatureController<SnackBar, SnackBarClosedReason> showSnackBar(
    SnackBar snackBar, {
    AnimationStyle? snackBarAnimationStyle,
  }) {
    final text = _plainText(snackBar);
    final newest = _shown.lastOrNull;
    if (text != null &&
        newest != null &&
        !newest.leaving &&
        newest.text == text) {
      return newest.controller;
    }
    final controller = super.showSnackBar(
      snackBar,
      snackBarAnimationStyle: snackBarAnimationStyle,
    );
    final shown = _Shown(text, snackBar, controller);
    _shown.add(shown);
    controller.closed.whenComplete(() {
      // Closed at the front once it has gone out: the next one is at the
      // front now, and has started coming in. (One taken out at once has
      // left already: [_currentGone].)
      final front = identical(_shown.firstOrNull, shown);
      _shown.remove(shown);
      if (front) _queueChanged();
    });
    _queueChanged();
    return controller;
  }

  @override
  void hideCurrentSnackBar({
    SnackBarClosedReason reason = SnackBarClosedReason.hide,
  }) {
    // With assistive technology on, the messenger takes the snackbar out at
    // once rather than animating it out, as [removeCurrentSnackBar] does.
    final now = MediaQuery.maybeAccessibleNavigationOf(context) ?? false;
    now ? _currentGone() : _currentLeaves(reason);
    super.hideCurrentSnackBar(reason: reason);
    _queueChanged();
  }

  @override
  void removeCurrentSnackBar({
    SnackBarClosedReason reason = SnackBarClosedReason.remove,
  }) {
    _currentGone();
    super.removeCurrentSnackBar(reason: reason);
    _queueChanged();
  }

  /// The nearest messenger above this one, if any: where an Undo prompt of
  /// this one is offered again if this one is taken away (a split view's
  /// pane messenger when the window narrows to one pane).
  ScaffoldMessengerState? _outer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // From this state's own context, the scope found is the one above it.
    _outer = ScaffoldMessenger.maybeOf(context);
  }

  @override
  void dispose() {
    undoPromptsMessengerGone(this, outer: _outer);
    super.dispose();
  }

  @override
  void clearSnackBars() {
    // The messenger drops the queued ones without ever closing them, so
    // their entries would otherwise stay, and absorb their message for good;
    // and an Undo prompt among them would take its Undo with it unseen.
    if (_shown.length > 1) _shown.removeRange(1, _shown.length);
    undoPromptsQueueCleared(this);
    // Hides the current one, through [hideCurrentSnackBar].
    super.clearSnackBars();
  }

  /// The current snackbar is animating out, closed for [reason]: still at
  /// the head of the messenger's queue, so still first here, but no longer
  /// absorbing. The first close is the one an Undo prompt goes by
  /// ([undoPromptsSnackBarLeaves]): a later hide or remove while it goes
  /// changes the reason the messenger reports.
  void _currentLeaves(SnackBarClosedReason reason) {
    final current = _shown.firstOrNull;
    if (current == null || current.leaving) return;
    current.leaving = true;
    undoPromptsSnackBarLeaves(this, current.controller, reason);
  }

  /// The current snackbar leaves the messenger's queue at once. Its entry
  /// goes now, not when its `closed` future settles a microtask later, so a
  /// second hide or remove in the same turn finds the next one first, as the
  /// messenger does.
  void _currentGone() {
    if (_shown.isNotEmpty) _shown.removeAt(0);
  }

  /// A snackbar has joined the queue, or another has reached its front: if
  /// the snackbar at the front is an Undo prompt offered again that has not
  /// come in, it may give way to the snackbars waiting behind it
  /// ([undoPromptsQueueChanged]). A front snackbar still going out is not
  /// looked at. It is left to finish going out, not cut off; and from the
  /// frame it has gone until its `closed` future settles a microtask later,
  /// the messenger is already on the next one, which taking out its current
  /// snackbar would remove instead. This looks again once it has gone.
  void _queueChanged() {
    if (!mounted || _shown.length < 2 || _shown.first.leaving) return;
    undoPromptsQueueChanged(
      this,
      current: _shown.first.controller,
      behind: [for (final shown in _shown.skip(1)) shown.snackBar],
    );
  }

  static String? _plainText(SnackBar snackBar) {
    if (snackBar.action != null) return null;
    final content = snackBar.content;
    return switch (content) {
      Text() => content.data,
      NoticeWithLink() => '${content.message}\n${content.linkLabel}',
      _ => null,
    };
  }
}

class _Shown {
  _Shown(this.text, this.snackBar, this.controller);

  /// The message, for a plain notice; `null` for anything that never folds.
  final String? text;
  final SnackBar snackBar;
  final ScaffoldFeatureController<SnackBar, SnackBarClosedReason> controller;

  /// Hidden, removed or cleared: on its way out, so it no longer absorbs a
  /// new notice, and, at the front, is not checked for giving way
  /// ([AppScaffoldMessengerState._queueChanged]).
  bool leaving = false;
}
