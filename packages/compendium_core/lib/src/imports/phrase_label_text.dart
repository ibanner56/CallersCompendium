import '../taxonomy/dance_vocabulary.dart' show dancerWords;
import 'callersbox_figure_dialect.dart' show splitTopLevel;

/// How the phrase labels of a source's text are read (`A1`, `B2:`), for the
/// imports and the **Add figures from text** sheet (ADR-014 §6).

/// The phrase label that is all [line] holds (`A1`, `B2:`, `B2 -`, `C`), or
/// several phrases (`B1 & B2`), in capitals, or null. It is over the steps under
/// it, and no step itself. Letters past the phrases of a tune aren't read: `x2`
/// alone says "twice". Nor is a letter with a dash: `A-` may be the tune's key.
String? phraseLabelAlone(String line) =>
    _loneLabel.firstMatch(line)?.group(1)!.toUpperCase();

const String _onePhrase = '(?:[A-Ha-h][0-9]{1,2}|[A-D])';

final RegExp _loneLabel = RegExp(
  '^\\s*($_onePhrase(?:\\s?[+&,/–-]\\s?(?:$_onePhrase|[0-9]))*)'
  r'(?:\s?[:.)]|(?<=[0-9])\s?[-–—]{1,3})?\s*$',
);

/// [line] without a leading phrase label (`A1 `, `B2: `, this app's export's
/// `A1  `), and the label. A numbered dancer (`N2 swing`, `P3`, `S1`, `M1`) is
/// not a label unless it is written as one, with a `:` or `.` or the export's
/// two spaces: only a structure of 25 or more unnamed phrases runs to an M, N,
/// P, S or W label, which the export writes with two spaces, and dropping a
/// dancer would read `N2 swing` as a partner swing.
(String?, String) splitSourcePhraseLabel(String line) {
  // A named phrase played once (`A:1*8*3`) is labelled by its name alone,
  // which the export writes with two spaces after it (`B  circle left`); with
  // one, `A` may be the article.
  final named = _namedPhraseLabel.firstMatch(line);
  if (named != null) return (line[0], line.substring(named.end));
  final label = _phraseLabel.firstMatch(line);
  if (label == null) return (null, line);
  final writtenAsLabel =
      label.group(2)!.isNotEmpty || label.group(3)!.length > 1;
  if (!writtenAsLabel &&
      dancerWords.containsKey(label.group(1)!.toLowerCase())) {
    return (null, line);
  }
  return (label.group(1)!.toUpperCase(), line.substring(label.end));
}

/// Whether [line] starts with a phrase label [splitSourcePhraseLabel] could
/// read, a numbered dancer included.
bool startsLikePhraseLabel(String line) =>
    _phraseLabel.hasMatch(line) || _namedPhraseLabel.hasMatch(line);

/// A leading phrase label (`A1 `, `B2: `), which an import drops: phrases come
/// from the figures' beats. Any letter and number, since the app's export names
/// phrases past C2 too (`D1  `).
final RegExp _phraseLabel = RegExp(r'^([A-Za-z][0-9]{1,2})([:.]?)(\s+)');

/// A named phrase's label as this app's export writes one (`B  circle left`).
final RegExp _namedPhraseLabel = RegExp(r'^[ABC] {2}(?=\S)');

/// [splitSourcePhraseLabel] for an English dance, which keeps the label as the
/// step's own (ADR-014 §6), so a code that may be a dancer is left in the line.
/// With only a space after it, one is a phrase from A to D, but a `C1` only where
/// [codesArePhrases] ([englishCodesArePhrases]) and never before `corner`: it may
/// be a couple or a corner. `A1) lead up`, `A1 - lead up` and `A1+2 lead up` are
/// labelled too, and any letter is with this app's two spaces.
(String?, String) splitEnglishPhraseLabel(
  String line, {
  required bool codesArePhrases,
}) {
  if (_severalPhrases.firstMatch(line) case final several?) {
    final label = several[1]!.toUpperCase();
    if (codesArePhrases || several[2]!.isNotEmpty || !label.contains('C')) {
      return (label, line.substring(several.end));
    }
  }
  final label =
      _markedLabel.firstMatch(line) ??
      _exportedLabel.firstMatch(line) ??
      _bareLabel.firstMatch(line);
  if (label == null) return (null, line);
  if (_bareLabel.hasMatch(line)) {
    final isPhrase = switch (line[0].toUpperCase()) {
      'C' => codesArePhrases && !_cornerCode.hasMatch(line),
      final letter => 'ABD'.contains(letter),
    };
    if (!isPhrase) return (null, line);
  }
  return (label[1]!.toUpperCase(), line.substring(label.end));
}

final RegExp _markedLabel = RegExp(
  r'^([A-Fa-f][0-9]{1,2})(?:[.:)]\s*|\s?[-–—]{1,3}\s+)(?=\S)',
);

