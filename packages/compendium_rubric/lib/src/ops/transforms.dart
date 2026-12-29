/// The handful of permutations the figure taxonomy is actually built from.
///
/// Read end to end, `docs/taxonomy.md` describes far fewer *transformations*
/// than it does figures: most of the thirty-odd figures collapse onto a pair
/// swap, an axis reflection, or a ring rotation, and differ only in which
/// dancers they select, which parameter values they refuse, and what facing
/// they leave behind. Those three shared permutations live here so that a
/// correction to one of them lands everywhere at once rather than in the
/// dozen-odd figures that would otherwise each re-derive it.
///
/// Everything here is a pure function of state, like the figures that call it.
library;

import '../domain/dancer.dart';
import '../domain/facing.dart';
import '../domain/formation.dart';
import '../domain/position.dart';
import '../geometry/geometry.dart';
import 'diagnostics.dart';
import 'params.dart';
import 'who.dart';

/// Two dancers a figure acts on together.
typedef DancerPair = ({DancerId a, DancerId b});

/// A two-row band of the set, as [handsFourBands] reports it.
typedef Band = ({int topRow, int bottomRow});

/// How far around a rotation figure turns, reduced to the four cases the
/// taxonomy actually distinguishes.
///
/// Every figure taking a numeric `turn` (or, for `orbit`, an `amount`) sorts
/// its behaviour into exactly these buckets: a whole turn is the identity, a
/// half swaps the pair, and a quarter or three-quarter lands the pair in a
/// short wave (§8.5.1). The two quarter cases share a handedness and differ
/// only in that a three-quarter is a half turn taken first, which swaps which
/// dancers finish in the centre of the wave.
enum RotationAmount {
  whole,
  half,
  quarter,
  threeQuarter;

  /// Whether this amount lands the pair in a wave rather than on a cell they
  /// could have reached by standing still or swapping.
  ///
  /// The figures that have not been given a wave landing refuse on this, so
  /// they refuse both quarter cases together rather than only the literal
  /// [quarter].
  bool get landsInWave =>
      this == RotationAmount.quarter || this == RotationAmount.threeQuarter;
}

/// Classifies a numeric rotation amount.
///
/// Only the fractional part matters: 1.5 and 2.5 are both half turns because
/// the extra full revolutions return the dancers to where they started.
RotationAmount rotationAmountOf(num turn) {
  final quarters = ((turn % 1) * 4).round();
  return switch (quarters) {
    0 => RotationAmount.whole,
    1 => RotationAmount.quarter,
    2 => RotationAmount.half,
    _ => RotationAmount.threeQuarter,
  };
}

/// Every pair [who] names, gathered across all complete hands four.
///
/// The set-wide counterpart of [resolveWhoPairs], which works one band at a
/// time. Waiting-out couples belong to no band and are therefore never
/// selected, which is the correct scoping for every figure using this: they
/// are all documented as acting "within the hands four".
List<DancerPair> whoPairsInSet(Formation formation, WhoSet who) => [
  for (final band in handsFourBands(formation))
    ...resolveWhoPairs(
      formation,
      who,
      topRow: band.topRow,
      bottomRow: band.bottomRow,
    ),
];

/// Whether [a] and [b] stand adjacent — sharing a row or a column.
///
/// The physical availability test behind the couple-hold figures: a two-handed
/// hold (`two_hand_turn`, `courtesy_turn`, `turn_as_couples`) and a facing
/// trade (`box_the_gnat`) both require the pair to be side by side rather than
/// diagonally opposite.
bool areAdjacent(Formation formation, DancerId a, DancerId b) {
  final stateA = formation.stateOf(a);
  final stateB = formation.stateOf(b);
  return stateA.row == stateB.row || stateA.col == stateB.col;
}

/// The first pair in [pairs] whose members are not adjacent, or `null` when
/// every pair is.
///
/// Shared by the figures that require a physical two-handed hold — the rigid
/// couple wheels and `two_hand_turn` — so that all of them refuse the same
/// arrangements for the same reason.
DancerPair? firstNonAdjacentPair(Formation formation, List<DancerPair> pairs) {
  for (final pair in pairs) {
    if (!areAdjacent(formation, pair.a, pair.b)) return pair;
  }
  return null;
}

/// The first pair in [pairs] standing **across** the set rather than along it,
/// or `null` when every pair is a column pair.
///
/// Along-the-set pairs share a column and span their band's two rows, which is
/// the arrangement the quarter-turn wave landing is defined over: the sideways
/// step of §8.5.1 is a *column* step, so a pair already separated by columns
/// has no such step to take.
DancerPair? firstPairAcrossTheSet(Formation formation, List<DancerPair> pairs) {
  for (final pair in pairs) {
    if (formation.stateOf(pair.a).col != formation.stateOf(pair.b).col) {
      return pair;
    }
  }
  return null;
}

/// The direction pointing from [from] to [to], or `null` when they are
/// diagonal.
///
/// Used by the figures whose ending facing is **relational** — stated as "each
/// dancer faces the other dancer of their pair" rather than as a cardinal
/// direction (`two_hand_turn`, `box_the_gnat`).
Facing? facingToward(Position from, Position to) {
  if (from.row == to.row) {
    if (from.col == to.col) return null;
    return to.col > from.col ? Facing.acrossEast : Facing.acrossWest;
  }
  if (from.col == to.col) {
    return to.row > from.row ? Facing.down : Facing.up;
  }
  return null;
}

/// The across facing that points from [col] **into** the set.
Facing acrossFacingInto(int col) =>
    col == 0 ? Facing.acrossEast : Facing.acrossWest;

/// The determinate facing left by the "focus" figures, `box_circulate` and
/// `shoulder_round` (`docs/taxonomy.md`).
///
/// With the right hand/shoulder the dancers ending at `(topRow, c0)` and
/// `(bottomRow, c4)` face **in** and the other two face **out**; with the left
/// it is reversed.
///
/// Returns `null` for a dancer who is not in a side column: the rule is stated
/// over the corner ring only, and inventing a facing for a centre-column
/// dancer would assert something the taxonomy does not say.
Facing? focusFacing({
  required Hand focus,
  required Position at,
  required Band band,
}) {
  if (at.col != 0 && at.col != kColumnCount - 1) return null;
  final facesIn =
      (at.row == band.topRow && at.col == 0) ||
      (at.row == band.bottomRow && at.col == kColumnCount - 1);
  final inward = acrossFacingInto(at.col);
  final withRightHand = facesIn ? inward : inward.reversed;
  return focus == Hand.right ? withRightHand : withRightHand.reversed;
}

