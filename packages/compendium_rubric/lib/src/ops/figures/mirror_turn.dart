part of '../operation.dart';

/// A **mirror** turn: the two pairs of a hands four dance [turn] opposite
/// ways, with one couple going through the middle of the other ("neighbor
/// mirror allemande 1½, ones split twos"; taxonomy v41).
///
/// Danced as two plain turns, one to the right and one to the left, each pair
/// taking the result of the side it turns by ([_sides]). A whole or half turn
/// leaves everyone in the same places whichever side that is, so only the
/// facing depends on it. A quarter or three quarters lands each pair by its
/// own side, which brings one couple into the middle of a line across the
/// set, the [center] couple on a quarter and the other on three quarters,
/// facing the opposite way from the couple outside them
/// (`docs/fundamentals.md` §8.5.20).
///
/// A whole or half turn never stays in, or is retried as, a wave: every wave
/// this package builds joins both pairs by the same hand, so neither the
/// allemande's short-wave turn (§8.5.15) nor its retry (§8.5.8) fits one
/// danced by opposite hands. Nor do the retries that read a plain turn as the
/// nearest whole one look at a mirror. *(Agent's call.)*
final class MirrorTurn extends Operation {
  const MirrorTurn(this.turn, {this.center})
    : assert(
        turn is Allemande ||
            turn is DoSiDo ||
            turn is ShoulderRound ||
            turn is MadRobin,
        'only the figures that turn a pair have a mirror turn',
      );

  /// The figure both pairs dance. Its own hand, shoulder or direction is not
  /// read: each pair's comes from [center]. Nor are
  /// [Allemande.amongNeighbours] and [Allemande.acrossIntoCentre]: a mirror
  /// turns the pairs of one hands four along the side lines.
  final Operation turn;

  /// The couple that goes through the middle first, or `null` when the source
  /// names none. A source states it to say which way each pair turns, so
  /// without it that is unknown.
  final WhoSet? center;

  @override
  String get name => turn.name;

  @override
  Iterable<WhoSet?> get dancerSets => turn.dancerSets;

  @override
  bool get progressionEligible => turn.progressionEligible;

  double get _amount => switch (turn) {
    Allemande(:final turn) => turn,
    DoSiDo(:final circling) => circling,
    ShoulderRound(:final turn) => turn,
    MadRobin(:final turn) => turn,
    _ => throw StateError('$turn has no mirror'),
  };

  /// [turn] danced by [side] by everyone. The one place its fields are copied.
  Operation _by(Hand side) => switch (turn) {
    Allemande(:final who, :final turn) => Allemande(
      who: who,
      hand: side,
      turn: turn,
    ),
    DoSiDo(:final who, :final circling) => DoSiDo(
      who: who,
      circling: circling,
      shoulder: side,
    ),
    ShoulderRound(:final who, :final turn) => ShoulderRound(
      who: who,
      shoulder: side,
      turn: turn,
    ),
    MadRobin(:final who, :final whom, :final turn) => MadRobin(
      who: who,
      whom: whom,
      turn: turn,
      direction: side == Hand.right
          ? SpinDirection.clockwise
          : SpinDirection.counterclockwise,
    ),
    _ => throw StateError('$turn has no mirror'),
  };

  /// Everyone in a hands four whose two pairs are known to turn opposite
  /// ways, with the side each turns by. A hands four is left out when the
  /// sides are unknown: no [center] stated, a pair not on one side line or
  /// without exactly one [center] dancer, or two pairs that [center] turns
  /// the same way.
  Map<DancerId, Hand> _sides(Formation formation) {
    final center = this.center;
    if (center == null) return const {};
    final sides = <DancerId, Hand>{};
    for (final band in handsFourBands(formation)) {
      final here = <DancerId, Hand>{};
      for (final pair in _pairsIn(formation, band)) {
        final inA = whoIncludes(formation, pair.a, center);
        if (inA == whoIncludes(formation, pair.b, center)) continue;
        final goesIn = formation.stateOf(inA ? pair.a : pair.b);
        final other = formation.stateOf(inA ? pair.b : pair.a);
        if (goesIn.col != other.col || goesIn.row == other.row) continue;
        if (goesIn.col != 0 && goesIn.col != kColumnCount - 1) continue;
        // Clockwise carries the upper dancer east, which is into the set
        // from the west line and out of it from the east one.
        final clockwise = (goesIn.col == 0) == (goesIn.row < other.row);
        final side = clockwise ? Hand.right : Hand.left;
        here[pair.a] = side;
        here[pair.b] = side;
      }
      if (here.length == 4 && here.values.toSet().length == 2) {
        sides.addAll(here);
      }
    }
    return sides;
  }

