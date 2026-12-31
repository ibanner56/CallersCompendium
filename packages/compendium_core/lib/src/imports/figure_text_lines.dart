import '../dialect/ecd_display.dart' show isEcdMove;
import '../model/figure.dart';
import '../model/figure_line.dart';
import '../taxonomy/taxonomy_registry.dart' show shippedTaxonomies;
import 'callersbox_figure_dialect.dart' show splitTopLevel;
import 'figure_line_text.dart' show readFigureLineText, readStepMarks;
import 'free_text_entry.dart' show maxFreeTextEntryLength;
import 'phrase_label_text.dart';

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
/// (#2326), which takes them off a line before parsing, except a corner code
/// (`C2 corner …`, [splitFigureTextLines]).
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
    this.isCard = false,
    this.sharedBeats,
    this.cardText,
    this.progression = false,
    this.line,
    this.uncounted = false,
    this.phraseLabel,
  });

  /// What the parser reads: the trimmed line, with any phrase label that
  /// [splitFigureTextLines] dropped removed. For a [line], its words as they
  /// were written, to list it by: they are not read as a figure.
  final String text;

  /// The heading, comment or diagram written here as this app's text export
  /// writes one (ADR-014 §3), or null for a line that is a step.
  final Figure? line;

  /// The phrase label dropped from the start of a contra's or a square dance's
  /// line, or null when none was.
  final String? label;

  /// Whether the line is a step left out of its dance's count, written as this
  /// app's own dance card writes one ([readStepMarks]).
  final bool uncounted;

  /// The phrase label the step's source gives it: one written the same way, or,
  /// where [splitFigureTextLines] keeps labels, the one its line starts with or
  /// is under. Null for none.
  final String? phraseLabel;

  /// Whether the line is written as this app's own dance card writes one: a
  /// phrase label, exactly two spaces, and a count in beats at the end
  /// (`A1  partner swing; cast down (8 beats)`). So is the note it writes under a
  /// figure, four spaces in. [readFigureTextLine] doesn't split such a line at its
  /// counts.
  final bool isCard;

  /// That count, for a contra's or a square dance's line; null for any other line,
  /// and for a note. [readFigureTextLine] reads such a line as the card meant it.
  final int? sharedBeats;

  /// A card line's [text] without its count and progression mark.
  final String? cardText;

  /// Whether a card line ended with the progression mark.
  final bool progression;

  @override
  bool operator ==(Object other) =>
      other is FigureTextLine &&
      other.text == text &&
      other.label == label &&
      other.isCard == isCard &&
      other.sharedBeats == sharedBeats &&
      other.cardText == cardText &&
      other.progression == progression &&
      other.line == line &&
      other.uncounted == uncounted &&
      other.phraseLabel == phraseLabel;

  @override
  int get hashCode => Object.hash(
    text,
    label,
    isCard,
    sharedBeats,
    cardText,
    progression,
    line,
    uncounted,
    phraseLabel,
  );

  @override
  String toString() => line != null
      ? 'FigureTextLine($line)'
      : sharedBeats == null
      ? 'FigureTextLine($label, $text)'
      : 'FigureTextLine($label, $cardText, $sharedBeats beats'
            '${progression ? ', ¶' : ''})';
}

