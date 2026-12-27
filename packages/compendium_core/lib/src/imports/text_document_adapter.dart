/// The text or Markdown file import source (#2330): the caller's own notes,
/// a dance per heading or per block, read into the spreadsheet import's
/// columns so the same map-columns step, review and commit apply.
library;

import 'package:meta/meta.dart';

import '../csv/csv_reader.dart';
import '../csv/csv_writer.dart' show encodeCsv, guardCsvFormula;
import '../model/figure_line.dart';
import 'csv_adapter.dart';
import 'figure_line_text.dart'
    show
        figureLineToText,
        isFigureLineRow,
        opensCommentOrDiagram,
        opensFigureLine,
        opensHeading,
        readStepMarks,
        trimFigureText;
import 'figure_text_lines.dart' show splitPhraseLabel;
import 'heading_lines.dart';
import 'label_lines.dart';
import 'phrase_label_text.dart' show phraseLabelAlone;

/// Most dances one file may hold: the spreadsheet import's row cap, less the
/// header row the file becomes.
const int kMaxTextDocumentDances = kMaxCsvImportRows - 1;

/// Longest line a file may hold, and the most text one dance's details or
/// figures may come to: the spreadsheet import's cell cap, since each becomes
/// one cell.
const int kMaxTextDocumentLineChars = kMaxCsvImportCellChars;

/// Most different labels a file may use: the spreadsheet import's column cap,
/// less the title, notes and figures columns.
const int kMaxTextDocumentLabels = kMaxCsvImportColumns - 3;

/// The longest label a `Label: value` line may have, in words. A longer one
/// is a sentence with a colon in it, kept in the notes.
const int kMaxTextDocumentLabelWords = 3;

/// Why a text file could not be read.
enum TextDocumentReadFailure {
  /// More bytes than [kMaxCsvImportBytes].
  tooLarge,

  /// Bytes that are not valid UTF-8.
  notUtf8,

  /// More dances than [kMaxTextDocumentDances].
  tooManyDances,

  /// A line longer than [kMaxTextDocumentLineChars].
  lineTooLong,

  /// One dance's figures, notes or one label's values come to more than
  /// [kMaxTextDocumentLineChars].
  danceTooLong,

  /// More different labels than [kMaxTextDocumentLabels].
  tooManyLabels,
}

/// A text file that could not be read, and why; [limit] is the cap passed.
class TextDocumentReadException implements Exception {
  const TextDocumentReadException(this.reason, {this.limit});

  final TextDocumentReadFailure reason;
  final int? limit;

  @override
  String toString() =>
      'TextDocumentReadException(${reason.name}'
      '${limit == null ? '' : ', limit $limit'})';
}

/// [bytes] as text, refused when too large or not UTF-8, as a spreadsheet's
/// are ([decodeCsvBytes]).
String decodeTextDocumentBytes(List<int> bytes) {
  try {
    return decodeCsvBytes(bytes);
  } on CsvReadException catch (e) {
    throw TextDocumentReadException(
      e.reason == CsvReadFailure.tooLarge
          ? TextDocumentReadFailure.tooLarge
          : TextDocumentReadFailure.notUtf8,
      limit: e.limit,
    );
  }
}

/// One dance read from a text file.
@immutable
class TextDocumentDance {
  const TextDocumentDance({
    required this.title,
    this.labels = const [],
    this.notes = const [],
    this.figureLines = const [],
  });

  final String title;

  /// Each `Label: value` line (and `by …`, as `Authors`), in order, the label
  /// as written, and each text under a label of its own that an export writes
  /// (`Walkthrough:`), whose value may have several lines.
  final List<(String, String)> labels;

  /// Lines that are neither a label nor a figure, in order.
  final List<String> notes;

  /// The figure lines, list markers removed, phrase labels and counts kept,
  /// and the lines of a heading, a comment or a diagram among them. A figure's
  /// note is on the line under it, indented, as an export writes one.
  final List<String> figureLines;

  bool get hasBody =>
      labels.isNotEmpty || notes.isNotEmpty || figureLines.isNotEmpty;
}

/// [line], trimmed, as a Markdown ATX heading: its level (1 to 6) and its
/// title without a closing `#` sequence; null when it is not one, or its
/// title is empty.
///
/// Scanned by hand rather than with a regular expression: a pattern with an
/// optional closing sequence backtracks quadratically on a long line.
(int, String)? _parseHeading(String line) {
  var level = 0;
  while (level < line.length && line.codeUnitAt(level) == 0x23) {
    level++;
  }
  if (level == 0 || level > 6 || level == line.length) return null;
  if (line[level].trim().isNotEmpty) return null;
  var title = line.substring(level).trim();
  var end = title.length;
  while (end > 0 && title.codeUnitAt(end - 1) == 0x23) {
    end--;
  }
  // A closing sequence is a run of `#` after a space, or the whole title.
  if (end < title.length && (end == 0 || title[end - 1].trim().isEmpty)) {
    title = title.substring(0, end).trim();
  }
  return title.isEmpty ? null : (level, title);
}

/// Any Markdown heading (`#` to `######`).
final RegExp _anyHeading = RegExp(r'^#{1,6}(\s|$)');

/// A Markdown list marker at the start of a line: `-`, `*`, `+`, `1.`, `1)`.
final RegExp _listMarker = RegExp(r'^(?:[-*+]|\d{1,3}[.)])\s+');

/// A count at the start of a figure line: `(8)`, `[8]`, `8`, `(8 beats)`.
final RegExp _leadingCount = RegExp(
  r'^(?:[(\[]\s*\d{1,4}(?:\s*beats?)?\s*[)\]]|\d{1,4}\s)',
  caseSensitive: false,
);

/// A bracketed count, `(8)` or `[8 beats]`: unlike a bare `8`, never how a
/// title starts.
final RegExp _bracketedCount = RegExp(
  r'^[(\[]\s*\d{1,4}(?:\s*beats?)?\s*[)\]]',
  caseSensitive: false,
);

/// A line break of any style.
final RegExp _lineBreak = RegExp('\r\n|[\n\r\u2028\u2029\u0085]');

