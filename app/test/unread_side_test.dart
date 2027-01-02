// A line for figures danced at the same time of which the app can read only some
// (ADR-015): the row asks about each side that is text, and the caller's lessons read
// a side as they read a line.
import 'package:compendium_app/src/data/wording_lessons_scope.dart';
import 'package:compendium_app/src/editor/figure_draft.dart';
import 'package:compendium_app/src/screens/explain_line_screen.dart';
import 'package:compendium_app/src/widgets/figure_list_editor.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/lessons_editor.dart';
import 'support/type_figure.dart';

Finder _k(String key) => find.byKey(ValueKey(key));

final _choose = _k('unread-line-choose');
final _skip = _k('unread-line-skip');

final _ask = _k('unread-lines-ask');

Finder _line(String text) => _k('unread-line-contra-$text');

Figure _swing(String who) =>
    testFigure(move: 'swing', params: {'who': who, 'beats': 8});

final _star = Figure(
  move: 'star',
  params: const {'who': 'role1s', 'hand': 'left', 'places': 4, 'beats': 8},
);

Future<void> _tap(WidgetTester tester, String key) async {
  await tester.tap(_k(key));
  await tester.pumpAndSettle();
}

/// Answers the question that [asking] asks with [figures].
Future<void> _answer(
  WidgetTester tester,
  Finder asking,
  List<Figure> figures,
) async {
  await tester.tap(asking);
  await tester.pumpAndSettle();
  expect(find.byType(ExplainLineScreen), findsOneWidget);
  tester.state<NavigatorState>(find.byType(Navigator).last).pop<ExplainedLine>((
    figures: figures,
    exactOnly: false,
  ));
  await tester.pumpAndSettle();
}

/// The moves of [group]'s sides, or the text of one that is text.
List<Object?> _sides(Figure group) => [
  for (final side in group.subFigures)
    side.isCustom ? side.params['text'] : side.move,
];

Future<void> _paste(WidgetTester tester, String text) async {
  await _tap(tester, 'figure-add');
  await _tap(tester, 'figure-add-from-text');
  await tester.enterText(_k('figure-text-sheet-field'), text);
  await tester.pumpAndSettle();
  await tester.ensureVisible(_k('figure-text-sheet-add'));
  await _tap(tester, 'figure-text-sheet-add');
}

