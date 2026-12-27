/// What the app shows about one stored dance: [verifyDance] and its
/// [Verification].
///
/// The five states are ADR-008 §3.1's. Nothing here is text a person reads:
/// the app words each state in its own localized strings (ADR-008 §1.5), and
/// [DanceRun.detail], which is English and written for the corpus report, is
/// deliberately not carried.
library;

import 'package:compendium_core/compendium_core.dart' as core;
import 'package:meta/meta.dart';

import 'callersbox_source.dart';

/// Rubric's verdict on one dance, as ADR-008 §3.1 names it.
///
/// Every figure index here counts the dance's **top-level** figures, the
/// lines the app lists: a figure inside a `sequence` is reported as the
/// sequence's line.
sealed class Verification {
  const Verification();
}

/// The dance compiled with the progression its own record marks.
final class Works extends Verification {
  const Works();

  @override
  bool operator ==(Object other) => other is Works;

  @override
  int get hashCode => (Works).hashCode;

  @override
  String toString() => 'Works()';
}

/// The record does not mark its progression, and the dance compiled with its
/// very last figure taken as the progression: the one gap the app accepts
/// *(user-ruled 2026-12-13)*. Always shown as assumed (ADR-008 §3.1).
final class WorksIfProgressionAssumed extends Verification {
  const WorksIfProgressionAssumed(this.assumed);

  /// The top-level figures taken as the progression: the dance's last line.
  /// Kept a list so a reader names the figures the same way whatever the
  /// rule becomes.
  final List<int> assumed;

  @override
  bool operator ==(Object other) =>
      other is WorksIfProgressionAssumed && _sameList(other.assumed, assumed);

  @override
  int get hashCode =>
      Object.hash(WorksIfProgressionAssumed, Object.hashAll(assumed));

  @override
  String toString() => 'WorksIfProgressionAssumed($assumed)';
}

/// Every figure ran, but the set did not land where the dance's progression
/// says it should.
final class DoesNotProgress extends Verification {
  const DoesNotProgress();

  @override
  bool operator ==(Object other) => other is DoesNotProgress;

  @override
  int get hashCode => (DoesNotProgress).hashCode;

  @override
  String toString() => 'DoesNotProgress()';
}

/// A figure could not be danced from where the dancers stood: what Rubric
/// found, not a verdict on the dance (ADR-008 §3.1).
final class FigureDidNotFit extends Verification {
  const FigureDidNotFit(this.figure);

  /// The top-level figure that refused, or null when the refusal was about
  /// the dance as a whole (a progression no figure performs).
  final int? figure;

  @override
  bool operator ==(Object other) =>
      other is FigureDidNotFit && other.figure == figure;

  @override
  int get hashCode => Object.hash(FigureDidNotFit, figure);

  @override
  String toString() => 'FigureDidNotFit($figure)';
}

bool _sameList(List<int> a, List<int> b) =>
    a.length == b.length &&
    [for (var i = 0; i < a.length; i++) a[i] == b[i]].every((same) => same);

/// Rubric cannot judge this dance: not yet, or, for
/// [CannotCheckReason.noProgression], at all. Never a failure (ADR-008 §3.1).
final class CannotCheckYet extends Verification {
  const CannotCheckYet(this.reason, {this.figure});

  final CannotCheckReason reason;

  /// The top-level figure the reason is about, when Rubric names one: the
  /// figure with a deferred move or parameter, the one it cannot read, or the
  /// first free-text one.
  final int? figure;

  @override
  bool operator ==(Object other) =>
      other is CannotCheckYet &&
      other.reason == reason &&
      other.figure == figure;

  @override
  int get hashCode => Object.hash(CannotCheckYet, reason, figure);

  @override
  String toString() => 'CannotCheckYet(${reason.name}, figure: $figure)';
}

/// Why a dance is [CannotCheckYet].
enum CannotCheckReason {
  /// A figure is free text, so there is nothing to dance.
  freeText,

  /// The dance has no figures.
  noFigures,

  /// A figure, parameter or progression Rubric has deliberately not
  /// implemented yet.
  deferred,

  /// Something else Rubric does not read: a form it does not model, a
  /// progression tier it does not support, a Caller's Box promenade whose path
  /// the import could not name (around the major set, say).
  unsupported,

  /// The dance's record says it does not progress, and Rubric does not check
  /// such a dance *(user-ruled 2026-12-22: "just drop a dance that doesn't
  /// progress")*. It is not a gap Rubric means to close, so it is kept apart
  /// from [unsupported], whose wording in the app says "yet" *(agent's
  /// call: the maintainer chose that the app gives such a dance a sentence
  /// of its own, not how the app is told which dance that is)*.
  noProgression,

  /// The figures could not be read at all.
  unreadable,

  /// The dance does not mark which figure progresses, and its figures do not
  /// work with the progression on its very last figure, the only place the
  /// app tries. In the app Rubric does not guess a progression
  /// *(user-ruled 2026-12-13)*: its guesses are for testing the engine
  /// against the corpus.
  progressionNotMarked,

  /// Rubric itself failed (a collision, or a defect). Reported, never
  /// thrown, so a bad dance cannot break the screen showing it.
  internalError,
}

