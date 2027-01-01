// "Add figures from text" with what the caller has taught the app (ADR-015):
// pasted lines are read with it, and those that aren't read can be gone through
// in one list, if the caller wants to.
import 'dart:async';

import 'package:compendium_app/src/data/display_defaults.dart';
import 'package:compendium_app/src/screens/explain_line_screen.dart';
import 'package:compendium_app/src/screens/unread_lines_screen.dart';
import 'package:compendium_app/src/widgets/figure_list_editor.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/lessons_editor.dart';

final _swing = Figure(
  move: 'swing',
  params: const {'who': 'neighbors', 'beats': 8},
);
final _star = Figure(
  move: 'star',
  params: const {'hand': 'left', 'places': 4, 'beats': 8},
);

final _hey = testFigure(
  move: 'hey',
  params: {
    ...contraTaxonomy.effectiveParams(Figure(move: 'hey')),
    'pass1': 'role2s',
    'length': 'half',
    'shoulder': 'right',
  },
);

final _ask = find.byKey(const ValueKey('unread-lines-ask'));

Finder _line(String text) => find.byKey(ValueKey('unread-line-contra-$text'));

Future<void> _tap(WidgetTester tester, String key) async {
  await tester.tap(find.byKey(ValueKey(key)));
  await tester.pumpAndSettle();
}

/// Pastes [text] and adds its figures.
Future<void> _paste(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.byKey(const ValueKey('figure-add')));
  await _tap(tester, 'figure-add');
  await _tap(tester, 'figure-add-from-text');
  await tester.enterText(
    find.byKey(const ValueKey('figure-text-sheet-field')),
    text,
  );
  await tester.pumpAndSettle();
  await tester.ensureVisible(
    find.byKey(const ValueKey('figure-text-sheet-add')),
  );
  await _tap(tester, 'figure-text-sheet-add');
}

/// Opens the line [text] of the list, and gives [figures] as what it means.
Future<void> _explain(
  WidgetTester tester,
  String text,
  List<Figure> figures, {
  bool exactOnly = false,
}) async {
  await tester.tap(_line(text));
  await tester.pumpAndSettle();
  expect(find.byType(ExplainLineScreen), findsOneWidget);
  tester.state<NavigatorState>(find.byType(Navigator).last).pop<ExplainedLine>((
    figures: figures,
    exactOnly: exactOnly,
  ));
  await tester.pumpAndSettle();
}

