part of '../operation.dart';

/// How much of the weave a `hey` dances.
///
/// [lessThanHalf] is danced only as three passes stopping to face the next
/// neighbours (see [HeyForFour.meetTarget]). [betweenHalfAndFull] is
/// represented but not implemented: it stops the weave mid-pass, with two
/// dancers standing in the middle of the set rather than in the corners the
/// matrix is defined over (`docs/fundamentals.md` §8). Representing it is what
/// lets the refusal say "valid but out of scope" rather than "malformed", the
/// same stance [Direction] takes.
enum HeyLength {
  lessThanHalf('lessThanHalf'),
  half('half'),
  betweenHalfAndFull('betweenHalfAndFull'),
  full('full');

  const HeyLength(this.key);

  /// The value as it appears in the external JSON.
  final String key;

  /// How many times each pair meets in the centre over this length.
  ///
  /// A half hey is four passes: the centres meet, everyone passes at the ends,
  /// the *other* pair meets in the centre, and everyone passes at the ends
  /// again. So each pair meets once. A full hey is that twice over, hence two
  /// meetings each. Only consulted for `half` and `full`: three passes are
  /// placed by their own rule, and `betweenHalfAndFull` is refused.
  int get centerMeetingsPerPair => this == HeyLength.full ? 2 : 1;

  static HeyLength? fromKey(String key) {
    for (final value in HeyLength.values) {
      if (value.key == key) return value;
    }
    return null;
  }
}

/// One hands four read as the line of four a hey weaves along.
typedef _HeyLine = ({DancerPair centers, DancerPair ends, bool sideStart});

/// `hey` — a reel of four, in which the dancers weave past each other without
/// taking hands (`docs/taxonomy.md`).
///
/// ## The permutation, derived
///
/// A hey for four is a **reel of four**, and a reel is not a sequence of pair
/// exchanges — composing four literal pair swaps gives the identity, which is
/// plainly wrong for a half hey. Each pass instead *advances* a dancer one
/// place along the line. Numbering the line `[end, centre, centre, end]` as
/// `[a, b, c, d]` and walking the four passes of a half hey:
///
/// 1. the centres `b, c` meet and pass    → `a c b d`
/// 2. each pair at the ends passes        → `c a d b`
/// 3. `a, d` — now the centres — pass     → `c d a b`
/// 4. each pair at the ends passes        → `d c b a`
///
/// The line ends **reversed**. Reversal maps position 1 ↔ 4 and 2 ↔ 3, so an
/// end lands on the other end and a centre on the other centre: **each pair
/// exchanges places within its own slot**, and nobody moves between the centre
/// and the ends. A full hey is that twice, which is the identity.
///
/// A hey that **opens on the side** ends the same way. Walking it from
/// `[a, b, c, d]` with the side passes first:
///
/// 1. each pair at the ends passes        → `b a d c`
/// 2. `a, d` — now the centres — pass     → `b d a c`
/// 3. each pair at the ends passes        → `d b c a`
/// 4. `b, c` pass in the centre           → `d c b a`
///
/// Reversed again, so the pair who meet first in the middle exchange, and so
/// does the other pair. The half-way point of a side-opening half hey is
/// therefore the one a centre-opening half hey reaches, with the centre pair
/// read from `pass2` *(user-ruled 2026-11-23)*.
///
/// Mapped onto the matrix, an across-the-set line of four runs
/// `west-outer, west-inner | east-inner, east-outer`. The two dancers standing
/// *inner* are whichever pair [pass1] names — that is the whole content of the
/// parameter — so they must be one on each side of the set. The remaining two
/// are the ends by construction, which is why [pass2] can only ever
/// corroborate.
///
/// The passes alternate between the centre and the sides. The centres meet
/// first; then, having crossed, each of them passes the end dancer who was
/// standing on the far side. So the second pass is a **side** pass, and it
/// pairs a centre dancer with an end dancer rather than naming the ends pair —
/// which is what [pass2] describes. (A centre pair who ricochet at that first
/// meeting go back uncrossed, and pass the end dancer on their own side.)
///
/// This is deliberately **state-dependent** rather than a fixed permutation.
/// From a Duple Improper start with `pass1: role2s` the Robins are diagonally
/// opposite, so the figure reads as the familiar same-role diagonal swap; had
/// the named pair been standing across a rank instead, the identical rule
/// yields a within-rank exchange. Hard-coding the Duple Improper answer would
/// have been wrong everywhere else in the set.
///
/// ## Ricochets
///
/// A ricochet is a *suppressed* centre meeting: the pair approach, bump, and
/// return the way they came instead of passing through. Re-walking the reel
/// with pass 1 suppressed gives `a b c d` → `d b c a` — the ends traded and the
/// centres did not — so suppressing a meeting is exactly "that pair does not
/// exchange". The flags are numbered by centre meeting, and *who* meets in the
/// centre alternates: [rico1] and [rico3] are the two meetings of whichever
/// pair meets in the centre **first**, [rico2] and [rico4] the other pair's.
///
/// The flags count centre meetings only, never side passes (user-ruled; the
/// exceptions are out of scope). That is what makes them survive a hey that
/// opens on the side: opening there moves the first centre meeting from pass 1
/// to pass 2, but it does not change how many centre meetings each pair has,
/// nor which pair has the first of them — in a side opening that pair is the
/// one [pass2] names, and this figure has already resolved it before the flags
/// are read.
///
/// Because an exchange is an involution, two unsuppressed meetings cancel. Each
/// pair therefore ends swapped exactly when it met an **odd** number of times,
/// which is why a plain full hey is the identity and why [rico3] and [rico4]
/// have nothing to refer to below a full hey — a half has only one meeting per
/// pair — and are refused rather than ignored.
final class HeyForFour extends Operation {
  const HeyForFour({
    this.pass1 = WhoSet.role2s,
    this.length = HeyLength.half,
    this.pass2,
    this.meetTarget,
    this.shoulder = Hand.right,
    this.dir = Direction.across,
    this.rico1 = false,
    this.rico2 = false,
    this.rico3 = false,
    this.rico4 = false,
  });

