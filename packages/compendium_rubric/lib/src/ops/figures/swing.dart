part of '../operation.dart';

/// `swing` — two dancers turn around each other and finish as a **normalized
/// couple** (`docs/taxonomy.md`).
///
/// A swing is a *normalizing* figure: the finishing placement is
/// lark-left / robin-right relative to [face], and the pair's own starting
/// arrangement is discarded. Placement is set by `where` × `face`; [who] only
/// **validates** the pairing, except that a swing naming a distance set (N0,
/// N2, N3, ...) also turns a couple waiting out at an end in place, facing
/// into the set (see [_waitingCouplesSwing]). A `role1s` or `role2s` swing
/// danced in the centre is the other exception: [who] picks the two who
/// swing, and they neither normalize nor take [face] (see [centrePairs]).
///
/// Only `where: sides` is implemented. It is the case both golden fixtures use,
/// and the one the taxonomy marks *verified*; `where: center` is partly
/// deferred in the spec itself (its not-aligned branch is explicitly
/// incomplete) and raises [ErrorKind.unsupportedParam] rather than guessing.
/// The exceptions are "Ones swing" / "Twos swing", the centre swing's
/// aligned case, which the import writes as `where: sides` (see
/// [_ownRowSwing]), and "Men swing" / "Women swing", danced in the centre
/// from wherever the two stand (see [centrePairs]).
final class Swing extends Operation {
  const Swing({
    required this.who,
    this.where = SwingWhere.sides,
    this.face = FaceDirection.towardSet,
    this.prefix = 'none',
  });

  /// The relationship the swinging pairs must stand in. A **precondition**:
  /// the figure swings whoever is physically in position, and this validates
  /// that they are the dancers the caller named. A `role1s` or `role2s`
  /// swing danced in the centre is the exception: this picks the pair
  /// ([centrePairs]).
  final WhoSet who;

  /// Where the swing resolves. Only [SwingWhere.sides] is supported.
  final SwingWhere where;

  /// The finishing facing. Accepts the `endFacing` synonym on input. Not
  /// applied to a centre swing's pair ([centrePairs]).
  final FaceDirection face;

  /// An optional lead-in (`none` / `balance` / `meltdown`). No end-state
  /// effect — it only changes how long the figure takes.
  final String prefix;

  @override
  String get name => 'swing';

  @override
  Iterable<WhoSet?> get dancerSets => [who];

  /// The pairs that actually swing: the dancers standing in each side column,
  /// or, finishing across with nobody in a side column, the halves of a line
  /// of four ([_linePairs]).
  ///
  /// Note this is *positional*, not derived from [who]. The taxonomy is
  /// explicit that a swing pairs whoever is physically on each side.
  List<({int col, DancerId top, DancerId bottom})> _columnPairs(
    Formation formation,
    ({int topRow, int bottomRow}) band,
  ) {
    final pairs = <({int col, DancerId top, DancerId bottom})>[];
    for (final col in [0, kColumnCount - 1]) {
      final top = formation.dancerAt(Position(band.topRow, col));
      final bottom = formation.dancerAt(Position(band.bottomRow, col));
      if (top == null || bottom == null) continue;
      pairs.add((col: col, top: top, bottom: bottom));
    }
    if (pairs.isEmpty && !face.isAlongHall) return _linePairs(formation, band);
    return pairs;
  }

  /// The pairs of a swing danced from a **line of four**: the two on each
  /// half of the line, which [checkPreconditions] then holds to [who], as it
  /// does the side-column pairs. Each pair finishes on the
  /// side its half stood on ([_sidePlacement]), so the swing returns the line
  /// to the side lines *(agent's call, from Hudson's 2026-12-04 positioning
  /// grids for Kindred Spirits: "partner swing" out of a down-the-hall line
  /// ends with each couple on its own side)*.
  ///
  /// Only an across finish ([face] not along the hall) takes it: a swing
  /// facing up or down the hall keeps the line, and a hall figure's gather
  /// (`Swing(who: everyone, face: up/down)`) must stay a no-op on a line it
  /// already formed. Empty when [band] holds no line.
  List<({int col, DancerId top, DancerId bottom})> _linePairs(
    Formation formation,
    ({int topRow, int bottomRow}) band,
  ) {
    final row = lineOfFourRow(formation, band);
    if (row == null) return const [];
    final pairs = <({int col, DancerId top, DancerId bottom})>[];
    for (final (col, a, b) in [
      (0, 0, 1),
      (kColumnCount - 1, kColumnCount - 2, kColumnCount - 1),
    ]) {
      final x = formation.dancerAt(Position(row, a));
      final y = formation.dancerAt(Position(row, b));
      if (x == null || y == null) return const [];
      pairs.add((col: col, top: x, bottom: y));
    }
    return pairs;
  }

