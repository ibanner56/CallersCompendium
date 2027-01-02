/// Reads a caller's own wordings from the lines they have explained (ADR-015).
///
/// A [WordingLesson] is one line of text and the figures the caller said it
/// means. [LearnedWordings] works out, from those lessons alone, what else the
/// caller would mean by similar words: taught `robins half hey right`, it
/// reads `larks full hey left`. Pure, deterministic and offline: the same
/// lessons in the same order always give the same readings, on any device.
///
/// It keeps no model of its own. Everything below is worked out from the
/// lessons each time, so correcting or removing a lesson leaves nothing of it
/// behind, and a better algorithm applies to lessons already taught.
///
/// Three things are learned from a lesson, each only as far as its text shows:
/// - the **line itself**, with its count, read back exactly as taught, but in
///   the beats that its bars have in the dance (`1-4 zork`);
/// - its **pattern**: the words that state a value of the figure (`robins`,
///   `half`, `right`) become places that take any value of the same kind, and
///   every other word has to be there. A changed value is applied as the
///   figure editor applies it ([applyParamChange]), so what depends on it (a
///   hey's beats, a chain's hand) follows;
/// - its **words**: an unknown word that abbreviates what the figure says
///   (`nbr` for the neighbors) is read so in other lines too.
///
/// No word of a line is ever ignored: a line is read only when each word is a
/// value, a count, a word of the pattern, or a filler the parser drops too
/// ([fillerWords]). And no value is ever made up: what the line leaves out, what
/// its count or a remark may say instead, and what a lesson does not settle, is
/// not read but offered ([LearnedWordings.candidates]) or left for the caller to
/// explain. A further lesson settles such a doubt, or narrows a pattern that
/// reads too much.
///
/// What a lesson's figures say beside its words stays with its line: beats set
/// by hand and a note of the caller's own are not read into other lines. A
/// progression and a step's marks say where the figure stood in its dance, so
/// they are not learned at all.
library;

import 'package:collection/collection.dart';
import 'package:meta/meta.dart';

import '../dialect/canonicalize.dart';
import '../dialect/dialect.dart';
import '../dialect/role_canonicalizer.dart' show legacyRoleSynonyms;
import '../model/figure.dart';
import '../model/step_marks.dart';
import '../taxonomy/dance_vocabulary.dart';
import '../taxonomy/param_change_rules.dart';
import '../taxonomy/param_opposites.dart' show paramDomain;
import '../taxonomy/param_types.dart';
import '../taxonomy/taxonomy.dart';
import '../taxonomy/taxonomy_registry.dart' show shippedTaxonomies;
import 'borrowed_figure_reading.dart' show leavesLineUnread, leavesWordsOver;
import 'contradb_dancer_vocab.dart';
import 'callersbox_figure_dialect.dart' show splitTopLevel;
import 'counted_figures.dart'
    show CountedPart, leaveDancersOpen, readCountedParts, splitCountedFigures;
import 'ecd_bars.dart' show splitEcdBarRange;
import 'figure_text_scrub.dart';
import 'free_text_entry.dart' show maxFreeTextEntryLength;
import 'hey_ricochets.dart';
import 'unread_sides.dart';
import 'shorthand_mappings.dart'
    show ShorthandMappings, maxShorthandTargetFigures;
import 'structured_draft.dart' show customFigure;

/// Most words of a line, or of a stretch of one between counts, that lessons
/// are matched against, where punctuation between two figures counts as one. A
/// longer one is only read back exactly. Bounds the matching work, as
/// `maxFreeTextEntryLength` bounds the parser's.
const int maxLearnedWords = 24;

/// Most figures of a lesson that other lines are read by. A lesson with more is
/// only read back exactly.
const int _maxPatternFigures = 6;

/// Most steps one alignment may take before it gives up.
const int _maxSteps = 20000;

/// Most steps all of the lessons together may take ([_Work]). Two hundred
/// lessons of one figure that differ only in their values, which is far more
/// alike than a caller's would be, take less than half.
const int _maxBuildSteps = 5000000;

/// How many steps applying a pattern to one of its figures counts for.
const int _stepsPerFigure = 40;

final ParamSpec _beatsSpec = ParamSpec(ParamKind.beats, defaultValue: 8);

const DeepCollectionEquality _deep = DeepCollectionEquality();

/// A line of text and the figures the caller said it means.
@immutable
class WordingLesson {
  WordingLesson({
    required this.id,
    required this.text,
    required List<Figure> figures,
    this.exactOnly = false,
  }) : figures = List.unmodifiable(figures);

  final String id;

  /// The line, in canonical role words as other stored text is
  /// ([canonicalizeText]).
  final String text;

  /// The figures the line means, in order. A lesson with none teaches nothing,
  /// nor does one with a figure the shipped taxonomies do not hold, such as one
  /// the caller made.
  final List<Figure> figures;

  /// Whether the caller asked for this line only: nothing is read from it for
  /// other lines, though a pattern or a word it disagrees with gives way.
  final bool exactOnly;
}

/// Whether a lesson can say that a line of a dance read with [taxonomy] means
/// [figure]: one that a shipped taxonomy holds, and not one of the caller's own
/// ([ShorthandMappings.canHold]). A figure borrowed from another form is read
/// back, though the [taxonomy] of this one has nothing to say of lines like it.
bool canBeTaught(Figure figure, Taxonomy taxonomy) => [
  taxonomy,
  shippedTaxonomies.anyForm,
].any((t) => ShorthandMappings.canHold(figure, t));

/// Whether two lessons are for the same line, so that [LearnedWordings] uses
/// only the later one: the lines have the same words and the same count,
/// whatever their capitals and punctuation. Where either has several figures,
/// they are divided at the same places too.
bool areForSameLine(WordingLesson a, WordingLesson b) {
  final (first, second) = (_Taught.of(a), _Taught.of(b));
  return first != null && second != null && first.isForSameLine(second);
}

/// The words of [lesson]'s line, which two for the same line ([areForSameLine])
/// both have, or null for one with none to know it by: it is for no line of
/// another.
String? wordsOfLine(WordingLesson lesson) =>
    _Taught.of(lesson)?.line.words.join(' ');

/// Which of [lessons], in the order they were taught, say what their line means:
/// not one that a later one is for the same line as ([areForSameLine]), as two
/// devices can each have added.
List<WordingLesson> lessonsInForce(Iterable<WordingLesson> lessons) {
  final all = lessons.toList();
  final inForce = {
    for (final same in _inForce(all).values)
      for (final taught in same) taught.position,
  };
  return [
    for (final (position, lesson) in all.indexed)
      if (inForce.contains(position) || _Taught.of(lesson) == null) lesson,
  ];
}

/// The [lessonsInForce] that have words to know their line by, by those words.
///
/// Those that are among [known] too are taken from there, with what has been
/// worked out of them, and the others are added to it.
Map<String, List<_Taught>> _inForce(
  Iterable<WordingLesson> lessons, {
  Map<(String, String), _Taught>? known,
}) {
  final byWords = <String, List<_Taught>>{};
  for (final (position, lesson) in lessons.indexed) {
    final same = known?[(lesson.id, lesson.text)];
    final taught = same != null && same.isOf(lesson)
        ? same.at(position)
        : _Taught.of(lesson, position: position);
    if (taught == null) continue;
    known?[(lesson.id, lesson.text)] = taught;
    (byWords[taught.line.words.join(' ')] ??= [])
      ..removeWhere(taught.isForSameLine)
      ..add(taught);
  }
  return byWords;
}

/// The one count of beats that [line] has at its start or end, or null for a
/// line with none, or with another inside it.
int? countOfLine(String line) {
  final (:text, :beats) = _splitCount(line);
  return beats == 0 || _anyCount.hasMatch(text) ? null : beats;
}

/// A count that a line has in a way that only the app's reader knows
/// ([countInReading]). Unless it is [inBars] it may be no count: that of `4 zork`
/// is, but not that of `2 hand turn`.
typedef ReaderCount = ({int beats, bool inBars});

/// The beats that [line] has in a way that [countOfLine] doesn't know: those of
/// the [bars] it starts with ([ecdBarBeats]), which outrank a count in beats, or
/// of a bare number there (`4 zork`) in [own], the app's own reading of it as
/// text. Null where it has none.
ReaderCount? countInReading(String line, List<Figure> own, {int? bars}) {
  if (bars != null) return (beats: bars, inBars: true);
  final beats = own.singleOrNull?.params['beats'];
  // The reader takes the first number of a range for beats where the dance
  // doesn't count bars, or not that many.
  return !leavesLineUnread(own) ||
          beats is! int ||
          beats <= 0 ||
          splitEcdBarRange(line) != null ||
          _splitCount(line).beats != 0
      ? null
      : (beats: beats, inBars: false);
}

/// Whether a lesson for [text] would have words to know the line by: not one
/// that is only a count, punctuation or words the parser skips.
bool hasLessonWords(String text) =>
    _Taught.of(WordingLesson(id: '', text: text, figures: const [])) != null;

/// The different lines among [lines], which are in canonical role words, each as
/// it is first written and with how many there are of it: the commonest first, and
/// those as common in the order they come. Two are the same line when their words
/// and their counts are, wherever they have punctuation: a lesson of several figures
/// may still be for only one of them ([areForSameLine]). Those with no words to know them by are
/// left out ([hasLessonWords]).
List<({String line, int times})> commonestLines(Iterable<String> lines) {
  final found = <(String, int), ({String line, int times})>{};
  for (final line in lines) {
    final taught = _Taught.of(
      WordingLesson(id: '', text: line, figures: const []),
    );
    if (taught == null) continue;
    found.update(
      (taught.line.words.join(' '), taught.beats),
      (same) => (line: same.line, times: same.times + 1),
      ifAbsent: () => (line: line, times: 1),
    );
  }
  final commonest = [...found.values];
  // [List.sort] may change the order of those as common.
  mergeSort(commonest, compare: (a, b) => b.times.compareTo(a.times));
  return commonest;
}

/// [figure] as a lesson has it: without its progression and its step's marks,
/// which say where it stood in its dance.
Figure figureOfLesson(Figure figure) =>
    _withoutProgression(figure.withoutStepMarks);

Figure _withoutProgression(Figure figure) => figure.isContainer
    ? figure.copyWith(
        progression: false,
        params: {
          ...figure.params,
          'figures': List<Figure>.unmodifiable(
            figure.subFigures.map(_withoutProgression),
          ),
        },
      )
    : figure.copyWith(progression: false);

/// How a line was read from the lessons.
enum LearnedReadingKind {
  /// The line is one the caller explained.
  exact,

  /// The line follows a lesson's pattern with other values.
  pattern,

  /// The app's own reader read the line once the caller's abbreviations were
  /// spelled out.
  words,

  /// The line is several figures told apart by their counts (`balance the wave
  /// (4) robins cross`) or by semicolons, and lessons read at least one of
  /// them.
  parts,
}

/// What one stretch of a line was taken to mean: what the app shows when asked
/// why it read a line as it did.
@immutable
class LearnedPiece {
  const LearnedPiece(
    this.words, {
    this.figure = 0,
    this.param,
    this.value,
    this.spelledOut,
    this.isNote = false,
    this.isName = false,
  });

  /// The words as lines are matched by them: lowercase, with canonical role
  /// words and without fillers.
  final String words;

  /// Which of the reading's figures [param] belongs to.
  final int figure;

  /// The parameter the words set, or null for words that set none.
  final String? param;

  /// The value the words gave [param].
  final Object? value;

  /// What an abbreviation of the caller's stands for (`nbr` → `neighbors`).
  final String? spelledOut;

  /// Whether the words were kept as the figure's note.
  final bool isNote;

  /// Whether the words are a name of the figure's move
  /// ([LearnedWordings.explain]).
  final bool isName;

  LearnedPiece _after(int figures) => LearnedPiece(
    words,
    figure: figure + figures,
    param: param,
    value: value,
    spelledOut: spelledOut,
    isNote: isNote,
    isName: isName,
  );

  @override
  String toString() =>
      '$words${spelledOut == null ? '' : ' ($spelledOut)'}'
      '${param == null ? '' : ' → $param: $value'}'
      '${isNote ? ' → note' : ''}';
}

/// A line read from the caller's lessons, with the reasons.
@immutable
class LearnedReading {
  LearnedReading({
    required List<Figure> figures,
    required this.kind,
    required Iterable<String> lessonIds,
    List<LearnedPiece> pieces = const [],
    Iterable<UnstatedValue> unstated = const [],
    this.taught = const {},
    this.taughtSides = const {},
  }) : figures = List.unmodifiable(figures),
       lessonIds = List.unmodifiable(lessonIds),
       pieces = List.unmodifiable(pieces),
       unstated = List.unmodifiable(unstated);

  final List<Figure> figures;
  final LearnedReadingKind kind;

  /// The lessons the reading comes from.
  final List<String> lessonIds;

  /// What the words of the line were taken to mean, in line order, but for a
  /// count at its start or end. Empty for an [LearnedReadingKind.exact]
  /// reading, whose reason is the lesson, and only the abbreviations for a
  /// [LearnedReadingKind.words] one: [LearnedWordings.explain] has the rest. Empty
  /// for a group with sides of a lesson ([taughtSides]) too.
  final List<LearnedPiece> pieces;

  /// What [figures] say that the line does not settle: the lesson's line says
  /// it and this one leaves it out, or neither line says it and it may be true
  /// of the lesson's only, or it is a remark that may change the rest. Such a
  /// reading is a suggestion.
  final List<UnstatedValue> unstated;

  /// Which of [figures], by position, are a lesson's, with the values that the
  /// caller chose or the line changed, and not the app's own reader's. One that
  /// states no value for a parameter was explained without it.
  final Set<int> taught;

  /// Which sides of a meanwhile among [figures] are a lesson's, as [taught] has
  /// whole figures, by the group's position: the others are the app's own reader's,
  /// or still text.
  final Map<int, Set<int>> taughtSides;

  LearnedReading _withFigures(List<Figure> figures) => LearnedReading(
    figures: figures,
    kind: kind,
    lessonIds: lessonIds,
    pieces: pieces,
    unstated: unstated,
    taught: taught,
    taughtSides: taughtSides,
  );

  /// This reading, of another line than its lesson's: a [LearnedReadingKind.exact]
  /// one is of the lesson's very line.
  LearnedReading _likeAnother() => kind != LearnedReadingKind.exact
      ? this
      : LearnedReading(
          figures: figures,
          kind: LearnedReadingKind.pattern,
          lessonIds: lessonIds,
          pieces: pieces,
          unstated: unstated,
          taught: taught,
          taughtSides: taughtSides,
        );

  /// This reading as [figures], whose last has the line's [remark] as a note.
  LearnedReading _withNote(List<Figure> figures, String remark) => _withPieces(
    figures,
    [LearnedPiece(remark, figure: figures.length - 1, isNote: true)],
  );

  /// This reading as [figures], for which [more] of the line's words say
  /// something too.
  LearnedReading _withPieces(List<Figure> figures, List<LearnedPiece> more) =>
      LearnedReading(
        figures: figures,
        kind: kind,
        lessonIds: lessonIds,
        pieces: [...pieces, ...more],
        unstated: unstated,
        taught: taught,
        taughtSides: taughtSides,
      );

  LearnedReading _withRemark(String remark) {
    final last = figures.length - 1;
    return LearnedReading(
      figures: [
        ...figures.take(last),
        figures.last.copyWith(note: remark),
      ],
      kind: kind,
      lessonIds: lessonIds,
      pieces: [
        ...pieces,
        LearnedPiece(remark, figure: last, isNote: true),
      ],
      unstated: {...unstated, (figure: last, param: 'note')},
      taught: taught,
      taughtSides: taughtSides,
    );
  }
}

/// A value of a reading's figure that its line does not state: the parameter,
/// or `note` for the figure's note.
typedef UnstatedValue = ({int figure, String param});

/// The outcome of reading a line with the app's own reader and the lessons
/// ([LearnedWordings.resolve]).
typedef ResolvedLine = ({List<Figure> figures, LearnedReading? learned});

/// What deleting lessons changes, beside that their lines and those like them are no
/// longer read as they say ([LearnedWordings.effectOfRemoving]).
@immutable
class RemovalEffect {
  const RemovalEffect({
    this.readAs = const {},
    this.lessonIds = const [],
    this.words = const [],
  });

  /// What the line of each is read as then, by its id, where that is something
  /// else and not left unread.
  final Map<String, List<Figure>> readAs;

