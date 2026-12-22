/// Compiling a four-facing-four dance (`docs/fundamentals.md` §13).
///
/// A four-facing-four hands eight is two Duple Improper hands fours side by
/// side, one in each half of the row ([fourFacingFourSides]). So the set is
/// danced as two Duple Improper **lanes**, the west groups of four and the
/// east ones, each folded by the ordinary engine ([FigureFold]) with the
/// figures that a group of four dances on its own. Only a figure danced by
/// more than one group of four ([EightGroup]) puts the lanes back together
/// into the hands eight, moves the dancers there, and splits them again by
/// where they then stand.
///
/// A lane names its couples by their index halved, so the two couples in a
/// row, which travel together, are the same couple to it. That is what lets a
/// couple swap sides with the other couple in its row and still progress as
/// the oracle expects *(Hudson, 2026-12-21: "couples may swap sides with the
/// other couple in their row (their trail buddies) each time through the
/// dance")*, without any rule of its own.
library;

import 'dart:math' show max, min;

import '../domain/couple_number.dart';
import '../domain/dancer.dart';
import '../domain/facing.dart';
import '../domain/formation.dart';
import '../domain/formation_type.dart';
import '../domain/position.dart';
import '../domain/role.dart';
import '../domain/starting_formations.dart';
import '../geometry/geometry.dart';
import '../ops/diagnostics.dart';
import '../ops/operation.dart';
import '../ops/params.dart';
import '../ops/transforms.dart';
import 'compile_result.dart';
import 'compiler.dart';
import 'figure_fold.dart';
import 'invocation.dart';
import 'result.dart';
import 'success_criterion.dart';

/// One group-of-four lane of a four-facing-four set: its Duple Improper
/// state, in the lane's own couple names, and who each of them is in the
/// hands eight.
typedef _Lane = ({Formation state, Map<DancerId, DancerId> dancers});

