/// The silent upgrade of borrowed figures to their twins (ADR-010 §4.6): a
/// figure of another form in a contra or English dance, which a twin in the
/// dance's own form maps fully ([FigureCounterparts.fullTwin]), is rewritten
/// as that twin, keeping its beats, note and the rest of the row. A figure
/// with no stored count keeps its length, in an English dance in bars of the
/// dance's meter ([twinOf]), except a step of an English sequence, which
/// takes a share of the sequence's span and so keeps stating none.
///
/// This file holds the pure rewrite and the fingerprint of the twin tables
/// that gates the one-time pass over a collection. Where it runs (a save or
/// import, after a sync apply, and that pass) is `DanceRepository`'s and
/// `CompendiumRepositories.ensureMigrated`'s business.
library;

import 'package:meta/meta.dart';

import '../model/bar_count.dart';
import '../model/dance.dart';
import '../model/enums.dart';
import '../model/figure.dart';
import '../model/figure_source.dart';
import '../sync/canonical_json.dart';
import 'figure_counterparts.dart';
import 'sequence_span.dart';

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
/// meanwhiles and modifiers as at the top level. Its bars are counted by
/// [danceBeatsPerBarForTwins], so a contra figure that states no count keeps
/// its length in bars in an English dance's meter; a step of an English
/// sequence that states none keeps stating none, as its time is a share of
/// the sequence's span ([sequenceSpanIssue]), not its own usual count.
///
/// Only twins are applied: nothing is read again from its words. A figure of the dance's own
/// form is never changed, nor a figure no twin maps fully (ADR-010 §4.5,
/// case 3), nor the dance's form: a dance stored as contra that is really
/// English keeps its contra figures. A dance of a form that does not borrow
/// ([FigureCounterparts.borrowingForms]; every form borrows, as shipped) is
/// returned as it is, as is a dance whose figures could not be read
/// ([UnreadableFigures]). No twin table maps into or out of squares yet
/// (ADR-010 §9), so a square dance's figures, and square calls, are never
/// upgraded.
///
/// Idempotent: a twin is a figure of the dance's own form, so a second run
/// changes nothing.
BorrowedTwinUpgrade upgradeBorrowedTwins(
  Dance dance, {
  FigureCounterparts? counterparts,
}) {
  final c = counterparts ?? shippedCounterparts;
  if (!c.borrowingForms.contains(dance.form)) {
    return BorrowedTwinUpgrade(dance, 0);
  }
  final figures = switch (dance.figuresSource) {
    DecodedFigures(:final figures) => figures,
    UnreadableFigures() => null,
  };
  if (figures == null) return BorrowedTwinUpgrade(dance, 0);
  final result = upgradeBorrowedTwinFigures(figures, dance, counterparts: c);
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
  final beatsPerBar = danceBeatsPerBarForTwins(dance);
  for (var i = 0; i < figures.length; i++) {
    final result = _upgrade(
      figures[i],
      dance.form,
      counterparts,
      beatsPerBar: beatsPerBar,
    );
    if (result == null) continue;
    next ??= List<Figure>.of(figures);
    next[i] = result.figure;
    upgraded += result.count;
  }
  return next == null ? null : (figures: next, upgraded: upgraded);
}

/// [figure] as a save would store it in a dance of [form] whose bars hold
/// [beatsPerBar] beats ([danceBeatsPerBarForTwins] of the dance; null where
/// it has no one bar length): rewritten as the twin that maps it fully,
/// inside containers as at the top level, or null when nothing in it
/// changes. The rule of [upgradeBorrowedTwins] for one figure, for a caller
/// that holds a figure and a form but no [Dance], such as dedupe comparing
/// an incoming body with a stored one (`choreographyFingerprint`).
Figure? upgradeBorrowedTwinFigure(
  Figure figure,
  DanceForm form, {
  required int? beatsPerBar,
  FigureCounterparts? counterparts,
}) {
  final c = counterparts ?? shippedCounterparts;
  if (!c.borrowingForms.contains(form)) return null;
  return _upgrade(figure, form, c, beatsPerBar: beatsPerBar)?.figure;
}

/// The beats in one bar of [dance] that the upgrade counts a borrowed
/// figure's length in ([twinOf]): the bar its editor, Perform and exports
/// count by ([danceBeatsPerBar]: the stated count, else the meter, else the
/// phrases' one beats per bar, so the standard structure's 2 where neither
/// is stated), or null for a dance not English or whose phrases differ in
/// beats per bar, where the count is kept as it is.
int? danceBeatsPerBarForTwins(Dance dance) => danceBeatsPerBar(
  dance.form,
  dance.phraseStructure,
  meter: dance.meter,
  beatsPerBar: dance.beatsPerBar,
);

// Each leaf of a container is upgraded in place; only a twin is applied at a
// leaf, with no re-reading of words, so a leaf never becomes a container.
({Figure figure, int count})? _upgrade(
  Figure figure,
  DanceForm form,
  FigureCounterparts counterparts, {
  required int? beatsPerBar,
  bool keepUnstatedCount = false,
}) {
  if (figure.isContainer) {
    final children = figure.subFigures;
    // A step of a sequence that states one span for its steps
    // ([formHasSequenceSpan]) and states no count of its own takes the span's
    // share ([sequenceSpanIssue]), not its home move's usual count: it keeps
    // stating none. Only the sequence's own steps share its span: a
    // meanwhile's sides and a modifier's figures carry a count that is never
    // counted, and a step that is itself a container states its own.
    final sharesSpan = figure.isSequence && formHasSequenceSpan(form);
    List<Figure>? next;
    var count = 0;
    for (var i = 0; i < children.length; i++) {
      final result = _upgrade(
        children[i],
        form,
        counterparts,
        beatsPerBar: beatsPerBar,
        keepUnstatedCount: sharesSpan,
      );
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
  final twin = counterparts.fullTwin(
    figure,
    form,
    beatsPerBar: beatsPerBar,
    keepUnstatedCount: keepUnstatedCount,
  );
  return twin == null ? null : (figure: twin, count: 1);
}

/// Bumped when the upgrade itself changes what it does to a figure the same
/// tables map, so a build with such a change passes over the collection again
/// though its tables are unchanged.
///
/// 2: a figure with no stored count keeps its length in bars of an English
/// dance's meter (ADR-010 §4.6, 13 December 2026), and a step of an English
/// sequence with no stored count keeps none (ADR-010 §9 step 5). The pass that reruns for
/// it upgrades figures still borrowed; a dance version 1 already upgraded
/// holds its own form's figures and is not changed again.
const int _upgradeAlgorithmVersion = 2;

/// [_upgradeAlgorithmVersion], for a test that it has not gone back to a
/// version an earlier build stored ([twinTablesFingerprint] hashes it).
@visibleForTesting
const int borrowedTwinUpgradeAlgorithmVersion = _upgradeAlgorithmVersion;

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
