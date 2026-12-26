import '../util/inline_emphasis.dart';
import 'dance.dart';
import 'figure.dart';
import 'figure_line.dart';
import 'figure_source.dart';

/// The number a heading gives its part when it is numbered and says nothing
/// else (`Part 2`, `Second Figure`, `Fig. ii:`, `II`), else null.
///
/// English words only, as ADR-014 §3.2 has it. A heading that says more
/// (`Part 2: slower`) or is a name (`Chorus`) is null.
int? partHeadingNumber(String text) => switch (_partNumberOf(text)) {
  (:final number, alone: true) => number,
  _ => null,
};

/// Whether a heading starts by numbering its part (`Part 2`, `II: slower`), or
/// giving it a letter. Like [partHeadingNumber], in English only.
bool startsNumberedPart(String text) => _partNumberOf(text) != null;

/// The part number a heading starts with, and whether it says nothing else;
/// null when it starts with none. A part with a letter (`Part A`) has the
/// number 0, which is in no run.
({int number, bool alone})? _partNumberOf(String text) {
  final whole = stripInlineEmphasis(
    text.replaceAllMapped(_markdownBold, (bold) => bold[1] ?? bold[2]!),
  ).trim();
  // The number comes first, so no more of a long heading is read.
  final cut = whole.length > _longestRead;
  final words = (cut ? whole.substring(0, _longestRead) : whole).replaceAll(
    _spaces,
    ' ',
  );
  for (final pattern in [_numeralLast, _ordinalFirst, _numberFirst]) {
    if (pattern.firstMatch(words) case final match?) {
      final number = _numberOf(match.group(1)!.toLowerCase());
      if (number == null) return null;
      return (
        number: number,
        alone: !cut && _saysNoMore.hasMatch(words.substring(match.end)),
      );
    }
  }
  for (final pattern in [_ordinalFirstAlone, _numeralAndWords]) {
    if (pattern.firstMatch(words) case final match?) {
      final number = _numberOf(match.group(1)!.toLowerCase());
      return number == null ? null : (number: number, alone: false);
    }
  }
  return _lettered.hasMatch(words) ? (number: 0, alone: false) : null;
}

/// [figures] with each numbered heading ([partHeadingNumber]) reading
/// `Part 2`: how a reader who turned that on sees them (ADR-014 §3.2). Every
/// entry keeps its place, and its note. This is for showing only, and never for
/// what is stored, compared or exported to be read back.
///
/// The same list where there is nothing to change, or where the numbers don't
/// count 1, 2, 3 through the dance: then one may be a slip, or count something
/// inside a part (`Part 1`, `Figure 1`, `Figure 2`, `Part 2`), and only the
/// author's words say which. A heading that says more (`Part 2: slower`) counts
/// too, and keeps its words. A dance with a part that has a letter (`Part A`) is
/// left alone for the same reason. Steps above a first numbered heading that is
/// number 2 are the part before it.
List<Figure> withNumberedPartHeadings(List<Figure> figures) {
  final numbers = <int, ({int number, bool alone})>{
    for (final (i, figure) in figures.indexed)
      if (figure.lineKind == FigureLineKind.heading)
        i: ?_partNumberOf(figure.lineText),
  };
  if (numbers.isEmpty) return figures;
  final first = numbers.values.first.number;
  final startsInPlace =
      first == 1 ||
      first == 2 &&
          figures.take(numbers.keys.first).any((figure) => figure.isStep);
  if (!startsInPlace) return figures;
  for (final (i, part) in numbers.values.indexed) {
    if (part.number != first + i) return figures;
  }
  final reworded = {
    for (final MapEntry(key: i, value: part) in numbers.entries)
      if (part.alone && figures[i].lineText != 'Part ${part.number}')
        i: 'Part ${part.number}',
  };
  if (reworded.isEmpty) return figures;
  return [
    for (final (i, figure) in figures.indexed)
      if (reworded[i] case final text?)
        figure.copyWith(params: {...figure.params, 'text': text})
      else
        figure,
  ];
}

/// [dance] with its headings as [withNumberedPartHeadings] has them, to print
/// or show. The same dance where that changes nothing.
Dance danceWithNumberedPartHeadings(Dance dance) {
  if (dance.figuresSource case DecodedFigures(:final figures)) {
    final shown = withNumberedPartHeadings(figures);
    if (!identical(shown, figures)) return dance.copyWith(figures: shown);
  }
  return dance;
}

