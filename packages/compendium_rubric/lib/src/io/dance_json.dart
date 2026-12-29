import 'dart:convert';

import 'package:compendium_core/compendium_core.dart'
    show
        balanceFormations,
        contraTaxonomy,
        forwardAndBackFormations,
        halfPlaceValue,
        mirrorCenterParam,
        mirrorSide;
import 'package:meta/meta.dart';

import '../domain/formation_type.dart';
import '../engine/compiler.dart';
import '../engine/invocation.dart';
import '../engine/result.dart';
import '../engine/success_criterion.dart';
import '../ops/diagnostics.dart';
import '../ops/operation.dart';
import '../ops/params.dart';
import '../ops/transforms.dart' show rotationAmountOf;

/// A dance record could not be turned into a [Dance].
///
/// Deliberately **not** an [OpError]: those describe a dance whose figures
/// refuse to run, which is a fact about the choreography. This describes a
/// record the compiler cannot even read, which is a fact about the input. The
/// two are reported through different channels so a caller never has to guess
/// which kind of problem it is looking at.
@immutable
class DanceParseError {
  const DanceParseError(this.message, {this.path = '', this.deferred = false});

  /// What went wrong.
  final String message;

  /// Where in the record, in dotted JSON-path form (`figures[2].params.who`).
  final String path;

  /// Whether the record is fine and **this compiler** is the thing missing.
  ///
  /// Set only where the reason is "not modelled yet" — an unimplemented move,
  /// or a vocabulary value with no reading here. A malformed record is not
  /// deferred, and neither is an unmodelled *progression* tier, which is a
  /// property of the dance rather than of any figure in it. The distinction is
  /// what lets a corpus report separate the backlog from the defects
  /// (`CorpusReport.inScope`).
  final bool deferred;

  @override
  bool operator ==(Object other) =>
      other is DanceParseError &&
      other.message == message &&
      other.path == path &&
      other.deferred == deferred;

  @override
  int get hashCode => Object.hash(message, path, deferred);

  @override
  String toString() => path.isEmpty ? message : '$path: $message';
}

/// Thrown internally to unwind out of a nested read; never escapes [parseDance].
class _ParseFailure implements Exception {
  _ParseFailure(this.error);
  final DanceParseError error;
}

/// Typed, forgiving access to one figure's `params` object.
///
/// **Unknown keys are ignored by design.** The dance schema is owned upstream
/// and gains fields over time; a record that carries a parameter we have not
/// modelled yet is still a record we can compile, so reading is by lookup
/// rather than by exhaustive destructuring. Missing keys fall back to the
/// taxonomy's documented defaults — real records omit anything they leave at
/// its default (no `where` on a swing, no `dir` on a plain chain).
///
/// What is *not* forgiven is a key present with the wrong type or an
/// unrecognized value: that is a malformed record, and guessing at it would
/// silently compile a different dance than the one written down.
class _Params {
  _Params(this._raw, this._path);

  final Map<String, Object?> _raw;
  final String _path;

  Never _fail(String key, String message, {bool deferred = false}) =>
      throw _ParseFailure(
        DanceParseError(message, path: '$_path.$key', deferred: deferred),
      );

  /// The upstream sentinel meaning "the source states nothing here".
  ///
  /// Treated as **absent**: the parameter falls back to its documented
  /// default. That is right for a param whose taxonomy default *is* the
  /// sentinel, which is nearly all of them. It is wrong for one that admits the
  /// sentinel but keeps a concrete default — since taxonomy v39,
  /// `circle.places` and `star.places`, and `promenade.direction` — because
  /// there omitting means the default and stating `unspecified` means none was
  /// given. Those are handled per figure ([_statedPlaces], [_buildPromenade]),
  /// and
  /// `core_taxonomy_alignment_test.dart` fails when upstream adds another.
  static const String _unspecified = 'unspecified';

  /// The value under the first authored key, so canonical spellings win even
  /// when they explicitly state `unspecified`.
  Object? _first(List<String> keys) {
    final value = _raw[_blameKey(keys)];
    return value == _unspecified ? null : value;
  }

  /// Which of [keys] the author actually wrote, falling back to the first.
  ///
  /// A refusal has to point at the spelling on the page. Reporting the first
  /// accepted alias regardless sends the reader to a key their file does not
  /// contain — the one case where a parse error makes the problem harder to
  /// find than no error would have. When nothing is stated the first alias is
  /// the only honest answer: there is no written key to name, and that is the
  /// one the taxonomy documents.
  String _blameKey(List<String> keys) {
    for (final key in keys) {
      if (_raw.containsKey(key)) return key;
    }
    return keys.first;
  }

  String? optionalString(List<String> keys) {
    final value = _first(keys);
    if (value == null) return null;
    if (value is! String) {
      _fail(_blameKey(keys), 'expected a string, got $value');
    }
    return value;
  }

  int? optionalInt(List<String> keys) =>
      _first(keys) == null ? null : intOr(keys, 0);

  int intOr(List<String> keys, int fallback) {
    final value = _first(keys);
    if (value == null) return fallback;
    if (value is int) return value;
    if (value is num && value == value.roundToDouble()) return value.toInt();
    _fail(_blameKey(keys), 'expected a whole number, got $value');
  }

  double numberOr(List<String> keys, double fallback) {
    final value = _first(keys);
    if (value == null) return fallback;
    if (value is num) return value.toDouble();
    _fail(_blameKey(keys), 'expected a number, got $value');
  }

  bool boolOr(List<String> keys, bool fallback) {
    final value = _first(keys);
    if (value == null) return fallback;
    if (value is! bool) {
      _fail(_blameKey(keys), 'expected true or false, got $value');
    }
    return value;
  }

  /// Resolves an enum-like parameter through [lookup], falling back to
  /// [fallback] when absent.
  T enumOr<T>(List<String> keys, T? Function(String) lookup, T fallback) {
    final raw = optionalString(keys);
    if (raw == null) return fallback;
    final value = lookup(raw);
    if (value == null) {
      _fail(_blameKey(keys), 'unrecognized value "$raw"', deferred: true);
    }
    return value;
  }

  /// Resolves an enum-like parameter that has **no** default.
  ///
  /// A handful of parameters default to the `unspecified` sentinel upstream —
  /// `gate`'s whole signature, `balance.hand`, `courtesy_turn.whom`. For those,
  /// "absent" is a distinct state from any value in the vocabulary, and
  /// collapsing it into one would assert something the source never said.
  T? optionalEnum<T>(List<String> keys, T? Function(String) lookup) {
    final raw = optionalString(keys);
    if (raw == null) return null;
    final value = lookup(raw);
    if (value == null) {
      _fail(_blameKey(keys), 'unrecognized value "$raw"', deferred: true);
    }
    return value;
  }

  /// [optionalEnum] of [WhoSet], for a slot that cannot name `shadows` yet.
  ///
  /// A figure naming shadows is danced in the band phase where they stand
  /// together, chosen from [Operation.dancerSets]. That is right for a slot
  /// naming the dancers you are with during the figure, and wrong for the rest:
  ///
  /// - `hey.pass2` and `meetTarget` (read on a partial hey only), and
  ///   `form_long_waves.who` and `whom`, are
  ///   outside `dancerSets`, so they are resolved in whatever phase the figure
  ///   was handed, or (`form_long_waves`) by membership with no phase check.
  /// - `courtesy_turn.endFacing` is in `dancerSets` but names whom you face
  ///   *after* the figure, so it would choose the phase from the wrong dancers.
  ///
  /// `shadows` in those slots is deferred rather than read in the wrong place.
  /// *(Agent's call, 2026-11-22.)*
  WhoSet? optionalWhoBesidesShadows(List<String> keys) {
    final who = optionalEnum(keys, WhoSet.fromKey);
    if (who == WhoSet.shadows) {
      _fail(
        _blameKey(keys),
        'shadows is deferred here: this slot does not choose the band phase',
        deferred: true,
      );
    }
    return who;
  }

  /// [enumOr] of [WhoSet], for a slot that cannot name `shadows` yet; see
  /// [optionalWhoBesidesShadows].
  WhoSet whoBesidesShadowsOr(List<String> keys, WhoSet fallback) =>
      optionalWhoBesidesShadows(keys) ?? fallback;

