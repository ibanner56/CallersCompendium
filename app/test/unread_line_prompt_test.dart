// A line typed in the dance editor that the app can't read (ADR-015): it says
// so under the row and asks which figure it is, and reads the line and others
// like it from the answer on.
import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/wording_lessons_scope.dart';
import 'package:compendium_app/src/screens/dance_editor_screen.dart';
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

final _choose = _k('unread-line-choose');
final _skip = _k('unread-line-skip');

final _hey = testFigure(
  move: 'hey',
  params: {
    ...contraTaxonomy.effectiveParams(Figure(move: 'hey')),
    'pass1': 'role2s',
    'length': 'half',
    'shoulder': 'right',
  },
);

/// Chooses what the first line that asks means, and lets its message pass.
Future<void> _answer(
  WidgetTester tester,
  List<Figure> figures, {
  bool exactOnly = false,
}) async {
  await tester.tap(_choose.first);
  await tester.pumpAndSettle();
  tester.state<NavigatorState>(find.byType(Navigator).last).pop<ExplainedLine>((
    figures: figures,
    exactOnly: exactOnly,
  ));
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String key) async {
  await tester.tap(_k(key));
  await tester.pumpAndSettle();
}

Future<void> _pickType(WidgetTester tester, String label) async {
  await _tap(tester, 'setup-summary');
  await _tap(tester, 'form-field');
  await tester.tap(find.text(label).last);
  await tester.pumpAndSettle();
}

Future<void> _useDialect(WidgetTester tester, Dialect dialect) async {
  final scope = tester.widget<ActiveDialectScope>(
    find.byType(ActiveDialectScope),
  );
  (scope.notifier! as ValueNotifier<Dialect>).value = dialect;
  await tester.pumpAndSettle();
}

final _gems = Dialect(
  name: 'Gems',
  roles: const {
    'role1': RoleTerm('ruby', plural: 'rubies'),
    'role2': RoleTerm('jet', plural: 'jets'),
  },
);