/// The row a line of four facing [facing] occupies in [band], or `null` when
/// [facing] does not run along the hall.
///
/// A line's row is **derived from its facing** without exception
/// (`docs/fundamentals.md` §8.1): facing Down it sits in the band's upper row,
/// facing Up in the lower — the row it would travel *from*. The row is a
/// normalization slot rather than a hall position, so reversing facing migrates
/// the whole line rather than leaving it where it stood.
int? lineRowFor(Band band, Facing facing) => switch (facing) {
  Facing.down => band.topRow,
  Facing.up => band.bottomRow,
  _ => null,
};

/// Whether all four corners of [band] are occupied.
///
/// A hands four with a hole in it is a transient shape — a couple waiting out
/// at the end of the set, or a band mid-progression — and several figures are
/// defined only on the complete ring. Occupancy has to be tested rather than
/// assumed: `handsFourBands` yields the band regardless of how full it is.
bool bandIsComplete(Formation formation, Band band) =>
    handsFourRing(band).every((cell) => formation.dancerAt(cell) != null);

/// Leaves every dancer of a **complete** hands four in [Facing.flexible].
///
/// The ring-rotation figures (`circle`, `star`, `facing_star`) end with the
/// dancers still holding the ring, so their absolute facing is undetermined
/// until the next figure resolves it — that is the "facing (output): Flexible"
/// contract those moves carry in `docs/taxonomy.md`. The consumers already
/// expect it: [PassThrough.checkPreconditions] and its family skip any dancer
/// whose facing is not concrete rather than refusing them.
///
/// Incomplete bands are skipped, matching [rotateHandsFourRings], which leaves
/// them where they are. Imposing a facing on a shape the rotation deliberately
/// declined to touch would invent state.
Formation loosenBandFacing(Formation formation) => mapBandFacing(
  formation,
  (id, state, band) => bandIsComplete(formation, band) ? Facing.flexible : null,
);

/// The row a **line of four** occupies in [band], or `null` when the band does
/// not hold one.
///
/// A line of four (`docs/fundamentals.md` §8.1) puts all four dancers of a
/// hands four into a single row, leaving the band's other row empty. That empty
/// row is a normalization slot rather than a hall position, so the shape has to
/// be recognized from occupancy rather than assumed from context — both
/// `turn_alone` and the hall figures branch on it.
int? lineOfFourRow(Formation formation, Band band) {
  for (final row in [band.topRow, band.bottomRow]) {
    final other = row == band.topRow ? band.bottomRow : band.topRow;
    if (formation.dancersInRow(row).length == 4 &&
        formation.dancersInRow(other).isEmpty) {
      return row;
    }
  }
  return null;
}

/// The column a dancer standing at [col] and facing [facing] steps to in order
/// to join [hand] hands with the dancer they face
/// (`docs/fundamentals.md` §8.5.1).
///
/// Two dancers facing each other cannot join *matching* hands while squarely
/// aligned, so joining them takes a sideways step: **to join right hands each
/// steps toward their own left, to join left hands toward their own right.**
/// The step is derived from [Facing.turnedLeft] / [Facing.turnedRight] rather
/// than from the dancer's role, which is the whole point of the rule — at the
/// standard start it *reads* role-uniformly, but that is a consequence of
/// facing being role-uniform there and stops holding the moment it is not.
///
/// A step that would leave the matrix is not taken: the dancer on the grid edge
/// **holds** and their opposite absorbs the whole offset. Returns [col]
/// unchanged in that case, and also when [facing] does not run along the hall
/// — a dancer facing across the set has no sideways step across it to take.
int waveOffsetColumn({
  required int col,
  required Facing facing,
  required Hand hand,
}) {
  final step = hand == Hand.right ? facing.turnedLeft : facing.turnedRight;
  final delta = switch (step) {
    Facing.acrossEast => 1,
    Facing.acrossWest => -1,
    _ => 0,
  };
  final target = col + delta;
  if (target < 0 || target >= kColumnCount) return col;
  return target;
}

/// Returns [formation] with each pair in [pairs] turned a quarter — or, when
/// [afterHalfTurn], three quarters — of the way around their shared midpoint,
/// landing them in a short wave (`docs/fundamentals.md` §8.5.1).
///
/// [pairs] must be along the set; callers refuse anything else via
/// [firstPairAcrossTheSet]. A column pair spans its band's two rows, so the
/// upper cell is the band's top row and the lower is its bottom row, which is
/// all the wave's resting facing needs.
///
/// **Three quarters is a half turn and then a quarter**, in that order: the
/// pair trade cells, and the same handed offset is then taken from where they
/// land. The wave's handedness is therefore identical either way — [hand] alone
/// fixes it — and the only difference is *which* dancers finish in the centre,
/// because the half turn has moved the couples between rows first.
///
/// Facing is the wave's own (§8.5.1): concrete alternating, top row Down and
/// bottom row Up. That is imposed rather than rotated out of the input, which
/// is what makes a do-si-do and an allemande land identically despite their
/// opposite facing rules — the shape they land in owns the facing.
Formation quarterTurnIntoWave(
  Formation formation,
  List<DancerPair> pairs, {
  required Hand hand,
  required bool afterHalfTurn,
}) {
  final changes = <DancerId, DancerState>{};
  for (final pair in pairs) {
    final stateA = formation.stateOf(pair.a);
    final stateB = formation.stateOf(pair.b);
    final topRow = stateA.row < stateB.row ? stateA.row : stateB.row;
    final landings = [
      (
        id: pair.a,
        from: stateA,
        at: afterHalfTurn ? stateB.position : stateA.position,
      ),
      (
        id: pair.b,
        from: stateB,
        at: afterHalfTurn ? stateA.position : stateB.position,
      ),
    ];
    for (final landing in landings) {
      final facing = landing.at.row == topRow ? Facing.down : Facing.up;
      changes[landing.id] = landing.from.copyWith(
        position: Position(
          landing.at.row,
          waveOffsetColumn(col: landing.at.col, facing: facing, hand: hand),
        ),
        facing: facing,
      );
    }
  }
  return formation.withUpdates(changes);
}

/// The four shapes in which a pair already stands **holding hands in a wave**,
/// so that a turn can start from the hold rather than from facing each other
/// (`docs/fundamentals.md` §8.5.7).
enum WaveHoldShape {
  /// A side pair of a short wave: one dancer in a side column and the other in
  /// the offset column beside it, in the band's two rows, facing up and down
  /// the hall. Physically the two stand in one line across the set.
  short,

