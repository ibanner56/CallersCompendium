part of '../operation.dart';

/// The plain pair swaps: `roll_away`, `pull_by_dancers`, `pass_by` and
/// `box_the_gnat`.
///
/// Each takes a named pair and exchanges their cells. The first three preserve
/// facing — a dancer walks forward past the other and keeps their direction —
/// and differ only in which parameter names the swapping pair and which
/// styling tokens they carry. `box_the_gnat` joins them for the permutation but
/// adds a facing precondition and a relational ending facing.

/// `roll_away` — the two dancers of the `whom` pair trade places, one rolling
/// across in front of the other.
///
/// Note that it is `whom`, not `who`, that names the swapping pair: `who` is
/// actor context and has no positional effect. Getting that the wrong way round
/// would silently swap a different pair.
///
/// Only the half-sashay roll away is modelled: since CallersCompendium taxonomy
/// v41 (#2736) that is the default, and a roll away where the guiding dancer
/// stays put is deferred when it is read (`_buildRollAway`).
final class RollAway extends Operation {
  const RollAway({
    this.who = WhoSet.neighbors,
    this.whom = WhoSet.partners,
    this.where,
  });

  /// The values [where] may hold (taxonomy v41).
  static const Set<String> wheres = {'across', 'along', 'diagonally'};

  /// Actor context. Descriptive; no end-position effect.
  final WhoSet who;

  /// **The relationship that trades** — this names the swapping pair.
  final WhoSet whom;

  /// The direction of the trade (taxonomy v41), or null when unstated.
  /// Descriptive: the [whom] pair trades whichever way it faces.
  final String? where;

  @override
  String get name => 'roll_away';

  @override
  Iterable<WhoSet?> get dancerSets => [who, whom];

  /// A roll away with the shadows leaves them as the couples the set is
  /// grouped by afterwards (see [Operation.keepsShadowPhase]). `who` is only
  /// actor context, so it is the shadows trading that counts.
  @override
  bool get keepsShadowPhase => whom == WhoSet.shadows;

  @override
  Result<Formation, OpError> perform(Formation formation) => Ok(
    swapPairs(
      formation,
      (whom == WhoSet.shadows && firstShadowsActive
              ? firstShadowRollPairs(formation)
              : null) ??
          whoPairsInSet(formation, whom),
    ),
  );

  /// The pairs a roll away with the shadows rolls under [withFirstShadows]:
  /// the lark and robin sharing each side column of every hands four, and
  /// the first shadows alone together in an end row, when every one of them
  /// is a first-shadow pair, couples that started one grouping apart
  /// ([homeGrouping], read from starting positions as the distance sets
  /// are), or neighbours in an end hands four, where the shadow wraps round;
  /// otherwise `null`, and the roll away pairs as it always does.
  /// Also what the figure remembers as danced.
  static List<DancerPair>? firstShadowRollPairs(Formation formation) {
    final pairs = [
      ..._columnPairs(formation),
      ..._firstShadowsAtEnds(formation),
    ];
    final bands = handsFourBands(formation);
    bool atAnEnd(DancerId id) {
      if (bands.isEmpty) return false;
      final row = formation.stateOf(id).row;
      return row <= bands.first.bottomRow || row >= bands.last.topRow;
    }

    bool firstShadows(DancerPair pair) =>
        switch ((homeGrouping(pair.a) - homeGrouping(pair.b)).abs()) {
          1 => true,
          // At an end the shadow wraps round to the neighbour (user-ruled
          // 2026-11-22, `whoMatches`).
          0 =>
            pair.a.coupleIndex != pair.b.coupleIndex &&
                atAnEnd(pair.a) &&
                atAnEnd(pair.b),
          _ => false,
        };
    if (pairs.isEmpty || !pairs.every(firstShadows)) return null;
    return pairs;
  }