  /// The pair who begin in the centre, and so take the first centre meeting.
  final WhoSet pass1;

  /// How much of the weave is danced.
  final HeyLength length;

  /// The pair who make the **second** pass, which happens on the sides.
  ///
  /// Not the ends pair. The passes of a hey alternate between the centre and
  /// the sides, and [pass1] takes the first — so the second is danced on the
  /// sides, by a centre dancer and the end dancer standing where that centre
  /// dancer arrives. Core's `hey` MoveDef commented this parameter as "the ends
  /// pair" until #3199, but core's own Caller's Box dialect fills it from the *who* of the
  /// second pass code (`callersbox_figure_dialect.dart`, the `position == 2`
  /// branch), and the dialect is what actually populates the records this
  /// compiler reads.
  ///
  /// An **anchor**, on the [FormLongWaves] precedent: once [pass1] is resolved
  /// the side pairings follow from the geometry, so a stated [pass2] cannot
  /// select anybody. It is checked against the pairs the figure derived and
  /// reported through [WarningKind.anchorMismatch] when the two disagree.
  final WhoSet? pass2;

  /// Whom the dancers are to meet when the weave stops part way. Null on a
  /// half or full hey read from a record, where the taxonomy's `meetTarget`
  /// says only whom they end facing (v42) and moves nobody.
  ///
  /// It decides whether a [HeyLength.lessThanHalf] hey is danced: only
  /// `nextNeighbors` is, as three passes (user-ruled 2026-11-24 for Caller's
  /// Box's "Hey 1/2 (…); face N2"); any other target, such as a ContraDB "hey
  /// until partners meet", is refused. It has no further end-state effect.
  final WhoSet? meetTarget;

  /// Which shoulder passes. Styling; no positional effect, as for [PassBy].
  final Hand shoulder;