/// Rubric's [Verification] of a stored [dance].
///
/// Synchronous and pure; it never throws. It runs the same readings as the
/// corpus harness ([runStoredDance]), so a dance that compiles there
/// compiles here, apart from the alternating reading a stored dance cannot
/// offer, apart from the neighbours counted after the opening progression,
/// which only a Caller's Box import is read with (`docs/fundamentals.md`
/// §10.18), and apart from progressions: in the app Rubric does not guess
/// one *(user-ruled 2026-12-13)*. A dance whose record marks no progression is
/// run once with its very last figure marked, the one gap the app accepts:
/// it reads [WorksIfProgressionAssumed] if that compiles and
/// [CannotCheckYet] with [CannotCheckReason.progressionNotMarked] if that
/// run mismatches or a figure refuses; only a deferred, unsupported,
/// free-text or similar reason still names itself. The corpus's other
/// guesses (face next, the N2 readings, the positional rule) are never
/// tried.
Verification verifyDance(core.Dance dance) {
  final marked = marksProgression(dance);
  final DanceRun run;
  try {
    run = runStoredDance(marked ? dance : _withLastMarked(dance));
  } catch (_) {
    // Deliberately unfiltered, as in the harness: what is caught is "Rubric
    // threw at all", which is always Rubric's defect, never the dance's.
    return const CannotCheckYet(CannotCheckReason.internalError);
  }
  return verificationOf(run, dance, lastAssumed: !marked);
}

/// Whether [dance]'s record marks a progression where Rubric reads one: on a
/// figure it dances, a top-level `sequence`'s children included, and a mark
/// inside a `meanwhile` or `modifier` counted as that container's
/// ([dancedFigures]).
@visibleForTesting
bool marksProgression(core.Dance dance) =>
    (dancedFigures(dance) ?? const <core.Figure>[]).any(
      (figure) => figure.progression,
    );

/// [dance] with its last top-level figure marked as the progression. A
/// marked `sequence` hands the mark to its last child ([dancedFigures]).
core.Dance _withLastMarked(core.Dance dance) {
  final last = _lastFigureOf(dance);
  if (last == null) return dance;
  return dance.copyWith(
    figures: [
      for (final (index, figure) in decodedFigures(dance)!.indexed)
        index == last ? figure.copyWith(progression: true) : figure,
    ],
  );
}

/// The index of [dance]'s last top-level figure that is checked
/// ([dancedFigures]): a heading, a comment, a diagram or a step left out of the
/// count after it isn't one. Null when it has none, or its
/// figures cannot be decoded.
int? _lastFigureOf(core.Dance dance) {
  final last = decodedFigures(dance)?.lastIndexWhere((f) => f.isCounted) ?? -1;
  return last < 0 ? null : last;
}

/// The [Verification] a finished [run] of [dance] reports. [lastAssumed]
/// says the run is of [dance] with its last figure marked because its record
/// marks none ([verifyDance]).
@visibleForTesting
Verification verificationOf(
  DanceRun run,
  core.Dance dance, {
  bool lastAssumed = false,
}) {
  int? line(int? danced) =>
      danced == null ? null : topLevelFigureOf(dance, danced);
  final last = _lastFigureOf(dance);
  // The harness guesses a progression only when no danced figure is marked,
  // so a run of a marked dance never guesses; were it to, its result would
  // be the guess's and is not reported as the dance's.
  final guessed = run.assumedProgressionAt != null;
  return switch (run.outcome) {
    DanceOutcome.figureRefused when run.blockedByDeferral => CannotCheckYet(
      CannotCheckReason.deferred,
      figure: line(run.stoppedAt),
    ),
    // The one accepted gap *(user-ruled 2026-12-13)*.
    DanceOutcome.compiled when lastAssumed && !guessed && last != null =>
      WorksIfProgressionAssumed([last]),
    DanceOutcome.compiled || DanceOutcome.mismatch || DanceOutcome.figureRefused
        when lastAssumed || guessed =>
      const CannotCheckYet(CannotCheckReason.progressionNotMarked),
    DanceOutcome.compiled => const Works(),
    DanceOutcome.mismatch => const DoesNotProgress(),
    DanceOutcome.figureRefused => FigureDidNotFit(line(run.stoppedAt)),
    DanceOutcome.crashed => const CannotCheckYet(
      CannotCheckReason.internalError,
    ),
    DanceOutcome.unsupported => CannotCheckYet(
      run.blockedByDeferral
          ? CannotCheckReason.deferred
          : CannotCheckReason.unsupported,
      figure: line(run.stoppedAt),
    ),
    // A stored dance that says it does not progress is told so, with a
    // reason of its own, so that the app need not say it cannot check the
    // dance "yet" (the maintainer chose on 2026-12-23 that the app gives
    // such a dance its own sentence; the separate reason is how).
    DanceOutcome.noProgression => const CannotCheckYet(
      CannotCheckReason.noProgression,
    ),
    // The corpus counts a promenade the import could not name with the
    // free-text dances, but it is a structured figure, so calling it free
    // text would send the reader looking for a line that isn't there.
    DanceOutcome.unstructured => CannotCheckYet(
      run.customFigures > 0
          ? CannotCheckReason.freeText
          : CannotCheckReason.unsupported,
      figure: line(run.stoppedAt),
    ),
    DanceOutcome.empty => const CannotCheckYet(CannotCheckReason.noFigures),
    DanceOutcome.adapterFailed => const CannotCheckYet(
      CannotCheckReason.unreadable,
    ),
  };
}

/// The top-level figure of [dance] that holds position [danced] in
/// [dancedFigures]: a sequence's children all map to the sequence's line, and
/// a heading, a comment, a diagram or a step left out of the count holds no
/// position. Null when [danced] is
/// past the end or the figures cannot be decoded.
@visibleForTesting
int? topLevelFigureOf(core.Dance dance, int danced) {
  final figures = decodedFigures(dance);
  if (figures == null || danced < 0) return null;
  var position = 0;
  for (final (index, figure) in figures.indexed) {
    if (!figure.isCounted) continue;
    final width = figure.isSequence && figure.subFigures.isNotEmpty
        ? figure.subFigures.length
        : 1;
    if (danced < position + width) return index;
    position += width;
  }
  return null;
}