  /// A swing from a band whose robins or larks stand in the centre column,
  /// each facing the dancer on a side line in its own row, keeps the centre
  /// dancers where they are until it walks them forward ([_walkedForward]).
  ///
  /// A set named by distance or shadows may be re-banded, or read one band
  /// phase over, before the swing is danced: [checkPreconditions] and
  /// [perform] read the walk again from the set they are handed, and settle
  /// it as any figure would when it has none there.
  @override
  bool keepsWaveOffsetsIn(Formation formation) =>
      _walkingForward(formation) != null;

  /// [_walkedForward] of [formation], when the swing refuses from the set as
  /// any figure settles it (§8.5.4) and can be danced from the walked set;
  /// `null` otherwise. Reading the walk only then is the agent's call: read
  /// first, it lost three dances that compile from the settled set.
  Formation? _walkingForward(Formation formation) {
    final walked = _walkedForward(formation);
    if (walked == null) return null;
    if (_checkPreconditions(normalizeWaveOffsets(formation)) == null) {
      return null;
    }
    return _checkPreconditions(walked) == null ? walked : null;
  }

  /// [formation] with each band where one dancer of each row stands in the
  /// centre column (c2), facing the one other dancer of that row, on a side
  /// line, and the two side dancers on opposite sides, walked forward into
  /// swing position: the centre dancer steps into the side dancer's place,
  /// and the side dancer into the other row of that side line. Every other
  /// band is settled as any figure settles it (§8.5.4). `null` when no band
  /// stands that way.
  ///
  /// *(Hudson's note on Sail the Breakers, Caller's Box 14276, 2026-12-09:
  /// "A dancer in column 2 can travel to either column 0 or column 4 for a
  /// swing, ideally based on their facing immediately preceding the swing.
  /// In this case, role2s walk forward and swing their partners.")* Reading
  /// it only where the centre dancer faces the dancer on its own row's side
  /// line, and the side dancer stepping into the other row, are the agent's
  /// calls: the swing then pairs those two in that side column, as it pairs
  /// any column.
  Formation? _walkedForward(Formation formation) {
    const east = kColumnCount - 1;
    final changes = <DancerId, DancerState>{};
    for (final band in handsFourBands(formation)) {
      final walks = <(DancerId, DancerId, int, int)>[];
      for (final (row, other) in [
        (band.topRow, band.bottomRow),
        (band.bottomRow, band.topRow),
      ]) {
        final ids = formation.dancersInRow(row);
        if (ids.length != 2) break;
        final centre = ids
            .where((id) => formation.stateOf(id).col == 2)
            .singleOrNull;
        if (centre == null) break;
        final side = ids.firstWhere((id) => id != centre);
        final sideCol = formation.stateOf(side).col;
        if (sideCol != 0 && sideCol != east) break;
        final toward = sideCol == 0 ? Facing.acrossWest : Facing.acrossEast;
        if (formation.stateOf(centre).facing != toward) break;
        walks.add((centre, side, sideCol, other));
      }
      if (walks.length != 2 || walks[0].$3 == walks[1].$3) continue;
      for (final (centre, side, sideCol, other) in walks) {
        final row = formation.stateOf(side).row;
        changes[centre] = formation
            .stateOf(centre)
            .movedTo(Position(row, sideCol));
        changes[side] = formation
            .stateOf(side)
            .movedTo(Position(other, sideCol));
      }
    }
    if (changes.isEmpty) return null;
    return normalizeWaveOffsets(formation.withUpdates(changes));
  }

  @override
  OpError? checkPreconditions(Formation formation) {
    if (_walkingForward(formation) != null) return null;
    // A set handed over unsettled settles as any figure's would (§8.5.4).
    return _checkPreconditions(normalizeWaveOffsets(formation));
  }