  /// The other lessons that then read other lines than they do now: a second
  /// lesson can show that a word may vary in the first, or that it may not.
  final List<String> lessonIds;

  /// The abbreviations that are then unknown, or stand for something else.
  final List<LearnedWord> words;

  bool get isEmpty => readAs.isEmpty && lessonIds.isEmpty && words.isEmpty;
}

/// One word the caller's lessons explain on its own, for the list of what the
/// app has learned.
@immutable
class LearnedWord {
  const LearnedWord(this.word, this.meaning, this.lessonIds);
  final String word;
  final String meaning;
  final List<String> lessonIds;
}

/// A parameter of one of a lesson's figures.
typedef _Key = UnstatedValue;

/// The steps left for a whole set of lessons. A pattern that was not compared
/// with every lesson could read a line that one of them explains otherwise, so
/// once these are spent no further pattern is used, and every lesson is still
/// read back exactly.
class _Work {
  _Work(this.left);
  int left;
  bool get isSpent => left <= 0;
}

/// A lesson, its pattern if it has one, and the steps that took.
typedef _Made = (_Taught, {_Pattern? pattern, int steps});

/// A value read at a place in a line. [style] tells apart the ways an amount
/// states places (`3/4`, `3 places` and `3`): a pattern keeps its lesson's.
typedef _ValueAt = ({int length, Object value, String style});

/// What the caller's lessons teach. Build one per change of the lessons; it is
/// immutable apart from what it remembers of its own work.
class LearnedWordings {
  /// [lessons] in the order they were taught: of two for the same line, the
  /// later one holds. [taxonomy] is the one lines of the dance's form are read
  /// with (`shippedTaxonomies.forForm`). With [keepRemarks], words in brackets at
  /// the end of a line are kept as a note without asking ([withoutRemark]).
  ///
  /// With [previous], built from most of the same lessons, only what the others
  /// can change is worked out again. It makes no difference to the readings.
  factory LearnedWordings(
    Iterable<WordingLesson> lessons, {
    required Taxonomy taxonomy,
    bool keepRemarks = false,
    LearnedWordings? previous,
    @visibleForTesting int buildSteps = _maxBuildSteps,
  }) {
    final earlier = identical(previous?._taxonomy, taxonomy) ? previous : null;
    final all = lessons.toList();
    final known = {...?earlier?._known};
    // One that this version cannot use still replaces the one before it: the
    // caller has said that it was wrong.
    final byWords = _inForce(all, known: known)
      ..forEach(
        (_, same) => same.removeWhere((taught) => !taught.isUsable(taxonomy)),
      )
      ..removeWhere((_, same) => same.isEmpty);
    if (known.length > all.length) {
      final kept = {for (final lesson in all) (lesson.id, lesson.text)};
      known.removeWhere((key, _) => !kept.contains(key));
    }
    // The newest first, in case the work runs out.
    final taught = byWords.values.flattened
        .sortedBy<num>((item) => -item.position)
        .toList();
    final vocabulary = earlier?._vocabulary ?? _Vocabulary(taxonomy);
    final work = _Work(buildSteps);
    final words = _learnWords(taught, vocabulary, work);
    for (final item in taught) {
      item.spelled = item.line.spellOut(words);
    }
    // A pattern reads only lines that hold its own words, so it is compared
    // only with the lessons that hold the rarest of them.
    final byWord = <String, List<_Taught>>{};
    for (final item in taught) {
      for (final word in item.spelled.parted.words.toSet()) {
        (byWord[word] ??= []).add(item);
      }
    }
    final made =
        (earlier == null
            ? null
            : _makeAgain(earlier._made, taught, byWord, vocabulary, work)) ??
        _makeAll(taught, byWord, vocabulary, work);
    return LearnedWordings._(
      vocabulary,
      byWords,
      words,
      [for (final (_, :pattern, steps: _) in made) ?pattern],
      keepRemarks,
      known,
      work.isSpent ? const [] : made,
      earlier?._builtWithoutRemarks ?? earlier?._earlierWithoutRemarks,
    );
  }

  /// The patterns of [taught], as far as [work] goes.
  static List<_Made> _makeAll(
    List<_Taught> taught,
    Map<String, List<_Taught>> byWord,
    _Vocabulary vocabulary,
    _Work work,
  ) {
    final made = <_Made>[];
    for (final item in taught) {
      final before = work.left;
      final pattern = _Pattern.of(item, vocabulary, work);
      made.add((item, pattern: pattern, steps: before - work.left));
    }
    return [
      for (final (item, :pattern, :steps) in made)
        if (pattern == null)
          (item, pattern: null, steps: steps)
        else if (_compare(pattern, byWord, work) case final compared?)
          (item, pattern: pattern, steps: steps + compared),
    ];
  }

  /// Compares [pattern] with the other lessons, and gives the steps it took, or
  /// null when the [work] ran out.
  static int? _compare(
    _Pattern pattern,
    Map<String, List<_Taught>> byWord,
    _Work work,
  ) {
    final before = work.left;
    final rarest = _rarestOf(pattern, byWord);
    pattern
      ..settleBy(rarest, work)
      ..agreeWith(rarest, work);
    return work.isSpent ? null : before - work.left;
  }

  static List<_Taught> _rarestOf(
    _Pattern pattern,
    Map<String, List<_Taught>> byWord,
  ) => pattern.ownWords
      .map((word) => byWord[word]!)
      .sortedBy<num>((lessons) => lessons.length)
      .first;

  /// [_makeAll] with the patterns of [earlier] that nothing has changed for: a
  /// pattern goes by its own lesson and by those that hold all its own words.
  /// Null where that may not be the same, or the work could run out: which
  /// patterns are left then goes by all of the work before.
  static List<_Made>? _makeAgain(
    List<_Made> earlier,
    List<_Taught> taught,
    Map<String, List<_Taught>> byWord,
    _Vocabulary vocabulary,
    _Work work,
  ) {
    if (earlier.isEmpty || work.isSpent) return null;
    final places = Map<WordingLesson, int>.identity()
      ..addAll({for (final (i, made) in earlier.indexed) made.$1.lesson: i});
    // The lessons that are new, gone or read otherwise now.
    final changed = <_Taught>[];
    final same = <_Taught, _Made>{};
    var last = -1;
    for (final item in taught) {
      final place = places.remove(item.lesson);
      if (place == null) {
        changed.add(item);
        continue;
      }
      // Which lesson settles a doubt can go by their order.
      if (place < last) return null;
      last = place;
      final before = earlier[place];
      if (before.$1.spelled.isLike(item.spelled)) {
        item.spelled = before.$1.spelled;
        same[item] = before;
      } else {
        changed.addAll([item, before.$1]);
      }
    }
    changed.addAll([for (final place in places.values) earlier[place].$1]);
    if (changed.length > taught.length ~/ 2) return null;

    final budget = _Work(work.left);
    final made = <_Made>[];
    for (final item in taught) {
      if (same[item] case (_, :final pattern, :final steps)
          when pattern == null ||
              !changed.any(
                (other) => other.spelled.parted.holdsAll(pattern.ownWords),
              )) {
        budget.left -= steps;
        if (pattern != null) {
          // Lessons that it doesn't read are looked at too.
          budget.left -= pattern.mostLooks * _rarestOf(pattern, byWord).length;
        }
        made.add((item, pattern: pattern, steps: steps));
        continue;
      }
      final before = budget.left;
      final pattern = _Pattern.of(item, vocabulary, budget);
      if (pattern != null) _compare(pattern, byWord, budget);
      made.add((item, pattern: pattern, steps: before - budget.left));
      if (budget.isSpent) return null;
    }
    return budget.isSpent ? null : made;
  }

  LearnedWordings._(
    this._vocabulary,
    this._byWords,
    this._words,
    this._patterns,
    this._keepRemarks,
    this._known,
    this._made,
    this._earlierWithoutRemarks,
  );

  /// The lessons it was built from, by their ids and lines.
  final Map<(String, String), _Taught> _known;

  /// The patterns of the lessons, the newest first, or none where the work ran
  /// out.
  final List<_Made> _made;

  /// The [_withoutRemarks] of the one before, until this has its own.
  LearnedWordings? _earlierWithoutRemarks;
  LearnedWordings? _builtWithoutRemarks;

  final _Vocabulary _vocabulary;

  /// The lessons by the words of their lines, the later ones last. Several for
  /// the same words differ in their count, or in where the line is divided.
  final Map<String, List<_Taught>> _byWords;
  final Map<String, LearnedWord> _words;
  final List<_Pattern> _patterns;
  final bool _keepRemarks;

  /// The places in [_patterns] of those that need a word, by the rarest of the
  /// words that each needs, so that a line is matched only with patterns that may
  /// read it.
  late final Map<String, List<int>> _byNeed = () {
    final needs = [for (final pattern in _patterns) pattern.neededWords];
    final times = <String, int>{};
    for (final word in needs.flattened) {
      times.update(word, (n) => n + 1, ifAbsent: () => 1);
    }
    final byNeed = <String, List<int>>{};
    for (final (i, words) in needs.indexed) {
      var rarest = words.first;
      for (final word in words) {
        if (times[word]! < times[rarest]!) rarest = word;
      }
      (byNeed[rarest] ??= []).add(i);
    }
    return byNeed;
  }();

  /// The patterns that may read [line], in the order of [_patterns].
  Iterable<_Pattern> _patternsFor(_SpelledLine line) {
    final places = [
      for (final word in line.words.words.toSet()) ...?_byNeed[word],
    ]..sort();
    return places.map((i) => _patterns[i]);
  }

  /// These lessons and what they say of their lines without the remark
  /// ([_lessonWithoutRemark]), for reading lines without theirs. The caller's own
  /// lesson for such a line comes first, and two that disagree say nothing.
  late final LearnedWordings _withoutRemarks = () {
    final lessons = _byWords.values.flattened.sortedBy<num>(
      (taught) => taught.position,
    );
    final without = <String, List<_Taught>>{};
    final disagreeing = <WordingLesson>{};
    for (final taught in lessons) {
      final lesson = _lessonWithoutRemark(taught.lesson);
      final bare = lesson == null ? null : _Taught.of(lesson);
      if (bare == null) continue;
      final same = without[bare.line.words.join(' ')] ??= [];
      final other = same.firstWhereOrNull(bare.isForSameLine);
      if (other == null) {
        same.add(bare);
      } else if (!_sameMeaning(_taxonomy, other.figures, bare.figures)) {
        disagreeing.add(other.lesson);
      }
    }
    final built = LearnedWordings(
      [
        // Of two for one line the later holds.
        for (final taught in without.values.flattened)
          if (!disagreeing.contains(taught.lesson)) taught.lesson,
        for (final taught in lessons) taught.lesson,
      ],
      taxonomy: _taxonomy,
      previous: _earlierWithoutRemarks,
    );
    _earlierWithoutRemarks = null;
    return _builtWithoutRemarks = built;
  }();

  Taxonomy get _taxonomy => _vocabulary.taxonomy;

  bool get isEmpty => _byWords.isEmpty;

  /// Whether [resolve] reads every line as the app's own reader does.
  bool get readsNothing => isEmpty && !_keepRemarks;

  /// The caller's abbreviations, in alphabetical order.
  List<LearnedWord> get words =>
      _words.values.sortedBy((word) => word.word).toList();

  /// What deleting the lessons [ids] would change for other lines, and for their
  /// own where something else reads those then. A lesson that isn't in force
  /// changes nothing.
  RemovalEffect effectOfRemoving(
    Set<String> ids, {
    required List<Figure> Function(String line) builtIn,
  }) {
    final lessons = _byWords.values.flattened
        .sortedBy<num>((taught) => taught.position)
        .map((taught) => taught.lesson);
    final removed = lessons.where((lesson) => ids.contains(lesson.id)).toList();
    if (removed.isEmpty) return const RemovalEffect();
    final after = LearnedWordings(
      lessons.where((lesson) => !ids.contains(lesson.id)),
      taxonomy: _taxonomy,
      keepRemarks: _keepRemarks,
      previous: this,
    );
    final reach = {
      for (final pattern in _patterns)
        if (!ids.contains(pattern.taught.lesson.id))
          pattern.taught.lesson.id: pattern.reach,
    };
    final reachAfter = {
      for (final pattern in after._patterns)
        pattern.taught.lesson.id: pattern.reach,
    };
    return RemovalEffect(
      readAs: {
        for (final lesson in removed)
          if (after.resolve(lesson.text, builtIn: builtIn).figures
              case final figures
              when figures.isNotEmpty &&
                  !leavesLineUnread(figures) &&
                  !_sameMeaning(_taxonomy, figures, lesson.figures))
            lesson.id: figures,
      },
      lessonIds: [
        for (final other in {...reach.keys, ...reachAfter.keys})
          if (!_deep.equals(reach[other], reachAfter[other])) other,
      ],
      words: [
        for (final word in words)
          if (after._words[word.word]?.meaning != word.meaning) word,
      ],
    );
  }

  /// Reads [line] with the app's own reader, [builtIn], and the lessons.
  ///
  /// In order: a line the caller explained means what they said; then that line
  /// with another count, or a pattern, of a lesson that **corrects** [builtIn];
  /// then [builtIn], so a lesson never changes a line the app reads by itself
  /// unless the caller corrected one like it; then the same of any other
  /// lesson; then [builtIn] again with the caller's abbreviations spelled out.
  /// But a line that gives each of several figures its count
  /// ([splitCountedFigures]), or has a semicolon between them, and that no
  /// lesson explains whole is read a figure at a time, when one of them needs a
  /// lesson and every one reads with its count, which make up the bars that the
  /// line starts with, if any. Unless [builtIn] reads the line
  /// so by itself, none may have words left over, or dancers after the first
  /// that the line does not name. A line none of these read comes back as
  /// [builtIn] left it, and [candidates] may have suggestions for it. So does
  /// one over [maxFreeTextEntryLength].
  ///
  /// One of the caller's [shorthands] is [builtIn]'s to read, with a count or
  /// without, as the line or as one of its figures: they made it for just that.
  /// Of the lessons, only one for that very line comes before a shorthand for
  /// one of its figures.
  ///
  /// In a dance that counts bars, [barsOf] is how many beats the bars that a line
  /// starts with have there ([ecdBarBeats]).
  ///
  /// With [splitCounts] false, as [builtIn] may have it too
  /// (`parseFreeTextFigureEntry`), a line is divided at its semicolons only.
  ///
  /// With [inParts] false only a lesson for that very line reads it: for one
  /// that has a shorthand neither [builtIn] nor [shorthands] knows, whose words
  /// they would take for the app's own.
  ///
  /// A line for figures danced at the same time that no lesson reads is read a side
  /// at a time, each in that same order: as a lesson that corrects [builtIn] says,
  /// as [builtIn] read it there, or as any other lesson says ([_withSidesRead]). Some
  /// may still be text.
  ///
  /// Where the caller has chosen to keep remarks, a line that none of this reads
  /// is read without the words in brackets that end it ([withoutRemark]), which
  /// are the last figure's note then. A lesson whose note is its line's own remark
  /// says what the rest of the line means too. With [mayKeepRemark] false it isn't
  /// read so: for a line that is such a shorthand once its remark is gone.
  ResolvedLine resolve(
    String line, {
    required List<Figure> Function(String line) builtIn,
    int? Function(String line)? barsOf,
    ShorthandMappings? shorthands,
    Dialect? dialect,
    bool splitCounts = true,
    bool inParts = true,
    bool mayKeepRemark = true,
  }) {
    ResolvedLine withSidesRead(
      String line,
      ResolvedLine whole,
    ) => _withSidesRead(
      line,
      whole,
      (side) => resolve(
        side,
        builtIn: builtIn,
        barsOf: barsOf,
        shorthands: shorthands,
        dialect: dialect,
        splitCounts: splitCounts,
        inParts: inParts,
        mayKeepRemark: mayKeepRemark,
      ),
      // A shorthand means what the caller made it for, whatever words it has.
      !inParts ||
              [
                line,
                ..._clauses(line),
              ].any((part) => _isShorthand(part, shorthands))
          ? null
          : (side) =>
                _readSpelledOut(side, dialect, builtIn)?.figures ??
                builtIn(side),
    );
    return withSidesRead(
      line,
      _resolveAll(
        line,
        builtIn: builtIn,
        barsOf: barsOf,
        shorthands: shorthands,
        dialect: dialect,
        splitCounts: splitCounts,
        inParts: inParts,
        mayKeepRemark: mayKeepRemark,
        withSidesRead: withSidesRead,
      ),
    );
  }

