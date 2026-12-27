/// How a heading, a comment and a diagram (ADR-014 §3) are written in a dance's
/// text and spreadsheet exports, and read back from them.
///
/// ```
/// — Part 2 —            a heading
/// » All home            a comment
/// │ and face the top    more of the heading or comment above it
/// ┌ Facing down         a diagram: its caption, when it has one,
/// │   ↓ M1 W1 ↓         its picture, row by row,
/// └                     and its end
///     » as in Part 1    a note on the line above it
/// ```
///
/// The marks are the same in every language, so a file reads back whatever
/// language wrote it. Everything after a picture's `│ ` is the picture, so its
/// spacing survives.
///
/// Whatever writes these lines calls [figureLineToText], and whatever reads
/// them calls [readFigureLineText], so the two cannot drift.
///
/// A step's marks (ADR-014 §5 and §6) are written on its own line, which ends
/// with its count ([stepLineLead], [readStepMarks]):
///
/// ```
/// [A3]  partner swing (8 beats)             a phrase label its author gave
/// B2  partner swing (8 beats, not counted)  left out of the count
/// ```
library;

import '../model/figure.dart';
import '../model/figure_line.dart';
import '../model/step_marks.dart';

const String _headingMark = '—';
const String _commentMark = '»';
const String _diagramMark = '┌';
const String _rowMark = '│';
const String _diagramEndMark = '└';
const String _noteIndent = '    ';

/// A line break of any style, each of which the importers end a line at.
final RegExp _lineBreak = RegExp('\r\n|[\n\r\u2028\u2029\u0085]');

/// [line], a heading, a comment or a diagram, as the lines of text that
/// [readFigureLineText] reads back as it. Empty for a step and for a line that
/// holds nothing ([FigureLines.isEmptyLine]).
///
/// The picture comes back exactly, each line break as `\n`. The words come back
/// without the spaces at the ends of their lines, and a note without its blank
/// lines too. A heading or a comment with a note and no words has nothing to
/// mark, so its note is written as a comment: under the line above, it would
/// come back as that line's note.
///
/// [words] puts role words in the reader's terms, as an export does for every
/// other text of a dance. The picture is never given to it.
List<String> figureLineToText(
  Figure line, {
  required String Function(String text) words,
}) {
  List<String> rows(String text) => [
    for (final row in words(text.trim()).split(_lineBreak)) row.trim(),
  ];
  String marked(String mark, String row) => row.isEmpty ? mark : '$mark $row';
  final text = rows(line.lineText);
  final hasText = line.lineText.trim().isNotEmpty;
  final written = switch (line.lineKind) {
    FigureLineKind.heading when hasText => [
      '$_headingMark ${text.first} $_headingMark',
      for (final row in text.skip(1)) marked(_rowMark, row),
    ],
    FigureLineKind.comment when hasText => [
      '$_commentMark ${text.first}',
      for (final row in text.skip(1)) marked(_rowMark, row),
    ],
    // Every row of a caption has the opening mark, so the picture's first row
    // is never taken for more of the caption.
    FigureLineKind.diagram when !line.isEmptyLine => [
      for (final row in text) marked(_diagramMark, row),
      if (line.drawing.isNotEmpty)
        for (final row in line.drawing.split(_lineBreak)) marked(_rowMark, row),
      _diagramEndMark,
    ],
    _ => const <String>[],
  };
  final note = line.isStep ? '' : line.note?.trim() ?? '';
  final noteRows = [
    if (note.isNotEmpty)
      for (final row in rows(note))
        if (row.isNotEmpty) row,
  ];
  if (written.isEmpty && noteRows.isNotEmpty) {
    return [
      '$_commentMark ${noteRows.first}',
      for (final row in noteRows.skip(1)) '$_rowMark $row',
    ];
  }
  return [
    ...written,
    for (final row in noteRows) '$_noteIndent$_commentMark $row',
  ];
}

/// What an export writes before a step's words: the phrase [label] shown for it
/// and two spaces, with brackets around one that is its author's
/// ([SectionedFigure.hasAuthorsLabel]). Nothing for no label.
String stepLineLead(String label, {required bool authors}) => label.isEmpty
    ? ''
    : authors
    ? '[$label]  '
    : '$label  ';

/// What English writes after the count of a step left out of it.
const String notCountedEnding = ', not counted';

/// The marks of [line], a step's as an export writes one, and the line without
/// them. A line that doesn't end with a count, as every such line does, has
/// none.
///
/// [notCounted] are the endings that each language's export gives a count left
/// out of the total, in lower case.
({String line, bool uncounted, String? phraseLabel}) readStepMarks(
  String line, {
  Set<String> notCounted = const {},
}) {
  final count = _endingCount.firstMatch(line);
  if (count == null) return (line: line, uncounted: false, phraseLabel: null);
  final label = _ownLabel.firstMatch(line);
  final words = count.group(1)!;
  final ending = {
    notCountedEnding,
    ...notCounted,
  }.where((ending) => words.toLowerCase().endsWith(ending)).firstOrNull;
  return (
    line: ending == null && label == null
        ? line
        : '${line.substring(label?.end ?? 0, count.start)}'
              '(${words.substring(0, words.length - (ending?.length ?? 0))})'
              '${count.group(2)}',
    uncounted: ending != null,
    phraseLabel: normalizePhraseLabel(label?.group(1)),
  );
}