  OpError? _checkPreconditions(Formation formation) {
    if (where != SwingWhere.sides) {
      return const OpError(
        ErrorKind.unsupportedParam,
        'swing supports where:sides only; where:center is deferred',
      );
    }
    if (_couplesInTheirRows(formation) != null) {
      if (face == FaceDirection.awayFromSet) {
        return OpError(
          ErrorKind.unsupportedParam,
          'the ${who.key} swing in their own row; face:out there is deferred',
        );
      }
      return null;
    }
    if (centrePairs(formation) != null) return null;
    for (final band in handsFourBands(formation)) {
      for (final pair in _columnPairs(formation, band)) {
        if (!whoMatches(formation, pair.top, pair.bottom, who) &&
            !_endCoupleAlone(formation, band, pair.top, pair.bottom)) {
          return OpError(
            ErrorKind.whoMismatch,
            '${pair.top} and ${pair.bottom} are in swing position in column '
            '${pair.col} but are not ${who.key}',
          );
        }
      }
    }
    return null;
  }

  /// Whether [a] and [b] are an end couple with no one at [who]'s distance:
  /// partners standing in swing position in the hands four at an end of the
  /// set, travelling off that end, when the swing names a distance set
  /// (`nextNeighbors`, …). They swing each other *(user-ruled 2026-11-24:
  /// "they swing each other, basically")*. A couple at an end travelling
  /// into the set still has neighbours ahead of it and is not let through.
  /// Applying this to every distance set, and to `swing` alone, is the
  /// agent's call; every couple further in still has to match [who].
  bool _endCoupleAlone(
    Formation formation,
    ({int topRow, int bottomRow}) band,
    DancerId a,
    DancerId b,
  ) {
    if (a.coupleIndex != b.coupleIndex) return false;
    if (!who.isCrossHandsFour) return false;
    final bands = handsFourBands(formation);
    final travel = travelDirection(formation, a);
    return (band == bands.first && travel < 0) ||
        (band == bands.last && travel > 0);
  }

  /// The pairs of a same-role swing danced in the **centre** of the set, one
  /// per hands four, or `null` when this swing is not one.
  ///
  /// "Men swing" and "Women swing" (`role1s`, `role2s`) happen in the centre,
  /// so the two of them may start on opposite sides of the set, across or
  /// diagonally *(user-ruled 2026-12-03, Hudson on Fool Around for Lori)*.
  /// Each ends on the side it came from, facing whatever the next figure
  /// needs; ending on the other side is the Spin Orbit Decoupler's reading
  /// ([spinOrbitReadingAfter]). Ending in their own places first, with the
  /// other reading only as a retry, and facing [Facing.flexible] are the
  /// agent's calls. Every active hands four must hold exactly
  /// two of them; on the same side or opposite sides is the same centre
  /// swing (a pair sharing a side column used to refuse, as the other
  /// column's pair is not [who]). Taken only when the column swing cannot
  /// be danced, so a set whose every column pair is [who] swings there as
  /// before *(agent's calls; neither changed a Caller's Box dance)*.
  List<DancerPair>? centrePairs(Formation formation) {
    if (who != WhoSet.role1s && who != WhoSet.role2s) return null;
    if (where != SwingWhere.sides) return null;
    final bands = handsFourBands(formation);
    if (bands.isEmpty) return null;
    bool sidesSwing = true;
    for (final band in bands) {
      final pairs = _columnPairs(formation, band);
      if (pairs.isEmpty ||
          pairs.any(
            (pair) => !whoMatches(formation, pair.top, pair.bottom, who),
          )) {
        sidesSwing = false;
      }
    }
    if (sidesSwing) return null;
    final found = <DancerPair>[];
    for (final band in bands) {
      final named = [
        for (final row in [band.topRow, band.bottomRow])
          for (final id in formation.dancersInRow(row))
            if (!formation.stateOf(id).waitingOut &&
                whoIncludes(formation, id, who))
              id,
      ];
      if (named.length != 2) return null;
      found.add((a: named[0], b: named[1]));
    }
    return found;
  }

