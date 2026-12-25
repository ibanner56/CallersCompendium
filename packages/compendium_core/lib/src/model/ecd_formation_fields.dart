import 'dart:convert';

import 'package:collection/collection.dart';
import 'package:meta/meta.dart';

import '../storage/shareable_text.dart';
import '../sync/canonical_json.dart';
import 'formation.dart';

/// The shape of an English set (ADR-009 D2).
enum EcdSetShape { longways, circle, square, other, unspecified }

/// What a set's size counts (ADR-009 D2).
enum EcdSetUnit { couple, person, trio, unspecified }

/// How many couples a minor set has (ADR-009 D2). [none] says the set has no
/// minor sets, and [unspecified] that nothing says.
enum EcdMinorSet {
  two('2'),
  three('3'),
  four('4'),
  none('none'),
  unspecified('unspecified');

  const EcdMinorSet(this.wireName);

  final String wireName;
}

/// Which way a Becket set progresses (ADR-009 D4).
enum EcdBecket { clockwise, counterclockwise, unspecified }

/// How many units a set has (ADR-009 D2): as many as will, a number from 1 to
/// [kMaxEcdSetSize], or unstated.
@immutable
class EcdSetSize {
  const EcdSetSize._(this.count, this._name);

  /// A set of exactly [count] units. Throws outside 1..[kMaxEcdSetSize].
  factory EcdSetSize.of(int count) {
    RangeError.checkValueInInterval(count, 1, kMaxEcdSetSize, 'count');
    return EcdSetSize._(count, null);
  }

  static const EcdSetSize many = EcdSetSize._(null, 'many');
  static const EcdSetSize unspecified = EcdSetSize._(null, 'unspecified');

  /// The number of units, or null for [many] and [unspecified].
  final int? count;
  final String? _name;

  /// How the size is written in JSON: the number, `many` or `unspecified`.
  Object get wireValue => count ?? _name!;

  /// Reads [wireValue]; null (the key left out) is [unspecified]. Returns null
  /// for anything else.
  static EcdSetSize? fromWire(Object? raw) => switch (raw) {
    null || 'unspecified' => unspecified,
    'many' => many,
    final int n when n >= 1 && n <= kMaxEcdSetSize => EcdSetSize._(n, null),
    _ => null,
  };

  @override
  bool operator ==(Object other) =>
      other is EcdSetSize && other.count == count && other._name == _name;

  @override
  int get hashCode => Object.hash(count, _name);

  @override
  String toString() => '$wireValue';
}

/// The most units a set can be given, and the highest couple number that can
/// start improper. A bound on what a file can put in a dance, not a rule about
/// dancing: ECDDB counts to 12 and then says "13+".
const int kMaxEcdSetSize = 99;

/// What an English dance's formation states, field by field (ADR-009 D2).
///
/// The fields say more than a [FormationShape] can: a set of eight couples, a
/// circle of trios, or which couples start improper. Every field can be
/// `unspecified`, so a formation never states what its source did not.
///
/// **They are the record only where they say more.** [ofFormation] reads a
/// formation's shape as fields, and a formation holds fields of its own
/// ([Formation.fieldsJson]) only when those differ from that reading. A dance
/// whose shape already says everything therefore stores, syncs and exports
/// exactly as it did before the fields existed.
///
/// Not held yet, because they wait for ECDDB's answers (ADR-009 §6): a second,
/// variant formation, and a progression of the formation's own.
@immutable
class EcdFormationFields {
  EcdFormationFields({
    this.shape = EcdSetShape.unspecified,
    this.setSize = EcdSetSize.unspecified,
    this.unit = EcdSetUnit.unspecified,
    this.minorSet = EcdMinorSet.unspecified,
    Iterable<int> improperCouples = const [],
    bool improperUnstated = false,
    this.becket,
    this.sicilian = false,
    this.permutation = '',
  }) : improperCouples = List.unmodifiable(
         improperCouples.toSet().toList()..sort(),
       ),
       // Naming the couples answers which they are.
       improperUnstated = improperUnstated && improperCouples.isEmpty {
    for (final couple in this.improperCouples) {
      RangeError.checkValueInInterval(
        couple,
        1,
        kMaxEcdSetSize,
        'improperCouples',
      );
    }
    if (!isEcdPermutation(permutation)) {
      throw ArgumentError.value(permutation, 'permutation');
    }
  }

  final EcdSetShape shape;
  final EcdSetSize setSize;
  final EcdSetUnit unit;
  final EcdMinorSet minorSet;

  /// The couples that start improper, by number, in order with no repeats.
  final List<int> improperCouples;

