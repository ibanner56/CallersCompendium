import 'package:meta/meta.dart';

import '../validation/validation.dart';
import 'figure.dart';
import 'figure_line.dart';
import 'step_marks.dart';
import 'tune_place.dart';

/// Musical phrase structure of a dance.
///
/// Persisted as a compact string on the dance (`""` = the standard
/// 4×16-beat A1 A2 B1 B2; otherwise one or more ordered
/// `phrases*bars*beatsPerBar` components separated by ` + `, e.g. `6*8*2` or
/// `3*8*2 + 1*4*2`), bounded by [PhraseStructure.maxComponentNumber] and its
/// sibling limits. Section labels (A1, B2, …) are **derived** from cumulative
/// figure beats against this structure, so reordering figures or editing beats
/// stays consistent. One is stored only where a dance's author gave a step
/// another ([StepMarks.phraseLabel]).
///
/// **Named phrases** (English dances; Hudson, 20 November 2026): each
/// component may instead start with the caller's own phrase name, `A:`, `B:`
/// or `C:`, as in `A:2*4*2 + B:1*8*2` (an A of 4 bars played twice, then a B
/// of 8 bars once). Then every component is named, each name is used once,
/// and each phrase plays once or twice, its repeat straight after it. A
/// phrase played once is labeled by its name alone (`B`); one played twice
/// is labeled `A1` and `A2`. A structure with no names keeps the paired
/// labels above.
@immutable
class PhraseStructure {
  const PhraseStructure._(this.components, this.raw);

  /// The standard contra structure: 4 phrases of 16 beats (A1 A2 B1 B2).
  static const PhraseStructure standard = PhraseStructure._([
    PhraseComponent._(4, 8, 2),
  ], '');

  /// What a free-form dance (ADR-007 §8.1) is measured against where a phrase
  /// is needed, such as the most beats a sequence may hold: one phrase as
  /// long as a component may be, which nothing a dance holds runs past. It
  /// is never stored; the dance keeps its own structure, unused.
  static const PhraseStructure unphrased = PhraseStructure._([
    PhraseComponent._(1, maxComponentNumber, 4),
  ], '1*$maxComponentNumber*4');

  /// Largest accepted value for any one of `phrases`, `bars` or `beatsPerBar`.
  static const int maxComponentNumber = 1000;

  /// Most `+`-separated components a structure may have.
  static const int maxComponents = 64;

  /// Most phrases accepted across all components.
  static const int maxPhraseCount = 1000;

  /// Most beats accepted across all components. Together with
  /// [maxComponentNumber] this keeps every product inside 53 bits (web ints).
  static const int maxTotalBeats = 1000000;

  /// The names a caller may give a phrase, in the order they are offered.
  static const List<String> phraseNames = ['A', 'B', 'C'];

  /// Most times a named phrase plays: once, or twice with its repeat.
  static const int maxNamedPlays = 2;

  /// Parses a phrase-structure string, falling back to [standard] when [raw]
  /// is not a valid, in-bounds structure.
  ///
  /// For reading values that are already stored: a value written before the
  /// bounds existed must not stop its dance from loading.
  static PhraseStructure parseOrStandard(String raw) {
    try {
      return PhraseStructure.parse(raw);
    } on FormatException {
      // diagnostics: silent — the documented fallback for a stored value that
      // is unreadable or was written before the bounds existed.
      return standard;
    }
  }

