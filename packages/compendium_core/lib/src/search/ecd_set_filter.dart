import 'dart:convert';

import '../model/ecd_formation_fields.dart';
import '../model/formation.dart';
import 'filter.dart';

/// The SQL function an [EcdSetFilter] compiles to:
/// `cc_ecd_set(shape, improper, detail, fields, choices)` is
/// [ecdSetMatchesColumns] of a dance's formation columns and the filter's
/// [ecdSetChoicesJson], as text.
///
/// `applyCompendiumSqliteSetup` registers it on every connection; one opened
/// without that setup fails the filter with "no such function".
const String ecdSetSqlFunction = 'cc_ecd_set';

/// Whether a dance's stored formation meets [choices].
///
/// It reads by [Formation.fields], the rule every label reads by, so a dance
/// that stores only a shape is found by what the shape says, and fields that no
/// longer agree with the shape are ignored. A shape this build does not know
/// matches nothing.
bool ecdSetMatchesColumns(
  Object? shape,
  Object? improper,
  Object? detail,
  Object? fields,
  Object? choices,
) {
  final known = FormationShape.values.asNameMap()[shape];
  if (known == null || choices is! String) return false;
  return _filterOf(choices).matches(
    Formation(
      known,
      improper: improper == 1,
      detail: detail is String ? detail : null,
      fieldsJson: fields is String ? fields : null,
    ).fields,
  );
}

/// The filter last read by [_filterOf]: one query asks about every dance with
/// the same choices.
(String, EcdSetFilter)? _lastRead;

EcdSetFilter _filterOf(String choices) {
  final last = _lastRead;
  if (last != null && last.$1 == choices) return last.$2;
  final set = EcdSetSelections();
  final problem = readEcdSetChoices(jsonDecode(choices), set);
  if (problem != null) throw ArgumentError.value(choices, 'choices', problem);
  final filter = set.toFilter();
  _lastRead = (choices, filter);
  return filter;
}

/// [filter]'s choices as JSON, for a saved search and for [ecdSetSqlFunction]:
/// a list for each field with a choice, under the name the formation's own
/// fields use ([EcdFormationFields.toJson]). [readEcdSetChoices] reads it.
Map<String, Object?> ecdSetChoicesJson(EcdSetFilter filter) => {
  if (filter.sizes.isNotEmpty)
    'setSize': [for (final s in filter.sizes) s.wireValue],
  if (filter.units.isNotEmpty) 'unit': [for (final u in filter.units) u.name],
  if (filter.minorSets.isNotEmpty)
    'minorSet': [for (final m in filter.minorSets) m.wireName],
  if (filter.improperCouples.isNotEmpty)
    'improperCouples': filter.improperCouples,
  if (filter.improperUnstated) 'improperUnstated': true,
  if (filter.beckets.isNotEmpty)
    'becket': [for (final b in filter.beckets) b.name],
};

/// Adds the choices [raw] holds ([ecdSetChoicesJson]) to [into], strictly.
/// Returns null, or what is wrong with it: a size, unit or minor set that is
/// `unspecified` is not a choice, and neither is a map with none.
String? readEcdSetChoices(Object? raw, EcdSetSelections into) {
  if (raw is! Map) return 'not an object';
  String? problem;
  void each<T>(String key, Set<T> values, T? Function(Object? item) read) {
    if (!raw.containsKey(key)) return;
    final list = raw[key];
    if (list is! List) {
      problem ??= '$key is not a list';
      return;
    }
    // No field has more: a size is `many` or a number up to the largest set.
    if (list.length > kMaxEcdSetSize + 1) {
      problem ??= '$key has too many choices';
      return;
    }
    for (final item in list) {
      final value = item == null ? null : read(item);
      if (value == null) {
        problem ??= '$key holds what is not a choice';
        return;
      }
      values.add(value);
    }
  }

  for (final key in raw.keys) {
    switch (key) {
      case 'setSize':
        each(key as String, into.sizes, (item) {
          final size = EcdSetSize.fromWire(item);
          return size == EcdSetSize.unspecified ? null : size;
        });
      case 'unit':
        each(key as String, into.units, (item) {
          final unit = EcdSetUnit.values.asNameMap()[item];
          return unit == EcdSetUnit.unspecified ? null : unit;
        });
      case 'minorSet':
        each(
          key as String,
          into.minorSets,
          (item) => EcdMinorSet.values
              .where((v) => v != EcdMinorSet.unspecified && v.wireName == item)
              .firstOrNull,
        );
      case 'improperCouples':
        each(
          key as String,
          into.improperCouples,
          (item) =>
              item is int && item >= 1 && item <= kMaxEcdSetSize ? item : null,
        );
      case 'improperUnstated':
        final flag = raw[key];
        if (flag is bool) {
          into.improperUnstated = flag;
        } else {
          problem ??= '$key is not a boolean';
        }
      case 'becket':
        each(
          key as String,
          into.beckets,
          (item) => EcdBecket.values.asNameMap()[item],
        );
      default:
        problem ??= 'unknown key "$key"';
    }
  }
  return problem ?? (into.isEmpty ? 'no choice' : null);
}