  /// The across facing a dancer in [col] takes to satisfy [face].
  Facing _acrossFacingFor(int col) {
    final inward = col == 0 ? Facing.acrossEast : Facing.acrossWest;
    return face == FaceDirection.towardSet ? inward : inward.reversed;
  }

  /// "Ones swing" / "Twos swing": the couple named, standing across the set
  /// from each other in one row of every hands four, swing there, in that
  /// row, and finish facing the other couple — which after a progression may
  /// be a new one. The ones face **down** the hall toward the twos, the twos
  /// face **up** toward the ones. *(User-ruled 2026-11-23, ones and twos
  /// separately.)*
  ///
  /// This is the taxonomy's `where: center` aligned case, which the import
  /// never names: Caller's Box writes "Ones swing" and the record carries
  /// only `who: ones`. A stated `face: up` or `down` is honoured; the default
  /// `in` has no meaning for a couple standing along the hall, so it takes the
  /// ruled facing. `face: out` is deferred ([checkPreconditions] refuses it).
  Map<DancerId, DancerState>? _ownRowSwing(Formation formation) {
    if (face == FaceDirection.awayFromSet) return null;
    final rows = _couplesInTheirRows(formation);
    if (rows == null) return null;
    final facing = switch (face) {
      FaceDirection.up => Facing.up,
      FaceDirection.down => Facing.down,
      _ => who == WhoSet.twos ? Facing.up : Facing.down,
    };
    final changes = <DancerId, DancerState>{};
    for (final couple in rows) {
      final placement = normalizeAlongHall(row: couple.row, facing: facing);
      changes[couple.lark] = formation
          .stateOf(couple.lark)
          .copyWith(position: placement.lark, facing: facing);
      changes[couple.robin] = formation
          .stateOf(couple.robin)
          .copyWith(position: placement.robin, facing: facing);
    }
    return changes;
  }

  /// The row each active hands four's [who] couple stands in, when [who] is
  /// `ones` or `twos` and every such hands four has them alone in one row, a
  /// lark and a robin on opposite side lines; otherwise `null`, leaving the
  /// side-column swing to run.
  ///
  /// A band with the couple in both rows, or a row shared with other dancers
  /// (a line of four), does not qualify. A couple standing out is outside every
  /// band and does not swing (§10.3.2).
  List<({int row, DancerId lark, DancerId robin})>? _couplesInTheirRows(
    Formation formation,
  ) {
    if (who != WhoSet.ones && who != WhoSet.twos) return null;
    final bands = handsFourBands(formation);
    if (bands.isEmpty) return null;
    final found = <({int row, DancerId lark, DancerId robin})>[];
    for (final band in bands) {
      final rows = <({int row, DancerId lark, DancerId robin})>[];
      for (final row in [band.topRow, band.bottomRow]) {
        final west = formation.dancerAt(Position(row, 0));
        final east = formation.dancerAt(Position(row, kColumnCount - 1));
        if (west == null || east == null) continue;
        if (west.role == east.role) continue;
        if (formation.dancersInRow(row).length != 2) continue;
        if (!whoMatches(formation, west, east, who)) continue;
        final lark = west.role == Role.lark ? west : east;
        rows.add((row: row, lark: lark, robin: lark == west ? east : west));
      }
      if (rows.length != 1) return null;
      found.add(rows.single);
    }
    return found;
  }