  /// Parses a phrase-structure string.
  ///
  /// Accepts `""` (standard), a `phrases*bars*beatsPerBar` component, or
  /// ordered components separated by `+`. A component may be named by an
  /// `A:`, `B:` or `C:` prefix (`A:2*4*2 + B:1*8*2`): then every component is
  /// named, each name is used once, and each named phrase plays at most
  /// [maxNamedPlays] times. Component numbers must be positive integers no
  /// larger than [maxComponentNumber]; there may be at most [maxComponents]
  /// components, [maxPhraseCount] phrases and [maxTotalBeats] beats in all.
  /// Whitespace is allowed around a component and around a name's colon,
  /// but not inside `phrases*bars*beatsPerBar`; [raw] keeps the trimmed
  /// text as given, spaces included. Throws [FormatException] otherwise.
  factory PhraseStructure.parse(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return standard;

    final componentStrings = trimmed.split('+');
    if (componentStrings.any((component) => component.trim().isEmpty)) {
      throw FormatException(
        'expected one or more "phrases*bars*beatsPerBar" components, '
        'got "$raw"',
        raw,
      );
    }

    if (componentStrings.length > maxComponents) {
      throw FormatException(
        'phrase structure has more than $maxComponents components: "$raw"',
        raw,
      );
    }

    final components = List<PhraseComponent>.unmodifiable([
      for (final component in componentStrings)
        _parseComponent(component.trim(), raw),
    ]);
    _checkNames(components, raw);
    // Each number is already <= maxComponentNumber, so these sums and products
    // cannot overflow before they are checked.
    final phrases = components.fold(0, (sum, c) => sum + c.phraseCount);
    final beats = components.fold(0, (sum, c) => sum + c.totalBeats);
    if (phrases > maxPhraseCount || beats > maxTotalBeats) {
      throw FormatException(
        'phrase structure is larger than $maxPhraseCount phrases or '
        '$maxTotalBeats beats: "$raw"',
        raw,
      );
    }
    return PhraseStructure._(components, trimmed);
  }

  /// Named phrases: all or none named, each name once, each played once or
  /// twice.
  static void _checkNames(List<PhraseComponent> components, String raw) {
    final named = components.where((c) => c.name != null).length;
    if (named == 0) return;
    if (named != components.length) {
      throw FormatException(
        'either every phrase is named or none is: "$raw"',
        raw,
      );
    }
    final names = {for (final c in components) c.name};
    if (names.length != components.length) {
      throw FormatException('each phrase name is used once: "$raw"', raw);
    }
    if (components.any((c) => c.phraseCount > maxNamedPlays)) {
      throw FormatException(
        'a named phrase plays at most $maxNamedPlays times: "$raw"',
        raw,
      );
    }
  }

  static final RegExp _component = RegExp(
    r'^(?:([ABC])\s*:\s*)?(\d+)\*(\d+)\*(\d+)$',
  );

  static PhraseComponent _parseComponent(String component, String raw) {
    final match = _component.firstMatch(component);
    if (match == null) {
      throw FormatException(
        'expected "phrases*bars*beatsPerBar" component, got "$raw"',
        raw,
      );
    }

    final numbers = [
      int.tryParse(match.group(2)!),
      int.tryParse(match.group(3)!),
      int.tryParse(match.group(4)!),
    ];
    if (numbers.any((number) => number == null || number <= 0)) {
      throw FormatException(
        'phrase structure parts must be positive integers: "$raw"',
        raw,
      );
    }
    if (numbers.any((number) => number! > maxComponentNumber)) {
      throw FormatException(
        'phrase structure parts must be at most $maxComponentNumber: "$raw"',
        raw,
      );
    }
    return PhraseComponent._(
      numbers[0]!,
      numbers[1]!,
      numbers[2]!,
      match.group(1),
    );
  }

  /// A structure of named phrases, written as it is stored: each part's
  /// [NamedPhrase.name], how many times it plays, its bars and beats per bar,
  /// in order. Throws [FormatException] as [PhraseStructure.parse] does when
  /// [phrases] break its rules or bounds; an empty list is the standard
  /// structure.
  factory PhraseStructure.named(List<NamedPhrase> phrases) =>
      PhraseStructure.parse(
        phrases
            .map((p) => '${p.name}:${p.plays}*${p.bars}*${p.beatsPerBar}')
            .join(' + '),
      );

  /// Whether the caller named the phrases ([phraseNames]).
  bool get isNamed => components.first.name != null;

  /// The named phrases, in order, or null when [isNamed] is false.
  List<NamedPhrase>? get namedPhrases => isNamed
      ? [
          for (final c in components)
            NamedPhrase(
              name: c.name!,
              plays: c.phraseCount,
              bars: c.bars,
              beatsPerBar: c.beatsPerBar,
            ),
        ]
      : null;