/// Compiles [dance], whose formation is [FormationType.fourFacingFour].
///
/// [onStep], when given, is handed the hands eight after each figure, for
/// tracing a dance step by step.
CompileResult compileFourFacingFour(
  Dance dance, {
  void Function(int index, Formation eight)? onStep,
}) {
  final warnings = [...dance.warnings];
  final handsEight = dance.requiredHandsFour;
  var lanes = _startLanes(handsEight);
  final folds = [for (final _ in lanes) FigureFold()];
  for (var index = 0; index < dance.figures.length; index++) {
    final figure = dance.figures[index];
    CompileError refused(OpError error) => CompileError(
      opIndex: index,
      opName: figure.name,
      error: error,
      warnings: warnings,
    );
    final group = figure.group;
    if (group == null || group == EightGroup.alongTheSet) {
      final along = group == EightGroup.alongTheSet;
      final next = <_Lane>[];
      for (var side = 0; side < lanes.length; side++) {
        final lane = lanes[side];
        final fold = folds[side];
        final before = fold.copy();
        if (figure.operation.dancerSets.contains(WhoSet.partners)) {
          if (_partnersApart(lane) case final apart?) return refused(apart);
        }
        if (along) {
          switch (_danceTurned(fold, figure, lane.state, index)) {
            case Ok(:final value):
              next.add((state: value, dancers: lane.dancers));
              continue;
            case Err(:final error):
              return refused(error);
          }
        }
        switch (fold.step(figure, lane.state, index: index)) {
          case Ok(:final value):
            next.add((state: value, dancers: lane.dancers));
          case Err(:final error):
            // Two dancers side by side in a row of a group of four stand as
            // close as two in a column do, so a pair figure the Duple
            // Improper reading refuses there is danced with the group of
            // four turned a quarter, and turned back after it (§13.3).
            final turned = _pairFigures.contains(figure.operation.runtimeType)
                ? _danceTurned(before, figure, lane.state, index)
                : null;
            if (turned case Ok(:final value)) {
              folds[side] = before;
              next.add((state: value, dancers: lane.dancers));
            } else {
              return refused(error);
            }
        }
      }
      lanes = next;
      if (onStep != null) {
        if (_merge(lanes) case Ok(:final value)) onStep(index, value);
      }
      continue;
    }
    final merged = _merge(lanes);
    if (merged case Err(:final error)) return refused(error);
    final eight = (merged as Ok<Formation, OpError>).value;
    final danced = _danceEight(
      figure,
      group,
      eight,
      bands: handsFourBands(lanes.first.state),
      progressions: folds.first.progressions,
    );
    if (danced case Err(:final error)) return refused(error);
    final split = _split((danced as Ok<Formation, OpError>).value);
    if (split case Err(:final error)) return refused(error);
    lanes = (split as Ok<List<_Lane>, OpError>).value;
    if (figure.progression) {
      // The figure moved the dancers; the change-over at the ends is each
      // lane's own, so it is run there as a flagged figure that moves no one.
      final next = <_Lane>[];
      for (var side = 0; side < lanes.length; side++) {
        final lane = lanes[side];
        final changeOver = OperationInvocation(
          StandStill(beats: 0),
          progression: true,
        );
        switch (folds[side].step(changeOver, lane.state, index: index)) {
          case Ok(:final value):
            next.add((state: value, dancers: lane.dancers));
          case Err(:final error):
            return refused(error);
        }
      }
      lanes = next;
    }
    if (onStep != null) {
      if (_merge(lanes) case Ok(:final value)) onStep(index, value);
    }
  }

  // Both lanes fold the same figures, so the first lane's unfinished holds
  // stand for both.
  warnings.addAll([
    for (final index in folds.first.unfinished)
      Warning(WarningKind.heldProgressionUnfinished, opIndex: index),
  ]);
  final finished = [
    for (var side = 0; side < lanes.length; side++)
      (
        state: folds[side].finished(lanes[side].state),
        dancers: lanes[side].dancers,
      ),
  ];
  final last = dance.figures.length - 1;
  final merged = _merge(finished);
  if (merged case Err(:final error)) {
    return CompileError(
      opIndex: last,
      opName: dance.figures[last].name,
      error: error,
      warnings: warnings,
    );
  }
  final actual = (merged as Ok<Formation, OpError>).value;
  final laneStart = startingFormation(
    FormationType.dupleImproper,
    handsFour: handsEight,
  );
  final laneExpected = dance.success.expected(laneStart);
  // The lanes are read again with every couple under its own name, so the
  // check compares each couple with where the oracle expects it.
  final judgedLanes = _split(actual, canonical: true);
  if (judgedLanes case Err()) {
    return Mismatch(
      actual: actual,
      expected: _expectedEight(laneExpected, _startLanes(handsEight)),
      warnings: warnings,
    );
  }
  final canonicalLanes = (judgedLanes as Ok<List<_Lane>, OpError>).value;
  final expected = _expectedEight(laneExpected, canonicalLanes);
  // A "Swap sides" dance trades each couple to the other side of its row on
  // every progression, and any other keeps it on its own side *(Hudson,
  // 2026-12-21: "trail buddies swap within their roles as a part of the
  // progression")*. A couple waiting out at an end is not held to it, since
  // it sat out the change-over that swaps (agent's call).
  final rounds = (dance.success as ProgressionCriterion).count;
  final swapped = dance.swapsSides && rounds.isOdd;
  for (var side = 0; side < canonicalLanes.length; side++) {
    for (final MapEntry(key: local, value: global)
        in canonicalLanes[side].dancers.entries) {
      if (canonicalLanes[side].state.stateOf(local).waitingOut) continue;
      if ((global.coupleIndex % 2 != side) != swapped) {
        return Mismatch(
          actual: actual,
          expected: expected,
          warnings: [
            ...warnings,
            Warning(
              WarningKind.fourFacingFourSides,
              detail: swapped
                  ? '$global did not swap sides with the other couple in '
                        'its row'
                  : '$global swapped sides, which the dance does not say',
            ),
          ],
        );
      }
    }
  }
  for (final lane in canonicalLanes) {
    // A lane's couples are named by their index halved, so a lark and robin
    // from the two couples of one row would pass as a couple there. They
    // must be partners in the hands eight too.
    if (!_partnersTogether(lane)) {
      return Mismatch(actual: actual, expected: expected, warnings: warnings);
    }
    // Each lane's judgement adds what it noticed (a column offset, a couple
    // changed over at an end) to the warnings already gathered.
    final judged = judgeEnd(lane.state, laneExpected, warnings: [...warnings]);
    if (judged is! Compiled) {
      return Mismatch(actual: actual, expected: expected, warnings: warnings);
    }
    for (final warning in judged.warnings.skip(warnings.length)) {
      warnings.add(warning);
    }
  }
  return Compiled(actual, warnings: warnings);
}