  /// The pairs turning in [band]: the two on each side line for a mad robin,
  /// which is danced along the set whoever it names, and otherwise the named
  /// pairs.
  List<DancerPair> _pairsIn(Formation formation, Band band) => switch (turn) {
    MadRobin() => [
      for (final col in const [0, kColumnCount - 1])
        if ((
              formation.dancerAt(Position(band.topRow, col)),
              formation.dancerAt(Position(band.bottomRow, col)),
            )
            case (final top?, final bottom?))
          (a: top, b: bottom),
    ],
    Allemande(:final who) ||
    DoSiDo(:final who) ||
    ShoulderRound(:final who) => resolveWhoPairs(
      formation,
      who,
      topRow: band.topRow,
      bottomRow: band.bottomRow,
    ),
    _ => const [],
  };

  /// A quarter reads where the dancers really stand, so that one called from
  /// a short wave or a line of four is refused rather than settled to the side
  /// lines first. In side long waves the dancers are on the side lines.
  @override
  bool get preservesWaveOffsets => rotationAmountOf(_amount).landsInWave;

  /// A quarter needs every hands four on the side lines with its [center]
  /// known: from anywhere else no source says which way the pairs turn, or
  /// where they end. *(Agent's call.)*
  @override
  OpError? checkPreconditions(Formation formation) {
    if (rotationAmountOf(_amount).landsInWave) {
      final sides = _sides(formation);
      final known = handsFourBands(formation).every(
        (band) => [
          ...formation.dancersInRow(band.topRow),
          ...formation.dancersInRow(band.bottomRow),
        ].every(sides.containsKey),
      );
      if (!known) {
        return OpError(
          ErrorKind.unsupportedParam,
          'a mirror $name of $_amount needs two pairs on the side lines, each '
          'with one of the couple going through the middle; any other is '
          'deferred',
        );
      }
    }
    return _by(Hand.right).checkPreconditions(formation) ??
        _by(Hand.left).checkPreconditions(formation);
  }

  @override
  Result<Formation, OpError> perform(Formation formation) {
    final sides = _sides(formation);
    return _by(Hand.right)
        .perform(formation)
        .flatMap(
          (right) => _by(Hand.left).perform(formation).map((left) {
            final changes = <DancerId, DancerState>{};
            for (final id in right.dancers.keys) {
              final byRight = right.stateOf(id);
              final byLeft = left.stateOf(id);
              changes[id] = switch (sides[id]) {
                Hand.right => byRight,
                Hand.left => byLeft,
                // The place is the same either way; the facing may not be.
                null when byRight.facing == byLeft.facing => byRight,
                null => byRight.copyWith(facing: Facing.flexible),
              };
            }
            return right.withUpdates(changes);
          }),
        );
  }

  /// End crossing (§10.8), as the plain turn has it: the places are the same
  /// by either side.
  @override
  Map<DancerId, DancerState> _danceAtEnds(
    Formation formation,
    List<DancerPair> pairs,
  ) => _by(Hand.right)._danceAtEnds(formation, pairs);

  @override
  bool operator ==(Object other) =>
      other is MirrorTurn &&
      other._by(Hand.right) == _by(Hand.right) &&
      other.center == center;

  @override
  int get hashCode => Object.hash('mirror', _by(Hand.right), center);

  @override
  String toString() {
    final who = switch (turn) {
      Allemande(:final who) ||
      DoSiDo(:final who) ||
      ShoulderRound(:final who) => who.key,
      MadRobin(:final whom) => whom?.key ?? 'unspecified',
      _ => 'unspecified',
    };
    return '$name($who, mirror, $_amount'
        '${center == null ? '' : ', ${center!.key} through the middle'})';
  }
}