/// How much of a heading is read: more than any number below takes.
const int _longestRead = 60;

final RegExp _spaces = RegExp(r'\s+');

/// Bold text between two stars or two underscores a side, as a Markdown file has
/// it and an import keeps it. A mark with no other to end it is the author's, for
/// a footnote.
final RegExp _markdownBold = RegExp(r'\*\*([^*]+)\*\*|__([^_]+)__');

const _ordinals = [
  'first', 'second', 'third', 'fourth', 'fifth', 'sixth', //
  'seventh', 'eighth', 'ninth', 'tenth', 'eleventh', 'twelfth',
];

const _cardinals = [
  'one', 'two', 'three', 'four', 'five', 'six', //
  'seven', 'eight', 'nine', 'ten', 'eleven', 'twelve',
];

const _numerals = [
  'i', 'ii', 'iii', 'iv', 'v', 'vi', //
  'vii', 'viii', 'ix', 'x', 'xi', 'xii',
];

/// The end of a word or a number.
const String _end = r'(?![\p{L}\p{N}])';

/// `Part 2`, `Figure Two`, `Fig. ii`, `Fig.2`.
final RegExp _numeralLast = RegExp(
  r'^(?:the )?(?:(?:part|figure|section|fig) |fig\. ?)'
  '(\\d{1,2}|${_numerals.join('|')}|${_cardinals.join('|')})$_end',
  caseSensitive: false,
  unicode: true,
);

/// `Second Figure`, `the 2nd part`.
final RegExp _ordinalFirst = RegExp(
  '^(?:the )?'
  '(\\d{1,2}(?:st|nd|rd|th)|${_ordinals.join('|')})'
  ' (?:part|figure|section|fig)$_end',
  caseSensitive: false,
  unicode: true,
);

/// What marks a number off from the words after it: `2. Slower`, `II (slower)`,
/// `II—slower`. Not a hyphen in a word (`2-hand turn`).
const String _markedOff = r' ?[:.)](?: |$)| ?[：–—]|,| [(-]';

/// A number with no such word, alone or marked off from what follows it, a Roman
/// one in capitals: `2 couples` and a small `i` or `v`, which may be a mark,
/// number no part.
final RegExp _numberFirst = RegExp(
  '^(\\d{1,2}|${_numerals.join('|').toUpperCase()})(?=$_markedOff|\$)',
);

/// `First: slow`. Alone, `First` says too little to be a part's number.
final RegExp _ordinalFirstAlone = RegExp(
  '^(?:the )?'
  '(\\d{1,2}(?:st|nd|rd|th)|${_ordinals.join('|')})(?=$_markedOff)',
  caseSensitive: false,
);

/// `II Fast`. Not `I lead`, `V` or `X`, which one capital could make a word of.
final RegExp _numeralAndWords = RegExp(
  '^(${_numerals.where((n) => n.length > 1).join('|').toUpperCase()})(?= )',
);

/// `Part A`, `Section B: slower`, `Fig. C`.
final RegExp _lettered = RegExp(
  '^(?:the )?(?:(?:part|figure|section|fig) |fig\\. ?)[a-z]$_end',
  caseSensitive: false,
  unicode: true,
);

/// What may follow the number of a heading that says nothing else.
final RegExp _saysNoMore = RegExp(r'^\.? ?[:：.)–—-]?$');

/// The number of a part [written] in one of the ways above, in lower case, or
/// null when it is none (`0`, `2st`).
int? _numberOf(String written) {
  for (final names in [_ordinals, _numerals, _cardinals]) {
    final index = names.indexOf(written);
    if (index >= 0) return index + 1;
  }
  final digits = _digits.stringMatch(written);
  if (digits == null) return null;
  final number = int.parse(digits);
  final suffix = written.substring(digits.length);
  final fits = suffix.isEmpty || suffix == _suffix(number);
  return number > 0 && fits ? number : null;
}

final RegExp _digits = RegExp(r'^\d+');

String _suffix(int number) => switch ((number % 100, number % 10)) {
  (11 || 12 || 13, _) => 'th',
  (_, 1) => 'st',
  (_, 2) => 'nd',
  (_, 3) => 'rd',
  _ => 'th',
};