  /// Ordered phrase components, retained exactly enough to preserve uneven
  /// source phrasing and derive its beat boundaries.
  final List<PhraseComponent> components;

  /// The total number of phrases across all [components].
  int get phraseCount =>
      components.fold(0, (count, component) => count + component.phraseCount);

  /// Beats in every phrase when [components] are uniform; otherwise `null`.
  ///
  /// Callers that need section derivation must use [labelAtBeat] or
  /// [isPhraseBoundary], which account for each component's own length.
  int? get beatsPerPhrase {
    final first = components.first.beatsPerPhrase;
    return components.every((component) => component.beatsPerPhrase == first)
        ? first
        : null;
  }

  /// Whether the components differ in beats per bar, so that one count of
  /// bars would mean different lengths in different parts of the tune.
  bool get hasMixedMeter {
    final first = components.first.beatsPerBar;
    return components.any((component) => component.beatsPerBar != first);
  }

  /// The persisted representation (`""` for standard).
  final String raw;

  int get totalBeats =>
      components.fold(0, (total, component) => total + component.totalBeats);

  /// Phrase labels: paired letters (A1 A2 B1 B2 C1 C2 …), the convention for
  /// contra/ECD music. An odd phrase count leaves the last pair incomplete,
  /// e.g. 3 phrases label as `A1 A2 B1` (the trailing phrase gets the next
  /// letter's `1`, not a full pair). Named phrases ([isNamed]) are labeled
  /// by their names instead: `A` for a phrase played once, `A1` and `A2` for
  /// one played twice.
  List<String> get labels =>
      List.generate(phraseCount, _labelForPhrase, growable: false);

  String _labelForPhrase(int i) {
    if (isNamed) {
      var index = i;
      for (final component in components) {
        if (index < component.phraseCount) {
          return component.phraseCount == 1
              ? component.name!
              : '${component.name}${index + 1}';
        }
        index -= component.phraseCount;
      }
      throw StateError('no phrase $i');
    }
    final letter = String.fromCharCode('A'.codeUnitAt(0) + i ~/ 2);
    return '$letter${i % 2 + 1}';
  }

  /// Label of the phrase containing [beat] (0-based). Beats past the end of
  /// the structure wrap (dances are repeated to the tune).
  String labelAtBeat(int beat) {
    if (beat < 0) throw ArgumentError.value(beat, 'beat', 'must be >= 0');
    return _labelForPhrase(_phraseIndexAtBeat(beat));
  }

  /// Whether [beat] falls at the start of a phrase, wrapping at the end of the
  /// structure as [labelAtBeat] does.
  bool isPhraseBoundary(int beat) {
    if (beat < 0) throw ArgumentError.value(beat, 'beat', 'must be >= 0');
    var offset = beat % totalBeats;
    if (offset == 0) return true;

    for (final component in components) {
      if (offset < component.totalBeats) {
        return offset % component.beatsPerPhrase == 0;
      }
      offset -= component.totalBeats;
    }
    throw StateError('could not find phrase boundary for beat $beat');
  }

  /// The component that plays at [beat] (0-based), wrapping at the end of the
  /// structure as [labelAtBeat] does.
  PhraseComponent componentAtBeat(int beat) {
    if (beat < 0) throw ArgumentError.value(beat, 'beat', 'must be >= 0');
    var offset = beat % totalBeats;
    for (final component in components) {
      if (offset < component.totalBeats) return component;
      offset -= component.totalBeats;
    }
    throw StateError('could not find component for beat $beat');
  }

  /// Beats in the phrase that plays at [beat], wrapping past the end as
  /// [componentAtBeat] does: the most a `sequence` that starts at [beat] may
  /// hold ([sequenceExceedsPhrase]).
  int phraseBeatsAt(int beat) => componentAtBeat(beat).beatsPerPhrase;

