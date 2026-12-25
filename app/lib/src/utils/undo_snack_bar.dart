import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../../l10n/app_localizations.dart';
import '../data/undo_prompt_duration_scope.dart';
import '../diagnostics/error_log.dart';
import '../theme/app_spacing.dart';
import '../theme/state_fills.dart';
import '../widgets/app_snack_bar_action.dart';

/// Shows the app-wide "Undo" prompt as a **transient** SnackBar.
///
/// Every undoable action in the app used to build a bare
/// `SnackBar(action: SnackBarAction(...))`. In Flutter 3.44.6 the `SnackBar`
/// constructor computes `persist = persist ?? action != null`, so any snackbar
/// with an action defaults to `persist: true` — and the scaffold's auto-dismiss
/// timer bails out (`if (snackBar.persist) return;`) for persisting snackbars.
/// The prompts therefore never went away, stacked on rapid actions, and sat over
/// the bottom navigation/controls (issue #463).
///
/// Routing every undo site through this helper fixes all of that centrally:
/// - [messenger].clearSnackBars() first, so rapid successive undoable actions
///   replace rather than stack. A replaced prompt marked [onlyWayBack] whose
///   Undo has not run is **carried** into the new one, whose Undo then undoes
///   it too (newest first), and which says so on a line of its own ("Undo
///   also reverses 1 earlier change."): a delete, rename or merge nothing
///   else in the app can reverse keeps its Undo however many prompts follow
///   it (pre-release audit finding F-04). A carried undo is carried on again
///   by the next prompt, until the user lets one time out, closes it, or
///   presses Undo, even if the next prompt comes while that one is still
///   going out. A prompt holding undos marked [onlyWayBack] (its own or
///   carried) that the app closes instead (for example its owner closing it,
///   or a plain message clearing the queue, even while it waits there:
///   [undoPromptsQueueCleared]) is followed by a new prompt that offers them
///   again, queued behind whatever shows then; so is a prompt in a messenger
///   that is taken away (a split view's pane when the window narrows to
///   one), in the nearest messenger above it ([undoPromptsMessengerGone]).
///   A prompt offered again that is at the front of the queue and has not
///   come in gives way to the snackbars waiting behind it, whether they were
///   shown then or were already waiting when it reached the front, if a
///   message that closes by itself would then go first, with nothing ahead
///   of it waiting for the user, and, for a prompt with a time limit, none
///   of them waits for the user to close it: the prompt is offered again at
///   the back of the queue ([undoPromptsQueueChanged]). What a prompt the
///   user closed, or that timed out, held is not offered again or carried,
///   even if the app hides it again, clears the queue, shows another prompt
///   or takes its messenger away while it goes out
///   ([undoPromptsSnackBarLeaves]). A prompt not marked [onlyWayBack] is
///   replaced as before: what it undid has another way back.
/// - with [replace] false, the prompt waits behind any snackbar already
///   showing instead of clearing it, for a message nobody asked for at that
///   moment (the startup calendar message, which must not take away the
///   Undo of something the caller has just done: audit finding E1-09). A
///   later prompt, or a plain message, that clears the queue before it has
///   come in queues it again, so it is not dropped unseen; the controller
///   returned for it then belongs to a snackbar that will never show, and
///   is not to be closed or awaited. A plain message's clear offers it
///   again, and that copy gives way as above; a later prompt's clear queues
///   a copy that gives way only if the copy it clears had itself been
///   offered again.
/// - [SnackBarBehavior.floating] so the prompt floats above bottom-anchored
///   controls instead of covering them.
/// - a bounded duration so it auto-dismisses on its own: [duration] when the
///   caller passes one, otherwise the user's "Undo prompt" setting
///   ([UndoPromptDurationScope], read from [messenger]'s context).
/// - the prompt **stays while a mouse hovers it or keyboard focus is inside
///   it** (the Undo button, or the close button), and its full time starts
///   again once the pointer and focus have both left.
/// - **every key press starts its full time again** while the prompt is on
///   screen, so a keyboard user tabbing toward Undo is not timed out
///   mid-reach, however many stops lie between the control that acted and
///   the prompt (forty-odd on a long list); its time runs out only once they
///   have pressed nothing for that long. A prompt on a tab or pane that is not
///   showing is not waited for.
/// - **the platform's undo key presses its Undo** (Cmd-Z on Apple platforms,
///   Ctrl-Z elsewhere), so a keyboard user need not reach it at all: a key
///   that nothing nearer the focus takes
///   ([FocusManager.addLateKeyEventHandler]). A text field keeps the key for
///   its own typing, and a page that binds it itself (the dance editor's own
///   undo) keeps it too. Only the most recent prompt answers it, and only
///   once it has come in and is on screen, not hidden on another tab or
///   behind a dialog.
/// - no time limit at all when assistive technology is active
///   ([accessibleNavigation]: screen-reader users keep as long as they need to
///   reach the action) or when the user chose "Until I close it"; such a prompt
///   shows a close button so it can still be put away.
///
/// The timing is this helper's own rather than the scaffold's: the snackbar is
/// shown with `persist: true`, so the scaffold's timer never fires, and the
/// prompt's content runs a timer it can pause. As the scaffold's did, it
/// starts once the prompt has finished coming in. The scaffold's
/// `_accessibleNavigation` handling only chooses jump-vs-animated *exit*; it
/// never stopped the auto-dismiss timer by itself, which is why persistence
/// has always had to be expressed here.
///
/// Takes a [ScaffoldMessengerState] (not a [BuildContext]) because several
/// callers capture the messenger up-front and only show the prompt after an
/// async gap / navigation that may have unmounted the originating widget.
/// Callers should likewise capture [accessibleNavigation] (via
/// `MediaQuery.accessibleNavigationOf(context)`) and [undoLabel] (via
/// `AppLocalizations.of(context).commonUndo`) before that gap.
///
/// [onUndo] may be async. It runs once the prompt has already closed, so a
/// failure has nowhere to surface unless this helper puts it somewhere: an
/// exception (sync or async) is logged and reported with a plain snackbar
/// reading [undoFailedMessage], rather than escaping to the zone log while the
/// caller believes the action was undone (audit FAIL-6). An Undo that can say
/// more about its own failure reports it itself and does not throw.
///
/// [onlyWayBack]: this prompt is the only way back for what it undid (a
/// delete of something with no entry in Recently deleted, or a library
/// rename or merge), so a later prompt carries it rather than replacing it.
///
/// [onGone] runs once if this prompt's undo can no longer run anywhere,
/// never having run: the user let the last prompt that held it (this one, or
/// a later one that carried it or offered it again) time out, or closed it;
/// or the messenger holding it went with no messenger above it to offer it
/// in. For a caller that watches something only for as long as its Undo can
/// still run.
///
/// [key] is forwarded to the [SnackBar] and [actionKey] to its
/// [AppSnackBarAction], so existing widget-test keys are kept. [onVisible] is
/// forwarded to the [SnackBar]: it runs once the prompt has come in, and
/// again for each copy the messenger builds (see [_UndoPromptHold]).
ScaffoldFeatureController<SnackBar, SnackBarClosedReason> showUndoSnackBar(
  ScaffoldMessengerState messenger, {
  required String message,
  required String undoLabel,
  required FutureOr<void> Function() onUndo,
  required String undoFailedMessage,
  required bool accessibleNavigation,
  Key? key,
  Key? actionKey,
  Duration? duration,
  List<Widget> extraActions = const [],
  VoidCallback? onVisible,
  bool onlyWayBack = false,
  bool replace = true,
  VoidCallback? onGone,
}) {
  final chosen = duration ?? UndoPromptDurationScope.read(messenger.context);
  final timeout = accessibleNavigation ? null : chosen;
  final own = _PendingUndo(
    onUndo,
    undoFailedMessage,
    message: message,
    undoLabel: undoLabel,
    timeout: timeout,
    onlyWayBack: onlyWayBack,
    onGone: onGone,
  );
  final shown = _ShownUndoPrompts.of(messenger);
  if (!replace) {
    return _UndoPrompt(
      messenger,
      shown,
      pending: [own],
      key: key,
      actionKey: actionKey,
      extraActions: extraActions,
      onVisible: onVisible,
    ).show(replace: false);
  }
  final (:carried, :waiting) = shown.takeAll();
  final controller = _UndoPrompt(
    messenger,
    shown,
    pending: [...carried, own],
    key: key,
    actionKey: actionKey,
    extraActions: extraActions,
    onVisible: onVisible,
  ).show(replace: true);
  // Cleared from the queue with the rest, and never closed: queued again
  // behind this one, without what it carried (this one has that now).
  for (final prompt in waiting) {
    final rest = [
      for (final undo in prompt.pending)
        if (!undo.taken && !carried.contains(undo)) undo,
    ];
    if (rest.isEmpty) continue;
    prompt.copyWith(rest).show(replace: false);
  }
  return controller;
}

