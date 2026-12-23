part of '../operation.dart';

/// The direction a `chain` travels.
///
/// Canonical spelling is **camelCase**, matching the upstream direction
/// vocabulary that real dance records are written against. The snake_case
/// spelling used in `docs/taxonomy.md` prose is accepted as an alias at the
/// JSON parse boundary only, so the pure core sees one vocabulary — the same
/// arrangement [WhoSet] uses.
enum ChainDirection {
  across('across'),
  along('along'),
  rightDiagonal('rightDiagonal', aliases: {'right_diagonal'}),
  leftDiagonal('leftDiagonal', aliases: {'left_diagonal'});

  const ChainDirection(this.key, {this.aliases = const {}});

  /// The value as it appears in the external JSON.
  final String key;

  /// Alternate spellings accepted on input and normalized to [key].
  final Set<String> aliases;

  /// Whether this direction reaches into an adjacent grouping.
  bool get isDiagonal =>
      this == ChainDirection.rightDiagonal ||
      this == ChainDirection.leftDiagonal;

  static ChainDirection? fromKey(String key) {
    for (final value in ChainDirection.values) {
      if (value.key == key || value.aliases.contains(key)) return value;
    }
    return null;
  }
}

/// `chain` — a pull-by to a courtesy turn, trading places with another dancer
/// of the same role (`docs/taxonomy.md`).
///
/// The chain is defined over **groupings**, not hands four: a waiting-out
/// couple at an end of the set participates as its own single-couple grouping.
///
/// A diagonal pairs dancers by **where they stand** *(user-ruled
/// 2026-11-23)*: the chaining dancer on the west line (`c0`) of each grouping
/// swaps cells with the chaining dancer on the east line (`c4`) of the
/// grouping above for `left_diagonal`, below for `right_diagonal`. `across`
/// pairs the #2 with the #1 of the same grouping, by couple number, as it
/// always has. The diagonal pair are the dancers who stand on that diagonal:
/// facing across from the west line, your left is up the set and your right
/// down it. Pairing by couple number instead read the right pair only while
/// the #2s stood on the west line; after an across chain had traded the
/// chaining dancers' sides it chained them on the other diagonal.
///
/// A couple waiting out at an end takes part from whichever line its
/// chaining dancer stands on *(user-ruled 2026-11-23)*. The dancer who
/// chains to it is the one waiting out afterwards *(user-ruled
/// 2026-12-22)*. That is built as the waiting-out mark staying with the
/// place on a diagonal, so the dancer chaining in from the waiting couple
/// stops waiting out, and with nobody's number moving in the chain *(the
/// agent's reading of the ruling, which `docs/taxonomy.md` quotes in the
/// `chain` entry)*.
///
/// Iterating the starting dancers alone is what guarantees the taxonomy's
/// *vital* invariant that **no dancer is swapped twice**. Where no couple
/// stands on the diagonal — the top grouping reaching further up, the bottom
/// reaching further down — or the couple there has no chaining dancer, the
/// dancer simply stays put.
///
/// The closing courtesy turn places each chained dancer beside whoever turns
/// them on the side of [hand], the pull-by hand: on the right after a
/// right-hand chain, on the left after a left-hand one, whichever role pulls
/// by (see [_courtesyTurned]). In a diagonal chain the turner stays where
/// they stand, and an end dancer nobody traded with whose cell is taken
/// crosses to the cell left free (see [_courtesyTurnedInPlace]).
///
/// `along` is deferred: no ruling records how a chain along the set is
/// danced. It is not only four-facing-four choreography (`docs/taxonomy.md`,
/// the `chain` entry, has the count).
final class Chain extends Operation {
  const Chain({
    required this.who,
    this.hand = Hand.right,
    this.dir = ChainDirection.across,
  });

  /// The role that chains across. Only the role sets are meaningful here.
  final WhoSet who;

  /// The pull-by hand, which sets the side the courtesy turn ends on.
  final Hand hand;

  /// The direction of the chain.
  final ChainDirection dir;

  @override
  String get name => 'chain';

  @override
  Iterable<WhoSet?> get dancerSets => [who];

  /// A diagonal needs one extra hands four so the ends have somewhere to reach
  /// (§3.1, D7).
  @override
  int get hands4Contribution => dir.isDiagonal ? 1 : 0;

  @override
  bool get progressionEligible => true;

