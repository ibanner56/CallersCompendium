import 'package:meta/meta.dart';

import 'figure.dart';
import 'figure_line.dart';
import 'phrase_structure.dart';
import 'step_marks.dart';

/// Where a step of a dance is in its tune, and the phrase label shown there
/// ([TuneWalk]).
@immutable
class TunePlace {
  const TunePlace._(this._structure, this.beat, this._held, this._opened);

  /// Null in a dance that follows no phrases.
  final PhraseStructure? _structure;

  /// How far through the tune the step starts, in beats: the count so far, or
  /// where an author's label has moved it (ADR-014 §6).
  final int beat;

  /// The author's label in force here, and the beat it holds until.
  final ({String label, int until})? _held;

  /// Where a label or a passage left out of the count last put the place, or 0
  /// for the start of the dance. Nothing has just ended there, so a figure with
  /// no beats is in the phrase that starts, not the one before it.
  final int _opened;

  /// Whether an author's label or a passage left out of the count put this place
  /// here, so that no figure has just ended.
  bool get opens => beat > 0 && beat == _opened;

  /// Whether a figure of [beats] beats at [beat] belongs to what just ended, as
  /// one with no beats does ([labelForFigure]).
  bool _endsPhrase(int beat, int beats) => beats == 0 && beat != _opened;

  /// The label of a figure of [beats] beats that starts at [beat], for one of
  /// the figures inside this step, or the step itself: the author's while it
  /// holds, else the tune's ([labelForFigure]). `''` in a dance that follows no
  /// phrases.
  String labelAt(int beat, int beats) {
    final structure = _structure;
    if (structure == null) return '';
    return authorsLabelAt(beat, beats) ??
        (_endsPhrase(beat, beats)
            ? labelForFigure(beat, beats, structure)
            : structure.labelAtBeat(beat));
  }

  /// The [labelAt] there where it is an author's, or null where it is the
  /// tune's.
  String? authorsLabelAt(int beat, int beats) => switch (_held) {
    (:final label, :final until)
        when beat < until || beat == until && _endsPhrase(beat, beats) =>
      label,
    _ => null,
  };

  /// This place after a step of [beats] beats.
  TunePlace _after(int beats) =>
      TunePlace._(_structure, beat + beats, _held, _opened);

  /// This place with an author's [label] on the step that starts here (ADR-014
  /// §6, rules 1 to 3).
  TunePlace _labelled(String label) {
    final structure = _structure;
    if (structure == null) return this;
    if (structure.phrasesNamed(label) case (:final start, :final end)) {
      final time = beat - beat % structure.totalBeats;
      return TunePlace._(structure, time + start, (
        label: label,
        until: time + end,
      ), time + start);
    }
    return TunePlace._(structure, beat, (
      label: label,
      until: structure.phraseStartAt(beat) + structure.phraseBeatsAt(beat),
    ), beat);
  }

  /// The start of the phrase that a step of [beats] beats here is in.
  TunePlace _phraseStart(int beats) {
    final structure = _structure;
    if (structure == null) return this;
    final inside =
        beat > 0 && structure.isPhraseBoundary(beat) && _endsPhrase(beat, beats)
        ? beat - 1
        : beat;
    final start = structure.phraseStartAt(inside);
    return TunePlace._(structure, start, _held, start);
  }
}

/// Goes through a dance's figures in order and says where each is in the tune
/// (ADR-014 §6). It is the one place that knows the label rules, so whatever
/// works out a step's place walks with it: `deriveSections`, the program
/// matrix, which counts a move's usual length where none is stored, and the
/// dance editor's rows.
///
/// 1. A label that names a phrase of the tune (`B2`) moves the place to the
///    start of that phrase, in the same time through. One for several (`A1+2`)
///    moves it to the first.
/// 2. Any other (`A3`, `Tag`) moves nothing: the labels after it go on as they
///    would have without it.
/// 3. A label holds until the count reaches the next phrase, or the end of the
///    last phrase it names, or another label is given.
/// 4. A passage left out of the count, a run of such steps that a heading, a
///    comment or a counted step ends, has a place of its own. It starts with
///    the phrase the last counted step is in, or the tune when there is none,
///    and moves nothing after it.
class TuneWalk {
  /// [structure] is null for a dance that follows no phrases, whose steps have
  /// a count and no label.
  TuneWalk(PhraseStructure? structure)
    : _counted = TunePlace._(structure, 0, null, 0) {
    _passageStart = _counted;
  }