/// One undo a prompt offers: its own, or one it carried from a prompt it
/// replaced. Keeps what its own prompt showed, to show it again should the
/// prompt carrying it be closed by something other than the user.
class _PendingUndo {
  _PendingUndo(
    this.onUndo,
    this.undoFailedMessage, {
    required this.message,
    required this.undoLabel,
    required this.timeout,
    required this.onlyWayBack,
    this.onGone,
  });

  final FutureOr<void> Function() onUndo;
  final String undoFailedMessage;
  final String message;
  final String undoLabel;
  final Duration? timeout;
  final bool onlyWayBack;
  final VoidCallback? onGone;

  /// Run, about to be, or gone: never run again.
  bool taken = false;
}

/// One Undo prompt: the undos its Undo runs, oldest first, shown with the
/// newest one's message and label.
class _UndoPrompt {
  _UndoPrompt(
    this.messenger,
    this.shown, {
    required this.pending,
    this.key,
    this.actionKey,
    this.extraActions = const [],
    this.onVisible,
    this.revived = false,
  });

  final ScaffoldMessengerState messenger;
  final _ShownUndoPrompts shown;

  /// Offered again after the app closed the prompt that held its undos, or
  /// took away the messenger it was in. While it is at the front of the
  /// queue and has not come in, it may give way to the snackbars waiting
  /// behind it ([undoPromptsQueueChanged]).
  final bool revived;

