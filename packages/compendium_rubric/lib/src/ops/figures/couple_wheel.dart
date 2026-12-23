part of '../operation.dart';

/// The **rigid couple-wheel** family: `california_twirl`, `star_through`,
/// `turn_as_couples` and `courtesy_turn`.
///
/// `docs/taxonomy.md` names these as one family and specifies, for all but
/// two of them, an identical mechanism — swap the two dancers of every
/// participating couple, and reverse every participant's facing. Apart from
/// the two exceptions below they differ only in styling and in which
/// descriptive parameters they carry, so they share an implementation here
/// rather than copies that could drift apart.
///
/// [StarThrough] is one exception, and only in its finish: it takes the
/// same swap but ends the couple facing into the centre of the hands four
/// rather than reversed. It sits here anyway, because sharing the swap and the
/// couples-must-be-together refusal is what keeps that single difference
/// legible. [CourtesyTurn] is the other: it ends the couple facing in with the
/// turner on the left (on the right when clockwise), so it swaps only a couple
/// that started the other way round (user-ruled 2026-12-05), and keeps the
/// wheel as its fallback.
///
/// The wheel is **rigid**, which is why no normalization follows it: the
/// couple's mutual left/right relationship is carried through the turn, so a
/// couple that arrives inverted ends inverted. Lark-left/robin-right is the
/// common result, not an imposed rule, except after a courtesy turn, which
/// does impose it.

/// The shared mechanism: swap each couple, reverse each facing.
Formation _wheelCouples(Formation formation, List<DancerPair> couples) =>
    swapPairs(
      formation,
      couples,
      facing: (before, after, other) => before.facing.reversed,
    );

/// The refusal shared by the family when a named couple is not standing
/// together, and so has no two-handed hold to wheel on.
OpError? _requireCouplesTogether(
  Formation formation,
  List<DancerPair> couples,
  String moveName,
) {
  final apart = firstNonAdjacentPair(formation, couples);
  if (apart == null) return null;
  return OpError(
    ErrorKind.unresolvableDancerSet,
    '$moveName needs each couple standing together, but ${apart.a} and '
    '${apart.b} are diagonal',
  );
}

/// `california_twirl` — each `who` pair turns as a couple to face the other
/// way, swapping sides as they go.
final class CaliforniaTwirl extends Operation {
  const CaliforniaTwirl({this.who = WhoSet.partners});

  /// The pair that twirls — row-mates in Duple Improper, column-mates in
  /// Becket. Defined as "swap the pair" so it generalizes across formations.
  final WhoSet who;

  @override
  String get name => 'california_twirl';

  @override
  Iterable<WhoSet?> get dancerSets => [who];

  @override
  OpError? checkPreconditions(Formation formation) =>
      _requireCouplesTogether(formation, whoPairsInSet(formation, who), name);