/// Reads [text], a plain-text or Markdown file of dances (#2330).
///
/// **Splitting into dances.** Dances start at headings of [danceLevel] (1
/// for `#`), or at titles after blank lines when it is 0; left out, it is
/// guessed ([detectTextDocumentDanceLevel]). A deeper heading is a section
/// of the dance: one with figures under it becomes a heading among them
/// (`### Part 2`, ADR-014 §7). One that only names the list, a phrase or the
/// dance's notes (`### Figures`, `### A1`, `### Notes`), or has no figure under
/// it, is left out, its lines kept. One that names a phrase is written above its
/// first figure as a line of its own (`A1`). One that names the list or the notes
/// is kept where it ends a part whose heading was kept. A shallower one with no
/// figure under it is the file's title or a section of the file and is left
/// out, its details and notes kept in the notes of the dance after it. Headings
/// are read by hand ([_parseHeading]), not with a regular expression that could
/// backtrack on a long line.
///
/// At level 0, a dance starts at the first line, at any heading, and at each
/// line after a blank line (or a `---` break) that does not start like a
/// figure (a list marker, a phrase label or a bracketed count; a bare number
/// does not, so `12 Days of Christmas` is a title) and is not a detail of the
/// dance before it (a `Label: value` line before that dance's figures). A
/// lone `#` heading with no figure and no detail is left out the same way;
/// in a file with one `#` heading that has either, a paragraph of prose after
/// it (more than one line, or one ending like a sentence) with neither is
/// its note. Any other block with no detail,
/// figure or note is a title only and is still a dance. Text before the
/// first heading is a dance of its own when the lines after its first hold a
/// label or a figure, else it is kept in the first dance's notes.
///
/// **Reading a dance.** After the title:
/// - `Meter: 9/8 · Counted in 2 · Key: G`, as this app's text export writes the
///   music, is a detail for each part, the second under `Beats per bar`
///   ([_musicDetails]);
/// - `Label: value` (a label of up to [kMaxTextDocumentLabelWords] words and
///   30 characters, with a letter in it; `**Label:**` emphasis and a
///   full-width `：` are read too) is a detail, and so is `by Name` before any figure or note;
///   `by Name` and `Author:` are kept under `Authors`;
/// - a line with a list marker (`-`, `*`, `+`, `1.`), a phrase label (`A1`…)
///   or a leading count (`(8)`, `8`) is a figure, list marker removed, and so
///   is any other line straight after a figure line (a wrapped line, or
///   `Circle left: 3 places`);
/// - a heading, a comment or a diagram marked as this app's text export marks
///   one ([opensFigureLine]) is one of the figures straight after a figure or
///   straight above one. Once the dance has figures a blank line may come
///   between, and a comment or a diagram needs no figure after it. Under a
///   label that names the list and has no value (`Figures:`) it is one too,
///   and so is every line there above and below it, up to a blank line: that
///   export labels no figure of a dance with no phrases. Anywhere else it is a
///   note: `— Pat Example —` under a title is a credit;
/// - anything else is a note.
///
/// **A dance as this app's text export writes it.** The rules above read a file
/// typed by hand. A dance is read as that export writes one when every line under
/// its `Figures:` label is as the export writes them, each step with its count at
/// its end and no list marker ([_Block._isExportList]), or when `Formation:` is
/// straight below `Type:` under a title that is no heading. The labels are read
/// in any of the app's languages. In such a dance:
/// - the lines under `Figures:` are figures though none has a phrase label, and
///   one indented below a step is that step's note, kept indented;
/// - after a blank line, a label alone on its line that names one of the export's
///   texts (`Calling notes:`, `Walkthrough:`, `Tunes:`, `Sources:`) starts no
///   dance. The lines under it are that text, also those that look like a figure
///   or a detail: the calling notes are notes, and any other text is its label's
///   value. The tunes and the sources end at a blank line. The calling notes and
///   the walkthrough go on to the next such label, a heading, a `---` or the next
///   dance ([_startsDance]);
/// - with no figures above such a text, a line of it with a phrase label or a
///   count is a figure ([_Block._isInText]).
///
/// Markdown is read as text: only headings and list markers are read; links,
/// emphasis and other syntax come in as written.
///
/// Throws [TextDocumentReadException] past [kMaxTextDocumentDances] dances,
/// a line over [kMaxTextDocumentLineChars], or a dance's text over it, and
/// [ArgumentError] for a [danceLevel] outside 0 to 6.
List<TextDocumentDance> readTextDocument(String text, {int? danceLevel}) {
  final lines = text.split(_lineBreak);
  final level = danceLevel ?? _detectDanceLevel(lines);
  if (level < 0 || level > 6) {
    throw ArgumentError.value(danceLevel, 'danceLevel', 'must be 0 to 6');
  }
  return _read(lines, level);
}

/// Where each dance in [text] starts, as [readTextDocument] reads it when
/// it is given no `danceLevel`: 0 (titles after blank lines) unless the file
/// has a `##` heading or more than one `#` heading; then 1 (`#`) when several
/// `#` headings read as dances (a detail or figure straight under one, unless
/// one holds timed figures under two `##` headings; no `##`; or repeated
/// `##` titles such as `## Figures`), or when a single `#` heading has a
/// detail or figure straight under it, its timed figures (a phrase label or
/// count) sit under at most one `##` heading, and fewer than two `##`
/// headings start with a detail; else 2 (`##`). Whatever the
/// rest, `#` headings are the dances when the headings of the next level down
/// name parts of one ([namesDancePart]), beside any that name the list of
/// figures, a phrase or the notes. With one `#` heading and no `##`, not when a
/// title after a blank line starts a dance ([_hasTitledDance]), and with one `#`
/// heading not when a part's number, or an introduction, comes twice, as it does
/// in two dances.
int detectTextDocumentDanceLevel(String text) =>
    _detectDanceLevel(text.split(_lineBreak));

/// The heading levels (1 to 6) used in [text], shallowest first: with 0, the
/// choices of where its dances start.
List<int> textDocumentHeadingLevels(String text) {
  final levels = <int>{};
  for (final line in text.split(_lineBreak)) {
    if (line.length > kMaxTextDocumentLineChars) continue;
    final heading = _parseHeading(line.trim());
    if (heading != null) levels.add(heading.$1);
  }
  return levels.toList()..sort();
}

/// Whether [lines], split at titles after blank lines (level 0), hold a dance
/// whose title is a plain line, not a heading. Then the headings don't say
/// where every dance starts.
///
/// Such a title has figures under it or, once the file has had figures, a
/// detail (`Formation: becket`), and isn't a detail itself. Without either it
/// may be a line of prose, and a line with details before any figure may be
/// about the file's one dance.
bool _hasTitledDance(List<String> lines) {
  final headings = {
    for (final line in lines)
      if (line.length <= kMaxTextDocumentLineChars)
        ?_parseHeading(line.trim())?.$2,
  };
  try {
    var hadFigures = false;
    for (final dance in _read(lines, 0)) {
      final hasFigures = dance.figureLines.isNotEmpty;
      final hasDetails =
          dance.labels.isNotEmpty && _labelOf(dance.title) == null;
      if ((hasFigures || hadFigures && hasDetails) &&
          !headings.contains(dance.title)) {
        return true;
      }
      hadFigures = hadFigures || hasFigures;
    }
    return false;
  } on TextDocumentReadException {
    // Read that way, the file is refused, which the reading itself will say.
    return true;
  }
}

int _detectDanceLevel(List<String> lines) {
  // Headings split the file when it has a `##` heading or more than one `#`
  // heading. A lone `#` heading is the file's title, or its one dance, in a
  // file whose dances are split by blank lines.
  var topHeadings = 0;
  var hasSecondLevel = false;
  var repeatedSecondLevel = false;
  var topHasContent = false;
  var underTop = false;
  // `##` headings with a timed figure line under them (a phrase label or a
  // count; a bulleted note does not count), and whether the current `##`
  // heading has one yet.
  var secondWithFigures = 0;
  var secondHasFigure = true;
  // `##` headings whose first line is a detail (`Formation:`, `by …`): two
  // or more are dances, where a single `#` dance's parts (`## Figures`) are
  // not.
  var secondWithDetail = 0;
  var secondFresh = false;
  // The most `##` headings with timed figures under any one `#` heading:
  // more than one makes that `#` a section of the file, not a dance.
  var topTimed = 0;
  var maxTopTimed = 0;
  final secondTitles = <String>{};
  // The titles of the shallowest headings below `#`, and their level.
  var nextLevel = 7;
  final nextTitles = <String>[];
  // Whether two of them give a part the same number, as those of two dances do.
  // A chorus may come round again.
  var repeatedPart = false;
  final numberedParts = <String>{};
  for (final l in lines) {
    if (l.length > kMaxTextDocumentLineChars) continue;
    final line = l.trim();
    final heading = _parseHeading(line);
    if (line.isNotEmpty && secondFresh && heading == null) {
      secondFresh = false;
      if (!_hasPhraseLabel(line) &&
          !_listMarker.hasMatch(line) &&
          (splitByLine(line) != null || _labelOf(line) != null)) {
        secondWithDetail++;
      }
    }
    if (heading != null) {
      final (level, title) = heading;
      if (level == 1) {
        topHeadings++;
        underTop = true;
        topTimed = 0;
      } else {
        underTop = false;
        if (level < nextLevel) {
          nextLevel = level;
          nextTitles.clear();
          repeatedPart = false;
          numberedParts.clear();
        }
        if (level == nextLevel) {
          nextTitles.add(title);
          if (numbersDancePart(title) &&
              !numberedParts.add(_plainName(title))) {
            repeatedPart = true;
          }
        }
        if (level == 2) {
          hasSecondLevel = true;
          secondHasFigure = false;
          secondFresh = true;
          if (!secondTitles.add(title.toLowerCase())) {
            repeatedSecondLevel = true;
          }
        }
      }
    } else if (underTop &&
        line.isNotEmpty &&
        (_labelOf(line) != null || _isStepLine(line))) {
      topHasContent = true;
    } else if (!underTop && !secondHasFigure && _isTimedFigureLine(line)) {
      secondHasFigure = true;
      secondWithFigures++;
      topTimed++;
      if (topTimed > maxTopTimed) maxTopTimed = topTimed;
    }
  }
  bool names(String title) => namesDancePart(title, asTitle: true);
  if (topHeadings > 0 &&
      nextTitles.any(names) &&
      nextTitles.every((t) => names(t) || _isNoPart(t)) &&
      (topHeadings > 1 ||
          !repeatedPart && (hasSecondLevel || !_hasTitledDance(lines)))) {
    return 1;
  }
  if (!hasSecondLevel && topHeadings <= 1) return 0;
  // The rule is spelled out on [detectTextDocumentDanceLevel].
  return (topHeadings > 1 &&
              (!hasSecondLevel ||
                  repeatedSecondLevel ||
                  (topHasContent && maxTopTimed <= 1))) ||
          (topHeadings == 1 &&
              hasSecondLevel &&
              topHasContent &&
              secondWithFigures <= 1 &&
              secondWithDetail < 2)
      ? 1
      : 2;
}