  /// [resolve] but for reading the sides of a meanwhile by themselves, other than
  /// where that reads one of several figures in the line: [withSidesRead].
  ResolvedLine _resolveAll(
    String line, {
    required List<Figure> Function(String line) builtIn,
    required int? Function(String line)? barsOf,
    required ShorthandMappings? shorthands,
    required Dialect? dialect,
    required bool splitCounts,
    required bool inParts,
    required bool mayKeepRemark,
    required ResolvedLine Function(String line, ResolvedLine whole)
    withSidesRead,
  }) {
    // A line and its parts are asked for many times over, and reading one is most
    // of the work.
    final own = <String, List<Figure>>{};
    ResolvedLine read(LearnedWordings lessons, String line) => lessons._resolve(
      line,
      builtIn: (line) => own[line] ??= builtIn(line),
      barsOf: barsOf,
      shorthands: shorthands,
      dialect: dialect,
      splitCounts: splitCounts,
      inParts: inParts,
      withSidesRead: withSidesRead,
    );
    final whole = read(this, line);
    if (!_keepRemarks ||
        !inParts ||
        !mayKeepRemark ||
        line.length > maxFreeTextEntryLength ||
        !leavesLineUnread(whole.figures)) {
      return whole;
    }
    final split = _remarkOf(line);
    final rest = read(_withoutRemarks, split?.before ?? line);
    if (rest.figures.isEmpty || leavesLineUnread(rest.figures)) return whole;
    if (split == null) {
      return (figures: rest.figures, learned: rest.learned?._likeAnother());
    }
    final remark = canonicalizeText(split.remark, dialect ?? Dialect.canonical);
    final figures = _withNote(rest.figures, remark);
    return (
      figures: figures,
      learned: rest.learned?._likeAnother()._withNote(figures, remark),
    );
  }

  /// Whether [resolve] could read [line] with a lesson, or without a remark that
  /// the caller has chosen to keep. Where it says not, [resolve] gives what the
  /// app's own reader does, so one who only wants what the lessons add needs not
  /// ask that reader, which takes far longer than this.
  bool mayRead(String line, {Dialect? dialect}) {
    if (line.length > maxFreeTextEntryLength || readsNothing) return false;
    if (_keepRemarks &&
        (_remarkOf(line) != null ||
            _withoutRemarks._mayRead(line, dialect: dialect))) {
      return true;
    }
    return _mayRead(line, dialect: dialect);
  }

  /// However a line is divided and whatever is taken off it, each part has only
  /// words of its own. So a lesson has no part in one that lacks some of the
  /// letters of the lesson's words: not the words, as a count or a sign can stand
  /// against one (`zork(8)`).
  bool _mayRead(String line, {Dialect? dialect}) {
    final canonical = canonicalizeText(line, dialect ?? Dialect.canonical);
    if (_words.isNotEmpty &&
        _wordRun
            .allMatches(canonical)
            .any((m) => _words.containsKey(m[0]!.toLowerCase()))) {
      return true;
    }
    final runs = {
      ..._letterRuns([line, canonical]),
      ..._letterRuns(_wordsOf(line, dialect)),
    };
    return _needs.any((need) => need.isEmpty) ||
        runs.any((run) => _needsByRarest[run]?.any(runs.containsAll) ?? false);
  }

  /// The letters that a line needs for each lesson to read it, or a part of it.
  late final List<Set<String>> _needs = [
    for (final taught in _byWords.values.flattened)
      _letterRuns(taught.line.words),
    for (final pattern in _patterns) _letterRuns(pattern.neededWords),
  ];

  late final Map<String, List<Set<String>>> _needsByRarest = () {
    final times = <String, int>{};
    for (final run in _needs.flattened) {
      times.update(run, (n) => n + 1, ifAbsent: () => 1);
    }
    return _needs
        .where((need) => need.isNotEmpty)
        .groupListsBy(
          (need) => need.reduce((a, b) => times[b]! < times[a]! ? b : a),
        );
  }();

  /// Each run of letters in [texts], in lower case, but for the word that `&`
  /// stands for too.
  static Set<String> _letterRuns(Iterable<String> texts) => {
    for (final text in texts)
      for (final run in _letters.allMatches(text.toLowerCase()))
        if (run[0] != 'and') run[0]!,
  };

  /// Whether [line], with a count or without, is one of [shorthands].
  static bool _isShorthand(String line, ShorthandMappings? shorthands) {
    if (shorthands == null) return false;
    if (shorthands.resolve(line) != null) return true;
    final counted = _splitCount(line);
    // The reader doesn't take it with a count that no figure can have.
    return _beatsSpec.validate(counted.beats) &&
        shorthands.resolve(counted.text) != null;
  }

  ResolvedLine _resolve(
    String line, {
    required List<Figure> Function(String line) builtIn,
    int? Function(String line)? barsOf,
    ShorthandMappings? shorthands,
    Dialect? dialect,
    bool splitCounts = true,
    bool inParts = true,
    required ResolvedLine Function(String line, ResolvedLine whole)
    withSidesRead,
  }) {
    bool isShorthand(String line) => _isShorthand(line, shorthands);

    if (line.length > maxFreeTextEntryLength || isShorthand(line)) {
      return (figures: builtIn(line), learned: null);
    }
    final clauses = _clauses(line).length;
    // Each clause is read several times, so there is a limit to them, as typed
    // entry has.
    final several =
        splitCounts && splitCountedFigures(line) != null ||
        clauses > 1 && clauses <= maxShorthandTargetFigures;
    ResolvedLine resolveWhole(
      String line, {
      bool spellOut = true,
      bool likeOthers = true,
    }) => isShorthand(line)
        ? (figures: builtIn(line), learned: null)
        : _resolveWhole(
            line,
            dialect,
            builtIn,
            barsOf: barsOf,
            spellOut: spellOut,
            likeOthers: likeOthers,
          );
    if (!inParts) {
      return resolveWhole(line, spellOut: false, likeOthers: false);
    }
    // A lesson for a line of several figures knows nothing of a shorthand that
    // another line has in the place of one. One whose figures have their counts
    // in brackets reads no other line, so only a `;` can bring this up.
    final hasShorthand = shorthands != null && _clauses(line).any(isShorthand);
    final whole = resolveWhole(
      line,
      spellOut: !several,
      likeOthers: !hasShorthand,
    );
    if (!several || whole.learned != null) return whole;
    // What the app makes of it, with the caller's abbreviations spelled out.
    List<Figure> spelled(String line) =>
        _readSpelledOut(line, dialect, builtIn)?.figures ?? builtIn(line);
    final lines = <String>[];
    final parts = _divide(line, (line) {
      lines.add(line);
      return spelled(line);
    }, splitCounts: splitCounts);
    final own = spelled(line);
    // Where the app divides the line so itself, it has settled what the line
    // leaves open, and a lesson only says what one of its figures means.
    final settled =
        parts != null &&
        !leavesLineUnread(own) &&
        _sameMeaning(_taxonomy, own, [
          for (final part in parts) ...part.figures,
        ]);
    final read = _readParts(
      line,
      dialect,
      (line) => withSidesRead(line, resolveWhole(line)),
      settled: settled,
      splitCounts: splitCounts,
    );
    if (read != null &&
        // The bars that a line starts with are those of all its figures.
        switch (barsOf?.call(line)) {
          null => true,
          final beats => beats == _totalBeats(read.figures),
        }) {
      return (figures: read.figures, learned: read);
    }
    // The app's own reading of the line knows nothing of what the caller said
    // that one of the figures means.
    var corrected = false;
    var misread = false;
    for (final part in lines) {
      final read = resolveWhole(part, spellOut: false);
      final own = spelled(part);
      if (leavesLineUnread(read.figures) && !leavesLineUnread(own)) {
        return _asked(line);
      }
      if (read.learned != null && !_sameMeaning(_taxonomy, read.figures, own)) {
        corrected = true;
        misread |= !leavesLineUnread(own);
      }
    }
    return !corrected
        ? resolveWhole(line, likeOthers: !hasShorthand)
        // So what it reads of the line is no side to keep beside the rest.
        : misread && leavesLineUnread(whole.figures)
        ? _asked(line)
        : whole;
  }

  /// [whole], what the line [line] was read as, with the sides of its meanwhiles that
  /// are still text as [read] reads them by themselves, where a lesson has a part in
  /// that. It also replaces each side that the app's own reader read in a way that a
  /// lesson corrects ([_correctedSides]), where that reader read all of the line by itself or
  /// with the caller's abbreviations spelled out. Such a group can then become a figure
  /// and its modifier, or stop being one ([withSides]).
  ///
  /// [readByApp] is how the app's own reader reads a side. It is null where none is
  /// to be corrected: in a line that is, or has between its semicolons, a shorthand,
  /// which means what the caller made it for, and where a line isn't read in parts.
  ResolvedLine _withSidesRead(
    String line,
    ResolvedLine whole,
    ResolvedLine Function(String side) read,
    List<Figure> Function(String side)? readByApp,
  ) {
    final learned = whole.learned;
    // The app reads it too where the lessons only spelled out its abbreviations.
    final isReadByApp =
        learned == null || learned.kind == LearnedReadingKind.words;
    final figures = [...whole.figures];
    final taughtSides = <int, Set<int>>{};
    final lessonIds = <String>{};
    for (final (i, group) in whole.figures.indexed) {
      final sides = <int, Figure>{};
      for (final (:side, line: text) in unreadSidesOf(group)) {
        if (text.length >= line.length) continue;
        final reading = read(text).learned;
        final figure = reading == null
            ? null
            : figureOfSide(
                reading.figures,
                groupBeats: beatsOfSide(group, side),
                taxonomy: _taxonomy,
              );
        if (figure == null) continue;
        sides[side] = figure;
        lessonIds.addAll(reading!.lessonIds);
      }
      final corrected =
          readByApp != null && isReadByApp && whole.figures.length == 1
          ? _correctedSides(line, group, sides.keys.toSet(), read, readByApp)
          : const <int, ({Figure figure, List<String> lessonIds})>{};
      for (final MapEntry(key: side, :value) in corrected.entries) {
        sides[side] = value.figure;
        lessonIds.addAll(value.lessonIds);
      }
      if (sides.isEmpty) continue;
      figures[i] = withSides(
        group,
        sides,
        line: line,
        corrected: corrected.keys.toSet(),
      );
      taughtSides[i] = sides.keys.toSet();
    }
    if (taughtSides.isEmpty) return whole;
    return (
      figures: figures,
      learned: LearnedReading(
        figures: figures,
        kind: LearnedReadingKind.parts,
        lessonIds: {...?learned?.lessonIds, ...lessonIds},
        pieces: learned?.pieces ?? const [],
        unstated: learned?.unstated ?? const [],
        taught: learned?.taught ?? const {},
        taughtSides: {
          ...?learned?.taughtSides,
          for (final MapEntry(:key, :value) in taughtSides.entries)
            key: {...?learned?.taughtSides[key], ...value},
        },
      ),
    );
  }

  /// The sides of [group], which the app's own reader made of [line], that it reads
  /// in a way that the caller has corrected, but for those [taken].
  Map<int, ({Figure figure, List<String> lessonIds})> _correctedSides(
    String line,
    Figure group,
    Set<int> taken,
    ResolvedLine Function(String side) read,
    List<Figure> Function(String side) readByApp,
  ) {
    final texts = sidesOfLine(_splitCount(line).text);
    if (group.isSequence || texts.length != group.subFigures.length) {
      return const {};
    }
    final corrected = <int, ({Figure figure, List<String> lessonIds})>{};
    for (final (i, text) in texts.indexed) {
      if (taken.contains(i) || leavesLineUnread([group.subFigures[i]])) {
        continue;
      }
      final learned = read(text).learned;
      if (learned == null) continue;
      final own = readByApp(text);
      if (leavesLineUnread(own) ||
          _sameMeaning(_taxonomy, own, learned.figures)) {
        continue;
      }
      final figure = figureOfSide(
        learned.figures,
        groupBeats: beatsOfSide(group, i),
        taxonomy: _taxonomy,
      );
      if (figure == null) continue;
      corrected[i] = (figure: figure, lessonIds: learned.lessonIds);
    }
    return corrected;
  }

  /// [resolve] but for reading a line in parts. With [likeOthers] false no
  /// lesson for another line reads it, though its words may still be spelled out.
  ResolvedLine _resolveWhole(
    String line,
    Dialect? dialect,
    List<Figure> Function(String line) builtIn, {
    int? Function(String line)? barsOf,
    bool spellOut = true,
    bool likeOthers = true,
  }) {
    final counted = _splitCount(line);
    final words = _Line.of(counted.text, dialect);
    final exact = _readExactly(words, counted.beats);
    if (exact != null) {
      final read = _inBarsOf(barsOf?.call(line), exact);
      return (figures: read.figures, learned: read);
    }
    final own = builtIn(line);
    final candidates = _candidates(words, counted.beats);
    final learned = !likeOthers
        ? null
        : _readRecounted(words, counted.beats) ??
              // A value the line leaves out is the caller's to say: `hey, robins
              // right` is not the half hey of `half hey, robins right`.
              (candidates.length == 1 && candidates.single.unstated.isEmpty
                  ? candidates.single
                  : null);
    if (learned != null &&
        (leavesLineUnread(own) ||
            learned.from.any((taught) => _correctsBuiltIn(taught, builtIn)))) {
      final read = _withOtherCount(line, learned, builtIn, barsOf?.call(line));
      return read == null
          ? (figures: own, learned: null)
          : (figures: read.figures, learned: read);
    }
    if (!leavesLineUnread(own)) {
      return likeOthers
          ? _correctedButForRicochets(line, dialect, builtIn, barsOf: barsOf) ??
                (figures: own, learned: null)
          : (figures: own, learned: null);
    }
    final spelled = spellOut ? _readSpelledOut(line, dialect, builtIn) : null;
    if (spelled != null &&
        // Not over a doubt that a lesson leaves: only over what its line says
        // and this one does not.
        candidates.every(
          (candidate) =>
              candidate.leavesOut ||
              _sameMeaning(
                _taxonomy,
                spelled.figures,
                candidate.figures,
                notes: false,
              ),
        )) {
      return (figures: spelled.figures, learned: spelled);
    }
    return candidates.isEmpty && likeOthers
        ? _withRicochets(
                line,
                dialect,
                (line) => _resolveWhole(
                  line,
                  dialect,
                  builtIn,
                  barsOf: barsOf,
                  spellOut: spellOut,
                ),
              ) ??
              (figures: own, learned: null)
        : (figures: own, learned: null);
  }

  /// [line] as [read] reads it without the ricochets that it names the dancers of
  /// ([takeNamedRicochets]), with them: a lesson for `robins half hey right` says
  /// all that `robins half hey right, larks ricochet` leaves to know. Null where a
  /// lesson isn't what reads it, or one for that very line only, or they don't fit
  /// what it reads.
  ResolvedLine? _withRicochets(
    String line,
    Dialect? dialect,
    ResolvedLine Function(String line) read,
  ) {
    final taken = takeNamedRicochets(line, dialect: dialect);
    if (taken == null) return null;
    final (:figures, :learned) = read(taken.rest);
    if (learned == null || _isForLineOnly(learned)) return null;
    final ricocheted = withNamedRicochets(figures, taken.ricochets);
    if (ricocheted == null) return null;
    return (
      figures: ricocheted,
      learned: learned._likeAnother()._withPieces(
        ricocheted,
        _ricochetPieces(figures.single, taken.ricochets, dialect),
      ),
    );
  }

  /// What [line], which the app's own reader reads, says where the caller has
  /// corrected how that reads it without its ricochets: the hey of the correction
  /// with them, or else nothing, so that they are asked. Null where they have not.
  ResolvedLine? _correctedButForRicochets(
    String line,
    Dialect? dialect,
    List<Figure> Function(String line) builtIn, {
    int? Function(String line)? barsOf,
  }) {
    final taken = takeNamedRicochets(line, dialect: dialect);
    if (taken == null) return null;
    ResolvedLine read(String line) =>
        _resolveWhole(line, dialect, builtIn, barsOf: barsOf);
    final plain = read(taken.rest);
    if (plain.learned == null ||
        _isForLineOnly(plain.learned!) ||
        _sameMeaning(_taxonomy, plain.figures, builtIn(taken.rest))) {
      return null;
    }
    return _withRicochets(line, dialect, read) ?? _asked(line);
  }