  /// Withdrawn by its owner, who shows it again itself
  /// ([withdrawUndoPromptOf]): not offered again when it closes.
  bool withdrawn = false;

  /// The messenger's controller for this prompt, once shown.
  ScaffoldFeatureController<SnackBar, SnackBarClosedReason>? controller;
  final List<_PendingUndo> pending;
  final Key? key;
  final Key? actionKey;
  final List<Widget> extraActions;
  final VoidCallback? onVisible;

  bool closed = false;

  /// Has come in at least once: a prompt cleared after that was seen.
  bool cameIn = false;

  /// Was shown with `replace: false`: a prompt nobody asked for at that
  /// moment, which a later prompt must not drop unseen.
  bool waits = false;

  /// This prompt again, for [undos] only (copied: the caller may change
  /// its own list afterwards); [revived] when it is offered again after the
  /// app closed this one (a plain message's clear counts:
  /// [undoPromptsQueueCleared]); otherwise the copy keeps this one's.
  _UndoPrompt copyWith(List<_PendingUndo> undos, {bool? revived}) =>
      _UndoPrompt(
        messenger,
        shown,
        pending: [...undos],
        key: key,
        actionKey: actionKey,
        extraActions: extraActions,
        onVisible: onVisible,
        revived: revived ?? this.revived,
      );

  /// The undos not yet run, newest first, marked as run.
  List<_PendingUndo> takePending() => [
    for (final undo in pending.reversed)
      if (!undo.taken) undo..taken = true,
  ];

  ScaffoldFeatureController<SnackBar, SnackBarClosedReason> show({
    required bool replace,
  }) {
    final newest = pending.last;
    final timeout = newest.timeout;
    final hold = _hold = _UndoPromptHold(messenger, timeout);
    waits = !replace;
    // Cleared first, then registered: the clear drops only what was there.
    if (replace) messenger.clearSnackBars();
    shown.add(this);
    // Once only, whichever comes first: the Undo button, or the undo key
    // while the prompt is still leaving after the other (an `onUndo` that
    // writes an entry back is not safe to run twice). Each carried undo is
    // likewise run once, by whichever prompt holding it is pressed first.
    var undone = false;
    void undo() {
      if (undone) return;
      undone = true;
      _keys?.dispose();
      shown.remove(this);
      unawaited(_runUndos(messenger, takePending()));
    }

    void startKeys() {
      if (undone || closed || _keys != null) return;
      _keys = _UndoPromptKeys(messenger, hold, undo);
    }

    if (replace) startKeys();
    final controller = messenger.showSnackBar(
      SnackBar(
        key: key,
        content: _UndoPromptContent(
          message: newest.message,
          carried: pending.length - 1,
          hold: hold,
          onBuilt: () => built = true,
          extraActions: extraActions,
        ),
        behavior: SnackBarBehavior.floating,
        // Never read by the scaffold (persist is true); kept truthful for
        // anything that inspects the widget.
        duration: timeout ?? const Duration(seconds: kUndoPromptDefaultSeconds),
        persist: true,
        // A prompt waiting behind another takes the undo key only once it
        // has come in: until then the one showing answers it.
        onVisible: () {
          cameIn = built = true;
          startKeys();
          onVisible?.call();
        },
        showCloseIcon: timeout == null,
        action: AppSnackBarAction(
          key: actionKey,
          label: newest.undoLabel,
          onPressed: undo,
        ),
      ),
    );
    this.controller = controller;
    unawaited(
      controller.closed.then((reason) {
        if (closed) return;
        _end();
        _passOn(_leftFor ?? reason);
      }),
    );
    return controller;
  }

  _UndoPromptHold? _hold;
  _UndoPromptKeys? _keys;

  /// Why it first started going out, if it went with an animation
  /// ([undoPromptsSnackBarLeaves]); `null` until then, or if it went at once.
  SnackBarClosedReason? _leftFor;

  /// Going out because the user let it go (it timed out, or they closed it
  /// or pressed Undo), not because the app closed it: nothing it holds is
  /// offered again ([_passOn], [undoPromptsMessengerGone]) or carried
  /// ([_ShownUndoPrompts.takeAll]).
  bool get _letGo => switch (_leftFor) {
    null || SnackBarClosedReason.hide || SnackBarClosedReason.remove => false,
    _ => true,
  };

  /// The prompt is no longer the messenger's.
  void _end() {
    closed = true;
    shown.remove(this);
    _hold?.close();
    _keys?.dispose();
  }

  /// Settles what this prompt held once it has gone for [reason], unless a
  /// later prompt carried it (taking it before this one closed).
  void _passOn(SnackBarClosedReason reason) {
    final orphans = [
      for (final undo in pending)
        if (!undo.taken && !shown.holds(undo)) undo,
    ];
    if (orphans.isEmpty) return;
    // Closed by the app rather than the user (for example its owner closed
    // it, another screen hid it or cleared the queue, or it gave way:
    // [undoPromptsQueueChanged]): offered again, after whatever shows now.
    // A prompt nobody asked for that was never seen comes back whole; of any
    // other, only an undo marked onlyWayBack (a delete, rename or merge
    // nothing else brings back).
    final byApp =
        !withdrawn &&
        (reason == SnackBarClosedReason.hide ||
            reason == SnackBarClosedReason.remove);
    if (byApp && messenger.mounted) {
      final whole = waits && !cameIn;
      final again = [
        for (final undo in orphans)
          if (whole || undo.onlyWayBack) undo,
      ];
      if (again.isNotEmpty) {
        (whole
                ? copyWith(again, revived: true)
                : _UndoPrompt(messenger, shown, pending: again, revived: true))
            .show(replace: false);
        orphans.removeWhere(again.contains);
      }
    }
    for (final undo in orphans) {
      undo.taken = true;
      undo.onGone?.call();
    }
  }