  /// A number with no default, for the same reason as [optionalEnum].
  double? optionalNumber(List<String> keys) {
    final value = _first(keys);
    if (value == null) return null;
    if (value is num) return value.toDouble();
    _fail(_blameKey(keys), 'expected a number, got $value');
  }
}

/// Builds one figure from its `params` object.
typedef _FigureBuilder = Operation Function(_Params params);

/// The count of a `circle` or `star`, which since taxonomy v39 a dance may
/// leave explicitly unstated.
///
/// Omitted, `places` means the taxonomy default; stated as `unspecified`, it
/// means the source gave no count, and the taxonomy keeps those apart on
/// purpose. A ring's landing depends on nothing else, so guessing the default
/// would answer for a dance the record does not describe: the figure is
/// deferred instead. No importer writes the sentinel today.
int _statedPlaces(_Params p, String move, int fallback) {
  if (p._raw['places'] == _Params._unspecified) {
    p._fail(
      'places',
      '$move with an unstated number of places is deferred',
      deferred: true,
    );
  }
  return p.intOr(['places'], fallback);
}

/// The name → constructor registry (`docs/architecture.md` §9).
///
/// The single boundary between the external record's `move` string and the
/// typed, sealed [Operation] hierarchy. Everything past this map is typed; the
/// pure core never sees a raw map.
///
/// A move that is not in this table is a figure the compiler has not built yet.
/// That is reported rather than skipped: silently dropping a figure would
/// change the dance and then cheerfully compare it against the oracle.
const Map<String, _FigureBuilder> _registry = {
  'allemande': _buildAllemande,
  'arch_and_dive': _buildArchAndDive,
  'balance': _buildBalance,
  'balance_the_ring': _buildBalanceTheRing,
  'box_circulate': _buildBoxCirculate,
  'box_the_gnat': _buildBoxTheGnat,
  'butterfly_whirl': _buildButterflyWhirl,
  'california_twirl': _buildCaliforniaTwirl,
  'cast': _buildCast,
  'chain': _buildChain,
  'circle': _buildCircle,
  'circular_hey': _buildCircularHey,
  'contra_corners': _buildContraCorners,
  'courtesy_turn': _buildCourtesyTurn,
  'cross_trails': _buildCrossTrails,
  'dolphin_hey': _buildDolphinHey,
  'do_si_do': _buildDoSiDo,
  'down_the_hall': _buildDownTheHall,
  'ecd_clap': _buildEnglishClap,
  'ecd_honor': _buildEnglishHonor,
  'ecd_set': _buildEnglishSet,
  'ecd_siding': _buildEnglishSiding,
  'ecd_turn_single': _buildEnglishTurnSingle,
  'facing_star': _buildFacingStar,
  'figure_8': _buildFigureEight,
  'form_a_long_wave': _buildFormALongWave,
  'form_long_waves': _buildFormLongWaves,
  'form_short_waves': _buildFormShortWaves,
  'forward_and_back': _buildForwardAndBack,
  'gate': _buildGate,
  'give_and_take': _buildGiveAndTake,
  'hey': _buildHey,
  'mad_robin': _buildMadRobin,
  'meanwhile': _buildMeanwhile,
  'modifier': _buildModifier,
  'orbit': _buildOrbit,
  'pass_the_ocean': _buildPassTheOcean,
  'pass_through': _buildPassThrough,
  'petronella': _buildPetronella,
  'poussette': _buildPoussette,
  'promenade': _buildPromenade,
  'revolving_door': _buildRevolvingDoor,
  'pull_by': _buildPullBy,
  'right_left_through': _buildRightLeftThrough,
  'roll_away': _buildRollAway,
  'rory_o_more': _buildRoryOMore,
  'shoulder_round': _buildShoulderRound,
  'slice': _buildSlice,
  'sequence': _buildSequence,
  'shift': _buildShift,
  'slide_along_set': _buildSlideAlongSet,
  'square_through': _buildSquareThrough,
  'stand_still': _buildStandStill,
  'star': _buildStar,
  'star_promenade': _buildStarPromenade,
  'star_through': _buildStarThrough,
  'swing': _buildSwing,
  'turn_alone': _buildTurnAlone,
  'turn_as_couples': _buildTurnAsCouples,
  'two_hand_turn': _buildTwoHandTurn,
  'up_the_hall': _buildUpTheHall,
  'zig_zag': _buildZigZag,
};

/// The figures this compiler can build, for diagnostics.
/// Every move this compiler can parse, including the aliases it resolves.
///
/// Aliases are `compendium_core`'s vocabulary, not ours: they are listed here
/// because a record may name one, and refusing it would reject a dance we can
/// in fact compile.
List<String> get supportedMoves => <String>{
  ..._registry.keys,
  for (final entry in contraTaxonomy.aliases.entries)
    if (_registry.containsKey(entry.value.targetMove)) entry.key,
}.toList()..sort();

/// Taxonomy v41 (#3022) lets a circle or star name who does it. This compiler
/// turns the whole ring, so any other set is deferred: ignoring it would
/// compile everyone's figure for a record that says only some do it.
void _deferStatedWho(_Params p, String move) {
  if (p.optionalString(['who']) case final who? when who != 'everyone') {
    p._fail('who', 'a $move by $who is deferred', deferred: true);
  }
}

Operation _buildCircle(_Params p) {
  _deferStatedWho(p, 'circle');
  return Circle(
    // `turn` here is a **direction** — one of its three taxonomy meanings.
    turn: p.enumOr(
      ['direction', 'turn'],
      CircleDirection.fromKey,
      CircleDirection.left,
    ),
    // Taxonomy v38 moved the omitted count from 4 to 3; v39 lets a dance state
    // `unspecified`, which is not the same as omitting it (see [_statedPlaces]).
    places: _statedPlaces(p, 'circle', 3),
    singleFile: p.boolOr(['singleFile'], false),
    eighths: p.optionalInt(['eighths']),
  );
}

Operation _buildStar(_Params p) {
  _deferStatedWho(p, 'star');
  return Star(
    // Taxonomy v38: an omitted hand is the left.
    hand: p.enumOr(['hand'], Hand.fromKey, Hand.left),
    places: _statedPlaces(p, 'star', 4),
    // Upstream spells "no stated grip" as the choice `none`; we carry it as an
    // absent value, since grip has no end-state effect either way.
    grip: switch (p.optionalString(['grip'])) {
      null || 'none' => null,
      final String grip => grip,
    },
  );
}

Operation _buildPetronella(_Params p) {
  // Taxonomy v41 gave the petronella the ECD petronella's shape: who turns,
  // as a pair (`twoPerson`) or the ring, how many places and which way. The
  // whole ring is danced any distance either way; a pair turning about each
  // other, or a petronella by part of the ring, is deferred rather than
  // compared at the wrong landing.
  if (p.boolOr(['twoPerson'], false)) {
    p._fail('twoPerson', 'a two-person petronella is deferred', deferred: true);
  }
  if (p.optionalString(['who']) case final who? when who != 'everyone') {
    p._fail('who', 'a petronella by $who is deferred', deferred: true);
  }
  final places = p.intOr(['places'], 1);
  if (places < 1) {
    p._fail('places', 'a petronella of $places places', deferred: true);
  }
  return Petronella(
    balance: p.boolOr(['balance'], true),
    places: places,
    direction: p.enumOr(
      ['direction'],
      CircleDirection.fromKey,
      CircleDirection.right,
    ),
  );
}

Operation _buildSwing(_Params p) => Swing(
  who: p.enumOr(['who'], WhoSet.fromWhoKey, WhoSet.partners),
  // `where` is ours, not upstream's — no record carries it, so it always takes
  // this default. Kept readable so a hand-written fixture can still set it.
  where: p.enumOr(['where'], SwingWhere.fromKey, SwingWhere.sides),
  // Upstream spells the finishing facing `endFacing`, deliberately distinct
  // from `gate`'s `face`; our own taxonomy calls it `face`. Both are read,
  // canonical spelling first.
  face: p.enumOr(
    ['endFacing', 'face'],
    FaceDirection.fromKey,
    FaceDirection.towardSet,
  ),
  prefix: p.optionalString(['prefix']) ?? 'none',
);

