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

import '../ops/diagnostics.dart';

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

/// The dance compiled, but the record marks no progressing figure, so Rubric
/// assumed [assumed] progress. Always shown as assumed (ADR-008 §3.1).
final class WorksIfProgressionAssumed extends Verification {
  const WorksIfProgressionAssumed(this.assumed);

  /// The top-level figures Rubric assumed carry the progressions, in order.
  /// Not one entry per progression: one figure can carry more than one (a
  /// Double dance's one couples trade on the diagonal carries both), so the
  /// list's length is not the dance's progression count.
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
///
/// When the record marks no progression, [assumed] names where Rubric put it,
/// so the app can say the finding may be the guess's rather than the dance's
/// (ADR-008 §3.1: what Rubric found, not a verdict). *(Agent's call, carried
/// as data so the wording stays the app's.)*
final class DoesNotProgress extends Verification {
  const DoesNotProgress({this.assumed = const []});

  /// The top-level figures Rubric assumed progress; empty when the record
  /// marks them.
  final List<int> assumed;

  @override
  bool operator ==(Object other) =>
      other is DoesNotProgress && _sameList(other.assumed, assumed);

  @override
  int get hashCode => Object.hash(DoesNotProgress, Object.hashAll(assumed));

  @override
  String toString() => 'DoesNotProgress(assumed: $assumed)';
}

/// A figure could not be danced from where the dancers stood: what Rubric
/// found, not a verdict on the dance (ADR-008 §3.1).
final class FigureDidNotFit extends Verification {
  const FigureDidNotFit(this.figure, {this.assumed = const []});

  /// The top-level figure that refused, or null when the refusal was about
  /// the dance as a whole (a progression no figure performs).
  final int? figure;

  /// As [DoesNotProgress.assumed].
  final List<int> assumed;

  @override
  bool operator ==(Object other) =>
      other is FigureDidNotFit &&
      other.figure == figure &&
      _sameList(other.assumed, assumed);

  @override
  int get hashCode =>
      Object.hash(FigureDidNotFit, figure, Object.hashAll(assumed));

  @override
  String toString() => 'FigureDidNotFit($figure, assumed: $assumed)';
}

bool _sameList(List<int> a, List<int> b) =>
    a.length == b.length &&
    [for (var i = 0; i < a.length; i++) a[i] == b[i]].every((same) => same);

/// Rubric cannot judge this dance yet. Never a failure (ADR-008 §3.1).
final class CannotCheckYet extends Verification {
  const CannotCheckYet(this.reason, {this.figure});

  final CannotCheckReason reason;

  /// The top-level figure the reason is about, when Rubric names one: the
  /// figure with a deferred move or parameter, or the one it cannot read.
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
  /// progression tier it does not support.
  unsupported,

  /// The figures could not be read at all.
  unreadable,

  /// Rubric itself failed (a collision, or a defect). Reported, never
  /// thrown, so a bad dance cannot break the screen showing it.
  internalError,
}

/// Rubric's [Verification] of a stored [dance].
///
/// Synchronous and pure; it never throws. It runs the same readings as the
/// corpus harness ([runStoredDance]), so a dance that compiles there
/// compiles here, apart from the alternating reading a stored dance cannot
/// offer.
Verification verifyDance(core.Dance dance) {
  final DanceRun run;
  try {
    run = runStoredDance(dance);
  } catch (_) {
    // Deliberately unfiltered, as in the harness: what is caught is "Rubric
    // threw at all", which is always Rubric's defect, never the dance's.
    return const CannotCheckYet(CannotCheckReason.internalError);
  }
  return verificationOf(run, dance);
}

/// The [Verification] a finished [run] of [dance] reports.
@visibleForTesting
Verification verificationOf(DanceRun run, core.Dance dance) {
  int? line(int? danced) =>
      danced == null ? null : topLevelFigureOf(dance, danced);
  // Every assumed progression, first and later, is an `assumedProgression`
  // warning at its figure ([DanceRun.assumedProgressionAt] holds only the
  // first).
  final assumed = run.assumedProgressionAt == null
      ? const <int>[]
      : [
          for (final warning in run.warnings)
            if (warning.kind == WarningKind.assumedProgression)
              ?line(warning.opIndex),
        ];
  return switch (run.outcome) {
    DanceOutcome.compiled when assumed.isEmpty => const Works(),
    DanceOutcome.compiled => WorksIfProgressionAssumed(assumed),
    DanceOutcome.mismatch => DoesNotProgress(assumed: assumed),
    DanceOutcome.figureRefused when run.blockedByDeferral => CannotCheckYet(
      CannotCheckReason.deferred,
      figure: line(run.stoppedAt),
    ),
    DanceOutcome.figureRefused => FigureDidNotFit(
      line(run.stoppedAt),
      assumed: assumed,
    ),
    DanceOutcome.crashed => const CannotCheckYet(
      CannotCheckReason.internalError,
    ),
    DanceOutcome.unsupported => CannotCheckYet(
      run.blockedByDeferral
          ? CannotCheckReason.deferred
          : CannotCheckReason.unsupported,
      figure: line(run.stoppedAt),
    ),
    DanceOutcome.unstructured => const CannotCheckYet(
      CannotCheckReason.freeText,
    ),
    DanceOutcome.empty => const CannotCheckYet(CannotCheckReason.noFigures),
    DanceOutcome.adapterFailed => const CannotCheckYet(
      CannotCheckReason.unreadable,
    ),
  };
}

/// The top-level figure of [dance] that holds position [danced] in
/// [dancedFigures]: a sequence's children all map to the sequence's line.
/// Null when [danced] is past the end or the figures cannot be decoded.
@visibleForTesting
int? topLevelFigureOf(core.Dance dance, int danced) {
  final figures = decodedFigures(dance);
  if (figures == null || danced < 0) return null;
  var position = 0;
  for (final (index, figure) in figures.indexed) {
    final width = figure.isSequence && figure.subFigures.isNotEmpty
        ? figure.subFigures.length
        : 1;
    if (danced < position + width) return index;
    position += width;
  }
  return null;
}