  /// Built at the head of the queue at least once: the messenger dropping
  /// its queue does not drop this one.
  bool built = false;
}

/// For [AppScaffoldMessengerState.clearSnackBars], just before [messenger]
/// drops every snackbar waiting behind the one showing, which it never
/// closes: an Undo prompt among them is treated as closed by the app, once
/// the caller has shown whatever it cleared the queue for.
void undoPromptsQueueCleared(ScaffoldMessengerState messenger) {
  final shown = _ShownUndoPrompts._byMessenger[messenger];
  if (shown == null) return;
  final dropped = [
    for (final prompt in shown._prompts)
      if (!prompt.built && !prompt.closed) prompt,
  ];
  for (final prompt in dropped) {
    prompt._end();
  }
  if (dropped.isEmpty) return;
  scheduleMicrotask(() {
    for (final prompt in dropped) {
      prompt._passOn(SnackBarClosedReason.hide);
    }
  });
}

/// For [AppScaffoldMessengerState.dispose]: [messenger] is going with its
/// snackbars, which never report closing (a split view's pane messenger when
/// the window narrows to one pane).
///
/// An undo that is the only way back ([showUndoSnackBar]'s `onlyWayBack`)
/// and has not run is offered again in [outer], the nearest messenger above
/// this one, queued behind whatever shows there, once the frame that took
/// this one away has ended, unless its prompt was going out because the
/// user let it go (it timed out, or they closed it). Every other undo can
/// no longer run, and has gone: its `onGone` runs now. So does an
/// only-way-back undo's, if there is no [outer] or it has gone too by then.
void undoPromptsMessengerGone(
  ScaffoldMessengerState messenger, {
  ScaffoldMessengerState? outer,
}) {
  final shown = _ShownUndoPrompts._byMessenger[messenger];
  if (shown == null) return;
  final prompts = [...shown._prompts];
  for (final prompt in prompts) {
    prompt._end();
  }
  final again = <_PendingUndo>[];
  for (final prompt in prompts) {
    for (final undo in prompt.pending) {
      if (undo.taken || again.contains(undo)) continue;
      // One the user let go, still going out with the messenger, is not
      // offered again.
      if (undo.onlyWayBack && outer != null && !prompt._letGo) {
        again.add(undo);
      } else {
        undo.taken = true;
        undo.onGone?.call();
      }
    }
  }
  if (again.isEmpty || outer == null) return;
  // The tree is locked while it is being taken down: no snackbar can be
  // shown on [outer] until the frame has ended.
  SchedulerBinding.instance
    ..addPostFrameCallback((_) {
      final live = [
        for (final undo in again)
          if (!undo.taken) undo,
      ];
      if (live.isEmpty) return;
      if (!outer.mounted) {
        for (final undo in live) {
          undo.taken = true;
          undo.onGone?.call();
        }
        return;
      }
      _UndoPrompt(
        outer,
        _ShownUndoPrompts.of(outer),
        pending: live,
        revived: true,
      ).show(replace: false);
    })
    ..ensureVisualUpdate();
}

/// For [AppScaffoldMessengerState], each time a snackbar joins [messenger]'s
/// queue or another reaches its front: [current] is the snackbar at the
/// front (showing, or coming in), and [behind] those waiting behind it.
///
/// If [current] is an Undo prompt offered again (after the app closed the
/// prompt that held its undos, or took away the messenger it was in) that
/// has not come in yet, it may give way: it is taken out, and offered again
/// at the back of the queue, behind every snackbar then waiting. A screen
/// that replaces a prompt and shows a message about it on the next frame
/// (the program screens' failed-undo message) would otherwise find its
/// message queued behind the prompt the replacing brought back, which under
/// a screen reader never times out. A message shown while the prompt still
/// waits behind another snackbar goes first too: the prompt gives way as it
/// reaches the front. A steady run of messages therefore keeps putting it
/// off; it comes in once they stop.
///
/// It gives way only if a message then goes first and finishes
/// ([_goesFirst]): a snackbar in [behind] that is not an Undo prompt and
/// closes by itself, with nothing ahead of it that would wait for the user.
/// Otherwise giving way gains nothing: the message would wait anyway, behind
/// a message the user must close, and the prompt with it. And two prompts
/// offered again would give way to each other for ever. A prompt with a time
/// limit also stays if any of [behind] waits for the user to close it (a
/// snackbar that persists, such as the startup calendar message with its
/// Review action, or an Undo prompt with no time limit): offered again
/// behind that one, the prompt would wait for the user instead of timing
/// out. A prompt with no time limit waits for the user anyway, so that does
/// not hold it.
///
/// A prompt that has come in stays: it is on screen.
void undoPromptsQueueChanged(
  ScaffoldMessengerState messenger, {
  required ScaffoldFeatureController<SnackBar, SnackBarClosedReason> current,
  required List<SnackBar> behind,
}) {
  final shown = _ShownUndoPrompts._byMessenger[messenger];
  if (shown == null) return;
  final prompt = shown.mayGiveWay(
    (prompt) => identical(prompt.controller, current),
  );
  if (prompt == null || !_goesFirst(shown, behind)) return;
  if (prompt._hold?.timeout != null && !behind.every(_leavesOnItsOwn)) return;
  messenger.removeCurrentSnackBar(reason: SnackBarClosedReason.remove);
}