void main() {
  testWidgets('the row asks about the side, and the answer takes its place', (
    tester,
  ) async {
    final repos = await pumpLessonsEditor(tester);
    await typeNewFigure(tester, '(8) larks zork while robins swing');
    expect(find.text('"larks zork" wasn\'t recognized.'), findsOneWidget);
    await tester.tap(_choose);
    await tester.pumpAndSettle();
    final screen = tester.widget<ExplainLineScreen>(
      find.byType(ExplainLineScreen),
    );
    expect(screen.line, 'larks zork');
    expect(screen.isSide, isTrue);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await _answer(tester, _choose, [_star]);

    expect(
      find.text('Saved. "larks zork" will be recognized from now on.'),
      findsOneWidget,
    );
    expect(_choose, findsNothing);
    final [lesson] = await repos.wordingLessons.list();
    expect(lesson.taught!.lesson.text, 'role1s zork');
    expect(lesson.taught!.lesson.figures, [_star]);
    // It says what the line was read from.
    final why = tester.widget<IconButton>(_k('figure-0-why'));
    expect(why.tooltip, contains('larks zork'));

    // Undone, it asks again, with that answer filled in.
    await _tap(tester, 'undo-button');
    expect(find.text('"larks zork" has a possible match.'), findsOneWidget);
    await _tap(tester, 'redo-button');

    // The next one is read at once, as the side of another line too.
    await typeNewFigure(tester, 'robins swing || larks zork');
    expect(_choose, findsNothing);
    final [first, second] = await saveLessonsDance(tester, repos);
    expect(first.beats, 8);
    expect(_sides(first), ['star', 'swing']);
    expect(_sides(second), ['swing', 'star']);
    expect(await repos.wordingLessons.lastUsed(), hasLength(1));
  });

  testWidgets('each side is asked about, one after the other', (tester) async {
    final repos = await pumpLessonsEditor(tester);
    await typeNewFigure(tester, 'larks zork || robins swing || ones wibble');
    expect(_choose, findsOneWidget);
    expect(find.text('"larks zork" wasn\'t recognized.'), findsOneWidget);
    await tester.tap(_skip);
    await tester.pumpAndSettle();
    expect(find.text('"ones wibble" wasn\'t recognized.'), findsOneWidget);
    await _answer(tester, _choose, [_star, _swing('ones')]);
    // The one left as text stays so.
    expect(_choose, findsNothing);
    final group = (await saveLessonsDance(tester, repos)).single;
    expect(_sides(group), ['role1s zork', 'swing', sequenceMove]);
    expect(group.subFigures.last.subFigures.map((step) => step.move), [
      'star',
      'swing',
    ]);
  });

  testWidgets('an answer reads the other sides and lines that wait', (
    tester,
  ) async {
    final repos = await pumpLessonsEditor(tester);
    await typeNewFigure(tester, 'larks zork || robins swing || ones zork');
    await typeNewFigure(tester, 'robins zork');
    await typeNewFigure(tester, 'robins swing while larks zork');
    expect(_choose, findsNWidgets(3));
    await _answer(tester, _choose.first, [_swing('role1s')]);
    expect(
      find.textContaining('3 other lines were also recognized.'),
      findsOneWidget,
    );
    expect(_choose, findsNothing);
    // That is an edit of its own.
    await _tap(tester, 'undo-button');
    expect(_choose, findsNWidgets(3));
    expect(find.text('"ones zork" has a possible match.'), findsOneWidget);
    await _tap(tester, 'redo-button');
    final figures = await saveLessonsDance(tester, repos);
    expect(
      [for (final side in figures.first.subFigures) side.params['who']],
      ['role1s', 'role2s', 'ones'],
    );
    expect(figures[1].move, 'swing');
    expect(_sides(figures.last), ['swing', 'swing']);
  });

  testWidgets(
    'what the caller has set for the other side stays, and the one they chose '
    'has no default of theirs',
    (tester) async {
      const defaults = {
        'swing': {'beats': 12},
        'star': {'places': 2},
      };
      final repos = await pumpLessonsEditor(tester, moveDefaults: defaults);
      await typeNewFigure(tester, 'robins swing while larks zork');
      await _answer(tester, _choose, [
        Figure(move: 'star', params: const {'hand': 'left'}),
      ]);
      final group = (await saveLessonsDance(tester, repos)).single;
      expect(group.subFigures.first.params['beats'], 12);
      expect(group.subFigures.last.params['places'], isNot(2));
    },
  );

  testWidgets('no rule is the reason while an answer couldn\'t be kept', (
    tester,
  ) async {
    final repos = await pumpLessonsEditor(tester, keepError: StateError('no'));
    await typeNewFigure(tester, 'robins swing while larks zork');
    await _answer(tester, _choose, [_star]);
    expect(_choose, findsNothing);
    expect(_k('figure-0-why'), findsNothing);
    final group = (await saveLessonsDance(tester, repos)).single;
    expect(_sides(group), ['swing', 'star']);
  });

  testWidgets('a line with no count lasts as long as its sides do', (
    tester,
  ) async {
    final repos = await pumpLessonsEditor(tester);
    await typeNewFigure(tester, 'robins swing while larks zork');
    await typeNewFigure(tester, '(8) robins swing while larks zork');
    final long = _star.copyWith(params: {..._star.params, 'beats': 16});
    await _answer(tester, _choose.first, [long]);
    final figures = await saveLessonsDance(tester, repos);
    expect([for (final group in figures) group.beats], [16, 8]);
  });

  testWidgets('what the caller changed beside the side goes on', (
    tester,
  ) async {
    final repos = await pumpLessonsEditor(tester);
    await typeNewFigure(tester, 'robins swing while larks zork');
    final editor = tester.widget<FigureListEditor>(
      find.byType(FigureListEditor),
    );
    final row = editor.drafts.single;
    row
      ..note = 'gently'
      ..progression = true;
    row.meanwhileSides!.first
      ..params['beats'] = 16
      ..beatsTouched = true
      ..note = 'eyes up'
      ..walkthroughOverride = 'Find your partner.';
    await _answer(tester, _choose, [_star]);
    final group = (await saveLessonsDance(tester, repos)).single;
    expect(_sides(group), ['swing', 'star']);
    expect(group.note, 'gently');
    expect(group.progression, isTrue);
    final side = group.subFigures.first;
    expect(side.params['beats'], 16);
    expect(side.note, 'eyes up');
    expect(side.walkthroughOverride, 'Find your partner.');
  });

  final gm = ShorthandMapping(
    token: 'gm',
    figures: [
      Figure(move: 'swing', params: const {'who': 'neighbors'}),
    ],
  );

  testWidgets('the other figures of the line stay as they are', (tester) async {
    final repos = await pumpLessonsEditor(tester, shorthand: gm);
    await typeNewFigure(tester, 'larks zork while robins swing; gm');
    await typeNewFigure(tester, 'gm; larks zork while robins swing');
    await typeNewFigure(tester, 'larks zork');
    final drafts = tester
        .widget<FigureListEditor>(find.byType(FigureListEditor))
        .drafts;
    expect(drafts, hasLength(5));
    drafts[1]
      ..note = 'at last'
      ..params['who'] = 'partners';
    List<Object?> others(List<FigureDraft> drafts) => [
      for (final draft in [drafts[1], drafts[2]])
        (draft.beats, draft.beatsTouched),
    ];
    final before = others(drafts);
    final swing = drafts[2].toFigure();
    expect(_choose, findsNWidgets(3));
    await _answer(tester, _choose.first, [_star]);
    expect(_choose, findsNothing);
    expect(
      others(
        tester.widget<FigureListEditor>(find.byType(FigureListEditor)).drafts,
      ),
      before,
    );
    // The line has a shorthand of the caller's in it, so it can't be taught.
    for (final i in [0, 1, 2, 3]) {
      expect(_k('figure-$i-why'), findsNothing);
    }
    final figures = await saveLessonsDance(tester, repos);
    expect(figures.map((f) => f.move), [
      meanwhileMove,
      'swing',
      'swing',
      meanwhileMove,
      'star',
    ]);
    expect(_sides(figures[0]), ['star', 'swing']);
    expect(_sides(figures[3]), ['star', 'swing']);
    expect(figures[1].note, 'at last');
    expect(figures[1].params['who'], 'partners');
    expect(figures[2], swing);
  });

  testWidgets('what the caller has made of them stays too', (tester) async {
    final repos = await pumpLessonsEditor(tester, shorthand: gm);
    List<FigureDraft> drafts() =>
        tester.widget<FigureListEditor>(find.byType(FigureListEditor)).drafts;
    await typeNewFigure(tester, 'larks zork while robins swing; gm');
    // One that is not ready to be a figure, and another figure altogether.
    final other = drafts()[1]..move = null;
    await _answer(tester, _choose, [_star]);
    expect(_choose, findsNothing);
    expect(drafts()[1], same(other));
    other.move = 'do_si_do';
    final figures = await saveLessonsDance(tester, repos);
    expect(_sides(figures[0]), ['star', 'swing']);
    expect(figures[1].move, 'do_si_do');
  });

  testWidgets('a count that the line states for the side stays', (
    tester,
  ) async {
    final repos = await pumpLessonsEditor(tester);
    for (var i = 0; i < 2; i++) {
      await typeNewFigure(tester, 'larks zork (16) || robins swing');
      if (i == 0) await _answer(tester, _choose, [_star]);
    }
    final figures = await saveLessonsDance(tester, repos);
    expect([for (final group in figures) group.beats], [16, 16]);
  });

  testWidgets('pasted, the side of a line with a shorthand is read too', (
    tester,
  ) async {
    final repos = await pumpLessonsEditor(tester, shorthand: gm);
    await _paste(tester, 'larks zork while robins swing; gm\nblit');
    await _tap(tester, 'unread-lines-review');
    await _answer(tester, _line('role1s zork'), [_star]);
    expect(_line('role1s zork'), findsNothing);
    await _tap(tester, 'unread-lines-done');
    final figures = await saveLessonsDance(tester, repos);
    expect(_sides(figures[0]), ['star', 'swing']);
    expect(figures[1].move, 'swing');
  });

  testWidgets('several figures share the count that the line states', (
    tester,
  ) async {
    final repos = await pumpLessonsEditor(tester);
    await typeNewFigure(tester, '(8) larks zork while robins swing');
    await _answer(tester, _choose, [_star, _swing('partners')]);
    await typeNewFigure(tester, '(8) larks zork while robins swing');
    // Three figures of 8 beats have no whole ones in 8, so they take longer.
    await typeNewFigure(tester, '(8) larks blit while robins swing');
    await _answer(tester, _choose, [_star, _star, _star]);
    final figures = await saveLessonsDance(tester, repos);
    List<int> counts(Figure group) => [
      group.beats,
      for (final step in group.subFigures.first.subFigures) step.beats,
    ];
    expect(counts(figures[0]), [8, 4, 4]);
    expect(counts(figures[1]), [8, 4, 4]);
    expect(counts(figures[2]), [24, 8, 8, 8]);
  });

  testWidgets('a side keeps its progression, and not the usual count of text', (
    tester,
  ) async {
    final repos = await pumpLessonsEditor(
      tester,
      moveDefaults: const {
        customMove: {'beats': 12},
      },
    );
    await typeNewFigure(tester, 'larks zork while robins swing');
    final row = tester
        .widget<FigureListEditor>(find.byType(FigureListEditor))
        .drafts
        .single;
    row.meanwhileSides!.first.progression = true;
    await _answer(tester, _choose, [_star]);
    await typeNewFigure(tester, 'larks zork while robins swing');
    final [first, second] = await saveLessonsDance(tester, repos);
    expect(first.subFigures.first.progression, isTrue);
    expect(first.subFigures.last.progression, isFalse);
    expect([first.beats, second.beats], [8, 8]);
    expect(first.subFigures.first.params['beats'] ?? 8, 8);
  });

  testWidgets('a side answered first takes no default once the next is', (
    tester,
  ) async {
    final repos = await pumpLessonsEditor(
      tester,
      moveDefaults: const {
        'star': {'beats': 12},
      },
    );
    await typeNewFigure(tester, 'larks zork || robins swing || ones wibble');
    await _answer(tester, _choose, [
      Figure(move: 'star', params: const {'who': 'role1s', 'hand': 'left'}),
    ]);
    await _answer(tester, _choose, [_swing('ones')]);
    final group = (await saveLessonsDance(tester, repos)).single;
    expect(group.beats, 8);
  });

  testWidgets('a rule that couldn\'t be kept stays the reason for no reason', (
    tester,
  ) async {
    final repos = await pumpLessonsEditor(tester, keepError: StateError('no'));
    await typeNewFigure(tester, 'larks zork || robins swing || ones wibble');
    await _answer(tester, _choose, [_star]);
    final context = tester.element(find.byType(FigureListEditor));
    (WordingLessonsScope.maybeReadOf(context)! as UnkeptLessons).error = null;
    await _answer(tester, _choose, [_swing('ones')]);
    expect(await repos.wordingLessons.list(), hasLength(1));
    expect(_k('figure-0-why'), findsNothing);
  });

  testWidgets('the answer can make the line a figure and its modifier', (
    tester,
  ) async {
    final repos = await pumpLessonsEditor(tester);
    await typeNewFigure(tester, '(8) long lines while larks zork');
    await _answer(tester, _choose, [
      Figure(move: 'roll_away', params: const {'who': 'role1s'}),
    ]);
    expect(_k('figure-0-why'), findsOneWidget);
    // Typed again, and pasted, it is the same.
    await typeNewFigure(tester, '(8) long lines while larks zork');
    await _paste(tester, '(8) long lines while larks zork');
    final figures = await saveLessonsDance(tester, repos);
    expect(figures, hasLength(3));
    for (final figure in figures) {
      expect(figure.isModifier, isTrue);
      expect(figure.beats, 8);
      expect(_sides(figure), ['long_lines', 'roll_away']);
    }
  });

  testWidgets(
    'an answer as long as its side says keeps the count of the line',
    (tester) async {
      const line = 'robins zork (16) || larks swing (8)';
      final repos = await pumpLessonsEditor(tester);
      await typeNewFigure(tester, line);
      await _answer(tester, _choose, [
        Figure(move: 'swing', params: const {'who': 'partners', 'beats': 8}),
        Figure(move: 'swing', params: const {'who': 'neighbors', 'beats': 8}),
      ]);
      await typeNewFigure(tester, line);
      final figures = await saveLessonsDance(tester, repos);
      expect(figures, hasLength(2));
      for (final figure in figures) {
        expect(figure.beats, 8);
        expect(figure.subFigures.first.subFigures.map((f) => f.beats), [8, 8]);
      }
    },
  );

  testWidgets('a side that the caller corrected is read so in a typed line', (
    tester,
  ) async {
    final repos = await pumpLessonsEditor(
      tester,
      lessons: {
        'larks swing': [_star],
      },
    );
    await typeNewFigure(tester, 'robins allemande left while larks swing');
    expect(_choose, findsNothing);
    final why = tester.widget<IconButton>(_k('figure-0-why'));
    expect(why.tooltip, contains('larks swing'));
    final group = (await saveLessonsDance(tester, repos)).single;
    expect(_sides(group), ['allemande', 'star']);
  });

  testWidgets('pasted text asks about the sides in its list', (tester) async {
    final repos = await pumpLessonsEditor(tester);
    await _paste(
      tester,
      'robins swing while larks zork\n(8) larks zork || robins swing\nblit',
    );
    expect(_ask, findsOneWidget);
    await _tap(tester, 'unread-lines-review');
    expect(
      find.descendant(
        of: _line('role1s zork'),
        matching: find.text('Appears 2 times'),
      ),
      findsOneWidget,
    );
    expect(_line('blit'), findsOneWidget);
    await _answer(tester, _line('role1s zork'), [_star]);
    expect(_line('role1s zork'), findsNothing);
    await _tap(tester, 'unread-lines-done');
    final figures = await saveLessonsDance(tester, repos);
    expect(_sides(figures[0]), ['swing', 'star']);
    expect(_sides(figures[1]), ['star', 'swing']);
    expect(figures[2].params['text'], 'blit');
  });

  testWidgets('pasted text that stays text isn\'t asked about row by row', (
    tester,
  ) async {
    await pumpLessonsEditor(tester);
    await _paste(tester, 'robins swing while larks zork');
    await _tap(tester, 'unread-lines-not-now');
    expect(_choose, findsNothing);
  });

  testWidgets('a group can\'t be one of several figures of a side', (
    tester,
  ) async {
    await pumpLessonsEditor(tester);
    await typeNewFigure(tester, 'robins swing while larks zork');
    await tester.tap(_choose);
    await tester.pumpAndSettle();
    await _tap(tester, 'figure-add');
    expect(_k('figure-add-meanwhile'), findsNothing);
    expect(_k('figure-add-sequence'), findsOneWidget);
  });
}
