// A row in the dance editor that was read from a typed line says why it is the
// figure it is, and lets the caller correct that (ADR-015 §5).
import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/editor/figure_draft.dart';
import 'package:compendium_app/src/screens/explain_line_screen.dart';
import 'package:compendium_app/src/widgets/figure_list_editor.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/lessons_editor.dart';
import 'support/type_figure.dart';

Finder _k(String key) => find.byKey(ValueKey(key));

final _dialog = _k('line-reading');
final _correct = _k('line-reading-correct');

Finder _why(int row) => _k('figure-$row-why');
final _anyWhy = find.byIcon(Icons.info_outline);

Figure _figure(String move, Map<String, Object?> params) => testFigure(
  move: move,
  params: {
    ...contraTaxonomy.effectiveParams(testFigure(move: move)),
    ...params,
  },
);

final _hey = _figure('hey', {
  'pass1': 'role2s',
  'length': 'half',
  'shoulder': 'right',
});
final _dosido = Figure(move: 'do_si_do', params: const {'who': 'neighbors'});

String _tooltip(WidgetTester tester, int row) =>
    tester.widget<IconButton>(_why(row)).tooltip!;

/// The dialog of the row [row], as its words and what each was taken for.
Future<List<String>> _reasons(WidgetTester tester, int row) async {
  await tester.tap(_why(row));
  await tester.pumpAndSettle();
  return [
    for (final text in tester.widgetList<Text>(
      find.descendant(
        of: find.descendant(
          of: _dialog,
          matching: find.byType(SingleChildScrollView),
        ),
        matching: find.byType(Text),
      ),
    ))
      text.data!,
  ];
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Types [move] into the Move box of the row [row] of the screen on top, in the
/// place of what it has.
Future<void> _choose(WidgetTester tester, int row, String move) async {
  final box = _k('figure-$row-move-input');
  if (box.evaluate().isEmpty) {
    await _tap(tester, _k('figure-$row-summary').last);
  }
  await tester.enterText(_k('figure-$row-move-input').last, move);
  await tester.pumpAndSettle();
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a line read by the app\'s rules says so', (tester) async {
    await pumpLessonsEditor(tester);
    await typeNewFigure(tester, 'Gents allemande left 1 1/2');
    expect(
      _tooltip(tester, 0),
      'Why this figure was chosen\n'
      '"Gents allemande left 1 1/2" matches the app\'s built-in rules. '
      'None of your learned figures were used.',
    );
    expect(await _reasons(tester, 0), [
      '"Gents allemande left 1 1/2" matches the app\'s built-in rules. '
          'None of your learned figures were used.',
      'Result',
      'larks allemande left 1½',
      '"larks"',
      'who: larks',
      '"allemande"',
      'figure name',
      '"left"',
      'hand: left',
      '"1 1/2"',
      'travel: 1.5',
    ]);
    await _tap(tester, find.text('Close'));
    expect(_dialog, findsNothing);
    expect(_why(0), findsOneWidget);
    expect(find.byType(ExplainLineScreen), findsNothing);
  });

  testWidgets('a correction is remembered with no room for another rule', (
    tester,
  ) async {
    final repos = await pumpLessonsEditor(tester);
    for (var i = 0; i < wordingLessonMaxCount; i++) {
      await repos.settings.set('$wordingLessonKeyPrefix$i', {'v': 99});
    }
    await typeNewFigure(tester, 'Gents allemande left 1 1/2');
    await _tap(tester, _why(0));
    await _tap(tester, _correct);
    tester
        .state<NavigatorState>(find.byType(Navigator).last)
        .pop<ExplainedLine>((figures: [_dosido], exactOnly: false));
    await tester.pumpAndSettle();
    expect(find.textContaining('reached the limit'), findsNothing);
    expect(
      [
        for (final stored in await repos.wordingLessons.list())
          ?stored.taught?.lesson.text,
      ],
      ['role1s allemande left 1 1/2'],
    );
  });

  testWidgets('so do words it left in the note, and those it didn\'t', (
    tester,
  ) async {
    Figure swing(String? note) =>
        Figure(move: 'swing', params: const {'who': 'partners'}, note: note);
    await pumpLessonsEditor(
      tester,
      lessons: {
        'zork the ring': [swing(null)],
        // Letters of another word aren't the word.
        'ring in': [swing('keep stringing')],
        'blit slowly': [swing('Blit (slowly)!')],
      },
    );
    for (final (row, (line, words, meaning)) in [
      ('petronella with a clap', '"with clap"', 'added to the figure\'s note'),
      ('zork the ring', '"zork ring"', 'no match found'),
      ('ring in', '"ring in"', 'no match found'),
      ('blit slowly', '"blit slowly"', 'added to the figure\'s note'),
    ].indexed) {
      await typeNewFigure(tester, line);
      expect(
        await _reasons(tester, row),
        containsAllInOrder([words, meaning]),
        reason: line,
      );
      await _tap(tester, find.text('Close'));
    }
  });

  testWidgets('one read from lessons names them', (tester) async {
    await pumpLessonsEditor(
      tester,
      lessons: {
        'role2s half hey right': [_hey],
        'nbr dosi': [_dosido],
      },
    );
    await typeNewFigure(tester, 'robins half hey right');
    await typeNewFigure(tester, 'larks full hey left');
    await typeNewFigure(tester, 'nbr swing');
    await typeNewFigure(tester, 'nbr dosi (8) partner swing (8)');
    expect(
      [for (var i = 0; i < 5; i++) _tooltip(tester, i)],
      [
        'Why this figure was chosen\n"robins half hey right" matched a rule you saved previously.',
        'Why this figure was chosen\n'
            '"larks full hey left" fit a rule you saved previously for '
            '"robins half hey right".',
        'Why this figure was chosen\n'
            '"nbr swing" matched the app\'s built-in rules, '
            'using words you explained in "nbr dosi".',
        for (var i = 0; i < 2; i++)
          'Why this figure was chosen\n'
              '"nbr dosi (8) partner swing (8)" contains several figures, '
              'each read separately. '
              'Learned figures used: "nbr dosi".',
      ],
    );
    // Each figure of the line, with its own words.
    expect((await _reasons(tester, 4)).skip(1), [
      'Result',
      'neighbor dosido once',
      '"nbr"',
      'who: neighbors',
      '"dosi"',
      'figure name',
      'partner swing',
      '"partner"',
      'who: partners',
      '"swing"',
      'figure name',
    ]);
  });

  testWidgets('it follows a dialect chosen while the dance is edited', (
    tester,
  ) async {
    final repos = await pumpLessonsEditor(
      tester,
      lessons: {
        'role2s half hey right': [_hey],
      },
    );
    await typeNewFigure(tester, 'larks full hey left');
    final scope = tester.widget<ActiveDialectScope>(
      find.byType(ActiveDialectScope),
    );
    (scope.notifier! as ValueNotifier<Dialect>).value = Dialect.leadsFollows;
    await tester.pumpAndSettle();
    // What was typed stays as it was.
    const reason =
        '"larks full hey left" fit a rule you saved previously for '
        '"follows half hey right".';
    expect(_tooltip(tester, 0), 'Why this figure was chosen\n$reason');
    expect(await _reasons(tester, 0), [
      reason,
      'Result',
      'leads start a full hey - lefts in center, rights on ends',
      '"leads"',
      'first pass: leads',
      '"full"',
      'length: full',
      '"hey"',
      'figure name',
      '"left"',
      'shoulder to start: left',
    ]);
    await _tap(tester, _correct);
    await _tap(tester, _k('explain-line-save'));
    expect([
      for (final t in await repos.wordingLessons.list()) t.taught!.lesson.text,
    ], unorderedEquals(['role2s half hey right', 'role1s full hey left']));
    expect(
      _tooltip(tester, 0),
      'Why this figure was chosen\n"larks full hey left" matched a rule you saved previously.',
    );
  });

  testWidgets('a row that came another way says nothing', (tester) async {
    await pumpLessonsEditor(
      tester,
      shorthand: ShorthandMapping(
        token: 'ps',
        figures: [
          Figure(move: 'swing', params: const {'who': 'partners'}),
        ],
      ),
    );
    // Its name, picked.
    await typeNewFigure(tester, 'petronella');
    // One the app can't read.
    await typeNewFigure(tester, 'robins half hey right');
    // A shorthand, and one among figures.
    await typeNewFigure(tester, 'ps');
    await typeNewFigure(tester, 'circle left 3/4; ps');
    expect(_k('figure-4-summary'), findsOneWidget);
    expect(_anyWhy, findsNothing);
    // One it reads, and that row's double.
    await typeNewFigure(tester, 'neighbors swing');
    expect(_why(5), findsOneWidget);
    await _tap(tester, _k('figure-5-menu'));
    await _tap(tester, _k('figure-5-duplicate'));
    expect(_k('figure-6-summary'), findsOneWidget);
    expect(_anyWhy, findsOneWidget);
  });

  testWidgets('correcting it teaches what the line means', (tester) async {
    final repos = await pumpLessonsEditor(tester);
    await typeNewFigure(tester, 'neighbors swing');
    await _tap(tester, _why(0));
    await _tap(tester, _correct);
    expect(find.byType(ExplainLineScreen), findsOneWidget);
    expect(
      find.text(
        'This is how the line was read. Make any corrections, then save.',
      ),
      findsOneWidget,
    );
    await _choose(tester, 0, 'do si do');
    await _tap(tester, _k('explain-line-save'));

    expect(
      _tooltip(tester, 0),
      'Why this figure was chosen\n"neighbors swing" matched a rule you saved previously.',
    );
    final lesson = (await repos.wordingLessons.list()).single.taught!.lesson;
    expect(lesson.text, 'neighbors swing');
    // The line, and others like it, read so from now on.
    await typeNewFigure(tester, 'neighbors swing');
    await typeNewFigure(tester, 'partners swing');
    final saved = await saveLessonsDance(tester, repos);
    expect(
      [for (final f in saved) (f.move, f.params['who'])],
      [
        ('do_si_do', 'neighbors'),
        ('do_si_do', 'neighbors'),
        ('do_si_do', 'partners'),
      ],
    );
  });

  testWidgets('it starts from the row as it is now, without its own note', (
    tester,
  ) async {
    final repos = await pumpLessonsEditor(tester);
    await typeNewFigure(tester, 'neighbors swing with a smile');
    await _choose(tester, 0, 'do si do');
    await tester.enterText(_k('figure-0-note'), 'with a smile; watch the band');
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    await _tap(tester, _why(0));
    await _tap(tester, _correct);
    await _tap(tester, _k('explain-line-save'));
    // A note doesn't make it another figure.
    expect(_tooltip(tester, 0), isNot(contains('changed')));
    final lesson = (await repos.wordingLessons.list()).single.taught!.lesson;
    expect(lesson.figures.single.move, 'do_si_do');
    expect(lesson.figures.single.note, 'with a smile');
    final saved = await saveLessonsDance(tester, repos);
    expect(saved.single.move, 'do_si_do');
    expect(saved.single.note, 'with a smile; watch the band');
  });

  testWidgets('a line typed over it takes its words out of the note', (
    tester,
  ) async {
    final repos = await pumpLessonsEditor(tester);
    await typeNewFigure(tester, 'petronella with a smile');
    await _tap(tester, _k('figure-0-summary'));
    await tester.enterText(_k('figure-0-note'), 'with a smile; watch the band');
    await tester.pump();
    await _choose(tester, 0, 'neighbors swing');
    final saved = await saveLessonsDance(tester, repos);
    expect(saved.single.move, 'swing');
    expect(saved.single.note, 'watch the band');
  });

  testWidgets('it keeps a line that is read by itself so', (tester) async {
    final repos = await pumpLessonsEditor(tester);
    for (final (row, line) in ['Neighbors swing', 'neighbors swing!'].indexed) {
      await typeNewFigure(tester, line);
      await _tap(tester, _why(row));
      await _tap(tester, _correct);
      bool exactOnly() =>
          tester.widget<CheckboxListTile>(_k('explain-line-exact-only')).value!;
      expect(exactOnly(), row > 0);
      // The second changes the rule of the first.
      expect(find.text(['Create a rule', 'Edit rule'][row]), findsOneWidget);
      if (row == 0) await _tap(tester, _k('explain-line-exact-only'));
      await _choose(tester, 0, ['do si do', 'box the gnat'][row]);
      await _tap(tester, _k('explain-line-save'));
    }
    final lesson = (await repos.wordingLessons.list()).single.taught!.lesson;
    expect(lesson.figures.single.move, 'box_the_gnat');
    expect(lesson.exactOnly, isTrue);
  });

  testWidgets('all of a line\'s rows are corrected at once', (tester) async {
    final repos = await pumpLessonsEditor(tester);
    await typeNewFigure(tester, 'petronella');
    await typeNewFigure(tester, 'circle left 3/4; partners swing');
    await _tap(tester, _why(2));
    await _tap(tester, _correct);
    expect(find.text('circle left 3/4; partners swing'), findsOneWidget);
    await _tap(tester, _k('figure-0-menu').last);
    await _tap(tester, _k('figure-0-delete').last);
    await _tap(tester, _k('explain-line-save'));
    expect(_k('figure-2-summary'), findsNothing);
    expect(_why(1), findsOneWidget);

    // One step back brings both back, with what they say.
    await _tap(tester, _k('undo-button'));
    expect(_why(1), findsOneWidget);
    expect(
      _tooltip(tester, 2),
      'Why this figure was chosen\n'
      '"circle left 3/4; partners swing" matches the app\'s built-in rules. '
      'None of your learned figures were used.',
    );
    await _tap(tester, _k('redo-button'));
    final saved = await saveLessonsDance(tester, repos);
    expect([for (final f in saved) f.move], ['petronella', 'swing']);
  });

  testWidgets('what the caller wrote for this dance stays out of the rule', (
    tester,
  ) async {
    final repos = await pumpLessonsEditor(tester);
    await typeNewFigure(tester, 'neighbors swing');
    tester.widget<FigureListEditor>(find.byType(FigureListEditor)).drafts.single
      ..walkthroughOverride = 'my step'
      ..wordingOverride = 'my words';
    expect(_tooltip(tester, 0), isNot(contains('changed')));
    await _tap(tester, _why(0));
    await _tap(tester, _correct);
    await _choose(tester, 0, 'do si do');
    await _tap(tester, _k('explain-line-save'));
    final lesson = (await repos.wordingLessons.list()).single.taught!.lesson;
    expect(lesson.figures.single.move, 'do_si_do');
    expect(lesson.figures.single.walkthroughOverride, isNull);
    expect(lesson.figures.single.wordingOverride, isNull);
    expect(_tooltip(tester, 0), isNot(contains('changed')));
    // With it, the rule would be for this line only.
    await typeNewFigure(tester, 'partners swing');
    final saved = await saveLessonsDance(tester, repos);
    expect([for (final f in saved) f.move], ['do_si_do', 'do_si_do']);
    expect([for (final f in saved) f.walkthroughOverride], ['my step', null]);
  });

  testWidgets('it shows the figure with the caller\'s defaults', (
    tester,
  ) async {
    await pumpLessonsEditor(
      tester,
      moveDefaults: const {
        'swing': {'who': 'neighbors'},
      },
    );
    await typeNewFigure(tester, 'long lines (8) swing (8)');
    expect(await _reasons(tester, 1), contains('neighbor swing'));
  });

  testWidgets('a line with a figure that no rule can have says nothing', (
    tester,
  ) async {
    await pumpLessonsEditor(tester, ownToken: 'zz');
    await typeNewFigure(tester, 'circle left 3/4; partners swing');
    expect(_anyWhy, findsNWidgets(2));
    // Correcting the other alone would leave this one out of the rule.
    await _choose(tester, 1, 'zoom');
    expect(_anyWhy, findsNothing);
    await _tap(tester, _k('undo-button'));
    expect(_anyWhy, findsNWidgets(2));
  });

  testWidgets('what the Move box holds is entered before it is shown', (
    tester,
  ) async {
    await pumpLessonsEditor(
      tester,
      shorthand: ShorthandMapping(
        token: 'ps',
        figures: [
          Figure(move: 'swing', params: const {'who': 'partners'}),
        ],
      ),
    );
    await typeNewFigure(tester, 'circle left 3/4');
    await _tap(tester, _k('figure-0-summary'));
    await tester.enterText(_k('figure-0-move-input'), 'petronella');
    await _tap(tester, _why(0));
    expect(
      find.descendant(of: _dialog, matching: find.textContaining('changed')),
      findsOneWidget,
    );
    await _tap(tester, find.text('Close'));
    await tester.enterText(_k('figure-0-move-input'), 'ps');
    await _tap(tester, _why(0));
    // It is the shorthand's now, and nothing has a reason.
    expect(_dialog, findsNothing);
    expect(_anyWhy, findsNothing);
  });

  testWidgets('both progressions of a line stay', (tester) async {
    final repos = await pumpLessonsEditor(tester);
    await typeNewFigure(tester, 'circle left 3/4; partners swing');
    for (final row
        in tester
            .widget<FigureListEditor>(find.byType(FigureListEditor))
            .drafts) {
      row.progression = true;
    }
    await _tap(tester, _why(0));
    await _tap(tester, _correct);
    await _tap(tester, _k('explain-line-save'));
    final saved = await saveLessonsDance(tester, repos);
    expect([for (final f in saved) f.progression], [true, true]);
  });

  testWidgets('a figure changed since says so', (tester) async {
    await pumpLessonsEditor(tester);
    await typeNewFigure(tester, 'neighbors swing');
    const changed = 'You have changed the figure since then.';
    expect(_tooltip(tester, 0), isNot(contains(changed)));
    await _choose(tester, 0, 'petronella');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(_tooltip(tester, 0), endsWith(changed));
    expect((await _reasons(tester, 0)).first, endsWith(changed));
    await _tap(tester, find.text('Close'));
    await _tap(tester, _k('undo-button'));
    expect(_tooltip(tester, 0), isNot(contains(changed)));
  });

  testWidgets('nothing says there is a rule when it couldn\'t be saved', (
    tester,
  ) async {
    final repos = await pumpLessonsEditor(
      tester,
      keepError: StateError('no room'),
    );
    await typeNewFigure(tester, 'neighbors swing');
    await _tap(tester, _why(0));
    await _tap(tester, _correct);
    await _choose(tester, 0, 'do si do');
    await _tap(tester, _k('explain-line-save'));
    expect(_anyWhy, findsNothing);
    expect((await saveLessonsDance(tester, repos)).single.move, 'do_si_do');
  });

  testWidgets('a note of the line follows the dialect', (tester) async {
    final repos = await pumpLessonsEditor(tester);
    for (var i = 0; i < 2; i++) {
      await typeNewFigure(tester, 'petronella with robins clapping');
    }
    final scope = tester.widget<ActiveDialectScope>(
      find.byType(ActiveDialectScope),
    );
    (scope.notifier! as ValueNotifier<Dialect>).value = Dialect.leadsFollows;
    await tester.pumpAndSettle();
    expect(_tooltip(tester, 0), isNot(contains('changed')));
    await _tap(tester, _why(0));
    await _tap(tester, _correct);
    await _tap(tester, _k('explain-line-save'));
    final lesson = (await repos.wordingLessons.list()).single.taught!.lesson;
    expect(lesson.figures.single.note, 'with role2s clapping');
    // Typed over, those words go.
    await _choose(tester, 1, 'neighbors swing');
    final saved = await saveLessonsDance(tester, repos);
    expect([for (final f in saved) f.note], ['with role2s clapping', null]);
  });

  testWidgets('a shorthand typed over it takes its words out of the note', (
    tester,
  ) async {
    final repos = await pumpLessonsEditor(tester, ownToken: 'zz');
    await typeNewFigure(tester, 'petronella with a smile');
    await _choose(tester, 0, 'zz');
    final saved = (await saveLessonsDance(tester, repos)).single;
    expect(saved.isCustom, isTrue);
    expect(saved.note, isNull);
  });

  testWidgets('an English line names its dancers and not its bars', (
    tester,
  ) async {
    await pumpLessonsEditor(
      tester,
      form: DanceForm.ecd,
      dialect: Dialect.leadsFollows,
    );
    await typeNewFigure(tester, '1-8 partners side right');
    final reasons = await _reasons(tester, 0);
    expect(reasons, contains('who: partners'));
    expect(reasons.join('|'), isNot(contains('1-8"|')));
    expect(reasons, isNot(contains('no match found')));
    await _tap(tester, find.text('Close'));
    // A number that is part of the figure isn't its count.
    await typeNewFigure(tester, '2 hand turn partner');
    expect(await _reasons(tester, 1), contains('"2 hand turn"'));
  });

  testWidgets('rows with another between them are corrected in their places', (
    tester,
  ) async {
    final repos = await pumpLessonsEditor(tester);
    await typeNewFigure(tester, 'circle left 3/4; partners swing');
    await typeNewFigure(tester, 'petronella');
    final drafts = tester
        .widget<FigureListEditor>(find.byType(FigureListEditor))
        .drafts;
    drafts.insert(1, drafts.removeLast());
    await _tap(tester, _why(0));
    await _tap(tester, _correct);
    await _tap(tester, _k('explain-line-save'));
    final saved = await saveLessonsDance(tester, repos);
    expect([for (final f in saved) f.move], ['circle', 'petronella', 'swing']);
  });

  testWidgets('a note of the line stays in the rule when more is added', (
    tester,
  ) async {
    final repos = await pumpLessonsEditor(tester);
    await typeNewFigure(tester, 'neighbors swing with a smile');
    await _tap(tester, _k('figure-0-summary'));
    await tester.enterText(_k('figure-0-note'), 'with a smile, watch the band');
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    await _tap(tester, _why(0));
    await _tap(tester, _correct);
    await _tap(tester, _k('explain-line-save'));
    final lesson = (await repos.wordingLessons.list()).single.taught!.lesson;
    expect(lesson.figures.single.note, 'with a smile');
    final saved = await saveLessonsDance(tester, repos);
    expect(saved.single.note, 'with a smile; watch the band');
  });

  testWidgets('a part\'s note that is the group\'s own stays', (tester) async {
    final repos = await pumpLessonsEditor(tester);
    await typeNewFigure(tester, 'larks allemande left while robins turn alone');
    final group = tester
        .widget<FigureListEditor>(find.byType(FigureListEditor).first)
        .drafts
        .single;
    group.note = 'slow';
    group.containerChildren!.first.note = 'slow';
    await _tap(tester, _why(0));
    await _tap(tester, _correct);
    await _tap(tester, _k('explain-line-save'));
    final saved = (await saveLessonsDance(tester, repos)).single;
    expect(saved.note, 'slow');
    expect(saved.subFigures.first.note, 'slow');
  });

  testWidgets('a group that is in another says nothing', (tester) async {
    await pumpLessonsEditor(tester);
    await typeNewFigure(tester, 'larks allemande left while robins turn alone');
    expect(_anyWhy, findsOneWidget);
    final drafts = tester
        .widget<FigureListEditor>(find.byType(FigureListEditor).first)
        .drafts;
    final read = drafts.removeLast();
    drafts.add(
      FigureDraft(
        sequenceFigures: [
          read,
          FigureDraft(move: 'petronella'),
        ],
      ),
    );
    await typeNewFigure(tester, 'neighbors swing');
    await _tap(tester, _k('figure-0-summary'));
    expect(find.byType(FigureListEditor), findsAtLeastNWidgets(2));
    // Only the swing: nothing could put a correction in the group's place.
    expect(_anyWhy, findsOneWidget);
    expect(_why(1), findsOneWidget);
  });

  testWidgets('leaving the correction changes nothing', (tester) async {
    final repos = await pumpLessonsEditor(tester);
    await typeNewFigure(tester, 'neighbors swing');
    await _tap(tester, _why(0));
    await _tap(tester, _correct);
    await _tap(tester, find.byType(BackButton));
    expect(find.byType(ExplainLineScreen), findsNothing);
    expect(await repos.wordingLessons.list(), isEmpty);
    expect((await saveLessonsDance(tester, repos)).single.move, 'swing');
  });

  testWidgets('without the lessons no row says anything', (tester) async {
    await pumpLessonsEditor(tester, scope: false);
    await typeNewFigure(tester, 'neighbors swing');
    expect(_anyWhy, findsNothing);
  });
}