Operation _buildDoSiDo(_Params p) => _mirrorable(
  p,
  'shoulder',
  DoSiDo(
    who: p.enumOr(['who'], WhoSet.fromWhoKey, WhoSet.neighbors),
    // `travel` is the v35 spelling; both earlier spellings remain readable.
    circling: p.numberOr(['travel', 'turn', 'circling'], 1),
    shoulder: _sideOr(p, 'shoulder') ?? Hand.right,
  ),
);

/// Whether the figure is a mirror (taxonomy v41): its [side] param holds
/// [mirrorSide] in place of a hand, a shoulder or a direction.
bool _isMirror(_Params p, String side) => p._raw[side] == mirrorSide;

/// The hand or shoulder at [side], right when unstated, or `null` for a
/// mirror.
Hand? _sideOr(_Params p, String side) =>
    _isMirror(p, side) ? null : p.enumOr([side], Hand.fromKey, Hand.right);

/// [turn], or its [MirrorTurn] when the param [side] says it is a mirror.
///
/// Core stores the [mirrorCenterParam] only on a mirror, so it is read only
/// there. A center of `firstCorners` or `secondCorners` is deferred, since
/// this package has no such set; so is a mirror allemande by one role with
/// the next or previous neighbours' role, which no pair of a hands four
/// dances. *(Agent's calls.)*
Operation _mirrorable(_Params p, String side, Operation turn) {
  if (!_isMirror(p, side)) return turn;
  if (turn case Allemande(amongNeighbours: _?)) {
    p._fail(
      'who',
      'a mirror allemande one hands four over is deferred',
      deferred: true,
    );
  }
  return MirrorTurn(
    turn,
    center: p.optionalEnum([mirrorCenterParam], WhoSet.fromKey),
  );
}

/// A `direction` stated as `unspecified` is deferred rather than read as its
/// `counterclockwise` default (the v39 rule that
/// `core_taxonomy_alignment_test.dart` enforces).
///
/// The wheel's sense has no positional effect across, so reading it would land
/// the same. The editor can write the sentinel with `where: across`: it clears
/// `direction` when `where` moves to `in`/`out`/`up`/`down`, and does not
/// restore it when `where` comes back. *(Agent's call, unratified; the
/// alternative was the exemption the alignment test gives `mad_robin.who`.)*
///
/// An omitted `where` reads as the `across` default here, as the taxonomy says.
/// The Caller's Box path stops its own where-less promenades before they reach
/// this parser and reports them as an import problem (`callersbox_source.dart`),
/// because in that source alone they are never a promenade across.
Operation _buildPromenade(_Params p) {
  // Canonical spellings first, then the legacy v34 ones (`docs/taxonomy.md`,
  // "Legacy `turn`").
  const rotationKeys = ['direction', 'turn'];
  final rotationKey = p._blameKey(rotationKeys);
  if (p._raw[rotationKey] == _Params._unspecified) {
    p._fail(
      rotationKey,
      'a promenade with its rotation stated unspecified is deferred',
      deferred: true,
    );
  }
  return Promenade(
    who: p.enumOr(['who'], WhoSet.fromWhoKey, WhoSet.partners),
    where: p.optionalString(['where', 'dir']) ?? 'across',
    direction: p.enumOr(
      rotationKeys,
      SpinDirection.fromKey,
      SpinDirection.counterclockwise,
    ),
    singleFile: p.boolOr(['singleFile'], false),
    destination: p.optionalEnum(['destination'], WhoSet.fromKey),
  );
}

Operation _buildRightLeftThrough(_Params p) => RightLeftThrough(
  // The diagonals take the same spellings `chain` accepts.
  dir: switch (p.optionalString(['where', 'dir'])) {
    null => 'across',
    final raw => ChainDirection.fromKey(raw)?.key ?? raw,
  },
);

Operation _buildChain(_Params p) {
  final who = p.enumOr(['who'], WhoSet.fromWhoKey, WhoSet.role2s);
  return Chain(
    who: who,
    // Upstream defaults this to the `unspecified` sentinel, so it very often
    // arrives unstated. The hand sets the side the courtesy turn ends on, so
    // an unstated one is read as the role implies, as the core import does
    // (`chainHandForWho`): larks chain by the left, robins by the right.
    hand:
        p.optionalEnum(['hand'], Hand.fromKey) ??
        (who == WhoSet.role1s ? Hand.left : Hand.right),
    dir: p.enumOr(
      ['where', 'dir'],
      ChainDirection.fromKey,
      ChainDirection.across,
    ),
  );
}

Operation _buildStandStill(_Params p) =>
    StandStill(beats: p.intOr(['beats'], 8));

Operation _buildEnglishClap(_Params p) => const EnglishInPlace('ecd_clap');

Operation _buildEnglishHonor(_Params p) => const EnglishInPlace('ecd_honor');

Operation _buildEnglishSet(_Params p) {
  // A set forward closes the distance to the dancer set to, so it does not
  // end where it began; one along or across the set does.
  final where = p.optionalString(['where']);
  if (where != null && where != 'along' && where != 'across') {
    p._fail('where', 'a set moving $where is deferred', deferred: true);
  }
  return const EnglishInPlace('ecd_set');
}

Operation _buildEnglishSiding(_Params p) {
  _deferMovingEnglishEnding(p, 'siding');
  return const EnglishInPlace('ecd_siding');
}

Operation _buildEnglishTurnSingle(_Params p) {
  _deferMovingEnglishEnding(p, 'a turn single');
  return const EnglishInPlace('ecd_turn_single');
}

/// Defers a [figure] that states an ending other than the place and facing it
/// began in. `place` is the stated ending that changes nothing;
/// `originalPlaces` is deferred with the rest, because it can mean where the
/// dance started.
void _deferMovingEnglishEnding(_Params p, String figure) {
  final destination = p.optionalString(['destination']);
  if (destination != null && destination != 'place') {
    p._fail(
      'destination',
      '$figure ending at $destination is deferred',
      deferred: true,
    );
  }
  final endFacing = p.optionalString(['endFacing']);
  if (endFacing != null) {
    p._fail(
      'endFacing',
      '$figure with a stated ending facing ($endFacing) is deferred',
      deferred: true,
    );
  }
}

Operation _buildHey(_Params p) {
  final dir = p.enumOr(['where', 'dir'], Direction.fromKey, Direction.across);
  // A diagonal hey dances as a trade or a no-op and walks no passes, so its
  // anchor chooses nothing and `shadows` there is read, not deferred.
  final pass2 = dir == Direction.across
      ? p.optionalWhoBesidesShadows(['pass2'])
      : p.optionalEnum(['pass2'], WhoSet.fromKey);
  final length = p.enumOr(['length'], HeyLength.fromKey, HeyLength.half);
  return HeyForFour(
    pass1: p.enumOr(['pass1'], WhoSet.fromKey, WhoSet.role2s),
    length: length,
    // Both of these arrive as the `unspecified` sentinel far more often than
    // not, which `_Params` already reads as absent. `pass2` is an anchor and
    // `meetTarget` only decides whether a lessThanHalf hey is danced, so
    // neither selects anybody.
    pass2: pass2,
    // On a half or full hey (taxonomy v42) the target is only whom the dancers
    // end facing: every pass is danced and they land the same whoever it is,
    // so it is not read, and a target this compiler has no set for (shadows,
    // fifth neighbors) does not stop the hey.
    meetTarget: length == HeyLength.half || length == HeyLength.full
        ? null
        : p.optionalWhoBesidesShadows(['meetTarget']),
    shoulder: p.enumOr(['shoulder'], Hand.fromKey, Hand.right),
    dir: dir,
    rico1: p.boolOr(['rico1'], false),
    rico2: p.boolOr(['rico2'], false),
    rico3: p.boolOr(['rico3'], false),
    rico4: p.boolOr(['rico4'], false),
  );
}

// --- Turns -----------------------------------------------------------------