  /// Whether some couples start improper and the source does not say which
  /// (ADR-009 D4). Never true beside [improperCouples].
  final bool improperUnstated;

  /// The Becket arrangement and its direction, or null when the set is not a
  /// Becket.
  final EcdBecket? becket;

  /// Whether the set is a Sicilian circle: couples facing couples.
  final bool sicilian;

  /// The order the couples finish in, such as `3142`; `''` when not stated.
  final String permutation;

  /// The [improperCouples] a set of [setSize] is too small to hold.
  List<int> get improperCouplesBeyondSet => _beyondSet(improperCouples);

  /// The couples of [permutation] a set of [setSize] is too small to hold.
  List<int> get finishingCouplesBeyondSet =>
      _beyondSet([for (final digit in permutation.split('')) int.parse(digit)]);

  List<int> _beyondSet(Iterable<int> couples) {
    final count = setSize.count;
    if (count == null) return const [];
    return couples.where((couple) => couple > count).toList()..sort();
  }

  /// Whether any couple starts improper ([Formation.improper]).
  bool get improper => improperUnstated || improperCouples.isNotEmpty;

  /// What [formation]'s shape, improper flag and Becket words state, as fields
  /// (ADR-009 D7). It never states more than they do. A shape English does not
  /// offer, such as one an older import left, reads as unstated.
  factory EcdFormationFields.ofFormation(Formation formation) {
    final improper = formation.improper;
    EcdFormationFields longways(
      EcdSetSize size,
      EcdMinorSet minor, {
      EcdBecket? becket,
      bool firstCouple = false,
    }) => EcdFormationFields(
      shape: EcdSetShape.longways,
      setSize: size,
      unit: EcdSetUnit.couple,
      minorSet: minor,
      improperCouples: [if (improper && firstCouple) 1],
      improperUnstated: improper && !firstCouple,
      becket: becket,
    );
    EcdFormationFields plain(
      EcdSetShape shape, {
      EcdSetSize size = EcdSetSize.unspecified,
      EcdSetUnit unit = EcdSetUnit.unspecified,
      EcdMinorSet minor = EcdMinorSet.unspecified,
      bool sicilian = false,
    }) => EcdFormationFields(
      shape: shape,
      setSize: size,
      unit: unit,
      minorSet: minor,
      improperUnstated: improper,
      sicilian: sicilian,
    );
    final couples = _coupleShapes[formation.shape];
    if (couples != null) {
      return longways(EcdSetSize._(couples, null), EcdMinorSet.none);
    }
    return switch (formation.shape) {
      // An improper duple minor has the 1s improper: the English convention.
      FormationShape.dupleMinor => longways(
        EcdSetSize.many,
        EcdMinorSet.two,
        firstCouple: true,
      ),
      FormationShape.tripleMinor => longways(
        EcdSetSize.many,
        EcdMinorSet.three,
      ),
      FormationShape.longways => longways(
        EcdSetSize.many,
        EcdMinorSet.unspecified,
        becket: ecdBecketOf(formation.detail),
      ),
      FormationShape.circle => plain(
        EcdSetShape.circle,
        unit: EcdSetUnit.couple,
      ),
      FormationShape.sicilianCircle => plain(
        EcdSetShape.circle,
        size: EcdSetSize.many,
        unit: EcdSetUnit.couple,
        minor: EcdMinorSet.two,
        sicilian: true,
      ),
      FormationShape.square => plain(
        EcdSetShape.square,
        size: const EcdSetSize._(4, null),
        unit: EcdSetUnit.couple,
        minor: EcdMinorSet.none,
      ),
      FormationShape.other => plain(EcdSetShape.other),
      _ => plain(EcdSetShape.unspecified),
    };
  }

  /// The [FormationShape] these fields come closest to (ADR-009 D6), which is
  /// what the Formation filter, contra-oriented code and builds without the
  /// fields read.
  FormationShape get derivedShape {
    if (unit == EcdSetUnit.trio || unit == EcdSetUnit.person) {
      return FormationShape.other;
    }
    switch (shape) {
      case EcdSetShape.circle:
        return sicilian ? FormationShape.sicilianCircle : FormationShape.circle;
      case EcdSetShape.square:
        return FormationShape.square;
      case EcdSetShape.other || EcdSetShape.unspecified:
        return FormationShape.other;
      case EcdSetShape.longways:
        // The Becket words live on a plain longways, as they always have.
        if (becket != null) return FormationShape.longways;
        if (setSize == EcdSetSize.many) {
          return switch (minorSet) {
            // A blank minor set reads as a duple minor: the maintainer's
            // assumption, not yet confirmed with ECDDB (ADR-009 D8). The shape
            // is stored, so changing this must also let [agreesWith] accept
            // what was stored under it, or those fields are dropped.
            EcdMinorSet.two || EcdMinorSet.none => FormationShape.dupleMinor,
            EcdMinorSet.three => FormationShape.tripleMinor,
            _ => FormationShape.longways,
          };
        }
        return _coupleShapes.entries
                .firstWhereOrNull((e) => e.value == setSize.count)
                ?.key ??
            FormationShape.longways;
    }
  }