/// A refusal when a dancer of [lane] has their partner in the other lane, on
/// the other side of the hands eight, or `null` when every dancer there has
/// theirs in it.
///
/// A lane names a couple by its index halved, so the two couples of a row
/// share a name there. A figure for partners danced in a lane would then
/// pair a dancer with their partner's trail buddy, or find no pair and move
/// nobody, so it is refused instead.
OpError? _partnersApart(_Lane lane) {
  final here = lane.dancers.values.toSet();
  for (final MapEntry(key: local, value: id) in lane.dancers.entries) {
    if (lane.state.stateOf(local).waitingOut) continue;
    final partner = DancerId(
      id.coupleIndex,
      id.role == Role.lark ? Role.robin : Role.lark,
    );
    if (!here.contains(partner)) {
      return OpError(
        ErrorKind.whoMismatch,
        '$id and their partner $partner stand on different sides of the '
        'hands eight, so a figure for partners is refused there (§13.2)',
      );
    }
  }
  return null;
}

/// The lanes of the starting set.
List<_Lane> _startLanes(int handsEight) => switch (_split(
  startingFormation(FormationType.fourFacingFour, handsFour: handsEight),
  canonical: true,
)) {
  Ok(:final value) => value,
  Err(:final error) => throw StateError('unsplittable start: $error'),
};

/// Whether every couple [lane] names is one couple of the hands eight.
bool _partnersTogether(_Lane lane) {
  final couples = <int, int>{};
  for (final MapEntry(key: local, value: global) in lane.dancers.entries) {
    final seen = couples.putIfAbsent(
      local.coupleIndex,
      () => global.coupleIndex,
    );
    if (seen != global.coupleIndex) return false;
  }
  return true;
}

/// The hands eight the lanes are expected to end in: each lane's expected
/// state with its couples named as the couples now in that lane.
Formation _expectedEight(Formation laneExpected, List<_Lane> lanes) {
  final dancers = <DancerId, DancerState>{};
  for (var side = 0; side < lanes.length; side++) {
    for (final MapEntry(key: local, value: global)
        in lanes[side].dancers.entries) {
      final state = laneExpected[local];
      if (state == null) continue;
      dancers[global] = state.movedTo(
        Position(state.row, fourFacingFourColumn(side, state.col)),
      );
    }
  }
  return Formation(
    type: FormationType.fourFacingFour,
    rowCount: laneExpected.rowCount,
    dancers: dancers,
  );
}

/// [eight] split into its west and east lanes by where each dancer stands.
///
/// Refused when a dancer stands in the centre column.
///
/// A couple whose row partner already holds its name in a lane is named
/// afresh there, past every name the start uses; under [canonical], as the
/// end check reads the lanes, that is refused instead.
Result<List<_Lane>, OpError> _split(Formation eight, {bool canonical = false}) {
  final lanes = <_Lane>[];
  for (final side in fourFacingFourSides) {
    final states = <DancerId, DancerState>{};
    final dancers = <DancerId, DancerId>{};
    // Each couple's dancers in this lane, couple by couple, so partners are
    // named as one couple wherever they stand.
    final byCouple = <int, List<DancerId>>{};
    for (final MapEntry(key: id, value: state) in eight.dancers.entries) {
      final col = state.col;
      if (col == 2) {
        return Err(
          OpError(
            ErrorKind.unsupportedParam,
            '$id stands in the centre column of the hands eight, which no '
            'group of four reads (§13)',
          ),
        );
      }
      if ((col < 2 ? 0 : 1) != side) continue;
      byCouple.putIfAbsent(id.coupleIndex, () => []).add(id);
    }
    var spare = eight.rowCount;
    for (final couple in byCouple.keys.toList()..sort()) {
      final ids = byCouple[couple]!;
      // A couple is named by its index halved, as at the start, unless the
      // other couple of its row already holds that name for a dancer of the
      // same role here: then it takes a name of its own, so the two are not
      // read as one couple.
      var index = couple ~/ 2;
      if (canonical ||
          ids.any((id) => dancers.containsKey(DancerId(index, id.role)))) {
        if (canonical &&
            ids.any((id) => dancers.containsKey(DancerId(index, id.role)))) {
          return Err(
            OpError(
              ErrorKind.unsupportedParam,
              '${ids.first} and the dancer of the other couple in their row '
              'stand in one group of four (§13)',
            ),
          );
        }
        if (!canonical) index = spare++;
      }
      for (final id in ids) {
        final local = DancerId(index, id.role);
        final state = eight.stateOf(id);
        dancers[local] = id;
        states[local] = state.movedTo(
          Position(
            state.row,
            state.col % 3 == 0 ? Position.westColumn : Position.eastColumn,
          ),
        );
      }
    }
    lanes.add((
      state: Formation(
        type: FormationType.dupleImproper,
        rowCount: eight.rowCount,
        dancers: states,
      ),
      dancers: dancers,
    ));
  }
  return Ok(lanes);
}

