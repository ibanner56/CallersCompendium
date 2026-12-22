part of '../operation.dart';

/// The rotation turns: `allemande`, `two_hand_turn`, `shoulder_round`,
/// `mad_robin`, `orbit` and `star_promenade`.
///
/// Each takes a numeric amount and sorts it into the same four buckets — a
/// whole turn returns the dancers to place, a half exchanges them, and a
/// quarter or three-quarter lands the pair in a short wave (§8.5.6), except
/// that an `allemande` pair already holding its hand in a wave turns from
/// there instead (§8.5.7), a centre long-wave pair included, as does a
/// `shoulder_round` pair standing in a wave on its shoulder side, and an
/// `allemande` pair across the set turns into the centre column.
/// `allemande` and `shoulder_round` each carry a direction token that fixes
/// that wave's handedness and so implement it; the rest of the family carries
/// no usable direction token, or has no worked example, and refuses both
/// quarter cases.
///
/// What distinguishes them is entirely the facing they leave behind:
/// `do_si_do` preserves it, `allemande` inverts it on a half (except along a
/// side line, where it keeps travelling across the set), `two_hand_turn`
/// ends relational, `shoulder_round` uses the focus rule, and `mad_robin` ends
/// across the set.

/// Refuses a quarter-turn amount on behalf of the figures with no wave landing.
///
/// `do_si_do`, `allemande` and `shoulder_round` have one and do not use this,
/// nor does a `mad_robin` with a stated direction; everything else in the
/// family still refuses, and refuses **both** quarter cases together.
OpError? _requireWholeOrHalf(num amount, String moveName, String param) {
  if (!rotationAmountOf(amount).landsInWave) return null;
  return OpError(
    ErrorKind.unsupportedParam,
    '$moveName supports whole and half turns; $param: $amount lands in a '
    'wave, which is deferred',
  );
}

/// Refuses a quarter-turn amount whose pair is standing **across** the set.
///
/// The wave landing of §8.5.1 is defined over an along-the-set pair; an
/// across-the-set quarter is a separate figure with its own geometry.
/// `allemande` has one where [quarterTurnAcrossIntoCentre] lands the pair,
/// and pairs across every row turn into the long wave down the centre
/// ([turnIntoWaveLine], §8.5.17); `shoulder_round` has one where
/// [quarterTurnAcrossOntoSide] lands the pair (§8.5.6), and in a `meanwhile`
/// with the other role's shift one into the centre column
/// ([_ShoulderRoundIntoCentre]). Each is checked before this, or never
/// reaches it; every other across pair is refused here. Shared by
/// `do_si_do`, `allemande` and `shoulder_round` so they all refuse alike.
OpError? _requireAlongTheSet(
  Formation formation,
  String moveName,
  String param,
  num amount, {
  required List<DancerPair> pairs,
}) {
  final across = firstPairAcrossTheSet(formation, pairs);
  if (across == null) return null;
  return OpError(
    ErrorKind.unsupportedParam,
    '$moveName $param: $amount lands in a wave, which is defined for a pair '
    'along the set; ${across.a} and ${across.b} are across it, and the '
    'across-the-set quarter is deferred',
  );
}

/// `allemande` — the pair take hands or forearms and turn around each other.
///
/// The positional twin of `do_si_do`, and its **facing** opposite: a do-si-do
/// slides, so dancers keep their direction, while an allemande turns the
/// connected pair, so facing follows the rotation. That is the rotation-facing
/// principle — unchanged on a full turn, opposite on a half, except that a
/// half turn along a side line leaves each dancer facing the way the turn
/// carried them, across the set.
///
/// The two coincide again on a **quarter**, where both land in a wave and
/// §8.5.1's resting facing owns the result: an allemande right 1¼ from a duple
/// improper start builds the canonical wave, and 1¾ builds the same wave with
/// the other role in the centre, because the half turn trades the couples
/// between rows before the offset is taken.
///
/// A pair **already holding its hand in a wave** is the exception: it turns
/// rigidly from where it stands, so a short wave and ¾ lands in a long wave
/// and a long wave and ¾ in a short wave (§8.5.7). *(User-ruled.)* A centre
/// long-wave pair turns the same way into the centre of a short wave, and the
/// band's side dancers join it as the ends. *(Agent's call, 2026-11-24.)*
///
/// A pair standing **across** the set turns a quarter or three quarters into
/// the centre column instead, standing along the set as the
/// centre long wave of §8.5.5 (§8.5.6; user-ruled 2026-12-01).
final class Allemande extends Operation {
  const Allemande({
    this.who = WhoSet.neighbors,
    this.hand = Hand.right,
    this.turn = 1.0,
    this.amongNeighbours,
    this.acrossIntoCentre = false,
  });

  /// Whether a pair on a diagonal of its hands four, turning a quarter or
  /// three quarters from the side lines, lands in the centre column
  /// ([quarterTurnAcrossIntoCentre]) rather than beside the next corners
  /// ([quarterTurnAcrossToCorners], `docs/fundamentals.md` §8.5.6). Set only
  /// by the compiler's last resort ([turnedIntoCentre]): Snake in the Hey and
  /// Zoroastrian Contra (Caller's Box 294 and 2690) state that theirs end in
  /// the centre *(agent's call, 2026-12-09)*. A pair straight across in one
  /// row lands in the centre column either way.
  final bool acrossIntoCentre;

  /// This allemande, landing a diagonal pair in the centre column, or `null`
  /// when it already does or cannot turn a pair to the corners: only a
  /// quarter or three-quarter turn by a pair named without a distance
  /// (neither `nextNeighbors` and the like nor a role with the next
  /// neighbours' role) does.
  @override
  Allemande? get turnedIntoCentre =>
      acrossIntoCentre ||
          amongNeighbours != null ||
          who.isCrossHandsFour ||
          !rotationAmountOf(turn).landsInWave
      ? null
      : Allemande(
          who: who,
          hand: hand,
          turn: turn,
          amongNeighbours: amongNeighbours,
          acrossIntoCentre: true,
        );

  /// For an allemande of one role with the next or previous neighbours' of
  /// that role (Caller's Box `nextRole1s`, `prevRole2s`, ...), how many
  /// groupings along the set those neighbours stand, counted from the start
  /// of the dance: 1 for next, -1 for previous (`docs/fundamentals.md`
  /// §10.14). Null for a plain role, or any other [who].
  ///
  /// Whatever the turn, [apply] pairs the dancers the token names, told from
  /// their original places: within the hands four when they stand there,
  /// one grouping over when they stand there, and refused otherwise.
  /// *(User-ruled 2026-12-06: "Those allemandes should be specifying next
  /// role1s and next role2s"; 2026-12-08: "you check based on who you know
  /// nextNeighbors should be, based on starting positions", not by the turn.)*
  final int? amongNeighbours;