  /// The formation a reader would call this set by: [derivedShape], except that
  /// a set of trios or of single dancers, whose derived shape is
  /// [FormationShape.other], is still named by its set, such as a circle. What
  /// the name leaves out is for the reader's label to add.
  FormationShape get namedShape {
    if (unit != EcdSetUnit.trio && unit != EcdSetUnit.person) {
      return derivedShape;
    }
    return switch (shape) {
      EcdSetShape.longways => FormationShape.longways,
      EcdSetShape.circle =>
        sicilian ? FormationShape.sicilianCircle : FormationShape.circle,
      EcdSetShape.square => FormationShape.square,
      EcdSetShape.other || EcdSetShape.unspecified => FormationShape.other,
    };
  }

  /// A copy with the given fields in place of these. [becket] is a function so
  /// that it can set null, no Becket.
  EcdFormationFields copyWith({
    EcdSetSize? setSize,
    EcdSetUnit? unit,
    EcdMinorSet? minorSet,
    Iterable<int>? improperCouples,
    bool? improperUnstated,
    EcdBecket? Function()? becket,
    String? permutation,
  }) => EcdFormationFields(
    shape: shape,
    setSize: setSize ?? this.setSize,
    unit: unit ?? this.unit,
    minorSet: minorSet ?? this.minorSet,
    improperCouples: improperCouples ?? this.improperCouples,
    improperUnstated: improperUnstated ?? this.improperUnstated,
    becket: becket == null ? this.becket : becket(),
    sicilian: sicilian,
    permutation: permutation ?? this.permutation,
  );

  /// These fields, from a source, over [existing], the ones the dance already
  /// states: each field that says more than [reading], what the name of the
  /// source's set says by itself, is taken, and the rest are left as they are. An unstated
  /// value never replaces a stated one (ADR-009 D9).
  EcdFormationFields over(
    EcdFormationFields existing, {
    required EcdFormationFields reading,
  }) {
    final couplesStated =
        improperCouples.isNotEmpty &&
        !const ListEquality<int>().equals(
          improperCouples,
          reading.improperCouples,
        );
    final becketStated =
        becket != reading.becket &&
        (becket != EcdBecket.unspecified || existing.becket == null);
    final shapeStated =
        shape != EcdSetShape.unspecified && shape != EcdSetShape.other;
    T pick<T>(T own, T read, T was, T unstated) =>
        own == read || own == unstated ? was : own;
    return EcdFormationFields(
      shape: shapeStated ? shape : existing.shape,
      setSize: pick(
        setSize,
        reading.setSize,
        existing.setSize,
        EcdSetSize.unspecified,
      ),
      unit: pick(unit, reading.unit, existing.unit, EcdSetUnit.unspecified),
      minorSet: pick(
        minorSet,
        reading.minorSet,
        existing.minorSet,
        EcdMinorSet.unspecified,
      ),
      improperCouples: couplesStated
          ? improperCouples
          : existing.improperCouples,
      improperUnstated: existing.improperUnstated,
      becket: becketStated ? becket : existing.becket,
      sicilian: shapeStated ? sicilian : existing.sicilian,
      permutation: permutation.isNotEmpty ? permutation : existing.permutation,
    );
  }

  /// These fields with proper or improper as [value] says. Couples already
  /// named stay when it is on; when it is newly on, a duple minor has its 1s
  /// improper and any other set does not say which ([ofFormation]).
  EcdFormationFields withImproper(bool value) {
    if (value == improper) return this;
    if (!value) {
      return copyWith(improperCouples: const [], improperUnstated: false);
    }
    return derivedShape == FormationShape.dupleMinor
        ? copyWith(improperCouples: const [1])
        : copyWith(improperUnstated: true);
  }

  /// These fields with the Becket the words of [detail] state, where they
  /// disagree. The words count only as far as [agreesWith] reads them.
  EcdFormationFields withBecketOf(String? detail) {
    final worded = ecdBecketOf(detail);
    return _becketAgrees(worded) ? this : copyWith(becket: () => worded);
  }

