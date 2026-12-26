import 'figure.dart';
import 'figure_line.dart';

/// The `params` key that leaves a step out of its dance's length (ADR-014 §5),
/// always with the value `true`. Read it through [StepMarks.isUncounted].
const String uncountedParam = 'uncounted';

/// The `params` key holding the phrase label a step's author gave it, where the
/// one worked out from the count would differ (ADR-014 §6). Read it through
/// [StepMarks.phraseLabel], which normalizes it.
const String phraseLabelParam = 'phraseLabel';

/// The `params` keys any step may carry, whatever its move, a container among
/// them.
///
/// They say where a step stands in its dance, not how it is danced, so no
/// taxonomy declares them, as none declares a container's title
/// ([containerTitleKey]): `Taxonomy.validateFigure` checks them on every move,
/// and code that rewrites a step as another keeps them
/// ([StepMarks.withMarksOf]). They live in `params` because an older build
/// keeps `params` whole.
const Set<String> stepMarkParams = {uncountedParam, phraseLabelParam};

/// Upper bound on a [phraseLabelParam]'s length, in UTF-16 code units (ADR-014
/// §6, rule 6).
const int kMaxPhraseLabelLength = 50;

/// The stored form of an author's phrase label, or null for none: one line,
/// with single spaces, cut to [kMaxPhraseLabelLength], as
/// [normalizeContainerTitle] treats a title.
String? normalizePhraseLabel(Object? raw) =>
    normalizeOneLineName(raw, kMaxPhraseLabelLength);

/// The two marks a step of a dance's own list may carry (ADR-014 §5 and §6).
///
/// Only a dance's own top-level list has them. On a container's child, or in a
/// shorthand, a compound or a figure of your own, they mean nothing
/// ([FigureLines.asStep] reads a child without them).
extension StepMarks on Figure {
  /// Whether this step adds nothing to its dance's length: another ending, a
  /// passage danced only some times through, or a tag. False for a heading, a
  /// comment and a diagram, which never do.
  bool get isUncounted => params[uncountedParam] == true && isStep;

  /// Whether this is a step that adds its beats to its dance's length.
  bool get isCounted => isStep && !isUncounted;

  /// The phrase label its author gave this step, or null for none, which a
  /// heading, a comment and a diagram always have.
  String? get phraseLabel =>
      isStep ? normalizePhraseLabel(params[phraseLabelParam]) : null;

  /// Whether this carries either key, readable or not, wherever it is.
  bool get hasStepMarks => stepMarkParams.any(params.containsKey);

  /// This figure with exactly these marks.
  Figure withStepMarks({required bool uncounted, String? phraseLabel}) {
    final label = normalizePhraseLabel(phraseLabel);
    if (!uncounted && label == null && !hasStepMarks) return this;
    return copyWith(
      params: {
        for (final MapEntry(:key, :value) in params.entries)
          if (!stepMarkParams.contains(key)) key: value,
        if (uncounted) uncountedParam: true,
        phraseLabelParam: ?label,
      },
    );
  }

  /// This figure with none of them.
  Figure get withoutStepMarks => withStepMarks(uncounted: false);

  /// This figure, which stands in place of [other], with that step's marks.
  Figure withMarksOf(Figure other) => withStepMarks(
    uncounted: other.isUncounted,
    phraseLabel: other.phraseLabel,
  );
}

/// [figures], which one entry of a dance's list stands for, with the marks that
/// entry has: each is left out of the count if it is [uncounted], and the first
/// has the [phraseLabel].
List<Figure> withStepMarksOn(
  List<Figure> figures, {
  required bool uncounted,
  required String? phraseLabel,
}) => [
  for (final (i, figure) in figures.indexed)
    figure.withStepMarks(
      uncounted: uncounted,
      phraseLabel: i == 0 ? phraseLabel : null,
    ),
];

/// [figures], which stand in place of the one step [replaced], with its marks
/// ([withStepMarksOn]).
List<Figure> withMarksOfReplaced(List<Figure> figures, Figure replaced) =>
    withStepMarksOn(
      figures,
      uncounted: replaced.isUncounted,
      phraseLabel: replaced.phraseLabel,
    );
