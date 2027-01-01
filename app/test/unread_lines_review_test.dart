// The lines that the app could not read, as the caller goes through them
// (ADR-015): the order they are in, and what an answer does to the others, also
// when it can't be kept.
import 'dart:async';

import 'package:compendium_app/src/data/unread_lines_review.dart';
import 'package:compendium_app/src/data/wording_lessons_controller.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/lessons_editor.dart';
import 'support/test_repositories.dart';

final _swing = Figure(
  move: 'swing',
  params: const {'who': 'neighbors', 'beats': 8},
);

/// The lines among [lines] that the app can't read with what the review has.
Iterable<String> Function(DanceForm, UnreadLinesReview) _unreadOf(
  Map<DanceForm, List<String>> lines,
) =>
    (form, review) => [
      for (final line in lines[form]!)
        if (review
                .wordingsFor(form)
                .resolve(line, builtIn: parseFreeTextFigureEntry)
                .learned ==
            null)
          line,
    ];

UnreadLinesReview _review(
  WordingLessonsController lessons,
  Map<DanceForm, List<String>> lines, {
  bool Function(UnreadLine line)? mayGuess,
}) => UnreadLinesReview(
  lessons,
  lines,
  readAgain: _unreadOf(lines),
  mayGuess: mayGuess,
);

List<String> _texts(UnreadLinesReview review) => [
  for (final line in review.remaining) line.text,
];

void main() {
  test('the commonest line comes first, whatever its form', () {
    final lessons = WordingLessonsController(
      openTestRepositories().wordingLessons,
    );
    addTearDown(lessons.dispose);
    final review = _review(lessons, {
      DanceForm.contra: ['zork', 'blit', 'blit', 'frob', '(8)'],
      DanceForm.ecd: ['zork', 'quux', 'quux', 'quux'],
    });
    addTearDown(review.dispose);
    expect(
      [for (final l in review.remaining) (l.form, l.text, l.times)],
      [
        (DanceForm.ecd, 'quux', 3),
        (DanceForm.contra, 'blit', 2),
        (DanceForm.contra, 'zork', 1),
        (DanceForm.contra, 'frob', 1),
        (DanceForm.ecd, 'zork', 1),
      ],
    );
  });

  test(
    'an answer takes the lines it reads off the list, of its own form',
    () async {
      final lessons = WordingLessonsController(
        openTestRepositories().wordingLessons,
      );
      addTearDown(lessons.dispose);
      final review = _review(lessons, {
        DanceForm.contra: [
          'neighbors zork the wibble',
          'partners zork the wibble',
          'blit',
        ],
        DanceForm.ecd: ['partners zork the wibble'],
      });
      addTearDown(review.dispose);
      final states = <List<String>>[];
      review.addListener(() => states.add(_texts(review)));
      expect(review.hasAnswers, isFalse);
      final result = await review.answer(review.remaining.first, [
        _swing,
      ], exactOnly: false);
      expect(result, (kept: LessonKept.kept, others: 1));
      expect(review.hasAnswers, isTrue);
      expect(
        [for (final l in review.remaining) (l.form, l.text)],
        [
          (DanceForm.contra, 'blit'),
          (DanceForm.ecd, 'partners zork the wibble'),
        ],
      );
      // The answered line goes at once, and the others when they are read.
      expect(states.map((s) => s.length), [3, 2]);
      // Now that it is kept, it is there once.
      expect(review.lessonsFor(DanceForm.contra), hasLength(1));
    },
  );

  test('the wordings go by each answer that can\'t be kept, and by each change '
      'of those kept', () async {
    final kept = openTestRepositories().wordingLessons;
    final lessons = UnkeptLessons(kept, StateError('disk full'));
    addTearDown(lessons.dispose);
    final review = _review(lessons, {
      DanceForm.contra: ['zork', 'blit', 'frob'],
    });
    addTearDown(review.dispose);
    List<String> read() => [
      for (final line in ['zork', 'blit', 'frob', 'quux'])
        if (review
                .wordingsFor(DanceForm.contra)
                .resolve(line, builtIn: parseFreeTextFigureEntry)
                .learned !=
            null)
          line,
    ];
    Future<void> answer() =>
        review.answer(review.remaining.first, [_swing], exactOnly: false);
    await answer();
    expect(read(), ['zork']);
    await answer();
    expect(read(), ['zork', 'blit']);
    final quux = await kept.teach(
      text: 'quux',
      figures: [_swing],
      form: DanceForm.contra,
    );
    await lessons.load();
    expect(read(), ['zork', 'blit', 'quux']);
    await kept.deleteAll([quux.id]);
    await lessons.load();
    expect(read(), ['zork', 'blit']);
  });

  test(
    'an answer given while the lines are still read again for the one before '
    'it keeps its line off the list',
    () async {
      final lessons = WordingLessonsController(
        openTestRepositories().wordingLessons,
      );
      addTearDown(lessons.dispose);
      final reads = <Completer<Iterable<String>>>[];
      final review = UnreadLinesReview(lessons, {
        DanceForm.contra: ['zork', 'blit', 'frob'],
      }, readAgain: (_, _) => (reads..add(Completer())).last.future);
      addTearDown(review.dispose);
      Future<void> answer() =>
          review.answer(review.remaining.first, [_swing], exactOnly: false);
      final first = answer();
      final second = answer();
      await pumpEventQueue();
      expect(reads, hasLength(2));
      // As the lines were before the second answer.
      reads.first.complete(['blit', 'frob']);
      await first;
      expect(_texts(review), ['frob']);
      reads.last.complete(['frob']);
      await second;
      expect(_texts(review), ['frob']);
    },
  );

  for (final (error, kept) in [
    (WordingLessonLimitReached(), LessonKept.limitReached),
    (WordingLessonLimitReached(ofLines: true), LessonKept.lineLimitReached),
    (StateError('disk full'), LessonKept.failed),
  ]) {
    test(
      'an answer that can\'t be kept (${kept.name}) still goes for the lines '
      'it was asked about',
      () async {
        final lessons = UnkeptLessons(
          openTestRepositories().wordingLessons,
          error,
        );
        addTearDown(lessons.dispose);
        final review = _review(lessons, {
          DanceForm.contra: [
            'neighbors zork the wibble',
            'partners zork the wibble',
          ],
        });
        addTearDown(review.dispose);
        final answering = review.answer(review.remaining.first, [
          _swing,
        ], exactOnly: false);
        // The caller may leave before it is known.
        List<Figure> read(String line) => review
            .wordingsFor(DanceForm.contra)
            .resolve(line, builtIn: parseFreeTextFigureEntry)
            .figures;
        expect(read('neighbors zork the wibble'), [_swing]);
        expect(await answering, (kept: kept, others: 1));
        expect(review.remaining, isEmpty);
        expect(
          read('partners zork the wibble').single.params['who'],
          'partners',
        );
        expect(lessons.lessonsFor(DanceForm.contra), isEmpty);
        expect(review.lessonsFor(DanceForm.contra), hasLength(1));
      },
    );
  }
}