  /// A pair in a side long wave (§8.5.5): both in the same side column, in
  /// adjacent rows, facing across the set in opposite directions.
  long,

  /// The pair of one hands four in a centre long wave (§8.5.5): both in the
  /// centre column, in the band's two rows, facing across the set in opposite
  /// directions.
  centre,

  /// The centre pair of a short wave: one in each offset column, in the
  /// band's two rows, facing up and down the hall. Physically the two stand
  /// side by side in the middle of one line across the set.
  shortCentre,
}

/// How [pair] is holding hands in a wave, or `null` when it is not.
///
/// The hand comes from the geometry, as it always does here (§8.5.2): a dancer
/// holds right hands with the other when the other stands on their right.
/// Every shape of [WaveHoldShape] is recognized: the two side-pair shapes,
/// the pair of one hands four in a centre long wave, and the centre pair of a
/// short wave (§8.5.7).
///
/// The line a mirror turn leaves (§8.5.20) is not a wave, though each of its
/// side pairs stands as a short wave's does: its two middle dancers share a row
/// and face the same way. Its pairs hold opposite hands, so a turn by one hand
/// could start from the hold for one of them only; both settle first instead
/// *(agent's call, from review)*.
({WaveHoldShape shape, Hand hand})? waveHoldOf(
  Formation formation,
  DancerPair pair,
) {
  final a = formation.stateOf(pair.a);
  final b = formation.stateOf(pair.b);
  if ((a.row - b.row).abs() != 1) return null;
  if (!a.facing.isConcrete || a.facing.reversed != b.facing) return null;

  const east = kColumnCount - 1;
  final cols = {a.col, b.col};
  final WaveHoldShape shape;
  final Facing towardB;
  final upper = a.row < b.row ? a : b;
  if (a.facing.isAlongHall &&
      // A short wave faces its top row Down (§8.5.1); the same cells facing
      // the other way are two dancers back to back, holding nothing.
      upper.facing == Facing.down &&
      (cols.containsAll(const {0, 1}) ||
          cols.containsAll(const {east - 1, east}))) {
    final inner = a.col == 1 || a.col == east - 1 ? a : b;
    final across = formation.dancerAt(Position(inner.row, east - inner.col));
    if (across != null && formation.stateOf(across).facing == inner.facing) {
      return null;
    }
    shape = WaveHoldShape.short;
    towardB = b.col > a.col ? Facing.acrossEast : Facing.acrossWest;
  } else if (a.facing.isAlongHall &&
      upper.facing == Facing.down &&
      cols.length == 2 &&
      cols.containsAll(const {1, east - 1}) &&
      handsFourBands(formation).any((band) => band.topRow == upper.row)) {
    shape = WaveHoldShape.shortCentre;
    towardB = b.col > a.col ? Facing.acrossEast : Facing.acrossWest;
  } else if (a.facing.isAcross && a.col == b.col && _isSideColumn(a.col)) {
    shape = WaveHoldShape.long;
    towardB = b.row > a.row ? Facing.down : Facing.up;
  } else if (a.facing.isAcross &&
      a.col == b.col &&
      a.col == kCentreColumn &&
      // The pair of one hands four, not two neighbouring hands fours' dancers
      // who also hold hands down the centre line.
      handsFourBands(formation).any((band) => band.topRow == upper.row)) {
    shape = WaveHoldShape.centre;
    towardB = b.row > a.row ? Facing.down : Facing.up;
  } else {
    return null;
  }
  if (a.facing.turnedRight == towardB) {
    return (shape: shape, hand: Hand.right);
  }
  if (a.facing.turnedLeft == towardB) return (shape: shape, hand: Hand.left);
  return null;
}

/// The new states of each pair in [pairs], already holding [hand] hands in a
/// wave ([waveHoldOf]), turned a quarter — or, when [threeQuarters], three
/// quarters — about its own midpoint, as a rigid pair (§8.5.7). *(User-ruled.)*
/// For a centre pair the map also holds the two side dancers it brings in as
/// the ends of its short wave, so every entry is part of a well-formed wave.
///
/// Positions and facings rotate together, clockwise for the right hand and
/// counter-clockwise for the left. A quarter of a turn takes a pair's line
/// through a right angle: the two side shapes trade places, a centre
/// long-wave pair turns out into a short wave, and the centre pair of a short
/// wave turns into a centre long wave:
///
/// - a **short-wave** side pair ends in the side long wave of its own side
///   column, the dancer the rotation carries north in the band's top row;
/// - a **long-wave** pair ends as the side pair of a short wave, the dancer the
///   rotation carries toward the centre in the offset column, and each dancer
///   in the row a short wave gives their facing (top row Down, bottom row Up,
///   §8.5.1);
/// - a **centre long-wave** pair ends as the centre pair of a short wave, and
///   the band's two side dancers join it as the ends (§8.5.7, agent's call);
/// - a **short-wave centre** pair ends in the centre column, the dancer the
///   rotation carries north in the band's top row, both facing across; the
///   ends stay where they stand (§8.5.7, agent's call).
///
/// Throws [ArgumentError] for a pair not holding [hand], or a centre pair whose
/// band has no side dancer on each side ([centreWaveSides]). `allemande`
/// refuses both in its preconditions; `shoulder_round` passes only the pairs
/// that qualify and turns the rest from facing.
Map<DancerId, DancerState> quarterTurnFromWaveHold(
  Formation formation,
  List<DancerPair> pairs, {
  required Hand hand,
  required bool threeQuarters,
}) {
  final clockwise = (hand == Hand.right) != threeQuarters;
  ({int x, int y}) turn(({int x, int y}) v) =>
      clockwise ? (x: v.y, y: -v.x) : (x: -v.y, y: v.x);

  final changes = <DancerId, DancerState>{};
  for (final pair in pairs) {
    final hold = waveHoldOf(formation, pair);
    if (hold == null || hold.hand != hand) {
      throw ArgumentError.value(pair, 'pairs', 'is not holding $hand hands');
    }
    final a = formation.stateOf(pair.a);
    final b = formation.stateOf(pair.b);
    final topRow = a.row < b.row ? a.row : b.row;
    final bottomRow = topRow + 1;
    final sideCol = _isSideColumn(a.col) ? a.col : b.col;
    final inward = sideCol == 0 ? 1 : -1;

    for (final (id, self, other) in [(pair.a, a, b), (pair.b, b, a)]) {
      // The dancer's offset from the pair's midpoint, x east and y north. In a
      // short wave the pair stand in one physical line, whatever rows the
      // matrix keeps them in; in a long wave the top row is the northern one.
      final from =
          hold.shape == WaveHoldShape.short ||
              hold.shape == WaveHoldShape.shortCentre
          ? (x: self.col > other.col ? 1 : -1, y: 0)
          : (x: 0, y: self.row < other.row ? 1 : -1);
      final to = turn(from);
      final facing = _facingOf(turn(_vectorOf(self.facing)));
      final Position at;
      if (hold.shape == WaveHoldShape.short) {
        at = Position(to.y > 0 ? topRow : bottomRow, sideCol);
      } else if (hold.shape == WaveHoldShape.shortCentre) {
        // Out of the middle of the line across into a centre long wave, the
        // dancer the rotation carries north in the band's top row.
        at = Position(to.y > 0 ? topRow : bottomRow, kCentreColumn);
      } else if (hold.shape == WaveHoldShape.centre) {
        // Across the set, each a step from the centre line: the centre pair
        // of a short wave, in the row its facing gives it (§8.5.1).
        at = Position(
          facing == Facing.down ? topRow : bottomRow,
          kCentreColumn + to.x,
        );
      } else {
        final row = facing == Facing.down ? topRow : bottomRow;
        at = Position(row, to.x == inward ? sideCol + inward : sideCol);
      }
      changes[id] = self.copyWith(position: at, facing: facing);
    }
    if (hold.shape == WaveHoldShape.centre) {
      final sides = centreWaveSides(formation, pair);
      if (sides == null) {
        throw ArgumentError.value(pair, 'pairs', 'has no side dancers');
      }
      changes.addAll(
        _shortWaveEndsAround(
          formation.withUpdates({
            pair.a: changes[pair.a]!,
            pair.b: changes[pair.b]!,
          }),
          pair,
          sides,
        ),
      );
    }
  }
  return changes;
}