/// Whether, if the prompt at the front gives way, one of [behind] goes first
/// and finishes: a snackbar that is not an Undo prompt and closes by itself,
/// with every snackbar ahead of it an Undo prompt that does not keep it
/// waiting for the user. One with a time limit closes by itself; one offered
/// again that has not come in gives way to it in turn, as it reaches the
/// front. Any other snackbar ahead of it, one that persists or an Undo prompt
/// with no time limit, would wait for the user, and the message behind it.
bool _goesFirst(_ShownUndoPrompts shown, List<SnackBar> behind) {
  for (final snackBar in behind) {
    final content = snackBar.content;
    if (content is! _UndoPromptContent) return !snackBar.persist;
    final givesWayInTurn =
        shown.mayGiveWay((prompt) => identical(prompt._hold, content.hold)) !=
        null;
    if (content.hold.timeout == null && !givesWayInTurn) return false;
  }
  return false;
}

/// Whether [snackBar] will close without the user: an Undo prompt with a time
/// limit (its own timer, not the scaffold's: it is shown with `persist`
/// true), or any other snackbar that does not [SnackBar.persist], which by
/// default is one without an action.
bool _leavesOnItsOwn(SnackBar snackBar) {
  final content = snackBar.content;
  if (content is _UndoPromptContent) return content.hold.timeout != null;
  return !snackBar.persist;
}

/// For [AppScaffoldMessengerState], as the snackbar [controller] starts going
/// out, closed for [reason]. A hide or remove that reaches it while it goes
/// (a screen clearing the queue to show its message, say) closes it again,
/// and its `closed` future then reports that later reason. An Undo prompt
/// goes by the first ([_UndoPrompt._passOn]): one the user closed, or that
/// timed out, is not offered again because the app hid it on its way out.
void undoPromptsSnackBarLeaves(
  ScaffoldMessengerState messenger,
  ScaffoldFeatureController<SnackBar, SnackBarClosedReason> controller,
  SnackBarClosedReason reason,
) {
  final shown = _ShownUndoPrompts._byMessenger[messenger];
  if (shown == null) return;
  for (final prompt in shown._prompts) {
    if (identical(prompt.controller, controller)) prompt._leftFor ??= reason;
  }
}

/// Takes away the Undo prompt that [context] is inside, at the front of
/// [messenger]'s queue, for an owner that will show it again itself later
/// (the startup calendar message, held while Perform is open). Unlike a
/// prompt the app closes, it is not offered again; its undos that no other
/// prompt holds have gone (`onGone`). Returns false, doing nothing, if
/// [context] is not inside one of [messenger]'s Undo prompts or that prompt
/// has closed.
bool withdrawUndoPromptOf(
  BuildContext context,
  ScaffoldMessengerState messenger,
) {
  final content = context.findAncestorWidgetOfExactType<_UndoPromptContent>();
  final shown = _ShownUndoPrompts._byMessenger[messenger];
  if (content == null || shown == null) return false;
  final prompt = shown._prompts
      .where((p) => identical(p._hold, content.hold))
      .firstOrNull;
  if (prompt == null || prompt.closed || !prompt.built) return false;
  prompt.withdrawn = true;
  // Built, and only the snackbar at the front is: it is the current one.
  messenger.removeCurrentSnackBar();
  return true;
}

/// The Undo prompts one messenger is showing or holding in its queue.
class _ShownUndoPrompts {
  static final Expando<_ShownUndoPrompts> _byMessenger = Expando();

  static _ShownUndoPrompts of(ScaffoldMessengerState messenger) =>
      _byMessenger[messenger] ??= _ShownUndoPrompts();

  final List<_UndoPrompt> _prompts = [];

  void add(_UndoPrompt prompt) => _prompts.add(prompt);

  void remove(_UndoPrompt prompt) => _prompts.remove(prompt);

  /// Whether a prompt still showing or queued holds [undo].
  bool holds(_PendingUndo undo) =>
      _prompts.any((prompt) => prompt.pending.contains(undo));

  /// The prompt [test] picks out, if it may give way
  /// ([undoPromptsQueueChanged]): offered again, and not come in or closed.
  _UndoPrompt? mayGiveWay(bool Function(_UndoPrompt) test) => _prompts
      .where(
        (prompt) =>
            test(prompt) && prompt.revived && !prompt.cameIn && !prompt.closed,
      )
      .firstOrNull;