  /// [line] left unread, though the app's own reader reads it, since it does so in
  /// a way that the caller has corrected.
  ResolvedLine _asked(String line) {
    final counted = _splitCount(line);
    return (
      figures: [
        customFigure(
          counted.text,
          beats: counted.beats,
          origin: CustomOrigin.importGap,
        ),
      ],
      learned: null,
    );
  }

  /// Whether a lesson for one line only is among those of [reading].
  bool _isForLineOnly(LearnedReading reading) => _byWords.values.flattened.any(
    (taught) =>
        taught.lesson.exactOnly && reading.lessonIds.contains(taught.lesson.id),
  );

  /// What the words of each of [ricochets] say of [hey].
  List<LearnedPiece> _ricochetPieces(
    Figure hey,
    List<NamedRicochet> ricochets,
    Dialect? dialect,
  ) => [
    if (ricochetParamsOf(hey, ricochets) case final params?)
      for (final (at, ricochet) in ricochets.indexed)
        for (final param in params[at])
          LearnedPiece(
            canonicalizeText(ricochet.words, dialect ?? Dialect.canonical),
            param: param,
            value: true,
          ),
  ];

  int _totalBeats(List<Figure> figures) =>
      figures.map((figure) => _beatsOf(_taxonomy, figure)).sum;

  /// [reading], lasting [beats]. Each of several figures, and each part of a
  /// group, keeps its share of them, as it does when the same bars have more
  /// beats. Null where a share isn't whole, or is no count for its figure.
  LearnedReading? _lasting(LearnedReading reading, int beats) {
    final figures = reading.figures;
    final single = figures.singleOrNull;
    final List<Figure?> counted;
    if (single != null && !single.isContainer) {
      counted = [
        single.copyWith(params: {...single.params, 'beats': beats}),
      ];
    } else {
      final total = _totalBeats(figures);
      if (total == 0) return null;
      counted = [
        for (final figure in figures)
          _scaled(_withBeats(_taxonomy, figure), beats, total),
      ];
    }
    final fits = counted.every(
      (f) => f != null && ShorthandMappings.canHold(f, _taxonomy),
    );
    return fits ? reading._withFigures([...counted.nonNulls]) : null;
  }

  /// [exact], a lesson's reading of its own line, lasting the bars that the line
  /// is in, in the beats they have in this dance. As the caller saved it where
  /// the line has none, or they don't come out in whole beats.
  LearnedReading _inBarsOf(int? bars, LearnedReading exact) =>
      bars == null || bars == _totalBeats(exact.figures)
      ? exact
      : _lasting(exact, bars) ?? exact;

  /// Whether the figures of [a], and the parts of its groups, take the same
  /// shares of its beats as those of [b].
  bool _shareAlike(List<Figure> a, List<Figure> b) {
    Iterable<int> beats(Figure figure) => [
      _beatsOf(_taxonomy, figure),
      for (final part in figure.subFigures) ...beats(part),
    ];
    final (first, second) = (
      [for (final figure in a) ...beats(figure)],
      [for (final figure in b) ...beats(figure)],
    );
    return first.length == second.length &&
        first.indexed.every(
          (at) => at.$2 * _totalBeats(b) == second[at.$1] * _totalBeats(a),
        );
  }

  /// The reading of [learned], a pattern's of [line], lasting the count that
  /// [countInReading] finds in [line], with its [bars]. A bare number is one if it
  /// is how long the lesson's figures last. Null where the count leaves the
  /// reading in doubt, as in [_recount]: a figure that usually lasts another
  /// time than the lesson's is not what the lesson's count was for.
  LearnedReading? _withOtherCount(
    String line,
    _Candidate learned,
    List<Figure> Function(String line) builtIn,
    int? bars,
  ) {
    final reading = learned.reading;
    final count = countInReading(line, builtIn(line), bars: bars);
    if (count == null) return reading;
    // A pattern has the usual beats of its figures, so other shares than theirs
    // would be lost.
    if (count.inBars &&
        !learned.from.every(
          (taught) => _shareAlike(taught.figures, reading.figures),
        )) {
      return null;
    }
    if (count.beats == _totalBeats(reading.figures)) return reading;
    if (!count.inBars &&
        !learned.from.any(
          (taught) =>
              countInReading(
                taught.lesson.text,
                builtIn(taught.lesson.text),
              )?.beats ==
              _totalBeats(taught.figures),
        )) {
      return reading;
    }
    int usual(List<Figure> figures) =>
        _totalBeats([for (final f in figures) _withUsualBeats(_taxonomy, f)]);
    return learned.from.every(
          (taught) => usual(taught.figures) == usual(reading.figures),
        )
        ? _lasting(reading, count.beats)
        : null;
  }

  /// The readings the lessons' patterns give [line], the closest to its lesson
  /// first: one when they agree, several when they do not. [resolve] does not
  /// choose between several, nor take one with [LearnedReading.unstated]
  /// values; an app can offer those as suggestions.
  ///
  /// With none, those of the line without a remark in brackets that ends it,
  /// which they have as their note. It is in doubt, since a remark can change
  /// what the rest means in words that nothing here knows: `(no balance)`,
  /// `(all of it)`.
  List<LearnedReading> candidates(String line, {Dialect? dialect}) {
    if (line.length > maxFreeTextEntryLength) return const [];
    final counted = _splitCount(line);
    final found = _candidates(_Line.of(counted.text, dialect), counted.beats);
    if (found.isNotEmpty) return [...found.map((found) => found.reading)];
    final split = _splitRemark(counted.text);
    if (split == null) return const [];
    final before = counted.beats == 0
        ? _splitCount(split.before)
        : (text: split.before, beats: counted.beats);
    final note = canonicalizeText(split.remark, dialect ?? Dialect.canonical);
    return [
      for (final candidate
          in (_keepRemarks ? _withoutRemarks : this)._candidates(
            _Line.of(before.text, dialect),
            before.beats,
          ))
        candidate.reading._withRemark(note),
    ];
  }

  List<_Candidate> _candidates(_Line line, int beats) {
    final spelled = line.spellOut(_words);
    final found = <_Candidate>[];
    for (final pattern in _patternsFor(spelled)) {
      final words = spelled.forFigures(pattern.taught.figures.length);
      final match = pattern.match(words.words);
      if (match == null) continue;
      final read = pattern.figuresFor(match);
      if (read == null) continue;
      final counted = _recount(
        read,
        taught: pattern.taught.beats,
        line: beats,
        states: match.values.containsKey,
      );
      if (counted == null) continue;
      final unstated = {...pattern.unstatedBy(match), ...counted.unsettled};
      if (found.isNotEmpty && unstated.length > found.first.unstated.length) {
        continue;
      }
      if (found.isNotEmpty && unstated.length < found.first.unstated.length) {
        found.clear();
      }
      final same = found.firstWhereOrNull(
        (other) => _sameMeaning(_taxonomy, other.figures, counted.figures),
      );
      if (same != null) {
        same.from.add(pattern.taught);
        continue;
      }
      found.add(
        _Candidate(
          figures: counted.figures,
          from: [pattern.taught],
          unstated: unstated,
          match: match,
          words: words,
          abbreviations: [for (final word in words.typed) ?_words[word]],
        ),
      );
    }
    return found.sortedBy<num>((candidate) => candidate.match!.changed.length);
  }

  /// Which words of [line] say what of [figures], for a reading that comes
  /// without reasons: the app's own reader's, or a line read back exactly.
  ///
  /// It is worked out from the words and the figures, not from how the reader
  /// went about it. A piece with neither a [LearnedPiece.param] nor
  /// [LearnedPiece.isName] is words nothing in the figures accounts for: the
  /// ones to look at when a reading is wrong. The reader may still have used
  /// them, as a name of its own for the figure. A count at the end of the line, or
  /// in brackets after one of its figures, is left out, and so are the bars at its
  /// start, or a number there that is how long the figures last, and an `and` or
  /// `then` alone between others. Empty for figures it cannot match with words (a
  /// container, a custom line, a long list) and for an over-long line.
  List<LearnedPiece> explain(
    String line,
    List<Figure> figures, {
    Dialect? dialect,
  }) {
    if (line.length > maxFreeTextEntryLength) return const [];
    final taken = takeNamedRicochets(line, dialect: dialect);
    if (taken != null && figures.length == 1) {
      final hey = figures.single;
      final pieces = _ricochetPieces(
        hey.copyWith(
          params: {
            for (final MapEntry(:key, :value) in hey.params.entries)
              if (!key.startsWith('rico')) key: value,
          },
        ),
        taken.ricochets,
        dialect,
      );
      if (pieces.isNotEmpty &&
          pieces.every((piece) => hey.params[piece.param] == true)) {
        return [...explain(taken.rest, figures, dialect: dialect), ...pieces];
      }
    }
    final spelled = _spelledFor(line, figures, dialect);
    final alignment = _Alignment.of(spelled.words, figures, _vocabulary);
    if (alignment == null) return const [];
    final pieces = [...alignment.names, ...alignment.stated];
    for (var at = 0; at < spelled.words.length;) {
      final start = at;
      while (at < spelled.words.length && !alignment.covered(at)) {
        at++;
      }
      final left = spelled.words.sublist(start, at);
      if (start == 0 &&
          left.isNotEmpty &&
          (_bars.hasMatch(left.first) ||
              left.first == '${_totalBeats(figures)}')) {
        left.removeAt(0);
        if (left.isNotEmpty) pieces.add(_Piece(1, at));
      } else if (left.any((word) => !_saysNothing.hasMatch(word))) {
        pieces.add(_Piece(start, at));
      }
      if (at < spelled.words.length) at++;
    }
    return spelled.describe(pieces, names: alignment.names);
  }

  /// What lines like the one of the lesson [id] can say otherwise: the
  /// stretches of its line, in order, with a [LearnedPiece.param] where another
  /// value can stand. Empty for a lesson that only its own line is read by, with
  /// another count at most.
  List<LearnedPiece> learnedFrom(String id) {
    final pattern = _patterns.firstWhereOrNull(
      (pattern) => pattern.taught.lesson.id == id,
    );
    if (pattern == null) return const [];
    final taught = pattern.taught;
    final pieces = pattern.pieces;
    return pieces.any((piece) => piece.key != null)
        ? taught.spelled.forFigures(taught.figures.length).describe(pieces)
        : const [];
  }

  /// The words of [line] that [figures] are matched with.
  _Spelled _spelledFor(String line, List<Figure> figures, Dialect? dialect) =>
      _Line.of(
        _splitCount(line).text,
        dialect,
      ).spellOut(_words).forFigures(figures.length);

  LearnedReading? _readExactly(_Line line, int beats) {
    final taught = _byWords[line.words.join(' ')]?.firstWhereOrNull(
      (taught) => taught.beats == beats && taught.means(line),
    );
    return taught == null
        ? null
        : _Candidate(figures: taught.figures, from: [taught]).reading;
  }

  /// Reads a line the caller explained with another count, or with none, where
  /// that makes no difference to the figures but their beats.
  _Candidate? _readRecounted(_Line line, int beats) {
    _Candidate? found;
    for (final taught in _byWords[line.words.join(' ')] ?? const <_Taught>[]) {
      if (!taught.means(line)) continue;
      final alignment = _Alignment.of(
        taught.spelled.forFigures(taught.figures.length).words,
        taught.figures,
        _vocabulary,
      );
      final counted = _recount(
        // Beats that a count on the lesson's line set go with that count.
        taught.beats == 0
            ? taught.figures
            : [for (final f in taught.figures) _withUsualBeats(_taxonomy, f)],
        taught: taught.beats,
        line: beats,
        states: (key) => alignment?.stated.any((p) => p.key == key) ?? false,
      );
      if (counted == null || counted.unsettled.isNotEmpty) continue;
      if (found != null &&
          !_sameMeaning(_taxonomy, found.figures, counted.figures)) {
        return null;
      }
      found = _Candidate(figures: counted.figures, from: [taught]);
    }
    return found;
  }

  LearnedReading? _readSpelledOut(
    String line,
    Dialect? dialect,
    List<Figure> Function(String line) builtIn,
  ) {
    if (_words.isEmpty) return null;
    final used = <LearnedWord>[];
    final spelled = canonicalizeText(line, dialect ?? Dialect.canonical)
        .replaceAllMapped(_wordRun, (m) {
          final word = _words[m[0]!.toLowerCase()];
          if (word == null) return m[0]!;
          used.add(word);
          return word.meaning;
        });
    if (used.isEmpty) return null;
    final figures = builtIn(spelled);
    // A note is words the reader left over: with a word of the caller's in the
    // line, that is a guess about what they meant.
    if (figures.isEmpty ||
        leavesLineUnread(figures) ||
        leavesWordsOver(figures)) {
      return null;
    }
    return LearnedReading(
      figures: figures,
      kind: LearnedReadingKind.words,
      lessonIds: {for (final word in used) ...word.lessonIds},
      pieces: [
        for (final word in used)
          LearnedPiece(word.word, spelledOut: word.meaning),
      ],
    );
  }

  /// The clauses that the semicolons of [line] divide it into.
  static List<String> _clauses(String line) => [
    for (final clause in splitTopLevel(line, ';'))
      if (clause.trim().isNotEmpty) clause,
  ];

  /// The parts of [line] as [read] reads them, where it gives every figure a
  /// count or has semicolons between them; or null where the counts leave a
  /// doubt.
  static List<CountedPart>? _divide(
    String line,
    List<Figure> Function(String line) read, {
    required bool splitCounts,
  }) {
    final counted = splitCounts ? splitCountedFigures(line) : null;
    if (counted != null) return readCountedParts(counted, read);
    final clauses = _clauses(line);
    if (clauses.length < 2) {
      return [
        (text: line, figures: read(line), beats: 0, lines: [line]),
      ];
    }
    final parts = <CountedPart>[];
    for (final clause in clauses) {
      final divided = _divide(clause, read, splitCounts: splitCounts);
      if (divided == null) return null;
      parts.addAll(divided);
    }
    return parts;
  }

  /// [line] read a figure at a time, when a lesson has a part in it and every
  /// one reads. Unless the app has [settled] it, none may have words left over
  /// or leave open who dances it.
  LearnedReading? _readParts(
    String line,
    Dialect? dialect,
    ResolvedLine Function(String line) resolveWhole, {
    required bool settled,
    required bool splitCounts,
  }) {
    final readings = <String, LearnedReading?>{};
    final parts = _divide(line, (line) {
      final read = resolveWhole(line);
      readings[line] = read.learned;
      // A lesson's figure that states no beats lasts its usual ones, which the
      // count is compared with.
      return _splitCount(line).beats == 0
          ? read.figures
          : [for (final figure in read.figures) _withBeats(_taxonomy, figure)];
    }, splitCounts: splitCounts);
    if (parts == null || !settled && leaveDancersOpen(parts)) return null;
    final figures = <Figure>[];
    final lessonIds = <String>{};
    final pieces = <LearnedPiece>[];
    final taught = <int>{};
    final taughtSides = <int, Set<int>>{};
    for (final part in parts) {
      if (part.figures.isEmpty || leavesLineUnread(part.figures)) return null;
      final learned = [for (final line in part.lines) readings[line]];
      if (!settled) {
        // Words that the app's own reader left over may speak of the figure they
        // stand in or of the next one.
        if (learned.contains(null) && leavesWordsOver(part.figures)) {
          return null;
        }
        // After `pass through to new neighbor (4)` a `swing` may well be the
        // neighbor's, not the usual one of the lesson or of that reader.
        final alignment = _Alignment.of(
          _spelledFor(part.text, part.figures, dialect).words,
          part.figures,
          _vocabulary,
        );
        if (figures.isNotEmpty &&
            (alignment?.unsaidDancers.isNotEmpty ?? true)) {
          return null;
        }
      }
      for (final (i, line) in part.lines.indexed) {
        final read = learned[i];
        lessonIds.addAll(read?.lessonIds ?? const []);
        pieces.addAll(
          read == null || read.pieces.isEmpty
              ? [
                  LearnedPiece(
                    _wordsOf(_splitCount(line).text, dialect).join(' '),
                    figure: figures.length,
                  ),
                ]
              : read.pieces.map((p) => p._after(figures.length)),
        );
      }
      // A move and its balance are read from two lines, and are one figure.
      if (part.lines.length > 1) {
        if (learned.any((read) => read?.taught.isNotEmpty ?? false)) {
          taught.addAll([
            for (final (i, _) in part.figures.indexed) figures.length + i,
          ]);
        }
      } else {
        taught.addAll([
          for (final i in learned.single?.taught ?? const <int>{})
            figures.length + i,
        ]);
        learned.single?.taughtSides.forEach(
          (i, sides) => taughtSides[figures.length + i] = sides,
        );
      }
      figures.addAll(part.figures);
    }
    // With no lesson in it, the line is the app's own reader's to read.
    if (lessonIds.isEmpty) return null;
    return LearnedReading(
      figures: figures,
      kind: LearnedReadingKind.parts,
      lessonIds: lessonIds,
      pieces: pieces,
      taught: taught,
      taughtSides: taughtSides,
    );
  }