/// The hands eight [lanes] stand in, once each has settled any wave offsets
/// back onto its side columns.
Result<Formation, OpError> _merge(List<_Lane> lanes) {
  final dancers = <DancerId, DancerState>{};
  for (var side = 0; side < lanes.length; side++) {
    final lane = lanes[side];
    final settled = normalizeWaveOffsets(lane.state);
    for (final MapEntry(key: local, value: state) in settled.dancers.entries) {
      if (!state.position.isSideColumn) {
        return Err(
          OpError(
            ErrorKind.unsupportedParam,
            '${lane.dancers[local]} stands between the sides of a group of '
            'four, which a figure for the whole hands eight cannot start '
            'from yet (§13)',
          ),
        );
      }
      dancers[lane.dancers[local]!] = state.movedTo(
        Position(state.row, fourFacingFourColumn(side, state.col)),
      );
    }
  }
  return Ok(
    Formation(
      type: FormationType.fourFacingFour,
      rowCount: lanes.first.state.rowCount,
      dancers: dancers,
    ),
  );
}

/// The ring of eight of a hands eight in [band], clockwise from the top
/// left: along the top row west to east, then back along the bottom row.
List<Position> _ringOfEight(({int topRow, int bottomRow}) band) => [
  for (final col in [0, 1, 3, 4]) Position(band.topRow, col),
  for (final col in [4, 3, 1, 0]) Position(band.bottomRow, col),
];

/// Dances [figure] by [group] of each hands eight in [bands].
Result<Formation, OpError> _danceEight(
  OperationInvocation figure,
  EightGroup group,
  Formation eight, {
  required List<({int topRow, int bottomRow})> bands,
  required int progressions,
}) {
  final operation = figure.operation;
  switch (group) {
    case EightGroup.allEight:
      return switch (operation) {
        Circle(:final turn, :final places, :final eighths) => Ok(
          _rotateRings(
            eight,
            bands,
            steps: turn.ringSign * (eighths ?? places * 2),
          ),
        ),
        // A balance, or going forward and back, leaves everyone in place.
        StandStill() || BalanceTheRing() => Ok(eight),
        _ => Err(
          OpError(
            ErrorKind.unsupportedParam,
            '${operation.name} by all eight of a four-facing-four hands eight '
            'is deferred (§13)',
          ),
        ),
      };
    case EightGroup.alongTheSet:
      throw StateError('danced by each group of four, not the hands eight');
    case EightGroup.role1s || EightGroup.role2s:
      if (operation is! Star) {
        return Err(
          OpError(
            ErrorKind.unsupportedParam,
            '${operation.name} by the ${group.key} of a four-facing-four '
            'hands eight is deferred (§13)',
          ),
        );
      }
      return Ok(
        _rotateRings(
          eight,
          bands,
          steps: (operation.hand == Hand.left ? 1 : -1) * operation.places,
          role: group == EightGroup.role1s ? Role.lark : Role.robin,
        ),
      );
    case EightGroup.centreFour:
      return _danceInPairs(operation, eight, const [(1, 3)], progressions);
    case EightGroup.endFour:
      return _danceInPairs(operation, eight, const [(0, 4)], progressions);
    case EightGroup.trailBuddies:
      return _danceInPairs(operation, eight, const [
        (1, 3),
        (0, 4),
      ], progressions);
    case EightGroup.opposites:
      if (figure.progression) {
        return Err(
          OpError(
            ErrorKind.unsupportedParam,
            '${operation.name} with second corners as the progression is '
            'deferred (§13.6)',
          ),
        );
      }
      return _danceWithOpposites(operation, eight, bands);
    // The figure names the corners as neighbours: the dancers sharing a
    // column of a view. Where the corners stand side by side in a row
    // instead, the view is danced turned a quarter, so they share one.
    case EightGroup.firstCorners || EightGroup.thirdCorners:
      if (!_cornerFigures.contains(operation.runtimeType)) {
        return Err(
          OpError(
            ErrorKind.unsupportedParam,
            '${operation.name} with corners in a four-facing-four hands '
            'eight is deferred (§13.6)',
          ),
        );
      }
      return _danceInPairs(
        operation,
        eight,
        const [(0, 4), (1, 3)],
        progressions,
        corners: true,
        turned: group == EightGroup.firstCorners
            ? const {(1, 3)}
            : const {(0, 4)},
      );
  }
}