/// The count at the end of a step's line, a number and its unit, and what
/// follows it. A number alone, such as a year, is no count of an export's.
final RegExp _endingCount = RegExp(
  r'\(((?:\d{1,4}½?|½)\s*[^()\d½][^()]*)\)((?: ¶)?\s*)$',
);

/// An author's label, as [stepLineLead] writes one.
final RegExp _ownLabel = RegExp(r'^\s*\[(.{1,50}?)\] {2}(?=\S)');

/// Whether [line], a line of a file or a paste, opens a heading, a comment or a
/// diagram written as [figureLineToText] writes one.
bool opensFigureLine(String line) =>
    opensHeading(line) || opensCommentOrDiagram(line);

/// [opensFigureLine] for a heading alone, whose dashes someone may also have
/// put around a title, a subtitle or a credit.
bool opensHeading(String line) => _headingOf(line.trim()) != null;

/// Whether [line] is a row that goes on with the heading, comment or diagram
/// above it, or a diagram's last.
bool isFigureLineRow(String line) =>
    _rowOf(line, _rowMark) != null || line.trim() == _diagramEndMark;

/// [opensFigureLine] for a comment or a diagram alone.
bool opensCommentOrDiagram(String line) {
  final text = line.trim();
  return _commentOf(text) != null || _rowOf(text, _diagramMark) != null;
}

/// [line] without the spaces around it, except those that mean something to
/// [readFigureLineText]: the ones that end a row of a picture, and the indent
/// of a line's note. For a reader that trims each line of a file first.
String trimFigureText(String line) {
  if (_rowOf(line, _rowMark) != null) return line.trimLeft();
  return _isNoteRow(line) ? '$_noteIndent${line.trim()}' : line.trim();
}

/// The heading, comment or diagram that opens at [at] in [lines], as
/// [figureLineToText] writes one, and the place of the first line after it.
/// Null when an ordinary line is there ([opensFigureLine]).
///
/// The figure is null for a diagram that holds nothing. [words] replaces role
/// words, as an import does in every other text of a dance; it is never given
/// the picture.
({Figure? line, int end})? readFigureLineText(
  List<String> lines,
  int at, {
  required String Function(String text) words,
}) {
  final opening = lines[at].trim();
  var end = at;
  List<String> rowsWith(String mark) {
    final rows = <String>[];
    while (end < lines.length) {
      final row = _rowOf(lines[end], mark);
      if (row == null) break;
      rows.add(row);
      end++;
    }
    return rows;
  }

  String joined(Iterable<String> rows) =>
      words([for (final row in rows) row.trim()].join('\n').trim());

  Figure line;
  final heading = _headingOf(opening);
  if (heading ?? _commentOf(opening) case final text?) {
    end++;
    line = figureLineOf(
      heading != null ? FigureLineKind.heading : FigureLineKind.comment,
      text: joined([text, ...rowsWith(_rowMark)]),
    );
  } else if (_rowOf(opening, _diagramMark) != null) {
    final caption = joined(rowsWith(_diagramMark));
    line = figureLineOf(
      FigureLineKind.diagram,
      text: caption,
      drawing: rowsWith(_rowMark).join('\n'),
    );
    if (end < lines.length && lines[end].trim() == _diagramEndMark) end++;
  } else {
    return null;
  }

  final notes = <String>[];
  while (end < lines.length && _isNoteRow(lines[end])) {
    notes.add(_commentOf(lines[end].trim())!);
    end++;
  }
  if (notes.isNotEmpty) line = line.copyWith(note: joined(notes));
  return (line: line.isEmptyLine ? null : line, end: end);
}

bool _isNoteRow(String line) =>
    line.startsWith(_noteIndent) && _commentOf(line.trim()) != null;

/// What follows [mark] and one space in [line], or null when [line] has no
/// [mark] standing on its own. (`┌──┐`, the top of a table drawn in text, has
/// none.)
String? _rowOf(String line, String mark) {
  final text = line.trimLeft();
  if (text.trimRight() == mark) {
    return text.length <= mark.length + 1
        ? ''
        : text.substring(mark.length + 1);
  }
  return text.startsWith('$mark ') ? text.substring(mark.length + 1) : null;
}

/// The words of [text], a trimmed line, when it is written as a heading. A
/// divider (`— — —`) isn't one.
String? _headingOf(String text) {
  const open = '$_headingMark ';
  const close = ' $_headingMark';
  if (text.length <= open.length + close.length ||
      !text.startsWith(open) ||
      !text.endsWith(close)) {
    return null;
  }
  final words = text.substring(open.length, text.length - close.length).trim();
  return _dashes.hasMatch(words) ? null : words;
}

/// Nothing, or nothing but dashes.
final RegExp _dashes = RegExp(r'^[\s—–-]*$');

/// The words of [text], a trimmed line, when it is written as a comment.
String? _commentOf(String text) {
  const open = '$_commentMark ';
  if (!text.startsWith(open)) return null;
  final words = text.substring(open.length).trim();
  return words.isEmpty ? null : words;
}