  /// Whether [taught] corrects a line that [builtIn] reads.
  bool _correctsBuiltIn(
    _Taught taught,
    List<Figure> Function(String line) builtIn,
  ) {
    final own = builtIn(taught.lesson.text);
    return !leavesLineUnread(own) &&
        !_sameMeaning(_taxonomy, own, taught.figures);
  }

  /// [figures], which a lesson with the count [taught] gives a line with the
  /// count [line] (0 for none), and their values that the counts leave in
  /// doubt. Null when they do not fit the line's count at all.
  ///
  /// A count can say more than how long a figure takes. A hey of 8 beats is a
  /// half hey, and a swing of 16 has a balance in it. So another count than the
  /// lesson's leaves every value in doubt that the line does not state and that
  /// one of the two counts could be there for.
  ({List<Figure> figures, Set<_Key> unsettled})? _recount(
    List<Figure> figures, {
    required int taught,
    required int line,
    required bool Function(_Key key) states,
  }) {
    final beats = figures.map((f) => _beatsOf(_taxonomy, f)).sum;
    if (figures.length > 1) {
      final fits =
          (taught == 0 || taught == beats) && (line == 0 || line == beats);
      return fits ? (figures: figures, unsettled: const {}) : null;
    }
    final figure = figures.single;
    final counted = line == 0 || line == beats
        ? figure
        : figure.copyWith(params: {...figure.params, 'beats': line});
    if (!ShorthandMappings.canHold(counted, _taxonomy)) return null;
    if (figure.isContainer && line != 0 && line != beats) return null;
    final unsettled = <_Key>{};
    final specs = line == taught
        ? const <String, ParamSpec>{}
        : _taxonomy.resolve(figure.move)?.params ?? const {};
    final values = _taxonomy.effectiveParams(figure);
    for (final MapEntry(key: param, value: spec) in specs.entries) {
      final key = (figure: 0, param: param);
      if (states(key) || spec.kind == ParamKind.beats) continue;
      // Only some of the counts below ask for them.
      late final others = _vocabulary.beatsWithOthers(figure, param, spec);
      final isAmount =
          _kindOf(param, spec) == _Kind.amount &&
          values[param] != ParamVocab.unspecified;
      // Nearer to what the figure takes with another value, or for more or less
      // of it than the usual beats are for.
      final isSaid =
          line != 0 &&
          line != beats &&
          (isAmount ||
              others.any((o) => (line - o).abs() < (line - beats).abs()));
      // The lesson's own count may have said it, where silence would not. One
      // that isn't the usual count says how much for that count only: a star of
      // 4 beats is half of one of 8, and the usual beats are 8 for both.
      final wasSaid =
          taught != 0 &&
          (taught != beats && isAmount ||
              line != beats &&
                  others.any(
                    (o) => (taught - beats).abs() < (taught - o).abs(),
                  ) &&
                  (taught != beats ||
                      isAmount ||
                      values[param] !=
                          _taxonomy.defaultParamValue(figure.move, param)));
      if (isSaid || wasSaid) unsettled.add(key);
    }
    return (figures: [counted], unsettled: unsettled);
  }
}

/// [figure] with [to] beats for every [from] of it and of each part that has a
/// count, or null where one isn't whole.
Figure? _scaled(Figure figure, int to, int from) {
  final beats = figure.params['beats'];
  final parts = [for (final part in figure.subFigures) _scaled(part, to, from)];
  if (beats is int && beats * to % from != 0 || parts.contains(null)) {
    return null;
  }
  return figure.copyWith(
    params: {
      ...figure.params,
      if (beats is int) 'beats': beats * to ~/ from,
      if (figure.isContainer)
        'figures': List<Figure>.unmodifiable(parts.nonNulls),
    },
  );
}

/// The usual beats of [figure], which has its usual ones, with [param] at
/// [value].
int _beatsWith(Taxonomy taxonomy, Figure figure, String param, Object value) {
  final params = {...figure.params};
  final move = applyParamChange(
    taxonomy,
    move: figure.move,
    params: params,
    key: param,
    value: value,
    beatsTouched: false,
    aggressiveBeats: false,
  );
  return _beatsOf(taxonomy, Figure(move: move, params: params));
}

/// A reading from the lessons before it is chosen.
class _Candidate {
  _Candidate({
    required this.figures,
    required this.from,
    this.unstated = const {},
    this.match,
    this.words,
    this.abbreviations = const [],
  });
  final List<Figure> figures;

  /// The lessons whose line or pattern it is.
  final List<_Taught> from;
  final Set<_Key> unstated;

  /// How a pattern reads the line, or null for a line the caller explained.
  final _Match? match;
  final _Spelled? words;
  final List<LearnedWord> abbreviations;

  /// Whether the line lacks a value that the lesson's line states.
  bool get leavesOut => match?.omitted.isNotEmpty ?? false;

  LearnedReading get reading => LearnedReading(
    figures: figures,
    kind: match == null ? LearnedReadingKind.exact : LearnedReadingKind.pattern,
    lessonIds: {
      for (final taught in from) taught.lesson.id,
      for (final word in abbreviations) ...word.lessonIds,
    },
    taught: {for (final (i, _) in figures.indexed) i},
    pieces: match == null ? const [] : words!.describe(match!.pieces),
    unstated: unstated,
  );
}

/// A lesson with its line split into words.
class _Taught {
  _Taught._(this.position, this.lesson, this.figures, this.line, this.beats);

  /// [lesson], or null when its line has no words to know it by, or is longer
  /// than any line that is read.
  static _Taught? of(WordingLesson lesson, {int position = 0}) {
    if (lesson.text.length > maxFreeTextEntryLength) return null;
    final counted = _splitCount(lesson.text);
    final line = _Line.of(counted.text, null);
    if (line.words.isEmpty) return null;
    final figures = [...lesson.figures.map(figureOfLesson)];
    return _Taught._(position, lesson, figures, line, counted.beats);
  }

  /// Whether this is [lesson], whatever its place.
  bool isOf(WordingLesson lesson) =>
      identical(lesson, this.lesson) ||
      lesson.id == this.lesson.id &&
          lesson.text == this.lesson.text &&
          lesson.exactOnly == this.lesson.exactOnly &&
          const ListEquality<Figure>().equals(
            lesson.figures,
            this.lesson.figures,
          );

  /// This lesson at another place, with what has been worked out of it. For
  /// lessons of the same taxonomy only.
  _Taught at(int position) => _Taught._(position, lesson, figures, line, beats)
    .._isUsable = _isUsable
    ..said = said;

  bool? _isUsable;

  /// Whether this version can use the lesson for lines read with [taxonomy].
  bool isUsable(Taxonomy taxonomy) => _isUsable ??=
      figures.isNotEmpty &&
      figures.every((figure) => canBeTaught(figure, taxonomy));

  /// The words that the lesson shows the meaning of, with it, and the steps it
  /// took to find them, once they are known ([_learnWords]).
  ({List<(String, String)> words, int steps})? said;

  /// Where the lesson stands in the order they were taught.
  final int position;
  final WordingLesson lesson;

  /// The lesson's figures without what says where they stood in a dance.
  final List<Figure> figures;

  /// The line without the count at its start or end.
  final _Line line;

  /// That count, or 0.
  final int beats;

  /// [line] with every learned abbreviation spelled out.
  late _SpelledLine spelled;

  /// Where a line of several figures is divided is part of what it says: `alle
  /// left 1, 1/2 hey` is not `alle left 1 1/2, hey`.
  bool get isParted => figures.length > 1;

  /// Whether the two lessons are for one line ([areForSameLine]).
  bool isForSameLine(_Taught other) =>
      other.beats == beats && (other.means(line) || means(other.line));

  /// Whether [other] says what this lesson's line does, word for word.
  bool means(_Line other) => isParted
      ? _deep.equals(line.parted, other.parted)
      : _deep.equals(line.words, other.words);
}

/// The words of a line, alone and with a [_part] wherever punctuation divides
/// it.
class _Line {
  const _Line(this.words, this.parted);

  factory _Line.of(String text, Dialect? dialect) {
    final parted = _wordsOf(text, dialect, parted: true);
    return _Line([...parted.where((word) => word != _part)], parted);
  }

  final List<String> words;
  final List<String> parted;

  _SpelledLine spellOut(Map<String, LearnedWord> learned) =>
      (words: _spellOut(words, learned), parted: _spellOut(parted, learned));
}

typedef _SpelledLine = ({_Spelled words, _Spelled parted});

extension on _SpelledLine {
  bool isLike(_SpelledLine other) =>
      words.isLike(other.words) && parted.isLike(other.parted);

  /// The words that the figures of a lesson are matched with.
  _Spelled forFigures(int figures) => figures > 1 ? parted : words;
}

// -- Words of a line ---------------------------------------------------------

final RegExp _wordRun = RegExp(r"[A-Za-z][A-Za-z&/']*");
final RegExp _joinedLetters = RegExp(r'(?<=[a-z])-(?=[a-z])');
final RegExp _spaces = RegExp(r'\s+');
final RegExp _digit = RegExp(r'\d');
final RegExp _letters = RegExp('[a-z]+');
const String _edgePunctuation = '.,;:!?()[]"';

/// The punctuation that divides a line.
const String _dividing = '.,;:!?()[]';

/// A word that is only a count in brackets.
final RegExp _countWord = RegExp(r'^[(\[](\d+)[)\]][.,;:]*$');

/// A count that leads a line, as free-text entry reads one, but for a single
/// digit: `2 hand turn` and `4 in line` are no counts. Nor is the first of a
/// range of bars (`13 - 16 zork`).
final RegExp _leadingCount = RegExp(
  r'^(?:[(\[]\s*(\d{1,2})(?:\s*beats?)?\s*[)\]]\s*'
  r'|(\d{1,2})\s*beats?\s+|([1-9]\d)\s+(?!bars?\b|[-–—]\s*\d))(?=\S)',
  caseSensitive: false,
);
final RegExp _trailingCount = RegExp(
  r'(?:[(\[]\s*(\d{1,2})(?:\s*beats?)?\s*[)\]]|\s(\d{1,2})\s*beats?)[\s.]*$',
  caseSensitive: false,
);

/// A count in brackets, or one that says it is of beats.
final RegExp _anyCount = RegExp(
  r'[(\[]\s*\d{1,2}(?:\s*beats?)?\s*[)\]]|\d\s*beats?\b',
  caseSensitive: false,
);

/// What stands in a line's words for punctuation that divides it.
const String _part = ',';

/// [line] as the words lessons are matched by: scrubbed as an import is, role
/// words canonical, lowercase, punctuation at a word's edges and the parser's
/// own fillers dropped, and `right-hand` read as two words. A count in brackets
/// keeps them (`(4)`), as it is no value of a figure. With [parted], a [_part]
/// stands between two words that punctuation other than a quote divides.
List<String> _wordsOf(String line, Dialect? dialect, {bool parted = false}) {
  final words = <String>[];
  var divided = false;
  for (final raw
      in scrubFigureText(
            dialect == null ? line : canonicalizeText(line, dialect),
          )
          .toLowerCase()
          .replaceAll('½', ' 1/2')
          .replaceAll('¼', ' 1/4')
          .replaceAll('¾', ' 3/4')
          .replaceAll(_joinedLetters, ' ')
          .split(_spaces)) {
    final word = _bareWord(raw);
    final isCount = word.startsWith('(');
    final at = isCount ? 0 : raw.indexOf(word);
    bool divides(String edge) => edge.split('').any(_dividing.contains);
    divided |= !isCount && divides(raw.substring(0, at));
    if (word.isNotEmpty && !fillerWords.contains(word)) {
      // A count in brackets divides a line by itself.
      if (parted && divided && !isCount && words.isNotEmpty) {
        if (!words.last.startsWith('(')) words.add(_part);
      }
      divided = false;
      words.add(word == '&' ? 'and' : word);
    }
    divided |= !isCount && divides(raw.substring(at + word.length));
  }
  return words;
}

/// [raw] without the punctuation at its edges, which may leave nothing.
String _bareWord(String raw) {
  final count = _countWord.firstMatch(raw);
  if (count != null) return '(${count[1]})';
  var start = 0;
  var end = raw.length;
  while (start < end &&
      _edgePunctuation.contains(raw[start]) &&
      !(raw[start] == '.' &&
          start + 1 < end &&
          _digit.hasMatch(raw[start + 1]))) {
    start++;
  }
  while (end > start && _edgePunctuation.contains(raw[end - 1])) {
    end--;
  }
  return raw.substring(start, end);
}

/// Whether [line] has the count [beats] at its start or end.
bool lineHasCount(String line, int beats) {
  final (:text, beats: count) = _splitCount(line);
  // One at each end leaves the first in the text.
  return count == beats || count != 0 && _splitCount(text).beats == beats;
}

/// [line], which was kept with the count [beats] (0 for none), with that count
/// in it: at its end, or in front of a line with another count, since that is
/// where an import takes one off such a line (`(8) zork the wibble (12) swing`).
String lineWithCount(String line, int beats) =>
    beats == 0 || lineHasCount(line, beats)
    ? line
    : _anyCount.hasMatch(line)
    ? '($beats) $line'
    : '$line ($beats)';

/// [line] and the count at its end or start, or 0 for none. Another count stays
/// in the line, where no value is read from it, unless it is the same one again
/// (`(8) circle left (8)`).
({String text, int beats}) _splitCount(String line) {
  final text = line.trim();
  for (final pattern in [_trailingCount, _leadingCount]) {
    final match = pattern.firstMatch(text);
    if (match == null) continue;
    final digits = [
      for (var i = 1; i <= match.groupCount; i++) ?match[i],
    ].single;
    final beats = int.parse(digits);
    final rest = text.replaceRange(match.start, match.end, '').trim();
    if (beats == 0) continue;
    final again = _splitCount(rest);
    return again.beats == beats ? again : (text: rest, beats: beats);
  }
  return (text: text, beats: 0);
}

/// A line that ends in a remark in brackets, without it, and the remark.
({String before, String remark})? _splitRemark(String line) {
  var end = line.length;
  while (end > 0 && (line[end - 1] == '.' || line[end - 1].trim().isEmpty)) {
    end--;
  }
  if (end == 0 || line[end - 1] != ')') return null;
  final open = line.lastIndexOf('(', end - 1);
  if (open < 0) return null;
  final before = line.substring(0, open).trim();
  final remark = line.substring(open + 1, end - 1).trim();
  return remark.isEmpty || remark.contains(')')
      ? null
      : (before: before, remark: remark);
}

/// [_splitRemark] of [line] where the remark isn't an amount, with the amounts that
/// the line may have after it left where they were.
({String before, String remark})? _remarkOf(String line) {
  // `zork (smile) 12 beats`, the one count that isn't in brackets.
  final count = _trailingCount.firstMatch(line);
  if (count?[2] case final beats?) {
    final split = _remarkOf(line.substring(0, count!.start));
    return split == null
        ? null
        : (before: '${split.before} ($beats)', remark: split.remark);
  }
  final split = _splitRemark(line);
  if (split == null || split.before.isEmpty) return null;
  if (!_isAmount(split.remark)) return split;
  final before = _remarkOf(split.before);
  return before == null
      ? null
      : (before: '${before.before} (${split.remark})', remark: before.remark);
}

/// Whether [remark] has a count, or says how much or how often a figure is danced:
/// `8 beats`, `left 1 1/2`, `go twice`, `all the way around`. That is part of what
/// the line means, so a line isn't read without it. Whatever may be one is taken
/// for one, since asking loses nothing.
bool _isAmount(String remark) {
  final words = [
    for (final word in remark.toLowerCase().split(_betweenWords))
      if (word.isNotEmpty) word,
  ];
  bool numbersDancer(int i) =>
      i + 1 < words.length && _dancerWord.hasMatch(words[i + 1]);
  return words.join(' ').contains('all the way') ||
      words.indexed.any(
        (word) =>
            _amountWord.hasMatch(word.$2) ||
            _numberWord.hasMatch(word.$2) && !numbersDancer(word.$1),
      ) ||
      words.every(
        (word) => _amountUnit.hasMatch(word) || _amountFiller.contains(word),
      );
}

