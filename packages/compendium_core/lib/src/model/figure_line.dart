import 'figure.dart';
import 'step_marks.dart';

/// The `params` key that says a [customMove] entry is a line that isn't a step
/// (ADR-014 §3.1): a [FigureLineKind]'s name.
///
/// It lives in `params`, as a use of a figure of your own does, because an
/// older build keeps `params` whole, where a new key beside them would make a
/// peer refuse the dance. Read it through [FigureLines.lineKind], never by
/// hand.
const String lineKindParam = 'lineKind';

/// The `params` key holding the picture of a [FigureLineKind.diagram], as it
/// was typed (ADR-014 §3.4). Its spacing, line breaks and role letters are the
/// picture, so nothing may reword or trim it: replacing role words, on save or
/// for a reader's terms, applies to the line's `text` and never to this. Text
/// from an untrusted file still loses its control characters, as every other
/// field does. Read it through [FigureLines.drawing].
const String drawingParam = 'drawing';

/// The two `params` keys such a line adds to a [customMove] figure.
const Set<String> figureLineParams = {lineKindParam, drawingParam};

/// Upper bound on a drawing's length, in UTF-16 code units: the limit of a
/// figure's walkthrough snippet (ADR-012 §5). [clampDrawing] applies it.
const int kMaxDrawingLength = kMaxWalkthroughSnippetLength;

/// The `text` of a diagram with no caption. It is what a build that doesn't
/// know these lines shows in place of the picture, so it isn't a caption
/// itself ([FigureLines.lineText]).
const String uncaptionedDiagramText = 'Diagram';

/// What a line of a dance that isn't a step is (ADR-014 §3.1). The names are
/// stored.
enum FigureLineKind {
  /// The title of a part, such as "Part 2".
  heading,

  /// A remark on its own line, such as "All home".
  comment,

  /// A picture of where the dancers stand, with an optional caption.
  diagram,
}

/// How a top-level entry of a dance's figures is told from a step.
///
/// This is the one test for "is this a step". Whatever counts, times,
/// searches or compares a dance's figures asks [isStep], or reads a list
/// already filtered by [FigureSteps.steps] or `DecodedFigures.steps`;
/// `app/test/figure_line_readers_test.dart` lists every reader of a dance's
/// whole list and fails on one it doesn't know.
///
/// Only a dance's own top-level list has these lines (ADR-014 §3.1). A
/// container's child, a shorthand's, a compound's or a figure of your own's
/// figure is always a step, whatever its `params` say, so ask only about an
/// entry of a dance's own list.
extension FigureLines on Figure {
  /// What kind of line this entry is, or null for a step.
  ///
  /// A `lineKind` this build doesn't know, from a newer one, is null too: the
  /// entry then reads as the plain free text it also is, so it is shown rather
  /// than hidden.
  FigureLineKind? get lineKind {
    if (!isCustom) return null;
    final name = params[lineKindParam];
    return FigureLineKind.values.where((kind) => kind.name == name).firstOrNull;
  }

  /// Whether this carries either of the keys such a line adds, readable or
  /// not, wherever it is.
  bool get hasLineParams =>
      isCustom && figureLineParams.any((key) => params.containsKey(key));

  /// Whether this entry is something to dance, not a heading, a comment or a
  /// diagram. The marker decides, not the beats: a marked line isn't a step
  /// even when an older build has given it a count.
  bool get isStep => lineKind == null;

  /// This figure as the step it is anywhere but in a dance's own list: itself
  /// without the keys such a line adds, or a step's marks ([StepMarks]).
  ///
  /// Code that reads a container's children as if they were entries of the
  /// dance asks for each this way. An older build can group a heading into a
  /// container, and [isStep] would wrongly take it for a heading there.
  Figure get asStep => hasLineParams || hasStepMarks
      ? copyWith(
          params: {
            for (final entry in params.entries)
              if (!(isCustom && figureLineParams.contains(entry.key)) &&
                  !stepMarkParams.contains(entry.key))
                entry.key: entry.value,
          },
        )
      : this;

  /// How long this entry takes: [beats] for a step, and none for a line that
  /// isn't one.
  int get stepBeats => isStep ? beats : 0;

  /// The beats this entry adds to its dance: [stepBeats], or none for a step
  /// left out of the count ([StepMarks.isUncounted]).
  int get countedBeats => isUncounted ? 0 : stepBeats;

  /// The words of a line that isn't a step: a heading's or a comment's text,
  /// or a diagram's caption. `''` for a diagram without one, and for a step.
  String get lineText {
    final kind = lineKind;
    final text = params['text'];
    if (kind == null || text is! String) return '';
    if (kind == FigureLineKind.diagram && text == uncaptionedDiagramText) {
      return '';
    }
    return text;
  }