  /// The axis the line of four lies along: `across`, or a diagonal for a
  /// half or full hey without a ricochet ([_diagonalTrade], [_diagonalNoOp]).
  /// `along` is deferred.
  final Direction dir;

  /// The pair who meet in the centre first ricochet at that meeting.
  ///
  /// That is the [pass1] pair when the hey opens in the centre, and the [pass2]
  /// pair when it opens on the side.
  final bool rico1;

  /// The other pair ricochet at their first centre meeting.
  final bool rico2;

  /// The pair who met first ricochet at their second meeting (full hey only).
  final bool rico3;

  /// The other pair ricochet at their second centre meeting (full hey only).
  final bool rico4;

  @override
  String get name => 'hey';

  /// A diagonal hey names no dancers to choose the band phase by: it dances
  /// as the diagonal right and left through or as a no-op, whoever passes
  /// first, so its pass list must not move it to another phase or reach.
  @override
  Iterable<WhoSet?> get dancerSets => _isDiagonal ? const [] : [pass1];

  @override
  bool get progressionEligible => true;

  /// Whether the line of four lies on a diagonal, across two hands fours.
  bool get _isDiagonal =>
      dir == Direction.leftDiagonal || dir == Direction.rightDiagonal;

  bool get _ricochets => rico1 || rico2 || rico3 || rico4;

  /// The diagonal right and left through a diagonal **half** hey dances as
  /// *(user-ruled 2026-12-05, Hudson: "Diagonal half heys work like diagonal
  /// right and left throughs")*: each couple ends where that trade puts it.
  /// Null for any other hey. A ricochet on the diagonal stays deferred
  /// (agent's call).
  RightLeftThrough? get _diagonalTrade =>
      _isDiagonal && length == HeyLength.half && !_ricochets
      ? RightLeftThrough(dir: dir.key)
      : null;

  /// Whether this is a diagonal **full** hey, which leaves everyone where
  /// they started *(user-ruled 2026-12-05: "Diagonal full heys are (almost
  /// always) no-ops")*. Read as a no-op every time, without a ricochet: the
  /// agent's call, since the exceptions are not described.
  bool get _diagonalNoOp =>
      _isDiagonal && length == HeyLength.full && !_ricochets;

  /// A diagonal half hey reaches one hands four further, as the diagonal
  /// right and left through it dances as does.
  @override
  int get hands4Contribution =>
      _diagonalTrade?.hands4Contribution ?? super.hands4Contribution;

  /// A diagonal half hey is a Becket progression, as a diagonal right and
  /// left through is, and spends the same count when flagged.
  @override
  bool get isItsOwnProgression => _diagonalTrade != null;

  @override
  int get progressionsSpent => _diagonalTrade?.progressionsSpent ?? 1;

  @override
  OpError? checkPreconditions(Formation formation) {
    final trade = _diagonalTrade;
    if (trade != null) return trade.checkPreconditions(formation);
    if (_diagonalNoOp) return null;
    if (dir != Direction.across) {
      return OpError(
        ErrorKind.unsupportedParam,
        'hey supports dir:across, and on a diagonal a half or full hey '
        'without a ricochet; ${dir.key} ${length.key} is deferred',
      );
    }
    if (length == HeyLength.lessThanHalf &&
        (meetTarget != WhoSet.nextNeighbors || rico1 || rico2)) {
      return OpError(
        ErrorKind.unsupportedParam,
        'hey length:lessThanHalf is modelled only as three passes stopping '
        'to face the next neighbours (meetTarget:nextNeighbors), without a '
        'ricochet',
      );
    }
    if (length == HeyLength.betweenHalfAndFull) {
      return OpError(
        ErrorKind.unsupportedParam,
        'hey length:${length.key} stops the weave mid-pass, with dancers '
        'standing in the middle of the set rather than in the corners the '
        'matrix is defined over',
      );
    }
    if ((rico3 || rico4) && length != HeyLength.full) {
      return OpError(
        ErrorKind.unsupportedParam,
        'hey length:${length.key} gives each pair at most one centre '
        'meeting, so '
        '${rico3 ? 'rico3' : 'rico4'} names a meeting that never happens; only '
        'a full hey has a second one',
      );
    }
    return _lines(formation).errorOrNull;
  }