  /// The beat at which the phrase that plays at [beat] starts: [beat] less
  /// how far into that phrase it falls. Wraps past the end as
  /// [componentAtBeat] does, so the result is never after [beat].
  int phraseStartAt(int beat) {
    if (beat < 0) throw ArgumentError.value(beat, 'beat', 'must be >= 0');
    var offset = beat % totalBeats;
    for (final component in components) {
      if (offset < component.totalBeats) {
        return beat - offset % component.beatsPerPhrase;
      }
      offset -= component.totalBeats;
    }
    throw StateError('could not find phrase for beat $beat');
  }

  /// The phrases an author's [label] names, as the beats from the start of the
  /// tune to where the first starts and the last ends, or null when it names
  /// none: one of [labels] (`B2`), or several, joined by `+`, `&`, `,`, `/`, a
  /// dash or "and", where a number alone goes on with the letter before it
  /// (`A1+2`, `A1, A2`). Case and spaces don't matter.
  ({int start, int end})? phrasesNamed(String label) {
    final own = labels;
    int? first;
    int? last;
    var letter = '';
    for (final part in label.toUpperCase().split(_labelJoin)) {
      final match = _labelPart.firstMatch(part.trim());
      if (match == null) return null;
      if (match.group(1)!.isNotEmpty) letter = match.group(1)!;
      final index = own.indexOf('$letter${match.group(2)}');
      if (index < 0 || index < (last ?? 0)) return null;
      first ??= index;
      last = index;
    }
    if (first == null || last == null) return null;
    var end = 0;
    var start = 0;
    for (var i = 0; i <= last; i++) {
      if (i == first) start = end;
      end += phraseBeatsAt(end);
    }
    return (start: start, end: end);
  }

  static final RegExp _labelJoin = RegExp(r'[+&,/–-]|\bAND\b');
  static final RegExp _labelPart = RegExp(r'^([A-Z]?)\s*([0-9]?)$');

  /// Beats in [halfBars] half bars of the component that plays at [atBeat],
  /// or `null` when that is not a whole number of beats.
  ///
  /// This is the half-bar rule (ADR-006 Q16): timing entered in bars may use
  /// half a bar only where half a bar is a whole number of beats, so an odd
  /// count of half bars is refused in triple time. Beats are stored as whole
  /// numbers, so finer timing goes in a note instead. Whole bars are always
  /// accepted. Only the meter at [atBeat] is read: a span that starts in one
  /// part of the tune and runs into a part in another meter is judged by the
  /// part it starts in. ([BarTiming.beatsForHalfBars] counts each of a span's
  /// bars by the part it starts in; this reads only the first.)
  int? beatsForHalfBars(int halfBars, {int atBeat = 0}) {
    if (halfBars < 0) {
      throw ArgumentError.value(halfBars, 'halfBars', 'must be >= 0');
    }
    final beatsPerBar = componentAtBeat(atBeat).beatsPerBar;
    final doubled = halfBars * beatsPerBar;
    return doubled.isEven ? doubled ~/ 2 : null;
  }

  int _phraseIndexAtBeat(int beat) {
    var offset = beat % totalBeats;
    var phraseIndex = 0;
    for (final component in components) {
      if (offset < component.totalBeats) {
        return phraseIndex + offset ~/ component.beatsPerPhrase;
      }
      offset -= component.totalBeats;
      phraseIndex += component.phraseCount;
    }
    throw StateError('could not find phrase for beat $beat');
  }

  @override
  bool operator ==(Object other) =>
      other is PhraseStructure &&
      other.components.length == components.length &&
      _sameComponents(other.components, components);

  @override
  int get hashCode => Object.hashAll(components);

  @override
  String toString() => 'PhraseStructure($raw)';
}

bool _sameComponents(List<PhraseComponent> left, List<PhraseComponent> right) {
  for (var index = 0; index < left.length; index++) {
    if (left[index] != right[index]) return false;
  }
  return true;
}

/// One uniform run within a [PhraseStructure].
@immutable
class PhraseComponent {
  const PhraseComponent._(
    this.phraseCount,
    this.bars,
    this.beatsPerBar, [
    this.name,
  ]);

  /// The caller's name for this phrase (`A`, `B` or `C`), or null when the
  /// structure's phrases are not named ([PhraseStructure.isNamed]).
  final String? name;

