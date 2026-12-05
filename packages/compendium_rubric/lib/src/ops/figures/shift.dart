part of '../operation.dart';

/// `shift` (taxonomy v40) — one named group sidesteps one place while the
/// others stand or dance something else, as in Caller's Box's "Women
/// allemande right 3/4 || Men shift left" (Mary Cay's Reel, 10579).
///
/// `left` and `right` are the dancer's own: a dancer facing across the set
/// steps one row along it, as a [SlideAlongSet] moves them. `up` and `down`
/// are one row toward the top or the bottom of the hall.
final class Shift extends Operation {
  const Shift({this.who = WhoSet.role1s, this.direction = 'left'});

  /// Which dancers shift.
  final WhoSet who;

  /// `left`, `right`, `up` or `down`.
  final String direction;

  @override
  String get name => 'shift';

  @override
  Iterable<WhoSet?> get dancerSets => [who];

  /// A shift steps into the next hands four along, as a slide does.
  @override
  int get hands4Contribution => 1;

  /// Only the shifting dancers move, so a wave the others stand in is kept:
  /// a meanwhile's other part has usually just formed it.
  @override
  bool get preservesWaveOffsets => true;

  /// The row step for a dancer facing [facing], or null when this shift has
  /// no reading for it.
  int? _rowStep(Facing facing) => switch (direction) {
    'up' => -1,
    'down' => 1,
    'left' when facing == Facing.acrossEast => -1,
    'left' when facing == Facing.acrossWest => 1,
    'right' when facing == Facing.acrossEast => 1,
    'right' when facing == Facing.acrossWest => -1,
    _ => null,
  };

  @override
  Result<Formation, OpError> perform(Formation formation) =>
      danceTogether(formation, [this]);

  /// Where each of this shift's dancers would step, before fuzzy travel.
  ///
  /// [facingOf] gives the facing a dancer's own left and right are read
  /// from (see [danceTogether]).
  Result<Map<DancerId, DancerState>, OpError> _steps(
    Formation formation,
    Facing Function(DancerId) facingOf,
  ) {
    final steps = <DancerId, DancerState>{};
    for (final entry in formation.dancers.entries) {
      if (!whoIncludes(formation, entry.key, who)) continue;
      final state = entry.value;
      // Out at an end, a dancer has no line to shift along (agent's call).
      if (state.waitingOut) continue;
      final facing = facingOf(entry.key);
      final step = _rowStep(facing);
      if (step == null) {
        return Err(
          OpError(
            ErrorKind.unsupportedParam,
            'a shift $direction by ${entry.key} facing '
            '${facing.label} is deferred',
          ),
        );
      }
      steps[entry.key] = state.copyWith(
        position: Position(state.row + step, state.col),
      );
    }
    return Ok(steps);
  }

