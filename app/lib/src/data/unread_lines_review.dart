import 'dart:async';

import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/foundation.dart';

import '../diagnostics/error_log.dart';
import 'wording_lessons_controller.dart';

/// A line that the app could not read, in canonical role words, and how many
/// [times] it came in the dances of [form].
typedef UnreadLine = ({DanceForm form, String text, int times});

/// How keeping a lesson went.
enum LessonKept { kept, limitReached, lineLimitReached, failed }

/// Keeps that [text], in canonical role words, means [figures] in a dance of
/// [form], and says whether it could. A failure is logged. With [isCorrection]
/// the line was read as something else, which the limit doesn't stand in the way
/// of changing.
Future<LessonKept> keepLesson(
  WordingLessonsController lessons, {
  required String text,
  required List<Figure> figures,
  required DanceForm form,
  required bool exactOnly,
  bool isCorrection = false,
}) async {
  try {
    await lessons.teach(
      text: text,
      figures: figures,
      form: form,
      exactOnly: exactOnly,
      isCorrection: isCorrection,
    );
    return LessonKept.kept;
  } on WordingLessonLimitReached catch (limit) {
    // diagnostics: silent — the caller is told that the limit is reached
    return limit.ofLines
        ? LessonKept.lineLimitReached
        : LessonKept.limitReached;
  } on Object catch (error, stack) {
    logCaughtError(error, stack, source: 'wording lessons: keep');
    return LessonKept.failed;
  }
}

/// The lines of some text or some dances that the app could not read, for the
/// caller to say what they mean, one at a time (ADR-015): each different line
/// once, the commonest first. Of figures danced at the same time, each side that is
/// text is a line of its own (`unreadSidesOf`).
///
/// What the caller says is a lesson at once, and also takes away the lines that
/// the app can read with it. It changes no dance: who asked for the review reads
/// the lines again with [wordingsFor], however the caller left it.
class UnreadLinesReview extends ChangeNotifier {
  /// [lines] are in canonical role words, by the form of the dance each is in,
  /// with every one that is there several times. [readAgain] reads the lines of a
  /// form again, where they came from, with what the review has by then
  /// ([wordingsFor]), and gives those still not read. [mayGuess] says whether a
  /// suggestion may be made for a line, and [isSide] whether it is such a side
  /// anywhere.
  UnreadLinesReview(
    this.lessons,
    Map<DanceForm, Iterable<String>> lines, {
    required this.readAgain,
    this.mayGuess,
    this.isSide,
  }) : _unread = {...lines} {
    _remaining = _listed();
  }

  final WordingLessonsController lessons;
  final FutureOr<Iterable<String>> Function(
    DanceForm form,
    UnreadLinesReview review,
  )
  readAgain;
  final bool Function(UnreadLine line)? mayGuess;
  final bool Function(UnreadLine line)? isSide;

  /// The lines still not read, by form, with every one that is there several
  /// times.
  final Map<DanceForm, Iterable<String>> _unread;

  late List<UnreadLine> _remaining;

  List<UnreadLine> _listed() {
    final found = [
      for (final MapEntry(key: form, value: lines) in _unread.entries)
        for (final (:line, :times) in commonestLines(lines))
          (form: form, text: line, times: times),
    ];
    // Those as common stay in the order they came, which [List.sort] may change.
    mergeSort(found, compare: (a, b) => b.times.compareTo(a.times));
    return found;
  }

  /// The lines still to be read.
  List<UnreadLine> get remaining => List.unmodifiable(_remaining);

  /// Whether the caller has said what any line means.
  bool get hasAnswers => _answers > 0;
  int _answers = 0;

  /// What the caller said that isn't kept, yet or because it couldn't be: it
  /// still goes for the lines they were asked about.
  final Map<DanceForm, List<WordingLesson>> _notKept = {};

  /// Whether each of those is kept in the end, by its id.
  final Map<String, Future<bool>> _keeping = {};

  /// How many lines of [form] the caller has said the meaning of.
  int answersFor(DanceForm form) => _turns[form] ?? 0;
  final Map<DanceForm, int> _turns = {};

  bool _disposed = false;

  /// What the caller has taught the app about dances of [form], with the answers
  /// given here.
  LearnedWordings wordingsFor(DanceForm form) {
    final kept = lessons.wordingsFor(form);
    final notKept = _notKept[form] ?? const <WordingLesson>[];
    if (notKept.isEmpty) return kept;
    final last = _withNotKept[form];
    if (last != null &&
        identical(last.kept, kept) &&
        listEquals(last.notKept, notKept)) {
      return last.wordings;
    }
    final wordings = LearnedWordings(
      lessonsFor(form),
      taxonomy: shippedTaxonomies.forForm(form),
      keepRemarks: lessons.keepRemarks.value,
      previous: kept,
    );
    _withNotKept[form] = (
      kept: kept,
      notKept: [...notKept],
      wordings: wordings,
    );
    return wordings;
  }

  /// The last [wordingsFor] with lessons that aren't kept, and what it is of.
  final Map<
    DanceForm,
    ({
      LearnedWordings kept,
      List<WordingLesson> notKept,
      LearnedWordings wordings,
    })
  >
  _withNotKept = {};

  /// The ids of those [lessonsFor] dances of [form] that aren't kept, and whether
  /// each will be: until then no saved rule may be named as what a line was read
  /// from by them.
  Map<String, Future<bool>> notKeptFor(DanceForm form) => {
    for (final lesson in _notKept[form] ?? const <WordingLesson>[])
      lesson.id: _keeping[lesson.id]!,
  };

  /// The lessons of [wordingsFor].
  List<WordingLesson> lessonsFor(DanceForm form) => [
    ...lessons.lessonsFor(form),
    ...?_notKept[form],
  ];

  /// The app's guess at [line], or null.
  LearnedReading? guessFor(UnreadLine line) => mayGuess?.call(line) ?? true
      ? wordingsFor(
          line.form,
        ).candidates(line.text, dialect: Dialect.canonical).firstOrNull
      : null;

  /// Takes the caller's word that [line] means [figures]. Completes with whether
  /// the app will remember it, and with how many of the other lines are read now.
  Future<({LessonKept kept, int others})> answer(
    UnreadLine line,
    List<Figure> figures, {
    required bool exactOnly,
  }) async {
    final given = WordingLesson(
      id: 'answer-${_answers++}',
      text: line.text,
      figures: figures,
      exactOnly: exactOnly,
    );
    final turn = _turns[line.form] = (_turns[line.form] ?? 0) + 1;
    final keeping = keepLesson(
      lessons,
      text: line.text,
      figures: figures,
      form: line.form,
      exactOnly: exactOnly,
    );
    // At once: the caller may leave before it is kept.
    _keeping[given.id] = keeping.then((kept) => kept == LessonKept.kept);
    (_notKept[line.form] ??= []).add(given);
    _remaining = [..._remaining]..remove(line);
    _changed();
    final kept = await keeping;
    if (kept == LessonKept.kept) _notKept[line.form]!.remove(given);
    final unread = await readAgain(line.form, this);
    // A later answer reads the lines with this one too, and this doesn't know that
    // one, whose line would come back to the list.
    if (turn != _turns[line.form]) return (kept: kept, others: 0);
    final texts = {...unread};
    final others = _remaining
        .where(
          (other) => other.form == line.form && !texts.contains(other.text),
        )
        .length;
    // One that was listed as [line] is, but that its lesson doesn't read, as with a
    // semicolon elsewhere, is a line of its own now.
    _unread[line.form] = unread;
    _remaining = _listed();
    _changed();
    return (kept: kept, others: others);
  }

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