  @override
  OpError? checkPreconditions(Formation formation) {
    if (dir == ChainDirection.along) {
      return const OpError(
        ErrorKind.unsupportedParam,
        'chain dir:along is deferred',
      );
    }
    if (who != WhoSet.role1s && who != WhoSet.role2s) {
      return OpError(
        ErrorKind.unsupportedParam,
        'chain requires a role set (role1s / role2s); got ${who.key}',
      );
    }
    return _allSides(formation).errorOrNull;
  }

  /// The chaining dancers of [grouping] that start and receive a trade, or
  /// why the grouping cannot be read.
  ///
  /// A diagonal reads them by line: the west-line dancer starts, the east-line
  /// one receives. Two chaining dancers on one line, or one off the side
  /// lines, leave no diagonal to read; that is refused rather than guessed.
  /// A waiting couple's lone chaining dancer on a side line is the exception:
  /// it is read as both, so it takes part from either line.
  /// `across` keeps reading them by couple number (the #2 starts, the #1
  /// receives): the ruling was about diagonals, and number pairing is what
  /// lets a chain across between two dancers on one line, as in a proper
  /// set's ladies chain after the ones cast, keep the trade it always made.
  /// Only when the numbers name no pair does `across` read them by line.
  Result<({DancerId? west, DancerId? east}), OpError> _sides(
    Formation formation,
    Grouping grouping,
  ) {
    if (!dir.isDiagonal) {
      final two = _byNumber(formation, grouping, CoupleNumber.two);
      final one = _byNumber(formation, grouping, CoupleNumber.one);
      if (two != null && one != null) return Ok((west: two, east: one));
      // The numbers name no pair, as when an earlier diagonal chain left both
      // chaining dancers of a hands four with one number. Two of them facing
      // each other across the set are still the pair: read them by line
      // rather than leave the hands four silently unchained. *(Agent's call,
      // following the 2026-11-23 ruling; a pair the numbers do name is never
      // overridden.)*
      final chainers = [
        for (final id in dancersInGrouping(formation, grouping))
          if (id.role == _chainingRole) id,
      ];
      if (chainers.length == 2) {
        final cols = {
          for (final id in chainers) formation.stateOf(id).position.col,
        };
        if (cols.containsAll(const [0, kColumnCount - 1])) {
          return Ok((
            west: chainers.firstWhere(
              (id) => formation.stateOf(id).position.col == 0,
            ),
            east: chainers.firstWhere(
              (id) => formation.stateOf(id).position.col == kColumnCount - 1,
            ),
          ));
        }
      }
      return Ok((west: two, east: one));
    }
    if (grouping.isWaiting) {
      // A couple waiting out at an end still takes part from whichever line
      // its chaining dancer stands on: it is the only couple on that
      // diagonal. *(User-ruled 2026-11-23, on Ragtime Annie.)* It has one
      // neighbouring grouping, so it starts or receives at most one trade.
      // Anything but one chaining dancer on a side line falls through to the
      // line read below, which refuses what it cannot pair. *(Agent's call.)*
      final chainers = [
        for (final id in dancersInGrouping(formation, grouping))
          if (id.role == _chainingRole) id,
      ];
      if (chainers.length == 1) {
        final col = formation.stateOf(chainers.single).position.col;
        if (col == 0 || col == kColumnCount - 1) {
          return Ok((west: chainers.single, east: chainers.single));
        }
      }
    }
    DancerId? west;
    DancerId? east;
    for (final id in dancersInGrouping(formation, grouping)) {
      if (id.role != _chainingRole) continue;
      final col = formation.stateOf(id).position.col;
      if (col == 0 && west == null) {
        west = id;
      } else if (col == kColumnCount - 1 && east == null) {
        east = id;
      } else {
        return Err(
          OpError(
            ErrorKind.unresolvableDancerSet,
            'chain needs one ${who.key} dancer on each side line of a hands '
            'four, but $id at column $col leaves no pair across the set to '
            'chain',
          ),
        );
      }
    }
    return Ok((west: west, east: east));
  }

  /// The chaining dancer of [grouping] whose couple number is [number].
  DancerId? _byNumber(
    Formation formation,
    Grouping grouping,
    CoupleNumber number,
  ) {
    for (final id in dancersInGrouping(formation, grouping)) {
      if (id.role != _chainingRole) continue;
      if (formation.stateOf(id).number == number) return id;
    }
    return null;
  }

