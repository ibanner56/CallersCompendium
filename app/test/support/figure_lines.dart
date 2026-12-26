import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';

/// Headings, comments and diagrams (ADR-014) for widget and export tests, and
/// a dance made up to hold each of them.

/// A picture whose letters are role words in some dialects and whose spaces
/// are what it says.
const samplePicture = '''
     ↑ up
  W1  M2
  M1  W2
   └──┘''';

Figure headingLine(String text, {String? note}) =>
    figureLineOf(FigureLineKind.heading, text: text).copyWith(note: note);

Figure commentLine(String text, {String? note}) =>
    figureLineOf(FigureLineKind.comment, text: text).copyWith(note: note);

Figure diagramLine(String drawing, {String caption = '', String? note}) =>
    figureLineOf(
      FigureLineKind.diagram,
      text: caption,
      drawing: drawing,
    ).copyWith(note: note);

/// An English step of [beats].
Figure leadStep([int beats = 12]) =>
    testFigure(move: 'ecd_lead', params: {'beats': beats});

Figure setStep([int beats = 12]) =>
    testFigure(move: 'ecd_set', params: {'beats': beats});

/// A dance of two phrases of 24 beats with each kind of line in it: a heading
/// above the first step and one in the middle of A2, a comment inside A1 and a
/// diagram under the second heading.
Dance paperLantern() => Dance(
  id: 'paper-lantern',
  title: 'The Paper Lantern',
  form: DanceForm.ecd,
  phraseStructure: '2*8*3',
  figures: [
    headingLine('Part 1'),
    leadStep(),
    commentLine('Everyone is home.\nthe role1s rest'),
    setStep(),
    leadStep(),
    headingLine('Part 2', note: 'slower'),
    diagramLine(samplePicture, caption: 'Where the lines stand'),
    setStep(),
  ],
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
);