List<Object?> _moves(List<Figure> figures) => [
  for (final f in figures) f.isCustom ? f.params['text'] : f.move,
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('pasted lines are read with the lessons, and nothing is asked '
      'when every line is read', (tester) async {
    final repos = await pumpLessonsEditor(
      tester,
      lessons: {
        'zork the wibble': [_swing],
      },
    );
    await _paste(tester, 'Zork the wibble\nstar left 1x');
    expect(_ask, findsNothing);
    // The rows say what they were read from.
    expect(find.byKey(const ValueKey('figure-0-why')), findsOneWidget);
    expect(find.byKey(const ValueKey('figure-1-why')), findsOneWidget);
    expect(_moves(await saveLessonsDance(tester, repos)), ['swing', 'star']);
    expect(await repos.wordingLessons.lastUsed(), hasLength(1));
  });

  testWidgets(
    'a pasted line with a shorthand for a figure of the caller\'s own is '
    'not split at its counts to read it with a lesson',
    (tester) async {
      final lessons = {
        'zork the wibble': [_swing],
      };
      const line = 'zork the wibble (8) circle left (8)';
      final repos = await pumpLessonsEditor(tester, lessons: lessons);
      await _paste(tester, line);
      expect(_moves(await saveLessonsDance(tester, repos)), [
        'swing',
        'circle',
      ]);
      await tester.pumpWidget(const SizedBox());

      await pumpLessonsEditor(
        tester,
        lessons: lessons,
        ownToken: 'circle left',
      );
      await _paste(tester, line);
      expect(_ask, findsOneWidget);
    },
  );

  testWidgets(
    'a figure chosen for a line starts with the caller\'s own default',
    (tester) async {
      final repos = await pumpLessonsEditor(tester);
      await repos.settings.set(
        kDefaultMoveParamOverridesKey,
        encodeMoveParamOverrides({
          'swing': {'beats': 16},
        }),
      );
      await _paste(tester, 'zork the wibble');
      await _tap(tester, 'unread-lines-review');
      await tester.tap(_line('zork the wibble'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.byType(ExplainLineScreen),
          matching: find.byKey(const ValueKey('figure-0-move-input')),
        ),
        'swing',
      );
      await tester.pumpAndSettle();
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      await _tap(tester, 'explain-line-save');
      final figures = await saveLessonsDance(tester, repos);
      expect(figures.single.params['beats'], 16);
    },
  );

  testWidgets('the app asks first, and Not now leaves the lines as text', (
    tester,
  ) async {
    final repos = await pumpLessonsEditor(tester);
    await _paste(tester, 'zork the wibble\nneighbors swing\nrobins blit');
    expect(_ask, findsOneWidget);
    expect(find.text("2 lines weren't recognized"), findsOneWidget);
    expect(find.byType(UnreadLinesScreen), findsNothing);
    await _tap(tester, 'unread-lines-not-now');
    expect(find.byType(UnreadLinesScreen), findsNothing);
    // Nor does each row ask then.
    expect(find.byKey(const ValueKey('unread-line-choose')), findsNothing);
    expect(_moves(await saveLessonsDance(tester, repos)), [
      'zork the wibble',
      'swing',
      'role2s blit',
    ]);
    expect(await repos.wordingLessons.list(), isEmpty);
  });

  testWidgets('the list has each line once, the commonest first, and an answer '
      'goes for every line like it', (tester) async {
    final repos = await pumpLessonsEditor(tester);
    await _paste(
      tester,
      'zork the wibble\n'
      'robins half hey right\n'
      'neighbors swing\n'
      'Robins half hey right\n'
      'larks full hey left\n'
      'blit',
    );
    expect(find.text("4 lines weren't recognized"), findsOneWidget);
    await _tap(tester, 'unread-lines-review');
    expect(
      tester
          .widgetList<ListTile>(
            find.descendant(
              of: find.byType(UnreadLinesScreen),
              matching: find.byType(ListTile),
            ),
          )
          .map((tile) => (tile.title! as Text).data),
      [
        'robins half hey right',
        'zork the wibble',
        'larks full hey left',
        'blit',
      ],
    );
    expect(find.text('Appears 2 times'), findsOneWidget);

    await _explain(tester, 'role2s half hey right', [_hey]);
    // Read from the answer about the other.
    expect(_line('role1s full hey left'), findsNothing);
    expect(
      find.text(
        'Saved. "robins half hey right" will be recognized from now on. '
        '1 other line was also recognized.',
      ),
      findsOneWidget,
    );
    expect(_line('zork the wibble'), findsOneWidget);
    // Leaving skips the rest.
    await _tap(tester, 'unread-lines-done');
    final figures = await saveLessonsDance(tester, repos);
    expect(_moves(figures), [
      'zork the wibble',
      'hey',
      'swing',
      'hey',
      'hey',
      'blit',
    ]);
    expect(figures[4].params['pass1'], 'role1s');
    expect(
      [
        for (final stored in await repos.wordingLessons.list())
          stored.taught!.lesson.text,
      ],
      ['role2s half hey right'],
    );
  });

  testWidgets('the list closes with its last line, and one undo step takes the '
      'answers back', (tester) async {
    final repos = await pumpLessonsEditor(tester);
    await _paste(tester, 'zork the wibble\nblit');
    await _tap(tester, 'unread-lines-review');
    await _explain(tester, 'zork the wibble', [_swing, _star]);
    expect(find.byType(UnreadLinesScreen), findsOneWidget);
    await _explain(tester, 'blit', [_star]);
    expect(find.byType(UnreadLinesScreen), findsNothing);
    expect(find.byKey(const ValueKey('figure-2-why')), findsOneWidget);
    await _tap(tester, 'undo-button');
    expect(
      [
        for (final row
            in tester
                .widget<FigureListEditor>(find.byType(FigureListEditor))
                .drafts)
          row.toFigure()!.params['text'],
      ],
      ['zork the wibble', 'blit'],
    );
    await _tap(tester, 'redo-button');
    expect(_moves(await saveLessonsDance(tester, repos)), [
      'swing',
      'star',
      'star',
    ]);
  });

  testWidgets('a line joined to the one above it stays joined when that is '
      'explained', (tester) async {
    final repos = await pumpLessonsEditor(tester);
    await _paste(tester, 'down zork\nface partner');
    await _tap(tester, 'unread-lines-review');
    await _explain(tester, 'down zork', [
      Figure(move: 'down_the_hall', params: const {'beats': 8}),
    ]);
    final figures = await saveLessonsDance(tester, repos);
    expect(_moves(figures), ['down_the_hall']);
  });

  testWidgets('a line of a dance card is explained with its count, and keeps '
      'its progression', (tester) async {
    final repos = await pumpLessonsEditor(tester);
    await _paste(tester, 'A1  zork; blit (16 beats) ¶');
    await _tap(tester, 'unread-lines-review');
    await _explain(tester, '(16) zork; blit', [_swing, _star, _star]);
    final figures = await saveLessonsDance(tester, repos);
    expect(_moves(figures), ['swing', 'star', 'star']);
    expect(figures.map((f) => f.progression), [false, false, true]);
  });

  testWidgets('a line of a dance card isn\'t split at its counts', (
    tester,
  ) async {
    final repos = await pumpLessonsEditor(
      tester,
      lessons: {
        'zork the wibble': [_swing],
      },
    );
    // The card writes `(8) zork the wibble (12) neighbor swing` so: the 8 is the
    // first figure's.
    const line = 'zork the wibble (12) neighbor swing (8 beats)';
    await _paste(tester, 'A1  $line\n$line');
    await _tap(tester, 'unread-lines-not-now');
    final figures = await saveLessonsDance(tester, repos);
    expect(_moves(figures), ['(8) zork the wibble (12) neighbor swing', line]);
    expect(figures.map((f) => f.params['beats']), [8, 8]);
  });

  testWidgets('an answer that can\'t be remembered still goes in the dance', (
    tester,
  ) async {
    final repos = await pumpLessonsEditor(
      tester,
      keepError: const WordingLessonLimitReached(),
    );
    await _paste(tester, 'zork the wibble');
    await _tap(tester, 'unread-lines-review');
    await _explain(tester, 'zork the wibble', [_swing]);
    expect(find.textContaining("this line couldn't be saved"), findsOneWidget);
    expect(find.textContaining('from now on'), findsNothing);
    // It doesn't say that a saved rule read it.
    expect(find.byKey(const ValueKey('figure-0-why')), findsNothing);
    expect(_moves(await saveLessonsDance(tester, repos)), ['swing']);
    expect(await repos.wordingLessons.list(), isEmpty);
  });

  testWidgets('the lines read again start where they did', (tester) async {
    // Bars of 3 beats in A, and of 2 in B.
    final repos = await pumpLessonsEditor(
      tester,
      form: DanceForm.ecd,
      phraseStructure: 'A:2*4*3 + B:1*8*2',
    );
    await _paste(tester, '1-4 lead up\nzork');
    await _tap(tester, 'unread-lines-review');
    await tester.tap(find.byKey(const ValueKey('unread-line-ecd-zork')));
    await tester.pumpAndSettle();
    tester
        .state<NavigatorState>(find.byType(Navigator).last)
        .pop<ExplainedLine>((
          figures: [
            Figure(move: 'ecd_set', params: const {'beats': 12}),
          ],
          exactOnly: false,
        ));
    await tester.pumpAndSettle();
    final figures = await saveLessonsDance(tester, repos);
    expect(_moves(figures), ['ecd_lead', 'ecd_set']);
    expect(figures.map((f) => f.beats), [12, 12]);
  });

  testWidgets(
    'a line that one of the caller\'s shorthands reads has no reason',
    (tester) async {
      await pumpLessonsEditor(
        tester,
        shorthand: ShorthandMapping(token: 'zk', figures: [_swing]),
      );
      await _paste(tester, 'zk\nneighbors swing');
      expect(find.byKey(const ValueKey('figure-0-why')), findsNothing);
      expect(find.byKey(const ValueKey('figure-1-why')), findsOneWidget);
    },
  );

  testWidgets('a rule for a whole line comes before a shorthand in it', (
    tester,
  ) async {
    final repos = await pumpLessonsEditor(
      tester,
      ownToken: 'zz',
      lessons: {
        'zz; neighbors swing': [_star],
      },
    );
    await _paste(tester, 'zz; neighbors swing\nzz');
    final figures = await saveLessonsDance(tester, repos);
    expect(figures, hasLength(2));
    expect(figures.first.move, 'star');
    expect(figures.last.move, isNot('star'));
  });

  testWidgets('a rule\'s figure has no Move default filled in', (tester) async {
    await pumpLessonsEditor(
      tester,
      moveDefaults: const {
        'swing': {'who': 'neighbors'},
      },
      lessons: {
        'zork the wibble': [
          Figure(move: 'swing', params: const {'beats': 8}),
        ],
      },
    );
    await _paste(tester, 'zork the wibble\nswing');
    final rows = tester
        .widget<FigureListEditor>(find.byType(FigureListEditor))
        .drafts;
    expect([for (final row in rows) row.move], ['swing', 'swing']);
    expect([for (final row in rows) row.params['who']], [null, 'neighbors']);
  });

  testWidgets('a line that keeps a shorthand of the caller\'s own has no '
      'suggestion, and stays on the list', (tester) async {
    await pumpLessonsEditor(tester, ownToken: 'zz');
    await _paste(tester, 'zork the wibble\nzork the wibble; zz');
    await _tap(tester, 'unread-lines-review');
    await _explain(tester, 'zork the wibble', [_swing]);
    expect(_line('zork the wibble; zz'), findsOneWidget);
    expect(find.textContaining('also recognized'), findsNothing);
    await tester.tap(_line('zork the wibble; zz'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<ExplainLineScreen>(find.byType(ExplainLineScreen)).guess,
      isEmpty,
    );
  });

  testWidgets('a line with a shorthand in it has no guess that ignores it', (
    tester,
  ) async {
    await pumpLessonsEditor(
      tester,
      lessons: {
        'partner swing; robins half hey right': [
          _swing.copyWith(params: const {'who': 'partners', 'beats': 8}),
          _hey,
        ],
      },
      shorthand: ShorthandMapping(token: 'neighbor swing', figures: [_star]),
    );
    await _paste(tester, 'neighbor swing; larks half hey right');
    await _tap(tester, 'unread-lines-review');
    await tester.tap(_line('neighbor swing; role1s half hey right'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<ExplainLineScreen>(find.byType(ExplainLineScreen)).guess,
      isEmpty,
    );
  });

  testWidgets('a suggestion is filled in with what it leaves open', (
    tester,
  ) async {
    await pumpLessonsEditor(
      tester,
      lessons: {
        'robins half hey right': [_hey],
      },
    );
    await _paste(tester, 'half hey left');
    await _tap(tester, 'unread-lines-review');
    await tester.tap(_line('half hey left'));
    await tester.pumpAndSettle();
    final screen = tester.widget<ExplainLineScreen>(
      find.byType(ExplainLineScreen),
    );
    expect(screen.guess.single.params['shoulder'], 'left');
    expect(screen.guessTaught, {0});
    expect(screen.leftOpen, isNotEmpty);
    expect(screen.isExisting, isFalse);
  });

  testWidgets('a line with its bars lasts those of the dance', (tester) async {
    final repos = await pumpLessonsEditor(
      tester,
      form: DanceForm.ecd,
      lessonsForm: DanceForm.ecd,
      phraseStructure: 'A:2*4*3 + B:1*8*2',
      lessons: {
        '1-4 zork': [
          Figure(move: 'ecd_set', params: const {'beats': 8}),
        ],
      },
    );
    await _paste(tester, '1-4 zork');
    final figures = await saveLessonsDance(tester, repos);
    expect((figures.single.move, figures.single.beats), ('ecd_set', 12));
  });

  testWidgets('a line that differs only in where it is divided is asked about '
      'when the answer does not read it', (tester) async {
    await pumpLessonsEditor(tester);
    await _paste(tester, 'zork; blit\nzork blit');
    await _tap(tester, 'unread-lines-review');
    expect(find.text('Appears 2 times'), findsOneWidget);
    await _explain(tester, 'zork; blit', [_swing, _star]);
    expect(_line('zork blit'), findsOneWidget);
    expect(find.text('Appears 2 times'), findsNothing);
    expect(find.textContaining('also recognized'), findsNothing);
    expect(
      Focus.of(tester.element(find.text('zork blit'))).hasPrimaryFocus,
      isTrue,
    );
  });

  testWidgets('an answer moves where the lines after it start', (tester) async {
    await pumpLessonsEditor(
      tester,
      form: DanceForm.ecd,
      phraseStructure: 'A:1*4*3 + B:2*8*2',
    );
    await _paste(tester, 'zork\n5-8 blit');
    await _tap(tester, 'unread-lines-review');
    Future<(int, int?)> opened(String line) async {
      await tester.tap(find.byKey(ValueKey('unread-line-ecd-$line')));
      await tester.pumpAndSettle();
      final screen = tester.widget<ExplainLineScreen>(
        find.byType(ExplainLineScreen),
      );
      return (screen.startBeat, screen.count);
    }

    // A line left as text lasts 8 beats, and A 12.
    expect(await opened('5-8 blit'), (8, 10));
    tester.state<NavigatorState>(find.byType(Navigator).last).pop();
    await tester.pumpAndSettle();
    await opened('zork');
    tester
        .state<NavigatorState>(find.byType(Navigator).last)
        .pop<ExplainedLine>((
          figures: [
            Figure(move: 'ecd_set', params: const {'beats': 12}),
          ],
          exactOnly: false,
        ));
    await tester.pumpAndSettle();
    expect(await opened('5-8 blit'), (12, 8));
  });

  testWidgets('an answer that is kept late leaves the focus to the screen '
      'opened since', (tester) async {
    final kept = Completer<void>();
    await pumpLessonsEditor(tester, keepAfter: kept.future);
    await _paste(tester, 'zork\nblit\nflurb');
    await _tap(tester, 'unread-lines-review');
    await _explain(tester, 'zork', [_swing]);
    await tester.tap(_line('blit'));
    await tester.pumpAndSettle();
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    kept.complete();
    await tester.pumpAndSettle();
    expect(find.textContaining('from now on'), findsOneWidget);
    expect(FocusManager.instance.primaryFocus, isA<FocusScopeNode>());
  });

  for (final isKept in [true, false]) {
    testWidgets('a line whose rule is still being saved when the list closes '
        '${isKept ? 'says why once it is' : 'never says that a rule read it if '
                  'it can\'t be'}', (tester) async {
      final kept = Completer<void>();
      await pumpLessonsEditor(
        tester,
        keepAfter: kept.future,
        keepError: isKept ? null : const WordingLessonLimitReached(),
      );
      await _paste(tester, 'zork\nblit');
      await _tap(tester, 'unread-lines-review');
      await _explain(tester, 'zork', [_swing]);
      await _tap(tester, 'unread-lines-done');
      expect(find.byKey(const ValueKey('figure-0-why')), findsNothing);
      kept.complete();
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('figure-0-why')),
        isKept ? findsOneWidget : findsNothing,
      );
    });
  }

  testWidgets('a figure is chosen as for the dance', (tester) async {
    await pumpLessonsEditor(
      tester,
      form: DanceForm.ecd,
      phraseStructure: 'A:2*4*3 + B:1*8*2',
    );
    await _paste(tester, '1-4 lead up\n5-8 zork');
    await _tap(tester, 'unread-lines-review');
    await tester.tap(find.byKey(const ValueKey('unread-line-ecd-5-8 zork')));
    await tester.pumpAndSettle();
    final screen = tester.widget<ExplainLineScreen>(
      find.byType(ExplainLineScreen),
    );
    expect(
      (screen.mixer, screen.startBeat, screen.count, screen.timing != null),
      (false, 12, 12, true),
    );
  });

  testWidgets('without what the caller has taught the app, nothing is asked', (
    tester,
  ) async {
    await pumpLessonsEditor(tester, scope: false);
    await _paste(tester, 'zork the wibble');
    expect(_ask, findsNothing);
    expect(find.text('zork the wibble'), findsOneWidget);
  });
}