/// The figures a dancer dances with a corner, in place: the only ones read
/// with corners, since a figure that travels (a pass through, a promenade, a
/// roll away) would carry the view's own along and across into the hands
/// eight (§13.6).
const Set<Type> _cornerFigures = {
  Swing,
  DoSiDo,
  Allemande,
  BoxTheGnat,
  Balance,
  PullByDancers,
  ShoulderRound,
  TwoHandTurn,
};

/// The place of each dancer's first corner, C1, in [band]: "the person next
/// to you that isn't your partner" — at an end of a line, the dancer in the
/// same column; in the centre, the dancer across the empty column *(Hudson,
/// 2026-12-21)*.
Position _firstCornerPlace(
  Position place,
  ({int topRow, int bottomRow}) band,
) => switch (place.col) {
  1 => Position(place.row, 3),
  3 => Position(place.row, 1),
  _ => Position(
    place.row == band.topRow ? band.bottomRow : band.topRow,
    place.col,
  ),
};

/// Whether [a] and [b] stand side by side in a row of one group of four.
///
/// That is the only way two opposites stand next to each other: across the
/// empty centre column, or in one column, stands a first corner, whom the
/// definition of C2 excludes.
bool _sideBySide(Position a, Position b) =>
    a.row == b.row && a.col != b.col && (a.col < 2) == (b.col < 2);