  /// Reads each hands four as a line of four, or explains why it cannot be.
  ///
  /// A hey's passes alternate between the centre and the sides, and `pass1`
  /// names the **first** one — which is usually, but not always, the centre.
  /// Which it is here is read off the floor rather than declared: a pair
  /// standing one on each side of the set can only meet in the middle, and a
  /// pair standing on the same side can only pass there. So when `pass1`
  /// resolves to one **spanning** pair the hey opens in the centre, and when it
  /// resolves to pairs that each stand on **one side** the hey opens with the
  /// two side passes danced at once, and the centre pass falls to `pass2`.
  ///
  /// In the side-opening case `pass2` stops being an anchor and becomes a
  /// genuine selector, because nothing else can say who meets in the middle —
  /// in a duple-improper set after an allemande that swaps a diagonal, *both*
  /// role pairs span. Per the anchor doctrine (`docs/implementation.md` §8) an
  /// absent `pass2` there is a refusal, never a guess.
  Result<List<_HeyLine>, OpError> _lines(Formation formation) {
    bool spans(DancerPair pair) =>
        formation.stateOf(pair.a).position.col !=
        formation.stateOf(pair.b).position.col;

    final lines = <_HeyLine>[];
    for (final band in handsFourBands(formation)) {
      final where = 'the hands four at rows ${band.topRow}-${band.bottomRow}';
      final opening = resolveWhoPairs(
        formation,
        pass1,
        topRow: band.topRow,
        bottomRow: band.bottomRow,
      );
      if (opening.isEmpty) {
        return Err<List<_HeyLine>, OpError>(
          OpError(
            ErrorKind.unresolvableDancerSet,
            'hey needs pass1 to name the pair or pairs who pass first, but '
            '${pass1.key} names nobody standing together in $where',
          ),
        );
      }

      final DancerPair middle;
      final bool sideStart;
      if (opening.length == 1 && spans(opening.single)) {
        middle = opening.single;
        sideStart = false;
      } else if (_coversBothSides(opening, spans)) {
        final centers = _resolveSideStartCenters(formation, band, spans, where);
        switch (centers) {
          case Err(:final error):
            return Err<List<_HeyLine>, OpError>(error);
          case Ok(:final value):
            middle = value;
            sideStart = true;
        }
      } else if (opening.length == 1) {
        return Err<List<_HeyLine>, OpError>(
          OpError(
            ErrorKind.unresolvableDancerSet,
            'hey needs the ${pass1.key} pair either one on each side of the '
            'set, to meet in the centre, or matched by a second pair on the '
            'far side, to pass on the sides; ${opening.single.a} and '
            '${opening.single.b} are standing in the same line in $where with '
            'nobody named opposite them',
          ),
        );
      } else {
        return Err<List<_HeyLine>, OpError>(
          OpError(
            ErrorKind.unresolvableDancerSet,
            'hey cannot tell where ${pass1.key} passes in $where: it names '
            '${opening.length} pairs, which is neither the one pair standing '
            'across the set that meets in the centre nor the two same-side '
            'pairs that pass on the sides',
          ),
        );
      }

      final rest = [
        for (final id in [
          ...formation.dancersInRow(band.topRow),
          ...formation.dancersInRow(band.bottomRow),
        ])
          if (id != middle.a && id != middle.b) id,
      ];
      if (rest.length != 2) {
        return Err<List<_HeyLine>, OpError>(
          OpError(
            ErrorKind.unresolvableDancerSet,
            'hey is a figure for four, but $where holds ${rest.length + 2} '
            'dancers, so there is no line of four to weave along',
          ),
        );
      }
      lines.add((
        centers: middle,
        ends: (a: rest.first, b: rest.last),
        sideStart: sideStart,
      ));
    }
    if (lines.isEmpty) {
      return Err<List<_HeyLine>, OpError>(
        const OpError(
          ErrorKind.unresolvableDancerSet,
          'hey found no complete hands four to weave in',
        ),
      );
    }
    return Ok<List<_HeyLine>, OpError>(lines);
  }

