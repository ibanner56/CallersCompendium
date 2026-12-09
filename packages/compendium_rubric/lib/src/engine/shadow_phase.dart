import '../domain/formation.dart';
import '../geometry/geometry.dart';
import '../ops/operation.dart';
import '../ops/params.dart';
import 'result.dart';

/// The **shadows' grouping** reading of a figure naming shadows
/// (`docs/fundamentals.md` §10.15), for the readings `compile` retries after
/// a figure, or `null` when there is none or the reading is not on
/// ([withShadowPhaseKept]).
///
/// "Shadow", like "neighbour", can mean the shadow standing in this hands
/// four or the one a hands four along *(Hudson's notes on Another Slice of
/// Pinewoods, Hidebehind Reel and Petro Swing, 2026-12-09)*. Two readings
/// follow from that, and which applies is the agent's call:
///
/// - a figure that danced its shadows one band phase over and handed the
///   set back ([Operation.handsBackShadowPhase]) is read instead as leaving
///   the set in the shadows' grouping for the figures after it, as after Hidebehind Reel's shadow allemande, whose ladies chain is
///   in the hands fours starting at row 1;
/// - a `pass_through` naming shadows, which is descriptive and passes in the
///   current grouping, is read instead as danced one band phase over, and
///   the set stays there: Another Slice of Pinewoods passes its first
///   shadows (S1), not the second shadows it starred with. A flagged pass
///   through is not read: its change-over is the fold's.
///
/// [handed] is the set the figure was danced from and [state] the set it
/// left.
Formation? shadowPhaseReadingAfter(
  Operation operation,
  Formation handed,
  Formation state, {
  required bool flagged,
}) {
  if (!shadowPhaseKeptActive) return null;
  if (operation.dancerSets.contains(WhoSet.shadows)) {
    return operation.handsBackShadowPhase(handed)
        ? toggleBandPhase(state)
        : null;
  }
  // A flagged pass through's change-over is the fold's, which this reading
  // does not make, so only an unflagged one is read again.
  if (passesShadows(operation) && !flagged) {
    return switch (operation.apply(toggleBandPhase(handed))) {
      Ok(:final value) when value != state => value,
      _ => null,
    };
  }
  return null;
}

/// Whether [operation] is a `pass_through` along or across the set naming
/// shadows, which pairs nobody by it (its `who` is descriptive).
bool passesShadows(Operation operation) =>
    operation is PassThrough &&
    operation.who == WhoSet.shadows &&
    (operation.dir == Direction.along || operation.dir == Direction.across);

/// Whether [operation] has a shadows' grouping reading
/// ([shadowPhaseReadingAfter]).
bool namesShadows(Operation operation) =>
    operation.dancerSets.contains(WhoSet.shadows) || passesShadows(operation);
