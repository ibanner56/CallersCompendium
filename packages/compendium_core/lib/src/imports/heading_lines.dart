import '../model/figure.dart';
import '../model/figure_line.dart';
import '../model/step_marks.dart';
import '../taxonomy/user_figure_use.dart';

/// Whether [figure], an entry of a dance's own list, is a line an import could
/// not read that reads as the heading of a part ([namesDancePart]): one
/// Re-check offers to make a heading (ADR-014 §7).
///
/// A line with the progression mark, a count or a step's marks ([StepMarks])
/// isn't one, since each says it is danced, nor is a line the user typed or a
/// use of one of their own figures. But the dance editor fills in
/// [filledInCustomBeats] for a line with no count, and saves it with whatever
/// else was edited, so a line with that many is one too: the count may be
/// nobody's.
bool readsAsHeading(Figure figure) {
  final text = figure.params['text'];
  return figure.isCustom &&
      figure.isStep &&
      figure.customOrigin == CustomOrigin.importGap &&
      (figure.beats == 0 || figure.beats == filledInCustomBeats) &&
      !figure.progression &&
      figure.phraseLabel == null &&
      !figure.isUncounted &&
      userFigureUseOf(figure)?.attached != true &&
      text is String &&
      namesDancePart(text);
}

/// The count the dance editor gives a free-text figure stored with none: the
/// default of the taxonomy's `custom` move.
const int filledInCustomBeats = 8;

/// Whether [text] says only the name or number of a part of a dance
/// (`Part 2`, `First figure`, `Chorus`, `II`), as a heading over the part's
/// steps does (ADR-014 §7).
///
/// The whole text must be one, so a step that only begins like one
/// (`Part 2: lead up a double`, `First couple cast`) isn't, nor is
/// `Figure 8`, which is a step's name. In a heading of a file ([asTitle]) it is
/// the eighth figure. English words only, which is what the sites and books an
/// import reads are written in.
bool namesDancePart(String text, {bool asTitle = false}) {
  // Longer than any name below.
  if (text.length > 60) return false;
  final words = text
      .replaceAll(_emphasisMarks, '')
      .replaceAll(_spaces, ' ')
      .trim();
  if (!asTitle && _figureEight.hasMatch(words)) return false;
  return _partName.hasMatch(words) || _romanNumeral.hasMatch(words);
}

/// Whether [text], a heading of a file, gives a part its number (`Part 2`,
/// `Second Figure`) or says it is the first or the last (`Introduction`), so
/// that one like it again is in another dance. A chorus may come round again.
bool numbersDancePart(String text) =>
    namesDancePart(text, asTitle: true) && !_returning.hasMatch(text);

final RegExp _returning = RegExp(
  r'\b(?:chorus|coda|ending|progression)\b',
  caseSensitive: false,
);

final RegExp _emphasisMarks = RegExp('[*_]');
final RegExp _spaces = RegExp(r'\s+');

const String _ordinal =
    '(?:first|second|third|fourth|fifth|sixth|seventh|eighth'
    '|1st|2nd|3rd|[4-8]th)';

const String _number =
    r'(?:[ivx]{1,4}|\d{1,2}|[a-d]|one|two|three|four|five|six|seven|eight)';

final RegExp _figureEight = RegExp(
  r'^fig(?:ure |\. ?| )(?:8|eight)\b',
  caseSensitive: false,
);

/// A numbered part, or a part of a dance by its name.
final RegExp _partName = RegExp(
  '^(?:'
  '(?:(?:part|figure|section|fig) |fig\\. ?)$_number'
  '|(?:the )?$_ordinal (?:part|figure|introduction|chorus|progression)'
  r'|(?:introduction|intro|chorus|coda|finale|outro|ending)(?: \d)?'
  ') ?[:.]?'
  r'$',
  caseSensitive: false,
);

/// A Roman numeral up to twelve alone on its line, in capitals: a small `x` or
/// `v` may be a mark.
final RegExp _romanNumeral = RegExp(
  r'^(?:I{1,3}|IV|VI{0,3}|IX|XI{0,2}) ?[:.]?$',
);