/// Dances [operation] by each dancer of each complete hands eight in [bands]
/// with their opposite, the second corner C2 (§13.6).
///
/// C2 is worked out as Hudson defined it, from where the dancers stand: "the
/// person that is neither your C1 nor the partner of your partner's C1".
/// The two must already stand next to each other, side by side in a row of
/// one group of four *(Hudson, 2026-12-22: "A
/// C2 swing should start from positions where dancers are already next to
/// their second corners, if they're not, we probably have another bug")*,
/// so a pair that is not is refused, and nobody is moved to make it fit.
/// The pair then dances where it stands:
///
/// - a balance, or a whole number of allemande or do-si-do turns, leaves
///   the pair in place;
/// - an odd number of half turns trades them: an allemande turns each
///   dancer round, as a turn does, while a do-si-do keeps each dancer's
///   facing, as a pull by does;
/// - a swing leaves them in the two places they stand, the lark on the
///   left, facing the other line, as a row pair of a group of four danced
///   turned a quarter does (§13.3) *(agent's call)*.
///
/// Anything else is deferred: a quarter turn, a swing with a stated facing,
/// a two-hand turn (which ends with the pair facing each other), a shoulder
/// round (whose facing follows the shoulder) and a box the gnat.
Result<Formation, OpError> _danceWithOpposites(
  Operation operation,
  Formation eight,
  List<({int topRow, int bottomRow})> bands,
) {
  OpError deferred(String why) => OpError(
    ErrorKind.unsupportedParam,
    '${operation.name} with second corners in a four-facing-four hands '
    'eight $why is deferred (§13.6)',
  );
  OpError refused(String why) => OpError(
    ErrorKind.whoMismatch,
    '$why, so ${operation.name} with second corners is refused (§13.6)',
  );
  // The figure names the pair as neighbours; any other pairing it carries
  // is not this one.
  final named = operation.dancerSets.toList();
  if (named.length != 1 || named.single != WhoSet.neighbors) {
    return Err(deferred('naming ${named.map((who) => who?.key).join(', ')}'));
  }
  // Whether the pair trades places, and whether each then turns round.
  (bool, bool)? halves(double turn, {required bool turns}) =>
      turn * 2 == (turn * 2).roundToDouble()
      ? ((turn * 2).round().isOdd, turns)
      : null;
  final (bool trades, bool turnsRound)? amount = switch (operation) {
    Balance() => (false, false),
    Allemande(:final turn, amongNeighbours: null) => halves(turn, turns: true),
    DoSiDo(circling: final turn) => halves(turn, turns: false),
    PullByDancers() => (true, false),
    _ => null,
  };
  final swing = operation is Swing;
  if (swing &&
      (operation.face != FaceDirection.towardSet ||
          operation.where != SwingWhere.sides)) {
    return Err(
      deferred(
        'ending ${operation.where == SwingWhere.sides ? 'facing ${operation.face.key}' : 'in the centre'}',
      ),
    );
  }
  if (amount == null && !swing) return Err(deferred('by this amount'));
  final changes = <DancerId, DancerState>{};
  for (final band in bands) {
    final ring = _ringOfEight(band);
    if (ring.any((cell) => eight.dancerAt(cell) == null)) continue;
    final at = {for (final cell in ring) cell: eight.dancerAt(cell)!};
    final placeOf = {
      for (final MapEntry(:key, :value) in at.entries) value: key,
    };
    // The dancer's partner, or the dancer when the partner is elsewhere.
    DancerId partnerOf(DancerId id) => placeOf.keys.firstWhere(
      (other) => other.coupleIndex == id.coupleIndex && other != id,
      orElse: () => id,
    );
    DancerId firstCorner(DancerId id) =>
        at[_firstCornerPlace(placeOf[id]!, band)]!;
    DancerId? secondCorner(DancerId dancer) {
      final partner = partnerOf(dancer);
      final c1 = firstCorner(dancer);
      final c3 = partnerOf(firstCorner(partner));
      final candidates = [
        for (final other in placeOf.keys)
          if (other.role != dancer.role &&
              other != partner &&
              other != c1 &&
              other != c3)
            other,
      ];
      return candidates.length == 1 ? candidates.single : null;
    }

    final done = <DancerId>{};
    for (final dancer in placeOf.keys) {
      if (done.contains(dancer)) continue;
      final partner = partnerOf(dancer);
      if (partner == dancer) {
        return Err(refused('$dancer\'s partner is not in their hands eight'));
      }
      final c2 = secondCorner(dancer);
      // Each must be the other's: a second corner is a pair.
      if (c2 == null || secondCorner(c2) != dancer) {
        return Err(refused('$dancer has no one opposite in their hands eight'));
      }
      final place = placeOf[dancer]!;
      final otherPlace = placeOf[c2]!;
      if (!_sideBySide(place, otherPlace)) {
        return Err(
          refused(
            '$dancer and their second corner $c2 are not next to each other '
            '(r${place.row},c${place.col} and r${otherPlace.row},'
            'c${otherPlace.col})',
          ),
        );
      }
      done.addAll([dancer, c2]);
      final state = eight.stateOf(dancer);
      final otherState = eight.stateOf(c2);
      if (swing) {
        final (lark, robin) = dancer.role == Role.lark
            ? (dancer, c2)
            : (c2, dancer);
        // Facing the other line, the lark on the left: east in the top row
        // (facing down), west in the bottom row (facing up).
        final facing = place.row == band.topRow ? Facing.down : Facing.up;
        final west = Position(place.row, min(place.col, otherPlace.col));
        final east = Position(place.row, max(place.col, otherPlace.col));
        final (larkPlace, robinPlace) = facing == Facing.down
            ? (east, west)
            : (west, east);
        changes[lark] = eight
            .stateOf(lark)
            .copyWith(position: larkPlace, facing: facing);
        changes[robin] = eight
            .stateOf(robin)
            .copyWith(position: robinPlace, facing: facing);
        continue;
      }
      final (trades, turnsRound) = amount!;
      if (!trades) continue;
      for (final (id, mine, theirs) in [
        (dancer, state, otherState),
        (c2, otherState, state),
      ]) {
        changes[id] = mine.copyWith(
          position: theirs.position,
          facing: turnsRound ? mine.facing.reversed : mine.facing,
        );
      }
    }
  }
  return Ok(eight.withUpdates(changes));
}

/// [eight] with each complete ring of eight in [bands] turned [steps] places:
/// positive counter-clockwise, as [rotateHandsFourRings] counts.
///
/// With a [role], only the four dancers of that role move, around the cells
/// they stand in, in ring order: the star of the larks or the robins in the
/// middle of the hands eight, [steps] counting a quarter as one.
Formation _rotateRings(
  Formation eight,
  List<({int topRow, int bottomRow})> bands, {
  required int steps,
  Role? role,
}) {
  final changes = <DancerId, DancerState>{};
  for (final band in bands) {
    var ring = _ringOfEight(band);
    if (ring.any((cell) => eight.dancerAt(cell) == null)) continue;
    if (role != null) {
      ring = [
        for (final cell in ring)
          if (eight.dancerAt(cell)!.role == role) cell,
      ];
    }
    final offset = steps % ring.length;
    if (offset == 0) continue;
    final occupants = [for (final cell in ring) eight.dancerAt(cell)];
    for (var k = 0; k < ring.length; k++) {
      final mover = occupants[(k + offset) % ring.length]!;
      changes[mover] = eight
          .stateOf(mover)
          .copyWith(position: ring[k], facing: Facing.flexible);
    }
  }
  return eight.withUpdates(changes);
}