/// The two dancers standing on the sides of the hands four whose centre
/// long-wave pair is [pair] — the one in c0 first, then the one in c4 — or
/// `null` when the band's other two dancers are not one on each side.
///
/// A centre long wave (§8.5.5) leaves the other role holding its lines, so
/// these are the dancers a quarter turn of the centre pair brings into the
/// short wave as its ends ([quarterTurnFromWaveHold]).
({DancerId west, DancerId east})? centreWaveSides(
  Formation formation,
  DancerPair pair,
) {
  final a = formation.stateOf(pair.a);
  final b = formation.stateOf(pair.b);
  final top = a.row < b.row ? a.row : b.row;
  final others = [
    for (final row in [top, top + 1])
      for (final id in formation.dancersInRow(row))
        if (id != pair.a && id != pair.b) id,
  ];
  if (others.length != 2) return null;
  final west = others.where((id) => formation.stateOf(id).col == 0).toList();
  final east = others
      .where((id) => formation.stateOf(id).col == kColumnCount - 1)
      .toList();
  if (west.length != 1 || east.length != 1) return null;
  return (west: west.single, east: east.single);
}

/// Where the side dancers of [sides] stand once the centre pair [pair] has
/// turned a quarter out of a centre long wave into the centre of a short wave
/// in [turned]: each joins the centre dancer on their side as an end of that
/// wave, in the other row and facing the other way (§8.5.1). *(Agent's call:
/// the pair cannot land as a short wave's centre while the sides stay facing
/// across, since leaving that wave would put two dancers in one cell.)*
Map<DancerId, DancerState> _shortWaveEndsAround(
  Formation turned,
  DancerPair pair,
  ({DancerId west, DancerId east}) sides,
) {
  final changes = <DancerId, DancerState>{};
  for (final (side, sideCol, centreCol) in [
    (sides.west, 0, 1),
    (sides.east, kColumnCount - 1, kColumnCount - 2),
  ]) {
    final centre = [
      pair.a,
      pair.b,
    ].map(turned.stateOf).firstWhere((state) => state.col == centreCol);
    final a = turned.stateOf(pair.a);
    final b = turned.stateOf(pair.b);
    final top = a.row < b.row ? a.row : b.row;
    changes[side] = turned
        .stateOf(side)
        .copyWith(
          position: Position(centre.row == top ? top + 1 : top, sideCol),
          facing: centre.facing.reversed,
        );
  }
  return changes;
}

/// The centre column (c2), where a centre long wave stands (§8.5.5).
const int kCentreColumn = kColumnCount ~/ 2;

({int x, int y}) _vectorOf(Facing facing) => switch (facing) {
  Facing.up => (x: 0, y: 1),
  Facing.down => (x: 0, y: -1),
  Facing.acrossEast => (x: 1, y: 0),
  Facing.acrossWest => (x: -1, y: 0),
  Facing.flexible => throw ArgumentError.value(facing, 'facing'),
};

Facing _facingOf(({int x, int y}) v) => switch (v) {
  (x: 0, y: 1) => Facing.up,
  (x: 0, y: -1) => Facing.down,
  (x: 1, y: 0) => Facing.acrossEast,
  _ => Facing.acrossWest,
};

/// [formation] with the wave offsets settled in the rows no hands four
/// covers, and every hands four left as it stands.
Formation settleOutsideBands(Formation formation) {
  final covered = {
    for (final band in handsFourBands(formation)) ...[
      band.topRow,
      band.bottomRow,
    ],
  };
  final settled = normalizeWaveOffsets(formation, alsoOutsideBands: true);
  return formation.withUpdates({
    for (final id in formation.dancers.keys)
      if (!covered.contains(formation.stateOf(id).row)) id: settled.stateOf(id),
  });
}

/// Whether [formation] has a complete hands four and every one stands in a
/// short wave across the set (§8.5.1): two dancers in each of its rows, each row one
/// side column and the offset column on the far side (`c0` and `c3`, or `c1`
/// and `c4`), the two rows offset opposite ways, the top row facing down and
/// the bottom row up. `false` when the set has no complete hands four.
bool standsInShortWaves(Formation formation) {
  const east = kColumnCount - 1;
  var any = false;
  for (final band in handsFourBands(formation)) {
    final top = formation.dancersInRow(band.topRow);
    final bottom = formation.dancersInRow(band.bottomRow);
    if (top.length != 2 || bottom.length != 2) return false;
    Set<int> cols(List<DancerId> ids) => {
      for (final id in ids) formation.stateOf(id).col,
    };
    bool faces(List<DancerId> ids, Facing facing) =>
        ids.every((id) => formation.stateOf(id).facing == facing);
    final topCols = cols(top);
    final bottomCols = cols(bottom);
    const westOffset = {0, east - 1};
    const eastOffset = {1, east};
    final offset =
        (topCols.containsAll(westOffset) &&
            bottomCols.containsAll(eastOffset)) ||
        (topCols.containsAll(eastOffset) && bottomCols.containsAll(westOffset));
    if (!offset || !faces(top, Facing.down) || !faces(bottom, Facing.up)) {
      return false;
    }
    any = true;
  }
  return any;
}

