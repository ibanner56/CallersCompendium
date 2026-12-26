import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';

/// A line of a dance that isn't a step (ADR-014 §3.1): [kind] with its [text]
/// and, for a diagram, its [drawing]. [beats] is the count an older build may
/// have given it; the app writes 0.
Figure figureLine(
  FigureLineKind kind,
  String text, {
  int beats = 0,
  String? drawing,
}) => testFigure(
  move: customMove,
  params: {
    'text': text,
    'beats': beats,
    lineKindParam: kind.name,
    drawingParam: ?drawing,
  },
);

Figure headingLine(String text, {int beats = 0}) =>
    figureLine(FigureLineKind.heading, text, beats: beats);

Figure commentLine(String text, {int beats = 0}) =>
    figureLine(FigureLineKind.comment, text, beats: beats);

/// A diagram captioned [caption], or with none.
Figure diagramLine(
  String drawing, {
  String caption = uncaptionedDiagramText,
  int beats = 0,
}) =>
    figureLine(FigureLineKind.diagram, caption, beats: beats, drawing: drawing);

/// A picture whose spacing, line breaks and letters are all part of it: the
/// letters are role words to a note, and leading, trailing and doubled spaces
/// and a tab would go if anything trimmed or reflowed it.
const String sampleDrawing =
    '\n   Lark    Robin  \n\n  L1   R1\t\n    x--gents--x\n  L2   R2   \n ';
