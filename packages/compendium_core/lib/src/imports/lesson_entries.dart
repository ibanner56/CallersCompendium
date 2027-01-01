import 'package:collection/collection.dart';
import 'package:meta/meta.dart';

import '../model/figure.dart';
import 'taught_lesson.dart';

/// Lessons that overlap, shown to the caller as one: [lesson], and those whose
/// line is its line with a few words more (ADR-015 §8, question 18). They are
/// still separate lessons, each read, corrected and deleted by itself.
@immutable
class LessonEntry {
  LessonEntry(this.lesson, List<LessonAddition> additions)
    : additions = List.unmodifiable(additions);

  final TaughtLesson lesson;

  /// In the order they were taught.
  final List<LessonAddition> additions;

  /// [lesson] and those of [additions].
  Iterable<TaughtLesson> get lessons => [
    lesson,
    for (final added in additions) added.lesson,
  ];
}

/// A lesson for the line of another with [words] added, as they are written.
typedef LessonAddition = ({TaughtLesson lesson, String words});

/// Most words that a line of an entry has beyond its first.
const int maxAddedWords = 6;

/// [lessons], in the order they were taught, as entries, in the order of their
/// first lines.
///
/// One lesson joins another where both are for dances of one form and mean the
/// same moves, and its line is the other's with up to [maxAddedWords] words more,
/// all in one place. An entry has one line that the others add to: a line that
/// only adds to an addition starts an entry of its own. Of several it could join,
/// it joins the one with the most words, which it is closest to.
List<LessonEntry> lessonEntries(Iterable<TaughtLesson> lessons) {
  final lines = [for (final lesson in lessons) _Line(lesson)];
  final entries = <String, _Line>{};
  final sizes = <(String, int)>{};
  final additions = <_Line, List<(_Line, String)>>{};
  // The shorter first, so that what a line adds to has been seen. A stable sort,
  // so that of two alike the earlier is.
  final shortestFirst = [...lines];
  mergeSort(
    shortestFirst,
    compare: (a, b) => a.words.length.compareTo(b.words.length),
  );
  for (final line in shortestFirst) {
    final (:base, :words) = _baseOf(line, entries, sizes);
    if (base == null) {
      entries.putIfAbsent(line.key(line.words), () => line);
      additions[line] = [];
      sizes.add((line._moves, line.words.length));
    } else {
      additions[base]!.add((line, words));
    }
  }
  final order = {for (final (at, line) in lines.indexed) line: at};
  return [
    for (final line in lines)
      if (additions[line] case final added?)
        LessonEntry(line.lesson, [
          for (final (addition, words) in added.sortedBy<num>(
            (added) => order[added.$1]!,
          ))
            (lesson: addition.lesson, words: words),
        ]),
  ];
}

/// The line of [entries] that [line] is with some words more, and those words.
/// [sizes] is which moves and numbers of words they have.
({_Line? base, String words}) _baseOf(
  _Line line,
  Map<String, _Line> entries,
  Set<(String, int)> sizes,
) {
  final all = line.words;
  for (var added = 1; added <= maxAddedWords && added < all.length; added++) {
    if (!sizes.contains((line._moves, all.length - added))) continue;
    // From the end, where words are mostly added.
    for (var at = all.length - added; at >= 0; at--) {
      final rest = [...all.take(at), ...all.skip(at + added)];
      final base = entries[line.key(rest)];
      if (base != null) {
        return (
          base: base,
          words: line.written.sublist(at, at + added).join(' '),
        );
      }
    }
  }
  return (base: null, words: '');
}

class _Line {
  _Line(this.lesson) {
    for (final word in lesson.lesson.text.trim().split(_spaces)) {
      final bare = word.replaceAll(_punctuation, '').toLowerCase();
      if (bare.isEmpty) continue;
      written.add(word);
      words.add(bare);
    }
  }

  final TaughtLesson lesson;
  final List<String> written = [];
  final List<String> words = [];

  late final String _moves = [
    lesson.form.name,
    ..._movesOf(lesson.lesson.figures),
  ].join(' ');

  String key(List<String> words) => '$_moves\n${words.join(' ')}';

  static Iterable<String> _movesOf(List<Figure> figures) sync* {
    for (final figure in figures) {
      yield figure.move;
      if (figure.isContainer) {
        yield '(';
        yield* _movesOf(figure.subFigures);
        yield ')';
      }
    }
  }

  static final RegExp _spaces = RegExp(r'\s+');

  /// What may stand beside a word without being part of it. Brackets say what a
  /// number is, so they are.
  static final RegExp _punctuation = RegExp(r'^[,;:.]+|[,;:.]+$');
}