  /// Where this swing, danced facing up or down the hall as a dance's last
  /// figure, leaves the dancers of [start], for the **Swingline Stapler**
  /// (`docs/fundamentals.md` §10.10): one line of four in every hands four,
  /// facing [face].
  ///
  /// Who swings decides who stands in the centre *(user-ruled 2026-12-04,
  /// Hudson)*. The ones or the twos swinging end in the centre of the line
  /// whichever way it faces, the lark on the dancers' left; the other two
  /// stand on the ends, each on the side they started on *(agent's call)*.
  /// Any other pair swings from the side lines ([_lineOfFourPlacement]),
  /// where it must stand as for any swing, so the facing decides who is in
  /// the centre. A distance set (`nextNeighbors`, …) is checked there as
  /// the start's neighbours, since the last swing is danced one progression
  /// on; neighbours stand there on the improper start, partners do not and
  /// refuse *(agent's calls)*. A same-role pair (`role1s`,
  /// `role2s`) is not modelled and refuses, as does a swing facing across
  /// the set or a hands four whose four dancers do not hold exactly one such
  /// pair.
  Result<Formation, OpError> staplerStart(Formation start) {
    if (!face.isAlongHall || where != SwingWhere.sides) {
      return const Err(
        OpError(
          ErrorKind.unsupportedParam,
          'the Stapler needs a where:sides swing finishing up or down',
        ),
      );
    }
    if (who == WhoSet.role1s || who == WhoSet.role2s) {
      return const Err(
        OpError(
          ErrorKind.unsupportedParam,
          'the Stapler does not model a same-role swing',
        ),
      );
    }
    if (who != WhoSet.ones && who != WhoSet.twos) {
      // The neighbours a distance set names at the end of the dance are the
      // neighbours of its start, one progression later.
      final atStart = who.isCrossHandsFour ? WhoSet.neighbors : who;
      return Swing(who: atStart, face: face).apply(start);
    }
    final facing = face == FaceDirection.down ? Facing.down : Facing.up;
    final changes = <DancerId, DancerState>{};
    for (final band in handsFourBands(start)) {
      final dancers = [
        ...start.dancersInRow(band.topRow),
        ...start.dancersInRow(band.bottomRow),
      ];
      final centre = dancers
          .where((id) => whoIncludes(start, id, who))
          .toList();
      final ends = dancers.where((id) => !centre.contains(id)).toList();
      final lark = centre.where((id) => id.role == Role.lark).firstOrNull;
      final robin = centre.where((id) => id.role == Role.robin).firstOrNull;
      final west = ends
          .where((id) => start.stateOf(id).position.col == 0)
          .firstOrNull;
      final east = ends
          .where((id) => start.stateOf(id).position.col == kColumnCount - 1)
          .firstOrNull;
      if (dancers.length != 4 ||
          centre.length != 2 ||
          lark == null ||
          robin == null ||
          west == null ||
          east == null) {
        return Err(
          OpError(
            ErrorKind.whoMismatch,
            'the ${who.key} and the other two do not stand on the side lines '
            'of every hands four',
          ),
        );
      }
      final row = face == FaceDirection.down ? band.topRow : band.bottomRow;
      final larkCol = face == FaceDirection.down ? kColumnCount - 2 : 1;
      final robinCol = face == FaceDirection.down ? 1 : kColumnCount - 2;
      for (final (id, col) in [
        (west, 0),
        (robin, robinCol),
        (lark, larkCol),
        (east, kColumnCount - 1),
      ]) {
        changes[id] = start
            .stateOf(id)
            .copyWith(position: Position(row, col), facing: facing);
      }
    }
    return Ok(start.withUpdates(changes));
  }

  @override
  Result<Formation, OpError> perform(Formation formation) =>
      _perform(_walkingForward(formation) ?? normalizeWaveOffsets(formation));

  Result<Formation, OpError> _perform(Formation formation) {
    final ownRow = _ownRowSwing(formation);
    if (ownRow != null) return Ok(formation.withUpdates(ownRow));
    final centre = centrePairs(formation);
    if (centre != null) {
      return Ok(
        formation.withUpdates({
          for (final pair in centre)
            for (final id in [pair.a, pair.b])
              id: formation.stateOf(id).copyWith(facing: Facing.flexible),
        }),
      );
    }
    final changes = <DancerId, DancerState>{..._waitingCouplesSwing(formation)};
    for (final band in handsFourBands(formation)) {
      for (final pair in _columnPairs(formation, band)) {
        final members = [pair.top, pair.bottom];
        final larkId = members.firstWhere(
          (id) => id.role == Role.lark,
          orElse: () => members.first,
        );
        final robinId = members.firstWhere((id) => id != larkId);

        final placement = face.isAlongHall
            ? _lineOfFourPlacement(band: band, col: pair.col)
            : _sidePlacement(band: band, col: pair.col);
        final facing = face.isAlongHall
            ? (face == FaceDirection.down ? Facing.down : Facing.up)
            : _acrossFacingFor(pair.col);

        changes[larkId] = formation
            .stateOf(larkId)
            .copyWith(position: placement.lark, facing: facing);
        changes[robinId] = formation
            .stateOf(robinId)
            .copyWith(position: placement.robin, facing: facing);
      }
    }
    return Ok(formation.withUpdates(changes));
  }

