part of '../operation.dart';

/// The Celtic knot (`docs/fundamentals.md` §8.5.18): a `meanwhile` of one
/// role's `shoulder_round` three quarters and the other role's `orbit` a
/// quarter the other way round, with a partner `pass_by` between quarters.
/// Each quarter leaves every band's four in one line through the centre of
/// its hands four, the turners in the middle and the orbiters at its ends,
/// and the line turns a quarter each time, down the set and then across it.
///
/// Drawn compressed into the five-column grid as Hudson drew it on the Wave
/// Turns sheet (2026-12-08, Knit the Knot, MacNugget's Reel and Winter in
/// the Highlands):
///
/// - **Down the set** (the line along the set): each row holds one turner
///   in c2 and the orbiter facing it in the row's outer cell, c1 of the top
///   row and c3 of the bottom for a left shoulder, mirrored for a right.
/// - **Across the set**: the four take c0, c1, c3 and c4, the orbiters at
///   the walls and the turners inside, c0 and c3 facing east and c1 and c4
///   west. For a left shoulder c1 and c4 are in the top row; for a right
///   one c0 and c3.
///
/// Every right-shoulder move is the mirror image of the left-shoulder one,
/// columns and facings both, so the knot turns the same either way round
/// as danced *(Hudson ruled 2026-12-09: the right-shoulder line across is
/// the mirror image of the left one, though he first drew Knit the Knot's
/// in the left one's cells)*. *(Hudson chose the compressed drawing; the
/// moves are the agent's reading of his grids for Knit the Knot, MacNugget's
/// Reel and Winter in the Highlands. The quarter from the line across back
/// down the set, which no left-shoulder grid shows, follows the line on
/// round the way it turned.)*

/// The two parts of a knot quarter: the turning role, its shoulder, and the
/// orbiting role; `null` when [parts] are not one role's shoulder round
/// three quarters and the other role's orbit a quarter the other way round.
({Role turning, Hand shoulder})? _knotQuarter(List<Operation> parts) {
  if (parts.length != 2) return null;
  final round = parts.whereType<ShoulderRound>().firstOrNull;
  final orbit = parts.whereType<Orbit>().firstOrNull;
  if (round == null || orbit == null) return null;
  if (round.turn != 0.75 || orbit.amount != 0.25) return null;
  final turning = _roleOf(round.who);
  final orbiting = _roleOf(orbit.who);
  if (turning == null || orbiting == null || turning == orbiting) return null;
  // A right shoulder turns clockwise, so its orbit goes counterclockwise.
  final against = round.shoulder == Hand.right
      ? SpinDirection.counterclockwise
      : SpinDirection.clockwise;
  if (orbit.turn != against) return null;
  return (turning: turning, shoulder: round.shoulder);
}

/// The two dancers of [row], west first, when it holds exactly two who are
/// in the set; `null` otherwise.
(DancerId, DancerId)? _knotRowPair(Formation formation, int row) {
  final ids = formation.dancersInRow(row).toList();
  if (ids.length != 2) return null;
  if (ids.any((id) => formation.stateOf(id).waitingOut)) return null;
  ids.sort(
    (a, b) => formation.stateOf(a).col.compareTo(formation.stateOf(b).col),
  );
  return (ids[0], ids[1]);
}

/// The bands of [formation], when every dancer in the set stands in one and
/// there is at least one; `null` otherwise.
List<Band>? _knotBands(Formation formation) {
  final bands = handsFourBands(formation).toList();
  if (bands.isEmpty) return null;
  final banded = {
    for (final band in bands) ...[band.topRow, band.bottomRow],
  };
  for (final MapEntry(key: _, value: state) in formation.dancers.entries) {
    if (!state.waitingOut && !banded.contains(state.row)) return null;
  }
  return bands;
}

/// The outer cell of a row of the line down the set.
int _knotOuterCell({required bool top, required Hand shoulder}) =>
    (top == (shoulder == Hand.left)) ? 1 : 3;

/// Whether the cells c0, c1, c3 and c4 of the line across the set are in the
/// top row, for [shoulder].
bool _knotAcrossTop(int col, Hand shoulder) =>
    shoulder == Hand.left ? (col == 1 || col == 4) : (col == 0 || col == 3);

Facing _knotAcrossFacing(int col) =>
    col == 0 || col == 3 ? Facing.acrossEast : Facing.acrossWest;

Facing _toward(int from, int to) =>
    to > from ? Facing.acrossEast : Facing.acrossWest;

