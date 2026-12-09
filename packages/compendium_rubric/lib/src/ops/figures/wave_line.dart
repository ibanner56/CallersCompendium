part of '../operation.dart';

/// The long wave down the centre that an odd-quarter turn of pairs standing
/// across the set leaves (`docs/fundamentals.md` §8.5.17), drawn compressed
/// into the five-column grid as Hudson drew it on the Wave Turns sheet
/// (2026-12-08, Pinehurst Road and Blue Persuasion). Each row's pair stands
/// alone in it, side by side, the dancer nearer the top of the set on the
/// left: in c1 and c2 in a band's top row, in c2 and c3 in its bottom row,
/// so the two dancers in the middle of each band's four both stand in c2.
/// The two of a pair face opposite ways across the set, east for the
/// northern dancer of a right-hand pair, west of a left-hand one.
/// *(Hudson chose the compressed drawing; reading the order along the line
/// from the turn's rotation, and so which pair ends in the middle of the
/// band, is the agent's call: it puts in the middle the role each dance then
/// turns there.)*

/// Whether a row is its hands four band's top row, for every row of
/// [formation]; `null` when some row stands outside every band.
Map<int, bool>? _waveLineRows(Formation formation) {
  final rows = <int, bool>{};
  for (final band in handsFourBands(formation)) {
    rows[band.topRow] = true;
    rows[band.bottomRow] = false;
  }
  for (var row = 0; row < formation.rowCount; row++) {
    if (!rows.containsKey(row)) return null;
  }
  return rows;
}

/// The cells of the wave line in a band's top or bottom row, left first.
(int, int) _waveLineCells({required bool top}) => top ? (1, 2) : (2, 3);

/// The two dancers of each row of the wave line, the northern (left) first;
/// `null` when [formation] does not stand in it. No dancer waits out, every
/// row is in a band and holds exactly its two, and the two face opposite
/// ways across the set.
List<(DancerId, DancerId)>? _waveLineRowPairs(Formation formation) {
  final rows = _waveLineRows(formation);
  if (rows == null || formation.rowCount == 0) return null;
  final pairs = <(DancerId, DancerId)>[];
  for (var row = 0; row < formation.rowCount; row++) {
    if (formation.dancersInRow(row).length != 2) return null;
    final (left, right) = _waveLineCells(top: rows[row]!);
    final north = formation.dancerAt(Position(row, left));
    final south = formation.dancerAt(Position(row, right));
    if (north == null || south == null) return null;
    final sn = formation.stateOf(north);
    final ss = formation.stateOf(south);
    if (sn.waitingOut || ss.waitingOut) return null;
    if (!sn.facing.isAcross || ss.facing != sn.facing.reversed) return null;
    pairs.add((north, south));
  }
  return pairs;
}

/// Whether [formation] stands in the long wave down the centre (§8.5.17).
bool standsInWaveLine(Formation formation) =>
    _waveLineRowPairs(formation) != null;

bool _samePair(DancerPair pair, DancerId a, DancerId b) =>
    (pair.a == a && pair.b == b) || (pair.a == b && pair.b == a);

/// The set after the pairs of [pairs], one standing alone across each row of
/// the set (one dancer in c0, the other in c4), turn by [hand] an odd number
/// of quarters into the long wave down the centre (§8.5.17); `null` when the
/// set does not stand so.
///
/// The rotation decides who ends nearer the top of the set, as it does for
/// a single pair's landing in the centre column
/// ([quarterTurnAcrossIntoCentre]): clockwise, a right hand's quarter,
/// carries the eastern dancer south.
Formation? turnIntoWaveLine(
  Formation formation,
  List<DancerPair> pairs, {
  required Hand hand,
  required bool threeQuarters,
}) {
  final rows = _waveLineRows(formation);
  if (rows == null || pairs.length != formation.rowCount) return null;
  final eastGoesSouth = (hand == Hand.right) != threeQuarters;
  final northFacing = hand == Hand.right
      ? Facing.acrossEast
      : Facing.acrossWest;
  final changes = <DancerId, DancerState>{};
  for (var row = 0; row < formation.rowCount; row++) {
    if (formation.dancersInRow(row).length != 2) return null;
    final west = formation.dancerAt(Position(row, 0));
    final east = formation.dancerAt(Position(row, kColumnCount - 1));
    if (west == null || east == null) return null;
    if (!pairs.any((pair) => _samePair(pair, west, east))) return null;
    if (formation.stateOf(west).waitingOut ||
        formation.stateOf(east).waitingOut) {
      return null;
    }
    final (north, south) = eastGoesSouth ? (west, east) : (east, west);
    final (left, right) = _waveLineCells(top: rows[row]!);
    changes[north] = formation
        .stateOf(north)
        .copyWith(position: Position(row, left), facing: northFacing);
    changes[south] = formation
        .stateOf(south)
        .copyWith(position: Position(row, right), facing: northFacing.reversed);
  }
  return formation.withUpdates(changes);
}