  /// Number of adjacent phrases in this component.
  final int phraseCount;

  /// Bars in each phrase.
  final int bars;

  /// Beats in each bar.
  final int beatsPerBar;

  /// Beats in each phrase in this component.
  int get beatsPerPhrase => bars * beatsPerBar;

  /// Beats across this complete component.
  int get totalBeats => phraseCount * beatsPerPhrase;

  /// Whether half a bar of this component is a whole number of beats, so
  /// timing may be given in half bars (ADR-006 Q16). False in triple time.
  bool get allowsHalfBars => beatsPerBar.isEven;

  @override
  bool operator ==(Object other) =>
      other is PhraseComponent &&
      other.phraseCount == phraseCount &&
      other.bars == bars &&
      other.beatsPerBar == beatsPerBar &&
      other.name == name;

  @override
  int get hashCode => Object.hash(phraseCount, bars, beatsPerBar, name);
}

/// One named phrase of an English dance's tune ([PhraseStructure.named]).
@immutable
class NamedPhrase {
  const NamedPhrase({
    required this.name,
    required this.plays,
    required this.bars,
    required this.beatsPerBar,
  });

  /// `A`, `B` or `C` ([PhraseStructure.phraseNames]).
  final String name;

  /// How many times it plays: 1, or 2 with its repeat straight after.
  final int plays;

  /// Bars in the phrase.
  final int bars;

  /// Beats in each bar.
  final int beatsPerBar;

  @override
  bool operator ==(Object other) =>
      other is NamedPhrase &&
      other.name == name &&
      other.plays == plays &&
      other.bars == bars &&
      other.beatsPerBar == beatsPerBar;

  @override
  int get hashCode => Object.hash(name, plays, bars, beatsPerBar);

  @override
  String toString() => 'NamedPhrase($name: $plays×$bars bars of $beatsPerBar)';
}

/// Returns the phrase label for a figure starting at [beat] with [figureBeats]
/// beats, using [structure] to map beats to labels.
///
/// For non-zero-length figures the start beat determines the label — the
/// calling convention is "the phrase it starts in". For **zero-length** figures
/// the tie is resolved backward: the figure belongs to the phrase that just
/// ended, not the one that follows. Exception: beat 0 has no preceding phrase,
/// so a zero-beat figure there stays in the first phrase.
String labelForFigure(int beat, int figureBeats, PhraseStructure structure) {
  if (figureBeats == 0 && beat > 0 && structure.isPhraseBoundary(beat)) {
    return structure.labelAtBeat(beat - 1);
  }
  return structure.labelAtBeat(beat);
}

/// A figure's derived position within the phrase structure.
@immutable
class SectionedFigure {
  const SectionedFigure({
    required this.index,
    required this.figure,
    required this.place,
    required this.label,
  });

  /// Index of [figure] within the dance's figure list.
  final int index;
  final Figure figure;

  /// Where this figure is in the tune. [TunePlace.labelAt] gives the phrase
  /// label of a figure inside it.
  final TunePlace place;

  /// The beat of the tune at which this figure starts (0-based): the beats
  /// counted before it, unless an author's phrase label has moved it, or it is
  /// left out of the count ([TuneWalk]).
  int get startBeat => place.beat;

  /// Label of the phrase in which this figure *starts* (e.g. `A2`). Figures
  /// may span phrase boundaries; the start phrase is the calling convention.
  /// Zero-beat figures at a phrase boundary (beat > 0) are attributed to the
  /// preceding phrase — they sit between two phrases and musically belong with
  /// the one that just ended — unless a label or a passage left out of the count
  /// starts there ([TunePlace.opens]). An author's label stands in place of the
  /// tune's while it holds (ADR-014 §6).
  final String label;

  /// Whether [label] is one the dance's author gave, to this step or to one
  /// before it.
  bool get hasAuthorsLabel =>
      place.authorsLabelAt(startBeat, figure.stepBeats) != null;
}