  /// Every prompt is about to be cleared. [carried]: the undos among them
  /// that are the only way back, not yet run, oldest first, for the next
  /// prompt to carry. [waiting]: the prompts shown with `replace: false`
  /// still waiting in the queue, never seen, which the messenger drops
  /// without closing; the caller queues them again. (A replaced prompt that
  /// had not come in yet is dropped, as before: what it undid is carried or
  /// has another way back.)
  ({List<_PendingUndo> carried, List<_UndoPrompt> waiting}) takeAll() {
    final carried = <_PendingUndo>[];
    final waiting = <_UndoPrompt>[];
    final goingOut = <_UndoPrompt>[];
    for (final prompt in _prompts) {
      // Timed out or closed by the user, and still going out: not carried,
      // and kept, so that what it held is settled when it has gone
      // ([_UndoPrompt._passOn]) or its messenger goes
      // ([undoPromptsMessengerGone]).
      if (prompt._letGo) {
        goingOut.add(prompt);
        continue;
      }
      for (final undo in prompt.pending) {
        if (undo.onlyWayBack && !undo.taken && !carried.contains(undo)) {
          carried.add(undo);
        }
      }
      if (prompt.waits && !prompt.cameIn && !prompt.closed) {
        waiting.add(prompt);
      }
    }
    _prompts
      ..clear()
      ..addAll(goingOut);
    return (carried: carried, waiting: waiting);
  }
}

/// The one timer of one Undo prompt, shared by every copy of its content.
///
/// The messenger builds a snackbar into every Scaffold it serves, including
/// those of routes under the current one, so a prompt can have several
/// copies at once; and a later prompt with the same key reuses the earlier
/// one's widget state. The timer therefore belongs to the prompt (one
/// `showUndoSnackBar` call), not to a copy: it runs while at least one copy
/// is built (only the snackbar at the head of the queue is) and has finished
/// coming in, and pauses while any visible copy is hovered or holds focus.
/// Whenever it starts again, it starts from the full time.
class _UndoPromptHold {
  _UndoPromptHold(this.messenger, this.timeout);

  final ScaffoldMessengerState messenger;

  /// `null`: the prompt never times out.
  final Duration? timeout;

  final Set<Object> _copies = {};
  final Set<Object> _holders = {};
  Timer? _timer;
  bool _closed = false;

  bool get _held => _holders.isNotEmpty;

  /// Whether a copy of the prompt has come in and is on screen, on top
  /// ([_UndoPromptContentState._onScreen]).
  bool get onScreen => _copies.any(
    (copy) => copy is _UndoPromptContentState && copy._onScreen(),
  );

  /// The copy [who] has been built and has come in: the prompt is showing, so
  /// its time runs.
  void attach(Object who) {
    if (_copies.add(who) && _copies.length == 1) _restart();
  }

  /// The copy [who] has gone. With no copy left (the prompt moving between
  /// Scaffolds, or the whole tree going away) the time stops.
  void detach(Object who) {
    _copies.remove(who);
    setHeld(who, held: false);
    if (_copies.isEmpty) {
      _timer?.cancel();
      _timer = null;
    }
  }

  /// Records whether the copy [who] is hovered or holds focus. The full time
  /// starts again once no copy does.
  void setHeld(Object who, {required bool held}) {
    final wasHeld = _held;
    if (held) {
      _holders.add(who);
    } else {
      _holders.remove(who);
    }
    if (_held == wasHeld) return;
    if (_held) {
      _timer?.cancel();
      _timer = null;
    } else {
      _restart();
    }
  }

  /// A key was pressed somewhere: someone at a keyboard is still on their way,
  /// so a running time starts again from the full time. A held or not yet
  /// started time is left alone.
  void keyPressed() {
    if (_timer != null) _restart();
  }

  void close() {
    _closed = true;
    _timer?.cancel();
    _timer = null;
  }

  void _restart() {
    _timer?.cancel();
    _timer = null;
    final timeout = this.timeout;
    if (timeout == null || _closed || _copies.isEmpty || _held) return;
    _timer = Timer(timeout, _expire);
  }

  void _expire() {
    _timer = null;
    if (_closed || _held || !messenger.mounted) return;
    // A copy is built, and only the snackbar at the head of the queue is;
    // not closed means it is still that snackbar.
    messenger.hideCurrentSnackBar(reason: SnackBarClosedReason.timeout);
  }
}

/// The keyboard's way to one Undo prompt, for as long as it shows: any key
/// press starts its time again ([_UndoPromptHold.keyPressed]), and Ctrl-Z
/// (Cmd-Z) that nothing nearer the focus took presses its Undo.
class _UndoPromptKeys {
  _UndoPromptKeys(this.messenger, this.hold, this.undo) {
    _current = this;
    HardwareKeyboard.instance.addHandler(_onAnyKey);
    FocusManager.instance.addLateKeyEventHandler(_onUnhandledKey);
  }

  /// The prompt shown last. An earlier one still closing, or one shown by
  /// another messenger, does not answer the key.
  static _UndoPromptKeys? _current;