final RegExp _betweenWords = RegExp(r'[^\p{L}\p{N}]+', unicode: true);

/// A number in figures, with a word run into it (`12beats`, `x2`) but not a
/// dancer's (`2nd`, `1s`, `n2`), or another word that is an amount wherever it is.
final RegExp _amountWord = RegExp(
  r'^(?:x?\p{N}+(?!\p{N}|(?:st|nd|rd|th|s)$).*|half|halves|halfway|full|whole'
  r'|(?:quarter|eighth|beat|count|place|time)s?|thirds|fourths'
  r'|once|twice|thrice)$',
  unicode: true,
);

/// A number in words, which may be a dancer's too (`third neighbor`).
final RegExp _numberWord = RegExp(
  r'^(?:one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve'
  r'|sixteen|third|fourth)$',
);

final RegExp _dancerWord = RegExp(
  r'^(?:(?:neighbou?r|partner|shadow|corner|couple|lark|robin|gent|role\d)s?'
  r'|lad(?:y|ies)|wom[ae]n|m[ae]n)$',
);

/// Words that are an amount only with nothing else beside them.
final RegExp _amountUnit = RegExp(
  r'^(?:\p{N}+(?:st|nd|rd|th)|x|(?:bar|wall|degree|measure|change|turn|step)s?'
  r'|(?:revolution|rotation)s?|pass(?:es)?|cts?)$',
  unicode: true,
);

/// Other words that an amount may have, or be: `all the way around`.
const Set<String> _amountFiller = {
  ...{'a', 'an', 'and', 'of', 'the', 'all', 'way', 'around', 'round'},
  ...{'about', 'almost', 'just', 'nearly', 'only', 'more', 'in', 'for'},
  ...{'or', 'to', 'per', 'each', 'total', 'repeat', 'through', 'circle'},
};

/// [line] without the words in brackets that end it, or null where it has none.
/// They are a remark, which can change what the rest means: `(no balance)`.
String? withoutRemark(String line) => _remarkOf(line)?.before;

/// The words in brackets that end [line], or null.
String? remarkOf(String line) => _remarkOf(line)?.remark;

/// [figures] with [note] added to the last one's.
List<Figure> _withNote(List<Figure> figures, String note) => [
  ...figures.take(figures.length - 1),
  figures.last.copyWith(
    note: switch (figures.last.note?.trim()) {
      null || '' => note,
      final own => '$own; $note',
    },
  ),
];

Figure _withoutNote(Figure figure) => Figure(
  schemaVersion: figure.schemaVersion,
  move: figure.move,
  params: figure.params,
  progression: figure.progression,
  customOrigin: figure.customOrigin,
  assumedSubject: figure.assumedSubject,
  walkthroughOverride: figure.walkthroughOverride,
  wordingOverride: figure.wordingOverride,
);

/// What [lesson] says of its line without the remark that ends it: the same
/// figures without that note. Null where the note isn't just that remark, so that
/// the caller may have taken the remark to say something of the figure, and for a
/// lesson that is for its own line only.
WordingLesson? _lessonWithoutRemark(WordingLesson lesson) {
  final split = _remarkOf(lesson.text);
  final note = lesson.figures.lastOrNull?.note;
  if (split == null || note == null || lesson.exactOnly) return null;
  List<String> words(String text) => _Line.of(text, Dialect.canonical).words;
  if (!const ListEquality<String>().equals(words(note), words(split.remark))) {
    return null;
  }
  return WordingLesson(
    id: lesson.id,
    text: split.before,
    figures: [
      ...lesson.figures.take(lesson.figures.length - 1),
      _withoutNote(lesson.figures.last),
    ],
  );
}

/// A line with the caller's abbreviations spelled out, and which typed word
/// each of its words came from.
class _Spelled {
  _Spelled(this.typed, this.words, this._from);
  final List<String> typed;
  final List<String> words;
  final List<int> _from;

  /// Whether [other], of the same line, spells it out the same.
  bool isLike(_Spelled other) =>
      const ListEquality<String>().equals(words, other.words) &&
      const ListEquality<int>().equals(_from, other._from);

  late final Set<String> _all = words.toSet();

  bool holdsAll(Iterable<String> others) => others.every(_all.contains);

  List<LearnedPiece> describe(
    List<_Piece> pieces, {
    List<_Piece> names = const [],
  }) => [
    for (final piece in pieces.sortedBy<num>((p) => p.start))
      if (Iterable<int>.generate(
            piece.end - piece.start,
            (n) => piece.start + n,
          ).where((i) => words[i] != _part).toList()
          case final said when said.isNotEmpty)
        () {
          final from = {for (final i in said) _from[i]}.toList()..sort();
          final typedWords = [for (final i in from) typed[i]].join(' ');
          final spelledWords = [for (final i in said) words[i]].join(' ');
          return LearnedPiece(
            typedWords,
            figure:
                piece.key?.figure ??
                (names.contains(piece) ? piece.value! as int : 0),
            param: piece.key?.param,
            value: piece.key == null ? null : piece.value,
            isName: names.contains(piece),
            spelledOut: typedWords == spelledWords ? null : spelledWords,
          );
        }(),
  ];
}

_Spelled _spellOut(List<String> typed, Map<String, LearnedWord> learned) {
  final words = <String>[];
  final from = <int>[];
  for (var i = 0; i < typed.length; i++) {
    for (final word in learned[typed[i]]?.meaning.split(' ') ?? [typed[i]]) {
      words.add(word);
      from.add(i);
    }
  }
  return _Spelled(typed, words, from);
}

// -- What the app already knows ----------------------------------------------

/// Every phrase that names dancers, to the set it names. The words are the
/// parser's own ([dancerWords], [seriesDancerPhrases], [contradbDancerVocab]).
final Map<String, String> _dancerPhrases = {
  for (final MapEntry(:key, :value) in contradbDancerVocab.entries)
    scrubFigureText(key).toLowerCase(): value,
  ...dancerWords,
  for (final MapEntry(:key, :value) in seriesDancerPhrases()) key: value,
  'new neighbor': 'nextNeighbors',
  'new neighbors': 'nextNeighbors',
  '1s': 'ones',
  '2s': 'twos',
  '3s': 'threes',
  '4s': 'fours',
};

const Map<String, String> _sideWords = {
  'right': 'right',
  'left': 'left',
  'r': 'right',
  'l': 'left',
};

/// The side words that could as well be a role's initial.
const Set<String> _loneSide = {'r', 'l'};

const Map<String, String> _spinWords = {
  'clockwise': 'clockwise',
  'cw': 'clockwise',
  'counterclockwise': 'counterclockwise',
  'counter clockwise': 'counterclockwise',
  'ccw': 'counterclockwise',
};

const Map<String, double> _amountWords = {
  '1/4': 0.25,
  '1/2': 0.5,
  '3/4': 0.75,
  'quarter': 0.25,
  'half': 0.5,
  'halfway': 0.5,
  'half way': 0.5,
  'full': 1,
  'all way': 1,
  'once': 1,
  'twice': 2,
};

final Map<double, String> _fractionNames = {
  0.25: 'quarter',
  0.5: 'half',
  0.75: 'threeQuarter',
  1: 'full',
};

final RegExp _number = RegExp(r'^(\d?\.\d+|\d(?:\.\d+)?)x?$');
final RegExp _mixedNumber = RegExp(r'^(\d)-(\d/\d)$');
final RegExp _camelBreak = RegExp(r'(?<=[a-z0-9])(?=[A-Z])|_');

/// `lessThanHalf` → `less than half`.
String _asWords(String token) =>
    token.replaceAll(_camelBreak, ' ').toLowerCase();

/// The turn amounts [words] state at [at]: `1 1/2`, `1-1/2`, `1.5`, `1x`,
/// `once and half` (`a` is a filler). A number is `whole` when it could count
/// places too. A bare `8` or more is no amount: it is as likely a count.
Iterable<({int length, double turns, bool whole})> _amountsAt(
  List<String> words,
  int at,
) sync* {
  final word = words[at];
  String after(int n) => at + n < words.length ? words[at + n] : '';
  for (final (n, name) in [word, '$word ${after(1)}'].indexed) {
    final named = _amountWords[name];
    if (named != null) yield (length: n + 1, turns: named, whole: false);
  }
  final mixed = _mixedNumber.firstMatch(word);
  if (mixed != null) {
    final part = _amountWords[mixed[2]];
    if (part != null) {
      yield (length: 1, turns: int.parse(mixed[1]!) + part, whole: false);
    }
  }
  final number = _number.firstMatch(word);
  final turns = number == null
      ? const {'once': 1.0, 'twice': 2.0}[word]
      : double.parse(number[1]!);
  if (turns == null) return;
  final bridged = after(1) == 'and' ? 1 : 0;
  final next = after(1 + bridged);
  final part = next.contains('/') || bridged == 1 ? _amountWords[next] : null;
  if (part != null && part < 1) {
    yield (length: 2 + bridged, turns: turns + part, whole: false);
    return;
  }
  if (number == null) return;
  final whole = int.tryParse(word) != null;
  if (whole && turns >= 8 && !_placeUnits.contains(after(1))) return;
  yield (length: 1, turns: turns, whole: whole);
}

const Set<String> _placeUnits = {'place', 'places'};

/// The app's own words for the moves and values of one taxonomy.
class _Vocabulary {
  _Vocabulary(this.taxonomy);

  final Taxonomy taxonomy;
  final Map<(String, ParamSpec), Map<String, Object>> _phrases = {};

  final Map<(Figure, String), Set<int>> _beatsWithOthers = {};

  /// The usual beats of [figure] with each value that [param] can have. Asked of
  /// the same figures by many lines, and slow to work out.
  Set<int> beatsWithOthers(Figure figure, String param, ParamSpec spec) {
    final usual = _withUsualBeats(taxonomy, figure);
    // Enough for the figures of many lines, and never more than a few hundred kB.
    if (_beatsWithOthers.length > 2000) _beatsWithOthers.clear();
    return _beatsWithOthers[(usual, param)] ??= {
      for (final value in paramDomain(spec) ?? const <Object>{})
        _beatsWith(taxonomy, usual, param, value),
    };
  }

  /// Every word of a move's or an alias's name.
  late final Set<String> nameWords = {
    for (final id in [...taxonomy.moves.keys, ...taxonomy.aliases.keys])
      for (final name in namesOf(id)) ...name,
  };

  /// Whether the app already gives [word] a meaning, so no lesson may give it
  /// another in every line.
  bool knows(String word) =>
      nameWords.contains(word) ||
      _dancerPhrases.containsKey(word) ||
      _sideWords.containsKey(word) ||
      _spinWords.containsKey(word) ||
      _amountWords.containsKey(word) ||
      _plainWords.contains(word) ||
      !_startsWithLetter.hasMatch(word);

  /// The names of the move [id], each as words, longest first.
  List<List<String>> namesOf(String id) {
    final target = taxonomy.resolve(id)?.id;
    final alias = taxonomy.aliases[id];
    final names = <String>{
      if (alias != null) ...[alias.displayName, ...alias.searchKeywords],
      if (taxonomy.moves[target] case final move?) ...[
        move.displayName,
        ...move.searchKeywords,
      ],
      for (final other in taxonomy.aliases.values)
        if (other.targetMove == target) other.displayName,
    };
    return [
      for (final name in names)
        if (_wordsOf(name, null) case final words when words.isNotEmpty) words,
    ]..sort((a, b) => b.length.compareTo(a.length));
  }

  /// The phrases that state a value of [spec] by name, to the value.
  Map<String, Object> _phrasesOf(String param, ParamSpec spec) =>
      _phrases[(param, spec)] ??= switch (spec.kind) {
        ParamKind.dancerSet || ParamKind.dancerPair => {
          for (final MapEntry(:key, :value) in _dancerPhrases.entries)
            if ((spec.choices ?? ParamVocab.dancerSets).contains(value))
              key: value,
        },
        ParamKind.dancerList => {
          for (final MapEntry(:key, :value) in _dancerPhrases.entries)
            if ((spec.choices ?? ParamVocab.dancerSets).contains(value))
              key: [value],
        },
        ParamKind.handedness || ParamKind.shoulder => {..._sideWords},
        ParamKind.spinDirection => {..._spinWords},
        ParamKind.choice || ParamKind.direction => {
          for (final value in spec.choices ?? ParamVocab.directions)
            if (value != ParamVocab.unspecified) ...{
              _asWords(value): value,
              ?displayDirectionPhrases[value]: value,
              if (_sideWords[value] == value) value[0]: value,
              for (final MapEntry(key: turns, value: name)
                  in _fractionNames.entries)
                if (name == value)
                  for (final word in _amountWords.entries)
                    if (word.value == turns) word.key: value,
            },
        },
        ParamKind.flag => {_asWords(param): true},
        _ => const {},
      };

  /// The phrases that name [value] of [spec], for finding what a caller
  /// abbreviated.
  Iterable<String> namesOfValue(String param, ParamSpec spec, Object? value) =>
      _phrasesOf(param, spec).entries
          .where((entry) => _deep.equals(entry.value, value))
          .map((entry) => entry.key);

  /// Whether the [words] from [start] to [end] are part of a longer name of a
  /// value: in `new neighbor` the neighbor is another one.
  bool isCutShort(
    String param,
    ParamSpec spec,
    List<String> words,
    int start,
    int end,
  ) => Iterable<int>.generate(start + 1).any(
    (at) => valuesAt(
      param,
      spec,
      words,
      at,
    ).any((v) => at + v.length >= end && v.length > end - start),
  );

  /// Everything the app has a word for: the moves' names and their words, the
  /// dancers, and the values of the moves' parameters.
  late final Set<String> _everyPhrase = {
    for (final id in [...taxonomy.moves.keys, ...taxonomy.aliases.keys])
      for (final name in namesOf(id)) ...[name.join(' '), ...name],
    ..._dancerPhrases.keys,
    for (final move in taxonomy.moves.values)
      for (final MapEntry(:key, :value) in move.params.entries)
        ..._phrasesOf(key, value).keys,
  };

  /// Whether [word] would do for something the app has a word for other than
  /// [meaning].
  bool isAmbiguous(String word, String meaning) => _everyPhrase.any(
    (phrase) =>
        _abbreviates(word, phrase) &&
        (_dancerPhrases[phrase] ?? phrase) !=
            (_dancerPhrases[meaning] ?? meaning),
  );

  /// The values of [spec] that [words] state at [at].
  List<_ValueAt> valuesAt(
    String param,
    ParamSpec spec,
    List<String> words,
    int at,
  ) {
    final values = <_ValueAt>[];
    void add(int length, Object value, String style) {
      if (spec.validate(value)) {
        values.add((length: length, value: value, style: style));
      }
    }

    final phrases = _phrasesOf(param, spec);
    if (phrases.isNotEmpty) {
      for (var length = 4; length > 0; length--) {
        if (at + length > words.length) continue;
        final value = phrases[words.sublist(at, at + length).join(' ')];
        if (value != null) add(length, value, '');
      }
      return values;
    }
    for (final amount in _amountsAt(words, at)) {
      switch (spec.kind) {
        case ParamKind.rotation:
          add(amount.length, amount.turns, '');
        case ParamKind.fraction:
          final name = _fractionNames[amount.turns];
          if (name != null) add(amount.length, name, '');
        case ParamKind.places:
          final quarters = amount.turns * 4;
          if (amount.whole &&
              at + 1 < words.length &&
              _placeUnits.contains(words[at + 1])) {
            add(2, amount.turns.round(), 'places');
          } else if (amount.whole && amount.turns > 1) {
            // Three or more can only be places, `1` is once around, and `2`
            // may be either.
            final places = amount.turns.round();
            add(1, places, places == 2 ? 'two' : 'number');
          } else if (quarters == quarters.roundToDouble()) {
            add(amount.length, quarters.round(), 'turns');
          }
        case ParamKind.number:
          if (amount.whole) add(1, amount.turns.round(), '');
        default:
          break;
      }
    }
    return values;
  }
}

final RegExp _startsWithLetter = RegExp('^[a-z]');