/// The line down the set of one band: (top outer, top middle, bottom middle,
/// bottom outer), when its rows stand so for [shoulder]; `null` otherwise.
(DancerId, DancerId, DancerId, DancerId)? _knotLineDown(
  Formation formation,
  Band band,
  Hand shoulder,
) {
  final top = _knotRowPair(formation, band.topRow);
  final bottom = _knotRowPair(formation, band.bottomRow);
  if (top == null || bottom == null) return null;
  DancerId? at(int row, int col) => formation.dancerAt(Position(row, col));
  final topOuter = at(
    band.topRow,
    _knotOuterCell(top: true, shoulder: shoulder),
  );
  final topMiddle = at(band.topRow, 2);
  final bottomMiddle = at(band.bottomRow, 2);
  final bottomOuter = at(
    band.bottomRow,
    _knotOuterCell(top: false, shoulder: shoulder),
  );
  if (topOuter == null ||
      topMiddle == null ||
      bottomMiddle == null ||
      bottomOuter == null) {
    return null;
  }
  return (topOuter, topMiddle, bottomMiddle, bottomOuter);
}

/// The line across the set of one band: the dancers in c0, c1, c3 and c4,
/// when its rows stand so for [shoulder]; `null` otherwise.
(DancerId, DancerId, DancerId, DancerId)? _knotLineAcross(
  Formation formation,
  Band band,
  Hand shoulder,
) {
  final top = _knotRowPair(formation, band.topRow);
  final bottom = _knotRowPair(formation, band.bottomRow);
  if (top == null || bottom == null) return null;
  final byCol = <int, DancerId>{};
  for (final (row, pair) in [(band.topRow, top), (band.bottomRow, bottom)]) {
    for (final id in [pair.$1, pair.$2]) {
      final col = formation.stateOf(id).col;
      if (col == 2) return null;
      if (_knotAcrossTop(col, shoulder) != (row == band.topRow)) return null;
      byCol[col] = id;
    }
  }
  if (byCol.length != 4) return null;
  return (byCol[0]!, byCol[1]!, byCol[3]!, byCol[4]!);
}

/// Whether the four of [line] face each other in pairs (`true`) or stand
/// back to back in them (`false`) along the line down the set; `null` when
/// neither.
bool? _lineDownFacing(
  Formation formation,
  (DancerId, DancerId, DancerId, DancerId) line,
) {
  final (topOuter, topMiddle, bottomMiddle, bottomOuter) = line;
  bool? pair(DancerId outer, DancerId middle) {
    final so = formation.stateOf(outer);
    final sm = formation.stateOf(middle);
    if (so.facing == _toward(so.col, sm.col) &&
        sm.facing == _toward(sm.col, so.col)) {
      return true;
    }
    if (so.facing == _toward(sm.col, so.col) &&
        sm.facing == _toward(so.col, sm.col)) {
      return false;
    }
    return null;
  }

  final top = pair(topOuter, topMiddle);
  final bottom = pair(bottomOuter, bottomMiddle);
  return top != null && top == bottom ? top : null;
}

/// As [_lineDownFacing], for the line across the set, whose pairs are the
/// two dancers of each side's half (c0 with c1, c3 with c4).
bool? _lineAcrossFacing(
  Formation formation,
  (DancerId, DancerId, DancerId, DancerId) line,
) {
  final (c0, c1, c3, c4) = line;
  final facings = [c0, c1, c3, c4].map((id) => formation.stateOf(id).facing);
  final facingEachOther = [
    Facing.acrossEast,
    Facing.acrossWest,
    Facing.acrossEast,
    Facing.acrossWest,
  ];
  final backToBack = [for (final f in facingEachOther) f.reversed];
  bool same(List<Facing> expected) {
    var i = 0;
    for (final facing in facings) {
      if (facing != expected[i++]) return false;
    }
    return true;
  }

  if (same(facingEachOther)) return true;
  if (same(backToBack)) return false;
  return null;
}

/// Which shoulder's drawing the set stands in, and whether in the line down
/// the set (`down`); `null` when it stands in neither line.
///
/// A set in the long wave down the centre (§8.5.17) is read as that wave,
/// never as the knot: a left-shoulder line down the set with no dancer
/// waiting out is drawn in the same cells and facings. *(Agent's call: the
/// wave came first, and its dances, Pinehurst Road and Blue Persuasion,
/// were lost when the knot read it.)*
({Hand shoulder, bool down})? _standsInKnot(Formation formation) {
  final bands = _knotBands(formation);
  if (bands == null || standsInWaveLine(formation)) return null;
  for (final shoulder in Hand.values) {
    if (bands.every((band) {
      final line = _knotLineDown(formation, band, shoulder);
      return line != null && _lineDownFacing(formation, line) != null;
    })) {
      return (shoulder: shoulder, down: true);
    }
    if (bands.every((band) {
      final line = _knotLineAcross(formation, band, shoulder);
      return line != null && _lineAcrossFacing(formation, line) != null;
    })) {
      return (shoulder: shoulder, down: false);
    }
  }
  return null;
}