  /// [amongNeighbours] as the dance is being read: one grouping further on
  /// under `withNeighboursCountedAfterOpening` ([neighbourCountShift]), as
  /// the neighbour sets' own distances are.
  int? get _among {
    final named = amongNeighbours;
    return named == null ? null : named + neighbourCountShift;
  }

  /// Whether this allemande counts as reaching one grouping over after
  /// [progressions], by arithmetic: an odd distance left on an odd number of
  /// quarter turns. It only sizes the set ([reachAfter]); who is paired,
  /// and so what follows and how it changes over, are read off the set
  /// ([dancesOver]). *(Agent's call, 2026-12-08: without the turn limit
  /// here Gypsy O'More {alternate} compiled and Zag and Snag crashed at
  /// the end check.)*
  bool reachesOver(int progressions) {
    final among = _among;
    return among != null && (among - progressions).isOdd && endsInWave;
  }

  /// Whether the turn ends in a wave: an odd number of quarters.
  bool get endsInWave => (turn * 4).round().isOdd;

  /// Whether [apply], handed [formation] after [progressions], dances this
  /// allemande one grouping over: it names the next or previous neighbours'
  /// of a role, and they do not stand together within the hands four. Where
  /// no pair there can be told apart by number (two 2s standing together
  /// after a diagonal chain), the count of progressions decides. The fold
  /// reads its stays-in change-over and what follows the reach from this,
  /// so they go where the dancers actually turned (§10.14).
  bool dancesOver(Formation formation, int progressions) {
    final among = _among;
    if (among == null) return false;
    return !(standsWithinHandsFour(formation) ?? among == progressions);
  }

  /// Whether the dancers this allemande names stand together within the
  /// hands four of [formation], told from their original places; null when
  /// it names no next or previous neighbours, or no pair there can be told
  /// apart by number.
  bool? standsWithinHandsFour(Formation formation) {
    final among = _among;
    if (among == null) return null;
    return _standsWithNamed(formation, formation, among);
  }

  @override
  int reachAfter(int progressions) {
    final own = super.reachAfter(progressions);
    if (!reachesOver(progressions)) return own;
    return math.max(own, (_among! - progressions).abs());
  }

  /// Pairs the dancers the token names (§10.14). Their pairs are looked for
  /// within the hands four first, then one grouping over; a grouping counts
  /// when every pair of the role there of different numbers started
  /// [amongNeighbours] groupings apart along the set ([_standsWithNamed]).
  /// Where no such pair stands within the hands four (two 2s together after
  /// a diagonal chain), it is danced there when the progressions have
  /// covered the distance. Where neither grouping holds them, it is refused.
  ///
  /// Danced one grouping over, the turning role's dancers turn as the set
  /// stands in the other grouping, and only they move; everyone else stays
  /// exactly where they stood.
  ///
  /// On an odd number of quarters each turner then keeps her own row and
  /// takes only the column the turn
  /// gives her, unless the side column she would settle into from it holds
  /// a dancer who is not turning, when she takes the row the turn crossed
  /// her into. *(Hudson's positions for Mary Cay's Reel keep each robin in
  /// her own row; the free-side test is the agent's call: keeping the row
  /// always cost Waffle Two.)* A half or whole turn lands where it turned
  /// *(agent's call, 2026-12-08: keeping the row crashed the "Boys from
  /// Urbana" dances' half turn from a two-faced line)*.
  ///
  /// It is refused when the turn one grouping over refuses or two dancers
  /// would land in one cell: dancing it within the hands four instead would
  /// pair dancers the token does not name *(agent's call, 2026-12-08)*.
  @override
  Result<Formation, OpError> apply(
    Formation formation, {
    int progressions = 0,
  }) => _applyAllemande(
    formation,
    progressions: progressions,
    besideShift: false,
  );

  /// [apply] as a part of a `meanwhile` whose other role shifts at the same
  /// time ([Meanwhile]). Danced one grouping over on an odd number of
  /// quarters, each turner takes the row the turn crossed her into: the
  /// shifting dancers step into the rows the turners leave, so the side cell
  /// beside her own row is not hers to settle into *(agent's call,
  /// user-ratified 2026-12-09, from The Country of Marriage, where Hudson's
  /// note reads its "N2 men allemande left ¾ || Women shift left" like Maid
  /// Marian's Fancy's women's ¾ beside the men's shift)*. On the same turns, a
  /// turner at an end with no one to turn with stays where she stood, so
  /// the shifters can step around her *(agent's call, the same dance)*.
  Result<Formation, OpError> _applyBesideShift(
    Formation formation, {
    int progressions = 0,
  }) =>
      _applyAllemande(formation, progressions: progressions, besideShift: true);

  Result<Formation, OpError> _applyAllemande(
    Formation formation, {
    required int progressions,
    required bool besideShift,
  }) {
    final among = _among;
    if (among == null) {
      return super.apply(formation, progressions: progressions);
    }
    // Re-banding below would meet the line before the base guard (§8.5.16),
    // and would read a Celtic knot line in a phase it does not stand in
    // (§8.5.18).
    if (_refusedInCentreLine(formation) case final refused?) return refused;
    if (_inCelticKnot(formation) case final refused?) return refused;
    formation = settleCelticKnot(formation) ?? formation;
    if (!dancesOver(formation, progressions)) {
      return super.apply(formation, progressions: progressions);
    }
    final over = toggleBandPhase(formation);
    if (_standsWithNamed(formation, over, among) != true) {
      return Err(
        OpError(
          ErrorKind.whoMismatch,
          'allemande names the ${among > 0 ? 'next' : 'previous'} '
          "neighbours' ${who.key}, who started ${among.abs()} grouping(s) "
          'along the set, but they stand together neither in the hands four '
          'nor one grouping over',
        ),
      );
    }
    final landed = super.apply(over, progressions: progressions).map((danced) {
      final back = toggleBandPhase(danced);
      bool sideFree(int row, int col) {
        final side = switch (col) {
          1 => 0,
          3 => kColumnCount - 1,
          _ => col,
        };
        final at = formation.dancerAt(Position(row, side));
        return at == null || whoIncludes(formation, at, who);
      }

      Position landing(DancerId id) {
        final crossed = back.stateOf(id).position;
        // On an odd number of quarters beside a shift, a turner with no
        // one to turn with, at an end, stays where she stood.
        if (besideShift &&
            endsInWave &&
            handsFourBandContaining(over, over.stateOf(id).row) == null) {
          return formation.stateOf(id).position;
        }
        // Only a turn ending in a wave (an odd number of quarters) keeps
        // its row; a half or whole turn lands where it turned.
        if (!endsInWave || besideShift) return crossed;
        final kept = Position(formation.stateOf(id).row, crossed.col);
        if (kept == crossed) return crossed;
        return sideFree(kept.row, kept.col) ? kept : crossed;
      }

      final moved = {
        for (final id in formation.dancers.keys)
          if (whoIncludes(formation, id, who))
            id: back.stateOf(id).movedTo(landing(id)),
      };
      final cells = <Position>{
        for (final id in formation.dancers.keys)
          if (!moved.containsKey(id)) formation.stateOf(id).position,
      };
      for (final state in moved.values) {
        if (!cells.add(state.position)) return null;
      }
      return formation.withUpdates(moved);
    });
    return switch (landed) {
      Ok(value: final Formation f) => Ok(f),
      Ok() => _notOver('two dancers would land in one cell'),
      Err(:final error) => _notOver(error.detail ?? error.kind.name),
    };
  }