  /// A walk that is where this one is, and goes on without it: to see where steps
  /// that aren't in the dance yet would be.
  TuneWalk copy() => TuneWalk(null)
    .._counted = _counted
    .._passageStart = _passageStart
    .._passage = _passage
    .._moved = _moved
    .._leftOut.addAll(_leftOut);

  TunePlace _counted;

  /// Where a passage after the last counted step starts.
  late TunePlace _passageStart;

  /// Where the next step of the passage under way starts, or null outside one.
  TunePlace? _passage;

  /// Whether an author's label has put a counted step somewhere other than where
  /// the one before it ended. The dance's count is then not how far through the
  /// tune it is ([TuneCount.moved]).
  bool get moved => _moved;
  bool _moved = false;

  /// What has been left out of the count, in order: where each stretch of such
  /// steps starts, which its bars are counted from, and its beats. Steps that
  /// follow one another are one stretch, so that one of 4 beats and one of 2
  /// come to two bars of three. A step with no beats leaves nothing out.
  List<({int start, int beats})> get leftOut => List.unmodifiable(_leftOut);
  final _leftOut = <({int start, int beats})>[];

  /// The place of [figure], the next of a dance's own list, and goes on past it.
  TunePlace figure(Figure figure) => figure.isStep
      ? step(
          figure.beats,
          phraseLabel: figure.phraseLabel,
          uncounted: figure.isUncounted,
        )
      : line(endsPassage: figure.lineKind != FigureLineKind.diagram);

  /// The place of the next step, of [beats] beats, with the author's
  /// [phraseLabel] if it has one, and goes on past it.
  TunePlace step(int beats, {String? phraseLabel, bool uncounted = false}) {
    final place = nextStart(phraseLabel: phraseLabel, uncounted: uncounted);
    if (uncounted) {
      _passage = place._after(beats);
      if (beats > 0) _leaveOut(place.beat, beats);
    } else {
      _passage = null;
      _moved = _moved || place.beat != _counted.beat;
      _passageStart = place._phraseStart(beats);
      _counted = place._after(beats);
    }
    return place;
  }

  void _leaveOut(int start, int beats) {
    if (_leftOut.lastOrNull case final last?
        when last.start + last.beats == start) {
      _leftOut.last = (start: last.start, beats: last.beats + beats);
    } else {
      _leftOut.add((start: start, beats: beats));
    }
  }

  /// The place of the next step, as [step] gives it, without going past it.
  TunePlace nextStart({String? phraseLabel, bool uncounted = false}) {
    final place = uncounted ? _passage ?? _passageStart : _counted;
    return phraseLabel == null ? place : place._labelled(phraseLabel);
  }

  /// Whether the next step, of [beats] beats, shows [label] only if it is given
  /// it. An import stores a label only then (ADR-014 §6, rule 4).
  bool needsLabel(String label, int beats, {required bool uncounted}) {
    final place = nextStart(uncounted: uncounted);
    return place._structure != null &&
        place.labelAt(place.beat, beats) != label;
  }

  /// The place of a line that isn't a step, which takes no time. A heading or a
  /// comment ends a passage left out of the count ([endsPassage]); a diagram,
  /// which shows how one of its steps goes, does not.
  TunePlace line({required bool endsPassage}) {
    if (endsPassage) _passage = null;
    return _passage ?? _counted;
  }
}

/// [figures], a dance's own list as an import read it, each with the phrase
/// label its source gives, keeping only the labels that would not be shown
/// without them (ADR-014 §6, rule 4). [structure] is null for a dance that
/// follows no phrases, whose steps show none.
///
/// With [carriedOn], a step with no label is under the one above it, as a source
/// that writes a label once for several steps means it. A heading ends that: the
/// steps of a part the source gives no label have none.
List<Figure> withNeededPhraseLabels(
  List<Figure> figures,
  PhraseStructure? structure, {
  bool carriedOn = false,
}) {
  final walk = TuneWalk(structure);
  String? above;
  return [
    for (final figure in figures)
      () {
        if (!figure.isStep) {
          walk.line(endsPassage: figure.lineKind != FigureLineKind.diagram);
          if (figure.lineKind == FigureLineKind.heading) above = null;
          return figure;
        }
        final uncounted = figure.isUncounted;
        final label = figure.phraseLabel ?? above;
        if (carriedOn) above = label;
        final needed =
            label != null &&
                walk.needsLabel(label, figure.beats, uncounted: uncounted)
            ? label
            : null;
        walk.step(figure.beats, phraseLabel: needed, uncounted: uncounted);
        return figure.withStepMarks(uncounted: uncounted, phraseLabel: needed);
      }(),
  ];
}