/// [lines] read as dances that start at headings of [danceLevel], or at
/// titles after blank lines when it is 0.
List<TextDocumentDance> _read(List<String> lines, int danceLevel) {
  final byHeadings = danceLevel > 0;
  final blocks = <_Block>[];
  _Block? current;
  var afterBlank = true;
  // A `---` is an entry with an empty line.
  final preamble = <({String line, String raw, bool afterBlank})>[];

  void start(String title, {required int level, bool fromHeading = false}) {
    // One block over the cap is allowed here for a `#` title left out below;
    // the dances are counted again at the end.
    if (blocks.length > kMaxTextDocumentDances) {
      throw const TextDocumentReadException(
        TextDocumentReadFailure.tooManyDances,
        limit: kMaxTextDocumentDances,
      );
    }
    current?.close();
    current = _Block(title, level: level, fromHeading: fromHeading);
    blocks.add(current!);
  }

  for (final (at, raw) in lines.indexed) {
    if (raw.length > kMaxTextDocumentLineChars) {
      throw const TextDocumentReadException(
        TextDocumentReadFailure.lineTooLong,
        limit: kMaxTextDocumentLineChars,
      );
    }
    final line = trimFigureText(raw);
    if (line.isEmpty || _thematicBreak.hasMatch(line)) {
      current?.endFigureList();
      if (line.isNotEmpty) {
        current?.endText();
        if (byHeadings && current == null && preamble.isNotEmpty) {
          preamble.add((line: '', raw: '', afterBlank: true));
        }
      }
      afterBlank = true;
      continue;
    }
    final wasAfterBlank = afterBlank;
    afterBlank = false;
    if (byHeadings) {
      final heading = _parseHeading(line);
      if (heading != null && heading.$1 <= danceLevel) {
        start(heading.$2, level: heading.$1);
        continue;
      }
      if (heading != null && current != null) {
        // A deeper heading is a section of the dance (`## Figures`): its
        // lines belong to the dance, and it ends a run of figure lines.
        current!
          ..endFigureList()
          ..openSection(heading.$2, level: heading.$1);
        afterBlank = true;
        continue;
      }
      final block = current;
      if (block == null) {
        preamble.add((line: line, raw: raw, afterBlank: wasAfterBlank));
      } else {
        block.read(line, raw: raw, afterBlank: wasAfterBlank);
      }
      continue;
    }
    final block = current;
    final heading = _parseHeading(line);
    if (block == null ||
        heading != null ||
        (wasAfterBlank &&
            !_isLabelLine(line, block) &&
            !_startsFigure(line) &&
            !block.goesOnWith(
              line,
              startsDance: (text) => _startsDance(lines, at, under: text),
            ))) {
      if (heading != null) {
        // Any heading starts a dance; a lone `#` one may be the file's title.
        start(heading.$2, level: heading.$1 == 1 ? 1 : 0, fromHeading: true);
      } else {
        start(_stripHeading(line), level: 0);
      }
      continue;
    }
    block.read(line, raw: raw, afterBlank: wasAfterBlank);
  }
  current?.close();

  // A heading above the dance level with no figures under it is the file's
  // own title or a section heading, not a dance; in a file whose dances are
  // split by blank lines, so is a lone `#` heading with no figures and no
  // details.
  // The text under a heading left out is kept, as `Label: value` and note
  // lines, in the notes of the dance after it (or before it, at the end).
  void leaveOut(bool Function(_Block b) out) {
    final kept = <_Block>[];
    final carried = <String>[];
    for (final b in blocks) {
      if (!out(b)) {
        b.leadNotes.insertAll(0, carried);
        carried.clear();
        kept.add(b);
        continue;
      }
      carried
        ..addAll([for (final (label, value) in b.labels) '$label: $value'])
        ..addAll(b.leadNotes)
        ..addAll(b.notes);
    }
    if (carried.isNotEmpty && kept.isNotEmpty) kept.last.notes.addAll(carried);
    if (kept.isEmpty) return;
    blocks
      ..clear()
      ..addAll(kept);
  }

  if (byHeadings) {
    if (blocks.any((b) => b.level >= danceLevel || b.figureLines.isNotEmpty)) {
      leaveOut((b) => b.level < danceLevel && b.figureLines.isEmpty);
    }
  } else if (blocks.any((b) => b.level != 1 || b.figureLines.isNotEmpty)) {
    // In a file with one `#` heading, whose dance has details or figures, a
    // paragraph of prose after it (a note: more than one line, or one ending
    // like a sentence) is that dance's note, not a dance. A title alone, or
    // a heading, still starts a dance.
    // One pass into a new list: a `removeAt` per folded paragraph made a file
    // of many paragraphs quadratic.
    if (blocks.where((b) => b.level == 1).length == 1) {
      final folded = <_Block>[blocks.first];
      for (final b in blocks.skip(1)) {
        final dance = folded.last;
        if (dance.level == 1 &&
            (dance.labels.isNotEmpty || dance.figureLines.isNotEmpty) &&
            !b.fromHeading &&
            b.labels.isEmpty &&
            b.figureLines.isEmpty &&
            (b.notes.isNotEmpty || _sentenceEnd.hasMatch(b.title))) {
          dance.notes
            ..add(b.title)
            ..addAll(b.notes);
        } else {
          folded.add(b);
        }
      }
      blocks
        ..clear()
        ..addAll(folded);
    }
    leaveOut((b) => b.level == 1 && b.figureLines.isEmpty && b.labels.isEmpty);
  }

  // Text before the first heading: a dance of its own when it reads as one,
  // else kept as notes so nothing is lost.
  if (preamble.isNotEmpty) {
    final lead = _Block(
      _stripHeading(preamble.first.line),
      level: 0,
      blankEndsFigures: false,
    );
    var afterHeading = false;
    for (final (:line, :raw, :afterBlank) in preamble.skip(1)) {
      if (afterBlank) lead.endFigureList();
      if (line.isEmpty) {
        lead.endText();
        continue;
      }
      if (_parseHeading(line) case (final level, final title)) {
        lead
          ..endFigureList()
          ..openSection(title, level: level)
          // `by Name` under `## About` says who the file is by.
          ..readsCredit = false;
        afterHeading = true;
        continue;
      }
      lead.read(line, raw: raw, afterBlank: afterBlank || afterHeading);
      afterHeading = false;
    }
    lead.close();
    if (lead.figureLines.isNotEmpty || lead.labels.isNotEmpty) {
      blocks.insert(0, lead);
    } else if (blocks.isNotEmpty) {
      blocks.first.leadNotes.addAll([
        for (final (:line, raw: _, afterBlank: _) in preamble)
          if (line.isNotEmpty) line,
      ]);
    } else {
      blocks.add(lead);
    }
  }
  if (blocks.length > kMaxTextDocumentDances) {
    throw const TextDocumentReadException(
      TextDocumentReadFailure.tooManyDances,
      limit: kMaxTextDocumentDances,
    );
  }
  return [for (final block in blocks) block.toDance()];
}

/// The end of a sentence: a title that ends like one is a note.
final RegExp _sentenceEnd = RegExp(r'[.!?。！？]$');