Operation _buildAllemande(_Params p) => _mirrorable(
  p,
  'hand',
  Allemande(
    amongNeighbours: switch (p.optionalString(['who'])) {
      'nextRole1s' || 'nextRole2s' => 1,
      'prevRole1s' || 'prevRole2s' => -1,
      _ => null,
    },
    who: p.enumOr(['who'], WhoSet.fromWhoKey, WhoSet.neighbors),
    hand: _sideOr(p, 'hand') ?? Hand.right,
    // Taxonomy v38: an omitted travel is once and a half.
    turn: p.numberOr(['travel', 'turn'], 1.5),
  ),
);

Operation _buildTwoHandTurn(_Params p) => TwoHandTurn(
  who: p.enumOr(['who'], WhoSet.fromWhoKey, WhoSet.partners),
  turn: p.numberOr(['travel', 'turn'], 1),
);

Operation _buildShoulderRound(_Params p) => _mirrorable(
  p,
  'shoulder',
  ShoulderRound(
    who: p.enumOr(['who'], WhoSet.fromWhoKey, WhoSet.neighbors),
    shoulder: _sideOr(p, 'shoulder') ?? Hand.right,
    turn: p.numberOr(['travel', 'turn'], 1),
  ),
);

Operation _buildMadRobin(_Params p) => _mirrorable(
  p,
  'direction',
  MadRobin(
    who: p.enumOr(['who'], WhoSet.fromWhoKey, WhoSet.role2s),
    turn: p.numberOr(['travel', 'turn'], 1),
    direction: _isMirror(p, 'direction')
        ? null
        : p.optionalEnum(['direction'], SpinDirection.fromKey),
    whom: p.optionalEnum(['whom'], WhoSet.fromKey),
  ),
);

Operation _buildOrbit(_Params p) => Orbit(
  // Taxonomy v38: `ones` -> `role1s`.
  who: p.enumOr(['who'], WhoSet.fromWhoKey, WhoSet.role1s),
  turn: p.enumOr(
    ['direction', 'turn'],
    SpinDirection.fromKey,
    SpinDirection.clockwise,
  ),
  amount: p.numberOr(['travel', 'amount'], 0.5),
);

/// The centres the core's `center` spelling is read for.
const Set<String> _roleCentre = {'role1s', 'role2s'};

/// Since taxonomy v41 (#2789) `who` may be stated as `unspecified`: a ContraDB
/// import names the dancers in the centre, never whom they pick up, and a
/// star promenade read with no subject (typed, or from The Caller's Box) names
/// no pick-up either. Omitted, `who` means the `role1s` default. Stated as
/// `unspecified`, it is read as that default at a half or whole turn, where
/// the pick-up places no one ([StarPromenade.who]); at an odd quarter it
/// decides who stands where in the centre line, so the figure is deferred
/// rather than guessed (as [_statedPlaces] does). The
/// centre is read from this package's own `centre`/`centreHand`, else from the
/// core's `center`/`centerHand` when it names a role: a centre of corners or
/// couples was never read before v41, and is still ignored rather than refused.
Operation _buildStarPromenade(_Params p) {
  final turn = p.numberOr(['travel', 'turn'], 0.5);
  if (p._raw['who'] == _Params._unspecified &&
      rotationAmountOf(turn).landsInWave) {
    p._fail(
      'who',
      'star_promenade at a quarter with no stated pick-up is deferred',
      deferred: true,
    );
  }
  return StarPromenade(
    who: p.enumOr(['who'], WhoSet.fromWhoKey, WhoSet.role1s),
    turn: turn,
    centre: p._raw.containsKey('centre')
        ? p.optionalEnum(['centre'], WhoSet.fromWhoKey)
        : _roleCentre.contains(p._raw['center'])
        ? p.optionalEnum(['center'], WhoSet.fromWhoKey)
        : null,
    centreHand: p._raw.containsKey('centreHand')
        ? p.optionalEnum(['centreHand'], Hand.fromKey)
        : _roleCentre.contains(p._raw['center'])
        ? p.optionalEnum(['centerHand'], Hand.fromKey)
        : null,
  );
}

// Taxonomy default `twos` (the arch couple).
Operation _buildArchAndDive(_Params p) =>
    ArchAndDive(who: p.enumOr(['who'], WhoSet.fromWhoKey, WhoSet.twos));

Operation _buildContraCorners(_Params p) {
  // Taxonomy v41's `fraction` (stored only while half, #2847). The ruled
  // landing is a full contra corners'; dancing a half as one would compare
  // the wrong landing against the oracle, so it is deferred instead, as a
  // double figure 8 is. `full` is the default and dances as before.
  if (p.optionalString(['fraction']) case final fraction?
      when fraction != 'full') {
    p._fail(
      'fraction',
      'a $fraction contra_corners is deferred',
      deferred: true,
    );
  }
  return ContraCorners(
    who: p.enumOr(['who'], WhoSet.fromWhoKey, WhoSet.ones),
    custom: p.optionalString(['custom']) ?? '',
  );
}

// Taxonomy v20: both default to `unspecified`, which this parser reads as
// absent, so an unstated pair or sense is carried as null.
Operation _buildButterflyWhirl(_Params p) => ButterflyWhirl(
  who: p.optionalEnum(['who'], WhoSet.fromWhoKey),
  direction: p.optionalEnum(['direction'], SpinDirection.fromKey),
);

Operation _buildRevolvingDoor(_Params p) => RevolvingDoor(
  who: p.enumOr(['who'], WhoSet.fromWhoKey, WhoSet.role2s),
  hand: p.enumOr(['hand'], Hand.fromKey, Hand.right),
  whom: p.enumOr(['whom'], WhoSet.fromKey, WhoSet.partners),
);

// --- Rings -----------------------------------------------------------------

Operation _buildBoxCirculate(_Params p) => BoxCirculate(
  who: p.enumOr(['who'], WhoSet.fromWhoKey, WhoSet.role2s),
  hand: p.enumOr(['hand'], Hand.fromKey, Hand.right),
  balance: p.boolOr(['balance'], false),
);

Operation _buildFacingStar(_Params p) => FacingStar(
  who: p.enumOr(['who'], WhoSet.fromWhoKey, WhoSet.ones),
  turn: p.enumOr(
    ['direction', 'turn'],
    SpinDirection.fromKey,
    SpinDirection.clockwise,
  ),
  places: p.intOr(['places'], 3),
);

// --- Couple wheels ---------------------------------------------------------

Operation _buildCaliforniaTwirl(_Params p) =>
    CaliforniaTwirl(who: p.enumOr(['who'], WhoSet.fromWhoKey, WhoSet.partners));

Operation _buildStarThrough(_Params p) =>
    StarThrough(who: p.enumOr(['who'], WhoSet.fromWhoKey, WhoSet.partners));

Operation _buildRoryOMore(_Params p) => RoryOMore(
  who: p.enumOr(['who'], WhoSet.fromWhoKey, WhoSet.everyone),
  balance: p.boolOr(['balance'], true),
  // `slide` names the dancer's own side, so it reads as a hand.
  slide: p.enumOr(['slide'], Hand.fromKey, Hand.right),
  // Taxonomy v40: the dancers who slide two places, one role. `ends`, which
  // has no `WhoSet`, and any other set are deferred *(agent's call)*.
  twoPlaces: p.optionalEnum(
    ['twoPlaces'],
    (key) => switch (WhoSet.fromKey(key)) {
      WhoSet.role1s => WhoSet.role1s,
      WhoSet.role2s => WhoSet.role2s,
      _ => null,
    },
  ),
);

Operation _buildTurnAsCouples(_Params p) =>
    TurnAsCouples(who: p.enumOr(['who'], WhoSet.fromWhoKey, WhoSet.partners));

Operation _buildCourtesyTurn(_Params p) => CourtesyTurn(
  who: p.enumOr(['who'], WhoSet.fromWhoKey, WhoSet.partners),
  whom: p.optionalEnum(['whom'], WhoSet.fromKey),
  // Taxonomy v37: the ordinary courtesy turn is counterclockwise; a source
  // states `clockwise` only for the mirrored one.
  direction: p.enumOr(
    ['direction'],
    SpinDirection.fromKey,
    SpinDirection.counterclockwise,
  ),
  // A dancer relationship despite the name it shares with `swing.endFacing`.
  endFacing: p.optionalWhoBesidesShadows(['endFacing']),
);

