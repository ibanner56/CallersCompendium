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

/// A dancer's place and facing as a point and a direction about the middle
/// of their hands four: x east of c2, y north of the band's middle (its
/// top row at ½, its bottom row at -½).
typedef _BandPoint = ({double x, double y, double dx, double dy});

/// [point] turned a quarter [quarters] times about the middle of its hands
/// four, clockwise or not. A dancer starting in a band row (y = ±½) lands
/// half a cell either side of c2 after an odd number of quarters, so the
/// line down the centre is reached when the four land at different y.
_BandPoint _turnedQuarters(_BandPoint point, int quarters, bool clockwise) {
  var p = point;
  for (var i = 0; i < quarters; i++) {
    p = clockwise
        ? (x: p.y, y: -p.x, dx: p.dy, dy: -p.dx)
        : (x: -p.y, y: p.x, dx: -p.dy, dy: p.dx);
  }
  return p;
}

/// The facing of the direction ([dx], [dy]); `null` when it is not one of
/// the four.
Facing? _waveFacingOf(double dx, double dy) => switch ((dx, dy)) {
  (0, 1) => Facing.up,
  (0, -1) => Facing.down,
  (1, 0) => Facing.acrossEast,
  (-1, 0) => Facing.acrossWest,
  _ => null,
};

/// The direction of [facing]; `null` when it is not along or across.
(double, double)? _waveDirectionOf(Facing facing) => switch (facing) {
  Facing.up => (0, 1),
  Facing.down => (0, -1),
  Facing.acrossEast => (1, 0),
  Facing.acrossWest => (-1, 0),
  Facing.flexible => null,
};

/// The way an orbiter faces where their orbit leaves them: along the way
/// they were walking round. Clockwise, that is east at the north end of the
/// line down the centre and west at its south end; up on the west side line
/// and down on the east one. *(Agent's call, from Hudson's grids for Spin
/// Your Top and New Be Do Be Do, 2026-12-09, where the orbiters end so
/// however they started.)*
Facing _orbitFacing({required bool clockwise, bool? north, bool? west}) {
  if (north != null) {
    return north == clockwise ? Facing.acrossEast : Facing.acrossWest;
  }
  return west! == clockwise ? Facing.up : Facing.down;
}

/// The set after a `meanwhile` of one role's allemande three quarters and
/// the other role's orbit a quarter the other way round turns each hands
/// four into the long wave down the centre (§8.5.17); `null` when [parts]
/// are not those two or the set does not stand so.
///
/// Each band's turning pair stands one in each of its rows, the two the
/// same distance either side of c2, and so does its orbiting pair, nobody
/// waiting out. The turners go three quarters round the middle of the
/// hands four and the orbiters a quarter the other way: each dancer is
/// turned about that middle as a rigid wheel would turn them, and the four
/// must land on the line down the centre, the turners in its middle and
/// the orbiters at its ends. The turners face as the wheel turned them; the
/// orbiters face the way they were walking ([_orbitFacing]). They are then drawn in the
/// wave line's cells, north first. *(Agent's call, from Hudson's grids for
/// Spin Your Top, 2026-12-09, where the robins' left-hand allemande turns
/// counterclockwise while the larks orbit clockwise; the other hand is the
/// same move turned the other way, which his grids do not show.)*
Formation? waveLineQuarterEntry(Formation formation, List<Operation> parts) {
  if (parts.length != 2) return null;
  final allemande = parts.whereType<Allemande>().firstOrNull;
  final orbit = parts.whereType<Orbit>().firstOrNull;
  if (allemande == null || orbit == null) return null;
  if (allemande.amongNeighbours != null) return null;
  if (rotationAmountOf(allemande.turn) != RotationAmount.threeQuarter ||
      rotationAmountOf(orbit.amount) != RotationAmount.quarter) {
    return null;
  }
  final turning = _roleOf(allemande.who);
  final orbiting = _roleOf(orbit.who);
  if (turning == null || orbiting == null || turning == orbiting) return null;
  // A right hand turns clockwise, so its orbit goes counterclockwise.
  final turnsClockwise = allemande.hand == Hand.right;
  if ((orbit.turn == SpinDirection.clockwise) == turnsClockwise) return null;
  final rows = _waveLineRows(formation);
  if (rows == null || formation.rowCount == 0) return null;
  final changes = <DancerId, DancerState>{};
  for (final band in handsFourBands(formation)) {
    final landed = <(DancerId, _BandPoint, bool)>[];
    for (final (row, y) in [(band.topRow, 0.5), (band.bottomRow, -0.5)]) {
      final ids = formation.dancersInRow(row).toList();
      if (ids.length != 2) return null;
      final roles = {for (final id in ids) id.role};
      if (!roles.containsAll({turning, orbiting})) return null;
      for (final id in ids) {
        final state = formation.stateOf(id);
        if (state.waitingOut) return null;
        final direction = _waveDirectionOf(state.facing);
        if (direction == null) return null;
        final turner = id.role == turning;
        // Everyone starts in the short waves facing along the set, as both
        // of Hudson's grids drew it.
        if (!state.facing.isAlongHall) return null;
        final point = (
          x: (state.col - 2).toDouble(),
          y: y,
          dx: direction.$1,
          dy: direction.$2,
        );
        landed.add((
          id,
          turner
              ? _turnedQuarters(point, 3, turnsClockwise)
              : _turnedQuarters(point, 1, !turnsClockwise),
          turner,
        ));
      }
    }
    // Each pair turns about the middle of the hands four: its two stand
    // the same distance either side of c2, facing each other's way back:
    // the turners face each other, and so do the orbiters.
    for (final turner in [true, false]) {
      final pair = [
        for (final (_, point, isTurner) in landed)
          if (isTurner == turner) point,
      ];
      if (pair[0].x != -pair[1].x || pair[0].y != -pair[1].y) return null;
      if (pair[0].dx != -pair[1].dx || pair[0].dy != -pair[1].dy) return null;
    }
    // Four different places along the line: two landing level would stand
    // side by side across the set, not in it.
    if ({for (final (_, point, _) in landed) point.y}.length != 4) return null;
    landed.sort((a, b) => b.$2.y.compareTo(a.$2.y));
    // On the line down the centre, the turners in its middle, all across.
    final order = [for (final (_, _, isTurner) in landed) isTurner];
    if (order.join() != [false, true, true, false].join()) return null;
    final cells = [
      Position(band.topRow, 1),
      Position(band.topRow, 2),
      Position(band.bottomRow, 2),
      Position(band.bottomRow, 3),
    ];
    // The turners must end holding the allemande's hand: the northern one,
    // in the top row's c2, faces east holding right hands.
    final heldEast = (allemande.hand == Hand.right) == (landed[1].$2.dx == 1);
    if (!heldEast) return null;
    for (final (i, (id, point, isTurner)) in landed.indexed) {
      final facing = isTurner
          ? _waveFacingOf(point.dx, point.dy)
          : _orbitFacing(clockwise: !turnsClockwise, north: point.y > 0);
      if (facing == null || !facing.isAcross) return null;
      changes[id] = formation
          .stateOf(id)
          .copyWith(position: cells[i], facing: facing);
    }
  }
  final entered = formation.withUpdates(changes);
  return standsInWaveLine(entered) ? entered : null;
}