  /// Every grouping's starting and receiving chaining dancers, top to bottom.
  Result<List<({DancerId? west, DancerId? east})>, OpError> _allSides(
    Formation formation,
  ) {
    final sides = <({DancerId? west, DancerId? east})>[];
    for (final grouping in groupingsDownTheSet(formation)) {
      switch (_sides(formation, grouping)) {
        case Ok(:final value):
          sides.add(value);
        case Err(:final error):
          return Err(error);
      }
    }
    return Ok(sides);
  }

  Role get _chainingRole => who == WhoSet.role1s ? Role.lark : Role.robin;

  /// The grouping index a starting dancer in grouping [index] trades with.
  int _targetIndex(int index) => switch (dir) {
    ChainDirection.across => index,
    ChainDirection.leftDiagonal => index - 1,
    ChainDirection.rightDiagonal => index + 1,
    ChainDirection.along => index,
  };

  @override
  Result<Formation, OpError> perform(Formation formation) {
    final List<({DancerId? west, DancerId? east})> sides;
    switch (_allSides(formation)) {
      case Ok(:final value):
        sides = value;
      case Err(:final error):
        return Err(error);
    }
    final changes = <DancerId, DancerState>{};
    final swapped = <DancerId>{};

    // Iterate the starting dancers only. This is the taxonomy's stated
    // invariant, and it is load-bearing: scanning both would swap every pair
    // twice and return the set to where it started.
    for (var i = 0; i < sides.length; i++) {
      final initiator = sides[i].west;
      if (initiator == null || swapped.contains(initiator)) continue;

      final target = _targetIndex(i);
      if (target < 0 || target >= sides.length) continue;

      final receiver = sides[target].east;
      if (receiver == null || swapped.contains(receiver)) continue;

      final from = formation.stateOf(initiator);
      final to = formation.stateOf(receiver);
      // The dancer who chains to a couple waiting out is the one waiting out
      // afterwards (user-ruled 2026-12-22; `docs/taxonomy.md`, the `chain`
      // entry). The rest is the agent's reading of that ruling: on a
      // diagonal the mark stays with the place, so the dancer she trades
      // with is back in the set, and numbers do not move with it. Across,
      // nobody trades with a waiting couple, and a mark goes with its
      // dancer as before (agent's call).
      changes[initiator] = from.copyWith(
        position: to.position,
        facing: _facingIn(to.position.col),
        waitingOut: dir.isDiagonal ? to.waitingOut : from.waitingOut,
      );
      changes[receiver] = to.copyWith(
        position: from.position,
        facing: _facingIn(from.position.col),
        waitingOut: dir.isDiagonal ? from.waitingOut : to.waitingOut,
      );
      swapped
        ..add(initiator)
        ..add(receiver);
    }
    final traded = formation.withUpdates(changes);
    if (!dir.isDiagonal) {
      return Ok(_courtesyTurned(formation, traded, swapped));
    }
    final inPlace = _courtesyTurnedInPlace(formation, traded, swapped);
    return Ok(
      _rememberShadows(
        formation,
        inPlace?.formation ?? _courtesyTurned(formation, traded, swapped),
        swapped,
        turnedBy: inPlace?.turnedBy,
      ),
    );
  }

  /// [after] with each chained dancer placed beside whoever courtesy turns
  /// them, on the side of the hand they pulled by *(Hudson's note on Summer
  /// Time Reel, 2026-11-25)*: in a right-hand chain the pair who pulled by
  /// right end on the right of whoever turns them, in a left-hand chain on
  /// the left, both facing into the set. Larks may be the ones pulling by.
  ///
  /// The turner is the one dancer of the other role standing in the chained
  /// dancer's new column within its hands four. Where there is not exactly
  /// one (a couple waiting out in an end row, a line of four), the trade
  /// stands as it is *(agent's call)*.
  Formation _courtesyTurned(
    Formation before,
    Formation after,
    Set<DancerId> swapped,
  ) {
    final bands = handsFourBands(before);
    final changes = <DancerId, DancerState>{};
    for (final id in swapped) {
      final at = after.stateOf(id).position;
      final band = bands
          .where((b) => at.row == b.topRow || at.row == b.bottomRow)
          .firstOrNull;
      if (band == null) continue;
      final turners = [
        for (final row in [band.topRow, band.bottomRow])
          if (after.dancerAt(Position(row, at.col)) case final other?
              when other != id && other.role != id.role)
            other,
      ];
      if (turners.length != 1) continue;
      final turner = turners.single;
      final facing = _facingIn(at.col);
      // Facing east from the west line, your right is down the set; facing
      // west from the east line, up it.
      final rightIsDown = at.col == 0;
      final onRight = hand == Hand.right;
      final chainerDown = rightIsDown == onRight;
      final chainerRow = chainerDown ? band.bottomRow : band.topRow;
      final turnerRow = chainerDown ? band.topRow : band.bottomRow;
      changes[id] = after
          .stateOf(id)
          .copyWith(position: Position(chainerRow, at.col), facing: facing);
      changes[turner] = after
          .stateOf(turner)
          .copyWith(position: Position(turnerRow, at.col), facing: facing);
    }
    return changes.isEmpty ? after : after.withUpdates(changes);
  }