/// A Markdown thematic break (a line of three or more `-`, `*` or `_`), read as a
/// blank line that a text of an export doesn't go past ([_Block.endText]).
final RegExp _thematicBreak = RegExp(r'^(?:-{3,}|\*{3,}|_{3,})$');

/// [line] without a Markdown heading's `#`s.
String _stripHeading(String line) => _anyHeading.hasMatch(line)
    ? line.replaceFirst(_headingOpen, '').replaceFirst(_headingClose, '')
    : line;

final RegExp _headingOpen = RegExp(r'^#+\s*');
final RegExp _headingClose = RegExp(r'\s#+$');

/// Whether [line], after a blank line, reads as a detail of [block] rather
/// than a new dance's title: a `Label: value` line while [block] has no
/// figures yet, or a `by Name` line while it has only details. After a
/// dance's figures, a title such as `Petronella: Revisited` starts a dance.
bool _isLabelLine(String line, _Block block) =>
    block.figureLines.isEmpty &&
    !_hasPhraseLabel(line) &&
    !_listMarker.hasMatch(line) &&
    ((block.notes.isEmpty && splitByLine(line) != null) ||
        _labelOf(line) != null);

/// Whether the paragraph at [at] in [lines], after a blank line in a text of an
/// export (the place [under] in [_exportTexts]), starts the next dance rather
/// than going on with that text ([_Block.goesOnWith]).
///
/// It does when a line below its first says what a dance is (`Type:`,
/// `Formation:`, `Author:`) or is the label over its figures, when the paragraph
/// after it starts with such a line or with the label of a text that the export
/// writes no later than this one. Unless the first line ends as a title seldom
/// does (`Go slowly.`, `The A parts:`), it also does when `by Name` is straight
/// below that line, or when a line with a phrase label or a bracketed count is
/// anywhere below it or starts the paragraph after, or a line with its count at
/// its end is below it. A list or a bare number shows none: notes have those too.
bool _startsDance(List<String> lines, int at, {required int under}) {
  final title = trimFigureText(lines[at]);
  final mayBeTitle = !_endsNoTitle.hasMatch(title);
  var afterBlank = false;
  var alone = true;
  for (var i = at + 1; i < lines.length; i++) {
    // The file is refused once that line is read.
    if (lines[i].length > kMaxTextDocumentLineChars) return false;
    final line = trimFigureText(lines[i]);
    if (line.isEmpty) {
      afterBlank = true;
      continue;
    }
    if (_thematicBreak.hasMatch(line) || _parseHeading(line) != null) {
      return false;
    }
    if (_opensFigureList(line) ||
        _whatItIsNames.contains(_plainName(_labelOf(line)?.$1 ?? '')) ||
        afterBlank && (_exportText(line) ?? under + 1) <= under) {
      return true;
    }
    final item = line.replaceFirst(_listMarker, '');
    if (mayBeTitle &&
        (_hasPhraseLabel(item) ||
            _bracketedCount.hasMatch(item) ||
            !afterBlank && _countedStep.hasMatch(item) ||
            alone && splitByLine(line) != null)) {
      return true;
    }
    if (afterBlank) return false;
    alone = false;
  }
  return false;
}

/// The end of a line that is no title: a sentence's, or a label's. A title may
/// end in `?` or `!`.
final RegExp _endsNoTitle = RegExp(r'[.:。：]$');

/// Whether [line] is a label with no value that names the list of figures
/// (`Figures:`).
bool _opensFigureList(String line) => switch (_labelOf(line)) {
  (final label, '') => _figureListNames.contains(label.toLowerCase()),
  _ => false,
};

/// The place in [_exportTexts] of the text that [line] is the label of, alone on
/// its line (`Walkthrough:`), or null.
int? _exportText(String line) {
  final label = _plainLabelOf(line);
  if (label == null || label.$2.isNotEmpty) return null;
  final name = _plainName(label.$1);
  final at = _exportTexts.indexWhere((names) => names.contains(name));
  return at < 0 ? null : at;
}

/// [line] as a `Label: value` detail, or null. A web address (`https://…`) is
/// not a label and its scheme.
(String, String)? _labelOf(String line) {
  final bold = _boldLabel.firstMatch(line);
  final plain = bold == null
      ? line.replaceFirst('：', ':')
      : '${bold.group(2)!.trim()}: ${bold.group(3)}';
  final label = splitLabelLine(plain, maxWords: kMaxTextDocumentLabelWords);
  if (label == null ||
      label.$1.length > _maxLabelChars ||
      !_letter.hasMatch(label.$1) ||
      label.$2.startsWith('//')) {
    return null;
  }
  return label;
}

/// [_labelOf] for a label that is not in bold or italics: an export writes none
/// that is.
(String, String)? _plainLabelOf(String line) =>
    _boldLabel.hasMatch(line) ? null : _labelOf(line);

/// Whether [line] gives a value to one of [labels], as an export writes one.
bool _states(Set<String> labels, String line) => switch (_plainLabelOf(line)) {
  (final label, final value) =>
    value.isNotEmpty && labels.contains(label.toLowerCase()),
  null => false,
};

/// The details on [line] when it is what a text export writes of the music
/// (`Meter: 9/8 · Counted in 2 · Key: G`), else none: it starts with a
/// [_musicDetail] and has another. A part that is none goes on with the one before
/// it (`Key: G · D`).
List<(String, String)> _musicDetails(String line) {
  final parts = line.split(' · ');
  if (parts.length == 1 || _musicDetail(parts.first) == null) return const [];
  final details = <(String, String)>[];
  for (final part in parts) {
    if (_musicDetail(part) case final detail?) {
      details.add(detail);
    } else {
      final (label, value) = details.removeLast();
      details.add((label, '$value · $part'));
    }
  }
  return details.length == 1 ? const [] : details;
}

/// The meter, the key, the tempo or the beats per bar that [part] of a line
/// states, as a text export writes them, or null.
(String, String)? _musicDetail(String part) {
  if (_countedIn.firstMatch(part) case final counted?) {
    return (_beatsPerBarLabel, counted.group(1) ?? counted.group(2)!);
  }
  final label = _labelOf(part);
  return _musicNames.contains(_plainName(label?.$1 ?? '')) ? label : null;
}

/// A Markdown bold or italic label: `**Formation:** Becket`,
/// `**Formation**: Becket`, `***Formation*** : Becket`, `_Music:_ Any reel`.
/// The label group keeps any space before the colon, trimmed by the caller.
final RegExp _boldLabel = RegExp(
  r'^(\*{1,3}|_{1,3})([^*_:：]+)(?:[:：]\1|\1\s*[:：])\s*(.*)$',
);

/// A letter: a label has one, so `10:30 start` is not a label.
final RegExp _letter = RegExp(r'\p{L}', unicode: true);

/// The longest label, in characters: a longer one is a sentence with a colon
/// in it, also in a language written without spaces between words.
const int _maxLabelChars = 30;

/// Whether [line], after a blank line in a file split by blank lines, goes on
/// the dance before it as a figure rather than starting a dance: a list
/// marker, a phrase label or a bracketed count. A bare leading number does
/// not count, so a title such as `12 Days of Christmas` starts a dance.
///
/// Nor does a heading written as this app's export writes one (`— Part 2 —`):
/// a title may have dashes around it. A comment or a diagram written that way
/// goes on the dance.
bool _startsFigure(String line) =>
    _listMarker.hasMatch(line) ||
    _hasPhraseLabel(line) ||
    _bracketedCount.hasMatch(line) ||
    opensCommentOrDiagram(line);

bool _isFigureLine(String line) =>
    _isStepLine(line) || opensCommentOrDiagram(line);

/// Whether [line] is a figure by how it starts: a list marker, a phrase label
/// or a count.
bool _isStepLine(String line) =>
    _listMarker.hasMatch(line) ||
    _hasPhraseLabel(line) ||
    _leadingCount.hasMatch(line);

