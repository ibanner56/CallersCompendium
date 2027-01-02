/// The sides of a meanwhile that are still text, or that the caller corrected, and
/// what a caller's lesson for one puts in its place (ADR-015 §3.3 and §5).
library;

import '../model/figure.dart';
import '../taxonomy/param_change_rules.dart' show canonicalBeatsFor;
import '../taxonomy/taxonomy.dart';
import 'borrowed_figure_reading.dart' show leavesLineUnread;
import 'callersbox_figure_dialect.dart'
    show hasTopLevelSeparator, isTcbFacingStatement, splitTopLevel;
import 'figure_parser.dart' show splitTopLevelOnWord;
import 'figure_text_scrub.dart';
import 'reparse_custom_figures.dart' show unreadLineOf;
import 'while_container.dart' show whileConnective, whileModifierContainer;

/// A side of a meanwhile that an import or free-text entry couldn't read: which
/// one it is, and its line, without a count, which is the group's.
typedef UnreadSide = ({int side, String line});

/// The sides of [figure] to ask the caller about, where it is a meanwhile, else
/// none. It is of a dance's own list: one inside another group isn't asked about.
/// Nor is a side that only says which way its dancers face, which is no figure to
/// choose.
List<UnreadSide> unreadSidesOf(Figure figure) => [
  if (figure.isMeanwhile)
    for (final (i, side) in figure.subFigures.indexed)
      if (unreadLineOf(_uncounted(side)) case final line?
          when !isTcbFacingStatement(scrubFigureText(line)))
        (side: i, line: line),
];

Figure _uncounted(Figure figure) =>
    figure.copyWith(params: {...figure.params}..remove('beats'));

/// The lines to ask the caller about for [figure], an entry of a dance's own list:
/// its own ([unreadLineOf]), or those of its sides ([unreadSidesOf]).
List<String> unreadLinesOf(Figure figure) => figure.isMeanwhile
    ? [for (final (side: _, :line) in unreadSidesOf(figure)) line]
    : [?unreadLineOf(figure)];

/// What a caller said that a line means, [figures], as one side of a meanwhile that
/// lasts [groupBeats] ([beatsOfSide]), 0 for none stated: several are a sequence there. Null where
/// that would nest groups deeper than the model has them.
///
/// The group's count is that of each of its sides. So a group among those has it,
/// and another figure states none beside it, as where the app reads a side by
/// itself. The steps of a sequence take their shares of it, and where that gives no
/// whole beats, this is null too.
Figure? figureOfSide(
  List<Figure> figures, {
  required int groupBeats,
  required Taxonomy taxonomy,
}) {
  if (figures.isEmpty || leavesLineUnread(figures)) return null;
  if (figures.length > 1) {
    return figures.length > kMaxSequenceFigures ||
            figures.any((figure) => figure.isContainer)
        ? null
        : _lasting(
            groupBeats,
            Figure.sequence(
              figures: figures,
              beats: _lengthOf(figures, taxonomy),
            ),
            taxonomy,
          );
  }
  final figure = figures.single;
  if (!figure.isContainer) return groupBeats > 0 ? _uncounted(figure) : figure;
  return figure.isMeanwhile ||
          figure.subFigures.any((child) => child.isContainer)
      ? null
      : _lasting(groupBeats, figure, taxonomy);
}

int _beatsOf(Figure figure, Taxonomy taxonomy) => figure.beats > 0
    ? figure.beats
    : canonicalBeatsFor(taxonomy, figure.move, figure.params) ?? 0;

int _lengthOf(List<Figure> steps, Taxonomy taxonomy) =>
    steps.fold(0, (sum, step) => sum + _beatsOf(step, taxonomy));

/// [group] with a count of [beats], unless that is 0, or null where the steps of a
/// sequence can't have their shares of it.
Figure? _lasting(int beats, Figure group, Taxonomy taxonomy) {
  if (beats == 0) return group;
  var steps = group.subFigures;
  final total = _lengthOf(steps, taxonomy);
  if (group.isSequence && total != beats && total > 0) {
    final shares = [for (final step in steps) _beatsOf(step, taxonomy) * beats];
    if (shares.any((share) => share % total != 0)) return null;
    steps = [
      for (final (i, step) in steps.indexed)
        step.copyWith(params: {...step.params, 'beats': shares[i] ~/ total}),
    ];
  }
  return group.copyWith(
    params: {
      ...group.params,
      'beats': beats,
      'figures': List<Figure>.unmodifiable(steps),
    },
  );
}

/// How long the line of [group] says that its side [side] lasts: the count of the
/// side, or else the group's. 0 for none.
int beatsOfSide(Figure group, int side) {
  final beats = group.subFigures[side].beats;
  return beats > 0 ? beats : group.beats;
}

/// The text of each side of [line], without a count around it: one for figures danced
/// at the same time, which `||` or a `while` joins. Empty for any other line.
List<String> sidesOfLine(String line) => hasTopLevelSeparator(line, '||')
    ? splitTopLevel(line, '||')
    : splitTopLevelOnWord(line, whileConnective) ?? const [];

/// [group], a meanwhile or a figure and its modifier, with the figures [read] as the
/// sides they are keyed by ([figureOfSide]), which keep the count, the note, the
/// progression and the walkthrough step that stood there. Those [corrected] take the
/// place of what the app read there, and keep only the count.
///
/// Where [line], which the group was read from, joins two sides with a `while`, the
/// app's own rule then says whether the second only changes how the first is danced
/// ([whileModifierContainer]).
Figure withSides(
  Figure group,
  Map<int, Figure> read, {
  String? line,
  Set<int> corrected = const {},
}) {
  if (read.isEmpty) return group;
  final sides = [
    for (final (i, side) in group.subFigures.indexed)
      if (read[i] case final figure?)
        _inPlaceOf(side, figure, countOnly: corrected.contains(i))
      else
        side,
  ];
  final joinedByWhile =
      line != null &&
      !hasTopLevelSeparator(line, '||') &&
      sidesOfLine(line).isNotEmpty;
  return group.copyWith(
    move: !joinedByWhile
        ? null
        : whileModifierContainer(sides, beats: group.beats)?.move ??
              meanwhileMove,
    params: {...group.params, 'figures': List<Figure>.unmodifiable(sides)},
  );
}

Figure _inPlaceOf(Figure side, Figure figure, {required bool countOnly}) {
  // The count of a sequence is that of its steps ([figureOfSide]).
  final counted = side.beats > 0 && !figure.isSequence
      ? figure.copyWith(params: {...figure.params, 'beats': side.beats})
      : figure;
  return countOnly
      ? counted
      : counted.copyWith(
          note: _joined(side.note, figure.note),
          progression: side.progression || figure.progression,
          walkthroughOverride:
              side.walkthroughOverride ?? figure.walkthroughOverride,
        );
}

String? _joined(String? note, String? other) => switch ((note, other)) {
  (null || '', _) => other,
  (_, null || '') => note,
  _ when note == other => note,
  _ => '$note; $other',
};