/// A range of bars, as a line may start with.
final RegExp _bars = RegExp(r'^\d+[-–—]\d+$');

/// A word between figures or their options, a count or punctuation, that nobody
/// asks the meaning of.
final RegExp _saysNothing = RegExp('^(?:and|then|$_part|\\(\\d+\\))\$');

/// Ordinary words a caller writes in full, which are never taken for an
/// abbreviation (`for` of `forward`, `ac` would be one of `across`).
const Set<String> _plainWords = {
  'and', 'then', 'to', 'for', 'from', 'in', 'on', 'at', 'by', 'of', 'off', //
  'with', 'into', 'out', 'up', 'down', 'as', 'is', 'it', 'no', 'not', 'new',
  'or', 'so', 'who', 'while', 'end', 'start', 'pass', 'face', 'go', 'be',
};

// -- Learning words ----------------------------------------------------------

/// The unknown words of [taught] that abbreviate what their figures say.
///
/// A word is learned for every line only on evidence that does not depend on
/// chance: it has to abbreviate exactly one thing the figure says and the rest
/// of the line does not, be unknown to the app, and mean the same in every
/// lesson that shows what it means. A single letter is never learned, nor are
/// two that would do for something else the app has a word for (`ch` for
/// `chain`, `chase`): what such a word means in one line says little about the
/// next. Nor is a word for a role, where `lds` is short for the leads to one
/// caller and for the ladies to another. Those are left to the patterns of the
/// lessons that use them.
Map<String, LearnedWord> _learnWords(
  List<_Taught> taught,
  _Vocabulary vocabulary,
  _Work work,
) {
  final meanings = <String, Map<String, List<String>>>{};
  final general = <String>{};
  // In the order they were taught, for the lists of lessons.
  for (final item in taught.reversed) {
    if (work.isSpent) return const {};
    final before = work.left;
    final said = item.said ??= (
      words: _wordsSaid(item, vocabulary, work),
      steps: before - work.left,
    );
    work.left = before - said.steps;
    for (final (word, meaning) in said.words) {
      ((meanings[word] ??= {})[meaning] ??= []).add(item.lesson.id);
      if (!item.lesson.exactOnly) general.add(word);
    }
  }
  if (work.isSpent) return const {};
  return {
    for (final MapEntry(key: word, value: byMeaning) in meanings.entries)
      if (general.contains(word) &&
          byMeaning.length == 1 &&
          (word.length > 2 ||
              !vocabulary.isAmbiguous(word, byMeaning.keys.single)))
        word: LearnedWord(
          word,
          byMeaning.keys.single,
          List.unmodifiable(byMeaning.values.single),
        ),
  };
}

/// The words of [item] that it shows the meaning of, with it.
List<(String, String)> _wordsSaid(
  _Taught item,
  _Vocabulary vocabulary,
  _Work work,
) {
  final words = item.line.words;
  final alignment = _Alignment.of(words, item.figures, vocabulary, work);
  if (alignment == null) return const [];
  final said = <(String, String)>[];
  for (var i = 0; i < words.length; i++) {
    final word = words[i];
    if (word.length < 2 || alignment.covered(i) || vocabulary.knows(word)) {
      continue;
    }
    final meaning = _onlyMeaning({
      for (final phrase in alignment.unsaid(vocabulary))
        if (_abbreviates(word, phrase)) phrase,
    });
    if (meaning == null ||
        // The robin of a mad robin too.
        _role.hasMatch(legacyRoleSynonyms[meaning] ?? meaning)) {
      continue;
    }
    said.add((word, meaning));
  }
  return said;
}

/// The one meaning of [phrases], reading the singular and plural of a dancer
/// as one, or null when there are several or none.
String? _onlyMeaning(Set<String> phrases) {
  if (phrases.isEmpty) return null;
  final sets = {for (final phrase in phrases) _dancerPhrases[phrase] ?? phrase};
  if (sets.length != 1) return null;
  final meaning = sets.single;
  return phrases.contains(meaning) ? meaning : _asWords(meaning);
}

/// Whether [word] is short for [phrase]: its letters in order in a single
/// word that starts with the first of them (`nbr`, `alle`, `thru`), or
/// the first letters of every word but `and` (`dsd`, `llfb`).
bool _abbreviates(String word, String phrase) {
  final words = phrase.split(' ');
  if (words.length == 1) {
    if (word.length >= phrase.length || word[0] != phrase[0]) return false;
    var at = 0;
    for (var i = 0; i < phrase.length && at < word.length; i++) {
      if (phrase[i] == word[at]) at++;
    }
    return at == word.length;
  }
  return word.length > 1 &&
      word == words.where((w) => w != 'and').map((w) => w[0]).join();
}

final RegExp _role = RegExp('role[12]', caseSensitive: false);

// -- Aligning a lesson -------------------------------------------------------

/// A stretch of a line and what it states: a value of [key], or the figure's
/// name or other words when that is null.
class _Piece {
  const _Piece(this.start, this.end, {this.key, this.value, this.style = ''});
  final int start;
  final int end;
  final _Key? key;
  final Object? value;
  final String style;
}

/// Which words of a lesson's line state which values of its figures.
class _Alignment {
  _Alignment._(this.words, this.figures, this.values, this.names, this.stated);

  final List<String> words;
  final List<Figure> figures;

  /// The meaning of every parameter of every figure, stated or not.
  final Map<_Key, Object?> values;

  /// The stretches that name the figures' moves.
  final List<_Piece> names;

  /// The stretches that state a value, at most one for each parameter.
  final List<_Piece> stated;

  /// Parameters whose words the lesson alone does not settle, each with the
  /// others of the same value that the words could state instead or as well.
  final Map<_Key, Set<_Key>> doubtful = {};

  /// The parameters that name dancers other than everyone, where the line does
  /// not say which.
  final Set<_Key> unsaidDancers = {};

  /// The figures' notes and texts that hold a word the line does not.
  final List<_Key> unsaidText = [];

  /// For each parameter the line states, those it does not whose values may
  /// follow from it, and so may be others in another line.
  final Map<_Key, Set<_Key>> ties = {};

  /// Whether the names of the figures' moves, as far as the line has them, come
  /// in the order the figures are danced in.
  bool get isInOrder => names.isSorted((a, b) => a.start.compareTo(b.start));

  bool covered(int i) =>
      names.followedBy(stated).any((p) => p.start <= i && i < p.end);

  /// Aligns [words] with [figures], or null when there is nothing to align or
  /// the work would exceed its bound.
  static _Alignment? of(
    List<String> words,
    List<Figure> figures,
    _Vocabulary vocabulary, [
    _Work? work,
  ]) {
    if (words.length > maxLearnedWords ||
        figures.length > _maxPatternFigures ||
        (work?.isSpent ?? false)) {
      return null;
    }
    final taxonomy = vocabulary.taxonomy;
    final values = <_Key, Object?>{};
    final specs = <_Key, ParamSpec>{};
    final names = <_Piece>[];
    for (var f = 0; f < figures.length; f++) {
      final figure = figures[f];
      final def = taxonomy.resolve(figure.move);
      // Wording written for the taught figure would be wrong for another. A
      // container is no move of the taxonomy.
      if (def == null ||
          figure.isCustom ||
          figure.wordingOverride != null ||
          figure.walkthroughOverride != null) {
        return null;
      }
      final effective = taxonomy.effectiveParams(figure);
      for (final MapEntry(key: param, value: spec) in def.params.entries) {
        if (spec.kind == ParamKind.beats || spec.kind == ParamKind.text) {
          continue;
        }
        final key = (figure: f, param: param);
        values[key] = effective[param];
        specs[key] = spec;
      }
      final name = _findName(
        words,
        vocabulary.namesOf(figure.move),
        names,
        figure: f,
        states: (at) sync* {
          for (final MapEntry(:key, value: spec) in specs.entries) {
            if (key.figure != f) continue;
            for (final v in vocabulary.valuesAt(key.param, spec, words, at)) {
              if (_deep.equals(v.value, values[key])) yield v.length;
            }
          }
        },
      );
      if (name != null) names.add(name);
    }

    bool usual(_Key key) => _deep.equals(
      values[key],
      taxonomy.defaultParamValue(figures[key.figure].move, key.param),
    );
    bool named(int i) => names.any((p) => p.start <= i && i < p.end);
    final options = List.generate(words.length, (at) {
      if (named(at)) return const <_Piece>[];
      return [
        for (final MapEntry(:key, value: spec) in specs.entries)
          for (final v in vocabulary.valuesAt(key.param, spec, words, at))
            if (_deep.equals(v.value, values[key]) &&
                !Iterable<int>.generate(v.length, (n) => at + n).any(named) &&
                // `swing in the middle` does not say that a swing ends facing
                // in, as it does anyway.
                !(usual(key) &&
                    words
                        .sublist(at, at + v.length)
                        .every(_plainWords.contains)))
              _Piece(
                at,
                at + v.length,
                key: key,
                value: v.value,
                style: v.style,
              ),
      ];
    });

    // How many of the words from each on could state a value at all.
    final statable = List.filled(words.length + 1, 0);
    for (var at = words.length - 1; at >= 0; at--) {
      final could = options
          .take(at + 1)
          .flattened
          .any((p) => p.start <= at && at < p.end);
      statable[at] = statable[at + 1] + (could ? 1 : 0);
    }
    // The most words covered, and of those that cover as many the first: earlier
    // figures and parameters before later ones.
    var best = <_Piece>[];
    var bestCovered = 0;
    var steps = 0;
    final chosen = <_Piece>[];
    void place(int at) {
      if (++steps > _maxSteps) return;
      final covered = chosen.map((p) => p.end - p.start).sum;
      if (covered + statable[at] <= bestCovered) return;
      if (at >= words.length) {
        best = [...chosen];
        bestCovered = covered;
        return;
      }
      for (final piece in options[at]) {
        // A line tells its figures in order.
        if (chosen.any(
          (p) => p.key == piece.key || p.key!.figure > piece.key!.figure,
        )) {
          continue;
        }
        chosen.add(piece);
        place(piece.end);
        chosen.removeLast();
      }
      place(at + 1);
    }

    place(0);
    work?.left -= steps + words.length;
    if (steps > _maxSteps) return null;
    final result = _Alignment._(words, figures, values, names, best);
    // A figure's own text that repeats a value (`larks in front`) would no
    // longer be true with another.
    final quoted = <String>{};
    for (final (f, figure) in figures.indexed) {
      for (final (param, text) in [
        ('note', figure.note),
        for (final MapEntry(key: param, value: spec)
            in taxonomy.resolve(figure.move)!.params.entries)
          if (spec.kind == ParamKind.text) (param, figure.params[param]),
      ]) {
        if (text is! String) continue;
        final said = _wordsOf(text, null);
        quoted.addAll(said);
        if (!said.every(words.contains)) {
          result.unsaidText.add((figure: f, param: param));
        }
      }
    }
    bool isGeneral(_Key key) {
      final value = values[key];
      final one = value is List && value.length == 1 ? value.single : value;
      return const [null, ParamVocab.unspecified, 'everyone'].contains(one);
    }

    bool unsaid(_Key key) => !isGeneral(key) && !best.any((p) => p.key == key);

    // A lone `R` is the right hand or the robins. When the line does not name
    // the role some other way, the lesson does not show which.
    final roleUnsaid = values.keys.any(
      (key) => unsaid(key) && _role.hasMatch('${values[key]}'),
    );
    bool isDancers(_Key key) =>
        _kindOf(key.param, specs[key]!) == _Kind.dancers;
    // A value that the figure has and the line does not say may be this line's
    // own, or follow from what it does say: the hand a wave is held by follows
    // from the turn that ends in it. Not so one that the editor fills in by
    // itself from those stated, as it would for others.
    final untold = {
      for (final (f, figure) in figures.indexed)
        if (_filledIn(
              taxonomy,
              figure.move,
              best.where((p) => p.key!.figure == f),
            )
            case final filled)
          for (final key in specs.keys)
            if (key.figure == f &&
                unsaid(key) &&
                // Told by the text that goes with it ([unsaidText]).
                values[key] != balanceFormationCustom &&
                !_deep.equals(filled[key.param], values[key]))
              key,
    };
    // Who else is in the figure may depend on who is named, though it is the
    // usual one: a square through is not with the same dancer twice.
    final others = result.unsaidDancers
      ..addAll(specs.keys.where((key) => isDancers(key) && unsaid(key)));
    // A position the dancers are in, such as a wave, has no beats of its own
    // and follows from the figures beside it, its usual values too.
    final positions = {
      for (final key in specs.keys)
        if (figures[key.figure] case final figure
            when unsaid(key) &&
                _isWhoOrWhichSide(key.param, specs[key]!) &&
                canonicalBeatsFor(taxonomy, figure.move, figure.params) == 0)
          key,
    };
    for (final piece in best) {
      // Another parameter with the same value may be what the words are for, or
      // follow from it: `partner right shoulder and swing` is both figures'
      // partner.
      final rivals = {
        for (final other in options[piece.start])
          if (other.key != piece.key &&
              other.end == piece.end &&
              !best.any((p) => p.key == other.key))
            other.key!,
      };
      // The words may be the other way round when another parameter of the
      // figure has the same value: in `face down, lead down` the order does not
      // show which is which.
      final isShared = options[piece.start].any(
        (other) =>
            other.key != piece.key &&
            other.key!.figure == piece.key!.figure &&
            other.end == piece.end,
      );
      // The same value stated once more, in words that no figure accounts for:
      // `circle left to partner, partner swing` does not show which of the two
      // is whom to swing.
      final isRepeated = options.flattened.any(
        (other) =>
            other.key == piece.key &&
            other.start != piece.start &&
            !best.any((p) => p.start < other.end && other.start < p.end),
      );
      final ties = {
        ...untold,
        if (isDancers(piece.key!)) ...others,
        ...positions.where((key) => key.figure != piece.key!.figure),
      };
      if (ties.isNotEmpty) result.ties[piece.key!] = ties;
      if (rivals.isNotEmpty ||
          isShared ||
          isRepeated ||
          (roleUnsaid && _loneSide.contains(words[piece.start])) ||
          words.sublist(piece.start, piece.end).any(quoted.contains)) {
        result.doubtful[piece.key!] = rivals;
      }
    }
    return result;
  }

  /// The parameters the figure editor gives [move] when the values of [stated]
  /// are picked in it.
  static Map<String, Object?> _filledIn(
    Taxonomy taxonomy,
    String move,
    Iterable<_Piece> stated,
  ) {
    final params = taxonomy.entryParams(move);
    var picked = move;
    for (final piece in stated) {
      picked = applyParamChange(
        taxonomy,
        move: picked,
        params: params,
        key: piece.key!.param,
        value: piece.value,
        beatsTouched: false,
        aggressiveBeats: false,
      );
    }
    return taxonomy.effectiveParams(Figure(move: picked, params: params));
  }

  /// What the figures say that no word of the line does: the names of the
  /// values left over, and the words of a move's name when the line has none.
  Iterable<String> unsaid(_Vocabulary vocabulary) sync* {
    for (var f = 0; f < figures.length; f++) {
      final def = vocabulary.taxonomy.resolve(figures[f].move)!;
      for (final MapEntry(key: param, value: spec) in def.params.entries) {
        final key = (figure: f, param: param);
        final value = values[key];
        if (value == null ||
            value == ParamVocab.unspecified ||
            stated.any((p) => p.key == key)) {
          continue;
        }
        yield* vocabulary.namesOfValue(param, spec, value);
      }
      if (names.any((p) => p.key == null && p.value == f)) continue;
      for (final name in vocabulary.namesOf(figures[f].move)) {
        yield name.join(' ');
        for (final word in name) {
          if (!words.contains(word)) yield word;
        }
      }
    }
  }

  /// Where [words] name [figure]'s move: by its longest name there, unless a
  /// shorter one leaves only words that state the figure's own values. `cast
  /// down` is a name of the cast, but its `down` is the direction too, and one
  /// the caller may change.
  ///
  /// [states] gives the lengths of the values stated at a word.
  static _Piece? _findName(
    List<String> words,
    List<List<String>> names,
    List<_Piece> taken, {
    required int figure,
    required Iterable<int> Function(int at) states,
  }) {
    bool stated(int at, int end) =>
        at == end ||
        states(at).any((n) => at + n <= end && stated(at + n, end));

    _Piece? found;
    for (final name in names) {
      final from = found?.start ?? 0;
      final to = found?.end ?? words.length;
      for (var at = from; at + name.length <= to; at++) {
        final end = at + name.length;
        if (taken.any((p) => p.start < end && at < p.end)) continue;
        if (!_deep.equals(words.sublist(at, end), name)) continue;
        if (found != null && !(stated(from, at) && stated(end, to))) continue;
        found = _Piece(at, end, value: figure);
        break;
      }
    }
    return found;
  }
}