  /// These fields as a [Formation]: the derived shape and improper flag, and
  /// [detail] after the Becket words, if any. It holds the fields themselves
  /// only when they say more than that shape does.
  Formation toFormation({String? detail}) {
    // On a shape that is not a longways, such as a circle, the words are only
    // for reading: the field is what holds the Becket.
    return Formation(
      derivedShape,
      detail: becket == null
          ? (detail == null || detail.trim().isEmpty ? null : detail)
          : ecdDetailWithBecket(detail, becket),
      improper: improper,
      fieldsJson: encode(),
    ).normalizedEcd();
  }

  /// Whether [formation] is one these fields could have been stored with.
  ///
  /// A build that does not know the fields can change a formation's shape,
  /// improper flag or detail and leave the fields as they were. They then
  /// describe a formation the dance no longer has, and the edit wins.
  bool agreesWith(Formation formation) =>
      derivedShape == formation.shape &&
      improper == formation.improper &&
      _becketAgrees(ecdBecketOf(formation.detail));

  /// Whether [a] and [b] say the same in everything fields must agree with.
  static bool sameBasis(Formation a, Formation b) =>
      a.shape == b.shape &&
      a.improper == b.improper &&
      ecdBecketOf(a.detail) == ecdBecketOf(b.detail);

  bool _becketAgrees(EcdBecket? worded) {
    // Only a longways set takes its Becket from the words, so on any other
    // shape they say nothing the fields left out.
    if (becket == null) {
      return worded == null || derivedShape != FormationShape.longways;
    }
    return worded != null &&
        (becket == EcdBecket.counterclockwise) ==
            (worded == EcdBecket.counterclockwise);
  }

  static const Map<FormationShape, int> _coupleShapes = {
    FormationShape.twoCoupleSet: 2,
    FormationShape.threeCoupleLongways: 3,
    FormationShape.fourCoupleLongways: 4,
    FormationShape.fiveCoupleLongways: 5,
    FormationShape.sixCoupleLongways: 6,
  };

  /// The fields that are stated, as JSON; an unstated field is left out.
  Map<String, Object?> toJson() => {
    if (shape != EcdSetShape.unspecified) 'shape': shape.name,
    if (setSize != EcdSetSize.unspecified) 'setSize': setSize.wireValue,
    if (unit != EcdSetUnit.unspecified) 'unit': unit.name,
    if (minorSet != EcdMinorSet.unspecified) 'minorSet': minorSet.wireName,
    if (improperCouples.isNotEmpty) 'improperCouples': improperCouples,
    if (improperUnstated) 'improperUnstated': true,
    if (becket != null) 'becket': becket!.name,
    if (sicilian) 'sicilian': true,
    if (permutation.isNotEmpty) 'permutation': permutation,
  };

  /// Reads [toJson]'s form. Null when [raw] is not one, or holds a value this
  /// build does not know: the formation's shape then speaks for it, rather
  /// than fields with a part missing.
  static EcdFormationFields? tryFromJson(Object? raw) {
    if (raw is! Map) return null;
    if (raw.keys.any((key) => !_keys.contains(key))) return null;
    T? named<T extends Enum>(String key, List<T> values, T absent) =>
        raw.containsKey(key)
        ? values.firstWhereOrNull((v) => v.name == raw[key])
        : absent;
    final shape = named('shape', EcdSetShape.values, EcdSetShape.unspecified);
    final unit = named('unit', EcdSetUnit.values, EcdSetUnit.unspecified);
    final size = EcdSetSize.fromWire(raw['setSize']);
    final minor = raw.containsKey('minorSet')
        ? EcdMinorSet.values.firstWhereOrNull(
            (v) => v.wireName == raw['minorSet'],
          )
        : EcdMinorSet.unspecified;
    final becket = raw.containsKey('becket')
        ? EcdBecket.values.firstWhereOrNull((v) => v.name == raw['becket'])
        : null;
    final couples = raw['improperCouples'] ?? const <Object?>[];
    final permutation = raw['permutation'] ?? '';
    if (shape == null ||
        unit == null ||
        size == null ||
        minor == null ||
        (raw.containsKey('becket') && becket == null) ||
        couples is! List ||
        couples.any((c) => c is! int || c < 1 || c > kMaxEcdSetSize) ||
        permutation is! String ||
        !isEcdPermutation(permutation) ||
        raw['improperUnstated'] is! bool? ||
        raw['sicilian'] is! bool?) {
      return null;
    }
    return EcdFormationFields(
      shape: shape,
      setSize: size,
      unit: unit,
      minorSet: minor,
      improperCouples: couples.cast<int>(),
      improperUnstated: raw['improperUnstated'] == true,
      becket: becket,
      sicilian: raw['sicilian'] == true,
      permutation: permutation,
    );
  }

