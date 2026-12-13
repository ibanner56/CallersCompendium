/// The silent upgrade of borrowed figures to their twins (ADR-010 §4.6): a
/// figure of another form in a contra or English dance, which a twin in the
/// dance's own form maps fully ([FigureCounterparts.fullTwin]), is rewritten
/// as that twin, keeping its beats, note and the rest of the row.
///
/// This file holds the pure rewrite and the fingerprint of the twin tables
/// that gates the one-time pass over a collection. Where it runs (a save or
/// import, after a sync apply, and that pass) is `DanceRepository`'s and
/// `CompendiumRepositories.ensureMigrated`'s business.
library;

import 'package:meta/meta.dart';

import '../model/dance.dart';
import '../model/enums.dart';
import '../model/figure.dart';
import '../model/figure_source.dart';
import '../sync/canonical_json.dart';
import 'figure_counterparts.dart';

/// What [upgradeBorrowedTwins] did to one dance.
@immutable
final class BorrowedTwinUpgrade {
  const BorrowedTwinUpgrade(this.dance, this.upgraded);

  /// The dance after the upgrade: the input dance itself when no figure
  /// changed.
  final Dance dance;

  /// How many figures (leaves, counted inside containers too) became their
  /// twins.
  final int upgraded;

  /// Whether any figure changed.
  bool get changed => upgraded > 0;
}

/// [dance] with each borrowed figure that a twin in its own form maps fully
/// rewritten as that twin ([FigureCounterparts.fullTwin]), inside sequences,
/// meanwhiles and modifiers as at the top level.
///
/// Only twins are applied: nothing is read again from its words, unlike
/// "Convert English dances" (`migrateEcdDance`). A figure of the dance's own
/// form is never changed, nor a figure no twin maps fully (ADR-010 §4.5,
/// case 3), nor the dance's form: a dance stored as contra that is really
/// English keeps its contra figures. Only contra and English dances borrow
/// ([borrowingForms], §4.8), so a square dance is returned as it is, as is a
/// dance whose figures could not be read ([UnreadableFigures]).
///
/// Idempotent: a twin is a figure of the dance's own form, so a second run
/// changes nothing.
BorrowedTwinUpgrade upgradeBorrowedTwins(
  Dance dance, {
  FigureCounterparts? counterparts,
}) {
  if (!borrowingForms.contains(dance.form)) {
    return BorrowedTwinUpgrade(dance, 0);
  }
  final figures = switch (dance.figuresSource) {
    DecodedFigures(:final figures) => figures,
    UnreadableFigures() => null,
  };
  if (figures == null) return BorrowedTwinUpgrade(dance, 0);
  final result = upgradeBorrowedTwinFigures(
    figures,
    dance,
    counterparts: counterparts ?? shippedCounterparts,
  );
  if (result == null) return BorrowedTwinUpgrade(dance, 0);
  return BorrowedTwinUpgrade(
    dance.copyWith(figures: result.figures),
    result.upgraded,
  );
}

/// [figures] of [dance] with their fully mapped borrowed figures upgraded,
/// and how many were; null when none is. See [upgradeBorrowedTwins].
({List<Figure> figures, int upgraded})? upgradeBorrowedTwinFigures(
  List<Figure> figures,
  Dance dance, {
  required FigureCounterparts counterparts,
}) {
  List<Figure>? next;
  var upgraded = 0;
  for (var i = 0; i < figures.length; i++) {
    final result = _upgrade(figures[i], dance.form, counterparts);
    if (result == null) continue;
    next ??= List<Figure>.of(figures);
    next[i] = result.figure;
    upgraded += result.count;
  }
  return next == null ? null : (figures: next, upgraded: upgraded);
}