  /// [after] with each chained dancer of a diagonal chain courtesy turned by
  /// a turner who **stays where they stand**, or `null` when the set does not
  /// read that way *(Hudson's positioning-sheet grids for Temporal Insanity,
  /// Caller's Box #1101, 2026-12-09)*.
  ///
  /// The turner is found as in [_courtesyTurned], but instead of both being
  /// placed in the rows of the hands four the chain was danced in, the turner
  /// keeps their cell and the chained dancer ends in the cell beside them on
  /// the side of [hand]. Where a Becket set's chaining dancers stand on a
  /// diagonal of their own hands four, that is a row outside it. The chain
  /// itself sends no couple out; when it is the progression, the
  /// change-over that follows finds the whole couples it left at the ends
  /// and sends them out, and the hands fours it leaves are one row on.
  ///
  /// A chaining dancer with nobody on her diagonal whose cell a chained
  /// dancer lands in crosses to the one cell left free on the other line,
  /// which leaves a whole couple in the end row (Hudson's grid: the end
  /// robins cross over and their couples wait out). Every other dancer stays
  /// put, as the taxonomy says.
  ///
  /// Returns the set with, for each chained dancer, the turner she ends
  /// beside, which [_rememberShadows] reads her shadow from. `null` (so
  /// [_courtesyTurned] applies) when any chained dancer has no single turner,
  /// two share one, the cell beside a turner is off the set, two dancers
  /// would end in one cell, anyone but an unpaired chaining dancer would be
  /// pushed out of their cell, or there is not exactly one free cell for one
  /// who is. *(Agent's calls: the rule is applied to every diagonal chain,
  /// not only a flagged one; see `docs/status.md` for what it changed in the
  /// corpus.)*
  ({Formation formation, Map<DancerId, DancerId> turnedBy})?
  _courtesyTurnedInPlace(
    Formation before,
    Formation after,
    Set<DancerId> swapped,
  ) {
    final bands = handsFourBands(before);
    final changes = <DancerId, DancerState>{};
    final turnedBy = <DancerId, DancerId>{};
    for (final id in swapped) {
      final at = after.stateOf(id).position;
      final band = bands
          .where((b) => at.row == b.topRow || at.row == b.bottomRow)
          .firstOrNull;
      if (band == null) return null;
      final found = [
        for (final row in [band.topRow, band.bottomRow])
          if (after.dancerAt(Position(row, at.col)) case final other?
              when other != id && other.role != id.role)
            other,
      ];
      if (found.length != 1) return null;
      final turner = found.single;
      if (turnedBy.containsValue(turner)) return null;
      turnedBy[id] = turner;
      final turnerAt = after.stateOf(turner).position;
      final rightIsDown = at.col == 0;
      final chainerDown = rightIsDown == (hand == Hand.right);
      final row = turnerAt.row + (chainerDown ? 1 : -1);
      if (row < 0 || row >= after.rowCount) return null;
      changes[id] = after
          .stateOf(id)
          .copyWith(position: Position(row, at.col), facing: _facingIn(at.col));
      changes[turner] = after
          .stateOf(turner)
          .copyWith(facing: _facingIn(at.col));
    }
    final landed = {
      for (final MapEntry(:key, :value) in changes.entries)
        if (swapped.contains(key)) value.position: key,
    };
    if (landed.length != swapped.length) return null;
    // A chaining dancer nobody traded with, left in a cell a chained dancer
    // landed in, crosses to the one cell left free on the other line.
    final displaced = [
      for (final id in after.dancers.keys)
        if (!changes.containsKey(id) &&
            landed.containsKey(after.stateOf(id).position))
          id,
    ];
    for (final id in displaced) {
      if (id.role != _chainingRole) return null;
      final col = after.stateOf(id).position.col == 0 ? kColumnCount - 1 : 0;
      final free = [
        for (var row = 0; row < after.rowCount; row++)
          if (!landed.containsKey(Position(row, col)) &&
              !changes.values.any((s) => s.position == Position(row, col)) &&
              (after.dancerAt(Position(row, col)) == null ||
                  changes.containsKey(after.dancerAt(Position(row, col)))))
            row,
      ];
      if (free.length != 1) return null;
      changes[id] = after
          .stateOf(id)
          .copyWith(
            position: Position(free.single, col),
            facing: _facingIn(col),
          );
    }
    // Checked on the cells themselves before building the set, which throws
    // on a collision: a chained dancer can land on another one's turner.
    final cells = {
      for (final id in after.dancers.keys)
        (changes[id] ?? after.stateOf(id)).position,
    };
    if (cells.length != after.dancers.length) return null;
    return (formation: after.withUpdates(changes), turnedBy: turnedBy);
  }