  /// Whether [opening] describes the side pass of a hey rather than a pass in
  /// the centre.
  ///
  /// A hey's side pass is danced on **both** sides at once, so the reading only
  /// holds when the named pairs account for the whole hands four: two pairs,
  /// neither of them spanning the set, between them covering all four dancers.
  /// One same-side pair names half a pass and leaves the other half unsaid,
  /// which is not enough to weave from.
  bool _coversBothSides(
    List<DancerPair> opening,
    bool Function(DancerPair) spans,
  ) {
    if (opening.length != 2) return false;
    if (opening.any(spans)) return false;
    final named = {
      for (final pair in opening) ...[pair.a, pair.b],
    };
    return named.length == 4;
  }

  /// Who meets in the centre when `pass1` named the side passes.
  Result<DancerPair, OpError> _resolveSideStartCenters(
    Formation formation,
    ({int topRow, int bottomRow}) band,
    bool Function(DancerPair) spans,
    String where,
  ) {
    final anchor = pass2;
    if (anchor == null) {
      return Err<DancerPair, OpError>(
        OpError(
          ErrorKind.unresolvableDancerSet,
          'hey opens with ${pass1.key} passing on the sides in $where, so the '
          'centre pass is the second one and nothing names it; pass2 is '
          'needed to say who meets in the middle',
        ),
      );
    }
    final candidates = resolveWhoPairs(
      formation,
      anchor,
      topRow: band.topRow,
      bottomRow: band.bottomRow,
    ).where(spans).toList();
    if (candidates.length != 1) {
      return Err<DancerPair, OpError>(
        OpError(
          ErrorKind.unresolvableDancerSet,
          'hey opens on the sides in $where, so pass2 must name the pair who '
          'meet in the centre, but ${anchor.key} names ${candidates.length} '
          'pairs standing across the set',
        ),
      );
    }
    return Ok<DancerPair, OpError>(candidates.single);
  }

  /// The two pairs who dance the second pass, which happens on the sides.
  ///
  /// Passing in the centre puts each of the centre dancers on the far side of
  /// the set, so each comes out beside the end dancer who was standing there.
  /// The side passes therefore cross the line: centre-west with end-east, and
  /// centre-east with end-west.
  ///
  /// A ricochet on that first meeting ([rico1]) sends each centre dancer back
  /// to the side they came from, so each passes the end dancer on their own
  /// side instead *(agent's call, 2026-12-02: "Ricochet hey (M ricochet;NL;…)"
  /// from a Duple Improper start, where the men's neighbours stand on their
  /// own side, was warned about as a misdescribed second pass)*.
  List<DancerPair> _sidePairs(Formation formation, _HeyLine line) {
    bool isWest(DancerId id) =>
        formation.stateOf(id).position.col < kColumnCount ~/ 2;

    final sameSide = isWest(line.ends.a) == isWest(line.centers.a);
    final forCenterA = sameSide == rico1 ? line.ends.a : line.ends.b;
    return [
      (a: line.centers.a, b: forCenterA),
      (
        a: line.centers.b,
        b: forCenterA == line.ends.a ? line.ends.b : line.ends.a,
      ),
    ];
  }