void main() {
  testWidgets('a line the app reads is not asked about', (tester) async {
    await pumpLessonsEditor(tester);
    await typeNewFigure(tester, 'neighbors swing');
    expect(_choose, findsNothing);
  });

  testWidgets('one it can\'t read is, and Keep as text leaves it as text', (
    tester,
  ) async {
    final repos = await pumpLessonsEditor(tester);
    await typeNewFigure(tester, 'robins half hey right');
    expect(find.text('This line wasn\'t recognized.'), findsOneWidget);
    expect(find.text('Create a rule'), findsOneWidget);
    await tester.tap(_skip);
    await tester.pumpAndSettle();
    expect(_skip, findsNothing);
    final figure = (await saveLessonsDance(tester, repos)).single;
    expect(figure.isCustom, isTrue);
    expect(figure.params['text'], 'role2s half hey right');
    expect(await repos.wordingLessons.list(), isEmpty);
  });

  testWidgets('each such line is asked about on its own', (tester) async {
    await pumpLessonsEditor(tester);
    await typeNewFigure(tester, 'robins half hey right');
    await typeNewFigure(tester, 'pass the ocean waves');
    expect(_choose, findsNWidgets(2));
    await tester.tap(_skip.first);
    await tester.pumpAndSettle();
    expect(_choose, findsOneWidget);
  });

  testWidgets('the answer takes its place, and is used from then on', (
    tester,
  ) async {
    final repos = await pumpLessonsEditor(tester);
    await typeNewFigure(tester, 'robins half hey right');
    await tester.tap(_choose);
    await tester.pumpAndSettle();
    expect(find.byType(ExplainLineScreen), findsOneWidget);
    // The first figure is there to fill in, with the keyboard on it.
    final move = _k('figure-0-move-input').last;
    expect(
      tester
          .widget<EditableText>(
            find.descendant(
              of: move,
              matching: find.byType(EditableText),
              matchRoot: true,
            ),
          )
          .focusNode
          .hasFocus,
      isTrue,
    );
    await tester.enterText(move, 'hey');
    await tester.pumpAndSettle();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    await tester.tap(_k('explain-line-save'));
    await tester.pumpAndSettle();

    expect(find.byType(ExplainLineScreen), findsNothing);
    expect(_choose, findsNothing);
    expect(
      find.text(
        'Saved. "robins half hey right" will be recognized from now on.',
      ),
      findsOneWidget,
    );
    final lesson = (await repos.wordingLessons.list()).single.taught!;
    expect(lesson.lesson.text, 'role2s half hey right');
    expect(lesson.form, DanceForm.contra);

    await typeNewFigure(tester, 'robins half hey right');
    expect(_choose, findsNothing);
    final figures = await saveLessonsDance(tester, repos);
    expect(figures.map((f) => f.move), ['hey', 'hey']);
  });

  testWidgets('one typed over a figure is asked about in its place', (
    tester,
  ) async {
    final repos = await pumpLessonsEditor(tester);
    await typeNewFigure(tester, 'neighbors swing');
    await typeNewFigure(tester, 'ladies chain');
    Future<void> typeOver(String line) async {
      await tester.tap(_k('figure-0-summary'));
      await tester.pumpAndSettle();
      await tester.enterText(_k('figure-0-move-input'), line);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
    }

    await typeOver('robins half hey right');
    expect(_choose, findsOneWidget);
    await tester.tap(_choose);
    await tester.pumpAndSettle();
    tester
        .state<NavigatorState>(find.byType(Navigator).last)
        .pop<ExplainedLine>((figures: [_hey], exactOnly: false));
    await tester.pumpAndSettle();
    expect(_choose, findsNothing);
    // The lesson is used here too.
    await typeOver('larks full hey left');
    expect(_choose, findsNothing);
    final figures = await saveLessonsDance(tester, repos);
    expect(figures.map((f) => f.move), ['hey', 'chain']);
    expect(figures.first.params['pass1'], 'role1s');
  });

  testWidgets('a similar line is read with no question', (tester) async {
    final repos = await pumpLessonsEditor(
      tester,
      lessons: {
        'role2s half hey right': [_hey],
      },
    );
    await typeNewFigure(tester, 'larks full hey left');
    expect(_choose, findsNothing);
    final figure = (await saveLessonsDance(tester, repos)).single;
    expect(figure.move, 'hey');
    expect(figure.params['pass1'], 'role1s');
    expect(figure.params['length'], 'full');
    expect(figure.params['shoulder'], 'left');
    expect(await repos.wordingLessons.lastUsed(), hasLength(1));
  });

  testWidgets('one the app has a guess about is asked with the guess', (
    tester,
  ) async {
    final repos = await pumpLessonsEditor(
      tester,
      lessons: {
        'role2s half hey right': [_hey],
      },
    );
    // It leaves out who starts.
    await typeNewFigure(tester, 'half hey left');
    expect(find.text('This line has a possible match.'), findsOneWidget);
    await tester.tap(_choose);
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Not stated in the line: first pass'),
      findsOneWidget,
    );
    await tester.tap(_k('explain-line-save'));
    await tester.pumpAndSettle();
    // Accepting the guess is a lesson too.
    final texts = [
      for (final stored in await repos.wordingLessons.list())
        stored.taught!.lesson.text,
    ];
    expect(texts, ['role2s half hey right', 'half hey left']);
    final figure = (await saveLessonsDance(tester, repos)).single;
    expect(figure.params['shoulder'], 'left');
  });

  testWidgets('leaving the question leaves the row and its notice', (
    tester,
  ) async {
    final repos = await pumpLessonsEditor(tester);
    await typeNewFigure(tester, 'robins half hey right');
    await tester.tap(_choose);
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(_choose, findsOneWidget);
    expect(await repos.wordingLessons.list(), isEmpty);
  });

  testWidgets('a lesson for another form is not used', (tester) async {
    await pumpLessonsEditor(
      tester,
      lessons: {
        'role2s half hey right': [_hey],
      },
      lessonsForm: DanceForm.ecd,
    );
    await typeNewFigure(tester, 'robins half hey right');
    expect(_choose, findsOneWidget);
  });

  testWidgets('when it can\'t be remembered, that is said', (tester) async {
    final repos = await pumpLessonsEditor(tester);
    for (var i = 0; i < wordingLessonMaxCount; i++) {
      await repos.settings.set('$wordingLessonKeyPrefix$i', {'v': 99});
    }
    await typeNewFigure(tester, 'robins half hey right');
    await tester.tap(_choose);
    await tester.pumpAndSettle();
    tester
        .state<NavigatorState>(find.byType(Navigator).last)
        .pop<ExplainedLine>((figures: [_hey], exactOnly: false));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('reached the limit of 1,000 learned figures'),
      findsOneWidget,
    );
    expect(find.textContaining('from now on'), findsNothing);
    expect((await saveLessonsDance(tester, repos)).single.move, 'hey');
  });

  testWidgets('a line that is only a count isn\'t asked about', (tester) async {
    await pumpLessonsEditor(tester);
    await typeNewFigure(tester, '(8)');
    expect(_k('figure-0-summary'), findsOneWidget);
    expect(_choose, findsNothing);
  });

  testWidgets('nor is the text of a shorthand', (tester) async {
    await pumpLessonsEditor(
      tester,
      shorthand: ShorthandMapping(
        token: 'zz',
        figures: [
          testFigure(
            move: customMove,
            params: const {'text': 'wait for the music'},
          ),
        ],
      ),
    );
    await typeNewFigure(tester, 'zz');
    expect(find.textContaining('wait for the music'), findsWidgets);
    expect(_choose, findsNothing);
  });

  testWidgets('a text changed since is no longer asked about', (tester) async {
    await pumpLessonsEditor(tester);
    await typeNewFigure(tester, 'robins half hey right');
    expect(_choose, findsOneWidget);
    await tester.tap(_k('figure-0-summary'));
    await tester.pumpAndSettle();
    await tester.enterText(_k('figure-0-text'), 'something else');
    await tester.pumpAndSettle();
    expect(_choose, findsNothing);
  });

  testWidgets('leaving the box asks too, and keeps the row open', (
    tester,
  ) async {
    await pumpLessonsEditor(tester);
    await tester.enterText(
      await addEmptyFigure(tester),
      'robins half hey right',
    );
    await tester.pumpAndSettle();
    FocusManager.instance.primaryFocus!.unfocus();
    await tester.pumpAndSettle();
    expect(_choose, findsOneWidget);
    expect(_k('figure-0-text'), findsOneWidget);
  });

  testWidgets('the question is still there after scrolling away', (
    tester,
  ) async {
    await pumpLessonsEditor(tester);
    await typeNewFigure(tester, 'robins half hey right');
    await tester.binding.setSurfaceSize(const Size(400, 400));
    await tester.pumpAndSettle();
    final form = tester.state<ScrollableState>(find.byType(Scrollable).first);
    await tester.ensureVisible(_choose);
    await tester.pumpAndSettle();
    final at = form.position.pixels;
    form.position.jumpTo(form.position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(_choose, findsNothing);
    form.position.jumpTo(at);
    await tester.pumpAndSettle();
    expect(_choose, findsOneWidget);
  });

  testWidgets('a screen reader hears the question', (tester) async {
    final heard = <String>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMessageHandler(SystemChannels.accessibility.name, (
      message,
    ) async {
      final decoded = SystemChannels.accessibility.codec.decodeMessage(message);
      if (decoded case {
        'type': 'announce',
        'data': {'message': final String text},
      }) {
        heard.add(text);
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMessageHandler(
        SystemChannels.accessibility.name,
        null,
      ),
    );
    await pumpLessonsEditor(tester);
    await typeNewFigure(tester, 'neighbors swing');
    expect(heard.last, isNot(contains('recognize')));
    await typeNewFigure(tester, 'robins half hey right');
    expect(heard.last, endsWith('This line wasn\'t recognized.'));
  });

  testWidgets(
    'the line is shown as it was typed, and kept in the app\'s words',
    (tester) async {
      final repos = await pumpLessonsEditor(
        tester,
        dialect: _gems,
        lessons: {
          'role2s half hey right': [_hey],
        },
      );
      // Read, and guessed at, in the caller's own words for the roles.
      await typeNewFigure(tester, 'rubies full hey left');
      expect(_choose, findsNothing);
      await typeNewFigure(tester, 'JETS half hey (8)');
      expect(find.text('Review match'), findsOneWidget);
      await tester.tap(_choose);
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(_k('explain-line-text')).data,
        'JETS half hey (8)',
      );
      await tester.tap(_k('explain-line-exact-only'));
      await tester.pumpAndSettle();
      await tester.tap(_k('explain-line-save'));
      await tester.pumpAndSettle();
      final lesson = (await repos.wordingLessons.list()).last.taught!.lesson;
      expect(lesson.text, 'role2s half hey (8)');
      expect(lesson.exactOnly, isTrue);
    },
  );

  testWidgets('it is shown so in role words that aren\'t the caller\'s', (
    tester,
  ) async {
    await pumpLessonsEditor(tester);
    await typeNewFigure(tester, 'gents half hey right');
    await tester.tap(_choose);
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(_k('explain-line-text')).data,
      'gents half hey right',
    );
  });

  testWidgets('another row with the line explained is no use of its rule', (
    tester,
  ) async {
    final repos = await pumpLessonsEditor(tester);
    await typeNewFigure(tester, 'zork the wibble');
    await typeNewFigure(tester, 'neighbor swing');
    await typeNewFigure(tester, 'zork the wibble');
    await _answer(tester, [_hey]);
    final figures = await saveLessonsDance(tester, repos);
    expect(figures.map((f) => f.move), ['hey', 'swing', 'hey']);
    expect(await repos.wordingLessons.lastUsed(), isEmpty);
  });

  testWidgets('one answer reads the other lines like it that wait', (
    tester,
  ) async {
    final repos = await pumpLessonsEditor(tester);
    await typeNewFigure(tester, 'robins half hey right');
    await typeNewFigure(tester, 'zork the ocean');
    await typeNewFigure(tester, 'larks full hey left');
    await typeNewFigure(tester, 'larks half hey right');
    await tester.tap(_skip.last);
    await tester.pumpAndSettle();
    await _answer(tester, [_hey]);
    expect(
      find.text(
        'Saved. "robins half hey right" will be recognized from now on. '
        '1 other line was also recognized.',
      ),
      findsOneWidget,
    );
    // The one it still can't read asks on, and the one left as text stays.
    expect(_choose, findsOneWidget);
    final figures = await saveLessonsDance(tester, repos);
    expect(figures.map((f) => f.move), ['hey', customMove, 'hey', customMove]);
    expect(figures[2].params['pass1'], 'role1s');
    expect(await repos.wordingLessons.lastUsed(), hasLength(1));
  });

  testWidgets('which is undone by itself, and then left alone', (tester) async {
    final repos = await pumpLessonsEditor(tester);
    await typeNewFigure(tester, 'robins half hey right');
    await typeNewFigure(tester, 'zork the ocean');
    await typeNewFigure(tester, 'larks full hey left');
    await _answer(tester, [_hey]);
    expect(_choose, findsOneWidget);
    await _tap(tester, 'undo-button');
    expect(_choose, findsNWidgets(2));
    await _answer(tester, [_hey], exactOnly: true);
    expect(find.text('Review match'), findsOneWidget);
    final figures = await saveLessonsDance(tester, repos);
    expect(figures.map((f) => f.move), ['hey', 'hey', customMove]);
  });

  testWidgets('an answer for only that line reads no other', (tester) async {
    await pumpLessonsEditor(tester);
    await typeNewFigure(tester, 'robins half hey right');
    await typeNewFigure(tester, 'larks full hey left');
    await _answer(tester, [_hey], exactOnly: true);
    expect(_choose, findsOneWidget);
    expect(find.textContaining('other line'), findsNothing);
  });

  testWidgets('undoing an answer asks again, with that answer filled in', (
    tester,
  ) async {
    await pumpLessonsEditor(tester);
    await typeNewFigure(tester, 'robins half hey right');
    // So nothing similar is read, and only the line itself gives the answer.
    await _answer(tester, [_hey], exactOnly: true);
    expect(_choose, findsNothing);
    await _tap(tester, 'undo-button');
    await tester.tap(find.text('Review match'));
    await tester.pumpAndSettle();
    final screen = tester.widget<ExplainLineScreen>(
      find.byType(ExplainLineScreen),
    );
    expect(screen.guess.single.move, 'hey');
    // Saved as it is, the lesson is still for that line only.
    expect(screen.exactOnly, isTrue);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await _tap(tester, 'redo-button');
    expect(_choose, findsNothing);
  });

  testWidgets(
    'undoing something else asks on, but not about one left as text',
    (tester) async {
      await pumpLessonsEditor(tester);
      await typeNewFigure(tester, 'robins half hey right');
      await typeNewFigure(tester, 'zork the ocean');
      await typeNewFigure(tester, 'neighbors swing');
      await tester.tap(_skip.first);
      await tester.pumpAndSettle();
      await _tap(tester, 'undo-button');
      expect(_choose, findsOneWidget);
      await _answer(tester, [_hey]);
      expect(_choose, findsNothing);
      expect(find.text('robins half hey right'), findsOneWidget);
    },
  );

  testWidgets('changing the dance\'s type leaves the question', (tester) async {
    final repos = await pumpLessonsEditor(
      tester,
      lessons: {
        'role2s half hey right': [_hey],
      },
    );
    await typeNewFigure(tester, 'half hey left');
    expect(find.text('Review match'), findsOneWidget);
    // The guess is from contra dances.
    await _pickType(tester, 'Square');
    expect(find.text('Create a rule'), findsOneWidget);
    await _answer(tester, [
      testFigure(
        move: 'swing',
        params: squareTaxonomy.effectiveParams(Figure(move: 'swing')),
      ),
    ]);
    expect(
      (await repos.wordingLessons.list()).last.taught!.form,
      DanceForm.square,
    );
    expect((await saveLessonsDance(tester, repos)).single.move, 'swing');
  });

  testWidgets(
    'changing the dialect does too, and shows the line in its words',
    (tester) async {
      final repos = await pumpLessonsEditor(tester, dialect: _gems);
      await typeNewFigure(tester, 'jets half hey right');
      await _useDialect(tester, Dialect.larksRobins);
      await tester.tap(_choose);
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(_k('explain-line-text')).data,
        'robins half hey right',
      );
      await tester.pageBack();
      await tester.pumpAndSettle();
      await _answer(tester, [_hey]);
      expect(
        (await repos.wordingLessons.list()).single.taught!.lesson.text,
        'role2s half hey right',
      );
      expect((await saveLessonsDance(tester, repos)).single.move, 'hey');
    },
  );

  testWidgets('a long line is cut short in the message', (tester) async {
    await pumpLessonsEditor(tester);
    final long = 'robins half hey right ${'and zork ' * 20}';
    await typeNewFigure(tester, long);
    await _answer(tester, [_hey]);
    expect(
      find.text(
        'Saved. "robins half hey right and zork and zork and zork and zork '
        'an…" will be recognized from now on.',
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    'a line with a shorthand for a figure of the caller\'s own is not '
    'split at its counts to read it with a lesson',
    (tester) async {
      final lessons = {
        'zork': [
          Figure(move: 'swing', params: const {'who': 'neighbors', 'beats': 8}),
        ],
      };
      const lines = [
        'zork (8) circle left (8)',
        'zork; ladies chain (8) circle left (8)',
      ];
      final repos = await pumpLessonsEditor(tester, lessons: lessons);
      for (final line in lines) {
        await typeNewFigure(tester, line);
      }
      expect(_choose, findsNothing);
      expect(
        [for (final f in await saveLessonsDance(tester, repos)) f.move],
        ['swing', 'circle', 'swing', 'chain', 'circle'],
      );
      await tester.pumpWidget(const SizedBox());

      await pumpLessonsEditor(
        tester,
        lessons: lessons,
        ownToken: 'circle left',
      );
      for (final line in lines) {
        await typeNewFigure(tester, line);
      }
      expect(_choose, findsNWidgets(2));
    },
  );

  testWidgets(
    'nor is one with such a shorthand between semicolons read a figure at a '
    'time with a lesson, but it can be explained whole',
    (tester) async {
      final repos = await pumpLessonsEditor(
        tester,
        lessons: {
          'zork': [
            Figure(
              move: 'swing',
              params: const {'who': 'neighbors', 'beats': 8},
            ),
          ],
        },
        ownToken: 'circle left',
      );
      for (final line in [
        'zork; circle left',
        'zork (8); circle left (8)',
        'zork; ladies chain; circle left;',
      ]) {
        await typeNewFigure(tester, line);
      }
      expect(_choose, findsNWidgets(3));
      await tester.tap(_choose.first);
      await tester.pumpAndSettle();
      tester
          .state<NavigatorState>(find.byType(Navigator).last)
          .pop<ExplainedLine>((figures: [_hey], exactOnly: false));
      await tester.pumpAndSettle();
      expect(_choose, findsNWidgets(2));
      await typeNewFigure(tester, 'zork; circle left');
      expect(_choose, findsNWidgets(2));
      final moves = [
        for (final f in await saveLessonsDance(tester, repos)) f.move,
      ];
      expect(moves, ['hey', customMove, customMove, 'hey']);
    },
  );

  testWidgets('an explained line comes before such a shorthand in it', (
    tester,
  ) async {
    final repos = await pumpLessonsEditor(
      tester,
      lessons: {
        'ladies chain; zork': [_hey],
        'zork': [_hey],
      },
      ownToken: 'zork',
    );
    await typeNewFigure(tester, 'ladies chain; zork');
    // But not before one for the whole line.
    await typeNewFigure(tester, 'zork');
    await typeNewFigure(tester, 'zork (8)');
    final figures = await saveLessonsDance(tester, repos);
    expect(figures, hasLength(3));
    expect(figures.first.move, 'hey');
    expect(figures.skip(1).map((f) => f.move), everyElement(isNot('hey')));
  });

  testWidgets('a value the caller left out stays out when the line is read', (
    tester,
  ) async {
    final balance = Figure(move: 'balance', params: const {'beats': 4});
    final repos = await pumpLessonsEditor(
      tester,
      moveDefaults: {
        'balance': {'formation': 'ring'},
      },
    );
    await typeNewFigure(tester, 'zork');
    await typeNewFigure(tester, 'zork; circle left 3/4');
    await _answer(tester, [balance]);
    await typeNewFigure(tester, 'zork');
    // The app's own reading of a balance has the default.
    await typeNewFigure(tester, 'balance');
    final figures = await saveLessonsDance(tester, repos);
    expect(
      [
        for (final f in figures)
          if (f.move == 'balance') f.params['formation'],
      ],
      [null, null, null, 'ring'],
    );
  });

  testWidgets('a line that waits has the guess of a lesson that arrives', (
    tester,
  ) async {
    await pumpLessonsEditor(tester);
    await typeNewFigure(tester, 'robins half hey right');
    expect(find.text('Create a rule'), findsOneWidget);
    // As one from another device does.
    final lessons = WordingLessonsScope.maybeReadOf(
      tester.element(find.byType(DanceEditorScreen)),
    )!;
    await lessons.teach(
      text: 'robins half hey right',
      figures: [_hey],
      form: DanceForm.contra,
    );
    await tester.pumpAndSettle();
    expect(find.text('Review match'), findsOneWidget);
  });

  testWidgets('a shorthand means what the caller made it for', (tester) async {
    final repos = await pumpLessonsEditor(
      tester,
      lessons: {
        'zz': [_hey],
      },
      shorthand: ShorthandMapping(
        token: 'zz',
        figures: [
          Figure(move: 'petronella', params: const {'beats': 8}),
        ],
      ),
    );
    await typeNewFigure(tester, 'zz');
    await typeNewFigure(tester, 'zz (8)');
    expect((await saveLessonsDance(tester, repos)).map((f) => f.move), [
      'petronella',
      'petronella',
    ]);
  });

  for (final (form, structure, line, beats) in [
    (DanceForm.ecd, '2*8*3', '1-4 blorp', 12),
    (DanceForm.ecd, '', '13 - 16 blorp', 8),
    (DanceForm.ecd, '2*8*3', '1-4 blorp (8)', 12),
    // The usual beats of a circle: a contra line has no bars.
    (DanceForm.contra, '', '1 - 4 blorp', 8),
    (DanceForm.contra, '', '4 zork the wave', 4),
  ]) {
    testWidgets('the count of "$line" goes to the figure', (tester) async {
      final repos = await pumpLessonsEditor(
        tester,
        form: form,
        phraseStructure: structure,
      );
      await typeNewFigure(tester, line);
      await tester.tap(_choose);
      await tester.pumpAndSettle();
      final screen = tester.widget<ExplainLineScreen>(
        find.byType(ExplainLineScreen),
      );
      expect(screen.timing != null, form == DanceForm.ecd);
      final box = find.descendant(
        of: find.byType(ExplainLineScreen),
        matching: _k('figure-0-move-input'),
      );
      await tester.enterText(box, 'circle');
      await tester.pumpAndSettle();
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      await tester.tap(_k('explain-line-save'));
      await tester.pumpAndSettle();
      final figure = (await saveLessonsDance(tester, repos)).single;
      expect(figure.move, isNot(customMove));
      expect(figure.beats, beats);
    });
  }

  testWidgets('the count is that of the bars the dance has now', (
    tester,
  ) async {
    await pumpLessonsEditor(tester, form: DanceForm.ecd);
    await typeNewFigure(tester, '1-4 blorp');
    final editor = tester.widget<FigureListEditor>(
      find.byType(FigureListEditor),
    );
    expect(editor.drafts.single.params['beats'], 8);
    // Set directly, since its panel is folded away.
    final meter = tester.widget<TextField>(
      find.descendant(
        of: find.byKey(const ValueKey('meter-field'), skipOffstage: false),
        matching: find.byType(TextField, skipOffstage: false),
        skipOffstage: false,
      ),
    );
    meter.controller!.text = '3/2';
    meter.onChanged!('3/2');
    await tester.pumpAndSettle();
    await tester.tap(_choose);
    await tester.pumpAndSettle();
    final screen = tester.widget<ExplainLineScreen>(
      find.byType(ExplainLineScreen),
    );
    expect(screen.count, 12);
  });

  testWidgets('a guess that lasts another time than its line says so', (
    tester,
  ) async {
    await pumpLessonsEditor(
      tester,
      lessons: {
        '8 robins half hey right': [_hey],
      },
    );
    await typeNewFigure(tester, '8 larks full hey left');
    await tester.tap(find.text('Review match'));
    await tester.pumpAndSettle();
    expect(find.textContaining('line says 8 beats'), findsOneWidget);
  });

  testWidgets('a line with a shorthand in it has no guess that ignores it', (
    tester,
  ) async {
    final lessons = {
      'partner swing; robins half hey right': [
        Figure(move: 'swing', params: const {'who': 'partners', 'beats': 8}),
        _hey,
      ],
    };
    const line = 'neighbor swing; larks half hey right';
    for (final shorthand in [
      null,
      ShorthandMapping(
        token: 'neighbor swing',
        figures: [
          Figure(move: 'petronella', params: const {'beats': 8}),
        ],
      ),
    ]) {
      await pumpLessonsEditor(tester, lessons: lessons, shorthand: shorthand);
      await typeNewFigure(tester, line);
      expect(_choose, shorthand == null ? findsNothing : findsOneWidget);
      if (shorthand != null) expect(find.text('Create a rule'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('the figures are chosen as for the dance', (tester) async {
    await pumpLessonsEditor(tester);
    await typeNewFigure(tester, 'robins half hey right');
    ExplainLineScreen screen() =>
        tester.widget<ExplainLineScreen>(find.byType(ExplainLineScreen));
    await tester.tap(_choose);
    await tester.pumpAndSettle();
    expect(screen().mixer, isFalse);
    expect(screen().formationShape, FormationShape.dupleImproper);
    expect(screen().wordingDialect, isNotNull);
  });

  testWidgets('without the lessons nothing is asked', (tester) async {
    await pumpLessonsEditor(tester, scope: false);
    await typeNewFigure(tester, 'robins half hey right');
    expect(_choose, findsNothing);
  });
}
