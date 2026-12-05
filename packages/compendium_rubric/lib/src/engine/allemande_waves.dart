import '../domain/dancer.dart';
import '../domain/facing.dart';
import '../domain/formation.dart';
import '../geometry/geometry.dart';
import '../domain/position.dart';
import '../ops/operation.dart';
import '../ops/params.dart';
import '../ops/transforms.dart';
import 'result.dart';

/// The set an allemande may have left in short waves, for the retries the
/// compiler makes (see [waveReadingAfter], which also reads a shoulder round
/// and a hey) when the figure straight after it refuses, or when the
/// whole dance lands somewhere other than its expected end
/// (`docs/fundamentals.md` §8.5.8, user-ruled 2026-11-24).
///
/// [handed] is the set [allemande] was danced from and [state] the set it
/// left. Null when there is no wave reading to try:
///
/// - an allemande **in the centre**, every turning pair having started one on
///   each side of the set and finishing in one band, moves each of those
///   dancers one column in, so the pair stands as the centre of a short
///   wave. A pair that finishes in one row is read the same way (user-ruled
///   2026-11-25), a pair whose step in would land on another dancer (a line
///   of four) has no reading, and a pair a change-over sent out to an end is
///   left where it is;
/// - an allemande **on the side**, every turning pair having started on one
///   side line, sets every complete hands four's columns as
///   `form_short_waves` would with that outside hand, so a neighbour
///   allemande right forms the wave whose centre joins left.
///
/// In the centre case each dancer keeps their row and marks, and only
/// columns and facing change: the turning pairs step in, and every band's top
/// row faces down and bottom row up, as a short wave stands (§8.5.1). The
/// side case takes the positions and facings `form_short_waves` gives
/// outright. A quarter or three-quarter allemande already lands in a wave and
/// is not read again, and a set whose turning pairs are some across and some
/// along, or whose centre turners are not on the side lines, has no reading.
Formation? allemandeWaveReading(
  Formation handed,
  Formation state,
  Allemande allemande,
) => _turnWaveReading(
  handed,
  state,
  who: allemande.who,
  hand: allemande.hand,
  turn: allemande.turn,
);

/// The short-wave reading of the set [state] that [operation], danced from
/// [handed], left, for the compiler's retry (`docs/fundamentals.md` §8.5.8);
/// `null` when the figure has none.
///
/// - an `allemande` is read by [allemandeWaveReading];
/// - a `shoulder_round` the same way, its [ShoulderRound.shoulder] in the
///   place of the allemande's hand *(Hudson's note on New Suspect Reel,
///   2026-11-25: the Robins' right shoulder round 1 can end with them as the
///   centre of a short wave)*;
/// - a `hey` whose last pass is read as a centre pass
///   ([HeyForFour.shortWaveEnding]) stands the pair who made it as the centre
///   of a short wave, as the centre case of an allemande does *(Hudson's note
///   on The Two Gypsies, 2026-11-25)*; a full hey that opens in the centre
///   and so ends on the sides stands the pair in its inner places there
///   instead *(agent's call, 2026-12-03)*.
Formation? waveReadingAfter(
  Operation operation,
  Formation handed,
  Formation state,
) => switch (operation) {
  final Allemande allemande => allemandeWaveReading(handed, state, allemande),
  final ShoulderRound round => _turnWaveReading(
    handed,
    state,
    who: round.who,
    hand: round.shoulder,
    turn: round.turn,
  ),
  final HeyForFour hey => _heyWaveReading(hey, handed, state),
  _ => null,
};

Formation? _turnWaveReading(
  Formation handed,
  Formation state, {
  required WhoSet who,
  required Hand hand,
  required double turn,
}) {
  if (rotationAmountOf(turn).landsInWave) return null;
  // Read from the set as the turn itself saw it: a whole or half turn
  // settles any wave offsets first (§8.5.4), and a pair in a wave's offset
  // columns would otherwise read as across the set (from review).
  final settled = normalizeWaveOffsets(handed);
  final pairs = whoPairsInSet(settled, who);
  if (pairs.isEmpty) return null;
  // Across or along is read from where the pairs stood when they started: a
  // flagged allemande's change-over may have crossed the end couples since.
  Position before(DancerId id) => settled.stateOf(id).position;
  final across = pairs.every(
    (pair) => before(pair.a).col != before(pair.b).col,
  );
  final along = pairs.every((pair) => before(pair.a).col == before(pair.b).col);
  if (across) return _centreReading(state, pairs);
  if (along) {
    final changes = <DancerId, DancerState>{};
    final wave = FormShortWaves(
      centerHand: hand == Hand.right ? Hand.left : Hand.right,
      center: null,
      sides: null,
    ).perform(state);
    if (wave case Ok(:final value)) {
      for (final entry in value.dancers.entries) {
        final dancer = state.stateOf(entry.key);
        if (dancer.position == entry.value.position &&
            dancer.facing == entry.value.facing) {
          continue;
        }
        changes[entry.key] = dancer.copyWith(
          position: entry.value.position,
          facing: entry.value.facing,
        );
      }
      return changes.isEmpty ? null : state.withUpdates(changes);
    }
    return null;
  }
  return null;
}