/// Whether [formation] stands in a line of the Celtic knot (§8.5.18),
/// down the set or across it.
bool standsInCelticKnot(Formation formation) =>
    _standsInKnot(formation) != null;

/// Whether [formation] stands in the Celtic knot's line down the set, a
/// centre dancer in c2 (§8.5.18).
bool standsInCelticKnotDown(Formation formation) =>
    _standsInKnot(formation)?.down ?? false;

/// The set after one quarter of a Celtic knot ([parts] as [_knotQuarter]
/// reads them), from the sides, from the line down the set after a pass, or
/// from the line across it after a pass; `null` when [parts] are not a knot
/// quarter or the set stands in none of those.
Formation? celticKnotQuarter(Formation formation, List<Operation> parts) {
  final quarter = _knotQuarter(parts);
  if (quarter == null) return null;
  final bands = _knotBands(formation);
  if (bands == null) return null;
  final shoulder = quarter.shoulder;
  final turning = quarter.turning;
  final changes = <DancerId, DancerState>{};
  void place(DancerId id, int row, int col, Facing facing) {
    changes[id] = formation
        .stateOf(id)
        .copyWith(position: Position(row, col), facing: facing);
  }

  final standing = _standsInKnot(formation);
  for (final band in bands) {
    if (standing == null) {
      // From the sides: the turners keep their rows and meet in c2, each
      // facing the side it came from; each orbiter goes a quarter round into
      // the other row on its own side, facing in.
      final top = _knotRowPair(formation, band.topRow);
      final bottom = _knotRowPair(formation, band.bottomRow);
      if (top == null || bottom == null) return null;
      final cells = [
        top.$1,
        top.$2,
        bottom.$1,
        bottom.$2,
      ].map((id) => formation.stateOf(id).col).toList();
      if (cells[0] != 0 || cells[1] != 4 || cells[2] != 0 || cells[3] != 4) {
        return null;
      }
      final topTurner = [top.$1, top.$2].where((id) => id.role == turning);
      final bottomTurner = [
        bottom.$1,
        bottom.$2,
      ].where((id) => id.role == turning);
      if (topTurner.length != 1 || bottomTurner.length != 1) return null;
      final topTurnerEast = formation.stateOf(topTurner.single).col == 4;
      final bottomTurnerEast = formation.stateOf(bottomTurner.single).col == 4;
      // The turners stand on a diagonal, and the orbit carries the orbiter
      // below the top turner up into its row: the east one counterclockwise.
      if (topTurnerEast == bottomTurnerEast) return null;
      if (topTurnerEast != (shoulder == Hand.right)) return null;
      for (final (row, other, pair) in [
        (band.topRow, band.bottomRow, top),
        (band.bottomRow, band.topRow, bottom),
      ]) {
        for (final id in [pair.$1, pair.$2]) {
          final east = formation.stateOf(id).col == 4;
          if (id.role == turning) {
            place(id, row, 2, east ? Facing.acrossEast : Facing.acrossWest);
          } else {
            place(
              id,
              other,
              east ? 3 : 1,
              east ? Facing.acrossWest : Facing.acrossEast,
            );
          }
        }
      }
    } else if (standing.down) {
      // From the line down the set, after the pass: it turns a quarter to
      // lie across the set, the top row's two going east and the bottom
      // row's west for a left shoulder (mirrored for a right), the turners
      // inside.
      if (standing.shoulder != shoulder) return null;
      final line = _knotLineDown(formation, band, shoulder);
      if (line == null || _lineDownFacing(formation, line) != false) {
        return null;
      }
      final (topOuter, topMiddle, bottomMiddle, bottomOuter) = line;
      if (topMiddle.role != turning || bottomMiddle.role != turning) {
        return null;
      }
      if (topOuter.role == turning || bottomOuter.role == turning) return null;
      // The top row's two go east for a left shoulder, west for a right.
      int cell(int leftCol) => shoulder == Hand.left ? leftCol : 4 - leftCol;
      for (final (id, col) in [
        (topOuter, cell(4)),
        (topMiddle, cell(3)),
        (bottomMiddle, cell(1)),
        (bottomOuter, cell(0)),
      ]) {
        final row = _knotAcrossTop(col, shoulder)
            ? band.topRow
            : band.bottomRow;
        place(id, row, col, _knotAcrossFacing(col));
      }
    } else {
      // From the line across the set, after the pass: it turns a quarter to
      // lie down the set, the west half going to the top row for a left
      // shoulder and the east half for a right.
      if (standing.shoulder != shoulder) return null;
      final line = _knotLineAcross(formation, band, shoulder);
      if (line == null || _lineAcrossFacing(formation, line) != false) {
        return null;
      }
      final (c0, c1, c3, c4) = shoulder == Hand.left
          ? line
          : (line.$4, line.$3, line.$2, line.$1);
      if (c1.role != turning || c3.role != turning) return null;
      if (c0.role == turning || c4.role == turning) return null;
      final topOuter = _knotOuterCell(top: true, shoulder: shoulder);
      final bottomOuter = _knotOuterCell(top: false, shoulder: shoulder);
      place(c0, band.topRow, topOuter, _toward(topOuter, 2));
      place(c1, band.topRow, 2, _toward(2, topOuter));
      place(c3, band.bottomRow, 2, _toward(2, bottomOuter));
      place(c4, band.bottomRow, bottomOuter, _toward(bottomOuter, 2));
    }
  }
  return formation.withUpdates(changes);
}

