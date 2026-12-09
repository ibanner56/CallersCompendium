part of '../operation.dart';

/// The long line down the centre that an odd-quarter `star_promenade` leaves
/// (`docs/fundamentals.md` §8.5.16), drawn compressed into the five-column
/// grid as Hudson drew it on the Wave Turns sheet (2026-12-08): each couple
/// stands in one row, side by side in two adjacent centre cells, facing the
/// way it travelled. *(Hudson chose the compressed drawing; the rules below
/// are the agent's reading of his grids for "There is no Way to Peace",
/// Whipped Butter, Beckler's Lament and Morning Glory.)*

/// Whether some couple of [formation] stands in the centre line: the two
/// partners alone in a row, in the set, side by side in two adjacent cells
/// of c1 to c3, facing the same way across the set (§8.5.16). No other
/// figure leaves partners so.
bool standsInCentreLine(Formation formation) {
  for (var row = 0; row < formation.rowCount; row++) {
    final ids = formation.dancersInRow(row).toList();
    if (ids.length == 2 && _lineCouple(formation, ids)) return true;
  }
  return false;
}

bool _lineCouple(Formation formation, List<DancerId> ids) {
  final [a, b] = ids;
  final sa = formation.stateOf(a);
  final sb = formation.stateOf(b);
  return a.coupleIndex == b.coupleIndex &&
      a.role != b.role &&
      !sa.waitingOut &&
      !sb.waitingOut &&
      sa.facing == sb.facing &&
      sa.facing.isAcross &&
      (sa.col - sb.col).abs() == 1 &&
      [sa.col, sb.col].every((col) => col >= 1 && col <= 3);
}

/// The four places of a star of two couples, clockwise from the top of the
/// band.
enum _Compass {
  north,
  east,
  south,
  west;

  _Compass turned(int quarters, {required bool clockwise}) =>
      _Compass.values[(index + (clockwise ? quarters : -quarters)) % 4];

  /// The way a couple at this place travels.
  Facing heading({required bool clockwise}) => switch (this) {
    _Compass.north => clockwise ? Facing.acrossEast : Facing.acrossWest,
    _Compass.south => clockwise ? Facing.acrossWest : Facing.acrossEast,
    _Compass.east => clockwise ? Facing.down : Facing.up,
    _Compass.west => clockwise ? Facing.up : Facing.down,
  };
}

/// The role a [WhoSet] names, when it names one.
Role? _roleOf(WhoSet? who) => switch (who) {
  WhoSet.role1s => Role.lark,
  WhoSet.role2s => Role.robin,
  _ => null,
};

/// The set after the couples of [pairs], each standing as column-mates on a
/// side line of its hands four, star-promenade an odd number of quarters into
/// the centre line; `null` when the set does not stand so.
///
/// The couple's place in the star turns [quarters] quarters (clockwise for a
/// right-hand star, §8.5.16): one that reaches the top of the band takes the
/// band's top row, one that reaches the bottom its bottom row. It faces the
/// way it travels there, and stands in c1 and c2 when that is west, c2 and
/// c3 when east, with the dancer outside the star (not of [centre]) in c2.
Formation? starPromenadeIntoLine(
  Formation formation,
  List<DancerPair> pairs, {
  required int quarters,
  required bool clockwise,
  required Role centre,
}) {
  if (pairs.isEmpty) return null;
  final changes = <DancerId, DancerState>{};
  for (final pair in pairs) {
    final a = formation.stateOf(pair.a);
    final b = formation.stateOf(pair.b);
    if (a.col != b.col || (a.row - b.row).abs() != 1) return null;
    final band = handsFourBandContaining(formation, a.row);
    if (band == null || handsFourBandContaining(formation, b.row) != band) {
      return null;
    }
    final _Compass from;
    if (a.col == Position.westColumn) {
      from = _Compass.west;
    } else if (a.col == Position.eastColumn) {
      from = _Compass.east;
    } else {
      return null;
    }
    final to = from.turned(quarters, clockwise: clockwise);
    final row = to == _Compass.north ? band.topRow : band.bottomRow;
    final facing = to.heading(clockwise: clockwise);
    final outerCol = facing == Facing.acrossWest ? 1 : 3;
    for (final id in [pair.a, pair.b]) {
      changes[id] = formation
          .stateOf(id)
          .copyWith(
            position: Position(row, id.role == centre ? outerCol : 2),
            facing: facing,
          );
    }
  }
  final cells = <Position>{};
  for (final state in changes.values) {
    if (!cells.add(state.position)) return null;
  }
  for (final entry in formation.dancers.entries) {
    if (changes.containsKey(entry.key)) continue;
    if (!entry.value.waitingOut || cells.contains(entry.value.position)) {
      return null;
    }
  }
  return formation.withUpdates(changes);
}