/// The one role's allemande three quarters and the other's orbit a quarter
/// the other way round, as [parts] name them: the turning role, the
/// allemande's hand and whether it turns clockwise, and the orbiting role;
/// `null` when they are not.
({Role turning, Role orbiting, Hand hand, bool turnsClockwise})?
_quarterAndOrbit(List<Operation> parts) {
  if (parts.length != 2) return null;
  final allemande = parts.whereType<Allemande>().firstOrNull;
  final orbit = parts.whereType<Orbit>().firstOrNull;
  if (allemande == null || orbit == null) return null;
  if (allemande.amongNeighbours != null) return null;
  if (rotationAmountOf(allemande.turn) != RotationAmount.threeQuarter ||
      rotationAmountOf(orbit.amount) != RotationAmount.quarter) {
    return null;
  }
  final turning = _roleOf(allemande.who);
  final orbiting = _roleOf(orbit.who);
  if (turning == null || orbiting == null || turning == orbiting) return null;
  // A right hand turns clockwise, so its orbit goes counterclockwise.
  final turnsClockwise = allemande.hand == Hand.right;
  if ((orbit.turn == SpinDirection.clockwise) == turnsClockwise) return null;
  return (
    turning: turning,
    orbiting: orbiting,
    hand: allemande.hand,
    turnsClockwise: turnsClockwise,
  );
}