// --- Pair swaps ------------------------------------------------------------

/// The children of a container (`modifier`, `meanwhile`, `sequence`), read
/// from its `figures` param as figures in their own right.
///
/// A child may not carry the progression flag: the container is the one slot
/// the dance gives its figures, so the flag belongs on it. A stored dance's
/// mark on a child is moved onto its container before the record is built
/// (`dancedFigures`, user-ruled 2026-12-14), so only a record written with a
/// flagged child gets here.
List<Operation> _containerFigures(_Params p) {
  const key = 'figures';
  final raw = p._raw[key];
  if (raw is! List || raw.length < 2) {
    p._fail(key, 'a container needs a list of at least two figures');
  }
  return [
    for (var index = 0; index < raw.length; index++)
      () {
        final path = '${p._path}.$key[$index]';
        final child = _parseFigureAt(raw[index], path);
        if (child.progression) {
          throw _ParseFailure(
            DanceParseError(
              'the progression flag goes on the container, not on one of '
              'its figures',
              path: '$path.progression',
            ),
          );
        }
        return child.operation;
      }(),
  ];
}

Operation _buildModifier(_Params p) =>
    FiguresInOrder(_containerFigures(p), name: 'modifier');

Operation _buildSequence(_Params p) =>
    FiguresInOrder(_containerFigures(p), name: 'sequence');

Operation _buildMeanwhile(_Params p) => Meanwhile(_containerFigures(p));

/// `roll_away`. Since taxonomy v41 (#2736) `halfSashay` defaults to true and
/// says the guiding dancer sidesteps across, so the pair trades places; off,
/// the guiding dancer stays put and only the rolled dancer moves, to a place
/// [RollAway] does not model yet, so that figure is deferred rather than
/// answered as a trade. `where` (across, along or diagonally) names the
/// direction of the trade and does not change which pair trades.
///
/// A `false` without `guideStaysPut: true` beside it was written by a build
/// before v41, when `false` was the plain default, and is read as a half
/// sashay, as core's figure codec reads it (a v41 writer always stores that
/// marker with a stay-put roll away).
Operation _buildRollAway(_Params p) {
  final halfSashay =
      p.boolOr(['halfSashay'], true) || p._raw['guideStaysPut'] != true;
  if (!halfSashay) {
    p._fail(
      p._blameKey(['halfSashay']),
      'a roll away where the guiding dancer stays put moves only the rolled '
      'dancer, which roll_away does not model yet',
      deferred: true,
    );
  }
  final where = p.optionalString(['where']);
  if (where != null && !RollAway.wheres.contains(where)) {
    p._fail(p._blameKey(['where']), 'unknown roll away where "$where"');
  }
  return RollAway(
    // Taxonomy v38: `neighbors` -> `role1s`.
    who: p.enumOr(['who'], WhoSet.fromWhoKey, WhoSet.role1s),
    whom: p.enumOr(['whom'], WhoSet.fromKey, WhoSet.partners),
    where: where,
  );
}

Operation _buildPullBy(_Params p) {
  final who = p.optionalEnum(['who'], WhoSet.fromWhoKey);
  final where = p.optionalEnum(['where', 'dir'], Direction.fromKey);
  final balance = p.boolOr(['balance'], false);
  final hand = _sideOr(p, 'hand');

  // v35 unified the two wire moves. A named dancer set is the more specific
  // reading when both axes are present; otherwise the move is spatial.
  if (who != null) {
    return PullByDancers(who: who, balance: balance, hand: hand);
  }
  if (where == null) {
    p._fail(
      p._blameKey(['who', 'where', 'dir']),
      'pull_by requires a stated who or where',
      deferred: true,
    );
  }
  return PullByDirection(balance: balance, dir: where, hand: hand);
}

Operation _buildBoxTheGnat(_Params p) => BoxTheGnat(
  // Taxonomy v38: `partners` -> `neighbors` (and so `swat_the_flea`).
  who: p.enumOr(['who'], WhoSet.fromWhoKey, WhoSet.neighbors),
  hand: p.enumOr(['hand'], Hand.fromKey, Hand.right),
  balance: p.boolOr(['balance'], false),
);

// --- Axis swaps ------------------------------------------------------------

/// `pass_through`, which since taxonomy v40 is also the pass by: `passType`
/// tells the two apart, and the `pass_by` alias pins `passType: by` and means
/// `who: neighbors`, `where: unspecified` by an omitted param
/// ([MoveAlias.defaultParams], applied in [_parseFigure]).
///
/// - **A pass by** swaps the pair named by `who`, as it always did. v40 gave it
///   a `where`; a stated direction is deferred rather than ignored, since a
///   pass by never had one to read, and so is a `who` left unstated.
/// - **A pass through** trades every pair facing along `where`. v40 also lets
///   it name who passes (`who`): a distance set reaches along the set, any
///   other pairing is kept as a description ([PassThrough.who]), and the ones
///   or the twos pass alone, across the set only. Any other way for them, and
///   a role, are deferred. So is a `where` stated `unspecified` (the rule
///   `core_taxonomy_alignment_test.dart` enforces).
Operation _buildPassThrough(_Params p) {
  final shoulder = _sideOr(p, 'shoulder');
  final type = p.optionalString(['passType']) ?? 'through';
  if (type == 'by') {
    // Filed under `pass_by`, the alias's own meanings already fill both
    // params. Filed under `pass_through`, an omitted one means what it does
    // for a pass through (`who` unstated, `where: along`), as core reads it.
    final whereKey = p._blameKey(const ['where', 'dir']);
    final where = p._raw[whereKey] ?? 'along';
    if (where != _Params._unspecified) {
      p._fail(
        whereKey,
        'a pass by with a stated direction ($where) is deferred',
        deferred: true,
      );
    }
    final who = p._raw['who'];
    if (who == null || who == _Params._unspecified) {
      p._fail(
        'who',
        'a pass by that does not say who passes is deferred',
        deferred: true,
      );
    }
    return PassBy(
      who: p.enumOr(['who'], WhoSet.fromWhoKey, WhoSet.neighbors),
      shoulder: shoulder,
    );
  }
  if (type != 'through') {
    p._fail('passType', 'unknown passType "$type"');
  }
  final whereKey = p._blameKey(const ['where', 'dir']);
  if (p._raw[whereKey] == _Params._unspecified) {
    p._fail(
      whereKey,
      'a pass through with an unstated direction is deferred',
      deferred: true,
    );
  }
  final who = p.optionalEnum(['who'], WhoSet.fromWhoKey);
  final dir = p.enumOr(['where', 'dir'], Direction.fromKey, Direction.along);
  switch (who) {
    case WhoSet.role1s || WhoSet.role2s:
      p._fail(
        'who',
        'a pass through by ${who!.key} only is deferred',
        deferred: true,
      );
    case WhoSet.ones || WhoSet.twos when dir != Direction.across:
      p._fail(
        whereKey,
        'a pass through by ${who!.key} only is built across the set; '
        '${dir.key} is deferred',
        deferred: true,
      );
    default:
  }
  return PassThrough(dir: dir, shoulder: shoulder, who: who);
}

Operation _buildZigZag(_Params p) {
  // Taxonomy v41 (#2705): a weave may travel more than one place. [ZigZag]
  // performs one, or two as the progression, so a longer one is deferred
  // rather than compiled as a shorter weave. `destination` only names who the weave meets; it is read
  // as the progression by `callersbox_source.dart`, not here.
  //
  // Half a place (#2919), a veer, is one slide and no zag, which [ZigZag]
  // does not perform either: deferred too (the agent's call), checked first
  // because `intOr` would reject it as not a whole number.
  if (p._first(['places']) == halfPlaceValue) {
    p._fail(
      'places',
      'zig_zag of half a place (a veer) is deferred',
      deferred: true,
    );
  }
  final places = p.intOr(['places'], 1);
  if (places < 1 ||
      places > 2 ||
      (places == 2 &&
          p.enumOr(['ender'], ZigZagEnder.fromKey, ZigZagEnder.none) !=
              ZigZagEnder.none)) {
    p._fail(
      'places',
      places != 2
          ? 'zig_zag of $places places is deferred'
          : 'zig_zag of two places with an ender is deferred',
      deferred: true,
    );
  }
  return _zigZag(p, places: places);
}