  /// Whether, with the set grouped as [grouped], every pair of [who] the
  /// hands fours hold started [among] groupings apart along the set, counted
  /// from their original places (`homeGrouping`), as `crossHandsFourRefusal`
  /// checks the neighbour sets. Only pairs of different numbers are checked,
  /// since next and previous are told by number and direction of travel;
  /// nor are dancers waiting out in [formation]. With no pair to check it is
  /// null.
  bool? _standsWithNamed(Formation formation, Formation grouped, int among) {
    var checked = false;
    for (final band in handsFourBands(grouped)) {
      final pairs = resolveWhoPairs(
        grouped,
        who,
        topRow: band.topRow,
        bottomRow: band.bottomRow,
      );
      for (final pair in pairs) {
        if (formation.stateOf(pair.a).waitingOut ||
            formation.stateOf(pair.b).waitingOut ||
            formation.stateOf(pair.a).number ==
                formation.stateOf(pair.b).number) {
          continue;
        }
        final actual = homeGrouping(pair.b) - homeGrouping(pair.a);
        if (actual != among * travelDirection(formation, pair.a)) return false;
        checked = true;
      }
    }
    return checked ? true : null;
  }

  Err<Formation, OpError> _notOver(String why) => Err(
    OpError(
      ErrorKind.whoMismatch,
      'allemande with the ${amongNeighbours! > 0 ? 'next' : 'previous'} '
      "neighbours' ${who.key} cannot be danced one grouping over: $why",
    ),
  );

  /// The turning pair. A precondition in the relaxed `do_si_do` sense: the
  /// named dancer may be in a different column.
  final WhoSet who;

  /// The hand given: `right` turns clockwise, `left` counter-clockwise. It
  /// does not change whole or half end positions, and on a quarter it is the
  /// token that fixes the resulting wave's handedness: `right` builds the
  /// canonical wave — neighbours joining right on the sides, the centre pair
  /// joining left.
  final Hand hand;

  /// How far around, in full turns.
  final double turn;

  @override
  String get name => 'allemande';

  @override
  Iterable<WhoSet?> get dancerSets => [who];

  @override
  bool get progressionEligible => true;

  /// A quarter or three-quarter turn reads the wave it may start from, so it
  /// keeps the offsets: a pair already holding hands in a wave turns from
  /// there (§8.5.7). Whole and half turns settle them, except as
  /// [keepsWaveOffsetsIn] says.
  @override
  bool get preservesWaveOffsets => rotationAmountOf(turn).landsInWave;

  /// A half turn by the centre pair of a two-faced line is danced where they
  /// stand, so the line keeps its shape (`docs/fundamentals.md` §8.5.12).
  /// So is a whole, half or one-and-a-half turn by pairs already holding
  /// this hand in a short wave: each pair trades places, or comes back to
  /// its own, and the wave stays (§8.5.15).
  @override
  bool keepsWaveOffsetsIn(Formation formation) =>
      preservesWaveOffsets ||
      (rotationAmountOf(turn) == RotationAmount.half &&
          _twoFacedCentres(formation)) ||
      turnsInShortWaves(formation);

  /// Whether this whole, half or one-and-a-half turn is danced in the short
  /// waves it stands in, keeping them (§8.5.15): every pair it names holds this hand in
  /// a short wave, as a side pair or a centre pair, and there is at least
  /// one. Never for a
  /// set named by distance (`nextNeighbors`, ...): the set is re-banded before
  /// that figure is danced, so the pairs read here are not the ones that turn
  /// *(agent's call, from review)*.
  bool turnsInShortWaves(Formation formation) {
    final amount = rotationAmountOf(turn);
    if (amount != RotationAmount.half && amount != RotationAmount.whole) {
      return false;
    }
    if (who.isCrossHandsFour) return false;
    final pairs = whoPairsInSet(formation, who);
    return pairs.isNotEmpty &&
        pairs.every((pair) {
          final hold = waveHoldOf(formation, pair);
          return hold != null &&
              hold.hand == hand &&
              (hold.shape == WaveHoldShape.short ||
                  hold.shape == WaveHoldShape.shortCentre);
        });
  }

  /// Whether every pair this allemande names is the centre pair of a
  /// two-faced line, and there is at least one.
  bool _twoFacedCentres(Formation formation) {
    final centres = <Position>{};
    for (final band in handsFourBands(formation)) {
      final halves = twoFacedHalves(formation, band);
      if (halves == null) continue;
      for (final (row, centre, _) in halves) {
        centres.add(Position(row, centre));
      }
    }
    if (centres.isEmpty) return false;
    final pairs = whoPairsInSet(formation, who);
    return pairs.isNotEmpty &&
        pairs.every(
          (pair) =>
              centres.contains(formation.stateOf(pair.a).position) &&
              centres.contains(formation.stateOf(pair.b).position),
        );
  }

  /// An odd-quarter turn by the pairs of the long wave down the centre
  /// turns them out of it (§8.5.17).
  @override
  bool readsCentreLine(Formation formation) => _waveLine(formation) != null;

  /// The set after this turn takes the set into or out of the long wave
  /// down the centre (§8.5.17), or `null` when it does neither: an
  /// odd-quarter turn by pairs that stand one across each row, or one in
  /// each row of the line.
  Formation? _waveLine(Formation formation) {
    final amount = rotationAmountOf(turn);
    if (!amount.landsInWave || who.isCrossHandsFour) return null;
    final threeQuarters = amount == RotationAmount.threeQuarter;
    final pairs = whoPairsInSet(formation, who);
    if (pairs.isEmpty) return null;
    return turnOutOfWaveLine(
          formation,
          pairs,
          hand: hand,
          threeQuarters: threeQuarters,
        ) ??
        turnIntoWaveLine(
          formation,
          pairs,
          hand: hand,
          threeQuarters: threeQuarters,
        );
  }