/// Derives phrase sections for [figures] and flags beat-total mismatches.
///
/// Returns the sectioned figures; any mismatch between total figure beats and
/// the structure's total is appended to [issues] as a **warning**, never an
/// error — real dances bend phrasing, and choreography validation proper is a
/// later milestone. A dance with a heading has no such warning
/// ([TuneCount.warns]).
///
/// A structural container figure (#590) is a single flat list element, so it
/// contributes its **shared** beats (`params['beats']`, read via [Figure.beats])
/// exactly **once** — the loop never recurses into its children, so a child's
/// own beats can never leak into the cumulative total.
///
/// A heading, a comment or a diagram ([FigureLines.isStep]) takes no time,
/// whatever count an older build gave it, so it never moves a later step into
/// another phrase, never adds a warning, and isn't counted in the `position`
/// a warning gives a later step. Its [SectionedFigure.label] is the phrase it
/// sits in, as a zero-beat figure's is; what is printed is [phraseHeadings]'s.
///
/// A step left out of the count ([StepMarks.isUncounted]) adds nothing to the
/// total, and has a place of its own; an author's label ([StepMarks.phraseLabel])
/// is shown in place of the tune's. [TuneWalk] has the rules. The warnings
/// about one figure read its own place, whichever kind it is.
///
/// Each `sequence` container, top-level or nested, whose count is longer than
/// the phrase it starts in ([sequenceExceedsPhrase]) also adds a
/// `sequence_exceeds_phrase` warning. A nested one starts where
/// [childStartBeats] puts it. The editor will not add a step or form a
/// sequence past that phrase,
/// but it does not block editing a step's move or beats, or the phrase
/// structure, so this is what flags a sequence left too long.
///
/// With [checkPhraseFill], each top-level figure that runs past the end of a
/// phrase also adds a [figureCrossesPhraseCode] warning: the calls of that
/// phrase do not fill it exactly. Traditional squares are phrased call by
/// call, so ADR-007 §5.3 asks for this check on square dances; contra and
/// English dances leave it off, because a figure across a phrase line is
/// ordinary there (a balance and swing that starts mid-phrase).
///
/// With [freeForm] (free-form patter, ADR-007 §8.1) the figures follow no
/// phrasing: every label is `''`, [structure] is not read, and no phrase
/// warning is added, whatever [checkPhraseFill] says. The start beats are
/// still counted.
List<SectionedFigure> deriveSections(
  List<Figure> figures,
  PhraseStructure structure, {
  List<ValidationIssue>? issues,
  bool checkPhraseFill = false,
  bool freeForm = false,
}) {
  final walk = TuneWalk(freeForm ? null : structure);
  final result = <SectionedFigure>[];
  var beats = 0;
  var hasHeading = false;
  // Which step it is, from 0: a warning numbers a figure as anyone counting the
  // dance's figures would ([FigureSteps.stepNumber]).
  var step = 0;
  for (var i = 0; i < figures.length; i++) {
    final figure = figures[i];
    // One list element, one advance. For a container this is the shared count,
    // counted once (no double-count from its children).
    final place = walk.figure(figure);
    result.add(
      SectionedFigure(
        index: i,
        figure: figure,
        place: place,
        label: place.labelAt(place.beat, figure.stepBeats),
      ),
    );
    if (!figure.isStep) {
      if (figure.lineKind == FigureLineKind.heading) hasHeading = true;
      continue;
    }
    beats += figure.countedBeats;
    if (issues != null && !freeForm) {
      if (checkPhraseFill) {
        _flagPhraseCrossing(figure, step, place, structure, issues);
      }
      _flagLongSequences(figure, step, place.beat, structure, issues);
    }
    step++;
  }
  if (issues != null &&
      !freeForm &&
      figures.any((figure) => figure.isStep) &&
      TuneCount(
        beats,
        structure,
        hasHeading: hasHeading,
        moved: walk.moved,
      ).warns) {
    issues.add(
      ValidationIssue(
        severity: ValidationSeverity.warning,
        code: beats > structure.totalBeats
            ? 'phrase_overflow'
            : 'phrase_underflow',
        message:
            'figures total $beats beats; '
            'structure expects ${structure.totalBeats}',
        data: {
          'actual': beats,
          'expected': structure.totalBeats,
          if (walk.moved) 'moved': true,
        },
      ),
    );
  }
  return result;
}