/// Whether [a] and [b], a facing pair of a knot line, are a pair of [who].
/// Read from the two dancers alone, since the line is read in the band
/// phase it stands in and a distance set would be resolved in another:
/// partners share a couple, a named role is both of them, and any
/// neighbour set pairs two couples. Any other set is refused. *(Agent's
/// call.)*
bool _knotPairIs(WhoSet who, DancerId a, DancerId b) => switch (who) {
  WhoSet.partners => a.coupleIndex == b.coupleIndex,
  WhoSet.role1s ||
  WhoSet.role2s => a.role == _roleOf(who) && b.role == _roleOf(who),
  WhoSet.neighbors ||
  WhoSet.prevNeighbors ||
  WhoSet.nextNeighbors ||
  WhoSet.thirdNeighbors ||
  WhoSet.fourthNeighbors => a.coupleIndex != b.coupleIndex,
  _ => false,
};

/// The set after the pairs of a Celtic knot line, facing each other, pass by
/// ([PassBy], §8.5.18): each pair trades cells, each dancer keeping the way
/// they face; `null` when the set does not stand in a knot line with its
/// pairs facing, or a pair is not a pair of [who] ([_knotPairIs]).
Formation? celticKnotPass(Formation formation, WhoSet who) {
  final standing = _standsInKnot(formation);
  if (standing == null) return null;
  final bands = _knotBands(formation)!;
  final traded = <DancerPair>[];
  for (final band in bands) {
    final List<(DancerId, DancerId)> bandPairs;
    if (standing.down) {
      final line = _knotLineDown(formation, band, standing.shoulder)!;
      if (_lineDownFacing(formation, line) != true) return null;
      bandPairs = [(line.$1, line.$2), (line.$3, line.$4)];
    } else {
      final line = _knotLineAcross(formation, band, standing.shoulder)!;
      if (_lineAcrossFacing(formation, line) != true) return null;
      bandPairs = [(line.$1, line.$2), (line.$3, line.$4)];
    }
    for (final (a, b) in bandPairs) {
      if (!_knotPairIs(who, a, b)) return null;
      traded.add((a: a, b: b));
    }
  }
  return swapPairs(formation, traded);
}

/// The set with a Celtic knot's line across the set settled onto the sides
/// (§8.5.18), each dancer keeping their row and going to the side of their
/// half of the line; `null` when the set does not stand in the line across.
///
/// Everyone faces across into the set. The figure that follows decides
/// where they turn from there.
Formation? settleCelticKnot(Formation formation) {
  final standing = _standsInKnot(formation);
  if (standing == null || standing.down) return null;
  final changes = <DancerId, DancerState>{};
  for (final band in _knotBands(formation)!) {
    final line = _knotLineAcross(formation, band, standing.shoulder)!;
    final (c0, c1, c3, c4) = line;
    for (final (id, onWest) in [
      (c0, true),
      (c1, true),
      (c3, false),
      (c4, false),
    ]) {
      final state = formation.stateOf(id);
      changes[id] = state.copyWith(
        position: Position(state.row, onWest ? 0 : kColumnCount - 1),
        facing: onWest ? Facing.acrossEast : Facing.acrossWest,
      );
    }
  }
  return formation.withUpdates(changes);
}