  @override
  Iterable<Warning> lint(Formation formation) {
    final anchor = pass2;
    // A diagonal hey's passes are not walked, so there is no pass to check.
    if (anchor == null || _isDiagonal) return const [];
    final lines = _lines(formation).valueOrNull;
    if (lines == null) return const [];
    for (final line in lines) {
      // In a side-opening hey `pass2` is what named these centres, so checking
      // it against the second pass would be checking it against itself.
      if (line.sideStart) continue;
      for (final pair in _sidePairs(formation, line)) {
        if (whoMatches(formation, pair.a, pair.b, anchor)) continue;
        return [
          Warning(
            WarningKind.anchorMismatch,
            detail:
                'hey says the second pass is danced by the ${anchor.key}, but '
                'with ${pass1.key} meeting first in the centre it falls to '
                '${pair.a} and ${pair.b} on the side, who are not. The hey '
                'still weaves as pass1 describes it; only the second pass is '
                'misdescribed',
          ),
        ];
      }
    }
    return const [];
  }

  /// Whether a pair ends exchanged, given how many of its centre meetings were
  /// ricocheted away.
  ///
  /// An exchange is an involution, so it is the **parity** of the meetings that
  /// actually happened that survives, not their count.
  bool _exchanges(List<bool> ricochets) {
    final met = length.centerMeetingsPerPair;
    var happened = 0;
    for (var i = 0; i < met; i++) {
      if (!ricochets[i]) happened++;
    }
    return happened.isOdd;
  }

  /// The first three passes of a hey and no more, stopping where the last
  /// pass would begin (user-ruled 2026-11-24: "Hey 1/2 …; face N2" stops
  /// before its last pass, facing the next neighbours). Numbering the line
  /// `a b c d`:
  ///
  /// - **opening in the centre**, three passes give `c d a b`: each centre
  ///   dancer ends in the place of the end dancer on the far side, and that
  ///   end dancer in the centre's;
  /// - **opening on the side**, they give `d b c a`: the pair who meet in the
  ///   centre exchange, and the other pair end where they started.
  ///
  /// Either way it is the half hey's `d c b a` without its last pass.
  void _threePasses(
    Formation formation,
    Map<DancerId, DancerState> changes,
    _HeyLine line,
  ) {
    if (line.sideStart) {
      _place(formation, changes, line.centers, exchange: true);
      _place(formation, changes, line.ends, exchange: false);
      return;
    }
    bool isWest(DancerId id) =>
        formation.stateOf(id).position.col < kColumnCount ~/ 2;
    for (final center in [line.centers.a, line.centers.b]) {
      final farEnd = isWest(line.ends.a) != isWest(center)
          ? line.ends.a
          : line.ends.b;
      _place(formation, changes, (a: center, b: farEnd), exchange: true);
    }
  }

  /// Places [pair], exchanged or not, and hands their facing to the next
  /// figure: a hey ends mid-flow, and what a dancer is looking at depends on
  /// what is called next (`docs/fundamentals.md` §6).
  void _place(
    Formation formation,
    Map<DancerId, DancerState> changes,
    DancerPair pair, {
    required bool exchange,
  }) {
    final stateA = formation.stateOf(pair.a);
    final stateB = formation.stateOf(pair.b);
    changes[pair.a] = stateA.copyWith(
      position: exchange ? stateB.position : stateA.position,
      facing: Facing.flexible,
    );
    changes[pair.b] = stateB.copyWith(
      position: exchange ? stateA.position : stateB.position,
      facing: Facing.flexible,
    );
  }