/// Whether [line] starts with a phrase label: the tune's, or in brackets one
/// the dance's author gave the step ([readStepMarks]).
///
/// A letter alone is none: it may be the tune's key.
bool _hasPhraseLabel(String line) =>
    splitPhraseLabel(line).$1 != null ||
    (phraseLabelAlone(line)?.contains(_digit) ?? false) ||
    _otherPhraseLabel.hasMatch(line) ||
    readStepMarks(line).phraseLabel != null;

/// A label past the ones of a plain tune, which a line may start with too:
/// `A3 cast off`, `D1: set`.
final RegExp _otherPhraseLabel = RegExp(r'^[A-D][1-9][.:)]?\s+\S');

final RegExp _digit = RegExp('[0-9]');

/// `Key:`, `**Key:**`.
final RegExp _endsAsLabel = RegExp(r':[*_]*$');

/// Whether [line], list marker aside, starts with a phrase label or a count:
/// a figure for certain, where a bulleted line may be a note.
bool _isTimedFigureLine(String line) {
  final rest = line.replaceFirst(_listMarker, '');
  return _hasPhraseLabel(rest) || _leadingCount.hasMatch(rest);
}

/// The label a `by Name` or `Author:` line is kept under: the English name
/// of the spreadsheet import's authors column, so it is matched to Authors.
const String _authorsLabel = 'Authors';

/// The label a `Counted in 2` is kept under: the English name of the spreadsheet
/// import's beats per bar column. An English dance's counts in bars are read by
/// it.
const String _beatsPerBarLabel = 'Beats per bar';

/// Whether a heading inside a dance is over no part of it (ADR-014 §7): it only
/// names the list of figures (`## Figures`, `## The dance`), a phrase of the
/// tune (`### A1`, `### B1 & B2 (16)`) or the dance's notes (`## Notes`), or it
/// has no word at all.
bool _isNoPart(String heading) {
  if (!_letterOrDigit.hasMatch(heading)) return true;
  // Longer than any name below.
  if (heading.length > 60) return false;
  if (_namesListOrNotes(heading)) return true;
  final name = _plainName(heading);
  // `(2)` is a number of its own.
  if (_lengthAlone.hasMatch(name) && _letter.hasMatch(name)) return true;
  if (!_phraseStart.hasMatch(name)) return false;
  return _phraseNames.hasMatch(_withoutCount(name));
}

/// [name] without how long the phrase is at its end: `a1` for `a1 (16)`. The `2`
/// of `a1-2` and `a1 & 2` is a phrase.
String _withoutCount(String name) =>
    _secondPhrase.hasMatch(name) ? name : name.replaceFirst(_countAtEnd, '');

final RegExp _secondPhrase = RegExp(
  r'[a-d][1-4](?:[-–,/]| ?[&+] ?| (?:and|und|og|et|en) )[2-4]$',
);

/// The phrase label that [heading], one over no part of the dance, gives the
/// steps under it: `A1` for `### A1 (16)`, `B1 & B2` for `### B1 and B2`. Null
/// for one that names no phrase.
String? _phraseLabelOf(String heading) => heading.length > 60
    ? null
    : phraseLabelAlone(
        _withoutCount(
              // Joined first, or `A 2` would lose its number.
              _plainName(
                heading,
              ).replaceAllMapped(_apart, (one) => '${one[1]}${one[2]}'),
            )
            .replaceFirst(_phraseWord, '')
            .replaceAll(_brackets, '')
            .replaceAllMapped(_nextTo, (one) => '${one[1] ?? one[2]} & ')
            .toUpperCase()
            .replaceAll(_andWord, ' & '),
      );

/// `b1b2`, `b1 b2`, `a b`: the first of two phrases with no word or mark between.
final RegExp _nextTo = RegExp(
  r'([a-d][1-4]) ?(?=[a-d][1-4])|([a-d])\s+(?=[a-d]\b)',
);

final RegExp _phraseWord = RegExp('^phrases? ');
final RegExp _brackets = RegExp(r'[()\[\]]');
final RegExp _andWord = RegExp(r'\s*(?:\b(?:AND|UND|OG|ET|EN)\b|[、と])\s*');

/// `a 1`, but not `a 4 bars`.
final RegExp _apart = RegExp(
  '\\b([a-d]) ([1-4])\\b(?! ?(?:$_barsOrBeats|$_times))',
  caseSensitive: false,
  unicode: true,
);

/// Whether [heading] only names the list of figures or the dance's notes.
bool _namesListOrNotes(String heading) {
  final name = _plainName(heading);
  if (_notesNames.contains(name)) return true;
  // `Figures (AABB)`, `Figures (32 bars)`. `Figure (2)` is a part.
  return _figureListNames.contains(name.replaceFirst(_tuneOrCount, '')) ||
      _otherListNames.contains(name.replaceFirst(_tuneInBrackets, ''));
}

/// [heading] in lower case, with straight apostrophes, and without emphasis or a
/// colon or a full stop at its end.
String _plainName(String heading) {
  final name = heading
      .replaceAll(_emphasisMarks, '')
      .replaceAll('’', "'")
      .trim();
  return (_endMark.hasMatch(name)
          ? name.substring(0, name.length - 1).trimRight()
          : name)
      .toLowerCase();
}

final RegExp _emphasisMarks = RegExp('[*_]');
final RegExp _endMark = RegExp('[:：.]\$');
final RegExp _letterOrDigit = RegExp(r'[\p{L}\p{N}]', unicode: true);

/// `16`, `16 counts`, `x2`, `1-8`, `bars 1-8`, in the app's languages. Another
/// word says something of its own: `2 stars`, `2nd`.
const String _barsOrBeats =
    '(?:bars?|beats?|counts?|cts?|measures?'
    // Danish, German, French, Dutch, Japanese.
    '|(?:takt)?slag|takt(?:er)?'
    '|schl[aä]ge?n?|takte?n?|zählzeit(?:en)?'
    '|mesures?|temps'
    '|maat|maten|tel(?:len)?'
    '|小節|拍|カウント)';

/// `2 gange`. Not before the number: `gang 2` is the second time.
const String _times = '(?:times|[x×]|gang(?:e)?|maal|mal|fois|keer|回)';
const String _oneLength =
    '(?:(?:$_barsOrBeats )?(?:times |[x×] ?)?'
    '\\d{1,3}(?: ?[〜～–-] ?\\d{1,3})?'
    '(?: ?(?:$_barsOrBeats|$_times)\\.?)?|twice)';
const String _phraseLength = '$_oneLength(?:, ?$_oneLength)?';

/// The count at the end of a step's line as a text export writes one, in the
/// app's languages: `(16 beats)`, `(1½ bars, not counted) ¶`.
final RegExp _countedStep = RegExp(
  '\\((?:\\d{1,4}½?|½) ?$_barsOrBeats(?!\\p{L})[^()]*\\)(?: ¶)?\$',
  caseSensitive: false,
  unicode: true,
);

/// How long a phrase is, or how often it is danced, after its name: `(16)`,
/// `[8 bars]`, `: 16 counts`, `: (16)`, `- 16`, ` 16`, `(x2)`, ` x2`.
final RegExp _countAtEnd = RegExp(
  '(?:(?: ?[:：,–-])? ?[(\\[（] ?$_phraseLength ?[)\\]）]'
  '|(?: ?[:：,–-] ?| )$_phraseLength)\$',
  unicode: true,
);

/// `(16)`, `[8 bars]`.
final RegExp _lengthAlone = RegExp(
  '^[(\\[（] ?$_phraseLength ?[)\\]）]\$',
  unicode: true,
);

/// The tune (`(AABB)`, `(A1 A2 B1 B2)`, `(ABAB x3)`) after the name of the list.
/// It starts with its A. One letter alone is a part's, and so are letters with a
/// mark between them: `Figure (A)`, `Figures (A–C)`.
const String _tune =
    '(?:a[1-4]?(?: ?[a-d][1-4]?)+|a1(?:[ ,/&+–-]*[a-d][1-4])+)'
    '(?:,? ?$_phraseLength)?';
final RegExp _tuneInBrackets = RegExp(' ?[(\\[（] ?$_tune ?[)\\]）]\$');
final RegExp _tuneOrCount = RegExp(
  ' ?[(\\[（] ?(?:$_tune|$_phraseLength) ?[)\\]）]\$',
  unicode: true,
);