Operation _zigZag(_Params p, {int places = 1}) => ZigZag(
  who: p.enumOr(['who'], WhoSet.fromWhoKey, WhoSet.partners),
  turn: p.enumOr(['slide', 'turn'], Hand.fromKey, Hand.left),
  ender: p.enumOr(['ender'], ZigZagEnder.fromKey, ZigZagEnder.none),
  places: places,
);

Operation _buildPoussette(_Params p) => Poussette(
  // Taxonomy v38: `ones` -> `role1s`. A v39 `amount` is read only under
  // `fraction: other`, which [Poussette] already refuses.
  who: p.enumOr(['who'], WhoSet.fromWhoKey, WhoSet.role1s),
  whom: p.enumOr(['whom'], WhoSet.fromKey, WhoSet.neighbors),
  half: p.enumOr(['fraction', 'half'], TurnFraction.fromKey, TurnFraction.half),
  turn: p.enumOr(
    ['direction', 'turn'],
    SpinDirection.fromKey,
    SpinDirection.clockwise,
  ),
);

Operation _buildCrossTrails(_Params p) => CrossTrails(
  who: p.enumOr(['who'], WhoSet.fromWhoKey, WhoSet.partners),
  dir: p.enumOr(['where', 'dir'], Direction.fromKey, Direction.across),
  shoulder: p.enumOr(['shoulder'], Hand.fromKey, Hand.right),
  who2: p.enumOr(['who2'], WhoSet.fromKey, WhoSet.neighbors),
);

/// `cast` keeps every unstated slot unstated: its taxonomy defaults are all
/// `unspecified`, and the figure refuses what is missing rather than the
/// parser guessing it.
Operation _buildCast(_Params p) => Cast(
  who: p.optionalWhoBesidesShadows(['who']),
  direction: p.optionalEnum(['direction'], CastDirection.fromKey),
  places: p._first(['places']) == null ? null : p.intOr(['places'], 1),
  // Descriptive, and outside the band-phase choice: shadows is deferred.
  whom: p.optionalWhoBesidesShadows(['whom']),
  destination: p.optionalString(['destination']),
);

// A full dolphin hey moves nobody, so its params are not read (see
// [DolphinHey]).
Operation _buildDolphinHey(_Params p) => const DolphinHey();

Operation _buildCircularHey(_Params p) => CircularHey(
  who: p.enumOr(['who'], WhoSet.fromWhoKey, WhoSet.neighbors),
  changes: p.intOr(['changes'], 4),
  shoulder: p.enumOr(['shoulder'], Hand.fromKey, Hand.right),
  // Outside dancerSets, so shadows here cannot choose the band phase.
  who2: p.optionalWhoBesidesShadows(['who2']),
  where: p.enumOr(['where'], Direction.fromKey, Direction.across),
);

Operation _buildSquareThrough(_Params p) => SquareThrough(
  who: p.enumOr(['who'], WhoSet.fromWhoKey, WhoSet.partners),
  who2: p.enumOr(['who2'], WhoSet.fromKey, WhoSet.neighbors),
  balance: p.boolOr(['balance'], true),
  hand: p.enumOr(['hand'], Hand.fromKey, Hand.right),
  // Taxonomy v38: an omitted count is 2 places (8 beats).
  places: p.intOr(['places'], 2),
);

// --- Stationary ------------------------------------------------------------

/// `balance`, in whatever shape is stated (core taxonomy v41, #2809). A
/// balance by everyone in a ring with nothing else stated is a
/// `balance_the_ring` and reaches [_buildBalanceTheRing] instead; a ring that
/// states a hand, or is danced by fewer than everyone, stays a `balance`.
Operation _buildBalance(_Params p) {
  return Balance(
    who: p.enumOr(['who'], WhoSet.fromWhoKey, WhoSet.neighbors),
    // Most balances state no hand, and defaulting to a side would assert
    // something the source never said.
    hand: p.optionalEnum(['hand'], Hand.fromKey),
    formation: _statedShape(p, balanceFormations),
  );
}

Operation _buildBalanceTheRing(_Params p) => const BalanceTheRing();

/// The stated `formation`, or `null` when none is. One that is not in core's
/// [shapes] is deferred, as any unknown value is ([_Params.enumOr]).
String? _statedShape(_Params p, List<String> shapes) =>
    p.optionalEnum(['formation'], (key) => shapes.contains(key) ? key : null);

/// `forward_and_back` (taxonomy v39), of which `long_lines` is now the alias
/// pinning `formation: longLines`.
///
/// Long lines is [LongLines]; in any other formation it is [ForwardAndBack],
/// which nobody moves in as long as they go back.
Operation _buildForwardAndBack(_Params p) {
  final formation = _statedShape(p, forwardAndBackFormations) ?? 'longLines';
  final goBack = p.boolOr(['goBack'], true);
  if (formation == 'longLines') return LongLines(goBack: goBack);
  if (!goBack) {
    p._fail(
      'goBack',
      'going forward in $formation without going back is deferred',
      deferred: true,
    );
  }
  return ForwardAndBack(formation: formation);
}

Operation _buildShift(_Params p) => Shift(
  who: p.enumOr(['who'], WhoSet.fromWhoKey, WhoSet.role1s),
  direction: p.optionalString(['direction']) ?? 'left',
);

Operation _buildTurnAlone(_Params p) => TurnAlone(
  who: p.enumOr(['who'], WhoSet.fromWhoKey, WhoSet.everyone),
  custom: p.optionalString(['custom']) ?? '',
);

// --- Waves -----------------------------------------------------------------

Operation _buildFormShortWaves(_Params p) => FormShortWaves(
  dir: p.enumOr(['axis', 'dir'], Direction.fromKey, Direction.across),
  balance: p.boolOr(['balance'], false),
  // Left unstated when omitted, unlike every other default: it only verifies
  // the pairing, and an unstated one warns rather than refuses (user-ruled
  // 2026-11-23, `WarningKind.unstatedPairing`).
  center: p.optionalEnum(['center'], WhoSet.fromKey),
  // Core's stated default, which is now the canonical duple-improper wave.
  // Honoured rather than derived because upstream owns what an omitted
  // parameter means; the figure keeps its `center`-derives-hand path for
  // direct construction. See [FormShortWaves.centerHand].
  centerHand: p.enumOr(['centerHand'], Hand.fromKey, Hand.left),
  sides: p.optionalEnum(['sides'], WhoSet.fromKey),
);

/// Shares `form_short_waves`' whole wave signature, because the wave it lands
/// in is that figure — the pass across the hall is what this one adds.
Operation _buildPassTheOcean(_Params p) => PassTheOcean(
  dir: p.enumOr(['where', 'dir'], Direction.fromKey, Direction.across),
  balance: p.boolOr(['balance'], false),
  // Left unstated when omitted, unlike every other default: it only verifies
  // the pairing, and an unstated one warns rather than refuses (user-ruled
  // 2026-11-23, `WarningKind.unstatedPairing`).
  center: p.optionalEnum(['center'], WhoSet.fromKey),
  centerHand: p.enumOr(['centerHand'], Hand.fromKey, Hand.left),
  sides: p.optionalEnum(['sides'], WhoSet.fromKey),
);

/// A `who` stated `unspecified` (taxonomy v40: The Caller's Box's bare "form
/// long wave", which does not say who faces in) reads as the `role1s` default,
/// as the same line did before v40 when it stated no `who` at all *(agent's
/// call, 2026-11-24, at the taxonomy-v40 sync; deferring it instead cost 76
/// compiling Caller's Box dances)*. `core_taxonomy_alignment_test.dart`
/// exempts it.
Operation _buildFormLongWaves(_Params p) => _formLongWaves(p);