/// Returns [formation] with every dancer standing in a wave offset moved back
/// to their side column (`docs/fundamentals.md` §8.5.4).
///
/// Leaving a wave is not the departing figure's responsibility: a figure that
/// knows nothing about waves runs against settled side columns, and this is
/// what settles them. [Operation.apply] calls it for every figure that does not
/// declare [Operation.preservesWaveOffsets].
///
/// **A line of four is not a wave.** Both shapes occupy `{c0, c1, c3, c4}`, so
/// the two are told apart the only way they can be — a line puts all four
/// dancers of a band in one row and leaves the other empty (§8.1), which is
/// exactly what [lineOfFourRow] recognizes. Bands holding one are skipped
/// untouched, and so is any single row holding four dancers.
///
/// **A two-faced line is not a wave either** ([twoFacedHalves], §8.5.12): each
/// half's centre dancer steps into the other row on that half's side column,
/// so the band stands as a couple on each side.
///
/// **A wave whose pairs share a row** settles by facing instead of along its
/// rows, which would put both dancers of a pair in one cell
/// ([_settledRowHalves]).
///
/// Short-wave offsets return to their own side of the set (`c1 -> c0`,
/// `c3 -> c4`), which §8.1's side-preservation rule already guarantees is where
/// they came from. A centre long wave (§8.5.5) is different: `c2` is equidistant
/// from both, so the dancer returns to **the side column their rank has left
/// free**. That is well defined by construction, because a centre wave is
/// role-scoped precisely so that each rank puts one dancer in the centre and
/// leaves the other holding its line.
///
/// [alsoOutsideBands] also settles the rows no band covers. A figure that
/// keeps the offsets so it can read them, and then steps into the other band
/// phase to reach the next couples, finds the end rows waiting out there; the
/// offsets in them are still the aligned phase's, and are settled the same way
/// (a dancer moves only into an empty cell, so a line of four is never
/// collapsed).
Formation normalizeWaveOffsets(
  Formation formation, {
  bool alsoOutsideBands = false,
}) {
  final changes = <DancerId, DancerState>{};
  final bands = handsFourBands(formation);
  if (alsoOutsideBands) {
    final covered = {
      for (final b in bands) ...[b.topRow, b.bottomRow],
    };
    for (var row = 0; row < formation.rowCount; row++) {
      if (covered.contains(row)) continue;
      final ids = formation.dancersInRow(row);
      final occupied = {for (final id in ids) formation.stateOf(id).col};
      final occupiedSides = {
        for (final col in occupied)
          if (_isSideColumn(col)) col,
      };
      for (final id in ids) {
        final state = formation.stateOf(id);
        final home = _waveHomeColumn(state.col, occupiedSides);
        if (home == null || home == state.col || occupied.contains(home)) {
          continue;
        }
        changes[id] = state.movedTo(Position(row, home));
      }
    }
  }
  for (final band in bands) {
    if (lineOfFourRow(formation, band) != null) continue;
    final halves = twoFacedHalves(formation, band);
    if (halves != null) {
      // A two-faced line settles each half's pair into its own side column,
      // the centre dancer stepping into the other row: a couple on each side
      // of the set (`docs/fundamentals.md` §8.5.12).
      for (final (row, centre, side) in halves) {
        final other = row == band.topRow ? band.bottomRow : band.topRow;
        final id = formation.dancerAt(Position(row, centre))!;
        changes[id] = formation.stateOf(id).movedTo(Position(other, side));
      }
      continue;
    }
    final settled = _settledRowHalves(formation, band);
    if (settled != null) {
      changes.addAll(settled);
      continue;
    }
    for (final row in [band.topRow, band.bottomRow]) {
      final ids = formation.dancersInRow(row);
      // A row holding four dancers is a line, whatever the other row holds: a
      // wave puts two dancers in each row. A line formed in one row of a band
      // whose other row is still occupied (as a gate into a line can leave at
      // an end of the set) would otherwise be collapsed onto itself.
      if (ids.length == 4) continue;
      final occupiedSides = {
        for (final id in ids)
          if (_isSideColumn(formation.stateOf(id).col))
            formation.stateOf(id).col,
      };
      for (final id in ids) {
        final state = formation.stateOf(id);
        final home = _waveHomeColumn(state.col, occupiedSides);
        if (home == null || home == state.col) continue;
        changes[id] = state.movedTo(Position(row, home));
      }
    }
  }
  return formation.withUpdates(changes);
}

/// Where the dancers of [band] settle when each of its rows holds one half of
/// a wave across the set (`c0` and `c1`, or `c3` and `c4`), or `null` when the
/// rows do not stand that way (`docs/fundamentals.md` §8.5.4).
///
/// One role sliding past each other while the other role turns alone leaves
/// the set so: every dancer has changed whom they hold, but the slide and the
/// turn alone each keep the rows. A half's two dancers share a side column, so
/// settling them along their row would put both in one cell. A wave's dancers
/// facing down stand in the top row and those facing up in the bottom row
/// (§8.5.1), so a pair facing opposite ways along the set takes its rows from
/// its facing. A pair that does not is a two-faced line's half, whose centre
/// dancer steps into the other row, as in [twoFacedHalves].
Map<DancerId, DancerState>? _settledRowHalves(Formation formation, Band band) {
  const east = kColumnCount - 1;
  final rows = <int, List<DancerId>>{
    for (final row in [band.topRow, band.bottomRow])
      row: formation.dancersInRow(row).toList(),
  };
  int? sideOf(List<DancerId> ids) {
    final cols = {for (final id in ids) formation.stateOf(id).col};
    if (ids.length != 2 || cols.length != 2) return null;
    if (cols.containsAll(const {0, 1})) return 0;
    if (cols.containsAll(const {east - 1, east})) return east;
    return null;
  }

  final top = sideOf(rows[band.topRow]!);
  final bottom = sideOf(rows[band.bottomRow]!);
  if (top == null || bottom == null || top == bottom) return null;
  final changes = <DancerId, DancerState>{};
  for (final (row, side) in [(band.topRow, top), (band.bottomRow, bottom)]) {
    final other = row == band.topRow ? band.bottomRow : band.topRow;
    final ids = rows[row]!;
    final isWavePair = {
      for (final id in ids) formation.stateOf(id).facing,
    }.containsAll(const [Facing.up, Facing.down]);
    for (final id in ids) {
      final state = formation.stateOf(id);
      final settledRow = isWavePair
          ? (state.facing == Facing.down ? band.topRow : band.bottomRow)
          : (state.col == side ? row : other);
      changes[id] = state.movedTo(Position(settledRow, side));
    }
  }
  return changes;
}