/// [state] with each pair of [pairs] stepped one column in from the side
/// lines, as the centre of a short wave, and every band's top row facing Down
/// and bottom row Up (§8.5.1); `null` when there is no such reading. A pair a
/// change-over sent out to an end is left where it is.
Formation? _centreReading(Formation state, List<DancerPair> pairs) {
  const east = kColumnCount - 1;
  final changes = <DancerId, DancerState>{};
  final bands = handsFourBands(state);
  final active = {
    for (final band in bands) ...[band.topRow, band.bottomRow],
  };
  for (final pair in pairs) {
    final a = state.stateOf(pair.a).position;
    final b = state.stateOf(pair.b).position;
    // A pair a change-over sent out to an end is waiting, not in a wave.
    if (!active.contains(a.row) || !active.contains(b.row)) continue;
    // Two in different bands are no one wave's centre. Two who finish in
    // one row, such as partners after an allemande 1½, are read the same
    // way: the reading is only a retry, kept when the dance compiles from
    // it (user-ruled 2026-11-25).
    if (handsFourBandContaining(state, a.row) !=
        handsFourBandContaining(state, b.row)) {
      return null;
    }
    for (final id in [pair.a, pair.b]) {
      final dancer = state.stateOf(id);
      final at = dancer.position.col;
      if (at != 0 && at != east) return null;
      final target = Position(dancer.position.row, at == 0 ? 1 : east - 1);
      // A line of four already holds the cell the pair would step into, so
      // the pair has nowhere to stand as a wave's centre (from review).
      if (state.dancerAt(target) != null) return null;
      changes[id] = dancer.copyWith(position: target);
    }
  }
  if (changes.isEmpty) return null;
  // A wave faces its top row down and its bottom row up (§8.5.1).
  for (final band in bands) {
    for (final (row, facing) in [
      (band.topRow, Facing.down),
      (band.bottomRow, Facing.up),
    ]) {
      for (final id in state.dancersInRow(row)) {
        final current = changes[id] ?? state.stateOf(id);
        changes[id] = current.copyWith(facing: facing);
      }
    }
  }
  return state.withUpdates(changes);
}

/// The reading of a `hey` ([HeyForFour.shortWaveEnding]), or `null` when the
/// fold did more to the set than the hey itself, as when the hey is the
/// progression and the end couples changed over: the reading is taken from
/// the hey's own passes, and would drop that *(user-ruled 2026-12-02)*.
Formation? _heyWaveReading(HeyForFour hey, Formation handed, Formation state) {
  // A hey settles wave offsets before it weaves (§8.5.4), so it is compared
  // and read from the settled set (from review).
  final settled = normalizeWaveOffsets(handed);
  if (hey.perform(settled).valueOrNull != state) return null;
  final ending = hey.shortWaveEnding(settled);
  if (ending == null) return null;
  return _centreReading(ending.state, ending.centres);
}

/// The set a `pass_through` along the set from short waves left
/// ([PassThrough.keepsWaveOffsetsIn]), read with every dancer settled on
/// the side lines instead, as a pass through from any other set leaves it;
/// `null` for any other figure or set. Walking forward out of a wave leaves
/// each dancer on a diagonal with the couple beyond, which reads as either a
/// short wave with them or facing them from the side lines *(agent's call,
/// 2026-12-04: the short waves are tried first, as Hudson's note on
/// Serendipity reads them; the side lines answer an allemande ¾ that sends
/// the larks into the centre, as in Singing Fishes)*.
Formation? settledReadingAfter(
  Operation operation,
  Formation handed,
  Formation state,
) {
  if (operation is! PassThrough || !operation.keepsWaveOffsetsIn(handed)) {
    return null;
  }
  final settled = normalizeWaveOffsets(state, alsoOutsideBands: true);
  return settled == state ? null : settled;
}

/// PROTOTYPE (Hudson's question, 2026-12-05): a role allemande of 1 or 1½
/// danced in the centre (the pair started one on each side of the set)
/// always ends in a short wave, the allemanding role in the centre and the
/// centre joining the allemande's hand, placed as `form_short_waves` would
/// place it (rows traded by §8.5.10 when needed). `null` when the rule does
/// not apply or the wave cannot form.
Formation? centreAllemandeShortWave(
  Formation handed,
  Formation state,
  Allemande allemande,
) {
  if (const bool.fromEnvironment('NO_CENTRE_WAVE')) return null;
  final who = allemande.who;
  const allRoles = bool.fromEnvironment('CENTRE_WAVE_ANY_WHO');
  if (!allRoles && who != WhoSet.role1s && who != WhoSet.role2s) return null;
  if (allemande.turn != 1.0 && allemande.turn != 1.5) return null;
  final settled = normalizeWaveOffsets(handed);
  final pairs = whoPairsInSet(settled, who);
  if (pairs.isEmpty) return null;
  Position before(DancerId id) => settled.stateOf(id).position;
  if (!pairs.every((pair) => before(pair.a).col != before(pair.b).col)) {
    return null;
  }
  final wave = FormShortWaves(
    centerHand: allemande.hand,
    center: who,
    sides: null,
    tradeRows: !bool.fromEnvironment('CENTRE_WAVE_NO_TRADE'),
  ).perform(state);
  return switch (wave) {
    Ok(:final value) => value,
    _ => null,
  };
}