  /// The platform's own undo key, as a text field binds it: Cmd-Z on Apple
  /// platforms, Ctrl-Z elsewhere. A text field leaves the other one through,
  /// so it is not the prompt's either.
  static SingleActivator get _undoKey => switch (defaultTargetPlatform) {
    TargetPlatform.macOS || TargetPlatform.iOS => const SingleActivator(
      LogicalKeyboardKey.keyZ,
      meta: true,
    ),
    _ => const SingleActivator(LogicalKeyboardKey.keyZ, control: true),
  };

  final ScaffoldMessengerState messenger;
  final _UndoPromptHold hold;
  final VoidCallback undo;
  bool _disposed = false;

  /// Sees every key before anything handles it, and never claims one. Only
  /// a prompt on screen is waited for: one on a tab that is not showing runs
  /// out as it would have.
  bool _onAnyKey(KeyEvent event) {
    // The messenger went with a prompt still up (a split pane closing): its
    // snackbars never report closing, so the handlers go here.
    if (!messenger.mounted) {
      dispose();
      return false;
    }
    if (event is! KeyUpEvent && hold.onScreen) hold.keyPressed();
    return false;
  }

  /// Called only for a key no focus node handled: a text field's own
  /// Ctrl-Z, or a page's, never reaches here.
  KeyEventResult _onUnhandledKey(KeyEvent event) {
    if (_disposed || !identical(_current, this)) return KeyEventResult.ignored;
    if (!messenger.mounted) {
      dispose();
      return KeyEventResult.ignored;
    }
    if (!_undoKey.accepts(event, HardwareKeyboard.instance)) {
      return KeyEventResult.ignored;
    }
    // Only a prompt the user can see, fully in: not one on a tab or pane that
    // is not showing, nor behind a dialog, nor one still waiting for the
    // last prompt to leave (which is then still the messenger's current
    // snackbar).
    if (!hold.onScreen) return KeyEventResult.ignored;
    dispose();
    // As the Undo button does: the prompt closes, then the undo runs. A copy
    // of this prompt has come in, so it is the head of the queue.
    messenger.hideCurrentSnackBar(reason: SnackBarClosedReason.action);
    undo();
    return KeyEventResult.handled;
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    HardwareKeyboard.instance.removeHandler(_onAnyKey);
    FocusManager.instance.removeLateKeyEventHandler(_onUnhandledKey);
    if (identical(_current, this)) _current = null;
  }
}

/// The prompt's message, reporting to its [_UndoPromptHold] whether the
/// pointer is over this copy or focus is inside it.
///
/// Lives in the content because a [SnackBar] takes no wrapper: the content is
/// the only widget of ours inside it. It therefore watches the whole snackbar
/// (the Undo button included) from outside the widget tree: hover through a
/// global pointer route tested against the snackbar's bounds, and focus
/// through [FocusManager]. A copy on a route that is not showing
/// ([TickerMode] off) never holds the prompt.
class _UndoPromptContent extends StatefulWidget {
  const _UndoPromptContent({
    required this.message,
    required this.carried,
    required this.hold,
    this.onBuilt,
    this.extraActions = const [],
  });

  final String message;

  /// How many earlier undos, carried from prompts it replaced, this prompt's
  /// Undo also runs.
  final int carried;

  /// Runs when a copy is first built: only the head of the queue is.
  final VoidCallback? onBuilt;

  /// Buttons shown after the message, for a prompt that needs more than its
  /// one Undo action (the startup calendar message's Show and Review, #2353).
  final List<Widget> extraActions;
  final _UndoPromptHold hold;

  @override
  State<_UndoPromptContent> createState() => _UndoPromptContentState();
}

class _UndoPromptContentState extends State<_UndoPromptContent> {
  bool _hovered = false;
  bool _focused = false;
  bool _visible = true;
  bool _listening = false;

  /// The [SnackBar]'s element, found once mounted: its render box is what a
  /// pointer is tested against, and focus inside it holds the prompt.
  Element? _snackBar;

  @override
  void initState() {
    super.initState();
    widget.onBuilt?.call();
    _attach();
  }

  @override
  void didUpdateWidget(_UndoPromptContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A later prompt with the same key reuses this state: report to its hold
    // from now on, and stop holding the old one.
    if (!identical(oldWidget.hold, widget.hold)) {
      widget.onBuilt?.call();
      oldWidget.hold.detach(this);
      _snackBar = null;
      _attach();
    }
  }

  void _attach() {
    final timed = widget.hold.timeout != null;
    if (timed && !_listening) {
      GestureBinding.instance.pointerRouter.addGlobalRoute(_onPointer);
      FocusManager.instance.addListener(_onFocusChanged);
      _listening = true;
    } else if (!timed && _listening) {
      _stopListening();
    }
    _attachWhenShown();
    _report();
  }

  /// The animation of the entrance this copy is waiting out, if any.
  Animation<double>? _entrance;

  /// Attaches to the hold once the snackbar has finished coming in, as the
  /// scaffold's own timer did: the time is the time the prompt is fully on
  /// screen, which matters at the shortest choice (2 s, of which the entrance
  /// would otherwise take a quarter of a second).
  void _attachWhenShown() {
    _stopWaitingForEntrance();
    final snackBar = _findSnackBar()?.widget;
    final animation = snackBar is SnackBar ? snackBar.animation : null;
    if (animation == null || animation.isCompleted) {
      widget.hold.attach(this);
      return;
    }
    _entrance = animation..addStatusListener(_onEntrance);
  }