  @override
  Result<Formation, OpError> perform(Formation formation) {
    final couples = whoPairsInSet(formation, who);
    // A twirl reverses facing. Where the couple's facing is unknown, as after
    // a ring figure, a couple across the set ends facing away from the ring
    // it started in and a couple on the sides faces back in *(user-ruled
    // 2026-12-06; reading every unknown facing this way, and the centre
    // column facing west, are the agent's calls)*.
    final acrossTheSet = <DancerId, bool>{};
    for (final couple in couples) {
      if (formation.stateOf(couple.a).facing != Facing.flexible ||
          formation.stateOf(couple.b).facing != Facing.flexible) {
        continue;
      }
      final together =
          formation.stateOf(couple.a).row == formation.stateOf(couple.b).row;
      acrossTheSet[couple.a] = together;
      acrossTheSet[couple.b] = together;
    }
    return Ok(
      mapBandFacing(_wheelCouples(formation, couples), (id, state, band) {
        final across = acrossTheSet[id];
        if (across == null) return null;
        if (across) {
          return state.row == band.topRow ? Facing.up : Facing.down;
        }
        return state.col < kColumnCount ~/ 2
            ? Facing.acrossEast
            : Facing.acrossWest;
      }),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is CaliforniaTwirl && other.who == who;

  @override
  int get hashCode => Object.hash(name, who);

  @override
  String toString() => 'california_twirl(${who.key})';
}

/// `star_through` — the couple wheel of [CaliforniaTwirl], finishing faced
/// **into the centre of the hands four** instead of simply reversed.
///
/// Positions are the family's: the two dancers of each `who` couple trade
/// cells, one turning under the other's raised hand. Only the finish differs,
/// and it is the whole point of the figure — a california twirl turns the
/// couple to face back the way they came, while a star through delivers them
/// facing in, ready for whatever the middle of the hands four calls next.
///
/// "Into the centre" resolves against the couple's **own** axis, because the
/// centre they face is the one they are not already standing on:
///
/// * A couple standing **across the set** (row-mates, the Duple Improper case)
///   finish facing the band's other rank — down from the top row, up from the
///   bottom. That is precisely the facing dancers take when they take hands
///   four, which is how the figure is described.
/// * A couple standing **along the set** (column-mates, the Becket case)
///   finish facing across, toward the centre column.
///
/// Both members of a couple therefore finish facing the **same** way, as a
/// couple should. The rule is silent about a couple standing in the centre
/// column itself, which has no centre to face; no formation this compiler
/// builds puts a couple there.
final class StarThrough extends Operation {
  const StarThrough({this.who = WhoSet.partners});

  /// The pair that stars through — row-mates in Duple Improper, column-mates
  /// in Becket, exactly as [CaliforniaTwirl.who].
  final WhoSet who;

  @override
  String get name => 'star_through';

  @override
  Iterable<WhoSet?> get dancerSets => [who];

  @override
  OpError? checkPreconditions(Formation formation) =>
      _requireCouplesTogether(formation, whoPairsInSet(formation, who), name);

  @override
  Result<Formation, OpError> perform(Formation formation) {
    final couples = whoPairsInSet(formation, who);
    // Whether each participant's couple stands across the set. Read before the
    // swap because it survives it: trading cells with the dancer beside you
    // keeps you both on the axis you shared.
    final acrossTheSet = <DancerId, bool>{};
    for (final couple in couples) {
      final together =
          formation.stateOf(couple.a).row == formation.stateOf(couple.b).row;
      acrossTheSet[couple.a] = together;
      acrossTheSet[couple.b] = together;
    }
    return Ok(
      mapBandFacing(swapPairs(formation, couples), (id, state, band) {
        final across = acrossTheSet[id];
        // Silent about everyone the figure did not name, per mapBandFacing.
        if (across == null) return null;
        if (across) {
          return state.row == band.topRow ? Facing.down : Facing.up;
        }
        return state.col < kColumnCount ~/ 2
            ? Facing.acrossEast
            : Facing.acrossWest;
      }),
    );
  }

  @override
  bool operator ==(Object other) => other is StarThrough && other.who == who;

  @override
  int get hashCode => Object.hash(name, who);

  @override
  String toString() => 'star_through(${who.key})';
}

/// `turn_as_couples` — each `who` couple turns 180° as a unit.
///
/// The plain couple wheel: mechanically [CaliforniaTwirl] without the twirl
/// under joined hands.
final class TurnAsCouples extends Operation {
  const TurnAsCouples({this.who = WhoSet.partners});

  /// The couple(s) that turn.
  final WhoSet who;

  @override
  String get name => 'turn_as_couples';

  @override
  Iterable<WhoSet?> get dancerSets => [who];

  @override
  OpError? checkPreconditions(Formation formation) =>
      _requireCouplesTogether(formation, whoPairsInSet(formation, who), name);

  @override
  Result<Formation, OpError> perform(Formation formation) =>
      Ok(_wheelCouples(formation, whoPairsInSet(formation, who)));

  @override
  bool operator ==(Object other) => other is TurnAsCouples && other.who == who;

  @override
  int get hashCode => Object.hash(name, who);

  @override
  String toString() => 'turn_as_couples(${who.key})';
}

/// `courtesy_turn` — a couple wheels as a unit, one backing up as the pivot
/// while the other walks forward around them, and ends facing in with the
/// turner on the left (see [perform]).
///
/// The sub-component that `chain` and `right_left_through` each end with, here
/// as the standalone figure. It must **not** be paired with either of those:
/// they carry their courtesy turn internally, and emitting both would apply the
/// wheel twice.
final class CourtesyTurn extends Operation {
  const CourtesyTurn({
    this.who = WhoSet.partners,
    this.whom,
    this.direction = SpinDirection.counterclockwise,
    this.endFacing,
  });

  /// The pairing the turn is danced with — this selects the wheeling couples.
  final WhoSet who;

  /// The dancer being turned, when a source names both a turner and a turnee.
  /// `null` is the upstream `unspecified` sentinel; no source populates it.
  final WhoSet? whom;

  /// The wheel's sense. The ordinary courtesy turn is counterclockwise
  /// (taxonomy v37) and ends with the turner on the left; the mirrored one is
  /// clockwise and ends with the turner on the right, as the larks' chain
  /// does (`chain`, Summer Time Reel). Its turner is the role2 unless [whom]
  /// says otherwise, so either way the lark ends on the left by default
  /// *(agent's call, 2026-12-05)*.
  final SpinDirection direction;

  /// ⚠️ A **dancer relationship**, not a cardinal facing — despite the name it
  /// shares with `swing.endFacing` and `gate.endFacing`. It answers *whom* you
  /// end up facing, which needs cross-hands-four dancer resolution, so it is
  /// carried for fidelity and not resolved.
  final WhoSet? endFacing;

  @override
  String get name => 'courtesy_turn';

  @override
  Iterable<WhoSet?> get dancerSets => [who, whom, endFacing];

  @override
  bool get progressionEligible => true;

  @override
  OpError? checkPreconditions(Formation formation) =>
      _requireCouplesTogether(formation, whoPairsInSet(formation, who), name);

  /// Each couple ends **facing in**, the turner on the left and the dancer
  /// turned on their right (mirrored for a clockwise turn, see [direction]),
  /// wherever that leaves them: a courtesy turn is not
  /// always a swap *(Hudson's note on The Quilting Frolic, 2026-12-05: "the
  /// lark is courtesy turning the robin, which means the lark should end on
  /// the left, facing in")*. "In" is read as [StarThrough] reads it: a couple
  /// on one side of the set faces across toward the centre, and a couple side
  /// by side in a row of a hands four faces the band's other row. The turner
  /// is the role1 of a counterclockwise turn and the role2 of a clockwise
  /// one, unless [whom] names the ones turned *(agent's call)*. A couple of
  /// one role ends facing in too, its two dancers trading places only when
  /// they began facing out *(agent's call)*. A couple with no "in" to face
  /// (in the centre column) wheels as the rest of the family does.
  @override
  Result<Formation, OpError> perform(Formation formation) {
    final clockwise = direction == SpinDirection.clockwise;
    final turnedRole = switch (whom) {
      WhoSet.role1s => Role.lark,
      WhoSet.role2s => Role.robin,
      _ => clockwise ? Role.lark : Role.robin,
    };
    final wheeled = <DancerPair>[];
    final changes = <DancerId, DancerState>{};
    for (final pair in whoPairsInSet(formation, who)) {
      final a = formation.stateOf(pair.a);
      final b = formation.stateOf(pair.b);
      Facing? inward;
      if (a.col == b.col) {
        if (a.col != kColumnCount ~/ 2) {
          inward = a.col < kColumnCount ~/ 2
              ? Facing.acrossEast
              : Facing.acrossWest;
        }
      } else if (a.row == b.row) {
        // Defensive: the pairs come from a hands four's rows, so one holds
        // this row.
        final band = handsFourBandContaining(formation, a.row);
        if (band != null) {
          inward = a.row == band.topRow ? Facing.down : Facing.up;
        }
      }
      if (inward == null) {
        wheeled.add(pair);
        continue;
      }
      if (pair.a.role == pair.b.role) {
        final trade =
            a.facing == inward.reversed && b.facing == inward.reversed;
        changes[pair.a] = a.copyWith(
          position: trade ? b.position : a.position,
          facing: inward,
        );
        changes[pair.b] = b.copyWith(
          position: trade ? a.position : b.position,
          facing: inward,
        );
        continue;
      }
      final turner = pair.a.role == turnedRole ? pair.b : pair.a;
      final turned = turner == pair.a ? pair.b : pair.a;
      // The turner stands on the left of a counterclockwise turn and on the
      // right of a clockwise one.
      final onLeft = clockwise ? turned : turner;
      final onRight = clockwise ? turner : turned;
      // The cell further toward the left once facing in.
      final left = switch (inward.turnedLeft) {
        Facing.up => a.row <= b.row ? a.position : b.position,
        Facing.down => a.row >= b.row ? a.position : b.position,
        Facing.acrossEast => a.col >= b.col ? a.position : b.position,
        Facing.acrossWest => a.col <= b.col ? a.position : b.position,
        _ => a.position,
      };
      final right = left == a.position ? b.position : a.position;
      changes[onLeft] = formation
          .stateOf(onLeft)
          .copyWith(position: left, facing: inward);
      changes[onRight] = formation
          .stateOf(onRight)
          .copyWith(position: right, facing: inward);
    }
    return Ok(_wheelCouples(formation.withUpdates(changes), wheeled));
  }

  @override
  bool operator ==(Object other) =>
      other is CourtesyTurn &&
      other.who == who &&
      other.whom == whom &&
      other.direction == direction &&
      other.endFacing == endFacing;

  @override
  int get hashCode => Object.hash(name, who, whom, direction, endFacing);

  @override
  String toString() => 'courtesy_turn(${who.key}, ${direction.key})';
}