/// [figure] as a save would store it in a dance of [form]: rewritten as the
/// twin that maps it fully, inside containers as at the top level, or null
/// when nothing in it changes. The rule of [upgradeBorrowedTwins] for one
/// figure, for a caller that holds a figure and a form but no [Dance], such
/// as dedupe comparing an incoming body with a stored one
/// (`choreographyFingerprint`).
Figure? upgradeBorrowedTwinFigure(
  Figure figure,
  DanceForm form, {
  FigureCounterparts? counterparts,
}) {
  if (!borrowingForms.contains(form)) return null;
  return _upgrade(figure, form, counterparts ?? shippedCounterparts)?.figure;
}

// The recursion of `_convert` in ecd_migration.dart, with only a twin applied
// at a leaf: no re-reading of words, and so no reading that is a container.
({Figure figure, int count})? _upgrade(
  Figure figure,
  DanceForm form,
  FigureCounterparts counterparts,
) {
  if (figure.isContainer) {
    final children = figure.subFigures;
    List<Figure>? next;
    var count = 0;
    for (var i = 0; i < children.length; i++) {
      final result = _upgrade(children[i], form, counterparts);
      if (result == null) continue;
      next ??= List<Figure>.of(children);
      next[i] = result.figure;
      count += result.count;
    }
    if (next == null) return null;
    return (
      figure: figure.copyWith(
        params: {...figure.params, 'figures': List<Figure>.unmodifiable(next)},
      ),
      count: count,
    );
  }
  final twin = counterparts.fullTwin(figure, form);
  return twin == null ? null : (figure: twin, count: 1);
}

/// Bumped when the upgrade itself changes what it does to a figure the same
/// tables map, so a build with such a change passes over the collection again
/// though its tables are unchanged.
const int _upgradeAlgorithmVersion = 1;

/// A fingerprint of [tables]: the lowercase hex SHA-256 of a canonical JSON
/// rendering of every table's forms, its sources, each source's twin and
/// mapping (carried, stated, filled, declined and kept values) and the
/// table's no-op and unstated values, with the tables sorted by their pair
/// of forms and every set sorted, so registration order and set order do
/// not change it.
///
/// The marker `borrowedTwinUpgradeFingerprintKey` holds this for the shipped
/// tables once the pass over the collection has run, and the pass runs again
/// whenever it differs (the maintainer's decision, ADR-010 §9 step 5): a
/// build that adds, removes or changes a twin entry passes over the
/// collection once more.
String twinTablesFingerprint(Iterable<FigureTwinTable> tables) {
  final sorted = tables.toList()
    ..sort(
      (a, b) => '${a.from.name}>${a.to.name}'.compareTo(
        '${b.from.name}>${b.to.name}',
      ),
    );
  return contentHash({
    'version': _upgradeAlgorithmVersion,
    'tables': [
      for (final table in sorted)
        {
          'from': table.from.name,
          'to': table.to.name,
          'noOpValues': _json(table.noOpValues),
          'unstatedValues': _json(table.unstatedValues),
          'twins': {
            for (final MapEntry(key: source, value: twin)
                in table.twins.entries)
              source: {
                'id': twin.id,
                'carried': _json(twin.carried),
                'stated': _json(twin.stated),
                'fill': _json(twin.fill),
                'declines': _json(twin.declines),
                'keeps': _json(twin.keeps),
              },
          },
        },
    ],
  });
}

/// The fingerprint of the twin tables this build ships.
final String shippedTwinTablesFingerprint = twinTablesFingerprint(
  shippedCounterparts.twinTables,
);

/// [value] in the JSON value domain [contentHash] takes: a set as a sorted
/// list, a map's values likewise.
Object? _json(Object? value) => switch (value) {
  null || bool() || num() || String() => value,
  final Set<Object?> set => [
    for (final v in set) _json(v),
  ]..sort((a, b) => canonicalJson(a).compareTo(canonicalJson(b))),
  final List<Object?> list => [for (final v in list) _json(v)],
  final Map<Object?, Object?> map => {
    for (final MapEntry(:key, :value) in map.entries) '$key': _json(value),
  },
  _ => throw ArgumentError.value(value, 'value', 'not a twin table value'),
};
