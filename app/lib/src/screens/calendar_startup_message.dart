import 'dart:async';

import 'package:clock/clock.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../data/calendar_import.dart' show undoCalendarImportDrafts;
import '../data/calendar_startup.dart';
import '../utils/l10n_joins.dart';
import '../utils/undo_snack_bar.dart';

/// Runs the startup calendar import at most once per launch (#2353), however
/// many times the bootstrap tail is reached (a failed reset re-runs it).
class CalendarStartupGate {
  bool _ran = false;

  /// Calls [run] the first time only.
  Future<void> runOnce(Future<void> Function() run) async {
    if (_ran) return;
    _ran = true;
    await run();
  }
}

/// Shows what a startup run found (#2353), or nothing: a run that was off,
/// found nothing to say, or failed shows no message, no banner and no dialog.
/// A failure is recorded for Settings ▸ Program ▸ Calendar only.
void presentCalendarStartupOutcome({
  required CalendarStartupOutcome outcome,
  required ScaffoldMessengerState messenger,
  required AppLocalizations l10n,
  required bool accessibleNavigation,
  required CompendiumRepositories repositories,
  required VoidCallback openReview,
  required void Function(String programId) openProgram,
  ValueListenable<bool>? performing,
}) {
  if (outcome is! CalendarStartupFound) return;
  showCalendarStartupMessage(
    messenger: messenger,
    performing: performing,
    l10n: l10n,
    outcome: outcome,
    accessibleNavigation: accessibleNavigation,
    repositories: repositories,
    openReview: openReview,
    openProgram: openProgram,
  );
}

/// The dismissible message a startup calendar run shows (#2353).
///
/// * **Report new events:** "3 new events in your calendar", with **Review**,
///   which opens the import preview with the fetched feed. Nothing is created
///   until the caller presses Import there.
/// * **Add them as drafts:** "3 draft programs added from your calendar",
///   shown as the app's Undo prompt ([showUndoSnackBar]: its timeout, its
///   accessibility handling) with **Undo**, and **Show** beside the message.
///   Undo moves only the drafts nobody has touched since to Recently
///   deleted ([undoCalendarImportDrafts], which the review's own Undo shares):
///   one the caller has already started filling in is kept. Not a hard
///   delete, because the import skips events whose programs are in Recently
///   deleted, so the next start does not add them back (the maintainer's
///   choice).
///
/// Either way the message waits behind a snackbar already showing rather
/// than replace it: the run ends at no moment the caller chose, and an Undo
/// prompt it replaced would lose its Undo (pre-release audit finding E1-09).
/// For the same reason it waits while [performing] is true (a Perform route
/// is open, under whatever covers it: `PerformRouteObserver`), and is shown
/// once Perform has closed. That is checked again when the message reaches
/// the front of the queue, for a message that was queued behind another
/// before Perform opened: it then steps aside, unseen, and waits for Perform
/// to close ([_PerformHold]). If [messenger] goes first (the app closes), it
/// is never shown; the drafts were added all the same.
///
/// Either way, upstream changes and cancellations (#2354) are only counted
/// ("1 change needs you") with **Review**; the startup run never applies
/// them.
void showCalendarStartupMessage({
  required ScaffoldMessengerState messenger,
  required AppLocalizations l10n,
  required CalendarStartupFound outcome,
  required bool accessibleNavigation,
  required CompendiumRepositories repositories,
  required VoidCallback openReview,
  required void Function(String programId) openProgram,
  ValueListenable<bool>? performing,
}) {
  if (performing != null && performing.value) {
    void retry() {
      if (performing.value) return;
      performing.removeListener(retry);
      // Not from inside the navigator's own update, which may be part of a
      // build; and Perform may have opened again by then.
      scheduleMicrotask(() {
        if (!messenger.mounted) return;
        showCalendarStartupMessage(
          messenger: messenger,
          l10n: l10n,
          outcome: outcome,
          accessibleNavigation: accessibleNavigation,
          repositories: repositories,
          openReview: openReview,
          openProgram: openProgram,
          performing: performing,
        );
      });
    }

    performing.addListener(retry);
    return;
  }
  final added = outcome.addedIds;
  final parts = [
    if (added.isNotEmpty)
      l10n.calendarImportCommitted(added.length)
    else if (outcome.newEvents > 0)
      l10n.calendarStartupNewEvents(outcome.newEvents),
    if (outcome.changes > 0) l10n.calendarStartupChanges(outcome.changes),
  ];
  final message = joinSentences(l10n, parts);
  void again() => showCalendarStartupMessage(
    messenger: messenger,
    l10n: l10n,
    outcome: outcome,
    accessibleNavigation: accessibleNavigation,
    repositories: repositories,
    openReview: openReview,
    openProgram: openProgram,
    performing: performing,
  );
  final hold = performing == null
      ? null
      : _PerformHold(messenger: messenger, performing: performing);
  if (added.isEmpty) {
    final controller = messenger.showSnackBar(
      SnackBar(
        key: const ValueKey('calendar-startup-message'),
        content: _withHold(hold, Text(message)),
        duration: const Duration(seconds: 10),
        showCloseIcon: true,
        behavior: SnackBarBehavior.floating,
        action: SnackBarAction(
          key: const ValueKey('calendar-startup-review-action'),
          label: l10n.calendarStartupReview,
          onPressed: openReview,
        ),
      ),
    );
    hold?.bind(controller, again, reason: SnackBarClosedReason.remove);
    return;
  }
  final controller = showUndoSnackBar(
    messenger,
    key: const ValueKey('calendar-startup-message'),
    actionKey: const ValueKey('calendar-startup-undo'),
    message: message,
    undoLabel: l10n.commonUndo,
    undoFailedMessage: l10n.commonUndoFailed,
    accessibleNavigation: accessibleNavigation,
    onUndo: () =>
        undoCalendarImportDrafts(repositories, added, now: clock.now().toUtc()),
    // Nobody asked for this message at this moment: it waits behind a prompt
    // already showing rather than take away that prompt's Undo (pre-release
    // audit finding E1-09).
    replace: false,
    extraActions: [
      _withHold(
        hold,
        TextButton(
          key: const ValueKey('calendar-startup-show'),
          onPressed: () {
            messenger.hideCurrentSnackBar();
            openProgram(added.first);
          },
          child: Text(l10n.calendarStartupShow),
        ),
      ),
      if (outcome.changes > 0)
        TextButton(
          key: const ValueKey('calendar-startup-review'),
          onPressed: () {
            messenger.hideCurrentSnackBar();
            openReview();
          },
          child: Text(l10n.calendarStartupReview),
        ),
    ],
  );
  // Closed as if it had timed out, not by the app: an Undo prompt the app
  // closes is offered again ([showUndoSnackBar]), and [again] shows this one
  // again itself, once Perform has closed.
  hold?.bind(controller, again, reason: SnackBarClosedReason.timeout);
}