  /// A diagram's picture, or `''` when it has none or this isn't a diagram.
  /// Spaces and line breaks alone draw nothing, so they count as none.
  String get drawing {
    if (lineKind != FigureLineKind.diagram) return '';
    final raw = params[drawingParam];
    return raw is String && raw.trim().isNotEmpty ? raw : '';
  }

  /// The rows of [drawing] as a screen or a page draws them, one line of text
  /// each: a tab goes on to the next multiple of eight characters, any kind of
  /// space takes the width of one, and blank rows above and below the picture
  /// are left out. Empty when there is no picture. The stored picture stays as
  /// it was typed.
  List<String> get drawingRows {
    if (drawing.isEmpty) return const [];
    final rows = [for (final row in drawing.split(_lineBreak)) _drawnRow(row)];
    bool drawn(String row) => row.trim().isNotEmpty;
    return rows.sublist(rows.indexWhere(drawn), rows.lastIndexWhere(drawn) + 1);
  }

  /// Whether this is a line that holds nothing: a heading or a comment with no
  /// words, or a diagram with neither a picture nor a caption, and no note or
  /// teaching text either. It is neither saved nor imported (ADR-014 §3.4).
  bool get isEmptyLine =>
      lineKind != null &&
      drawing.isEmpty &&
      [
        lineText,
        note,
        walkthroughOverride,
      ].every((words) => words == null || words.trim().isEmpty);
}

/// A line of [kind] as a dance stores it (ADR-014 §3.1): [text] is a heading's
/// or a comment's words, or a diagram's caption, and [drawing] a diagram's
/// picture. It has no beats and no origin: a line is stored as typed by the
/// user, even one that came from an import.
///
/// A diagram given no caption stores [uncaptionedDiagramText], and [drawing]
/// is cut to the length a drawing may have ([clampDrawing]). Nothing else is
/// changed: role words are the caller's to replace, in [text] only.
Figure figureLineOf(
  FigureLineKind kind, {
  String text = '',
  String drawing = '',
}) {
  final isDiagram = kind == FigureLineKind.diagram;
  return Figure(
    move: customMove,
    params: {
      'text': isDiagram && text.trim().isEmpty ? uncaptionedDiagramText : text,
      'beats': 0,
      lineKindParam: kind.name,
      if (isDiagram && drawing.isNotEmpty) drawingParam: clampDrawing(drawing),
    },
  );
}

/// [figure], a free-text step of a dance's own list, as a line of [kind]: its
/// words and its note, with no count, progression mark, origin or step's marks
/// ([figureLineOf]). The words stay as they are stored. A step of the
/// walkthrough written for it goes after its note, since a walkthrough has no
/// step for a line and would leave it out.
Figure figureAsLine(Figure figure, FigureLineKind kind) {
  assert(figure.isCustom, 'Only a free-text line can be made one.');
  final text = figure.params['text'];
  final note = [
    for (final words in [figure.note, figure.walkthroughOverride])
      if (words?.trim() case final words? when words.isNotEmpty) words,
  ].join('; ');
  return figureLineOf(
    kind,
    text: text is String ? text : '',
  ).copyWith(note: note.isEmpty ? null : note);
}

final RegExp _lineBreak = RegExp('\r\n|[\n\r\u2028\u2029\u0085]');
final RegExp _space = RegExp(r'\s');

String _drawnRow(String row) {
  final drawn = StringBuffer();
  for (final (i, part) in row.split('\t').indexed) {
    if (i > 0) drawn.write(' ' * (8 - drawn.length % 8));
    drawn.write(part.replaceAll(_space, ' '));
  }
  return drawn.toString();
}

/// The steps of a dance's own figure list.
extension FigureSteps on Iterable<Figure> {
  /// These entries without the ones that aren't steps ([FigureLines.isStep]).
  List<Figure> get steps => [
    for (final figure in this)
      if (figure.isStep) figure,
  ];

  /// The number of the step at [index] of this list, as anyone counting the
  /// dance's figures would give it: from 1, and not counting a heading, a
  /// comment or a diagram before it.
  int stepNumber(int index) =>
      take(index + 1).where((figure) => figure.isStep).length;
}

/// [figures] as they are saved and imported: without a line that holds nothing
/// ([FigureLines.isEmptyLine]). [figures] itself when it has none.
List<Figure> withoutEmptyLines(List<Figure> figures) =>
    figures.any((figure) => figure.isEmptyLine)
    ? [
        for (final figure in figures)
          if (!figure.isEmptyLine) figure,
      ]
    : figures;

/// [drawing] cut to [kMaxDrawingLength] without splitting a surrogate pair,
/// and otherwise exactly as given.
String clampDrawing(String drawing) {
  if (drawing.length <= kMaxDrawingLength) return drawing;
  var end = kMaxDrawingLength;
  final last = drawing.codeUnitAt(end - 1);
  if (last >= 0xD800 && last <= 0xDBFF) end -= 1;
  return drawing.substring(0, end);
}