/// The Filters panel's **More about the set** choices (ADR-009 stage 2b): what
/// an English dance's formation states, field by field. Choices within one
/// field are OR-ed and the fields are AND-ed, as separate facets are.
///
/// "Unstated" is not a choice, except where a dance states part of a fact: it
/// starts improper but not which couples ([improperUnstated]), or it is a
/// Becket but not which way ([EcdBecket.unspecified]).
class EcdSetSelections {
  final Set<EcdSetSize> sizes = {};
  final Set<EcdSetUnit> units = {};
  final Set<EcdMinorSet> minorSets = {};

  /// Couples that start improper, by number. A dance matches when any of them
  /// does, whether or not others do too.
  final Set<int> improperCouples = {};

  /// Dances that start improper without saying which couples. One more choice
  /// beside [improperCouples].
  bool improperUnstated = false;

  final Set<EcdBecket> beckets = {};

  bool get isEmpty => count == 0;
  bool get isNotEmpty => count != 0;

  /// How many choices are made, one per chip.
  int get count =>
      sizes.length +
      units.length +
      minorSets.length +
      improperCouples.length +
      (improperUnstated ? 1 : 0) +
      beckets.length;

  void clear() {
    sizes.clear();
    units.clear();
    minorSets.clear();
    improperCouples.clear();
    improperUnstated = false;
    beckets.clear();
  }

  /// Adds what [fields] states, to collect the choices a collection offers.
  void addStated(EcdFormationFields fields) {
    if (fields.setSize != EcdSetSize.unspecified) sizes.add(fields.setSize);
    if (fields.unit != EcdSetUnit.unspecified) units.add(fields.unit);
    if (fields.minorSet != EcdMinorSet.unspecified) {
      minorSets.add(fields.minorSet);
    }
    improperCouples.addAll(fields.improperCouples);
    if (fields.improperUnstated) improperUnstated = true;
    if (fields.becket case final becket?) beckets.add(becket);
  }

  /// Adds every choice of [other].
  void addAll(EcdSetSelections other) {
    sizes.addAll(other.sizes);
    units.addAll(other.units);
    minorSets.addAll(other.minorSets);
    improperCouples.addAll(other.improperCouples);
    improperUnstated |= other.improperUnstated;
    beckets.addAll(other.beckets);
  }

  /// [sizes] in the order a list shows them: as many as will, then by number.
  List<EcdSetSize> get sortedSizes =>
      sizes.toList()..sort((a, b) => (a.count ?? 0).compareTo(b.count ?? 0));

  List<EcdSetUnit> get sortedUnits => _byIndex(units);
  List<EcdMinorSet> get sortedMinorSets => _byIndex(minorSets);
  List<int> get sortedImproperCouples => improperCouples.toList()..sort();
  List<EcdBecket> get sortedBeckets => _byIndex(beckets);

  static List<T> _byIndex<T extends Enum>(Set<T> values) =>
      values.toList()..sort((a, b) => a.index.compareTo(b.index));

  /// The choices as a filter; only while [isNotEmpty].
  EcdSetFilter toFilter() => EcdSetFilter(
    sizes: sortedSizes,
    units: sortedUnits,
    minorSets: sortedMinorSets,
    improperCouples: sortedImproperCouples,
    improperUnstated: improperUnstated,
    beckets: sortedBeckets,
  );
}