  @override
  OpError? checkPreconditions(Formation formation) {
    if (!rotationAmountOf(turn).landsInWave) return null;
    if (_waveLine(formation) != null) return null;
    for (final pair in whoPairsInSet(formation, who)) {
      final hold = waveHoldOf(formation, pair);
      if (hold == null ||
          hold.shape != WaveHoldShape.centre ||
          hold.hand != hand) {
        continue;
      }
      if (centreWaveSides(formation, pair) != null) continue;
      return OpError(
        ErrorKind.unresolvableDancerSet,
        '$name turn: $turn turns ${pair.a} and ${pair.b} out of the centre '
        'long wave into a short wave, which needs the other two dancers of '
        'their hands four standing one on each side of the set',
      );
    }
    // A pair already holding this hand in a wave turns from there (§8.5.7).
    // Every other pair leaves the wave first, exactly as before, and is held
    // to the along-the-set rule from the settled cells.
    final settled = normalizeWaveOffsets(formation, alsoOutsideBands: true);
    final pairs = whoPairsInSet(formation, who);
    final unheld = [
      for (final pair in pairs)
        if (!_heldFor(formation, pair)) pair,
    ];
    final across = _acrossLandings(
      settled,
      unheld,
      reserved: _heldLandings(formation, pairs),
      before: formation,
    );
    return _requireAlongTheSet(
      settled,
      name,
      'turn',
      turn,
      pairs: [
        for (final pair in unheld)
          if (!across.containsKey(pair)) pair,
      ],
    );
  }

  /// Where each across-the-set pair of [pairs] lands: beside the corners
  /// for a diagonal pair on the side lines facing along the set
  /// ([quarterTurnAcrossToCorners], unless [acrossIntoCentre]), otherwise in
  /// the centre column ([quarterTurnAcrossIntoCentre]).
  ///
  /// A pair is left out when it has no landing, and so is every pair whose
  /// landing shares a cell with another's: two couples of one hands four
  /// turning across at once would both claim its centre cells, and which
  /// way that resolves is not known, so it stays deferred *(agent's call)*.
  /// So is every pair landing on a cell in [reserved], where a pair turning
  /// from its hold in the same figure ends: the centre pair of a short wave
  /// turns into the same centre cells as its ends would.
  Map<DancerPair, Map<DancerId, DancerState>> _acrossLandings(
    Formation settled,
    Iterable<DancerPair> pairs, {
    required Map<DancerId, DancerState> reserved,
    required Formation before,
  }) {
    final landings = <DancerPair, Map<DancerId, DancerState>>{};
    final turning = {
      for (final pair in pairs) ...[pair.a, pair.b],
      ...reserved.keys,
    };
    const east = kColumnCount - 1;
    bool onSides(DancerPair pair) => [pair.a, pair.b].every((id) {
      final col = before.stateOf(id).col;
      return col == 0 || col == east;
    });
    for (final pair in pairs) {
      if (settled.stateOf(pair.a).col == settled.stateOf(pair.b).col) continue;
      final threeQuarters =
          rotationAmountOf(turn) == RotationAmount.threeQuarter;
      if (!acrossIntoCentre &&
          amongNeighbours == null &&
          !who.isCrossHandsFour &&
          onSides(pair)) {
        final corners = quarterTurnAcrossToCorners(
          settled,
          pair,
          hand: hand,
          threeQuarters: threeQuarters,
          turning: turning,
        );
        if (corners != null) {
          landings[pair] = corners;
          continue;
        }
      }
      final landing = quarterTurnAcrossIntoCentre(
        settled,
        pair,
        hand: hand,
        threeQuarters: rotationAmountOf(turn) == RotationAmount.threeQuarter,
      );
      if (landing != null) landings[pair] = landing;
    }
    final claims = <Position, int>{};
    for (final landing in landings.values) {
      for (final state in landing.values) {
        claims.update(state.position, (n) => n + 1, ifAbsent: () => 1);
      }
    }
    final held = {for (final state in reserved.values) state.position};
    landings.removeWhere(
      (_, landing) => landing.values.any(
        (state) => claims[state.position]! > 1 || held.contains(state.position),
      ),
    );
    return landings;
  }

  /// Where the pairs of [pairs] already holding this [hand] in a wave land,
  /// turning from the hold (§8.5.7).
  Map<DancerId, DancerState> _heldLandings(
    Formation formation,
    List<DancerPair> pairs,
  ) => quarterTurnFromWaveHold(
    formation,
    [
      for (final pair in pairs)
        if (_heldFor(formation, pair)) pair,
    ],
    hand: hand,
    threeQuarters: rotationAmountOf(turn) == RotationAmount.threeQuarter,
  );

  @override
  Result<Formation, OpError> perform(Formation formation) {
    final amount = rotationAmountOf(turn);
    if (amount == RotationAmount.whole) return Ok(formation);
    if (_waveLine(formation) case final line?) return Ok(line);
    if (amount.landsInWave) {
      final threeQuarters = amount == RotationAmount.threeQuarter;
      final pairs = whoPairsInSet(formation, who);
      final held = [
        for (final pair in pairs)
          if (_heldFor(formation, pair)) pair,
      ];
      // Everyone not turning from a hold leaves the wave as any other figure
      // would (§8.5.4); the held pairs are then turned from where they stood.
      final normalized = normalizeWaveOffsets(
        formation,
        alsoOutsideBands: true,
      );
      final turnedFromHold = _heldLandings(formation, pairs);
      final across = _acrossLandings(
        normalized,
        [
          for (final pair in pairs)
            if (!held.contains(pair)) pair,
        ],
        reserved: turnedFromHold,
        before: formation,
      );
      // A corner landing carries the hands four's other two with it (§8.5.6);
      // a centre-column one only the pair.
      if (across.values.any((landing) => landing.length > 2)) {
        _noteCornerTurn();
      }
      final settled = quarterTurnIntoWave(
        normalized,
        [
          for (final pair in pairs)
            if (!held.contains(pair) && !across.containsKey(pair)) pair,
        ],
        hand: hand,
        afterHalfTurn: threeQuarters,
      ).withUpdates({for (final landing in across.values) ...landing});
      final turned = settled.withUpdates(turnedFromHold);
      // At a change-over the end couple's dancer of the turning role joins
      // the wave it is about to come back into (§10.2.4).
      return Ok(
        turned.withUpdates(
          _endsJoiningTheWave(turned, {
            for (final pair in across.keys) ...[pair.a, pair.b],
          }),
        ),
      );
    }
    return Ok(
      swapPairs(
        formation,
        whoPairsInSet(formation, who),
        facing: (before, after, other) =>
            (before.facing.isConcrete
                ? _alongTheSetFinish(after, other)
                : null) ??
            before.facing.reversed,
      ),
    );
  }