/// What a dance's count of beats comes to against its [PhraseStructure], one
/// time through the music (ADR-014 §4): the one rule for whether the count is
/// wrong, which [deriveSections], the editor and the dance's page all read.
@immutable
class TuneCount {
  /// [beats] counted against [structure], in a dance that has a heading or not.
  TuneCount(
    this.beats,
    PhraseStructure structure, {
    required this.hasHeading,
    required this.moved,
    this.leftOut = const [],
  }) : expected = structure.totalBeats;

  /// The count of [figures], or null when none of them is a step, so that there
  /// is nothing to count.
  static TuneCount? of(List<Figure> figures, PhraseStructure structure) {
    if (!figures.any((figure) => figure.isStep)) return null;
    final walk = TuneWalk(structure);
    figures.forEach(walk.figure);
    return TuneCount(
      figures.fold(0, (sum, figure) => sum + figure.countedBeats),
      structure,
      hasHeading: figures.any(
        (figure) => figure.lineKind == FigureLineKind.heading,
      ),
      moved: walk.moved,
      leftOut: walk.leftOut,
    );
  }

  /// What the dance's steps come to, without those left out of the count.
  final int beats;

  /// Whether an author's label has moved a step in the tune ([TuneWalk.moved]).
  /// Then [beats] can't be read in bars from the top of a tune whose phrases
  /// differ in beats per bar: the steps' own bars can come to another number.
  final bool moved;

  /// What is left out of the count ([StepMarks.isUncounted]), as
  /// [TuneWalk.leftOut] gives it.
  final List<({int start, int beats})> leftOut;

  /// One time through the structure, in beats.
  final int expected;

  /// Whether a heading divides the dance into parts. Its count is then
  /// information, not a warning: each part may be danced to its own time
  /// through, and may leave out what it repeats.
  final bool hasHeading;

  /// Whether the count is worth a warning.
  bool get warns => !hasHeading && beats != expected;

  /// How many whole times through the structure [beats] fill, 0 when they are
  /// short of one.
  int get times => beats ~/ expected;

  /// The beats after the last whole time through.
  int get beatsOver => beats - times * expected;
}

/// The phrase label to print above each of [sections], as [deriveSections]
/// gave them, or null where none goes ([PhraseHeadingWalk]). All null in a
/// free-form dance, whose figures have no label; never empty.
List<String?> phraseHeadings(List<SectionedFigure> sections) {
  final walk = PhraseHeadingWalk();
  return [
    for (final SectionedFigure(:figure, :label) in sections)
      if (figure.lineKind case final kind?)
        walk.line(kind)
      else
        walk.step(label, uncounted: figure.isUncounted),
  ];
}

/// Goes through a dance's figures in order and says where a phrase's label
/// prints (ADR-014 §3.3 and §5): above the first step of a phrase, and again
/// above the first step after a heading, the first of a passage left out of the
/// count, and the first counted step after one.
///
/// A heading, a comment or a diagram never has one, and a comment or a diagram
/// in the middle of a phrase never makes the phrase's label print again.
/// Whatever prints labels walks with this, rather than watching for a
/// [SectionedFigure.label] that differs from the last, which would give a
/// heading the label of the phrase before it.
class PhraseHeadingWalk {
  String _last = '';

  /// Whether the last step was left out of the count, with no heading or comment
  /// since to end its passage.
  bool _inPassage = false;

  /// Whether a heading or a comment ended a passage left out of the count, with
  /// no step since.
  bool _afterPassage = false;

  /// Goes past a line that isn't a step, which has no label.
  Null line(FigureLineKind kind) {
    if (kind == FigureLineKind.heading) _last = '';
    if (kind != FigureLineKind.diagram && _inPassage) {
      _inPassage = false;
      _afterPassage = true;
    }
  }