  /// [shifts] danced at once, as the shift parts of one `meanwhile` are: every
  /// step is gathered first and fuzzy travel settles them together, so the
  /// result does not depend on the order the parts are written in. A dancer
  /// two of them name is refused, as two parts of a meanwhile moving one
  /// dancer are.
  ///
  /// [started] is the set as the meanwhile began, when the shift parts are
  /// danced after its other parts: a shifter who faced across the set then
  /// has their left and right read from that facing, not from one another
  /// part gave them, since they shift while that part is danced rather than
  /// after it. A wave the other part forms can re-face the dancers beside it
  /// along the set, and a shift read from that facing has no reading
  /// (*agent's call, 2026-12-03*: "N2 women allemande left 3/4 || Men shift
  /// left" in Maid Marian's Fancy). A shifter not facing across at the start
  /// is read from the facing the other parts left them, as before. Where they
  /// step to is still read from where those parts left the set; a crosser at
  /// an end turns back into the set from the facing read, and every other
  /// shifter keeps the facing the other parts gave them.
  static Result<Formation, OpError> danceTogether(
    Formation formation,
    List<Shift> shifts, {
    Formation? started,
  }) {
    Facing facingOf(DancerId id) {
      final atStart = started?.stateOf(id).facing;
      return atStart != null && atStart.isAcross
          ? atStart
          : formation.stateOf(id).facing;
    }

    final steps = <DancerId, DancerState>{};
    for (final shift in shifts) {
      switch (shift._steps(formation, facingOf)) {
        case Err(:final error):
          return Err(error);
        case Ok(:final value):
          for (final MapEntry(key: id, value: state) in value.entries) {
            if (steps.containsKey(id)) {
              return Err(
                OpError(
                  ErrorKind.unresolvableDancerSet,
                  'meanwhile: two shifts both move $id; the parts of a '
                  'meanwhile are danced by different dancers',
                ),
              );
            }
            steps[id] = state;
          }
      }
    }
    // Fuzzy travel: a shift is a step toward the next place, not a claim on a
    // cell, so a dancer whose place is taken, or who would step off an end of
    // the set, goes no further than there is room for and stays where they
    // are (user-asked 2026-11-24, that shifting dancers must not run into
    // each other; staying put is user-ruled 2026-12-01). Off an end, that is
    // without end crossing; with it, the dancer crosses (below).
    // Under end crossing (§10.8) a dancer who would step off an end of the
    // set crosses to the other side instead (user-ruled 2026-12-01: in the
    // user's positions for Mary Cay's Reel the end larks cross sides in "Men
    // shift left"). Which dancers cross is the agent's call, kept to the
    // ruled case: one facing across from a side line, who lands in their own
    // row facing back into the set, so a second shift the same way carries
    // them on down the other line. Fuzzy travel still settles the crossing:
    // a taken cell there keeps them where they are, as staying put is ruled
    // above.
    if (_endCrossing) {
      for (final MapEntry(key: id, value: state) in steps.entries.toList()) {
        if (state.row >= 0 && state.row <= formation.lastRow) continue;
        final from = formation.stateOf(id);
        final facing = facingOf(id);
        if (!from.position.isSideColumn || !facing.isAcross) continue;
        steps[id] = state.copyWith(
          facing: facing.reversed,
          position: Position(
            from.row,
            from.col == Position.westColumn
                ? Position.eastColumn
                : Position.westColumn,
          ),
        );
      }
    }
    steps.removeWhere(
      (_, state) => state.row < 0 || state.row > formation.lastRow,
    );
    // A shifter never steps into a row where anyone waits out at an end, a
    // crossing at the end included: the end dancer who joined a centre wave
    // there at a change-over (`docs/fundamentals.md` §10.2.4) leaves their
    // side cell empty, and the lark beside the wave stays in the set
    // *(user-ruled 2026-12-05, One Fish, Two Fish, Right and Left Through
    // Fish; every shift and the crossing are the agent's call)*.
    steps.removeWhere(
      (_, state) => formation
          .dancersInRow(state.row)
          .any((other) => formation.stateOf(other).waitingOut),
    );
    while (true) {
      _stopBlocked(formation, steps);
      final shifted = formation.withUpdates(steps);
      if (_settles(shifted)) return Ok(shifted);
      // A wave the shifters stand beside settles into the side columns before
      // the next figure, and must find its cells free. A shifter who landed
      // in a row with a dancer off the side columns stays where they are.
      final stopped = [
        for (final MapEntry(key: id, value: state) in steps.entries)
          if (shifted
              .dancersInRow(state.row)
              .any((other) => !shifted.stateOf(other).position.isSideColumn))
            id,
      ];
      if (stopped.isEmpty) {
        return Err(
          OpError(
            ErrorKind.unresolvableDancerSet,
            'shift: the wave beside the shifting dancers could not settle '
            'into the side lines afterwards',
          ),
        );
      }
      stopped.forEach(steps.remove);
    }
  }

  /// Drops every step into a cell someone stays in, that two steps claim, or
  /// whose stepper would swap cells with another, until none is left: two shifting into one cell both stay, so the result
  /// does not depend on who is looked at first, and a dancer who stays keeps
  /// their cell and may block another.
  static void _stopBlocked(
    Formation formation,
    Map<DancerId, DancerState> steps,
  ) {
    var blocked = true;
    while (blocked) {
      final staying = <Position>{
        for (final entry in formation.dancers.entries)
          if (!steps.containsKey(entry.key)) entry.value.position,
      };
      final claims = <Position, int>{};
      for (final state in steps.values) {
        claims.update(state.position, (n) => n + 1, ifAbsent: () => 1);
      }
      final startOf = {
        for (final id in steps.keys) formation.stateOf(id).position: id,
      };
      final stopped = [
        for (final entry in steps.entries)
          if (staying.contains(entry.value.position) ||
              claims[entry.value.position]! > 1 ||
              _swaps(formation, steps, entry.key, startOf))
            entry.key,
      ];
      stopped.forEach(steps.remove);
      blocked = stopped.isNotEmpty;
    }
  }

  /// Whether [id] steps into the cell of a shifter stepping into [id]'s own:
  /// the two would walk through each other, so both stay. Without end
  /// crossing a longer cycle cannot happen, since every step is one row along
  /// one column. With it, steps crossing at both ends can close a cycle
  /// around the set; then every shifter in it moves, as a ring of dancers
  /// each stepping into the place the next one leaves *(agent's call)*.
  static bool _swaps(
    Formation formation,
    Map<DancerId, DancerState> steps,
    DancerId id,
    Map<Position, DancerId> startOf,
  ) {
    final other = startOf[steps[id]!.position];
    return other != null &&
        other != id &&
        steps[other]?.position == formation.stateOf(id).position;
  }

  /// Whether the wave offsets of [formation] settle without two dancers
  /// meeting in one cell, as the next figure will settle them (§8.5.4).
  static bool _settles(Formation formation) {
    try {
      normalizeWaveOffsets(formation);
      normalizeWaveOffsets(formation, alsoOutsideBands: true);
      return true;
    } on FormationProjectionError {
      return false;
    }
  }

  @override
  bool operator ==(Object other) =>
      other is Shift && other.who == who && other.direction == direction;

  @override
  int get hashCode => Object.hash(name, who, direction);

  @override
  String toString() => 'shift(${who.key}, $direction)';
}