  /// The way a dancer of a pair turning along a side line faces when the
  /// half turn ends at [after], with the other dancer at [other]: still
  /// travelling the way the turn carried them, across the set. A left turn
  /// wheels counter-clockwise seen from above, so the dancer who finishes up
  /// the set faces out of the west line and into the east one, and the one
  /// below faces the other way; a right turn is the mirror. A couple facing
  /// across after an allemande left therefore has its robin facing in and its
  /// lark out. *(User-ruled 2026-11-24, note on Heather's Hop Redux: "R2-D
  /// should be facing in (along with all the other robins) because of the
  /// allemande left", and L1-A facing out. The agent's calls: the rule is
  /// read from the turn's direction rather than from role, and applies to
  /// the right hand by the same geometry.)*
  ///
  /// `null` for a pair not on one side line, which keeps reversing, as does
  /// a Flexible facing *(agent's call)*.
  Facing? _alongTheSetFinish(Position after, Position other) {
    if (after.col != other.col || after.row == other.row) return null;
    if (after.col != 0 && after.col != kColumnCount - 1) return null;
    final up = after.row < other.row;
    final west = up == (hand == Hand.left);
    return west ? Facing.acrossWest : Facing.acrossEast;
  }

  /// End crossing (§10.8): a half turn trades the pair's places; any other
  /// turn leaves them where they stand *(agent's call, 2026-12-01)*.
  @override
  Map<DancerId, DancerState> _danceAtEnds(
    Formation formation,
    List<DancerPair> pairs,
  ) => rotationAmountOf(turn) == RotationAmount.half
      ? Operation._traded(formation, pairs)
      : const {};

  /// The dancers of the turning role waiting out at an end who join the
  /// centre wave this turn built, when it carries the progression
  /// (`docs/fundamentals.md` §10.2.4): each steps into the centre of their
  /// own row when that cell is free and the dancer beside it in the centre
  /// column is one who has just turned into it ([landed]). They face the
  /// other way from that dancer, as alternate dancers of a wave do, and stay
  /// marked waiting out; the change-over that follows brings them in.
  ///
  /// From Hudson's positioning-sheet answers on One Fish, Two Fish, Right and
  /// Left Through Fish (Caller's Box #14938, 2026-12-05): in "N2 women
  /// allemande right 3/4 || Men shift left" the robin of the couple out at
  /// each end joins the robins' wave, so her N3 allemande is with the robin
  /// who stood at that end of it, "like Mary Cay's Reel or
  /// Maid Marian's Fancy". Limiting it to the flagged figure is the agent's
  /// call: on every figure the out lark of Cut to the Jack (#19839) stepped
  /// into the men's 1¼ wave and never left it.
  Map<DancerId, DancerState> _endsJoiningTheWave(
    Formation formation,
    Set<DancerId> landed,
  ) {
    if (!_changingOver) return const {};
    final role = switch (who) {
      WhoSet.role1s => Role.lark,
      WhoSet.role2s => Role.robin,
      _ => null,
    };
    if (role == null || landed.isEmpty) return const {};
    const centre = kColumnCount ~/ 2;
    final joins = <DancerId, DancerState>{};
    for (final MapEntry(key: id, value: state) in formation.dancers.entries) {
      if (id.role != role || !state.waitingOut) continue;
      if (formation.dancerAt(Position(state.row, centre)) != null) continue;
      for (final step in const [-1, 1]) {
        final next = formation.dancerAt(Position(state.row + step, centre));
        if (next == null || !landed.contains(next)) continue;
        final facing = formation.stateOf(next).facing;
        joins[id] = state.copyWith(
          position: Position(state.row, centre),
          facing: facing.isConcrete ? facing.reversed : state.facing,
        );
        break;
      }
    }
    return joins;
  }

  /// Whether [pair] already holds this allemande's [hand] in a wave, and so
  /// turns from there rather than from facing each other.
  bool _heldFor(Formation formation, DancerPair pair) =>
      waveHoldOf(formation, pair)?.hand == hand;

  @override
  bool operator ==(Object other) =>
      other is Allemande &&
      other.amongNeighbours == amongNeighbours &&
      other.acrossIntoCentre == acrossIntoCentre &&
      other.who == who &&
      other.hand == hand &&
      other.turn == turn;

  @override
  int get hashCode =>
      Object.hash(name, who, hand, turn, amongNeighbours, acrossIntoCentre);

  @override
  String toString() =>
      'allemande(${who.key}, ${hand.key}, $turn'
      '${amongNeighbours == null ? '' : ', among $amongNeighbours'}'
      '${acrossIntoCentre ? ', into centre' : ''})';
}

/// `two_hand_turn` — the pair take **both** hands and turn around each other.
///
/// The two-handed hold is the whole difference from [Allemande]. It keeps the
/// pair face to face throughout, so the ending facing is **relational** —
/// toward the other dancer, derived from where they finish — rather than a
/// rotation of the input facing.
///
/// It also means the move carries no direction token at all, which is why a
/// quarter turn is *doubly* undetermined here: `allemande` at least has a hand
/// to fix the wave's direction.
final class TwoHandTurn extends Operation {
  const TwoHandTurn({this.who = WhoSet.partners, this.turn = 1.0});

  /// The turning pair.
  final WhoSet who;

  /// How far around, in full turns.
  final double turn;

  @override
  String get name => 'two_hand_turn';

  @override
  Iterable<WhoSet?> get dancerSets => [who];

  @override
  bool get progressionEligible => true;

  @override
  OpError? checkPreconditions(Formation formation) {
    final quarter = _requireWholeOrHalf(turn, name, 'turn');
    if (quarter != null) return quarter;

    final apart = firstNonAdjacentPair(
      formation,
      whoPairsInSet(formation, who),
    );
    if (apart == null) return null;
    return OpError(
      ErrorKind.unresolvableDancerSet,
      'two_hand_turn needs the pair side by side for a two-handed hold, but '
      '${apart.a} and ${apart.b} are diagonal',
    );
  }

  @override
  Result<Formation, OpError> perform(Formation formation) {
    final pairs = whoPairsInSet(formation, who);
    if (rotationAmountOf(turn) == RotationAmount.half) {
      return Ok(
        swapPairs(
          formation,
          pairs,
          facing: (before, after, other) =>
              facingToward(after, other) ?? before.facing,
        ),
      );
    }

    // A whole turn moves nobody, but the pair still finishes facing each
    // other, and a downstream precondition may read that.
    final changes = <DancerId, DancerState>{};
    for (final pair in pairs) {
      final stateA = formation.stateOf(pair.a);
      final stateB = formation.stateOf(pair.b);
      final toward = facingToward(stateA.position, stateB.position);
      if (toward == null) continue;
      changes[pair.a] = stateA.copyWith(facing: toward);
      changes[pair.b] = stateB.copyWith(facing: toward.reversed);
    }
    return Ok(formation.withUpdates(changes));
  }

  @override
  bool operator ==(Object other) =>
      other is TwoHandTurn && other.who == who && other.turn == turn;

  @override
  int get hashCode => Object.hash(name, who, turn);

  @override
  String toString() => 'two_hand_turn(${who.key}, $turn)';
}