/// Dances [operation] by the dancers in each pair of columns in [pairs], as
/// a Duple Improper set whose couples are the pairs standing in each row:
/// the centre four (c1 and c3), or the ends of the lines (c0 and c4).
///
/// With [corners], the figure is danced by each dancer with a corner
/// (§13.6), named as their neighbour: the view names and numbers each dancer
/// by the row they stand in, as a Duple Improper set would, so whoever shares
/// a column of a hands four are neighbours, and their own numbers come back
/// after. A pair of columns in [turned] is first turned a quarter, each of
/// its groups of four, and turned back after (§13.3), so that the dancers
/// side by side in a row are the ones sharing a column. A pair that would be
/// partners is refused: a corner is never your partner.
Result<Formation, OpError> _danceInPairs(
  Operation operation,
  Formation eight,
  List<(int, int)> pairs,
  int progressions, {
  bool corners = false,
  Set<(int, int)> turned = const {},
}) {
  var result = eight;
  for (final (west, east) in pairs) {
    final states = <DancerId, DancerState>{};
    final dancers = <DancerId, DancerId>{};
    for (final MapEntry(key: id, value: state) in result.dancers.entries) {
      if (state.col != west && state.col != east) continue;
      final local = DancerId(state.row, id.role);
      if (dancers.containsKey(local)) {
        return Err(
          OpError(
            ErrorKind.whoMismatch,
            '$id and ${dancers[local]} stand side by side, so they are not a '
            'pair to dance ${operation.name} as a couple (§13)',
          ),
        );
      }
      dancers[local] = id;
      states[local] = state.movedTo(
        Position(
          state.row,
          state.col == west ? Position.westColumn : Position.eastColumn,
        ),
      );
    }
    var view = Formation(
      type: FormationType.dupleImproper,
      rowCount: eight.rowCount,
      dancers: states,
    );
    final turn = turned.contains((west, east));
    Map<DancerId, DancerId>? renamed;
    if (corners) {
      final placed = turn ? _quarterTurned(view, clockwise: true) : view;
      final bands = handsFourBands(placed);
      final topRows = {for (final band in bands) band.topRow};
      renamed = {};
      final placedStates = <DancerId, DancerState>{};
      for (final MapEntry(key: local, value: state) in placed.dancers.entries) {
        final name = DancerId(state.row, local.role);
        if (renamed.containsKey(name)) {
          return Err(
            OpError(
              ErrorKind.whoMismatch,
              '${dancers[local]} and ${dancers[renamed[name]]} would share a '
              'place in the view of their corners, so they are not a pair to '
              'dance ${operation.name} with (§13.6)',
            ),
          );
        }
        renamed[name] = local;
        placedStates[name] = state.copyWith(
          number: topRows.contains(state.row)
              ? CoupleNumber.one
              : CoupleNumber.two,
        );
      }
      // A corner is never your partner (Hudson, 2026-12-21: "the person
      // next to you that isn't your partner").
      for (final band in bands) {
        for (final col in [Position.westColumn, Position.eastColumn]) {
          final top = placed.dancerAt(Position(band.topRow, col));
          final bottom = placed.dancerAt(Position(band.bottomRow, col));
          if (top == null || bottom == null) continue;
          if (dancers[top]!.coupleIndex == dancers[bottom]!.coupleIndex) {
            return Err(
              OpError(
                ErrorKind.whoMismatch,
                '${dancers[top]} and ${dancers[bottom]} stand as each '
                "other's corners but are partners, so ${operation.name} with "
                'corners is refused (§13.6)',
              ),
            );
          }
        }
      }
      view = Formation(
        type: FormationType.dupleImproper,
        rowCount: eight.rowCount,
        dancers: placedStates,
      );
    }
    final danced = operation.apply(view, progressions: progressions);
    if (danced case Err(:final error)) return Err(error);
    var settled = normalizeWaveOffsets(
      (danced as Ok<Formation, OpError>).value,
    );
    if (renamed != null) {
      settled = Formation(
        type: FormationType.dupleImproper,
        rowCount: eight.rowCount,
        dancers: {
          for (final MapEntry(key: name, value: state)
              in settled.dancers.entries)
            renamed[name]!: state.copyWith(
              number: states[renamed[name]!]!.number,
            ),
        },
      );
      if (turn) settled = _quarterTurned(settled, clockwise: false);
    }
    final changes = <DancerId, DancerState>{};
    for (final MapEntry(key: local, value: state) in settled.dancers.entries) {
      if (!state.position.isSideColumn) {
        return Err(
          OpError(
            ErrorKind.unsupportedParam,
            '${operation.name} leaves ${dancers[local]} between the columns '
            'of the hands eight, which is deferred (§13)',
          ),
        );
      }
      changes[dancers[local]!] = state.movedTo(
        Position(state.row, state.col == Position.westColumn ? west : east),
      );
    }
    result = result.withUpdates(changes);
  }
  return Ok(result);
}

