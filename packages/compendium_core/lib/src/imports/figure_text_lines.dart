import '../model/figure.dart';
import '../taxonomy/taxonomy_registry.dart' show shippedTaxonomies;
import 'free_text_entry.dart' show maxFreeTextEntryLength;

/// A phrase label at the start of a line (`A1`…`C2`), with an optional
/// closing mark (`A1.`, `B2:`, `A1)`, `B1-`), then the rest of the line.
/// Built once: the Caller's Companion text adapter runs it on every line of a
/// file.
final RegExp _leadingPhraseLabel = RegExp(
  r'^([ABC][12])\b[.:)\-]?\s*(.*)$',
  caseSensitive: false,
);

/// Splits a leading phrase label (`A1`…`C2`, any case, optionally followed by
/// `.`, `:`, `)` or `-`) from the rest of [line]. Returns the label upper-cased
/// and the trimmed rest, or `(null, line)` when [line] does not open with one.
///
/// A label must stand as its own word: `A12 …` and `B1s …` are not labelled.
/// Shared by the Caller's Companion text adapter, which reads its sections
/// from these labels, and the dance editor's **Add figures from text** sheet
/// (#2326), which drops them from contra and square lines before parsing,
/// except a corner code (`C2 corner …`, [splitFigureTextLines]).
(String?, String) splitPhraseLabel(String line) {
  final match = _leadingPhraseLabel.firstMatch(line);
  if (match == null) return (null, line);
  return (match.group(1)!.toUpperCase(), match.group(2)!.trim());
}

/// Most lines the **Add figures from text** sheet reads at once (#2326). A
/// card or a dance's figure list is a few dozen lines; this is far beyond any
/// real dance, and keeps a hostile or mistaken paste from driving thousands of
/// parses. Counted over non-empty lines only.
const int maxFigureTextLines = 200;

/// Most characters the **Add figures from text** sheet reads at once (#2326).
/// Each line is also held to [maxFreeTextEntryLength] by the parser itself.
const int maxFigureTextLength = 20000;

/// Why [splitFigureTextLines] read nothing.
enum FigureTextRefusal {
  /// The text is longer than [maxFigureTextLength].
  tooLong,

  /// The text holds more than [maxFigureTextLines] figure lines.
  tooManyLines,

  /// A line is longer than [maxFreeTextEntryLength], which the parser would
  /// read as nothing.
  lineTooLong,
}

/// One figure line of the **Add figures from text** sheet, ready for
/// `parseFreeTextFigureEntry`.
class FigureTextLine {
  const FigureTextLine({
    required this.text,
    this.label,
    this.sharedBeats,
    this.progression = false,
  });

  /// What the parser reads: the trimmed line, with any phrase label that
  /// [splitFigureTextLines] dropped removed, and for a card line
  /// ([sharedBeats]) its count and progression mark.
  final String text;

  /// The phrase label dropped from the line's start, or null when none was.
  final String? label;

  /// For a line of this app's own dance card (a phrase label, two spaces, and
  /// a count in beats at the end: `A1  circle left (8 beats)`), that count;
  /// null for any other line. A card line that calls several figures with one
  /// count (`A1  partner swing; cast down (8 beats)`, #2602) means the count
  /// for all of them, where typed entry reads a count at the end of a `;` line
  /// as the last figure's own (#1870), so the sheet reads it with
  /// [figuresSharingCardCount]. Typed entry does not read the card's
  /// progression mark either, which [progression] carries instead.
  final int? sharedBeats;

  /// Whether a card line ([sharedBeats]) ended with the progression mark.
  final bool progression;

  /// What to hand typed entry: [text], with a card line's count leading it,
  /// where typed entry gives it to the first figure.
  String get parseText => sharedBeats == null ? text : '($sharedBeats) $text';

  @override
  bool operator ==(Object other) =>
      other is FigureTextLine &&
      other.text == text &&
      other.label == label &&
      other.sharedBeats == sharedBeats &&
      other.progression == progression;

  @override
  int get hashCode => Object.hash(text, label, sharedBeats, progression);

  @override
  String toString() => 'FigureTextLine($label, $text)';
}