/// `shoulder_round` — two dancers walk around each other facing, without hands.
/// Also called a gypsy or a gyre.
///
/// Positionally the face-to-face twin of `do_si_do`. The difference is that it
/// **carries a determinate facing**, keyed off which shoulder passes: see
/// [focusFacing].
///
/// The exception is a **quarter**, where the pair lands in a short wave (or,
/// standing across the set with one dancer in the centre column, in a long
/// wave on that side line) and
/// §8.5.6's rule that the wave owns the facing overrides the focus rule — a
/// wave whose dancers did not alternate would not be a wave. `shoulder` then
/// plays the part `allemande`'s `hand` plays, fixing the wave's handedness,
/// and a pair already standing in a wave on that shoulder side turns rigidly
/// from there, as an allemande holding that hand does (§8.5.7; user-ruled
/// 2026-12-02).
final class ShoulderRound extends Operation {
  const ShoulderRound({
    this.who = WhoSet.neighbors,
    this.shoulder = Hand.right,
    this.turn = 1.0,
  });

  /// The pair that goes around. Relaxed precondition, as `do_si_do`.
  final WhoSet who;

  /// Which shoulder passes. This is the **focus** that fixes the ending facing,
  /// though it is irrelevant to the end position at whole and half turns. On a
  /// quarter it instead fixes the handedness of the wave the pair lands in:
  /// `right` builds the canonical wave (§8.5.6).
  final Hand shoulder;

  /// How far around, in full turns. `1` is once around, back to place.
  final double turn;

  @override
  String get name => 'shoulder_round';

  @override
  Iterable<WhoSet?> get dancerSets => [who];

  @override
  bool get progressionEligible => true;

  /// A quarter or three-quarter turn reads the wave it may start from, so it
  /// keeps the offsets, as `allemande` does (§8.5.7). Whole and half turns
  /// settle them.
  @override
  bool get preservesWaveOffsets => rotationAmountOf(turn).landsInWave;

  @override
  OpError? checkPreconditions(Formation formation) {
    if (!rotationAmountOf(turn).landsInWave) return null;
    // A pair standing in a wave with this shoulder joined turns from there
    // (§8.5.7); every other pair leaves the wave first and is held to the
    // along-the-set rule from the settled cells.
    final settled = normalizeWaveOffsets(formation, alsoOutsideBands: true);
    if (_ontoSides(formation) != null) return null;
    return _requireAlongTheSet(
      settled,
      name,
      'turn',
      turn,
      pairs: [
        for (final pair in whoPairsInSet(formation, who))
          if (!_heldFor(formation, pair)) pair,
      ],
    );
  }

  /// The set after every pair turns onto a side line, when each stands
  /// across the set in one row with one dancer on a side line and the other
  /// in the centre column ([quarterTurnAcrossOntoSide], §8.5.6); `null` when
  /// a pair does not stand so, or two would share a cell, or one would land
  /// on a dancer who stays put. Every pair must stand so: a set where some
  /// pairs do and others (a pair held in a wave, §8.5.7, whose two stand in
  /// adjacent rows, included) do not keeps the old refusal. The pairs
  /// are read before settling, which would send the centre dancer back to
  /// the side line it left (§8.5.4); everyone else settles as on the other
  /// quarter landings, waiting couples included.
  Formation? _ontoSides(Formation formation) {
    final pairs = whoPairsInSet(formation, who);
    if (pairs.isEmpty) return null;
    final changes = <DancerId, DancerState>{};
    for (final pair in pairs) {
      final landing = quarterTurnAcrossOntoSide(
        formation,
        pair,
        hand: shoulder,
        threeQuarters: rotationAmountOf(turn) == RotationAmount.threeQuarter,
      );
      if (landing == null) return null;
      changes.addAll(landing);
    }
    final settled = normalizeWaveOffsets(formation, alsoOutsideBands: true);
    final cells = <Position>{};
    for (final state in changes.values) {
      if (!cells.add(state.position)) return null;
      for (final set in [formation, settled]) {
        final there = set.dancerAt(state.position);
        if (there != null && !changes.containsKey(there)) return null;
      }
    }
    return settled.withUpdates(changes);
  }

  /// The set after every pair, each standing across the set within one
  /// hands four's band, turns into the centre column, where an `allemande`
  /// joined by this [shoulder]'s hand lands a pair across the set
  /// ([quarterTurnAcrossIntoCentre], §8.5.6; not the corners a diagonal
  /// allemande facing along the set turns to); `null` when a pair does not stand so, two would share a cell,
  /// or one would land on a dancer who stays put. Danced only inside a
  /// `meanwhile` while the other role shifts ([_ShoulderRoundIntoCentre]):
  /// Hudson drew One for Larry, where the other role stays put, with the
  /// pair beside them in c1 and c3 instead, so that case stays deferred. Each pair must stand on
  /// the two side columns as handed (not in a wave's offsets or the centre
  /// column); the landing is then read from the settled set, as the
  /// allemande's is. *(Agent's call, 2026-12-09, from
  /// Hudson's grid for For Brinda: the robins' right shoulder round ¾ from
  /// the two sides of a band ends with them in the band's centre cells,
  /// where the allemande's ratified landing puts them.)*
  Formation? _intoCentre(Formation formation) {
    if (!rotationAmountOf(turn).landsInWave) return null;
    final settled = normalizeWaveOffsets(formation, alsoOutsideBands: true);
    final pairs = whoPairsInSet(settled, who);
    if (pairs.isEmpty) return null;
    final changes = <DancerId, DancerState>{};
    for (final pair in pairs) {
      // Both on the side columns as handed, one on each: a pair settling
      // there out of a wave would turn from the wave, which is not known.
      final cols = {
        formation.stateOf(pair.a).col,
        formation.stateOf(pair.b).col,
      };
      if (!(cols.length == 2 &&
          cols.containsAll(const [0, kColumnCount - 1]))) {
        return null;
      }
      final landing = quarterTurnAcrossIntoCentre(
        settled,
        pair,
        hand: shoulder,
        threeQuarters: rotationAmountOf(turn) == RotationAmount.threeQuarter,
      );
      if (landing == null) return null;
      changes.addAll(landing);
    }
    final cells = <Position>{};
    for (final state in changes.values) {
      if (!cells.add(state.position)) return null;
      final there = settled.dancerAt(state.position);
      if (there != null && !changes.containsKey(there)) return null;
    }
    return settled.withUpdates(changes);
  }

  /// Whether [pair] stands in a wave joined by this [shoulder]'s hand, and so
  /// turns rigidly from there, as an `allemande` holding that hand does
  /// (§8.5.7). A centre long-wave pair counts only when its band has a side
  /// dancer on each side to bring in as the ends. *(User-ruled 2026-12-02,
  /// from Hudson's notes on New Suspect Reel and Cha Cha Chatham: a shoulder
  /// round three quarters from the short waves a turn left lands where an
  /// allemande would.)*
  bool _heldFor(Formation formation, DancerPair pair) {
    final hold = waveHoldOf(formation, pair);
    if (hold == null || hold.hand != shoulder) return false;
    return hold.shape != WaveHoldShape.centre ||
        centreWaveSides(formation, pair) != null;
  }

