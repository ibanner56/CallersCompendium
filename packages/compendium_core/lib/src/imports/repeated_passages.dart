import 'package:meta/meta.dart';

import '../model/figure.dart';
import '../model/figure_line.dart';
import '../model/part_headings.dart';
import '../model/step_marks.dart';
import 'phrase_label_text.dart' show phraseLabelAlone;

/// A run of a dance's steps that uses a phrase of the tune the dance has used
/// already. It may be another ending ("last time"), which adds nothing to the
/// count, or more of the dance, which does: about as often one as the other, so
/// an import asks (ADR-014 §7).
@immutable
class RepeatedPassage {
  const RepeatedPassage({
    required this.start,
    required this.end,
    required this.label,
    required this.opening,
    required this.steps,
    required this.beats,
  });

  /// The passage's place in the dance's figures: from [start] to before [end].
  final int start;
  final int end;

  /// The phrase label that comes round again.
  final String label;

  /// The words of the heading or the comment that opens the passage.
  final String opening;

  /// How many steps it has, and their count.
  final int steps;
  final int beats;
}

/// The passages of [figures] that may not add to the count, going by the labels
/// that the source gives its steps ([StepMarks.phraseLabel]).
///
/// One is opened by a heading or a comment, and its first label is one the dance
/// had finished with, or, under a heading, the one it was in. Of a label for
/// several phrases (`A1 & A2`) the first is looked at, and all count as used. It
/// goes as far as the dance editor's own action would (ADR-014 §5): under a
/// heading to the next one, past any comment, and under a comment to the next
/// heading or comment. A numbered part ([startsNumberedPart]) starts the tune
/// again, so labels from before it don't count as used; a heading that says which
/// time through it is for (`1st, 3rd times`) numbers no part. A passage with no
/// count of its own, or left out already, is not listed: there is nothing to ask.
List<RepeatedPassage> passagesUsedAgain(List<Figure> figures) {
  final passages = <RepeatedPassage>[];
  final finished = <String>{};
  // The phrases of the last label.
  var current = const <String>{};
  int? opening;
  bool isHeading(int at) => figures[at].lineKind == FigureLineKind.heading;
  for (final (i, figure) in figures.indexed) {
    if (!figure.isStep) {
      if (figure.lineKind == FigureLineKind.diagram ||
          figure.lineText.trim().isEmpty ||
          // The passages listed go past it.
          passages.isNotEmpty && i < passages.last.end) {
        continue;
      }
      // What a heading opens goes on after a comment under it.
      if (!isHeading(i) && opening != null && isHeading(opening)) continue;
      opening = i;
      if (isHeading(i) &&
          startsNumberedPart(figure.lineText) &&
          !_whichTime.hasMatch(figure.lineText)) {
        finished.clear();
        current = const {};
        opening = null;
      }
      continue;
    }
    final label = figure.phraseLabel;
    if (label == null) continue;
    final phrases = _phrasesOf(label);
    if (opening case final at?) {
      final again = current.contains(phrases.first)
          ? isHeading(at)
          : finished.contains(phrases.first);
      if (again) {
        final passage = _passageAfter(figures, at, label);
        if (passage.beats > 0) passages.add(passage);
      }
    }
    opening = null;
    finished.addAll(current);
    current = phrases;
  }
  return passages;
}

/// The phrases that [label] names, in capitals: `A1` and `A2` for `A1 & A2` and
/// `A1+2`, the first and the last of `A1-B2`, and the label itself where it is
/// only words.
Set<String> _phrasesOf(String label) {
  final capitals = label.toUpperCase();
  if (phraseLabelAlone(capitals) == null) return {capitals};
  var letter = '';
  return {
    for (final phrase in _phrase.allMatches(capitals))
      '${letter = phrase[1]!.isEmpty ? letter : phrase[1]!}${phrase[2]}',
  };
}

final RegExp _phrase = RegExp('([A-H]?)([0-9]*)(?:[^A-H0-9]+|\$)');

/// `last time`, `2nd turn`, `1st, 3rd`: which time through the tune. A turn may
/// be a figure's too (`Part 2: turn single`).
final RegExp _whichTime = RegExp(
  r'\b(?:times?|versions?|alternat\w*)\b'
  r'|\b(?:\d+(?:st|nd|rd|th)|first|second|third|fourth|last|other|every|each)'
  r'\s+turns?\b'
  r'|^\W*\d+(?:st|nd|rd|th)\s*(?:,|&|/|\band\b)\s*\d+(?:st|nd|rd|th)\b',
  caseSensitive: false,
);

RepeatedPassage _passageAfter(List<Figure> figures, int opening, String label) {
  final start = opening + 1;
  var end = start;
  final heading = figures[opening].lineKind == FigureLineKind.heading;
  while (end < figures.length &&
      switch (figures[end].lineKind) {
        FigureLineKind.heading => false,
        FigureLineKind.comment => heading,
        FigureLineKind.diagram || null => true,
      }) {
    end++;
  }
  final steps = [
    for (final figure in figures.getRange(start, end))
      if (figure.isStep) figure,
  ];
  return RepeatedPassage(
    start: start,
    end: end,
    label: label,
    opening: figures[opening].lineText.trim(),
    steps: steps.length,
    beats: steps.fold(0, (beats, step) => beats + step.countedBeats),
  );
}