Operation _formLongWaves(_Params p) => FormLongWaves(
  // Core's stated default. The figure keeps `null` as a distinct state for
  // records that fix the geometry by naming the hold instead, but a record
  // parsed from core's schema never reaches it.
  who: p.whoBesidesShadowsOr(['who'], WhoSet.role1s),
  whom: p.optionalWhoBesidesShadows(['whom']),
  hand: p.optionalEnum(['whomHand', 'hand'], Hand.fromKey),
  balance: p.boolOr(['balance'], false),
);

Operation _buildFormALongWave(_Params p) => FormALongWave(
  who: p.enumOr(['who'], WhoSet.fromWhoKey, WhoSet.role2s),
  // `in` and `out` are the wire spellings; Dart reserves the first.
  stepsIn: p.boolOr(['in'], true),
  stepsOut: p.boolOr(['out'], false),
  balance: p.boolOr(['balance'], true),
);

// --- Bespoke ---------------------------------------------------------------

Operation _buildGiveAndTake(_Params p) => GiveAndTake(
  who: p.enumOr(['who'], WhoSet.fromWhoKey, WhoSet.role1s),
  whom: p.enumOr(['whom'], WhoSet.fromKey, WhoSet.partners),
  give: p.boolOr(['give'], true),
);

Operation _buildFigureEight(_Params p) {
  // Taxonomy v39's `double` (stored only while true) sends both couples round
  // the weave. Ignoring it, as an unknown key would be, would dance a single
  // figure 8 and compare that against the oracle; it is deferred instead.
  if (p.boolOr(['double'], false)) {
    p._fail('double', 'a double figure_8 is deferred', deferred: true);
  }
  return _buildSingleFigureEight(p);
}

Operation _buildSingleFigureEight(_Params p) => FigureEight(
  who: p.enumOr(['who'], WhoSet.fromWhoKey, WhoSet.ones),
  // Taxonomy v38: an omitted `where` is `above`. `none` stays a valid stored
  // value; neither has an effect on the landing.
  dir: p.enumOr(['where', 'dir'], FigureEightDir.fromKey, FigureEightDir.above),
  // `lead` names a single dancer (`onesRole2`), which is outside our `who`
  // vocabulary, so it is carried verbatim rather than resolved. It is
  // descriptive only -- no net effect on the landing -- but the taxonomy gives
  // it a stated default, so an unstated lead takes that rather than nothing.
  lead: p.optionalString(['lead']) ?? 'onesRole2',
  half: p.enumOr(['fraction', 'half'], TurnFraction.fromKey, TurnFraction.half),
);

Operation _buildGate(_Params p) => Gate(
  who: p.optionalEnum(['who'], WhoSet.fromWhoKey),
  whom: p.optionalEnum(['whom'], WhoSet.fromKey),
  // `pair` is the axis that actually selects the gating pairs.
  pair: p.optionalEnum(['pair'], WhoSet.fromKey),
  direction: p.optionalEnum(['direction'], GateDirection.fromKey),
  turn: p.optionalNumber(['travel', 'turn']),
  face: p.optionalEnum(['endFacing', 'face'], GateFace.fromKey),
);

Operation _buildSlideAlongSet(_Params p) => SlideAlongSet(
  slide: p.enumOr(['slide'], SlideDirection.fromKey, SlideDirection.left),
);

Operation _buildSlice(_Params p) => Slice(
  slice: p.enumOr(['slice'], SlideDirection.fromKey, SlideDirection.left),
  by: p.enumOr(['by'], SliceBy.fromKey, SliceBy.couple),
  back: p.enumOr(['return'], SliceReturn.fromKey, SliceReturn.straight),
);

// --- Hall ------------------------------------------------------------------

Operation _buildDownTheHall(_Params p) => DownTheHall(
  who: p.enumOr(['who'], WhoSet.fromWhoKey, WhoSet.everyone),
  moving: p.enumOr(['moving'], HallMoving.fromKey, HallMoving.all),
  facing: p.enumOr(['facing'], HallFacing.fromKey, HallFacing.forward),
  ender: p.enumOr(['ender'], HallEnder.fromKey, HallEnder.turnCouple),
);

Operation _buildUpTheHall(_Params p) => UpTheHall(
  who: p.enumOr(['who'], WhoSet.fromWhoKey, WhoSet.everyone),
  moving: p.enumOr(['moving'], HallMoving.fromKey, HallMoving.all),
  facing: p.enumOr(['facing'], HallFacing.fromKey, HallFacing.forward),
  // Upstream's one asymmetry with `down_the_hall`.
  ender: p.enumOr(['ender'], HallEnder.fromKey, HallEnder.circle),
);

/// How a record's top-level `progression` maps to a success criterion.
const Map<String, int> _progressionCounts = {
  'single': 1,
  'double': 2,
  'triple': 3,
  'quadruple': 4,
};

/// Parses a dance record (`docs/architecture.md` §9).
///
/// Accepts the upstream dance-record shape, of which the compiler reads four
/// things — `title`, `formation.shape`, `progression`, and `figures` — and
/// **ignores everything else**. That is deliberate: the schema is owned
/// elsewhere and grows over time, so the parser is written to tolerate fields
/// it has never heard of rather than to enumerate the ones it has.
///
/// Returns a [DanceParseError] rather than throwing, so a caller folding over a
/// library of dances can collect failures instead of unwinding.
Result<Dance, DanceParseError> parseDance(Map<String, Object?> record) {
  try {
    return Ok(_parseDance(record));
  } on _ParseFailure catch (failure) {
    return Err(failure.error);
  }
}

/// Parses a dance record from its JSON text.
Result<Dance, DanceParseError> parseDanceJson(String source) {
  final Object? decoded;
  try {
    decoded = jsonDecode(source);
  } on FormatException catch (error) {
    return Err(DanceParseError('not valid JSON: ${error.message}'));
  }
  if (decoded is! Map<String, Object?>) {
    return Err(const DanceParseError('expected a JSON object at the root'));
  }
  return parseDance(decoded);
}

Dance _parseDance(Map<String, Object?> record) {
  final form = record['form'];
  if (form is String && form.toLowerCase() != 'contra') {
    // Refused rather than attempted: a square or circle dance has a different
    // geometry, and running it through contra hands four would produce a
    // confident, meaningless answer (`docs/taxonomy.md` §2).
    throw _ParseFailure(
      DanceParseError(
        'unsupported form "$form"; this compiler is contra-only',
        path: 'form',
      ),
    );
  }

  final warnings = <Warning>[];
  final formation = _parseFormation(record['formation'], warnings);
  final success = _parseSuccess(record['progression']);
  final figures = _parseFigures(record['figures']);
  // A two-place weave is two progressions, so a dance that progresses once
  // cannot spend one on it: deferred, as it was before the weave was built
  // (agent's call).
  if (success case ProgressionCriterion(count: < 2)) {
    for (final (index, figure) in figures.indexed) {
      if (figure.operation case ZigZag(places: 2)) {
        throw _ParseFailure(
          DanceParseError(
            'zig_zag of two places is two progressions, and this dance '
            'progresses once; deferred',
            path: 'figures[$index].params.places',
            deferred: true,
          ),
        );
      }
    }
  }
  return Dance(
    name: record['title'] is String ? record['title']! as String : '',
    formation: formation,
    success: success,
    figures: figures,
    warnings: warnings,
  );
}

/// The shape assumed when a record names one this compiler does not model.
///
/// Duple Improper is the base formation the others are described against
/// (`docs/fundamentals.md` §9), so it is the reading least likely to smuggle in
/// an assumption of its own — a Becket fallback would silently impose a
/// rotational offset nobody asked for. *(User-ruled.)*
const _fallbackFormation = FormationType.dupleImproper;