/// [formation] with every wave whose pairs share a row ([_settledRowHalves])
/// moved into the rows a short wave stands in (§8.5.1): each dancer keeps
/// their column and facing and takes the row they face from.
///
/// Left in the shared rows, the pairs would be split between hands fours by
/// the next change-over, where nothing can tell which row they belong in. A
/// two-faced line ([twoFacedHalves]) is left alone. A hands four with a wave's
/// pair on one side and a two-faced line's half on the other is no line the
/// rows can hold, so it settles outright.
Formation seatWaveRows(Formation formation) {
  final changes = <DancerId, DancerState>{};
  for (final band in handsFourBands(formation)) {
    if (twoFacedHalves(formation, band) != null) continue;
    final settled = _settledRowHalves(formation, band);
    if (settled == null) continue;
    final seated = {
      for (final MapEntry(key: id, value: state) in settled.entries)
        id: state.movedTo(
          Position(state.position.row, formation.stateOf(id).col),
        ),
    };
    final isWave =
        [band.topRow, band.bottomRow].every(
          (row) => seated.values.where((state) => state.row == row).length == 2,
        ) &&
        seated.entries.every((entry) {
          final facing = entry.value.facing;
          return facing ==
              (entry.value.row == band.topRow ? Facing.down : Facing.up);
        });
    changes.addAll(isWave ? seated : settled);
  }
  return changes.isEmpty ? formation : formation.withUpdates(changes);
}

/// Whether a gate's two-faced line stands in any hands four of [formation]:
/// a two-faced line ([twoFacedHalves]) whose halves face into the band, the
/// top row's down the hall and the bottom row's up, as a fractional `gate`
/// from the ring holds it.
///
/// The set cannot change its grouping while one stands: the line's halves
/// would fall in different hands fours, where nothing settles them and the
/// next figure would put two dancers in one cell. The places that re-group
/// the set refuse instead (`docs/fundamentals.md` §8.5.12). A weave's
/// two-faced line, whose halves face out of the band, is left as it was:
/// the set already re-groups around it, and refusing it moved eight weave
/// dances' progressions. *(Agent's call.)*
bool standsInTwoFacedLine(Formation formation) => handsFourBands(formation).any(
  (band) {
    if (lineOfFourRow(formation, band) != null) return false;
    if (twoFacedHalves(formation, band) == null) return false;
    bool faces(int row, Facing facing) => formation
        .dancersInRow(row)
        .every((id) => formation.stateOf(id).facing == facing);
    return faces(band.topRow, Facing.down) && faces(band.bottomRow, Facing.up);
  },
);

/// The refusal for a figure that would change the set's grouping while a
/// two-faced line stands ([standsInTwoFacedLine]); [why] says what would
/// change it.
OpError twoFacedLineRegrouped(String name, String why) => OpError(
  ErrorKind.unsupportedParam,
  '$name would leave a two-faced line standing while $why, which is deferred',
);

/// The two halves of a two-faced line standing in [band], or `null` when it
/// holds none: one row's two dancers side by side on one half of the set
/// (`c0`, `c1`) and the other row's on the other half (`c3`, `c4`), as a
/// weave ending in a two-faced line leaves them ([twoFacedLines]), with
/// neither row's two dancers facing opposite ways along the set (a row that
/// does is a wave's pair). Each half is given as its row, its centre column
/// and its side column.
List<(int, int, int)>? twoFacedHalves(
  Formation formation,
  ({int topRow, int bottomRow}) band,
) {
  const east = kColumnCount - 1;
  Set<int> cols(int row) => {
    for (final id in formation.dancersInRow(row)) formation.stateOf(id).col,
  };
  final top = cols(band.topRow);
  final bottom = cols(band.bottomRow);
  if (formation.dancersInRow(band.topRow).length != 2 ||
      formation.dancersInRow(band.bottomRow).length != 2) {
    return null;
  }
  // The two dancers of a half stand side by side as a couple. A row whose
  // two face opposite ways along the set is a wave's pair instead, as a
  // shift beside a wave leaves it (`docs/taxonomy.md` `shift`), and settles
  // as one ([_settledRowHalves]).
  for (final row in [band.topRow, band.bottomRow]) {
    final facings = {
      for (final id in formation.dancersInRow(row))
        formation.stateOf(id).facing,
    };
    if (facings.containsAll(const [Facing.up, Facing.down])) return null;
  }
  const west = {0, 1};
  const eastHalf = {east - 1, east};
  bool same(Set<int> a, Set<int> b) => a.length == b.length && a.containsAll(b);
  if (same(top, west) && same(bottom, eastHalf)) {
    return [(band.topRow, 1, 0), (band.bottomRow, east - 1, east)];
  }
  if (same(top, eastHalf) && same(bottom, west)) {
    return [(band.topRow, east - 1, east), (band.bottomRow, 1, 0)];
  }
  return null;
}

bool _isSideColumn(int col) => col == 0 || col == kColumnCount - 1;

/// The side column an offset dancer at [col] belongs back in, or `null` when
/// they are not offset at all.
///
/// Returns `null` for a centre dancer whose rank has both side columns free or
/// both filled: neither says which line they stepped out of, and moving them on
/// a guess would put a dancer in a line they were never in. That case cannot
/// arise from any figure here, so it is left alone rather than resolved.
int? _waveHomeColumn(int col, Set<int> occupiedSides) {
  const east = kColumnCount - 1;
  return switch (col) {
    1 => 0,
    3 => east,
    2 => switch ((occupiedSides.contains(0), occupiedSides.contains(east))) {
      (true, false) => east,
      (false, true) => 0,
      _ => null,
    },
    _ => null,
  };
}