  /// The set this hey leaves read as **short waves**, and the pair, one per
  /// hands four, who stand as each wave's centre: the pair who made the last
  /// centre pass, or, for a hey that ends on the sides, the pair that last
  /// side pass brought into the inner places; `null` when no such reading
  /// exists. For the short-wave retry (`docs/fundamentals.md` §8.5.8), which
  /// steps each of those pairs in as the centre of a short wave.
  ///
  /// In the readings ending on a centre pass, the pair who meet in the centre
  /// last is the line's `ends` pair:
  /// in a centre-opening hey the centres meet on the first pass and the
  /// other pair on the third, and in a side-opening one the centres meet on
  /// the second pass and the other pair on the fourth.
  ///
  /// - A **half** hey that opens on the side ends on that centre pass, so the
  ///   set is the one [perform] leaves.
  /// - A **half** hey that opens in the centre ends on a side pass, but the
  ///   Caller's Box counts its half hey as three passes ("WR;PL;MR"), ending
  ///   in the centre *(Hudson's note on The Two Gypsies, 2026-11-25)*. The set
  ///   is the three-pass one [HeyLength.lessThanHalf] dances.
  /// - A **three-pass** hey that opens in the centre ends on its centre pass.
  /// - A **full** hey that opens on the side ends on a centre pass as well.
  /// - A **full** hey that opens in the centre ends on a side pass, and the
  ///   wave it leaves has the pair that pass brought into the inner places,
  ///   who would meet next, as its centres: "Ricochet hey (M ricochet;NL;…
  ///   ;NL)" then "Balance wave of four (NL,MR)" (Rick O'Shay's Hay) *(agent's
  ///   call, 2026-12-03)*. That pair is the line's `centers`, not its ends.
  ///
  /// Every other hey ends on the sides, and has no reading; neither does one
  /// this figure would refuse. A ricocheted meeting is walked as one, so a
  /// pair whose last meeting is a ricochet stands in the centre uncrossed
  /// ([_walk]) *(agent's calls, 2026-12-02)*.
  ({Formation state, List<DancerPair> centres})? shortWaveEnding(
    Formation formation,
  ) {
    // A diagonal hey is danced as a trade or a no-op, never walked across, so
    // it leaves no short waves.
    if (_isDiagonal) return null;
    if (checkPreconditions(formation) != null) return null;
    final lines = _lines(formation).valueOrNull;
    if (lines == null) return null;
    final sideStart = lines.first.sideStart;
    if (lines.any((line) => line.sideStart != sideStart)) return null;
    final passes = switch ((length, sideStart)) {
      (HeyLength.half, false) || (HeyLength.lessThanHalf, false) => 3,
      (HeyLength.half, true) => 4,
      (HeyLength.full, _) => 8,
      _ => null,
    };
    if (passes == null) return null;
    final changes = <DancerId, DancerState>{};
    final centres = <DancerPair>[];
    for (final line in lines) {
      final walked = _walk(formation, line, passes);
      changes.addAll(walked.changes);
      centres.add(walked.centres);
    }
    return (state: formation.withUpdates(changes), centres: centres);
  }

  /// [line] walked pass by pass for [passes] passes, opening in the centre
  /// or on the side as the line says: where each dancer stands, and the pair
  /// in the two inner places, who made the last pass if it was in the centre
  /// and are about to meet there if it was on the sides.
  ///
  /// The line is numbered `west-outer, west-inner | east-inner, east-outer`,
  /// each place standing in the cell of the dancer who started there. A
  /// centre pass trades the two inner places, unless that centre meeting is
  /// ricocheted, when the pair meet and go back the way they came; a side
  /// pass trades the two places on each side. The centre meetings are
  /// counted in order, so the ricochet flags fall on the first pair's first
  /// meeting (`rico1`), the other pair's first (`rico2`), and so on. A pair
  /// whose last meeting is a ricochet still stands in the inner places, as
  /// the centre of the wave, but on the side they came from *(agent's call,
  /// 2026-12-02; Hudson asked that ricochet heys be looked at rather than
  /// given no reading)*.
  ({Map<DancerId, DancerState> changes, DancerPair centres}) _walk(
    Formation formation,
    _HeyLine line,
    int passes,
  ) {
    bool isWest(DancerId id) =>
        formation.stateOf(id).position.col < kColumnCount ~/ 2;
    DancerId west(DancerPair pair) => isWest(pair.a) ? pair.a : pair.b;
    DancerId east(DancerPair pair) => isWest(pair.a) ? pair.b : pair.a;
    // A centre-opening hey has its centres inner; a side-opening one has
    // the pair who meet first in the centre outer.
    final outer = line.sideStart ? line.centers : line.ends;
    final inner = line.sideStart ? line.ends : line.centers;
    final places = [west(outer), west(inner), east(inner), east(outer)];
    final cells = [for (final id in places) formation.stateOf(id).position];
    final ricochets = [rico1, rico2, rico3, rico4];
    var meetings = 0;
    for (var pass = 0; pass < passes; pass++) {
      final centre = pass.isEven != line.sideStart;
      if (centre) {
        final ricochet = meetings < ricochets.length && ricochets[meetings];
        meetings++;
        if (ricochet) continue;
        final swap = places[1];
        places[1] = places[2];
        places[2] = swap;
      } else {
        for (final (a, b) in [(0, 1), (2, 3)]) {
          final swap = places[a];
          places[a] = places[b];
          places[b] = swap;
        }
      }
    }
    return (
      changes: {
        for (var place = 0; place < 4; place++)
          places[place]: formation
              .stateOf(places[place])
              .copyWith(position: cells[place], facing: Facing.flexible),
      },
      centres: (a: places[1], b: places[2]),
    );
  }