FormationType _parseFormation(Object? raw, List<Warning> warnings) {
  // The record nests the shape under a `formation` object alongside a
  // free-text `detail` that is documentation, not data: this parser does not
  // read it. (The Caller's Box bridge reads an Indecent Becket from a core
  // dance's detail and writes it here as a shape key of its own,
  // `rubricFormationKey`.)
  final shape = switch (raw) {
    {'shape': final Object? shape} => shape,
    _ => raw,
  };
  if (shape is! String) {
    throw _ParseFailure(
      const DanceParseError('missing formation shape', path: 'formation.shape'),
    );
  }
  final type = FormationType.fromKey(shape);
  if (type != null) return type;

  // Warned and read as the base formation rather than refused. The shape
  // vocabulary is owned upstream and grows — `other` is already in the corpus —
  // and a dance whose own figures establish the arrangement it dances in does
  // not need the declaration to be one this compiler has a name for. The
  // declared type is not what the figures are checked against in any case: it
  // fixes the starting matrix and nothing more, and never tracks where the
  // dancers actually stand (§3.2). *(User-ruled.)*
  warnings.add(
    Warning(
      WarningKind.unrecognizedFormation,
      detail:
          'the record declares formation "$shape", which this compiler does '
          'not model; it is read as ${_fallbackFormation.label} and the dance '
          'starts from that matrix',
    ),
  );
  return _fallbackFormation;
}

SuccessCriterion _parseSuccess(Object? raw) {
  if (raw is! String || raw.trim().isEmpty) {
    throw _ParseFailure(
      const DanceParseError(
        'missing progression; the compiler needs to know what the dance '
        'claims to achieve',
        path: 'progression',
      ),
    );
  }
  final count = _progressionCounts[raw.trim().toLowerCase()];
  if (count == null) {
    throw _ParseFailure(
      DanceParseError('unrecognized progression "$raw"', path: 'progression'),
    );
  }
  return ProgressionCriterion(count: count);
}

List<OperationInvocation> _parseFigures(Object? raw) {
  if (raw is! List) {
    throw _ParseFailure(
      const DanceParseError('missing figure list', path: 'figures'),
    );
  }
  return _pairHallRoundTrips([
    for (var index = 0; index < raw.length; index++)
      _parseFigure(raw[index], index),
  ]);
}

/// [figures] with each lead out that is immediately followed by its lead back
/// danced as one round trip (`HallFigure.pairedWith`; user-ruled 2026-11-23).
///
/// Only adjacent top-level figures pair, because the ruling covers a lead back
/// that *immediately* follows. Each keeps its own line and progression flag.
List<OperationInvocation> _pairHallRoundTrips(
  List<OperationInvocation> figures,
) {
  final paired = [...figures];
  for (var index = 0; index + 1 < paired.length; index++) {
    final out = paired[index].operation;
    final back = paired[index + 1].operation;
    if (!HallFigure.areRoundTrip(out, back)) continue;
    out as HallFigure;
    back as HallFigure;
    paired[index] = OperationInvocation(
      out.pairedWith(back),
      progression: paired[index].progression,
    );
    paired[index + 1] = OperationInvocation(
      back.asReturnLeg,
      progression: paired[index + 1].progression,
    );
    index++;
  }
  return paired;
}

OperationInvocation _parseFigure(Object? raw, int index) =>
    _parseFigureAt(raw, 'figures[$index]');

OperationInvocation _parseFigureAt(Object? raw, String path) {
  if (raw is! Map<String, Object?>) {
    throw _ParseFailure(
      DanceParseError('expected a figure object', path: path),
    );
  }

  final move = raw['move'];
  if (move is! String) {
    throw _ParseFailure(
      DanceParseError('missing move name', path: '$path.move'),
    );
  }

  final params = raw['params'];
  if (params != null && params is! Map<String, Object?>) {
    throw _ParseFailure(
      DanceParseError('expected a params object', path: '$path.params'),
    );
  }
  final stated = (params as Map<String, Object?>?) ?? const {};

  // An alias is `compendium_core`'s name for a target move with some params
  // fixed -- `see_saw` is a `do_si_do` by the left shoulder. Resolving through
  // `contraTaxonomy.aliases` rather than a table of our own keeps the one
  // definition upstream, which is the point of depending on core at all.
  //
  // An alias this compiler has an operation of its own for
  // (`balance_the_ring`, an alias of `balance` since core's taxonomy v41)
  // builds that operation while the figure holds every pin, as core keeps
  // the figure under the alias's id; a target stating every pin of such an
  // alias is that alias, as core's `resolvedMoveId` routes it.
  var alias = contraTaxonomy.aliases[move];
  String? ownOperation;
  if (alias != null) {
    if (_registry.containsKey(move) && _holdsPins(alias.pinnedParams, stated)) {
      ownOperation = move;
    }
  } else {
    for (final candidate in contraTaxonomy.aliases.values) {
      if (candidate.targetMove == move &&
          candidate.inversePairId == move &&
          _registry.containsKey(candidate.id) &&
          candidate.pinnedParams.entries.every(
            // Stated, or left at the target's own default (a balance's hand
            // is unstated unless given, as `balance_the_ring` pins it).
            (pin) =>
                (stated.containsKey(pin.key)
                    ? stated[pin.key]
                    : contraTaxonomy
                          .moves[move]
                          ?.params[pin.key]
                          ?.defaultValue) ==
                pin.value,
          )) {
        ownOperation = candidate.id;
        alias = candidate;
        break;
      }
    }
  }
  final moveId = ownOperation ?? alias?.targetMove ?? move;

  final build = _registry[moveId];
  if (build == null) {
    throw _ParseFailure(
      DanceParseError(
        'unsupported move "$move"; this compiler knows '
        '${supportedMoves.join(', ')}',
        path: '$path.move',
        deferred: true,
      ),
    );
  }

  final progression = raw['progression'];
  if (progression != null && progression is! bool) {
    throw _ParseFailure(
      DanceParseError('expected true or false', path: '$path.progression'),
    );
  }

  final figureParams = <String, Object?>{
    // The alias's own operation takes none of its pins: its name says them.
    for (final entry in stated.entries)
      if (ownOperation == null ||
          !(alias?.pinnedParams.containsKey(entry.key) ?? false))
        entry.key: entry.value,
  };
  if (alias != null && ownOperation == null) {
    // A pin fills only a value the record does not state, exactly as
    // `Taxonomy.effectiveParams` reads it upstream. A stated value that
    // contradicts the pin is not this alias any more: core routes it to the
    // target move (`resolvedMoveId`), so a `long_lines` stating
    // `formation: inARing` is a forward and back in a ring, and a `see_saw`
    // stating `shoulder: right` is a plain do si do. Building the target from
    // the stated value is that same reading.
    for (final pin in alias.pinnedParams.entries) {
      // `dir` is the legacy spelling of `where`, so either key suppresses the
      // direction alias's pin while preserving source-key diagnostics.
      if (move == 'pull_by_direction' &&
          pin.key == 'where' &&
          figureParams.containsKey('dir')) {
        continue;
      }
      figureParams.putIfAbsent(pin.key, () => pin.value);
    }
    // What the alias means by an omitted param, where that differs from the
    // target's default (taxonomy v40: a `pass_by` is `who: neighbors`,
    // `where: unspecified`).
    // Applied even when a stated value contradicts a pin and the figure is
    // routed to the target move: `Taxonomy.effectiveParams` reads them the
    // same way, and core's `keepOmittedMeaning` writes them when it re-routes
    // a figure.
    for (final fallback in alias.defaultParams.entries) {
      figureParams.putIfAbsent(fallback.key, () => fallback.value);
    }
  }

  final operation = build(_Params(figureParams, '$path.params'));
  // A two-place weave is built only as the progression ([ZigZag]); one that
  // is not flagged is deferred, as a longer one is (agent's call).
  if (operation is ZigZag && operation.places == 2 && progression != true) {
    throw _ParseFailure(
      DanceParseError(
        'zig_zag of two places is built only as a top-level figure flagged as '
        'the progression; any other is deferred',
        path: '$path.params.places',
        deferred: true,
      ),
    );
  }
  return OperationInvocation(
    operation,
    progression: (progression as bool?) ?? false,
  );
}

/// Whether [stated] leaves every pin in [pins] at its value or unstated.
bool _holdsPins(Map<String, Object?> pins, Map<String, Object?> stated) =>
    pins.entries.every(
      (pin) => !stated.containsKey(pin.key) || stated[pin.key] == pin.value,
    );