/// How a phrase's name starts, which few headings do: the looks below are slow.
final RegExp _phraseStart = RegExp(r'^(?:phrases? )?[(\[]?[a-d]');

/// One phrase name, or several: `a1`, `b`, `(a1)`, `phrase b2`, `b1 & b2`,
/// `a1-a2`, `a1a2`, `aabb`. Letters run together only in the order of a tune, so
/// `bad` and `ad` are words.
final RegExp _phraseNames = RegExp(
  r'^(?:phrases? )?[(\[]?(?:'
  r'[a-d](?: ?[1-4])?'
  r'(?:(?:\s*[,/&+–、と-]\s*|\s+(?:and|und|og|et|en)\s+)'
  r'(?:[a-d](?: ?[1-4])?|[1-4])|\s+[a-d](?: ?[1-4])?)*'
  r'|(?:[a-d][1-4]){2,}'
  r'|a+(?:b+(?:c+d*)?)?'
  r')[)\].]?$',
);

/// More of what a heading over the list of figures may say, in lower case. As
/// labels of a detail (`Dance: 12`) they say nothing of the list.
const Set<String> _otherListNames = {
  // English
  'dance', 'figure', 'movements', 'sequence', 'the dance',
  // Danish
  'dansen', 'trin', 'trinene', 'ture', 'turene',
  // German
  'der tanz', 'tanzanleitung',
  // French
  'la danse', 'les pas', 'pas',
  // Dutch
  'beschrijving', 'de dans', 'passen',
};

/// What a heading over a dance's notes may say, in lower case. A list marker
/// makes a note under one a figure, and the figures after it would then stand
/// under a heading that isn't theirs.
const Set<String> _notesNames = {
  // English
  'background', "caller's notes", 'calling notes', 'comments', 'history',
  'music', 'note', 'notes', 'source', 'sources', 'teaching', 'teaching notes',
  'teaching points', 'teaching tips', 'tips', 'tune', 'tunes',
  // Danish
  'baggrund',
  'callingnoter',
  'kilde',
  'kilder',
  'kommentarer',
  'musik',
  'noter',
  // German
  'anmerkungen',
  'bemerkungen',
  'calling-notizen',
  'hinweise',
  'hintergrund',
  'notizen',
  'quelle', 'quellen', 'tipps',
  // French
  'commentaires', 'conseils', 'histoire', 'musique', "notes d'appel",
  'remarques',
  // Dutch
  'achtergrond',
  'bron',
  'bronnen',
  'callnotities',
  'muziek',
  'notities',
  'opmerkingen',
  // Japanese
  'コーリングノート', 'ノート', 'メモ', '備考', '注意', '音楽',
};

/// What a text export calls each text under a dance's figures, in the order it
/// writes them, in the app's languages, in lower case with straight apostrophes:
/// the calling notes, the walkthrough, the tunes and the published sources.
///
/// Not [_notesNames]: another name on a line of its own reads as it does in any
/// file.
const List<Set<String>> _exportTexts = [
  {
    'calling notes',
    // Danish, German, French, Dutch, Japanese.
    'callingnoter', 'calling-notizen', "notes d'appel", 'callnotities',
    'コーリングノート',
  },
  {'walkthrough', 'gennemgang', 'ablauf', 'déroulé', 'doorloop', 'ウォークスルー'},
  {'tunes', 'melodier', 'melodien', 'airs', 'melodieën', 'チューン'},
  {'sources', 'kilder', 'quellen', 'bronnen', 'ソース'},
];

/// The place of the calling notes in [_exportTexts].
const int _callingNotes = 0;

/// The place of the walkthrough in [_exportTexts]: the calling notes and it are
/// typed by the user and may have blank lines. An export writes none in the tunes
/// or the sources, so a blank line ends those.
const int _lastWithBlankLines = 1;

/// What a text export calls a dance's type, in the app's languages, in lower
/// case.
const Set<String> _typeNames = {'type', 'typ', 'タイプ'};

/// What a text export calls the formation, in the app's languages, in lower case.
const Set<String> _formationNames = {
  'formation',
  // Dutch, Japanese.
  'formatie', 'フォーメーション',
};

/// The details that say what a dance is, as a text export or a caller names
/// them, in lower case. A note may start with another label
/// (`Variation: swing instead`).
const Set<String> _whatItIsNames = {
  'author',
  'authors',
  ..._typeNames,
  ..._formationNames,
};

/// The labels of a dance's meter, key and tempo, as a text export names them, in
/// the app's languages, in lower case.
const Set<String> _musicNames = {
  'meter', 'key', 'tempo',
  // Danish, German, French, Dutch, Japanese.
  'taktart', 'toneart', 'tonart', 'mesure', 'tonalité', 'maatsoort',
  'toonsoort', '拍子', '調', 'テンポ',
};

/// How a text export says how many beats a bar is counted in, which it writes
/// with no label, in the app's languages.
final RegExp _countedIn = RegExp(
  '^(?:(?:counted in|talt i|gezählt in|comptée en|geteld in) (\\d{1,2})'
  r'|1小節(\d{1,2})拍で数える)$',
  caseSensitive: false,
  unicode: true,
);

/// What a text export calls the list of figures, in the app's languages, in lower
/// case.
const Set<String> _exportListNames = {
  // English and French, Danish, German and Dutch, Japanese.
  'figures', 'figurer', 'figuren', 'フィギュア',
};

/// What the list of a dance's figures is called, in the app's languages, in
/// lower case.
const Set<String> _figureListNames = {
  // English
  'calls', 'choreography', 'directions', 'figures', 'instructions', 'moves',
  'steps', 'the calls', 'the figures', 'the moves', 'the steps',
  // Danish
  'anvisninger', 'figurer', 'figurerne', 'instruktioner', 'koreografi',
  // German
  'anleitung', 'anweisungen', 'choreografie', 'choreographie', 'die figuren',
  'figuren', 'schritte', 'touren',
  // French
  'chorégraphie', 'les figures',
  // Dutch
  'aanwijzingen', 'de figuren', 'instructies',
  // Japanese
  'フィギュア', '指示', '振付', '振り付け',
};

class _Block {
  _Block(
    this.title, {
    required this.level,
    this.fromHeading = false,
    this.blankEndsFigures = true,
  });

  /// Whether a line after a blank line no longer goes on with the figures above
  /// it. Not so in the text above a file's first heading.
  final bool blankEndsFigures;

  /// Whether a heading started the block, rather than a title line.
  final bool fromHeading;

  final String title;

  /// The heading level that started the block (`#` 1, `##` 2), or 0.
  final int level;
  final labels = <(String, String)>[];
  final notes = <String>[];
  final leadNotes = <String>[];
  final figureLines = <String>[];

  /// Lines marked as a heading, a comment or a diagram that the next line will
  /// show to be among the figures or not: the dashes of `— Part 1 —` may be a
  /// credit's, and `» An easy one` above the details is no part of the figures.
  ///
  /// Handed on whole to a section and back ([openSection]), since a file may
  /// have as many headings as it has such lines.
  var _held = <String>[];

  /// The lines read since a label that names the list of figures (`Figures:`),
  /// each also as the file has it, or null when not straight under one. What they
  /// are shows once the list ends ([endFigureList]).
  List<({String line, String raw})>? _list;

  /// Whether an export writes the label that [_list] is under.
  bool _isExportLabel = false;

  /// Whether the dance starts as an export writes one: under a plain title, with
  /// its `Formation:` straight below its `Type:`.
  bool _startsAsExported = false;

  /// Whether the dance reads as one that an export wrote, by how it starts or by
  /// its figures ([_isExportList]). Only such a dance has a [_text].
  bool _exported = false;

  /// The text of an export that the lines now read are in, by its place in
  /// [_exportTexts]: its label as written, and its lines, with an empty one
  /// between two paragraphs.
  ({int text, String label, List<String> lines})? _text;

  /// Whether the line before ends as a label does: a letter under `Key:` is no
  /// phrase of the figures above.
  bool _underLabel = false;

  /// Whether the line before is a `Type:` with a value, as an export writes one.
  bool _underType = false;