/// The figures [line] gives, [parse] being typed entry's reading of a text
/// (`parseFreeTextFigureEntry` with the sheet's options, `splitCounts` too).
///
/// A card line ([FigureTextLine.sharedBeats]) is read as the card meant it
/// (#2602): its count is the line's, so its first figure takes it and a later
/// figure with no count of its own shares it (stores 0), where typed entry
/// would give a count at the end of a `;` line to the last figure (#1870); and
/// its progression mark, which typed entry does not read, goes on its last
/// figure. That reading is taken only where it gives one figure per `;` clause,
/// or one English figure for them all (`fall back; face down`: a facing is part
/// of the figure before it); otherwise (a shorthand that gives several figures,
/// a clause with its own count) the line is read as typed, as any other line is.
/// Where [isExplained] says that [parse] had the whole text from the caller, who
/// explained such a line (ADR-015), its figures are as they said.
///
/// A card line isn't split at its counts. One that has more than the one at its
/// end is a figure kept as text, whose first count the card took off and wrote
/// there: `(8) partner do si do (12) partner swing` is `A1  partner do si do (12)
/// partner swing (8 beats)`.
///
/// A heading, a comment or a diagram ([FigureTextLine.line]) is itself.
List<Figure> readFigureTextLine(
  FigureTextLine line,
  List<Figure> Function(String text, {bool splitCounts}) parse, {
  bool Function(String text)? isExplained,
}) {
  if (line.line case final written?) return [written];
  final beats = line.sharedBeats;
  final cardText = line.cardText;
  if (beats == null || cardText == null) {
    return parse(line.text, splitCounts: !line.isCard);
  }
  final counted = '($beats) $cardText';
  final figures = parse(counted, splitCounts: false);
  final explained = isExplained?.call(counted) ?? false;
  // Typed entry keeps a `;` line it cannot read in full as one custom, so
  // this also turns away a card line of several clauses with one it cannot
  // read. A one-clause card line it cannot read is a custom with the line's
  // count and progression mark.
  if (!explained &&
      figures.length != splitTopLevel(cardText, ';').length &&
      !(figures.length == 1 && isEcdMove(figures.single.move))) {
    return parse(line.text, splitCounts: false);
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
        if (i > 0 &&
            !explained &&
            takesBeats &&
            !f.params.containsKey('beats')) {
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

/// In an English dance's card, which has phrases with no number too: `B  lead
/// up`.
final RegExp _englishCardLabel = RegExp(r'^[A-Za-z][0-9]{0,2} {2}\S');

/// A line of a figure's note, as the card writes one under it.
final RegExp _cardNote = RegExp(r'^ {4}\S');
final RegExp _indent = RegExp(r'^\s');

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
/// (#2326) into figure lines: one per non-empty line, trimmed. A heading, a
/// comment or a diagram written as this app's text export writes one is one
/// entry however many lines it takes ([readFigureLineText], which [words]
/// is for), and a step's marks are read off its line ([readStepMarks]), in
/// English, as a count is. A line that is only a phrase label (`A1`) is no
/// figure.
///
/// With [dropPhraseLabels] (contra and square dances) a leading `A1`…`C2` label
/// is dropped so the parser sees the line without it, and nothing is left of it.
/// A `C1` or `C2` followed by `corner` or `corners` is a corner dancer, as The
/// Caller's Box writes one (`C2 corner allemande left 1`), not a label, so it is
/// kept and the line is read as the Move box reads it.
///
/// Without, as for an English dance, the label is taken off the line and kept as
/// the step's own ([FigureTextLine.phraseLabel]), or else that of a line above
/// it. The imports read labels the same way ([splitEnglishPhraseLabel],
/// [splitAtPhraseLabels], ADR-014 §6).
///
/// The text is untrusted input, as an import is: text over
/// [maxFigureTextLength] characters, with more than [maxFigureTextLines]
/// figure lines, or with a line over [maxFreeTextEntryLength] characters (which
/// the parser would read as nothing), is refused whole, so nothing from it is
/// inserted.
FigureTextLines splitFigureTextLines(
  String text, {
  required bool dropPhraseLabels,
  String Function(String text) words = _asWritten,
}) {
  if (text.length > maxFigureTextLength) {
    return const FigureTextLines._([], FigureTextRefusal.tooLong);
  }
  // What the text holds, in order: a heading, a comment or a diagram, or a
  // step's line with its marks read off.
  final entries =
      <
        ({Figure? line, String text, bool uncounted, String? marked, bool note})
      >[];
  final raws = text.split(_lineBreak);
  // Whether a step is above, for a card's note under it: a line with no indent.
  var canHaveNote = false;
  for (var i = 0; i < raws.length; i++) {
    final trimmed = raws[i].trim();
    if (trimmed.isEmpty) continue;
    final written = readFigureLineText(raws, i, words: words);
    if (written != null) {
      final listed = readFigureLineText(raws, i, words: _asWritten)?.line;
      i = written.end - 1;
      if (written.line case final line?) {
        entries.add((
          line: line,
          text: listed?.lineText ?? '',
          uncounted: false,
          marked: null,
          note: false,
        ));
      }
      continue;
    }
    final (line: step, :uncounted, phraseLabel: marked) = readStepMarks(
      trimmed,
    );
    final note = canHaveNote && _cardNote.hasMatch(raws[i]);
    if (!note) canHaveNote = !_indent.hasMatch(raws[i]);
    // A line with a mark is one step, as the card writes it.
    final pieces = dropPhraseLabels || uncounted || marked != null
        ? [step]
        : splitAtPhraseLabels(step, endsWithCount: _cardCount.hasMatch);
    for (final piece in pieces) {
      entries.add((
        line: null,
        text: piece,
        uncounted: uncounted,
        marked: marked,
        note: note,
      ));
    }
  }
  final codesArePhrases = dropPhraseLabels
      ? null
      : englishCodesArePhrases([
          for (final entry in entries)
            if (entry.line case final line?)
              line.lineKind == FigureLineKind.heading ? null : const []
            else
              [entry.text],
        ]);
  final lines = <FigureTextLine>[];
  // The label on a line or in a heading that the next step is under.
  String? above;
  for (final (i, entry) in entries.indexed) {
    // A line that is only a phrase label (a card's `A1` heading) names no
    // figure, in any form.
    if (entry.line == null) {
      if (phraseLabelAlone(entry.text) case final alone?) {
        above = alone;
        continue;
      }
    }
    if (lines.length == maxFigureTextLines) {
      return const FigureTextLines._([], FigureTextRefusal.tooManyLines);
    }
    final FigureTextLine line;
    if (entry.line case final written?) {
      line = FigureTextLine(text: entry.text, line: written);
      if (written.lineKind == FigureLineKind.heading) {
        above = phraseLabelOfHeading(entry.text) ?? above;
      }
    } else if (codesArePhrases != null) {
      // What follows a label in brackets is the step's words.
      final (label, rest) = entry.marked != null
          ? (null, entry.text)
          : splitEnglishPhraseLabel(
              entry.text,
              codesArePhrases: codesArePhrases[i],
            );
      line = FigureTextLine(
        text: rest,
        isCard:
            entry.note ||
            (entry.marked != null || _englishCardLabel.hasMatch(entry.text)) &&
                _cardCount.hasMatch(rest),
        uncounted: entry.uncounted,
        phraseLabel: entry.marked ?? label ?? above,
      );
      above = null;
    } else {
      line = _unlabelledLine(
        entry.text,
        entry.uncounted,
        entry.marked,
        note: entry.note,
      );
      above = null;
    }
    if (entry.line == null && line.text.length > maxFreeTextEntryLength) {
      return const FigureTextLines._([], FigureTextRefusal.lineTooLong);
    }
    lines.add(line);
  }
  return FigureTextLines._(lines, null);
}

/// A contra's or a square dance's [step] without the phrase label it starts
/// with, which nothing is left of. One in brackets ([marked]) is its author's.
FigureTextLine _unlabelledLine(
  String step,
  bool uncounted,
  String? marked, {
  required bool note,
}) {
  final (label, rest) = marked != null || _cornerCode.hasMatch(step)
      ? (null, step)
      : splitPhraseLabel(step);
  final card = marked != null || label != null && _cardLabel.hasMatch(step)
      ? _cardCount.firstMatch(rest)
      : null;
  return FigureTextLine(
    text: rest,
    label: label,
    isCard: note || card != null,
    sharedBeats: card == null ? null : int.parse(card.group(1)!),
    cardText: card == null ? null : rest.substring(0, card.start).trim(),
    progression: card?.group(2) != null,
    uncounted: uncounted,
    phraseLabel: marked,
  );
}

String _asWritten(String text) => text;

/// `C1 corner …` or `C2 corners …`: a corner dancer's code, which is also a
/// phrase label's spelling.
final RegExp _cornerCode = RegExp(r'^c[12]\s+corners?\b', caseSensitive: false);

/// A line break of any platform: `\r\n`, `\n`, a lone `\r`, and the Unicode
/// line and paragraph separators some apps put in copied text.
final RegExp _lineBreak = RegExp('\r\n|[\n\r\u2028\u2029\u0085]');