  /// What prints above the next step, whose phrase is [label]: that label, or
  /// null for nothing.
  String? step(String label, {required bool uncounted}) {
    if (uncounted ? !_inPassage : _inPassage || _afterPassage) _last = '';
    _inPassage = uncounted;
    _afterPassage = false;
    if (label == _last) return null;
    return _last = label;
  }
}

/// The beats at which each child of [container] starts, [containerStart] being
/// the container's own start: a sequence's steps one after another, and a
/// meanwhile's sides and a modifier's parts all with the container.
List<int> childStartBeats(Figure container, int containerStart) {
  var start = containerStart;
  return [
    for (final child in container.subFigures)
      () {
        final childStart = start;
        if (container.isSequence) start += child.beats;
        return childStart;
      }(),
  ];
}

/// The [ValidationIssue.code] of a figure that runs past the end of a phrase,
/// so that phrase's calls do not fill it ([deriveSections] with
/// `checkPhraseFill`). Its data holds the figure's 1-based `position` and the
/// `label` of the phrase it runs past.
const String figureCrossesPhraseCode = 'figure_crosses_phrase';

/// Adds a [figureCrossesPhraseCode] warning when [figure], which starts at
/// [place], runs past the end of a phrase: one per figure, for the first
/// phrase it crosses. A figure that ends exactly on a phrase line fills it,
/// and so does one that starts and ends on phrase lines, however many phrases
/// it takes (a 32-beat promenade from the top of A1 fills A1 and A2).
void _flagPhraseCrossing(
  Figure figure,
  int index,
  TunePlace place,
  PhraseStructure structure,
  List<ValidationIssue> issues,
) {
  final start = place.beat;
  final end = start + figure.beats;
  if (structure.isPhraseBoundary(start) && structure.isPhraseBoundary(end)) {
    return;
  }
  for (var b = start + 1; b < end; b++) {
    if (!structure.isPhraseBoundary(b)) continue;
    final label = place.labelAt(b - 1, 1);
    issues.add(
      ValidationIssue(
        severity: ValidationSeverity.warning,
        code: figureCrossesPhraseCode,
        message: 'figure ${index + 1} runs past the end of $label',
        data: {'position': index + 1, 'label': label},
      ),
    );
    return;
  }
}

/// Whether [sequence], a `sequence` container that starts at [startBeat], is
/// counted longer than the phrase of [structure] that plays there
/// ([PhraseStructure.phraseBeatsAt]). False for any other figure.
///
/// The whole length of that phrase is the limit, not what is left of it from
/// [startBeat]: a sequence may start partway through a phrase and run over its
/// line, as a contra or English figure often does (maintainer, 23 November
/// 2026; until then the limit was the dance's longest phrase, which let a
/// sequence overrun a shorter phrase unflagged).
bool sequenceExceedsPhrase(
  Figure sequence,
  PhraseStructure structure, {
  required int startBeat,
}) =>
    sequence.isSequence && sequence.beats > structure.phraseBeatsAt(startBeat);

void _flagLongSequences(
  Figure figure,
  int index,
  int startBeat,
  PhraseStructure structure,
  List<ValidationIssue> issues,
) {
  if (sequenceExceedsPhrase(figure, structure, startBeat: startBeat)) {
    final limit = structure.phraseBeatsAt(startBeat);
    issues.add(
      ValidationIssue(
        severity: ValidationSeverity.warning,
        code: 'sequence_exceeds_phrase',
        message:
            'a sequence in figure ${index + 1} is ${figure.beats} beats; '
            'its phrase is $limit',
        data: {
          'position': index + 1,
          'actual': figure.beats,
          'limit': limit,
          // Where the sequence starts, and where the phrase it sits in does,
          // so each reads in the bars of its own part of the tune.
          'startBeat': startBeat,
          'limitStart': structure.phraseStartAt(startBeat),
        },
      ),
    );
  }
  if (!figure.isContainer) return;
  final starts = childStartBeats(figure, startBeat);
  final children = figure.subFigures;
  for (var i = 0; i < children.length; i++) {
    _flagLongSequences(children[i], index, starts[i], structure, issues);
  }
}