/// [child], with [hold]'s check when there is one.
Widget _withHold(_PerformHold? hold, Widget child) =>
    hold == null ? child : _PerformHoldCheck(hold: hold, child: child);

/// The startup message's second look at [performing], when the message
/// reaches the front of [messenger]'s queue: if Perform has opened since it
/// was queued, it is taken out before it comes in, and shown again by the
/// callback [bind] gave once Perform has closed.
class _PerformHold {
  _PerformHold({required this.messenger, required this.performing});

  final ScaffoldMessengerState messenger;
  final ValueListenable<bool> performing;

  ScaffoldFeatureController<SnackBar, SnackBarClosedReason>? _controller;
  VoidCallback? _again;
  SnackBarClosedReason _reason = SnackBarClosedReason.remove;
  bool _checked = false;
  bool _closed = false;

  void bind(
    ScaffoldFeatureController<SnackBar, SnackBarClosedReason> controller,
    VoidCallback again, {
    required SnackBarClosedReason reason,
  }) {
    _controller = controller;
    _again = again;
    _reason = reason;
    unawaited(controller.closed.whenComplete(() => _closed = true));
  }

  /// The message has been built at the front of the queue (once for each
  /// Scaffold the messenger draws it in; only the first counts).
  void reachedFront() {
    if (_checked) return;
    _checked = true;
    // After this frame: the messenger is mid-build now.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_closed || _controller == null || !messenger.mounted) return;
      if (!performing.value) return;
      messenger.removeCurrentSnackBar(reason: _reason);
      _again?.call();
    });
  }
}

/// Tells [hold] when the message it sits in is first built: the messenger
/// builds only the snackbar at the front of its queue.
class _PerformHoldCheck extends StatefulWidget {
  const _PerformHoldCheck({required this.hold, required this.child});

  final _PerformHold hold;
  final Widget child;

  @override
  State<_PerformHoldCheck> createState() => _PerformHoldCheckState();
}

class _PerformHoldCheckState extends State<_PerformHoldCheck> {
  @override
  void initState() {
    super.initState();
    widget.hold.reachedFront();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