/// Swaps the two members of each pair in [pairs].
///
/// Role, number and couple identity travel with each dancer for free: the
/// entity map is keyed by invariant identity, so moving a dancer moves
/// everything held about them (`docs/architecture.md` §6, D2/D3).
///
/// [facing] receives each dancer's prior state, the cell they land in, and the
/// cell their partner lands in, and returns the facing they finish with.
/// Omitted, facing is preserved — the default for the pass/pull family, where
/// a dancer walks forward past the other and keeps their direction.
Formation swapPairs(
  Formation formation,
  List<DancerPair> pairs, {
  Facing Function(DancerState before, Position after, Position other)? facing,
}) {
  final changes = <DancerId, DancerState>{};
  for (final pair in pairs) {
    final stateA = formation.stateOf(pair.a);
    final stateB = formation.stateOf(pair.b);
    final toA = stateB.position;
    final toB = stateA.position;
    changes[pair.a] = stateA.copyWith(
      position: toA,
      facing: facing?.call(stateA, toA, toB),
    );
    changes[pair.b] = stateB.copyWith(
      position: toB,
      facing: facing?.call(stateB, toB, toA),
    );
  }
  return formation.withUpdates(changes);
}

/// Reflects every dancer in each complete hands four across the named axes.
///
/// This one function is the whole axis-swap family. Reflecting [rows] exchanges
/// the band's two rows (`(r0,c) ↔ (r1,c)` — a pass along the set); reflecting
/// [columns] mirrors the matrix left-to-right (`(r,c0) ↔ (r,c4)` — a pass
/// across the set); doing both is the diagonal swap that `right_left_through`,
/// `cross_trails` and a half `star_promenade` all land on.
///
/// Columns are mirrored rather than merely exchanging `c0` and `c4` so the
/// transform stays well defined on a **line of four**, whose dancers occupy the
/// centre columns `c1` and `c3` (`docs/fundamentals.md` §8.1).
///
/// [facing] receives each dancer's prior state, the cell they land in, and the
/// band they land in; omitted, facing is preserved.
Formation reflectBands(
  Formation formation, {
  bool rows = false,
  bool columns = false,
  Facing Function(DancerState before, Position after, Band band)? facing,
}) {
  if (!rows && !columns && facing == null) return formation;

  final changes = <DancerId, DancerState>{};
  for (final band in handsFourBands(formation)) {
    for (final row in [band.topRow, band.bottomRow]) {
      for (final id in formation.dancersInRow(row)) {
        final state = formation.stateOf(id);
        final newRow = rows
            ? (row == band.topRow ? band.bottomRow : band.topRow)
            : row;
        final newCol = columns ? kColumnCount - 1 - state.col : state.col;
        final after = Position(newRow, newCol);
        changes[id] = state.copyWith(
          position: after,
          facing: facing?.call(state, after, band),
        );
      }
    }
  }
  return formation.withUpdates(changes);
}

/// Rewrites the facing of every dancer in a complete hands four, leaving
/// positions untouched.
///
/// The companion to [reflectBands] for the figures whose entire effect is a
/// facing change (`turn_alone`), and for the ones that set facing after a
/// permutation the caller has already applied.
///
/// [facing] returning `null` leaves that dancer's facing alone, which is how
/// a rule that is silent about some dancers (see [focusFacing]) stays silent
/// rather than defaulting.
Formation mapBandFacing(
  Formation formation,
  Facing? Function(DancerId id, DancerState state, Band band) facing,
) {
  final changes = <DancerId, DancerState>{};
  for (final band in handsFourBands(formation)) {
    for (final row in [band.topRow, band.bottomRow]) {
      for (final id in formation.dancersInRow(row)) {
        final state = formation.stateOf(id);
        final next = facing(id, state, band);
        if (next == null || next == state.facing) continue;
        changes[id] = state.copyWith(facing: next);
      }
    }
  }
  return formation.withUpdates(changes);
}

/// Where an across-the-set quarter turn lands [pair] when one of the two
/// stands on a side line (c0 or c4) and the other in the centre column, as
/// after a centre long wave (§8.5.5): along **that side line**, in the band's
/// two rows, the dancer the rotation carries north in the top row, each
/// facing across with the other on the side of [hand], a side long-wave pair.
/// `null` for any other shape. *(Agent's call, 2026-12-08, from Hudson's
/// positions on the Wave Turns sheet for Trip to Joy, 18413: after the women's
/// long wave in the centre, "Partner right shoulder round 3/4" ends with each
/// couple in its own side line, robin above lark.)* The caller checks that
/// the cells are free.
Map<DancerId, DancerState>? quarterTurnAcrossOntoSide(
  Formation formation,
  DancerPair pair, {
  required Hand hand,
  required bool threeQuarters,
}) {
  final a = formation.stateOf(pair.a);
  final b = formation.stateOf(pair.b);
  if (a.row != b.row) return null;
  const centre = kColumnCount ~/ 2;
  const east = kColumnCount - 1;
  final int side;
  if ({a.col, b.col}.containsAll(const [0, centre])) {
    side = 0;
  } else if ({a.col, b.col}.containsAll(const [east, centre])) {
    side = east;
  } else {
    return null;
  }
  final band = handsFourBands(formation)
      .where((band) => a.row == band.topRow || a.row == band.bottomRow)
      .firstOrNull;
  if (band == null) return null;
  final eastGoesSouth = (hand == Hand.right) != threeQuarters;
  final (eastId, westId) = a.col > b.col ? (pair.a, pair.b) : (pair.b, pair.a);
  final (north, south) = eastGoesSouth ? (westId, eastId) : (eastId, westId);
  final northFacing = hand == Hand.right
      ? Facing.acrossEast
      : Facing.acrossWest;
  return {
    north: formation
        .stateOf(north)
        .copyWith(position: Position(band.topRow, side), facing: northFacing),
    south: formation
        .stateOf(south)
        .copyWith(
          position: Position(band.bottomRow, side),
          facing: northFacing.reversed,
        ),
  };
}

