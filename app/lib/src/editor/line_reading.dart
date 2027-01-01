import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/foundation.dart' show listEquals;

/// How a typed line became the figures it did (ADR-015): what a row that came
/// from it ([FigureDraft.readFrom]) says when asked why it is the figure it is.
/// It lasts as long as the rows are being edited, and is never saved.
class LineReading {
  LineReading({
    required this.typed,
    required this.line,
    required List<Figure> figures,
    this.taught = const {},
    this.taughtSides = const {},
    required this.hasReason,
    this.isPartly = false,
    this.kind,
    List<String> lessonIds = const [],
    List<String> lessonLines = const [],
  }) : figures = List.unmodifiable(figures),
       lessonIds = List.unmodifiable(lessonIds),
       lessonLines = List.unmodifiable(lessonLines);

  /// The line as it was typed.
  final String typed;

  /// The line with canonical role words ([canonicalizeText]).
  final String line;

  /// What it was read as: for one the app could not read, its text.
  final List<Figure> figures;

  /// [figures] as its rows had them, with the values that the caller has set as
  /// defaults for what the line left out.
  late List<Figure> asPlaced = figures;

  /// Which of [figures], by position, the caller chose, for this line or in a
  /// lesson ([LearnedReading.taught]), so that a value they lack is one the
  /// caller left out.
  final Set<int> taught;

  /// Which sides of a meanwhile among [figures] those are, by the group's position
  /// ([LearnedReading.taughtSides]).
  final Map<int, Set<int>> taughtSides;

  /// Whether it can say why it is what it is, and be corrected. Not so while the
  /// lesson that it is said to come from isn't kept. The copies of the row that
  /// undo keeps share it.
  bool hasReason;

  /// Whether it can never say why: one of the caller's shorthands has a part in
  /// the line, or [figures] are only some of those the line became.
  final bool isPartly;

  /// How the caller's lessons read it, or null when the app's own reader did.
  final LearnedReadingKind? kind;

  /// The lessons it was read from.
  final List<String> lessonIds;

  /// The lines of the lessons it was read from, with canonical role words.
  final List<String> lessonLines;

  /// Whether the caller chose to leave a line that the app could not read as
  /// text. The copies of the row that undo keeps share it, so that undoing
  /// something else doesn't ask about the line again.
  bool isLeftAsText = false;

  /// The sides of a meanwhile that the caller chose to leave as text, by their
  /// lines with canonical role words, shared as [isLeftAsText] is.
  final Set<String> sidesLeftAsText = {};

  /// Whether the caller said what a side means and it couldn't be kept as a rule:
  /// then no rule is the whole reason for what the line is.
  bool hasUnkeptSide = false;

  /// Gives it its reason, once the rules for its sides are kept, if they are all of
  /// it.
  void giveReasonOfSides() => hasReason = !hasUnkeptSide && !isPartly;

  /// The line in the words of [dialect]: as it was typed, unless the dialect's
  /// words for the roles have changed since.
  String shownIn(Dialect dialect) => canonicalizeText(typed, dialect) == line
      ? typed
      : _proseRenderer.renderFreeText(line, dialect);

  static final FigureRenderer _proseRenderer = FigureRenderer(
    shippedTaxonomies.anyForm,
  );
}

/// What the rows of [line], [read] so in a dance of [taxonomy]'s form, were read
/// from. It gives no reason ([LineReading.hasReason]) for a line that the app
/// could not read, or that the caller's shorthands or own figures say the
/// meaning of.
///
/// [line] is as it was typed, in the words of [dialect], and [lessons] are those
/// of the form. [withoutShorthands] is what [line] reads as without the caller's
/// shorthands, or null for a caller who has none.
LineReading lineReadingOf(
  String line,
  ResolvedLine read, {
  required Taxonomy taxonomy,
  required Dialect dialect,
  required List<WordingLesson> lessons,
  required List<Figure> Function()? withoutShorthands,
}) {
  final learned = read.learned;
  final usesShorthand =
      withoutShorthands != null &&
      !listEquals(withoutShorthands(), read.figures);
  return LineReading(
    typed: line.trim(),
    line: canonicalizeText(line.trim(), dialect),
    figures: read.figures,
    taught: learned?.taught ?? const {},
    taughtSides: learned?.taughtSides ?? const {},
    hasReason:
        !usesShorthand && read.figures.every((f) => isForLesson(f, taxonomy)),
    isPartly: usesShorthand,
    kind: learned?.kind,
    lessonIds: learned?.lessonIds ?? const [],
    lessonLines: [
      for (final lesson in lessons)
        if (learned?.lessonIds.contains(lesson.id) ?? false) lesson.text,
    ],
  );
}

/// What a row in a figure list was read from.
///
/// [note] is the note that the reading gave it, as the row shows it. The caller
/// may write more in the row's note, which is about their dance and not about
/// what the line means. [figure] is what the row was then ([withoutOwnWords]), to
/// tell whether the caller has changed it since.
typedef RowReading = ({LineReading reading, String note, Figure? figure});

/// [figure] without what is about its dance and not about what it is: its
/// progression, its step's marks, and wording and walkthrough steps written for
/// it. Without its [notes] too, unless they are to stay.
Figure withoutOwnWords(Figure figure, {bool notes = false}) {
  final bare = figureOfLesson(
    figure,
  ).copyWith(wordingOverride: null, walkthroughOverride: null);
  // An empty note, since `copyWith` can't take one away.
  return (notes ? bare : bare.copyWith(note: '')).copyWith(
    params: {
      ...bare.params,
      if (bare.isContainer)
        'figures': List<Figure>.unmodifiable([
          for (final part in bare.subFigures)
            withoutOwnWords(part, notes: notes),
        ]),
    },
  );
}

/// [note], of a row with [from], as the reading's own part and the rest. The
/// reading's is the one that [note] starts with.
({String read, String own}) splitRowNote(String note, RowReading from) {
  final whole = note.trim();
  final read = from.note.trim();
  if (whole == read) return (read: read, own: '');
  if (read.isEmpty || !whole.startsWith(read)) return (read: '', own: whole);
  final rest = whole.substring(read.length);
  return _wordGoesOn.hasMatch(rest)
      ? (read: '', own: whole)
      : (read: read, own: rest.replaceFirst(_joint, ''));
}

final RegExp _wordGoesOn = RegExp(r"^[\p{L}\p{N}'’]", unicode: true);

/// What stands between a line's note and what the caller added.
final RegExp _joint = RegExp(r'^[\s;,.:]+');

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
