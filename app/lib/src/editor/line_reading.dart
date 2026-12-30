import 'package:compendium_core/compendium_core.dart';

/// A typed line and the figures it became (ADR-015), as the rows that hold them
/// keep it ([FigureDraft.readFrom]). It lasts as long as the rows are being
/// edited, and is never saved.
class LineReading {
  LineReading({
    required this.typed,
    required this.line,
    required List<Figure> figures,
    this.taught = const {},
  }) : figures = List.unmodifiable(figures);

  /// The line as it was typed.
  final String typed;

  /// The line with canonical role words ([canonicalizeText]).
  final String line;

  /// What it was read as: for one the app could not read, its text.
  final List<Figure> figures;

  /// Which of [figures], by position, the caller chose, for this line or in a
  /// lesson ([LearnedReading.taught]), so that a value they lack is one the
  /// caller left out.
  final Set<int> taught;

  /// Whether the caller chose to leave a line that the app could not read as
  /// text. The copies of the row that undo keeps share it, so that undoing
  /// something else doesn't ask about the line again.
  bool isLeftAsText = false;

  /// The line in the words of [dialect]: as it was typed, unless the dialect's
  /// words for the roles have changed since.
  String shownIn(Dialect dialect) => canonicalizeText(typed, dialect) == line
      ? typed
      : _proseRenderer.renderFreeText(line, dialect);

  static final FigureRenderer _proseRenderer = FigureRenderer(
    shippedTaxonomies.anyForm,
  );
}

/// [line] as a message quotes it: cut short when it is long.
String shortenedLine(String line) {
  final cut = truncateOnRuneBoundary(line, 60);
  return cut.length < line.length ? '${cut.trimRight()}…' : line;
}

/// Whether a lesson for a line in a dance of [taxonomy]'s form can hold
/// [figure]: not one of the caller's own figures ([canBeTaught]), nor text that
/// no figure was chosen for, which says no more than the line does.
bool isForLesson(Figure figure, Taxonomy taxonomy) =>
    !_holdsText(figure) && canBeTaught(figureOfLesson(figure), taxonomy);

bool _holdsText(Figure figure) =>
    figure.isContainer ? figure.subFigures.any(_holdsText) : figure.isCustom;
