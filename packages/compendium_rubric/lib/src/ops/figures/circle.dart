part of '../operation.dart';

/// `circle` — a clockwise or counter-clockwise rotation of the four dancers in
/// each hands four (`docs/taxonomy.md`).
///
/// The rotation runs over the corner ring `O = [(topRow,c0), (topRow,c4),
/// (botRow,c4), (botRow,c0)]` with `p = places mod 4`, so `places: 4` is a full
/// turn and therefore the identity.
///
/// **`turn: left` is clockwise and `turn: right` is counter-clockwise.** This
/// is the taxonomy's convention and it is the reverse of the naive reading.
final class Circle extends Operation {
  const Circle({
    required this.turn,
    required this.places,
    this.singleFile = false,
    this.eighths,
    this.among,
  });

  /// Which way the ring turns. See [CircleDirection] — `left` is clockwise.
  final CircleDirection turn;

  /// Position-steps around the ring. Effective rotation is `places mod 4`.
  final int places;

  /// The stated amount in eighths of a turn, when the source gave one that is
  /// not a whole number of places ("3/8" is 3): [places] is then that amount
  /// rounded to whole places. Read only from centre long waves, where the
  /// dancers in the centre stand half a place round the ring, so that an odd
  /// number of eighths lands everyone on a corner (`docs/fundamentals.md`
  /// §8.5.13); everywhere else the ring turns [places].
  final int? eighths;

  /// Whether the dancers circulate single-file rather than hand-in-hand.
  ///
  /// Styling only: the ring positions and the rotation rule are unchanged, so
  /// this never affects the end state.
  final bool singleFile;

  /// The neighbours this ring is danced with, when the source names them in
  /// a note on a figure that names no dancers ("[with N3, shadow S1]"): the
  /// Caller's Box bridge passes them as the Rubric-only param `among`. The
  /// ring is then danced in the grouping where they stand together, as a
  /// figure naming them is.
  final WhoSet? among;

  @override
  Iterable<WhoSet?> get dancerSets => [if (ringNotesActive) ?among];

  @override
  bool get keepsReachedPhase => ringNotesActive && among != null;

  @override
  String get name => 'circle';

  /// A circle of an odd number of eighths keeps centre long waves until it
  /// starts, so that it can count from where the dancers in the centre stand.
  @override
  bool keepsWaveOffsetsIn(Formation formation) =>
      _fromCentreWaves(formation) != null;

  /// The places the ring turns from where centre long waves settle, or `null`
  /// when this circle is not an odd number of eighths danced from them.
  ///
  /// Settling moves each centre dancer half a place round the ring. When that
  /// is the way the circle travels, the ring has half a place less to go than
  /// the stated amount; when it is the other way, half a place more. Every
  /// hands four must agree.
  int? _fromCentreWaves(Formation formation) {
    final half = eighths;
    if (half == null || half.isEven || !standsInCentreWaves(formation)) {
      return null;
    }
    final settled = normalizeWaveOffsets(formation);
    bool? forward;
    for (final band in handsFourBands(formation)) {
      for (final row in [band.topRow, band.bottomRow]) {
        for (final id in formation.dancersInRow(row)) {
          if (formation.stateOf(id).col != kCentreColumn) continue;
          final east = settled.stateOf(id).col > kCentreColumn;
          // Clockwise (`left`) carries the top row east and the bottom row west.
          final withLeft = (row == band.topRow) == east;
          final with_ = turn == CircleDirection.left ? withLeft : !withLeft;
          if (forward != null && forward != with_) return null;
          forward = with_;
        }
      }
    }
    if (forward == null) return null;
    return forward ? (half - 1) ~/ 2 : (half + 1) ~/ 2;
  }

  @override
  Result<Formation, OpError> perform(Formation formation) {
    final fromCentre = _fromCentreWaves(formation);
    if (fromCentre != null) {
      final settled = normalizeWaveOffsets(formation);
      return Ok(
        loosenBandFacing(
          rotateHandsFourRings(settled, steps: turn.ringSign * fromCentre),
        ),
      );
    }
    final steps = turn.ringSign * places;
    final rotated = rotateHandsFourRings(formation, steps: steps);
    // A full turn is the identity (taxonomy: `places mod 4`), and an identity
    // leaves nobody anywhere new, so it leaves no facing to resolve either.
    return Ok(steps % 4 == 0 ? rotated : loosenBandFacing(rotated));
  }

  @override
  bool operator ==(Object other) =>
      other is Circle &&
      other.turn == turn &&
      other.places == places &&
      other.singleFile == singleFile &&
      other.eighths == eighths &&
      other.among == among;

  @override
  int get hashCode =>
      Object.hash(name, turn, places, singleFile, eighths, among);

  @override
  String toString() => 'circle(${turn.key}, $places)';
}

/// Whether every complete hands four in [formation] stands in a centre long
/// wave (§8.5.5): each of its two rows holds one dancer on a side column and
/// one in the centre column, the two side dancers on opposite sides; and
/// there is at least one such hands four.
bool standsInCentreWaves(Formation formation) {
  var any = false;
  for (final band in handsFourBands(formation)) {
    final rows = [
      for (final row in [band.topRow, band.bottomRow])
        [
          for (final id in formation.dancersInRow(row))
            formation.stateOf(id).col,
        ]..sort(),
    ];
    if (rows[0].length + rows[1].length != 4) continue;
    const last = kColumnCount - 1;
    final top = rows[0].join(',');
    final bottom = rows[1].join(',');
    final isWave =
        (top == '0,$kCentreColumn' && bottom == '$kCentreColumn,$last') ||
        (top == '$kCentreColumn,$last' && bottom == '0,$kCentreColumn');
    if (!isWave) return false;
    any = true;
  }
  return any;
}