/// [figure] danced by [fold] in [lane] turned a quarter, and the lane turned
/// back after it (§13.3).
///
/// A progression's change-over is run after the lane is turned back, since
/// the ends of the set are only the ends the right way up. A swing that is
/// the progression ends with each couple facing out of its group of four,
/// on to its next opposite neighbours, rather than back in *(agent's call:
/// the Caller's Box writes "Partner swing; face N2" for most of them, and a
/// dance's last figure faces the next lines)*.
Result<Formation, OpError> _danceTurned(
  FigureFold fold,
  OperationInvocation figure,
  Formation lane,
  int index,
) {
  final danced = fold.step(
    OperationInvocation(figure.operation),
    _quarterTurned(lane, clockwise: true),
    index: index,
  );
  if (danced case Err(:final error)) return Err(error);
  var back = _quarterTurned(
    (danced as Ok<Formation, OpError>).value,
    clockwise: false,
  );
  if (!figure.progression) return Ok(back);
  if (figure.operation is Swing) back = _couplesFacingOut(back);
  return fold.step(
    OperationInvocation(StandStill(beats: 0), progression: true),
    back,
    index: index,
  );
}

/// [lane] with each couple standing side by side in a row of a complete
/// group of four turned to face out of it, as a couple: the two trade places
/// and face the other way.
Formation _couplesFacingOut(Formation lane) {
  final changes = <DancerId, DancerState>{};
  for (final band in handsFourBands(lane)) {
    for (final row in [band.topRow, band.bottomRow]) {
      final pair = lane.dancersInRow(row);
      if (pair.length != 2 || pair[0].coupleIndex != pair[1].coupleIndex) {
        continue;
      }
      final outward = row == band.topRow ? Facing.up : Facing.down;
      // Only a couple facing in together turns out together; one already
      // facing out, or one partner of it, is left as it stands.
      if (pair.any((id) => lane.stateOf(id).facing == outward)) continue;
      for (final (id, other) in [(pair[0], pair[1]), (pair[1], pair[0])]) {
        changes[id] = lane
            .stateOf(id)
            .copyWith(position: lane.stateOf(other).position, facing: outward);
      }
    }
  }
  return lane.withUpdates(changes);
}

/// The figures danced by pairs standing together, which a group of four can
/// dance side by side in a row as well as in a column (§13.3).
const Set<Type> _pairFigures = {Swing, DoSiDo, Allemande, BoxTheGnat};

/// [lane] with each complete group of four turned a quarter, dancers and
/// facings together, [clockwise] or not, seen from above with the top of the
/// hall up. Dancers waiting out at an end stay as they are.
Formation _quarterTurned(Formation lane, {required bool clockwise}) {
  final changes = <DancerId, DancerState>{};
  for (final band in handsFourBands(lane)) {
    final ring = handsFourRing(band);
    final occupants = [for (final cell in ring) lane.dancerAt(cell)];
    if (occupants.any((id) => id == null)) continue;
    for (var k = 0; k < ring.length; k++) {
      final mover = occupants[k]!;
      final state = lane.stateOf(mover);
      changes[mover] = state.copyWith(
        position: ring[(k + (clockwise ? 1 : 3)) % ring.length],
        facing: clockwise ? state.facing.turnedRight : state.facing.turnedLeft,
      );
    }
  }
  return lane.withUpdates(changes);
}
