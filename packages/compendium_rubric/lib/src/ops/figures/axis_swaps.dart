part of '../operation.dart';

/// The axis reflections: `pass_through`, `pull_by_direction`, `zig_zag`,
/// `poussette`, `cross_trails` and `square_through`.
///
/// All six reduce to [reflectBands] over one or both axes of the hands four,
/// but for a `pass_through` on a diagonal, which trades couples with the next
/// hands four as the diagonal `right_left_through` does ([PassThrough]).
/// What separates them is which parameter chooses the axis, which values they
/// refuse, and what facing they leave — not the permutation, which is shared.

/// Refuses a `dir` value outside the along/across pair these figures define.
OpError? _requireTravelAxis(Direction dir, String moveName) {
  if (dir == Direction.along || dir == Direction.across) return null;
  return OpError(
    ErrorKind.unsupportedParam,
    '$moveName is defined for dir:along and dir:across only; '
    'dir:${dir.key} is deferred',
  );
}

/// `pass_through` — facing dancers walk forward and pass by to exchange places.
///
/// The only member of the family with an **input-facing precondition**: you
/// cannot walk through someone you are not facing. A [Facing.flexible] dancer
/// satisfies it, since an undetermined facing is resolved by the figure that
/// consumes it.
///
/// Progression is **not** baked in. The prior verifier folded a regrouping into
/// `dir:along`; here it is a plain in-hands-four swap unless the invocation
/// carries the explicit `progression` flag.
///
/// **Who passes** (taxonomy v40) is optional: a pass through trades every pair
/// facing along [dir], and [who] names the pairing the source gave them
/// (neighbours, partners, shadows, a distance set). A distance set (N2, N3,
/// N4, or the previous neighbours) **reaches** along the set like any other
/// figure naming one, so the pass is danced with the couples that far on
/// *(user-ruled 2026-12-02: "always reach"; Caller's Box annotates each pass
/// with a numbered neighbour, as in Pass Thru Two)*. Any other [who] is
/// descriptive and not checked *(agent's call, 2026-11-24: checking every set
/// cost 19 compiling dances)*.
///
/// **By the ones or the twos** only that couple passes, across the set, and
/// trades places; the other couple stays where it is. The two must stand in
/// one row, across the set or in a line of four, or the figure is refused
/// ([ErrorKind.notAdjacent]). A role, or a couple passing any other way than
/// across, is deferred by the parser instead.
///
/// **On a diagonal** (`leftDiagonal`, `rightDiagonal`) each couple on a side
/// line walks through to the other line of the grouping above or below, the
/// couples a diagonal `right_left_through` trades, keeping their row order
/// and ending faced out of the set ([_diagonalCoupleTrade]). The corpus calls
/// it as the first half of a "modified right and left through", with a
/// California twirl after, which together land where the diagonal right and
/// left through does *(agent's call from Going Out to Denver, user-ratified
/// 2026-12-09; Hudson ruled a diagonal right and left through travels two
/// places)*. The
/// diagonal itself reaches the next grouping, so its [who] (the N2 the
/// source annotates) is descriptive, as a diagonal hey's pass list is.
final class PassThrough extends Operation {
  const PassThrough({
    this.dir = Direction.along,
    this.shoulder = Hand.right,
    this.who,
  });

  /// The travel axis: `across` the set, or `along` it (up and down the hall).
  final Direction dir;

  /// Which shoulder passes. Styling; no positional effect.
  /// `null` for a mirror, where the two pairs pass by opposite sides.
  final Hand? shoulder;

  /// The pairing the source names as passing, or `null` when it names none.
  /// A distance set reaches; any other is descriptive (see the class
  /// comment).
  final WhoSet? who;

  @override
  String get name => 'pass_through';

  @override
  Iterable<WhoSet?> get dancerSets => [
    if (!_isDiagonal && (who?.isCrossHandsFour ?? false)) who,
  ];

  @override
  bool get progressionEligible => true;

  /// Whether the pass is on a diagonal, across two hands fours.
  bool get _isDiagonal =>
      dir == Direction.leftDiagonal || dir == Direction.rightDiagonal;

