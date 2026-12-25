import 'dart:async';

import 'package:clock/clock.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../data/calendar_import.dart' show undoCalendarImportDrafts;
import '../data/calendar_startup.dart';
import '../utils/l10n_joins.dart';
import '../utils/undo_snack_bar.dart';
import '../widgets/app_snack_bar_action.dart';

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
/// once Perform has closed. That is checked again each time the message, or
/// a copy the Undo prompts put back, reaches the front of the queue, for one
/// that was queued behind another before Perform opened: it then steps aside
/// before it comes in, and waits for Perform to close ([_PerformHold]). If
/// [messenger] goes first (the app closes), it is never shown; the drafts
/// were added all the same.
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
      : _PerformHold(
          messenger: messenger,
          performing: performing,
          again: again,
          undoPrompt: added.isNotEmpty,
        );
  if (added.isEmpty) {
    messenger.showSnackBar(
      SnackBar(
        key: const ValueKey('calendar-startup-message'),
        content: _withHold(hold, Text(message)),
        duration: const Duration(seconds: 10),
        showCloseIcon: true,
        behavior: SnackBarBehavior.floating,
        action: AppSnackBarAction(
          key: const ValueKey('calendar-startup-review-action'),
          label: l10n.calendarStartupReview,
          onPressed: openReview,
        ),
      ),
    );
    return;
  }
  showUndoSnackBar(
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
}

/// [child], with [hold]'s check when there is one.
Widget _withHold(_PerformHold? hold, Widget child) =>
    hold == null ? child : _PerformHoldCheck(hold: hold, child: child);

/// The startup message's second look at [performing], each time a snackbar
/// carrying it reaches the front of [messenger]'s queue (the message itself,
/// or a copy the Undo prompts put back after a clear): if Perform has opened
/// since, the snackbar is taken out before it comes in, and [again] shows the
/// message once Perform has closed.
class _PerformHold {
  _PerformHold({
    required this.messenger,
    required this.performing,
    required this.again,
    required this.undoPrompt,
  });

  final ScaffoldMessengerState messenger;
  final ValueListenable<bool> performing;
  final VoidCallback again;

  /// Shown with [showUndoSnackBar]: withdrawn through
  /// [withdrawUndoPromptOf], so the prompt is not also offered again.
  final bool undoPrompt;

  /// The snackbars already looked at. The messenger builds one into every
  /// Scaffold it serves, so each is looked at once, not once a copy.
  final Set<SnackBar> _seen = Set.identity();

  /// [context], inside a snackbar's content, has been built: only the
  /// snackbar at the front of the queue is.
  void reachedFront(BuildContext context, bool Function() stillThere) {
    final bar = context.findAncestorWidgetOfExactType<SnackBar>();
    if (bar == null || !_seen.add(bar)) return;
    // After this frame: the messenger is mid-build now.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Still built, so still at the front, and Perform open.
      if (!stillThere() || !messenger.mounted || !performing.value) return;
      if (undoPrompt) {
        if (!withdrawUndoPromptOf(context, messenger)) return;
      } else {
        messenger.removeCurrentSnackBar();
      }
      again();
    });
  }
}

/// Tells [hold] when the snackbar it sits in is built.
class _PerformHoldCheck extends StatefulWidget {
  const _PerformHoldCheck({required this.hold, required this.child});

  final _PerformHold hold;
  final Widget child;

  @override
  State<_PerformHoldCheck> createState() => _PerformHoldCheckState();
}

class _PerformHoldCheckState extends State<_PerformHoldCheck> {
  bool _looked = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_looked) return;
    _looked = true;
    widget.hold.reachedFront(context, () => mounted);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