/// The set after each row's pair of the long wave down the centre, every one
/// of [pairs] and holding [hand], turns an odd number of quarters out of it,
/// ending across the set in its own row, facing each other (§8.5.17);
/// `null` when the set does not stand so.
///
/// Clockwise, a right hand's quarter carries the northern dancer east, and
/// three quarters west.
Formation? turnOutOfWaveLine(
  Formation formation,
  List<DancerPair> pairs, {
  required Hand hand,
  required bool threeQuarters,
}) {
  final rowPairs = _waveLineRowPairs(formation);
  if (rowPairs == null || pairs.length != rowPairs.length) return null;
  final northGoesEast = (hand == Hand.right) != threeQuarters;
  final held = hand == Hand.right ? Facing.acrossEast : Facing.acrossWest;
  final changes = <DancerId, DancerState>{};
  for (final (row, (north, south)) in rowPairs.indexed) {
    if (!pairs.any((pair) => _samePair(pair, north, south))) return null;
    if (formation.stateOf(north).facing != held) return null;
    final (east, west) = northGoesEast ? (north, south) : (south, north);
    changes[west] = formation
        .stateOf(west)
        .copyWith(position: Position(row, 0), facing: Facing.acrossEast);
    changes[east] = formation
        .stateOf(east)
        .copyWith(
          position: Position(row, kColumnCount - 1),
          facing: Facing.acrossWest,
        );
  }
  return formation.withUpdates(changes);
}

/// The set after a `meanwhile` of one role's allemande a half or one and a
/// half and the other role's orbit a half, danced in the long wave down the
/// centre (§8.5.17); `null` when [parts] are not those two or the set does
/// not stand so.
///
/// The turning role stands in the middle of each band's four (both in c2),
/// holding the allemande's hand, and the orbiting role at its ends (c1 of
/// the top row, c3 of the bottom). Each pair trades places, so the band's
/// two rows trade their dancers cell for cell, and everyone faces the other
/// way. *(Agent's call, from Hudson's grids for Pinehurst Road.)*
Formation? waveLineCentreTrade(Formation formation, List<Operation> parts) {
  if (parts.length != 2) return null;
  final allemande = parts.whereType<Allemande>().firstOrNull;
  final orbit = parts.whereType<Orbit>().firstOrNull;
  if (allemande == null || orbit == null) return null;
  if (allemande.amongNeighbours != null) return null;
  final amount = rotationAmountOf(allemande.turn);
  if (amount != RotationAmount.half) return null;
  if (rotationAmountOf(orbit.amount) != RotationAmount.half) return null;
  final turning = _roleOf(allemande.who);
  final orbiting = _roleOf(orbit.who);
  if (turning == null || orbiting == null || turning == orbiting) return null;
  final rowPairs = _waveLineRowPairs(formation);
  if (rowPairs == null) return null;
  final held = allemande.hand == Hand.right
      ? Facing.acrossEast
      : Facing.acrossWest;
  final changes = <DancerId, DancerState>{};
  for (final band in handsFourBands(formation)) {
    final (topEnd, topMiddle) = rowPairs[band.topRow];
    final (bottomMiddle, bottomEnd) = rowPairs[band.bottomRow];
    if (topMiddle.role != turning || bottomMiddle.role != turning) return null;
    if (topEnd.role != orbiting || bottomEnd.role != orbiting) return null;
    // The northern dancer of the turning pair faces east holding right hands.
    if (formation.stateOf(topMiddle).facing != held) return null;
    void trade(DancerId from, DancerId to) {
      final state = formation.stateOf(from);
      changes[from] = state.copyWith(
        position: formation.stateOf(to).position,
        facing: state.facing.reversed,
      );
    }

    trade(topMiddle, bottomMiddle);
    trade(bottomMiddle, topMiddle);
    trade(topEnd, bottomEnd);
    trade(bottomEnd, topEnd);
  }
  return formation.withUpdates(changes);
}