  /// In each hands four, the lark and robin sharing a side column: the
  /// shadows a roll away with the first shadows (S1) rolls, read under
  /// [withFirstShadows] *(agent's call, 2026-12-22, from Hudson's grids for
  /// Happy Jew Queer, Caller's Box #18425: the roll is within the grouping
  /// the N3 circle left, and an end row's S1 pair rolls across)*.
  static List<DancerPair> _columnPairs(Formation formation) => [
    for (final band in handsFourBands(formation))
      for (final col in [0, kColumnCount - 1])
        if ([
              for (final id in formation.dancers.keys)
                if (formation.stateOf(id).col == col &&
                    formation.stateOf(id).row >= band.topRow &&
                    formation.stateOf(id).row <= band.bottomRow)
                  id,
            ]
            case [final x, final y] when x.role != y.role)
          (a: x.role == Role.lark ? x : y, b: x.role == Role.lark ? y : x),
  ];

  /// The first shadows standing alone together in a row outside every hands
  /// four: a lark and a robin whose couples started one grouping apart.
  static List<DancerPair> _firstShadowsAtEnds(Formation formation) {
    final banded = {
      for (final band in handsFourBands(formation))
        for (var row = band.topRow; row <= band.bottomRow; row++) row,
    };
    final pairs = <DancerPair>[];
    for (var row = 0; row < formation.rowCount; row++) {
      if (banded.contains(row)) continue;
      final here = formation.dancersInRow(row).toList();
      if (here.length != 2) continue;
      final lark = here.where((id) => id.role == Role.lark).firstOrNull;
      final robin = here.where((id) => id.role == Role.robin).firstOrNull;
      if (lark == null || robin == null) continue;
      if ((homeGrouping(lark) - homeGrouping(robin)).abs() != 1) continue;
      pairs.add((a: lark, b: robin));
    }
    return pairs;
  }

  @override
  bool operator ==(Object other) =>
      other is RollAway &&
      other.who == who &&
      other.whom == whom &&
      other.where == where;

  @override
  int get hashCode => Object.hash(name, who, whom, where);

  @override
  String toString() => 'roll_away(${who.key}, ${whom.key})';
}

/// `pull_by_dancers` — the `who` pair take hands and pull past each other.
///
/// Progression is **not** baked in: a pull-by is a swap within the hands four
/// and only reaches new neighbours when the invocation carries the explicit
/// `progression` flag. This is the same stance `pass_through` takes.
final class PullByDancers extends Operation {
  const PullByDancers({
    this.who = WhoSet.neighbors,
    this.balance = false,
    this.hand = Hand.right,
  });

  /// The pair that pulls by, and therefore swaps.
  final WhoSet who;

  /// A balance lead-in; no end-state effect.
  final bool balance;

  /// Which hand passes. Styling; no positional effect.
  /// `null` for a mirror, where the two pairs pass by opposite sides.
  final Hand? hand;

  @override
  String get name => 'pull_by_dancers';

  @override
  Iterable<WhoSet?> get dancerSets => [who];

  @override
  bool get progressionEligible => true;

  @override
  Result<Formation, OpError> perform(Formation formation) =>
      Ok(swapPairs(formation, whoPairsInSet(formation, who)));

  /// End crossing (§10.8): the pair pulls by each other.
  @override
  Map<DancerId, DancerState> _danceAtEnds(
    Formation formation,
    List<DancerPair> pairs,
  ) => Operation._traded(formation, pairs);

  @override
  bool operator ==(Object other) =>
      other is PullByDancers &&
      other.who == who &&
      other.balance == balance &&
      other.hand == hand;

  @override
  int get hashCode => Object.hash(name, who, balance, hand);

  @override
  String toString() => 'pull_by_dancers(${who.key}, ${hand?.key ?? 'mirror'})';
}

/// `pass_by` — the `who` pair walk forward and pass by the given shoulder.
///
/// The shoulder-named twin of [PullByDancers].
final class PassBy extends Operation {
  const PassBy({this.who = WhoSet.neighbors, this.shoulder = Hand.right});

  /// The pair that passes by, and therefore swaps.
  final WhoSet who;

  /// Which shoulder passes. Styling; no positional effect.
  /// `null` for a mirror, where the two pairs pass by opposite sides.
  final Hand? shoulder;

  @override
  String get name => 'pass_by';

  @override
  Iterable<WhoSet?> get dancerSets => [who];