  void _onEntrance(AnimationStatus status) {
    if (!status.isCompleted) return;
    _stopWaitingForEntrance();
    if (mounted) widget.hold.attach(this);
  }

  void _stopWaitingForEntrance() {
    _entrance?.removeStatusListener(_onEntrance);
    _entrance = null;
  }

  void _stopListening() {
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_onPointer);
    FocusManager.instance.removeListener(_onFocusChanged);
    _listening = false;
  }

  @override
  void dispose() {
    if (_listening) _stopListening();
    _stopWaitingForEntrance();
    widget.hold.detach(this);
    super.dispose();
  }

  /// Whether this copy is what the user sees at its own place on screen: on
  /// a showing route ([TickerMode]), and the first thing a tap at its centre
  /// would reach, so not on a tab an [IndexedStack] keeps but does not show,
  /// nor under a dialog's barrier.
  bool _onScreen() {
    if (!mounted || !_visible) return false;
    final box = _findSnackBar()?.renderObject;
    if (box is! RenderBox || !box.attached || !box.hasSize) return false;
    final centre = box.localToGlobal(box.size.center(Offset.zero));
    final result = HitTestResult();
    WidgetsBinding.instance.hitTestInView(
      result,
      centre,
      View.of(context).viewId,
    );
    return result.path.any((entry) => identical(entry.target, box));
  }

  void _report() =>
      widget.hold.setHeld(this, held: _visible && (_hovered || _focused));

  Element? _findSnackBar() {
    if (_snackBar != null || !mounted) return _snackBar;
    context.visitAncestorElements((element) {
      if (element.widget is SnackBar) {
        _snackBar = element;
        return false;
      }
      return true;
    });
    return _snackBar;
  }

  void _onPointer(PointerEvent event) {
    if (!mounted) return;
    if (event is PointerRemovedEvent) {
      _hovered = false;
      _report();
      return;
    }
    // A hovering pointer (a mouse, or a stylus above the screen), or a mouse
    // dragging with a button down. A touch never hovers, so it never holds.
    final hovering =
        event is PointerHoverEvent ||
        (event is PointerMoveEvent && event.kind == PointerDeviceKind.mouse);
    if (!hovering) return;
    final box = _findSnackBar()?.renderObject;
    if (box is! RenderBox || !box.attached || !box.hasSize) return;
    final local = box.globalToLocal(event.position);
    _hovered = (Offset.zero & box.size).contains(local);
    _report();
  }

  void _onFocusChanged() {
    if (!mounted) return;
    final snackBar = _findSnackBar();
    final focused = FocusManager.instance.primaryFocus?.context;
    var inside = false;
    if (snackBar != null && focused != null) {
      if (identical(focused, snackBar)) {
        inside = true;
      } else {
        focused.visitAncestorElements((element) {
          if (identical(element, snackBar)) {
            inside = true;
            return false;
          }
          return true;
        });
      }
    }
    _focused = inside;
    _report();
  }

  @override
  Widget build(BuildContext context) {
    // Off on a route that is not showing: that copy is never what the user
    // points at or tabs to.
    final visible = TickerMode.valuesOf(context).enabled;
    if (visible != _visible) {
      _visible = visible;
      // After this build: reporting may restart the hold's timer.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _report();
      });
    }
    // Read here, not from the messenger: the messenger sits above the app's
    // localizations.
    // On its own line: not every prompt's message ends a sentence.
    final l10n = widget.carried == 0
        ? null
        : Localizations.of<AppLocalizations>(context, AppLocalizations);
    final Widget message = l10n == null
        ? Text(widget.message)
        : Column(
            key: const ValueKey('undo-prompt-carried'),
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(widget.message),
              Text(l10n.commonUndoAlsoRestores(widget.carried)),
            ],
          );
    if (widget.extraActions.isEmpty) return message;
    // Extra buttons sit on the snack bar's inverse surface: drawn in the
    // color its own action uses there, or they would barely read.
    return TextButtonTheme(
      data: TextButtonThemeData(
        style: snackBarButtonStyle(Theme.of(context).colorScheme),
      ),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: AppSpacing.xs,
        children: [message, ...widget.extraActions],
      ),
    );
  }
}

/// Runs [undos] one after another, newest first; one that fails does not
/// stop the rest, and the first failure is the one reported.
Future<void> _runUndos(
  ScaffoldMessengerState messenger,
  List<_PendingUndo> undos,
) async {
  String? failed;
  for (final undo in undos) {
    try {
      await undo.onUndo();
    } catch (error, stackTrace) {
      logCaughtError(error, stackTrace, source: 'showUndoSnackBar.onUndo');
      failed ??= undo.undoFailedMessage;
    }
  }
  if (failed == null) return;
  // The screen that offered the Undo may be gone, so there is no widget
  // check here, but the messenger itself must still be mounted: showing a
  // snackbar on a disposed one throws, inside an Undo that has already failed.
  if (!messenger.mounted) return;
  messenger
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        key: const ValueKey('undo-failed-snackbar'),
        content: Text(failed),
      ),
    );
}