  /// The couples waiting out at an end of the set when the swing names a
  /// distance set (N0, N2, N3, ...): each has nobody at that distance there,
  /// so the partners swing each other and normalize facing into the set,
  /// which swaps their sides *(user-ruled 2026-11-24, Haven't We Met Before?:
  /// "couple waiting out at the top after N0 balance+swing should still swing
  /// and normalize (swap places)"; an end couple with no N2 swings each other
  /// and faces up or down while waiting; widened from N0 to every distance set
  /// on Hudson's go-ahead, 2026-11-24)*.
  ///
  /// Only a whole couple standing alone across its end row, both waiting out
  /// in the grouping the swing is danced in (`FigureFold` may dance it one
  /// band phase over), is moved. A plain `neighbors` swing is left out (the
  /// agent's call, to stay with what was ruled; reading it too changed no
  /// Caller's Box dance). A stated `face` is not applied to them, and at the
  /// top of a
  /// Duple Proper set, or at either end of an Indecent, Reverse Progression
  /// Improper or Indecent Becket one, they stand crossed,
  /// as end normalization leaves them (the agent's calls).
  Map<DancerId, DancerState> _waitingCouplesSwing(Formation formation) {
    if (who.distance == null) return const {};
    final changes = <DancerId, DancerState>{};
    for (final row in {0, formation.rowCount - 1}) {
      final ids = formation.dancersInRow(row).toList();
      if (ids.length != 2 || ids[0].coupleIndex != ids[1].coupleIndex) {
        continue;
      }
      if (ids.any((id) => !formation.stateOf(id).waitingOut)) continue;
      final facing = row == 0 ? Facing.down : Facing.up;
      final normal = normalizeAlongHall(row: row, facing: facing);
      // At the top of a proper, Indecent, Reverse Progression Improper or
      // Indecent Becket set a couple facing down stands crossed, and at the
      // bottom of an Indecent, Reverse Progression Improper or Indecent
      // Becket set one facing up, as end normalization places it
      // (`FormationType.topEndCrossed`, `bottomEndCrossed`).
      final crossed = row == 0
          ? formation.type.topEndCrossed
          : formation.type.bottomEndCrossed;
      for (final id in ids) {
        final isLark = (id.role == Role.lark) != crossed;
        changes[id] = formation
            .stateOf(id)
            .copyWith(
              position: isLark ? normal.lark : normal.robin,
              facing: facing,
            );
      }
    }
    return changes;
  }

  /// `face: in` / `face: out` — the pair stays stacked in its own column.
  CouplePlacement _sidePlacement({
    required ({int topRow, int bottomRow}) band,
    required int col,
  }) => normalizeAcross(
    col: col,
    topRow: band.topRow,
    facing: _acrossFacingFor(col),
  );

  /// `face: up` / `face: down` — the two column pairs collapse into a **line of
  /// four** in a single row (`docs/fundamentals.md` §8.1).
  ///
  /// The west pair fills `{c0,c1}` and the east pair `{c3,c4}`, leaving the
  /// centre column empty. Facing down puts the line in the band's **top** row
  /// and facing up in its **bottom** row, matching the taxonomy's worked
  /// examples. Within a segment the lark stands on the dancers' left: facing
  /// down that is the higher column, facing up the lower.
  CouplePlacement _lineOfFourPlacement({
    required ({int topRow, int bottomRow}) band,
    required int col,
  }) {
    final row = face == FaceDirection.down ? band.topRow : band.bottomRow;
    final lowCol = col == 0 ? 0 : kColumnCount - 2;
    final highCol = lowCol + 1;
    final larkCol = face == FaceDirection.down ? highCol : lowCol;
    final robinCol = face == FaceDirection.down ? lowCol : highCol;
    return (lark: Position(row, larkCol), robin: Position(row, robinCol));
  }

  @override
  bool operator ==(Object other) =>
      other is Swing &&
      other.who == who &&
      other.where == where &&
      other.face == face &&
      other.prefix == prefix;

  @override
  int get hashCode => Object.hash(name, who, where, face, prefix);

  @override
  String toString() => 'swing(${who.key}, ${where.key}, ${face.key})';
}