  /// [after] with the shadows a diagonal chain makes remembered.
  ///
  /// A chaining dancer who stood beside a neighbour before the chain is
  /// chaining to a shadow *(user-ruled 2026-11-24)*: whoever she ends beside
  /// is her shadow from then on, so a later figure naming shadows finds them
  /// by who they are ([DancerState.shadow]). One who stood beside her partner
  /// chains to a neighbour and makes no shadow. A dancer who already has a
  /// shadow keeps the one they first danced with.
  ///
  /// "Beside" before the chain is read in the hands fours it was danced in.
  /// After it, a dancer in [turnedBy] is beside the turner she ends next to,
  /// which on a diagonal can be across a hands-four boundary
  /// ([_courtesyTurnedInPlace]); anyone else is read in the same hands fours
  /// as before, the ones the chain was danced in. A dancer who lands in a
  /// waiting couple's row, or beside someone of her own role or her own
  /// partner, remembers nobody *(agent's calls)*.
  static Formation _rememberShadows(
    Formation before,
    Formation after,
    Set<DancerId> swapped, {
    Map<DancerId, DancerId>? turnedBy,
  }) {
    final bands = handsFourBands(before);
    final changes = <DancerId, DancerState>{};
    for (final id in swapped) {
      final besideBefore = _beside(before, bands, id);
      if (besideBefore == null ||
          besideBefore.role == id.role ||
          besideBefore.coupleIndex == id.coupleIndex) {
        continue;
      }
      final shadow = turnedBy?[id] ?? _beside(after, bands, id);
      if (shadow == null ||
          shadow.role == id.role ||
          shadow.coupleIndex == id.coupleIndex) {
        continue;
      }
      for (final (who, other) in [(id, shadow), (shadow, id)]) {
        final state = changes[who] ?? after.stateOf(who);
        if (state.shadow == null) changes[who] = state.copyWith(shadow: other);
      }
    }
    return changes.isEmpty ? after : after.withUpdates(changes);
  }

  /// The dancer standing beside [id] in [formation] on their side line: the
  /// same column, the other row of whichever of [bands] holds their row.
  /// `null` when their row is in none of them (a waiting couple's row).
  static DancerId? _beside(
    Formation formation,
    List<({int topRow, int bottomRow})> bands,
    DancerId id,
  ) {
    final at = formation.stateOf(id).position;
    for (final band in bands) {
      if (at.row != band.topRow && at.row != band.bottomRow) continue;
      final other = at.row == band.topRow ? band.bottomRow : band.topRow;
      return formation.dancerAt(Position(other, at.col));
    }
    return null;
  }

  /// Dancers finish facing **across, into the set**.
  Facing _facingIn(int col) => col == 0 ? Facing.acrossEast : Facing.acrossWest;

  @override
  bool operator ==(Object other) =>
      other is Chain &&
      other.who == who &&
      other.hand == hand &&
      other.dir == dir;

  @override
  int get hashCode => Object.hash(name, who, hand, dir);

  @override
  String toString() => 'chain(${who.key}, ${hand.key}, ${dir.key})';
}