  /// [toJson] as canonical text ([Formation.fieldsJson]); [tryDecode] reads it.
  String encode() => canonicalJson(toJson());

  static EcdFormationFields? tryDecode(String? stored) {
    if (stored == null) return null;
    try {
      return tryFromJson(jsonDecode(stored));
    } on FormatException {
      return null;
    }
  }

  static const Set<String> _keys = {
    'shape',
    'setSize',
    'unit',
    'minorSet',
    'improperCouples',
    'improperUnstated',
    'becket',
    'sicilian',
    'permutation',
  };

  @override
  bool operator ==(Object other) =>
      other is EcdFormationFields &&
      other.shape == shape &&
      other.setSize == setSize &&
      other.unit == unit &&
      other.minorSet == minorSet &&
      const ListEquality<int>().equals(
        other.improperCouples,
        improperCouples,
      ) &&
      other.improperUnstated == improperUnstated &&
      other.becket == becket &&
      other.sicilian == sicilian &&
      other.permutation == permutation;

  @override
  int get hashCode => Object.hash(
    shape,
    setSize,
    unit,
    minorSet,
    Object.hashAll(improperCouples),
    improperUnstated,
    becket,
    sicilian,
    permutation,
  );

  @override
  String toString() => 'EcdFormationFields(${encode()})';
}

/// [raw], a decoded `fields` value from a file or another device, as the text
/// to store ([Formation.fieldsJson]): any JSON object, whether or not this
/// build can read it, with its text normalised as every synced text is.
///
/// Null for anything else, and for an object that cannot be stored (a number
/// JSON has no form for, keys that clash, nesting past [_maxStoredDepth]), so a
/// malformed value costs the fields and never the dance or the file.
String? storedEcdFields(Object? raw) {
  if (raw is! Map || _nestsPast(raw, _maxStoredDepth)) return null;
  try {
    return canonicalJson(normalizeShareableJson(raw));
  } on FormatException {
    // diagnostics: silent — the dance reads by its shape.
    return null;
  } on ShareableJsonKeyCollision {
    // diagnostics: silent — as above.
    return null;
  }
}

const int _maxStoredDepth = 32;

/// Whether [value] nests deeper than [levels]. Goes no deeper than that, so a
/// hostile file cannot exhaust the stack.
bool _nestsPast(Object? value, int levels) {
  final Iterable<Object?> children = switch (value) {
    Map() => value.values,
    List() => value,
    _ => const [],
  };
  return (value is Map || value is List) &&
      (levels == 0 || children.any((child) => _nestsPast(child, levels - 1)));
}

/// Whether [text] is an order couples can finish in: each of the first 2 to 9
/// couples once, such as `3142`. `''` states none.
bool isEcdPermutation(String text) {
  if (text.isEmpty) return true;
  if (text.length < 2 || text.length > 9) return false;
  final sorted = text.split('')..sort();
  return sorted.join() == '123456789'.substring(0, text.length);
}

final RegExp _becketWords = RegExp(
  r'^becket(\s+ccw)?\s*(?:;\s*|$)',
  caseSensitive: false,
);

/// The Becket the words at the start of [detail] state, as the app has always
/// written them ("Becket", "Becket CCW", then `; ` and any more).
EcdBecket? ecdBecketOf(String? detail) {
  final match = _becketWords.firstMatch(detail ?? '');
  if (match == null) return null;
  return match[1] == null ? EcdBecket.clockwise : EcdBecket.counterclockwise;
}

/// What [detail] says beyond the Becket words its fields already hold; null
/// when nothing.
String? ecdDetailBeyondFields(String? detail) {
  final rest = detail?.replaceFirst(_becketWords, '');
  return rest == null || rest.isEmpty ? null : rest;
}

/// [detail] with the words for [becket] at its start in place of any it had;
/// null when nothing is left.
String? ecdDetailWithBecket(String? detail, EcdBecket? becket) {
  final rest = ecdDetailBeyondFields(detail?.trim());
  final words = switch (becket) {
    null => null,
    EcdBecket.counterclockwise => 'Becket CCW',
    EcdBecket.clockwise || EcdBecket.unspecified => 'Becket',
  };
  if (words == null) return rest;
  return rest == null ? words : '$words; $rest';
}
