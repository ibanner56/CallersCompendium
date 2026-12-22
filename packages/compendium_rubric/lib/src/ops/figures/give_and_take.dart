part of '../operation.dart';

/// A resolved `give_and_take` pairing: who stays and who crosses.
typedef _TakePair = ({DancerId taker, DancerId taken});

/// `give_and_take` — the taker draws the taken across to their side, and the
/// two end as a column couple there.
///
/// The one genuinely bespoke permutation in the taxonomy: neither a swap nor a
/// reflection, but a turn of the pair from **across** the set to **along** it.
/// Given a taker `T` at `(r, cT)` and the taken `K` at `(r, cK)`:
///
/// - `K` crosses into the taker's column, staying in the shared row → `(r, cT)`
/// - `T` keeps their column and slides to the now-free row → `(r̄, cT)`
///
/// The taker's column therefore holds the taken in the taker's original row and
/// the taker in the other one, which is exactly a vertical couple on the
/// taker's side.
///
/// The **across** precondition is load-bearing rather than defensive: the rule
/// reads `cT` and `cK` as distinct columns of a shared row, and a pair standing
/// any other way has no free row for the taker to slide into.
final class GiveAndTake extends Operation {
  const GiveAndTake({
    this.who = WhoSet.role1s,
    this.whom = WhoSet.partners,
    this.give = true,
  });

  /// **The taker** — the dancer who stays on their own side. Restricted
  /// upstream to `role1s` / `role2s`.
  final WhoSet who;

  /// **The taken** — the relationship that crosses to the taker's column.
  final WhoSet whom;

  /// `false` is the "take only" variant. Beat-shaping and styling; no
  /// end-position effect.
  final bool give;

  @override
  String get name => 'give_and_take';

  @override
  Iterable<WhoSet?> get dancerSets => [who, whom];

  /// Splits each `whom` pair into a taker and a taken.
  ///
  /// Exactly one member must satisfy `who`. Neither qualifying, or both,
  /// leaves the figure with no way to say which side the couple ends on.
  Result<List<_TakePair>, OpError> _assignRoles(Formation formation) {
    final assigned = <_TakePair>[];
    for (final pair in whoPairsInSet(formation, whom)) {
      final aIsTaker = whoIncludes(formation, pair.a, who);
      final bIsTaker = whoIncludes(formation, pair.b, who);
      if (aIsTaker == bIsTaker) {
        return Err(
          OpError(
            ErrorKind.unresolvableDancerSet,
            'give_and_take needs exactly one ${who.key} in each ${whom.key} '
            'pair, but ${pair.a} and ${pair.b} '
            '${aIsTaker ? 'both qualify' : 'neither qualifies'}',
          ),
        );
      }
      assigned.add(
        aIsTaker
            ? (taker: pair.a, taken: pair.b)
            : (taker: pair.b, taken: pair.a),
      );
    }
    return Ok(assigned);
  }

  /// Rejects any pairing that is not standing across the set.
  OpError? _requireAcross(Formation formation, List<_TakePair> pairs) {
    for (final pair in pairs) {
      final taker = formation.stateOf(pair.taker);
      final taken = formation.stateOf(pair.taken);
      if (taker.row == taken.row && taker.col != taken.col) continue;
      return OpError(
        ErrorKind.unresolvableDancerSet,
        'give_and_take needs the taker and taken across the set - a shared '
        'row, different columns - but ${pair.taker} is at ${taker.position} '
        'and ${pair.taken} is at ${taken.position}',
      );
    }
    return null;
  }

  @override
  OpError? checkPreconditions(Formation formation) => _pairs(formation).fold(
    (pairs) =>
        _requireAcross(formation, pairs) ?? _requireRoom(formation, pairs),
    (error) => error,
  );

  /// The pairs that dance: [_assignRoles], or, when those do not all stand
  /// across the set and a hands four holds other than two 1s and two 2s
  /// (so the numbers cannot say who is whose neighbour), each taker with
  /// the dancer standing across the set from them in their row
  /// ([_acrossPairs]).
  Result<List<_TakePair>, OpError> _pairs(Formation formation) {
    final assigned = _assignRoles(formation);
    if (assigned case Ok(
      :final value,
    ) when _requireAcross(formation, value) == null) {
      return assigned;
    }
    final across = numberlessNeighboursActive ? _acrossPairs(formation) : null;
    return across == null ? assigned : Ok(across);
  }

  /// Each taker paired with the one dancer across the set in their row,
  /// for every row of every hands four; `null` unless every row holds one
  /// taker and one other dancer and some hands four's numbers are
  /// unbalanced.
  List<_TakePair>? _acrossPairs(Formation formation) {
    final pairs = <_TakePair>[];
    var unbalanced = false;
    for (final band in handsFourBands(formation)) {
      var ones = 0;
      for (var row = band.topRow; row <= band.bottomRow; row++) {
        final here = formation.dancersInRow(row);
        if (here.length != 2) return null;
        ones += here
            .where((id) => formation.stateOf(id).number == CoupleNumber.one)
            .length;
        final takers = [
          for (final id in here)
            if (whoIncludes(formation, id, who)) id,
        ];
        if (takers.length != 1) return null;
        pairs.add((
          taker: takers.single,
          taken: here.firstWhere((id) => id != takers.single),
        ));
      }
      if (ones != 2) unbalanced = true;
    }
    return unbalanced ? pairs : null;
  }

  /// Rejects moves that would put two dancers in one cell.
  ///
  /// Each taker slides along their own column into the other row of the band,
  /// so the two pairs of a hands four can only both be danced when their
  /// takers stand on opposite sides of the set. Two takers on one side would
  /// land on each other's taken partner: the starting state is legal, but the
  /// state it leads to is not one a set can be in. *(User-ruled 2026-11-23:
  /// refused rather than left to throw a cell collision.)*
  OpError? _requireRoom(Formation formation, List<_TakePair> pairs) {
    final moves = _moves(formation, pairs);
    final landing = <Position, DancerId>{};
    for (final id in formation.dancers.keys) {
      final at = moves[id]?.position ?? formation.stateOf(id).position;
      final other = landing[at];
      if (other != null) {
        return OpError(
          ErrorKind.unresolvableDancerSet,
          'give_and_take would put $other and $id both at $at (the takers of '
          'one hands four have to stand on opposite sides of the set)',
        );
      }
      landing[at] = id;
    }
    return null;
  }

  /// Where each taker and taken ends up.
  Map<DancerId, DancerState> _moves(
    Formation formation,
    List<_TakePair> pairs,
  ) {
    final changes = <DancerId, DancerState>{};
    for (final pair in pairs) {
      final taker = formation.stateOf(pair.taker);
      final taken = formation.stateOf(pair.taken);
      final band = handsFourBandContaining(formation, taker.row);
      if (band == null) continue;
      final freeRow = taker.row == band.topRow ? band.bottomRow : band.topRow;

      changes[pair.taken] = taken.movedTo(Position(taker.row, taker.col));
      changes[pair.taker] = taker.movedTo(Position(freeRow, taker.col));
    }
    return changes;
  }

  @override
  Result<Formation, OpError> perform(Formation formation) => _pairs(
    formation,
  ).map((pairs) => formation.withUpdates(_moves(formation, pairs)));

  @override
  bool operator ==(Object other) =>
      other is GiveAndTake &&
      other.who == who &&
      other.whom == whom &&
      other.give == give;

  @override
  int get hashCode => Object.hash(name, who, whom, give);

  @override
  String toString() => 'give_and_take(${who.key}, ${whom.key}, give: $give)';
}
