import 'dart:math' as math;

import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../data/figure_count_format.dart';
import 'bar_timing.dart';

/// The dance whose figure counts are written below it (#2231): its [form]
/// picks the format ([FigureCountFormatScope]) and its [structure] numbers a
/// bar range ([FigureCountFormat.barRange]).
///
/// [BarTimingScope.forDance] puts one above a dance's figures, and the editor
/// one above its figure list. Absent, a count reads as [timingLabel] gives it,
/// as before #2231.
class FigureCountScope extends InheritedWidget {
  const FigureCountScope({
    super.key,
    required this.form,
    required this.structure,
    required super.child,
  });

  final DanceForm form;
  final PhraseStructure structure;

  static FigureCountScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<FigureCountScope>();

  @override
  bool updateShouldNotify(FigureCountScope oldWidget) =>
      form != oldWidget.form || structure != oldWidget.structure;
}

/// The format of the counts below [context], or null outside a
/// [FigureCountScope].
FigureCountFormat? _formatOf(BuildContext context) {
  final scope = FigureCountScope.maybeOf(context);
  return scope == null ? null : FigureCountFormatScope.of(context, scope.form);
}

/// The bars a figure of [beats] spans, where the counts below [context] are
/// written as bar ranges and the range can be stated exactly ([barRangeAt]).
({int first, int last})? _barRange(
  BuildContext context,
  int beats,
  int? startBeat,
) {
  final timing = BarTimingScope.maybeOf(context)?.timing;
  final structure = FigureCountScope.maybeOf(context)?.structure;
  if (timing == null || structure == null) return null;
  return barRangeAt(
    timing,
    structure,
    startBeat ?? FigureStartScope.startOf(context),
    beats,
  );
}

/// A figure's count as its row shows it, before the figure's words: in the
/// format the user chose for the dance's form (Settings › Collection › Figure
/// counts, #2231). Bars are read from [startBeat], or the start of the figure
/// [context] is in ([FigureStartScope]), as [timingLabel] reads them.
///
/// Only the visible label. [figureCountSemantics] is what a screen reader
/// hears, and exports, hints and errors keep [timingLabel]'s words.
String figureCountLabel(BuildContext context, int beats, {int? startBeat}) {
  final l10n = AppLocalizations.of(context);
  return switch (_formatOf(context)) {
    null ||
    FigureCountFormat.bars => timingLabel(context, beats, startBeat: startBeat),
    FigureCountFormat.beats => l10n.danceFigureBeats(beats),
    FigureCountFormat.number => '$beats',
    FigureCountFormat.parenthesized => l10n.danceFigureCountParenthesized(
      beats,
    ),
    FigureCountFormat.barRange => switch (_barRange(
      context,
      beats,
      startBeat,
    )) {
      null => timingLabel(context, beats, startBeat: startBeat),
      (:final first, :final last) when first == last => '$first',
      (:final first, :final last) => l10n.danceFigureBarRange(first, last),
    },
  };
}

/// What a screen reader hears for the count [figureCountLabel] shows: always
/// in words, in the unit the row shows ("8 beats" for "(8)", "bars 5 to 8" for
/// "5–8"), since a bare number or a dash read aloud says nothing about it. With
/// [uncounted], a figure left out of the dance's count, it says that too, as
/// [NotCountedMark] shows it.
String figureCountSemantics(
  BuildContext context,
  int beats, {
  int? startBeat,
  bool uncounted = false,
}) {
  final l10n = AppLocalizations.of(context);
  final count = switch (_formatOf(context)) {
    null ||
    FigureCountFormat.bars => timingLabel(context, beats, startBeat: startBeat),
    FigureCountFormat.beats ||
    FigureCountFormat.number ||
    FigureCountFormat.parenthesized => l10n.danceFigureBeats(beats),
    FigureCountFormat.barRange => switch (_barRange(
      context,
      beats,
      startBeat,
    )) {
      null => timingLabel(context, beats, startBeat: startBeat),
      (:final first, :final last) when first == last =>
        l10n.danceFigureBarSemantic(first),
      (:final first, :final last) => l10n.danceFigureBarRangeSemantic(
        first,
        last,
      ),
    },
  };
  return uncounted ? l10n.danceFigureNotCounted(count) : count;
}

/// The width of the count column before a figure's words, in [style] at the
/// text scale of [context]: wide enough for a two-digit count in the chosen
/// format and for the count it falls back to, so the words of every row start
/// at the same place and a count's width does not depend on the dance. A
/// longer count (three digits) wraps in its column.
double figureCountColumnWidth(BuildContext context, TextStyle? style) {
  final l10n = AppLocalizations.of(context);
  // A count in bars falls back to beats where it is no whole number of half
  // bars, and a bar range to that count where no range is exact, so
  // the column is wide enough for the fallback too.
  final bars = l10n.danceFigureBars('88½', 177, 88);
  final beats = l10n.danceFigureBeats(88);
  final probes = switch (_formatOf(context)) {
    null => [timingLabel(context, 88)],
    FigureCountFormat.beats => [beats],
    FigureCountFormat.number => const ['88'],
    FigureCountFormat.parenthesized => [l10n.danceFigureCountParenthesized(88)],
    FigureCountFormat.bars => [bars, beats],
    FigureCountFormat.barRange => [
      l10n.danceFigureBarRange(88, 88),
      bars,
      beats,
    ],
  };
  var width = 0.0;
  for (final probe in probes) {
    final painter = TextPainter(
      text: TextSpan(text: probe, style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    width = math.max(width, painter.width.ceilToDouble());
    painter.dispose();
  }
  return width;
}

/// A figure's count in its column before the figure's words
/// ([figureCountLabel], [figureCountColumnWidth]), end-aligned so the digits
/// of every row line up. Measured in the text scale of its own [context], so a
/// caller that clamps the label's scale clamps its column with it.
///
/// Excluded from a selection: the count is chrome around the figure, and
/// copying it would put stray digits between the lines of figure text.
class FigureCountCell extends StatelessWidget {
  const FigureCountCell({super.key, required this.label, required this.style});

  final String label;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => SelectionContainer.disabled(
    child: SizedBox(
      width: figureCountColumnWidth(context, style),
      child: Text(label, textAlign: TextAlign.end, style: style),
    ),
  );
}

/// "not counted", in [style], under the words of a figure left out of the
/// dance's count (ADR-014 §5), on the dance's page and in Perform as in the
/// editor. The row's own semantics say it ([figureCountSemantics]).
///
/// Excluded from a selection, as the count it is about is ([FigureCountCell]).
class NotCountedMark extends StatelessWidget {
  const NotCountedMark({super.key, required this.style});

  final TextStyle? style;

  @override
  Widget build(BuildContext context) => SelectionContainer.disabled(
    child: Text(
      AppLocalizations.of(context).danceEditorNotCounted,
      style: style,
    ),
  );
}