/// [figures], typed entry's reading of [line]'s [FigureTextLine.parseText],
/// as the card line meant them: every figure after the first that states no
/// count shares the line's (stores 0), and the last takes the line's
/// progression mark. Any other line's figures, and a reading that kept the
/// line as one custom, are returned as they are.
List<Figure> figuresSharingCardCount(
  List<Figure> figures,
  FigureTextLine line,
) {
  if (line.sharedBeats == null || figures.length < 2) {
    return figures.length == 1 && line.progression
        ? [figures.single.copyWith(progression: true)]
        : figures;
  }
  return [
    for (final (i, figure) in figures.indexed)
      () {
        var f = figure;
        final takesBeats =
            shippedTaxonomies.anyForm
                .resolve(f.move)
                ?.params
                .containsKey('beats') ??
            false;
        if (i > 0 && takesBeats && !f.params.containsKey('beats')) {
          f = f.copyWith(params: {...f.params, 'beats': 0});
        }
        if (i == figures.length - 1 && line.progression) {
          f = f.copyWith(progression: true);
        }
        return f;
      }(),
  ];
}

/// A card line's count and mark at its end: `… (8 beats)`, `… (8 beats) ¶`.
final RegExp _cardCount = RegExp(r'\s*\((\d{1,2}) beats?\)( ¶)?$');

/// A phrase label as the card writes one: the label, then exactly two spaces.
final RegExp _cardLabel = RegExp(r'^[A-Za-z][0-9]{1,2} {2}\S');

/// The result of [splitFigureTextLines]: the lines to parse, or why there are
/// none.
class FigureTextLines {
  const FigureTextLines._(this.lines, this.refusal);

  /// The figure lines, in order. Empty when [refusal] is set.
  final List<FigureTextLine> lines;

  /// Set when the text was over a cap and nothing was read.
  final FigureTextRefusal? refusal;
}

/// Splits [text] typed or pasted into the **Add figures from text** sheet
/// (#2326) into figure lines: one per non-empty line, trimmed. A line that is
/// only a phrase label (`A1`) is skipped. With [dropPhraseLabels] (contra
/// and square dances), a leading `A1`…`C2` label is dropped so the parser
/// sees the line without it. English dances keep the label, because the
/// parser reads one in front of a bar range (`A1 1-8 lead up`). A `C1` or
/// `C2` followed by `corner` or `corners` is a corner dancer, as The Caller's
/// Box writes one (`C2 corner allemande left 1`), not a label, so it is kept
/// and the line is read as the Move box reads it.
///
/// The text is untrusted input, as an import is: text over
/// [maxFigureTextLength] characters, with more than [maxFigureTextLines]
/// figure lines, or with a line over [maxFreeTextEntryLength] characters (which
/// the parser would read as nothing), is refused whole, so nothing from it is
/// inserted.
FigureTextLines splitFigureTextLines(
  String text, {
  required bool dropPhraseLabels,
}) {
  if (text.length > maxFigureTextLength) {
    return const FigureTextLines._([], FigureTextRefusal.tooLong);
  }
  final lines = <FigureTextLine>[];
  for (final raw in text.split(_lineBreak)) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) continue;
    // A line that is only a phrase label (a card's `A1` heading) names no
    // figure, in any form.
    final (label, rest) = splitPhraseLabel(trimmed);
    if (label != null && rest.isEmpty) continue;
    final dropped =
        dropPhraseLabels && label != null && !_cornerCode.hasMatch(trimmed);
    final card = dropped && _cardLabel.hasMatch(trimmed)
        ? _cardCount.firstMatch(rest)
        : null;
    final line = card != null
        ? FigureTextLine(
            text: rest.substring(0, card.start).trim(),
            label: label,
            sharedBeats: int.parse(card.group(1)!),
            progression: card.group(2) != null,
          )
        : dropped
        ? FigureTextLine(text: rest, label: label)
        : FigureTextLine(text: trimmed);
    if (line.text.length > maxFreeTextEntryLength) {
      return const FigureTextLines._([], FigureTextRefusal.lineTooLong);
    }
    if (lines.length == maxFigureTextLines) {
      return const FigureTextLines._([], FigureTextRefusal.tooManyLines);
    }
    lines.add(line);
  }
  return FigureTextLines._(lines, null);
}

/// `C1 corner …` or `C2 corners …`: a corner dancer's code, which is also a
/// phrase label's spelling.
final RegExp _cornerCode = RegExp(r'^c[12]\s+corners?\b', caseSensitive: false);

/// A line break of any platform: `\r\n`, `\n`, a lone `\r`, and the Unicode
/// line and paragraph separators some apps put in copied text.
final RegExp _lineBreak = RegExp('\r\n|[\n\r\u2028\u2029\u0085]');