  /// Whether a `by Name` line among the details at the top names the authors.
  bool readsCredit = true;

  /// The Markdown headings the lines now read are under, outermost first,
  /// that no figure has followed yet, each with the lines held straight above
  /// it ([_held]).
  final _sections = <({int level, String title, List<String> above})>[];

  /// The level of the last heading written among the figures, or 0.
  int _writtenLevel = 0;

  /// The phrase label of a heading that names one (`### A1`), and its level,
  /// until a step follows. The step's line then has it straight above it, as a
  /// file without headings writes one, below any heading, comment or diagram.
  ({int level, String label})? _phrase;

  /// Starts a section of the dance at a heading deeper than the dances'. It is
  /// kept only once a figure follows ([_addFigureLines]), and not when it names
  /// no part of the dance ([_isNoPart]), except that the list or the notes after
  /// a part it ends are kept, or the lines under it would read as that part's.
  /// It ends the sections beside and below it.
  void openSection(String title, {required int level}) {
    endText();
    var ended = _sections.length;
    while (ended > 0 && _sections[ended - 1].level >= level) {
      ended--;
    }
    if (ended < _sections.length) {
      final above = _sections[ended].above;
      for (final section in _sections.skip(ended + 1)) {
        above.addAll(section.above);
      }
      _held = above..addAll(_held);
      _sections.removeRange(ended, _sections.length);
    }
    if (_phrase case final phrase? when phrase.level >= level) _phrase = null;
    final endsPart = _sections.isEmpty && _writtenLevel >= level;
    if (_isNoPart(title) && !(endsPart && _namesListOrNotes(title))) {
      if (_phraseLabelOf(title) case final label?) {
        _phrase = (level: level, label: label);
      }
      return;
    }
    // Above the first figure, a line in dashes is a credit.
    if (figureLines.isEmpty) _noteHeld();
    _sections.add((level: level, title: title, above: _held));
    _held = [];
  }

  /// Adds [lines] to the figures, under the headings waiting for one.
  void _addFigureLines(Iterable<String> lines) {
    for (final (:level, :title, :above) in _sections) {
      _writtenLevel = level;
      figureLines
        ..addAll(above)
        ..addAll(
          figureLineToText(
            figureLineOf(FigureLineKind.heading, text: title),
            words: (text) => text,
          ),
        );
    }
    _sections.clear();
    for (final line in lines) {
      if (_phrase case final phrase?
          when !opensFigureLine(line) && !isFigureLineRow(line)) {
        figureLines.add(phrase.label);
        _phrase = null;
      }
      figureLines.add(line);
    }
  }

  /// Ends the dance: a line still held has no figure under it.
  void close() {
    endFigureList();
    endText();
    _noteHeld();
    _sections.clear();
  }

  /// Makes notes of the lines held, and of those held above the headings that
  /// no figure has followed yet: what comes next shows them to be no figures.
  void _noteHeld() {
    for (final section in _sections) {
      notes.addAll(section.above);
      section.above.clear();
    }
    notes.addAll(_held);
    _held.clear();
  }

  /// Ends the list under a `Figures:` label, as a blank line does.
  ///
  /// A list as an export writes one is all figures, and so is one with a figure
  /// written that way in a dance that starts as an export does. In any other, a
  /// heading, a comment or a diagram shows the lines above and below it to be
  /// figures. With none, its lines are read as any others.
  void endFigureList() {
    final list = _list;
    _list = null;
    if (list == null || list.isEmpty) return;
    if (_isExportLabel &&
        (_startsAsExported
            ? list.any((row) => _isExportStep(row.line))
            : _isExportList(list))) {
      _exported = true;
      _addExportList(list);
      return;
    }
    final shown = list.indexWhere((row) => opensFigureLine(row.line));
    for (final (at, (:line, raw: _)) in list.indexed) {
      if (at <= shown) {
        _addFigure(line);
      } else {
        _read(line, afterBlank: false);
      }
    }
    // A second such label among them starts no list that goes on after this.
    _list = null;
  }

  /// Whether every line of [list] is one that an export writes among a dance's
  /// figures: a step ([_isExportStep]), a line of its note, indented below it, or
  /// a heading, a comment or a diagram. One at least is a step.
  static bool _isExportList(List<({String line, String raw})> list) {
    final indent = _indentOf(list.first.raw);
    var hasStep = false;
    var underStep = false;
    for (final (:line, :raw) in list) {
      if (underStep && _indentOf(raw) > indent) continue;
      underStep = !_isMarked(line);
      if (!underStep) continue;
      if (!_isExportStep(line)) return false;
      hasStep = true;
    }
    return hasStep;
  }

  /// Whether [line] is a step as an export writes one: with its count at its end,
  /// no list marker, and more than a phrase's name before it.
  static bool _isExportStep(String line) {
    final count = _countedStep.firstMatch(line);
    if (count == null || _listMarker.hasMatch(line)) return false;
    final step = line.substring(0, count.start).trim();
    return step.isNotEmpty && phraseLabelAlone(step) == null;
  }

  /// Adds [list], one that an export wrote, to the figures. A line indented below
  /// a step ([_isExportStep], whose words may start like a list item) is its note, and is kept indented, which the
  /// spreadsheet import reads as one. It reads no line with a count of its own so.
  void _addExportList(List<({String line, String raw})> list) {
    final indent = _indentOf(list.first.raw);
    var underStep = false;
    for (final (:line, :raw) in list) {
      final counted = _countedStep.hasMatch(line);
      if (underStep && !counted && _indentOf(raw) > indent) {
        // [line] may have the indent.
        figureLines.add('    ${raw.trim()}');
        continue;
      }
      underStep =
          _isExportStep(line.replaceFirst(_listMarker, '')) && !_isMarked(line);
      _addFigure(line);
    }
  }

  static int _indentOf(String raw) => raw.length - raw.trimLeft().length;

  /// Whether [line] is of a heading, a comment or a diagram among the figures.
  static bool _isMarked(String line) =>
      opensFigureLine(line) || isFigureLineRow(line);

  /// Ends the text of an export that the lines were in ([_text]).
  void endText() {
    if (_text case (:final text, :final label, :final lines)?) {
      if (text == _callingNotes) {
        notes.addAll(lines);
      } else {
        labels.add((label, lines.join('\n')));
      }
    }
    _text = null;
  }

  /// Whether [line], after a blank line in a file split by blank lines, goes on
  /// with this dance as an export writes one: it is the label of a text under the
  /// figures, or more of such a text. [startsDance] tells whether a dance starts
  /// there, given the text's place in [_exportTexts].
  bool goesOnWith(String line, {required bool Function(int text) startsDance}) {
    if (!_exported) return false;
    if (_exportText(line) != null) return true;
    final text = _text?.text;
    return text != null && text <= _lastWithBlankLines && !startsDance(text);
  }

  /// Whether [line] goes on with [text], the text of an export above it. In a
  /// dance with no figures yet, one with a phrase label or a count is a figure,
  /// and so, after a blank line, is any that starts as one.
  bool _isInText(int text, String line, {required bool afterBlank}) {
    if (afterBlank && text > _lastWithBlankLines) return false;
    if (figureLines.isNotEmpty) return true;
    return !_hasPhraseLabel(line) &&
        !_bracketedCount.hasMatch(line) &&
        !_opensFigureList(line) &&
        !(afterBlank && _startsFigure(line));
  }

  /// Whether [line] settles the lines held above it as figures.
  bool _heldAreFigures(String line, {required bool afterBlank}) =>
      figureLines.isNotEmpty
      // A line straight under it goes on with the figures, as below.
      ? _isFigureLine(line) || !afterBlank && !opensHeading(line)
      : _isStepLine(line) && !afterBlank;