/// `A1+2`, `B1 & B2:`, `A1, A2 -`, `A1 - B2`. A number apart is no phrase: `A1 &
/// 2 couples`.
final RegExp _severalPhrases = RegExp(
  r'^([A-Fa-f][0-9]{1,2}(?:\s?[+&,/–—-]\s?[A-Fa-f][0-9]{1,2}|[+&/][0-9]{1,2})+)'
  r'([:.)]|\s?[-–—]{1,3}(?=\s)|)\s+(?=\S)',
);

/// `D1  lead up`, `B  lead up`, as this app's export writes one.
final RegExp _exportedLabel = RegExp(
  r'^([A-Za-z][0-9]{1,2}|[ABC])\s{2,}(?=\S)',
);

/// A code with only a space after it.
final RegExp _bareLabel = RegExp(r'^([A-Za-z][0-9]{1,2})\s(?=[^\s–—-])');

/// `C1 corner …`: a corner dancer, as The Caller's Box writes one.
final RegExp _cornerCode = RegExp(
  r'^c[0-9]\s+corners?\b',
  caseSensitive: false,
);

/// For each of an English dance's [lines], whether a `C1` with only a space after
/// it is a phrase there, not a couple (`C1 cast off`). It is where the labels say
/// the tune has a C part: a C1 and then a C2 after a B phrase, with no A or B
/// after them, and every A and B written as they are. Where those are on a line of
/// their own, or have a mark (`B1:`), so would a C phrase be. Under a heading with
/// no A or B of its own, the part above it says.
///
/// A line is given as the texts in it, a step's one or its `;`-parts, and null
/// for a heading. A comment or a diagram has none.
List<bool> englishCodesArePhrases(List<List<String>?> lines) {
  final answers = List.filled(lines.length, false);
  var last = false;
  var start = 0;
  void endPart(int end) {
    final labels = <String>[];
    var alike = true;
    for (final text in lines.getRange(start, end).expand((line) => line!)) {
      final alone = phraseLabelAlone(text);
      final label =
          alone ?? splitEnglishPhraseLabel(text, codesArePhrases: true).$1;
      if (label == null) continue;
      if (!label.startsWith('C') && !_bareLabel.hasMatch(text)) alike = false;
      if (label != labels.lastOrNull) labels.add(label);
    }
    final c = labels.indexWhere((label) => label.startsWith('C'));
    if (c > 0 || labels.any((label) => 'AB'.contains(label[0]))) {
      last =
          alike &&
          c > 0 &&
          labels[c - 1].startsWith('B') &&
          labels[c] == 'C1' &&
          labels.elementAtOrNull(c + 1) == 'C2' &&
          !labels.skip(c + 2).any((label) => 'ABC'.contains(label[0]));
    }
    answers.fillRange(start, end, last);
  }

  for (final (i, line) in lines.indexed) {
    if (line != null) continue;
    endPart(i);
    start = i + 1;
  }
  endPart(lines.length);
  return answers;
}

/// The phrase label that an English dance's [heading] starts with (`B2 (last
/// time)`, `B, slower`), or null.
String? phraseLabelOfHeading(String heading) {
  final text = heading.replaceAll(_emphasisMarks, '').trim();
  final own = _headingLabel.firstMatch(text)?[1]!.toUpperCase();
  final asStep = splitEnglishPhraseLabel(text, codesArePhrases: false).$1;
  // Of `B1, B2 Chorus` the first reads B1, up to the comma, and the other both.
  return own == null || (asStep?.length ?? 0) > own.length ? asStep : own;
}

final RegExp _emphasisMarks = RegExp('[*_]');

/// After a comma only a phrase is another one: `A1, 8 (bars)` is A1.
final RegExp _headingLabel = RegExp(
  '^($_onePhrase'
  '(?:\\s?[+&/–-]\\s?(?:$_onePhrase|[0-9])|\\s?,\\s?$_onePhrase)*)'
  r'(?:\s?(?:[(\[,:]|[–—-]+\s)|\s?(?:[.)]|[–—-]{1,3})?$)',
);

/// An English dance's [line] in the pieces that start with a phrase label of
/// their own: two for `A1 lead up; B1 set`, since a label starts a step. The
/// line itself when only its start has one, or when it is one step as this app
/// writes one, with one count, at its end ([endsWithCount]).
List<String> splitAtPhraseLabels(
  String line, {
  required bool Function(String text) endsWithCount,
}) {
  final pieces = <String>[];
  for (final part in splitTopLevel(line, ';')) {
    final text = part.trim();
    if (text.isEmpty) continue;
    final labelled =
        phraseLabelAlone(text) != null ||
        splitEnglishPhraseLabel(text, codesArePhrases: false).$1 != null;
    if (pieces.isEmpty || labelled || phraseLabelAlone(pieces.last) != null) {
      pieces.add(text);
    } else {
      pieces.last = '${pieces.last}; $text';
    }
  }
  final isOne =
      pieces.length < 2 ||
      endsWithCount(pieces.last) &&
          !pieces
              .take(pieces.length - 1)
              .any(
                (text) => endsWithCount(text) || phraseLabelAlone(text) != null,
              );
  return isOne ? [line] : pieces;
}