  /// A diagonal pass reaches one hands four further, as the diagonal right
  /// and left through it begins does.
  @override
  int get hands4Contribution => _isDiagonal ? 1 : 0;

  /// A diagonal pass trades couples with the next hands four, so it is a
  /// Becket progression, as the diagonal right and left through is, and
  /// spends the same count when flagged.
  @override
  bool get isItsOwnProgression => _isDiagonal;

  @override
  int get progressionsSpent => _isDiagonal ? 2 : 1;

  /// End crossing (§10.8): a couple in an end row outside every hands four
  /// trades places across the set. After a pass along the set they turn to
  /// face back into it *(user-ruled 2026-12-02, from Hudson's positions for
  /// Pass Thru Two: couple B crosses at the top on the N2 pass and faces
  /// down)*; after any other pass their facing is left open (`flexible`)
  /// *(agent's call)*. Pairs inside a hands four are left alone: [perform]
  /// already passed everyone there.
  @override
  Map<DancerId, DancerState> _danceAtEnds(
    Formation formation,
    List<DancerPair> pairs,
  ) {
    final traded = Operation._traded(formation, [
      for (final pair in pairs)
        if (handsFourBandContaining(formation, formation.stateOf(pair.a).row) ==
            null)
          pair,
    ]);
    // Facing back into the set is the along pass's ending only.
    if (dir != Direction.along) {
      return {
        for (final MapEntry(key: id, value: state) in traded.entries)
          id: state.copyWith(facing: Facing.flexible),
      };
    }
    return {
      for (final MapEntry(key: id, value: state) in traded.entries)
        id: switch (state.position.row) {
          0 when formation.stateOf(id).row == 0 => state.copyWith(
            facing: Facing.down,
          ),
          final row
              when row == formation.lastRow &&
                  formation.stateOf(id).row == row =>
            state.copyWith(facing: Facing.up),
          _ => state,
        },
    };
  }

  /// A pass along the set from short waves keeps the wave's columns: each
  /// dancer walks straight forward out of the wave they stand in, so the set
  /// lands in short waves with the couple beyond, joined by the outer hand
  /// they already held *(Hudson's note on Serendipity, 2026-12-04: "a pass
  /// through from short waves should land in short waves with the next")*.
  /// Any other set is settled first, as every figure's is.
  @override
  bool keepsWaveOffsetsIn(Formation formation) =>
      dir == Direction.along && standsInShortWaves(formation);

  /// Whether one couple passes and the other stays put.
  bool get byOneCouple => who == WhoSet.ones || who == WhoSet.twos;

  @override
  OpError? checkPreconditions(Formation formation) {
    if (_isDiagonal) return _diagonalPlan(formation).errorOrNull;
    if (!byOneCouple) return _requireTravelAxis(dir, name);
    if (dir != Direction.across) {
      return OpError(
        ErrorKind.unsupportedParam,
        '$name by ${who!.key} is defined for dir:across only; '
        'dir:${dir.key} is deferred',
      );
    }
    for (final pair in whoPairsInSet(formation, who!)) {
      final a = formation.stateOf(pair.a).position;
      final b = formation.stateOf(pair.b).position;
      if (a.row == b.row) continue;
      return OpError(
        ErrorKind.notAdjacent,
        '$name across by ${who!.key} needs each couple across the set from '
        'each other, but ${pair.a} and ${pair.b} are not',
      );
    }
    return null;
  }

  Result<Map<DancerId, DancerState>, OpError> _diagonalPlan(
    Formation formation,
  ) => _diagonalCoupleTrade(
    formation,
    dir: dir.key,
    moveName: name,
    wheel: false,
  );