/// The set after the same `meanwhile` that turns each hands four into the
/// long wave down the centre ([waveLineQuarterEntry]) is danced again from
/// it, turning the four back out across the band (§8.5.17); `null` when
/// [parts] are not that meanwhile or the set does not stand in the wave
/// with the turning role in its middle, holding the allemande's hand.
///
/// The turners go three quarters more round the middle of the hands four
/// as a rigid wheel, so each lands one cell from c2 in a band row. Where a
/// turner stands in the line
/// east or west of the middle is read from their facing, as the wheel left
/// it: a turner facing west stands just east of it. Each orbiter goes on a
/// quarter round the outside to the side line, into the row of the turner
/// beside them in the line, facing the way they walk ([_orbitFacing]), and
/// each turner ends facing that orbiter, as Hudson drew them ready to swing.
/// It is danced from any wave line with the turning role in its middle,
/// whichever figure formed it; a figure other than a swing after it would
/// see the turners facing across on the side lines, which no grid shows.
/// *(Agent's call, from Hudson's grids for New Be Do Be Do, 2026-12-09.)*
Formation? waveLineQuarterExit(Formation formation, List<Operation> parts) {
  final quarter = _quarterAndOrbit(parts);
  if (quarter == null) return null;
  final rowPairs = _waveLineRowPairs(formation);
  if (rowPairs == null) return null;
  final changes = <DancerId, DancerState>{};
  for (final band in handsFourBands(formation)) {
    final (northEnd, northMiddle) = rowPairs[band.topRow];
    final (southMiddle, southEnd) = rowPairs[band.bottomRow];
    if (northMiddle.role != quarter.turning ||
        southMiddle.role != quarter.turning ||
        northEnd.role != quarter.orbiting ||
        southEnd.role != quarter.orbiting) {
      return null;
    }
    // The northern turner faces east holding right hands.
    final northFacing = formation.stateOf(northMiddle).facing;
    if ((northFacing == Facing.acrossEast) != (quarter.hand == Hand.right)) {
      return null;
    }
    // The two turners hold hands across the middle, facing opposite ways.
    if (formation.stateOf(southMiddle).facing != northFacing.reversed) {
      return null;
    }
    Position? cellOf(_BandPoint point) {
      if (point.y.abs() != 0.5) return null;
      return Position(
        point.y > 0 ? band.topRow : band.bottomRow,
        (point.x + 2).round(),
      );
    }

    for (final (middle, end, y) in [
      (northMiddle, northEnd, 1.0),
      (southMiddle, southEnd, -1.0),
    ]) {
      final direction = _waveDirectionOf(formation.stateOf(middle).facing)!;
      final x = -0.5 * direction.$1;
      final turned = _turnedQuarters(
        (x: x, y: y, dx: direction.$1, dy: direction.$2),
        3,
        quarter.turnsClockwise,
      );
      final orbited = _turnedQuarters(
        (x: x, y: 2 * y, dx: 0, dy: 0),
        1,
        !quarter.turnsClockwise,
      );
      final turnerCell = cellOf(turned);
      final orbiterCell = cellOf(orbited);
      if (turnerCell == null || orbiterCell == null) return null;
      if (turnerCell.row != orbiterCell.row) return null;
      // The turner ends facing the orbiter beside them in the row.
      final turnerFacing = orbiterCell.col < turnerCell.col
          ? Facing.acrossWest
          : Facing.acrossEast;
      changes[middle] = formation
          .stateOf(middle)
          .copyWith(position: turnerCell, facing: turnerFacing);
      changes[end] = formation
          .stateOf(end)
          .copyWith(
            position: orbiterCell,
            facing: _orbitFacing(
              clockwise: !quarter.turnsClockwise,
              west: orbited.x < 0,
            ),
          );
    }
  }
  final out = formation.withUpdates(changes);
  final cells = {for (final state in out.dancers.values) state.position};
  return cells.length == out.dancers.length ? out : null;
}

/// The set after a right and left through danced from the long wave down
/// the centre (§8.5.17); `null` when the set does not stand in it with each
/// row's pair holding right hands (its northern dancer facing east).
///
/// Every dancer pulls by the row-mate holding their right hand, out to the
/// side they face, whoever the line's pairs are (partners in the wave a
/// partner allemande ¾ leaves, larks and robins in Spin Your Top's), and each side's two courtesy-turn as a couple to face
/// back in: the two of a side wheel round, so the one that was further
/// north along the line ends in the band's bottom row. The band's rows
/// trade: the top row's middle dancer ends in the bottom row's c0 or c4,
/// and the bottom row's middle dancer in the top row's. *(Agent's call,
/// from Hudson's grids for Spin Your Top, 2026-12-09.)*
Formation? rightLeftThroughOutOfWaveLine(Formation formation) {
  final rowPairs = _waveLineRowPairs(formation);
  if (rowPairs == null) return null;
  final changes = <DancerId, DancerState>{};
  for (final band in handsFourBands(formation)) {
    final (topNorth, topSouth) = rowPairs[band.topRow];
    final (bottomNorth, bottomSouth) = rowPairs[band.bottomRow];
    if (formation.stateOf(topNorth).facing != Facing.acrossEast ||
        formation.stateOf(bottomNorth).facing != Facing.acrossEast) {
      return null;
    }
    // North to south along the line, each walks out to the side they face;
    // the wheel puts the northern one of each side in the bottom row.
    for (final (north, south, col, facing) in [
      (topNorth, bottomNorth, kColumnCount - 1, Facing.acrossWest),
      (topSouth, bottomSouth, 0, Facing.acrossEast),
    ]) {
      changes[north] = formation
          .stateOf(north)
          .copyWith(position: Position(band.bottomRow, col), facing: facing);
      changes[south] = formation
          .stateOf(south)
          .copyWith(position: Position(band.topRow, col), facing: facing);
    }
  }
  return formation.withUpdates(changes);
}