  @override
  bool get progressionEligible => true;

  /// In a Celtic knot line the line's own facing pairs pass where they stand
  /// ([celticKnotPass], §8.5.18); [Operation.apply] hands the set over
  /// unsettled, with no reach or retry.
  @override
  Result<Formation, OpError> perform(Formation formation) {
    if (standsInCelticKnot(formation)) {
      return switch (celticKnotPass(formation, who)) {
        final passed? => Ok(passed),
        null => Err(
          OpError(
            ErrorKind.whoMismatch,
            'pass_by from a Celtic knot line needs each ${who.key} pair '
            'facing each other in it (§8.5.18)',
          ),
        ),
      };
    }
    return Ok(swapPairs(formation, whoPairsInSet(formation, who)));
  }

  @override
  bool operator ==(Object other) =>
      other is PassBy && other.who == who && other.shoulder == shoulder;

  @override
  int get hashCode => Object.hash(name, who, shoulder);

  @override
  String toString() => 'pass_by(${who.key}, ${shoulder?.key ?? 'mirror'})';
}

/// `box_the_gnat` — two facing dancers join hands and trade places, one turning
/// under.
///
/// Unlike the rest of this family it **requires** its pairs to be adjacent:
/// partners across the set share a row, neighbours up and down share a column.
/// A diagonal pair has no hand to give, so it raises
/// [ErrorKind.notAdjacent]. This is the one refusal in the family that is not
/// about facing — no turn on the spot brings a diagonal within reach.
///
/// Deliberately **not** normalized. Box the gnat leaves dancers on the swapped
/// — often "wrong" — side, which is usually the point: it commonly sets up a
/// following pull-by or twirl that expects exactly that arrangement.
final class BoxTheGnat extends Operation {
  const BoxTheGnat({
    this.who = WhoSet.partners,
    this.hand = Hand.right,
    this.balance = false,
  });

  /// Which pair trades. Both pairs in the hands four participate.
  final WhoSet who;

  /// The turning hand. `left` is the `swat_the_flea` alias; no position effect.
  final Hand hand;

  /// A balance lead-in; no end-state effect.
  final bool balance;

  @override
  String get name => 'box_the_gnat';

  @override
  Iterable<WhoSet?> get dancerSets => [who];

  @override
  OpError? checkPreconditions(Formation formation) {
    final diagonal = firstNonAdjacentPair(
      formation,
      whoPairsInSet(formation, who),
    );
    if (diagonal == null) return null;
    return OpError(
      ErrorKind.notAdjacent,
      'box_the_gnat needs each ${who.key} pair adjacent, but ${diagonal.a} and '
      '${diagonal.b} are diagonal',
    );
  }

  @override
  Result<Formation, OpError> perform(Formation formation) => Ok(
    swapPairs(
      formation,
      whoPairsInSet(formation, who),
      // The pair ends facing each other across whichever axis they swapped on.
      facing: (before, after, other) =>
          facingToward(after, other) ?? before.facing,
    ),
  );

  /// End crossing (§10.8): the pair trades places and ends facing each
  /// other, as a named pair does *(user-ruled 2026-12-02, from Hudson's
  /// positions for Pass Thru Two: on the N3 balance and box the gnat, couples
  /// B and D at the top, with nobody three groupings on, box the gnat with
  /// each other along the sides)*.
  @override
  Map<DancerId, DancerState> _danceAtEnds(
    Formation formation,
    List<DancerPair> pairs,
  ) {
    final swapped = swapPairs(
      formation,
      pairs,
      facing: (before, after, other) =>
          facingToward(after, other) ?? before.facing,
    );
    return {
      for (final pair in pairs) ...{
        pair.a: swapped.stateOf(pair.a),
        pair.b: swapped.stateOf(pair.b),
      },
    };
  }

  @override
  bool operator ==(Object other) =>
      other is BoxTheGnat &&
      other.who == who &&
      other.hand == hand &&
      other.balance == balance;

  @override
  int get hashCode => Object.hash(name, who, hand, balance);

  @override
  String toString() => 'box_the_gnat(${who.key}, ${hand.key})';
}