  @override
  Result<Formation, OpError> perform(Formation formation) {
    final amount = rotationAmountOf(turn);
    if (amount.landsInWave) {
      final onto = _ontoSides(formation);
      if (onto != null) return Ok(onto);
      final pairs = whoPairsInSet(formation, who);
      final held = [
        for (final pair in pairs)
          if (_heldFor(formation, pair)) pair,
      ];
      final turnedFromHold = quarterTurnFromWaveHold(
        formation,
        held,
        hand: shoulder,
        threeQuarters: amount == RotationAmount.threeQuarter,
      );
      return Ok(
        quarterTurnIntoWave(
          normalizeWaveOffsets(formation, alsoOutsideBands: true),
          [
            for (final pair in pairs)
              if (!held.contains(pair)) pair,
          ],
          hand: shoulder,
          afterHalfTurn: amount == RotationAmount.threeQuarter,
        ).withUpdates(turnedFromHold),
      );
    }
    final moved = amount == RotationAmount.half
        ? swapPairs(formation, whoPairsInSet(formation, who))
        : formation;
    return Ok(
      mapBandFacing(
        moved,
        (id, state, band) =>
            focusFacing(focus: shoulder, at: state.position, band: band),
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ShoulderRound &&
      other.who == who &&
      other.shoulder == shoulder &&
      other.turn == turn;

  @override
  int get hashCode => Object.hash(name, who, shoulder, turn);

  @override
  String toString() => 'shoulder_round(${who.key}, ${shoulder.key}, $turn)';
}

/// `mad_robin` — an orbit **along** the set: each dancer circles their
/// column-mate while facing across.
///
/// The axis is fixed by the figure rather than chosen by `who`, so a half turn
/// is a global row swap regardless of which pair is named as going in front
/// first. Both `direction` and `whom` are descriptive at whole and half turns.
final class MadRobin extends Operation {
  const MadRobin({
    this.who = WhoSet.ones,
    this.turn = 1.0,
    this.direction,
    this.whom,
  });

  /// The pair that steps in front first. Descriptive.
  final WhoSet who;

  /// The orbit amount, in full turns.
  final double turn;

  /// The rotation sense. `null` is the upstream `unspecified` sentinel.
  /// Styling at whole and half turns — 180° lands the same either way.
  final SpinDirection? direction;

  /// The pair you travel around. `null` is the `unspecified` sentinel; the
  /// along-set axis is already fixed by the figure, so this is descriptive.
  final WhoSet? whom;

  @override
  String get name => 'mad_robin';

  @override
  Iterable<WhoSet?> get dancerSets => [who, whom];

  /// A quarter or three quarters with a stated [direction] lands each pair of
  /// column-mates offset as a short wave would place them, without changing
  /// rows, every dancer facing across into the set: clockwise, three quarters
  /// lands the left-hand wave's cells and a quarter (or 1¼) the right-hand
  /// wave's; counter-clockwise mirrors that. *(Agent's call, 2026-12-08, from
  /// Hudson's positions on the Wave Turns sheet for It's 3 am, and I'm Coming
  /// Home (19531, ¾) and For All, There Exists, Such That (15817, 1¼).)*
  /// With no direction the landing is unknown, and the turn is deferred; so
  /// is a quarter in a hands four whose dancers are not all column-mates on
  /// the side lines, where no worked example says where they go.
  @override
  OpError? checkPreconditions(Formation formation) {
    if (!rotationAmountOf(turn).landsInWave) return null;
    if (direction == null) return _requireWholeOrHalf(turn, name, 'turn');
    if (_waveLanding(formation) != null) return null;
    return OpError(
      ErrorKind.unsupportedParam,
      '$name turn: $turn lands in a wave only from column-mates on the side '
      'lines; a hands four standing otherwise is deferred',
    );
  }

  /// The set after a quarter with a stated [direction], or `null` when a
  /// hands four has a dancer who is not one of a pair of column-mates on a
  /// side line.
  Formation? _waveLanding(Formation formation) {
    final settled = normalizeWaveOffsets(formation, alsoOutsideBands: true);
    final threeQuarters = rotationAmountOf(turn) == RotationAmount.threeQuarter;
    final clockwise = direction == SpinDirection.clockwise;
    final hand = threeQuarters == clockwise ? Hand.left : Hand.right;
    final changes = <DancerId, DancerState>{};
    for (final band in handsFourBands(settled)) {
      for (final col in const [0, kColumnCount - 1]) {
        final top = settled.dancerAt(Position(band.topRow, col));
        final bottom = settled.dancerAt(Position(band.bottomRow, col));
        if (top == null || bottom == null) continue;
        for (final (id, row) in [
          (top, band.topRow),
          (bottom, band.bottomRow),
        ]) {
          final state = settled.stateOf(id);
          final rowFacing = row == band.topRow ? Facing.down : Facing.up;
          changes[id] = state.copyWith(
            position: Position(
              row,
              waveOffsetColumn(col: col, facing: rowFacing, hand: hand),
            ),
            facing: acrossFacingInto(col),
          );
        }
      }
      for (final row in [band.topRow, band.bottomRow]) {
        for (final id in settled.dancersInRow(row)) {
          if (!changes.containsKey(id)) return null;
        }
      }
    }
    return settled.withUpdates(changes);
  }

  @override
  Result<Formation, OpError> perform(Formation formation) {
    final amount = rotationAmountOf(turn);
    if (amount.landsInWave) {
      final refused = checkPreconditions(formation);
      if (refused != null) return Err(refused);
      return Ok(_waveLanding(formation)!);
    }
    return Ok(
      reflectBands(
        formation,
        rows: amount == RotationAmount.half,
        facing: (before, after, band) => acrossFacingInto(after.col),
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is MadRobin &&
      other.who == who &&
      other.turn == turn &&
      other.direction == direction &&
      other.whom == whom;

  @override
  int get hashCode => Object.hash(name, who, turn, direction, whom);

  @override
  String toString() => 'mad_robin(${who.key}, $turn)';
}

/// `orbit` — the `who` dancers travel around the outside of the hands four.
///
/// The one figure whose amount lives in an `amount` slot: its `turn` is spent
/// on the spin direction instead.
///
/// A half orbit is a 180° rotation about the centre of the hands four, which
/// maps the two Larks — diagonally opposite in Duple Improper — exactly onto
/// each other. For a same-role `who` the swap rule is therefore provably the
/// real orbit.
///
/// ⚠️ **For a couple `who` it is not.** The 1s are row-mates, so rotating them
/// about the centre would carry them onto the 2s' cells, which only resolves
/// once the centre figure's outcome is known. `Meanwhile` dances each part
/// on its own, so it does not resolve that either. The swap rule is applied to every `who` on the user's
/// ruling; the caveat is recorded here because the baseline default `who` is
/// `ones`, so the default invocation is the caveated case.
final class Orbit extends Operation {
  const Orbit({
    this.who = WhoSet.ones,
    this.turn = SpinDirection.clockwise,
    this.amount = 0.5,
  });

  /// The orbiting dancers.
  final WhoSet who;

  /// The rotation sense. Not an amount — see [amount].
  final SpinDirection turn;

  /// How far around, in full turns.
  final double amount;

  @override
  String get name => 'orbit';

  @override
  Iterable<WhoSet?> get dancerSets => [who];

  @override
  bool get progressionEligible => true;

  @override
  OpError? checkPreconditions(Formation formation) =>
      _requireWholeOrHalf(amount, name, 'amount');

  @override
  Result<Formation, OpError> perform(Formation formation) {
    if (rotationAmountOf(amount) == RotationAmount.whole) return Ok(formation);
    return Ok(
      swapPairs(
        formation,
        whoPairsInSet(formation, who),
        // The "facing (output): Flexible" contract, scoped to the orbiting
        // dancers rather than the band. Unlike `circle` and `star`, an orbit
        // moves only its `who` - usually two of the four - so loosening the
        // whole hands four would discard the facing of dancers who never
        // moved. A whole orbit is the identity and returns above, so nobody
        // reaches here without having gone somewhere.
        facing: (before, after, other) => Facing.flexible,
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Orbit &&
      other.who == who &&
      other.turn == turn &&
      other.amount == amount;

  @override
  int get hashCode => Object.hash(name, who, turn, amount);

  @override
  String toString() => 'orbit(${who.key}, ${turn.key}, $amount)';
}

/// `star_promenade` — all four rotate around a central star, couples
/// travelling as units.
///
/// A half is a 180° rotation of the whole ring, which is the diagonal swap.
/// A quarter needs a direction, and the Compendium removed this move's
/// `hand` parameter, so it is deferred unless the record states the centre
/// pair and its hand (Caller's Box's "(WR)", kept as the note and read by
/// the import into [centre] and [centreHand]). Then the couples go into, or
/// out of, the long line down the centre (§8.5.16).
final class StarPromenade extends Operation {
  const StarPromenade({
    this.who = WhoSet.role1s,
    this.turn = 0.5,
    this.centre,
    this.centreHand,
  });

  /// The role whose dancers join hands in the centre, when the record says.
  final WhoSet? centre;

  /// The hand the [centre] dancers join, when the record says. A right-hand
  /// star turns clockwise.
  final Hand? centreHand;

  /// An odd quarter is danced from the centre line, where it stands: the
  /// set is not settled first (§8.5.16).
  @override
  bool readsCentreLine(Formation formation) =>
      rotationAmountOf(turn).landsInWave;

  @override
  bool keepsWaveOffsetsIn(Formation formation) =>
      readsCentreLine(formation) && standsInCentreLine(formation);

  /// The dancer you pick up on the side. Descriptive; no positional effect at
  /// whole or half turns.
  final WhoSet who;

  /// The rotation amount, in full turns.
  final double turn;

  @override
  String get name => 'star_promenade';

  @override
  Iterable<WhoSet?> get dancerSets => [who];

  @override
  OpError? checkPreconditions(Formation formation) {
    final refused = _requireWholeOrHalf(turn, name, 'turn');
    if (refused == null || _line(formation) != null) return null;
    return refused;
  }

  /// The set after an odd-quarter turn into or out of the centre line, or
  /// `null` when the record does not state the centre or the set stands
  /// neither on the sides as couples nor in the line.
  Formation? _line(Formation formation) {
    final role = _roleOf(centre);
    final hand = centreHand;
    if (role == null || hand == null || who != WhoSet.partners) return null;
    final quarters = rotationAmountOf(turn) == RotationAmount.quarter ? 1 : 3;
    final clockwise = hand == Hand.right;
    return starPromenadeIntoLine(
          formation,
          whoPairsInSet(formation, who),
          quarters: quarters,
          clockwise: clockwise,
          centre: role,
        ) ??
        starPromenadeOutOfLine(
          formation,
          quarters: quarters,
          clockwise: clockwise,
          centre: role,
        );
  }

  @override
  Result<Formation, OpError> perform(Formation formation) {
    final amount = rotationAmountOf(turn);
    if (amount.landsInWave) {
      final refused = checkPreconditions(formation);
      if (refused != null) return Err(refused);
      return Ok(_line(formation)!);
    }
    final half = amount == RotationAmount.half;
    return Ok(reflectBands(formation, rows: half, columns: half));
  }

  @override
  bool operator ==(Object other) =>
      other is StarPromenade &&
      other.who == who &&
      other.turn == turn &&
      other.centre == centre &&
      other.centreHand == centreHand;

  @override
  int get hashCode => Object.hash(name, who, turn, centre, centreHand);

  @override
  String toString() =>
      'star_promenade(${who.key}, $turn'
      '${centre == null ? '' : ', centre ${centre!.key}'}'
      '${centreHand == null ? '' : ', ${centreHand!.key} hand'})';
}

/// A `shoulder_round` of one role, across a band, danced into the centre
/// column ([ShoulderRound._intoCentre], §8.5.6) as part of a `meanwhile`
/// whose other part shifts the other role. *(Agent's call, 2026-12-09, from
/// Hudson's grid for For Brinda: "Women right shoulder round ¾ || Men shift
/// right".)*
final class _ShoulderRoundIntoCentre extends Operation {
  const _ShoulderRoundIntoCentre(this.round);

  final ShoulderRound round;

  @override
  String get name => round.name;

  @override
  Iterable<WhoSet?> get dancerSets => round.dancerSets;

  @override
  bool get preservesWaveOffsets => round.preservesWaveOffsets;

  @override
  Result<Formation, OpError> perform(Formation formation) =>
      switch (round._intoCentre(formation)) {
        final landed? => Ok(landed),
        null => Err(
          OpError(
            ErrorKind.unsupportedParam,
            '$name turn: ${round.turn} into the centre column refused',
          ),
        ),
      };

  @override
  String toString() => '$round (into the centre column)';
}

/// [figures] with a one-role `shoulder_round` across a band danced into the
/// centre column, when the only other part shifts the other role and every
/// pair lands there ([_ShoulderRoundIntoCentre]); otherwise [figures].
List<Operation> _withShoulderRoundIntoCentre(
  Formation formation,
  List<Operation> figures,
) {
  if (figures.length != 2) return figures;
  final round = figures.whereType<ShoulderRound>().firstOrNull;
  final shift = figures.whereType<Shift>().firstOrNull;
  if (round == null || shift == null) return figures;
  final turning = _roleOf(round.who);
  final shifting = _roleOf(shift.who);
  if (turning == null || shifting == null || turning == shifting) {
    return figures;
  }
  if (round._intoCentre(formation) == null) return figures;
  return [
    for (final figure in figures)
      identical(figure, round) ? _ShoulderRoundIntoCentre(round) : figure,
  ];
}