/// Where a quarter turn lands [pair] standing on a **diagonal** of one hands
/// four, one dancer on each side line and one in each of the band's rows, with
/// the hands four's other two dancers in its other two corners; or `null`
/// when it cannot.
///
/// *(Hudson's positioning-sheet note on The Chinese Shoe Breakdown, Caller's
/// Box 1012, 2026-12-09: "From the sides, a quarter turn either travels three
/// columns forward, or wraps around a corner.")* Each dancer travels to the
/// next corner of the hands four the way the turn goes (counter-clockwise for
/// the left hand's quarter, clockwise for the right's; three quarters is a
/// quarter the other way), and stops in the inner column on that corner's side
/// (c1 or c3): a quarter carrying a dancer along their side line keeps their
/// side, one carrying them across the set takes them to the other side. The
/// pair ends as the centres of the band's short waves, holding [hand], and the
/// two who were not turning stay on their side lines as the waves' ends.
///
/// Hudson's drawing compresses the result into one side per row (the larks of
/// The Chinese Shoe Breakdown beside their partners). The agent's call is to
/// keep §8.5.1's layout instead, one dancer on each side of each row, so the
/// waves settle and read as any short wave does. Each end takes the other row
/// of its own side line, and everyone faces as the wave rests, the top row
/// Down and the bottom row Up *(agent's calls)*. The turners' rows are those
/// in which the centres hold [hand] (a left-hand centre stands in c1 in the
/// top row and c3 in the bottom row, §8.5.1's right-hand wave), so a right ¾
/// reaches the same sides as a left ¼ in the other rows *(Hudson ruled
/// 2026-12-09)*.
///
/// Everyone in the hands four must face into it along the set, the top row
/// Down and the bottom row Up, as neighbours do, and neither of the other two
/// may be in [turning], the dancers the figure turns; the caller checks no
/// other pair claims the cells.
Map<DancerId, DancerState>? quarterTurnAcrossToCorners(
  Formation formation,
  DancerPair pair, {
  required Hand hand,
  required bool threeQuarters,
  required Set<DancerId> turning,
}) {
  final a = formation.stateOf(pair.a);
  final b = formation.stateOf(pair.b);
  const east = kColumnCount - 1;
  if (a.row == b.row) return null;
  if (!{a.col, b.col}.containsAll(const [0, east])) return null;
  final band = handsFourBands(formation)
      .where(
        (band) => [
          a.row,
          b.row,
        ].every((row) => row == band.topRow || row == band.bottomRow),
      )
      .firstOrNull;
  if (band == null) return null;
  // The other two stand in the other two corners, and do not turn.
  final ends = <DancerId>[];
  for (final row in [band.topRow, band.bottomRow]) {
    final ids = formation.dancersInRow(row);
    if (ids.length != 2) return null;
    for (final id in ids) {
      if (id == pair.a || id == pair.b) continue;
      if (turning.contains(id)) return null;
      final col = formation.stateOf(id).col;
      if (col != 0 && col != east) return null;
      ends.add(id);
    }
  }
  if (ends.length != 2) return null;
  // Everyone in the hands four faces into it along the set, the top row Down
  // and the bottom row Up, as neighbours do: the turners meet with their
  // hold along the set, so their quarter ends across it. A pair facing
  // across (a Becket diagonal) turns into the centre column instead
  // *(agent's call: turning every diagonal pair to the corners lost dances
  // such as Half Nelson, Caller's Box 8039)*.
  for (final (row, facing) in [
    (band.topRow, Facing.down),
    (band.bottomRow, Facing.up),
  ]) {
    for (final id in formation.dancersInRow(row)) {
      if (formation.stateOf(id).facing != facing) return null;
    }
  }
  // Counter-clockwise seen from above, the corners run top-east, top-west,
  // bottom-west, bottom-east. On the diagonal through top-east a
  // counter-clockwise quarter crosses the set; on the other it runs along the
  // side line. Clockwise is the reverse.
  final counterClockwise = (hand == Hand.left) != threeQuarters;
  final topDancer = a.row < b.row ? a : b;
  final onTopEastDiagonal = topDancer.col == east;
  final crosses = onTopEastDiagonal == counterClockwise;
  // The centres hold [hand]: a left-hand centre pair stands west in the top
  // row and east in the bottom row (§8.5.1's right-hand wave), a right-hand
  // pair the other way round.
  final westRow = hand == Hand.left ? band.topRow : band.bottomRow;
  final eastRow = westRow == band.topRow ? band.bottomRow : band.topRow;
  Facing restingIn(int row) => row == band.topRow ? Facing.down : Facing.up;
  final landing = <DancerId, DancerState>{};
  for (final (id, state, other) in [(pair.a, a, b), (pair.b, b, a)]) {
    final side = crosses ? other.col : state.col;
    final row = side == 0 ? westRow : eastRow;
    landing[id] = state.copyWith(
      position: Position(row, side == 0 ? 1 : east - 1),
      facing: restingIn(row),
    );
  }
  if (landing[pair.a]!.position.col == landing[pair.b]!.position.col) {
    return null;
  }
  for (final id in ends) {
    final state = formation.stateOf(id);
    final row = state.col == 0 ? eastRow : westRow;
    landing[id] = state.copyWith(
      position: Position(row, state.col),
      facing: restingIn(row),
    );
  }
  return landing;
}

/// Where an across-the-set quarter turn lands [pair], or `null` when it cannot.
///
/// A pair standing across the set (whichever way they face: the landing sets
/// the facing) that turns a quarter (or three quarters) ends standing **along** it, in the centre column: the centre long
/// wave of §8.5.5, the dancer the rotation carries north in the band's top row,
/// both facing across and holding [hand]. The two must share one hands four's
/// band, and its two centre cells must be free once [pair] has left its own.
/// *(User-ruled 2026-12-01.)*
Map<DancerId, DancerState>? quarterTurnAcrossIntoCentre(
  Formation formation,
  DancerPair pair, {
  required Hand hand,
  required bool threeQuarters,
}) {
  final a = formation.stateOf(pair.a);
  final b = formation.stateOf(pair.b);
  if (a.col == b.col) return null;
  final band = handsFourBands(formation)
      .where(
        (band) => [
          a.row,
          b.row,
        ].every((row) => row == band.topRow || row == band.bottomRow),
      )
      .firstOrNull;
  if (band == null) return null;
  const centre = kColumnCount ~/ 2;
  for (final row in [band.topRow, band.bottomRow]) {
    final there = formation.dancerAt(Position(row, centre));
    if (there != null && there != pair.a && there != pair.b) return null;
  }
  // Clockwise (a right hand's quarter) carries the eastern dancer south.
  final eastGoesSouth = (hand == Hand.right) != threeQuarters;
  final (east, west) = a.col > b.col ? (pair.a, pair.b) : (pair.b, pair.a);
  final (north, south) = eastGoesSouth ? (west, east) : (east, west);
  // Holding right hands, the northern dancer faces east (their right hand is
  // to the south); holding left, west.
  final northFacing = hand == Hand.right
      ? Facing.acrossEast
      : Facing.acrossWest;
  return {
    north: formation
        .stateOf(north)
        .copyWith(position: Position(band.topRow, centre), facing: northFacing),
    south: formation
        .stateOf(south)
        .copyWith(
          position: Position(band.bottomRow, centre),
          facing: northFacing.reversed,
        ),
  };
}