/// What kind of value a parameter takes.
enum _Kind { dancers, side, amount, other }

_Kind _kindOf(String param, ParamSpec spec) => switch (spec.kind) {
  ParamKind.dancerSet ||
  ParamKind.dancerPair ||
  ParamKind.dancerList => _Kind.dancers,
  ParamKind.handedness ||
  ParamKind.shoulder ||
  ParamKind.spinDirection => _Kind.side,
  ParamKind.rotation ||
  ParamKind.places ||
  ParamKind.fraction ||
  ParamKind.number => _Kind.amount,
  ParamKind.choice || ParamKind.direction
      when spec.choices?.contains('left') ?? false =>
    _Kind.side,
  ParamKind.choice when spec.choices?.contains('half') ?? false => _Kind.amount,
  _ => _Kind.other,
};

bool _isWhoOrWhichSide(String param, ParamSpec spec) =>
    const {_Kind.dancers, _Kind.side}.contains(_kindOf(param, spec));

/// What a value has in common with those it may be swapped for without changing
/// what else a figure needs: for dancers, whether they are a role's, a numbered
/// couple's or those one meets. Any other is only like itself: a turn that goes
/// on by a half ends with others in the middle.
String _likeness(Object? value) {
  final name = '$value'.toLowerCase();
  final kinds = [
    for (final MapEntry(key: kind, value: dancers) in _dancerKinds.entries)
      if (dancers.any(name.contains)) kind,
  ];
  return kinds.isEmpty ? name : kinds.join(' ');
}

const Map<String, List<String>> _dancerKinds = {
  'role': ['role1', 'role2'],
  'couple': ['ones', 'twos', 'threes', 'fours'],
  'met': ['partners', 'neighbors', 'shadows'],
};

// -- Patterns ----------------------------------------------------------------

/// A place in a pattern: words that must be there, or a value of [key].
class _Place {
  const _Place.words(this.words) : key = null, spec = null, style = '';
  const _Place.value(this.key, this.spec, this.style) : words = const [];
  final List<String> words;
  final _Key? key;
  final ParamSpec? spec;
  final String style;
}

/// A line read by a pattern: the values its words gave, and how far it is from
/// the lesson's own line.
class _Match {
  _Match(this.pieces, this.omitted, this.changed);
  final List<_Piece> pieces;

  /// Parameters the lesson states and this line does not.
  final List<_Key> omitted;

  /// Parameters whose value is not the lesson's.
  final Set<_Key> changed;

  late final Map<_Key, Object?> values = {
    for (final piece in pieces)
      if (piece.key != null) piece.key!: piece.value,
  };
}

/// What a lesson's line says about lines like it.
class _Pattern {
  _Pattern._(this.taught, this._alignment, this._vocabulary)
    : _fixed = {..._alignment.doubtful.keys} {
    _build();
  }

  final _Taught taught;
  final _Alignment _alignment;
  final _Vocabulary _vocabulary;

  /// Parameters that keep the lesson's value and words: those in doubt, and
  /// those another lesson showed do not vary freely ([agreeWith]).
  final Set<_Key> _fixed;

  /// The parameters a place's words set where that is not just its own
  /// ([settleBy]).
  final Map<_Key, Set<_Key>> _sets = {};

  /// For which values ([_likeness]) another lesson showed that a parameter's
  /// ties do not hold ([settleBy]).
  final Map<_Key, Set<String>> _free = {};

  late List<_Place> _places;

  /// What decides which lines this reads, beside the lesson: all that others
  /// showed.
  Object get reach => [_fixed, _sets, _free];

  /// What the figures of a line that matches as [match] say that the line does
  /// not settle.
  Set<_Key> unstatedBy(_Match match) => {
    ...match.omitted,
    ..._alignment.unsaidText,
    for (final key in match.changed)
      if (!(_free[key]?.contains(_likeness(match.values[key])) ?? false))
        ...?_alignment.ties[key],
  };

  /// The lesson's words, as the places for values and what is between them.
  List<_Piece> get pieces {
    final pieces = <_Piece>[];
    var at = 0;
    for (final place in _places) {
      final piece = place.key == null
          ? _Piece(at, at + place.words.length)
          : _alignment.stated.firstWhere((p) => p.start == at);
      pieces.add(piece);
      at = piece.end;
    }
    return pieces;
  }

  /// The words of the lesson that state no value, which every line the
  /// pattern reads holds.
  late final List<String> ownWords = [
    for (final (i, word) in _alignment.words.indexed)
      if (!_alignment.stated.any((p) => p.start <= i && i < p.end)) word,
  ];

  /// The most times that [settleBy] and [agreeWith] look at a lesson whose line
  /// the pattern doesn't read.
  int get mostLooks =>
      2 * _alignment.doubtful.length + _alignment.ties.length + 1;

  /// The words that every line the pattern reads holds, but for punctuation.
  Set<String> get neededWords => {
    for (final place in _places)
      for (final word in place.words)
        if (word != _part) word,
  };

  Taxonomy get _taxonomy => _vocabulary.taxonomy;

  static _Pattern? of(_Taught taught, _Vocabulary vocabulary, _Work work) {
    final words = taught.spelled.forFigures(taught.figures.length).words;
    // Values are taken for the figures in the order they are danced in. Where a
    // line has them in another, as `star L after N alle L` does, which `L` is
    // whose is a guess. The names below do not always show it: not in `N alle L
    // after P alle L`.
    if (taught.lesson.exactOnly ||
        taught.figures.length > 1 && words.contains('after')) {
      return null;
    }
    final alignment = _Alignment.of(words, taught.figures, vocabulary, work);
    if (alignment == null || !alignment.isInOrder) return null;
    final pattern = _Pattern._(taught, alignment, vocabulary);
    // With no word of its own a pattern would read any line of values.
    return pattern.ownWords.any((word) => word != _part) ? pattern : null;
  }

  void _build() {
    final words = _alignment.words;
    final places = <_Place>[];
    final run = <String>[];
    void endRun() {
      if (run.isNotEmpty) places.add(_Place.words([...run]));
      run.clear();
    }

    for (var at = 0; at < words.length;) {
      final piece = _alignment.stated.firstWhereOrNull((p) => p.start == at);
      if (piece == null || _fixed.contains(piece.key)) {
        run.add(words[at++]);
        continue;
      }
      endRun();
      places.add(_Place.value(piece.key, _specOf(piece.key!), piece.style));
      at = piece.end;
    }
    endRun();
    _places = places;
  }

  ParamSpec _specOf(_Key key) =>
      _taxonomy.resolve(taught.figures[key.figure].move)!.params[key.param]!;

  /// Frees the parameters in doubt that another lesson settles. A second line
  /// that differs in the doubtful words shows by its figures which parameters
  /// they set: `partner right shoulder and swing` and the same with `neighbor`
  /// show that the one word is for both figures. So it does for a value that no
  /// word states: one the second line has too does not follow from what differs
  /// between them. A lesson for its line only settles nothing.
  void settleBy(List<_Taught> lessons, _Work work) {
    bool shows(_Taught other, _Key key) {
      if (identical(other, taught) || other.lesson.exactOnly) return false;
      final match = this.match(_wordsOfLesson(other), work);
      if (match == null || !match.changed.contains(key)) return false;
      final read = figuresFor(match, work);
      return read != null && _agree(read, other);
    }

    for (final MapEntry(key: doubt, value: rivals)
        in _alignment.doubtful.entries) {
      final readings = [
        {doubt},
        if (rivals.isNotEmpty) {doubt, ...rivals},
      ];
      _fixed.remove(doubt);
      _build();
      final settled = readings.firstWhereOrNull((sets) {
        _sets[doubt] = sets;
        return lessons.any((other) => shows(other, doubt));
      });
      if (settled != null) continue;
      _sets.remove(doubt);
      _fixed.add(doubt);
      _build();
    }
    for (final key in _alignment.ties.keys) {
      if (_fixed.contains(key)) continue;
      for (final other in lessons) {
        if (!shows(other, key)) continue;
        // It goes for values like the other lesson's. Its own pattern has the
        // ones like this lesson's.
        (_free[key] ??= {}).add(
          _likeness(match(_wordsOfLesson(other))!.values[key]),
        );
      }
    }
  }

  /// [other]'s line as this pattern reads lines.
  List<String> _wordsOfLesson(_Taught other) =>
      other.spelled.forFigures(taught.figures.length).words;

  /// Whether [read] is what [other] says of its line. A note is its own line's,
  /// so it makes no difference.
  bool _agree(List<Figure> read, _Taught other) =>
      _sameMeaning(_taxonomy, read, other.figures, notes: false);

  /// Narrows the pattern until it says the same as every lesson it reads. A
  /// lesson that disagrees shows that what differs between the two lines is
  /// not free to vary, so those values are held to the lesson's own.
  void agreeWith(List<_Taught> lessons, _Work work) {
    for (final other in lessons) {
      if (identical(other, taught)) continue;
      while (true) {
        final match = this.match(_wordsOfLesson(other), work);
        if (match == null ||
            match.omitted.isNotEmpty ||
            match.changed.isEmpty) {
          break;
        }
        final read = figuresFor(match, work);
        if (read == null || _agree(read, other)) break;
        _fixed.addAll(match.changed);
        _build();
      }
    }
  }

  /// Reads [words], or gives null when the pattern does not cover every one of
  /// them. A line that states every value can do so in one way only: of two
  /// values that start at one word the longer is meant
  /// ([_Vocabulary.isCutShort]). When a value is left out, a word that would do
  /// for two places is taken for the first.
  _Match? match(List<String> words, [_Work? work]) {
    work?.left -= 1;
    if (work?.isSpent ?? false) return null;
    if (words.length > maxLearnedWords ||
        !_places.every((place) => place.words.every(words.contains))) {
      return null;
    }
    _Match? found;
    final pieces = <_Piece>[];
    final omitted = <_Key>[];
    // Whether the rest matches does not depend on how it was reached.
    final tried = <(int, int)>{};

    void place(int at, int index) {
      if (found != null || !tried.add((at, index))) return;
      if (index == _places.length) {
        if (at < words.length) return;
        found = _Match([...pieces], [...omitted], {
          for (final piece in pieces)
            if (piece.key != null &&
                !_deep.equals(piece.value, _alignment.values[piece.key]))
              piece.key!,
        });
        return;
      }
      final spot = _places[index];
      void take(_Piece piece) {
        pieces.add(piece);
        place(piece.end, index + 1);
        pieces.removeLast();
      }

      final key = spot.key;
      if (key == null) {
        final end = at + spot.words.length;
        if (end <= words.length &&
            _deep.equals(words.sublist(at, end), spot.words)) {
          take(_Piece(at, end));
        }
        return;
      }
      final spec = spot.spec!;
      if (at < words.length) {
        for (final v in _vocabulary.valuesAt(key.param, spec, words, at)) {
          final end = at + v.length;
          if (v.style == spot.style &&
              !_vocabulary.isCutShort(key.param, spec, words, at, end)) {
            take(_Piece(at, end, key: key, value: v.value, style: v.style));
          }
        }
      }
      if ((_sets[key] ?? {key}).any((k) => _specOf(k).requiredOnEntry)) return;
      omitted.add(key);
      place(at, index + 1);
      omitted.removeLast();
    }

    place(0, 0);
    work?.left -= tried.length;
    return found;
  }

  /// The lesson's figures with [match]'s values, each applied as the figure
  /// editor applies it, and their usual beats. Null when they do not say what
  /// the line does: when one value rules out another, or when a count inside
  /// the line is not of the beats they have.
  List<Figure>? figuresFor(_Match match, [_Work? work]) {
    work?.left -= _stepsPerFigure * taught.figures.length;
    final figures = <Figure>[];
    for (final (f, figure) in taught.figures.indexed) {
      var move = figure.move;
      var assumed = figure.assumedSubject;
      final params = Map<String, Object?>.of(figure.params);
      void set(String param, Object? value) {
        move = applyParamChange(
          _taxonomy,
          move: move,
          params: params,
          key: param,
          value: value,
          beatsTouched: false,
          aggressiveBeats: false,
        );
        if (param == 'who') assumed = false;
      }

      for (final piece in match.pieces) {
        if (!match.changed.contains(piece.key)) continue;
        for (final key in _sets[piece.key] ?? {piece.key!}) {
          if (key.figure == f) set(key.param, piece.value);
        }
      }
      for (final key in match.omitted.expand((k) => _sets[k] ?? {k})) {
        if (key.figure != f) continue;
        set(key.param, _taxonomy.defaultParamValue(move, key.param));
        params.remove(key.param);
        if (key.param == 'who') assumed = true;
      }
      if (!figure.params.containsKey('beats')) params.remove('beats');
      figures.add(
        _withUsualBeats(
          _taxonomy,
          figure.copyWith(move: move, params: params, assumedSubject: assumed),
        ),
      );
    }
    final read = [
      for (final figure in figures) _taxonomy.effectiveParams(figure),
    ];
    // The lesson's own words that the line has too say what they did there.
    final isSaid = _alignment.stated.every((piece) {
      final key = piece.key!;
      if (match.omitted.contains(key)) return true;
      final value = match.values.containsKey(key)
          ? match.values[key]
          : piece.value;
      return (_sets[key] ?? {key}).every(
        (key) => _deep.equals(read[key.figure][key.param], value),
      );
    });
    final isCounted = _alignment.words.any((word) => word.startsWith('('));
    return isSaid &&
            (!isCounted ||
                figures.indexed.every(
                  (f) =>
                      _beatsOf(_taxonomy, f.$2) ==
                      _beatsOf(_taxonomy, taught.figures[f.$1]),
                ))
        ? figures
        : null;
  }
}

// -- Figures -----------------------------------------------------------------

/// [figure] with the beats the figure editor gives its move and values, where
/// it says any.
Figure _withUsualBeats(Taxonomy taxonomy, Figure figure) {
  if (figure.isContainer ||
      figure.isCustom ||
      !figure.params.containsKey('beats')) {
    return figure;
  }
  final params = {...figure.params}..remove('beats');
  // The editor adds or takes off a balance's own beats when it is ticked, where
  // the move's default does not follow it.
  final balance = figure.params['balance'];
  final usualBalance = taxonomy.defaultParamValue(figure.move, 'balance');
  final isTicked = balance is bool && balance != usualBalance;
  if (isTicked) params['balance'] = usualBalance;
  final beats = canonicalBeatsFor(taxonomy, figure.move, params);
  if (beats != null) params['beats'] = beats;
  if (isTicked) {
    applyParamChange(
      taxonomy,
      move: figure.move,
      params: params,
      key: 'balance',
      value: balance,
      beatsTouched: false,
      aggressiveBeats: false,
    );
  }
  return figure.copyWith(params: params);
}

int _beatsOf(Taxonomy taxonomy, Figure figure) =>
    switch (figure.params['beats']) {
      final int beats => beats,
      _ => canonicalBeatsFor(taxonomy, figure.move, figure.params) ?? 0,
    };

/// [figure] with its usual beats stated, where it states none.
Figure _withBeats(Taxonomy taxonomy, Figure figure) => figure.copyWith(
  params: {...figure.params, 'beats': _beatsOf(taxonomy, figure)},
);

/// Whether two readings are the same dancing: the same moves with the same
/// values, stated or by default, and the same [notes]. Beats don't count, since
/// a lesson's own stay with its line.
bool _sameMeaning(
  Taxonomy taxonomy,
  List<Figure> a,
  List<Figure> b, {
  bool notes = true,
}) {
  if (a.length != b.length) return false;
  Map<String, Object?> values(Figure figure) =>
      {...taxonomy.effectiveParams(figure)}..remove('beats');
  for (var i = 0; i < a.length; i++) {
    if (a[i].isContainer || b[i].isContainer) {
      if (a[i] != b[i]) return false;
      continue;
    }
    if (taxonomy.resolvedMoveId(a[i]) != taxonomy.resolvedMoveId(b[i]) ||
        (notes && (a[i].note ?? '') != (b[i].note ?? '')) ||
        !_deep.equals(values(a[i]), values(b[i]))) {
      return false;
    }
  }
  return true;
}