  /// Reports dancers who are not aligned with the travel axis.
  ///
  /// This was a refusal until facing was ruled non-fatal
  /// ([WarningKind.facingPrecondition]). A dancer left facing across the set by
  /// an earlier figure can still walk along it; what the record omitted was the
  /// turn, not the travel. Dancers whose facing is undetermined are skipped
  /// entirely — a [Facing.flexible] dancer is resolved *by* this figure, so
  /// there is nothing to report about them.
  @override
  Iterable<Warning> lint(Formation formation) {
    for (final band in handsFourBands(formation)) {
      for (final row in [band.topRow, band.bottomRow]) {
        for (final id in formation.dancersInRow(row)) {
          if (byOneCouple && !whoIncludes(formation, id, who!)) continue;
          final facing = formation.stateOf(id).facing;
          if (!facing.isConcrete) continue;
          final aligned = dir == Direction.across || _isDiagonal
              ? facing.isAcross
              : facing.isAlongHall;
          if (aligned) continue;
          return [
            Warning(
              WarningKind.facingPrecondition,
              detail:
                  'pass_through dir:${dir.key} travels that axis, but $id '
                  'faces ${facing.label}; they turn to it before passing',
            ),
          ];
        }
      }
    }
    return const [];
  }

  @override
  Result<Formation, OpError> perform(Formation formation) {
    if (_isDiagonal) {
      return switch (_diagonalPlan(formation)) {
        Ok(:final value) => Ok(formation.withUpdates(value)),
        Err(:final error) => Err(error),
      };
    }
    if (byOneCouple) {
      return Ok(swapPairs(formation, whoPairsInSet(formation, who!)));
    }
    return Ok(
      reflectBands(
        formation,
        rows: dir == Direction.along,
        columns: dir == Direction.across,
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is PassThrough &&
      other.dir == dir &&
      other.shoulder == shoulder &&
      other.who == who;

  @override
  int get hashCode => Object.hash(name, dir, shoulder, who);

  @override
  String toString() =>
      'pass_through(${[if (who != null) who!.key, dir.key, if (shoulder == null) 'mirror'].join(', ')})';
}

/// `pull_by_direction` — a hand pass named by axis rather than by dancer.
///
/// Positionally identical to [PassThrough], but it names no pair and imposes no
/// facing precondition: everyone pulls past along the stated axis.
final class PullByDirection extends Operation {
  const PullByDirection({
    this.balance = false,
    this.dir = Direction.along,
    this.hand = Hand.right,
  });

  /// A balance lead-in; no end-state effect.
  final bool balance;

  /// The pass axis.
  final Direction dir;

  /// Which hand pulls. Styling; no positional effect.
  /// `null` for a mirror, where the two pairs pass by opposite sides.
  final Hand? hand;

  @override
  String get name => 'pull_by_direction';

  @override
  bool get progressionEligible => true;

  @override
  OpError? checkPreconditions(Formation formation) =>
      _requireTravelAxis(dir, name);

  @override
  Result<Formation, OpError> perform(Formation formation) => Ok(
    reflectBands(
      formation,
      rows: dir == Direction.along,
      columns: dir == Direction.across,
    ),
  );

  @override
  bool operator ==(Object other) =>
      other is PullByDirection &&
      other.balance == balance &&
      other.dir == dir &&
      other.hand == hand;

  @override
  int get hashCode => Object.hash(name, balance, dir, hand);

  @override
  String toString() =>
      'pull_by_direction(${dir.key}, ${hand?.key ?? 'mirror'})';
}

/// What a `zig_zag` is said to lead into.
///
/// The ring or allemande itself is expressed as its own figure, consistent
/// with the taxonomy's stance against baking follow-ons into a move. An
/// `allemande` ender still shapes where the weave ends: the couples stop in a
/// two-faced line, so that the centres can turn (`docs/fundamentals.md`
/// §8.5.12). `ring` is descriptive only.
enum ZigZagEnder {
  none('none'),
  ring('ring'),
  allemande('allemande');

  const ZigZagEnder(this.key);

  /// The value as it appears in the external JSON.
  final String key;

  static ZigZagEnder? fromKey(String key) {
    for (final value in ZigZagEnder.values) {
      if (value.key == key) return value;
    }
    return null;
  }
}

/// `zig_zag` — dancers weave along the set, passing an oncoming couple.
///
/// One place nets the same permutation as `pass_through dir:along`.
///
/// A weave of **two places** (taxonomy v41, #2705) passes one couple and then
/// the next. It is built only as the progression, where it is **two
/// progressions**, danced as two passes each with its own change-over
/// ([progressionSteps]), as a diagonal `slice` is: outside a Becket set each
/// pass is the one-place weave. From
/// Hudson's positioning-sheet note on Weaving Together (Caller's Box #10865,
/// 2026-12-21): "the double progression is carried on the fig 6 zig zag of 2
/// places". Spending two progressions on it is that note; building it only
/// as the progression, and refusing an unflagged one, is the agent's call:
/// no worked example pins where an unflagged one leaves the set.
final class ZigZag extends Operation {
  const ZigZag({
    this.who = WhoSet.partners,
    this.turn = Hand.left,
    this.ender = ZigZagEnder.none,
    this.places = 1,
  });

  /// How many places the weave travels: 1, or 2 as the progression.
  final int places;

  /// Who weaves together. Descriptive; no end-position effect.
  final WhoSet who;

  /// Which shoulder starts the weave. Styling, except that it decides which
  /// half of the set each couple of a two-faced line ends on (`ender:
  /// allemande`, [twoFacedLines]). (`turn`
  /// here is a left/right token, not an amount and not a spin direction — see
  /// the `turn` polymorphism note in `docs/taxonomy.md`.)
  final Hand turn;

  /// What the weave leads into. `allemande` ends it in a two-faced line
  /// ([twoFacedLines]); the others have no end-state effect.
  final ZigZagEnder ender;

  @override
  String get name => 'zig_zag';

  @override
  Iterable<WhoSet?> get dancerSets => [who];

  @override
  bool get progressionEligible => true;

  /// A two-place weave is two passes, and flagged it is two progressions
  /// (see the class comment).
  @override
  List<Operation> get progressionSteps => places == 2
      ? [_ZigZagPass(this, second: false), _ZigZagPass(this, second: true)]
      : [this];

  @override
  OpError? checkPreconditions(Formation formation) => places == 1
      ? null
      : const OpError(
          ErrorKind.unsupportedParam,
          'a zig_zag of two places is built only as the progression, where it '
          'is two progressions; one that is not the progression is deferred',
        );

  @override
  Result<Formation, OpError> perform(Formation formation) {
    var passed = reflectBands(formation, rows: true);
    if (weavesSendOutActive &&
        formation.type.couplesShareColumn &&
        ender == ZigZagEnder.none) {
      passed = isShiftedBandPhase(formation)
          ? clearWaitingOut(passed)
          : _sendOutAtEnds(passed);
    }
    if (ender != ZigZagEnder.allemande) return Ok(passed);
    return Ok(twoFacedLines(passed, slide: turn));
  }

  /// [formation] with its end rows marked waiting out, and a whole couple
  /// alone in one turned back to face into the set and normalized there, as
  /// it stands at a change-over, keeping its number (`docs/fundamentals.md`
  /// §8.5.14).
  static Formation _sendOutAtEnds(Formation formation) {
    final marked = markWaitingOut(formation, rows: [0, formation.lastRow]);
    final updates = <DancerId, DancerState>{};
    for (final row in {0, marked.lastRow}) {
      final ids = marked.dancersInRow(row).toList();
      if (ids.length != 2 || ids[0].coupleIndex != ids[1].coupleIndex) {
        continue;
      }
      final facing = row == 0 ? Facing.down : Facing.up;
      final normal = normalizeAlongHall(row: row, facing: facing);
      final crossed = row == 0
          ? marked.type.topEndCrossed
          : marked.type.bottomEndCrossed;
      for (final id in ids) {
        final isLark = (id.role == Role.lark) != crossed;
        updates[id] = marked
            .stateOf(id)
            .copyWith(
              position: isLark ? normal.lark : normal.robin,
              facing: facing,
            );
      }
    }
    return marked.withUpdates(updates);
  }

  @override
  bool operator ==(Object other) =>
      other is ZigZag &&
      other.who == who &&
      other.turn == turn &&
      other.ender == ender &&
      other.places == places;

  @override
  int get hashCode => Object.hash(name, who, turn, ender, places);

  @override
  String toString() =>
      'zig_zag(${who.key}, ${turn.key}, ${ender.key}, $places)';
}

/// One pass of a two-place [ZigZag] danced as the progression: the couples
/// weave past the couple they face, into the next grouping, each with its
/// own change-over. Outside a Becket set each pass performs the one-place
/// weave's transform; unlike a flagged one-place weave, a pass is its own
/// progression ([isItsOwnProgression]), so it never reaches along the set
/// for a distance-named `who` and is never held. In a
/// Becket set the first pass sends the end rows out, the dancers there
/// trading sides as they turn back in, and the second, danced on the
/// shifted bands, brings them back in.
final class _ZigZagPass extends Operation {
  const _ZigZagPass(this.weave, {required this.second});

  final ZigZag weave;
  final bool second;

  @override
  String get name => weave.name;

  @override
  Iterable<WhoSet?> get dancerSets => second ? const [] : [weave.who];

  @override
  bool get progressionEligible => true;

  /// The pass's own displacement is the progression, so it is never held
  /// for a later figure: each pass has its change-over.
  @override
  bool get isItsOwnProgression => true;

  /// The one-place weave this pass is.
  ZigZag get _one => ZigZag(who: weave.who, turn: weave.turn);

  @override
  Result<Formation, OpError> perform(Formation formation) {
    if (!formation.type.couplesShareColumn) {
      return _one.perform(formation);
    }
    // In a Becket set the first pass is built from the aligned bands, as
    // Weaving Together dances it; one handed the shifted bands has no worked
    // example and is refused rather than guessed (agent's call). The second
    // pass is danced on the bands the first left shifted, which the
    // change-over between them may have brought back in.
    if (!second && isShiftedBandPhase(formation)) {
      return const Err(
        OpError(
          ErrorKind.unsupportedParam,
          'a two-place zig_zag in a Becket set from the shifted bands (a '
          'couple out at an end) is deferred: no worked example pins it',
        ),
      );
    }
    final bands = second && !isShiftedBandPhase(formation)
        ? toggleBandPhase(formation)
        : formation;
    final passed = toggleBandPhase(reflectBands(bands, rows: true));
    return Ok(second ? passed : _crossAtEnds(passed));
  }

  /// [formation] with the two dancers in each end row, the ones the first
  /// pass sent out, trading sides as they turn to weave back in.
  static Formation _crossAtEnds(Formation formation) {
    final updates = <DancerId, DancerState>{};
    for (final row in {0, formation.lastRow}) {
      final ids = formation.dancersInRow(row).toList();
      if (ids.length != 2) continue;
      final a = formation.stateOf(ids[0]);
      final b = formation.stateOf(ids[1]);
      updates[ids[0]] = a.movedTo(Position(row, b.col));
      updates[ids[1]] = b.movedTo(Position(row, a.col));
    }
    return formation.withUpdates(updates);
  }

  @override
  bool operator ==(Object other) =>
      other is _ZigZagPass && other.weave == weave && other.second == second;

  @override
  int get hashCode => Object.hash(name, weave, second);

  @override
  String toString() => '$weave pass ${second ? 2 : 1}';
}

/// `poussette` — two couples join hands and push and pull each other around a
/// shared centre.
///
/// A full poussette returns home; a half trades the two couples end for end,
/// which is a global row swap. Quarter and three-quarter amounts are deferred
/// along with the rest of the quarter-turn family.
final class Poussette extends Operation {
  const Poussette({
    this.who = WhoSet.ones,
    this.whom = WhoSet.neighbors,
    this.half = TurnFraction.half,
    this.turn = SpinDirection.clockwise,
  });

  /// One of the two poussetting couples.
  final WhoSet who;

  /// The other couple.
  final WhoSet whom;

  /// How far around. Only `half` and `full` are implemented.
  final TurnFraction half;

  /// The spin sense. Irrelevant to a half — 180° lands the same either way.
  final SpinDirection turn;

  @override
  String get name => 'poussette';

  @override
  Iterable<WhoSet?> get dancerSets => [who, whom];

  @override
  bool get progressionEligible => true;

  @override
  OpError? checkPreconditions(Formation formation) {
    if (half == TurnFraction.half || half == TurnFraction.full) return null;
    return OpError(
      ErrorKind.unsupportedParam,
      'poussette supports half:half and half:full; half:${half.key} is '
      'deferred along with the rest of the quarter-turn family',
    );
  }

  @override
  Result<Formation, OpError> perform(Formation formation) =>
      Ok(reflectBands(formation, rows: half == TurnFraction.half));

  @override
  bool operator ==(Object other) =>
      other is Poussette &&
      other.who == who &&
      other.whom == whom &&
      other.half == half &&
      other.turn == turn;

  @override
  int get hashCode => Object.hash(name, who, whom, half, turn);

  @override
  String toString() => 'poussette(${who.key}, ${half.key})';
}

/// `cross_trails` — pass across, then pass along, netting a diagonal swap.
///
/// Both `who` parameters are descriptive: they name whom you meet on each pass
/// but do not change the permutation, which is the composition of the two
/// reflections.
///
/// Facing comes from the **second** pass, the one along the set: a dancer
/// finishing in the band's top row faces up and one finishing in its bottom row
/// faces down — that is, out along the set in the direction they travelled.
final class CrossTrails extends Operation {
  const CrossTrails({
    this.who = WhoSet.partners,
    this.dir = Direction.across,
    this.shoulder = Hand.right,
    this.who2 = WhoSet.neighbors,
  });

  /// Whom you pass on the first (across) pass. Descriptive.
  final WhoSet who;

  /// The axis of the first pass. Only `across` is defined; `along` degenerates
  /// to a no-op and is out of scope.
  final Direction dir;

  /// Dialect styling; no effect.
  final Hand shoulder;

  /// Whom you pass on the second (along) pass. Descriptive.
  final WhoSet who2;

  @override
  String get name => 'cross_trails';

  @override
  Iterable<WhoSet?> get dancerSets => [who, who2];

  @override
  bool get progressionEligible => true;

  @override
  OpError? checkPreconditions(Formation formation) {
    if (dir == Direction.across) return null;
    return OpError(
      ErrorKind.unsupportedParam,
      'cross_trails is defined for dir:across only; dir:${dir.key} degenerates '
      'to a no-op and is deferred',
    );
  }

  @override
  Result<Formation, OpError> perform(Formation formation) => Ok(
    reflectBands(
      formation,
      rows: true,
      columns: true,
      facing: (before, after, band) =>
          after.row == band.topRow ? Facing.up : Facing.down,
    ),
  );

  @override
  bool operator ==(Object other) =>
      other is CrossTrails &&
      other.who == who &&
      other.dir == dir &&
      other.shoulder == shoulder &&
      other.who2 == who2;

  @override
  int get hashCode => Object.hash(name, who, dir, shoulder, who2);

  @override
  String toString() => 'cross_trails(${who.key}, ${dir.key}, ${who2.key})';
}

/// `square_through` — a chain of pull-bys alternating between the two axes of
/// the hands four, turning to face a new dancer after each.
///
/// The net effect depends only on `places mod 4`, because the two reflections
/// generate a group of order four: one pull-by is a swap on the first axis,
/// two compose to the diagonal, three to a swap on the other axis, and four
/// return everyone home.
///
/// **The first pull-by is with [who], wherever they stand.** In the improper
/// default that is partners, across the set, so one pull-by is a column swap
/// and three a row swap. Where [who] stand along the set instead, the chain
/// starts along it and the odd counts trade axes *(user-ruled 2026-12-04, on
/// The Zen of Dance: "Square through 3 (NL;PR;NL)" goes along, across, along,
/// because the first pull-by is with neighbours)*.
///
/// *(Agent's calls:)* the axis is read from where [who] stand, rather than
/// from [who]'s name, as `circular_hey` does. It is read once for the whole
/// set, from every [who] pair in a hands four, and is along only when every
/// such pair stands in one column. Otherwise it is across, as before: when
/// [who] pairs nobody, when a pair stands diagonally (a role set in the
/// improper ring), and when the bands disagree. An unstated [who] is the
/// taxonomy's default, partners, and is read like a stated one, since
/// omitting a default must dance the same as stating it
/// (`core_taxonomy_alignment_test.dart`). Only odd counts depend on the axis:
/// two and four pull-bys land the same either way.
final class SquareThrough extends Operation {
  const SquareThrough({
    this.who = WhoSet.partners,
    this.who2 = WhoSet.neighbors,
    this.balance = true,
    this.hand = Hand.right,
    this.places = 4,
  });

  /// The first and odd pull-bys' relationship; its pairs choose the first
  /// axis (see the class comment).
  final WhoSet who;

  /// The even pull-bys' relationship. Descriptive.
  final WhoSet who2;

  /// A balance lead-in; styling and beats only.
  final bool balance;

  /// Which hand pulls. Styling; no positional effect.
  final Hand hand;

  /// The number of pull-bys.
  final int places;

  @override
  String get name => 'square_through';

  @override
  Iterable<WhoSet?> get dancerSets => [who, who2];

  @override
  bool get progressionEligible => true;

  @override
  Result<Formation, OpError> perform(Formation formation) {
    final net = places % 4;
    final firstAlong = _whoStandsAlong(formation);
    final first = net == 1 || net == 2;
    final second = net == 2 || net == 3;
    return Ok(
      reflectBands(
        formation,
        columns: firstAlong ? second : first,
        rows: firstAlong ? first : second,
      ),
    );
  }

  /// Whether every [who] pair in a hands four stands in one column, so the
  /// first pull-by goes along the set (see the class comment).
  ///
  /// The pairs are only looked at, never danced, so a shadows pairing that
  /// would strand dancers is not reported ([unwatchedShadowStrands]): the
  /// figure is refused for that no more than it was before it read them.
  bool _whoStandsAlong(Formation formation) {
    var paired = false;
    for (final band in handsFourBands(formation)) {
      final pairs = unwatchedShadowStrands(
        () => resolveWhoPairs(
          formation,
          who,
          topRow: band.topRow,
          bottomRow: band.bottomRow,
        ),
      );
      for (final pair in pairs) {
        final a = formation.stateOf(pair.a);
        final b = formation.stateOf(pair.b);
        if (a.col != b.col || a.row == b.row) return false;
        paired = true;
      }
    }
    return paired;
  }

  @override
  bool operator ==(Object other) =>
      other is SquareThrough &&
      other.who == who &&
      other.who2 == who2 &&
      other.balance == balance &&
      other.hand == hand &&
      other.places == places;

  @override
  int get hashCode => Object.hash(name, who, who2, balance, hand, places);

  @override
  String toString() => 'square_through(${who.key}, $places)';
}

/// Where a weave ending in a two-faced line leaves [formation], from the
/// pass along the set it has already made: in each hands four, the couple
/// that came up the set (now in the band's top row) and the couple that came
/// down (its bottom row) stand side by side, facing opposite ways, each on the
/// half of the set the slide carries it to, the far dancer of each stepping
/// into the centre beside the near one. A weave starting to the left leaves
/// the bottom row's couple on the west half and the top row's on the east;
/// to the right, the reverse (`docs/fundamentals.md` §8.5.12). A row that
/// does not hold exactly two dancers on the side columns is left as it is.
Formation twoFacedLines(Formation formation, {required Hand slide}) {
  const last = kColumnCount - 1;
  final changes = <DancerId, DancerState>{};
  for (final band in handsFourBands(formation)) {
    for (final row in [band.topRow, band.bottomRow]) {
      final ids = formation.dancersInRow(row).toList();
      if (ids.length != 2) continue;
      final cols = {for (final id in ids) formation.stateOf(id).col};
      if (!cols.containsAll(const [0, last])) continue;
      final west = (row == band.bottomRow) == (slide == Hand.left);
      final far = west ? last : 0;
      final into = west ? 1 : last - 1;
      for (final id in ids) {
        final state = formation.stateOf(id);
        if (state.col != far) continue;
        changes[id] = state.copyWith(position: Position(row, into));
      }
    }
  }
  return formation.withUpdates(changes);
}