/// The set after the couples standing in the centre line star-promenade an
/// odd number of quarters out of it to the side lines; `null` when the set
/// does not stand in the line.
///
/// Each star is two couples in adjacent rows, the upper one facing the way a
/// couple at the top of a star turning that way travels (east for a
/// right-hand star): which rows pair up is read from the facing, so a star
/// with the next neighbours forms one grouping over. Each couple turns
/// [quarters] quarters to a side line, in the star's two rows, facing in, the
/// dancer outside the star (not of [centre]) in the row it is heading
/// toward. A couple left without a star in an end row of the set waits out
/// there, facing in with its lark on its left (§8.5.16); one already waiting
/// out stays where it stands. Stars in line with row 0 leave nobody out, and
/// a set that would is refused, as is a couple left alone inside the set.
Formation? starPromenadeOutOfLine(
  Formation formation, {
  required int quarters,
  required bool clockwise,
  required Role centre,
}) {
  final coupleInRow = <int, List<DancerId>>{};
  for (var row = 0; row < formation.rowCount; row++) {
    final ids = formation.dancersInRow(row).toList();
    // A couple already waiting out at an end stays where it stands.
    if (ids.every((id) => formation.stateOf(id).waitingOut)) continue;
    if (ids.length != 2 || !_lineCouple(formation, ids)) return null;
    coupleInRow[row] = ids;
  }
  if (coupleInRow.isEmpty) return null;
  final northFacing = _Compass.north.heading(clockwise: clockwise);
  final changes = <DancerId, DancerState>{};
  final starred = <int>{};
  final rows = coupleInRow.keys.toList()..sort();
  int? firstStarRow;
  for (final row in rows) {
    if (starred.contains(row) || !coupleInRow.containsKey(row + 1)) continue;
    final upper = formation.stateOf(coupleInRow[row]!.first).facing;
    final lower = formation.stateOf(coupleInRow[row + 1]!.first).facing;
    if (upper != northFacing || lower != northFacing.reversed) continue;
    firstStarRow ??= row;
    starred.addAll([row, row + 1]);
    for (final (start, from) in [
      (row, _Compass.north),
      (row + 1, _Compass.south),
    ]) {
      final to = from.turned(quarters, clockwise: clockwise);
      final col = to == _Compass.west
          ? Position.westColumn
          : Position.eastColumn;
      final headingNorth = to.heading(clockwise: clockwise) == Facing.up;
      for (final id in coupleInRow[start]!) {
        final outer = id.role != centre;
        changes[id] = formation
            .stateOf(id)
            .copyWith(
              position: Position(outer == headingNorth ? row : row + 1, col),
              facing: acrossFacingInto(col),
            );
      }
    }
  }
  if (firstStarRow == null) return null;
  for (final row in rows) {
    if (starred.contains(row)) continue;
    // Only a couple alone in an end row of the set can be left out of a
    // star, and only when the stars stand one row down, so that it waits
    // out there; stars in line with row 0 leave nobody out.
    if ((row != 0 && row != formation.lastRow) || firstStarRow.isEven) {
      return null;
    }
    final top = row == 0;
    for (final id in coupleInRow[row]!) {
      // Facing into the set, the lark on the left.
      final larkCol = top ? Position.eastColumn : Position.westColumn;
      final col = id.role == Role.lark
          ? larkCol
          : (larkCol == Position.eastColumn
                ? Position.westColumn
                : Position.eastColumn);
      changes[id] = formation
          .stateOf(id)
          .copyWith(
            position: Position(row, col),
            facing: top ? Facing.down : Facing.up,
            waitingOut: true,
          );
    }
  }
  final landed = formation.withUpdates(changes);
  // Stars one row down band the set one grouping over, as `slide_along_set`
  // does; in line with row 0, nobody can still be waiting out.
  if (firstStarRow.isEven &&
      landed.dancers.values.any((state) => state.waitingOut)) {
    return null;
  }
  return landed;
}