  /// Reads one non-blank line of the dance, [raw] as the file has it;
  /// [afterBlank] when a blank line came before it.
  void read(String line, {required String raw, required bool afterBlank}) {
    if (_list case final list?) {
      list.add((line: line, raw: raw));
      return;
    }
    if (_exportText(line) case final text? when afterBlank && _exported) {
      endText();
      _noteHeld();
      _text = (text: text, label: _labelOf(line)!.$1, lines: []);
      return;
    }
    if (_text case (:final text, label: _, :final lines)?) {
      if (_isInText(text, line, afterBlank: afterBlank)) {
        if (afterBlank && lines.isNotEmpty) lines.add('');
        lines.add(raw.trimRight());
        return;
      }
      endText();
    }
    _read(line, afterBlank: afterBlank);
  }

  /// Adds [line] to the figures without its list marker.
  void _addFigure(String line) {
    final figure = trimFigureText(line.replaceFirst(_listMarker, ''));
    if (figure.isNotEmpty) _addFigureLines([figure]);
  }

  void _read(String line, {required bool afterBlank}) {
    final underType = _underType && !afterBlank;
    _underType = false;
    final underLabel = _underLabel;
    _underLabel = _endsAsLabel.hasMatch(line) && phraseLabelAlone(line) == null;
    if (_held.isNotEmpty) {
      if (_heldAreFigures(line, afterBlank: afterBlank)) {
        // Of two in dashes above the first figure, the first is a credit.
        final dashed = figureLines.isEmpty
            ? _held.takeWhile(opensHeading).length
            : 0;
        final credits = dashed > 1 ? dashed - 1 : 0;
        notes.addAll(_held.take(credits));
        _addFigureLines(_held.skip(credits));
        _held.clear();
      } else if (figureLines.isNotEmpty
          ? opensHeading(line)
          : !afterBlank && (opensFigureLine(line) || isFigureLineRow(line))) {
        _held.add(line);
        return;
      } else {
        _noteHeld();
      }
    }
    // A line straight after a figure line goes on the figures (a card's
    // wrapped line, or `Circle left: 3 places`), even when it has a colon.
    final continuesFigures =
        figureLines.isNotEmpty && !(afterBlank && blankEndsFigures);
    if (!continuesFigures &&
        (opensHeading(line) ||
            figureLines.isEmpty && opensCommentOrDiagram(line))) {
      _held.add(line);
      return;
    }
    if (!continuesFigures &&
        !opensCommentOrDiagram(line) &&
        !_hasPhraseLabel(line) &&
        !_listMarker.hasMatch(line)) {
      // `by Name` names the authors only among the details at the top, so a
      // note such as `By the end everyone is home.` stays a note.
      final by = readsCredit && figureLines.isEmpty && notes.isEmpty
          ? splitByLine(line)
          : null;
      if (by != null) {
        labels.add((_authorsLabel, by));
        return;
      }
      final music = _startsAsExported && _countedIn.hasMatch(line)
          ? [_musicDetail(line)!]
          : _musicDetails(line);
      if (music.isNotEmpty) {
        _noteHeld();
        labels.addAll(music);
        return;
      }
      final label = _listMarker.hasMatch(line) ? null : _labelOf(line);
      if (label != null) {
        _noteHeld();
        if (level == 0 && !fromHeading) {
          if (underType && _states(_formationNames, line)) {
            _startsAsExported = _exported = true;
          }
          _underType = _states(_typeNames, line);
        }
        // `Author:` and `Authors:` are one label, as the Caller's Companion
        // text adapter reads them, named as the spreadsheet import's column.
        labels.add(
          label.$1.toLowerCase() == 'author'
              ? (_authorsLabel, label.$2)
              : label,
        );
        if (label.$2.isEmpty &&
            _figureListNames.contains(label.$1.toLowerCase())) {
          _list = [];
          _isExportLabel = _exportListNames.contains(
            _plainLabelOf(line)?.$1.toLowerCase(),
          );
          _underLabel = false;
        }
        return;
      }
    }
    // A line that does not look like a figure continues the figures only
    // straight after one (a card's wrapped line); after a blank line it is
    // prose, such as a note under a Markdown list.
    if (_isFigureLine(line) ||
        continuesFigures && !(underLabel && phraseLabelAlone(line) != null)) {
      _addFigure(line);
      return;
    }
    _noteHeld();
    notes.add(_stripHeading(line));
  }

  TextDocumentDance toDance() => TextDocumentDance(
    title: title,
    labels: List.unmodifiable(labels),
    notes: List.unmodifiable([...leadNotes, ...notes]),
    figureLines: List.unmodifiable(figureLines),
  );
}

/// The header of the column [textDocumentToCsv] puts a dance's title in.
const String kTextDocumentTitleColumn = 'Title';

/// The header of the column for a dance's lines that are neither a label nor
/// a figure.
const String kTextDocumentNotesColumn = 'Calling notes';

/// The header of the column for a dance's figure lines.
const String kTextDocumentFiguresColumn = 'Figures';

/// [dances] as a spreadsheet the CSV import reads (#2329), comma-separated
/// ([encodeCsv], whose formula guard the import undoes): a header row, then
/// one row per dance. The columns are the title ([titleColumn]), one per
/// label the file uses (first-seen spelling; labels that differ only in case
/// share one), the notes ([notesColumn]) and the figures ([figuresColumn]);
/// the app passes their names in the UI language.
/// A label a dance repeats is joined with `, ` in its cell; notes and
/// figures are one per line.
///
/// Throws [TextDocumentReadException] for more than [kMaxTextDocumentLabels]
/// labels, or a cell over [kMaxTextDocumentLineChars].
String textDocumentToCsv(
  List<TextDocumentDance> dances, {
  String titleColumn = kTextDocumentTitleColumn,
  String notesColumn = kTextDocumentNotesColumn,
  String figuresColumn = kTextDocumentFiguresColumn,
}) {
  final labelColumns = <String, int>{};
  final labelNames = <String>[];
  for (final dance in dances) {
    for (final (label, _) in dance.labels) {
      final key = label.toLowerCase();
      if (labelColumns.containsKey(key)) continue;
      if (labelNames.length == kMaxTextDocumentLabels) {
        throw const TextDocumentReadException(
          TextDocumentReadFailure.tooManyLabels,
          limit: kMaxTextDocumentLabels,
        );
      }
      labelColumns[key] = labelNames.length;
      labelNames.add(label);
    }
  }
  String cell(String value) {
    // Measured as written, with the formula guard's apostrophe, which the
    // spreadsheet reader counts.
    if (guardCsvFormula(value).length > kMaxTextDocumentLineChars) {
      throw const TextDocumentReadException(
        TextDocumentReadFailure.danceTooLong,
        limit: kMaxTextDocumentLineChars,
      );
    }
    return value;
  }

  final rows = <List<String>>[
    [titleColumn, ...labelNames, notesColumn, figuresColumn],
  ];
  for (final dance in dances) {
    final values = List<List<String>>.generate(labelNames.length, (_) => []);
    for (final (label, value) in dance.labels) {
      values[labelColumns[label.toLowerCase()]!].add(value);
    }
    rows.add([
      cell(dance.title),
      for (final v in values) cell(v.join(', ')),
      cell(dance.notes.join('\n')),
      cell(dance.figureLines.join('\n')),
    ]);
  }
  return encodeCsv(rows);
}

/// The column mapping a text file starts with in the map-columns step: the
/// title, notes and figures columns mapped, each label column by [autoMapped]
/// (the spreadsheet import's header matching), and a label nothing matched
/// kept in the calling notes with its label ([CsvColumnMapping.labelledNotes]),
/// so nothing is lost unless the caller chooses Ignore.
List<CsvColumnMapping> textDocumentDefaultColumns(
  List<String> header,
  List<CsvColumnMapping> autoMapped,
) => [
  for (var i = 0; i < header.length; i++)
    if (i == 0)
      const CsvColumnMapping(CsvColumnTarget.title)
    else if (i == header.length - 1)
      const CsvColumnMapping(CsvColumnTarget.figures)
    else if (i == header.length - 2)
      const CsvColumnMapping(CsvColumnTarget.callingNotes)
    else if (i < autoMapped.length &&
        autoMapped[i].target != CsvColumnTarget.ignore &&
        autoMapped[i].target != CsvColumnTarget.title &&
        autoMapped[i].target != CsvColumnTarget.figures)
      autoMapped[i]
    else
      CsvColumnMapping.labelledNotes,
];