  @override
  Result<Formation, OpError> perform(Formation formation) {
    final trade = _diagonalTrade;
    if (trade != null) return trade.perform(formation);
    if (_diagonalNoOp) return Ok(formation);
    return _performAcross(formation);
  }

  Result<Formation, OpError> _performAcross(Formation formation) =>
      _lines(formation).map((lines) {
        final changes = <DancerId, DancerState>{};
        if (length == HeyLength.lessThanHalf) {
          for (final line in lines) {
            _threePasses(formation, changes, line);
          }
          return formation.withUpdates(changes);
        }
        for (final line in lines) {
          _place(
            formation,
            changes,
            line.centers,
            exchange: _exchanges([rico1, rico3]),
          );
          _place(
            formation,
            changes,
            line.ends,
            exchange: _exchanges([rico2, rico4]),
          );
        }
        return formation.withUpdates(changes);
      });

  @override
  bool operator ==(Object other) =>
      other is HeyForFour &&
      other.pass1 == pass1 &&
      other.length == length &&
      other.pass2 == pass2 &&
      other.meetTarget == meetTarget &&
      other.shoulder == shoulder &&
      other.dir == dir &&
      other.rico1 == rico1 &&
      other.rico2 == rico2 &&
      other.rico3 == rico3 &&
      other.rico4 == rico4;

  @override
  int get hashCode => Object.hash(
    name,
    pass1,
    length,
    pass2,
    meetTarget,
    shoulder,
    dir,
    rico1,
    rico2,
    rico3,
    rico4,
  );

  @override
  String toString() => 'hey(${pass1.key} first, ${length.key}, ${dir.key})';
}

/// `dolphin_hey` — a hey in which a couple (the `who` pair) travels as one
/// place in the line.
///
/// A full dolphin hey leaves everyone where they started *(user-ruled
/// 2026-12-05, Hudson: "a full dolphin hey is a no-op")*, and the taxonomy's
/// `dolphin_hey` has no length, so every one is read as full. Its `who`,
/// `whom` and `shoulder` decide who weaves where, not where anyone ends, so
/// they are not read *(agent's call: none moves anybody)*.
///
/// For a future half dolphin hey, should the taxonomy ever offer one as a
/// structured figure: "A half dolphin hey swaps the two dancers not
/// specified as the who pair" *(user-ruled 2026-12-05)*. Hudson asked for
/// that half of the ruling to be kept here and nothing built for it.
///
/// Not progression-eligible, as a figure that moves nobody cannot carry a
/// progression *(agent's call)*.
final class DolphinHey extends Operation {
  const DolphinHey();

  @override
  String get name => 'dolphin_hey';

  @override
  Result<Formation, OpError> perform(Formation formation) => Ok(formation);

  @override
  bool operator ==(Object other) => other is DolphinHey;

  @override
  int get hashCode => name.hashCode;
}
