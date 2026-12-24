import '../model/ecd_formation_fields.dart';
import '../model/formation.dart';
import 'filter.dart';

/// The SQL function an [EcdSetFilter] reads a formation through:
/// `cc_ecd_set(shape, improper, detail, fields)` is [ecdSetOfColumns] of a
/// dance's formation columns.
///
/// `applyCompendiumSqliteSetup` registers it on every connection; one opened
/// without that setup fails the filter with "no such function".
const String ecdSetSqlFunction = 'cc_ecd_set';

/// What a dance's stored formation states, as [EcdFormationFields.encode]
/// writes it, or null when [shape] is not a shape this build knows.
///
/// It reads by [Formation.fields], the rule every label reads by, so a dance
/// that stores only a shape is found by what the shape says, and fields that no
/// longer agree with the shape are ignored.
String? ecdSetOfColumns(
  Object? shape,
  Object? improper,
  Object? detail,
  Object? fields,
) {
  final known = FormationShape.values.asNameMap()[shape];
  if (known == null) return null;
  return Formation(
    known,
    improper: improper == 1,
    detail: detail is String ? detail : null,
    fieldsJson: fields is String ? fields : null,
  ).fields.encode();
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
