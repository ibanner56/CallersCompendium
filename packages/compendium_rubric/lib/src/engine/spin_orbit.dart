import '../domain/formation.dart';
import '../ops/operation.dart';

/// The **Spin Orbit Decoupler**'s reading of a same-role swing danced in the
/// centre of the set (`Swing.centrePairs`): the same set [swing] left, but
/// with the two of each swinging pair trading the places they would
/// otherwise return to *(Hudson, 2026-12-03: "a new recovery tool ... which
/// retries failing dances by flipping which dancer ends on which side of a
/// swing in the center")*. For a pair from opposite sides that is ending on
/// the other side; for a pair from one side it trades their rows along it
/// (the agent's call; no Caller's Box dance compiles that way).
///
/// [handed] is the set the swing was danced from and [state] the set it
/// left. Null when [swing] is not a swing, was not danced in the centre, or
/// the fold moved the set on beyond the swing itself (a flagged swing's
/// change-over), so there is nothing to flip *(agent's call, as for the
/// short-wave readings, `docs/fundamentals.md` §8.5.8)*.
Formation? spinOrbitReadingAfter(
  Operation swing,
  Formation handed,
  Formation state,
) {
  if (swing is! Swing) return null;
  final pairs = swing.centrePairs(handed);
  if (pairs == null) return null;
  // `apply`, not `perform`: the fold dances the swing from the settled set,
  // so a wave's offsets in [handed] must not hide the reading.
  if (swing.apply(handed).valueOrNull != state) return null;
  return state.withUpdates({
    for (final pair in pairs) ...{
      pair.a: state
          .stateOf(pair.a)
          .copyWith(position: state.stateOf(pair.b).position),
      pair.b: state
          .stateOf(pair.b)
          .copyWith(position: state.stateOf(pair.a).position),
    },
  });
}
