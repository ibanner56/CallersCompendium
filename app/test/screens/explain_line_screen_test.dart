// The screen that asks which figure a line of text means (ADR-015): what it
// fills in, what it says the app will learn, and what Save gives back.
import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/show_custom_figures_scope.dart';
import 'package:compendium_app/src/screens/explain_line_screen.dart';
import 'package:compendium_app/src/widgets/bar_timing.dart';
import 'package:compendium_app/src/widgets/borrowed_figures_scope.dart';
import 'package:compendium_app/src/widgets/figure_list_editor.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/l10n_harness.dart';

final _halfHey = testFigure(
  move: 'hey',
  params: {
    ...contraTaxonomy.effectiveParams(Figure(move: 'hey')),
    'pass1': 'role2s',
    'length': 'half',
    'shoulder': 'right',
  },
);

/// Opens the screen, and returns what it popped once it has: null before that,
/// and a record of null when it was left without an answer.
Future<({ExplainedLine? answer})? Function()> _open(
  WidgetTester tester, {
  String line = 'robins half hey right',
  List<Figure> guess = const [],
  Set<int> guessTaught = const {},
  List<UnstatedValue> leftOpen = const [],
  List<WordingLesson> lessons = const [],
  Locale? locale,
  Dialect? dialect,
  Map<String, Map<String, Object?>>? moveParamDefaults,
  bool ownFigures = false,
  DanceForm form = DanceForm.contra,
  Dialect? wordingDialect,
  bool mixer = true,
  FormationShape? formationShape,
  double height = 1600,
  bool isSide = false,
}) async {
  await tester.binding.setSurfaceSize(Size(800, height));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final active = ValueNotifier<Dialect>(dialect ?? Dialect.larksRobins);
  addTearDown(active.dispose);
  final showOwn = ValueNotifier(ownFigures);
  addTearDown(showOwn.dispose);
  ({ExplainedLine? answer})? popped;
  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      builder: (context, child) => ActiveDialectScope(
        notifier: active,
        child: ShowCustomFiguresScope(notifier: showOwn, child: child!),
      ),
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async {
            popped = (
              answer: await Navigator.of(context).push<ExplainedLine>(
                MaterialPageRoute(
                  builder: (_) => ExplainLineScreen(
                    line: line,
                    form: form,
                    wordingDialect: wordingDialect,
                    mixer: mixer,
                    formationShape: formationShape,
                    dialect: active.value,
                    guess: guess,
                    guessTaught: guessTaught,
                    leftOpen: leftOpen,
                    lessons: lessons,
                    isSide: isSide,
                    moveParamDefaults: moveParamDefaults,
                  ),
                ),
              ),
            );
          },
          child: const Text('open'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return () => popped;
}

final _save = find.byKey(const ValueKey('explain-line-save'));
final _learned = find.byKey(const ValueKey('explain-line-learned'));
final _onlyThisLine = find.byKey(const ValueKey('explain-line-exact-only'));

/// Deletes the figure at [index] with its menu.
Future<void> _delete(WidgetTester tester, int index) async {
  await tester.tap(find.byKey(ValueKey('figure-$index-menu')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(ValueKey('figure-$index-delete')));
  await tester.pumpAndSettle();
}

String _learnedText(WidgetTester tester) => tester
    .widget<Text>(find.descendant(of: _learned, matching: find.byType(Text)))
    .data!;

/// Picks [move] for the figure at [index], whose Move box is open.
Future<void> _pick(WidgetTester tester, String move, {int index = 0}) async {
  await tester.enterText(
    find.byKey(ValueKey('figure-$index-move-input')),
    move,
  );
  await tester.pumpAndSettle();
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await tester.pumpAndSettle();
}

const _incomplete =
    'At least one figure is missing required details. '
    'Complete each figure, then save.';
final _countNotice = find.byKey(const ValueKey('explain-line-count'));

void main() {
  testWidgets('shows the line, and asks for a figure before it saves', (
    tester,
  ) async {
    final popped = await _open(tester, line: ' robins half hey right ');
    expect(find.text('robins half hey right'), findsOneWidget);
    expect(
      find.text('Define the figure or figures that this line describes.'),
      findsOneWidget,
    );
    expect(_learned, findsNothing);

    await tester.tap(_save);
    await tester.pumpAndSettle();
    expect(find.text('Add at least one figure.'), findsOneWidget);
    expect(popped(), isNull);
  });

  testWidgets('a guess is filled in, and Save gives it back', (tester) async {
    final popped = await _open(tester, guess: [_halfHey]);
    expect(find.byKey(const ValueKey('explain-line-left-open')), findsNothing);
    expect(find.textContaining('suggested match'), findsOneWidget);
    // In the caller's own role words, as they typed them.
    expect(
      _learnedText(tester),
      'Once you save, the app reads this line as shown above, and others like '
      'it. These words can change: "robins", "half", "right".',
    );

    await tester.tap(_save);
    await tester.pumpAndSettle();
    final answer = popped()!.answer!;
    expect(answer.exactOnly, isFalse);
    expect(answer.figures.single.move, 'hey');
    expect(answer.figures.single.params, containsPair('pass1', 'role2s'));
    expect(answer.figures.single.params, containsPair('length', 'half'));
  });

  testWidgets('says what the line leaves open in the guess', (tester) async {
    await _open(
      tester,
      line: 'half hey (WR;PL)',
      guess: [_halfHey],
      leftOpen: const [
        (figure: 0, param: 'pass1'),
        (figure: 0, param: 'shoulder'),
        (figure: 0, param: 'note'),
      ],
    );
    expect(
      find.text(
        'Not stated in the line: first pass, shoulder to '
        'start, note. Check these before saving.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('says it in the app\'s language', (tester) async {
    await _open(
      tester,
      guess: [_halfHey],
      leftOpen: const [(figure: 0, param: 'note')],
      locale: const Locale('de'),
    );
    expect(find.textContaining('nicht angegeben: Notiz.'), findsOneWidget);
  });

  testWidgets('knows the role words of the caller\'s own dialect', (
    tester,
  ) async {
    await _open(
      tester,
      line: 'jets half hey right',
      guess: [_halfHey],
      dialect: Dialect(
        name: 'Gems',
        roles: const {
          'role1': RoleTerm('ruby', plural: 'rubies'),
          'role2': RoleTerm('jet', plural: 'jets'),
        },
      ),
    );
    expect(_learnedText(tester), contains('"jets"'));
  });

  testWidgets('says anew what a changed figure teaches', (tester) async {
    final popped = await _open(
      tester,
      guess: [
        _halfHey,
        _halfHey.copyWith(params: {..._halfHey.params}),
      ],
    );
    final before = _learnedText(tester);
    await _delete(tester, 1);
    expect(_learnedText(tester), isNot(before));
    // Which is a change, so leaving asks first.
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(popped(), isNull);
    expect(find.byType(AlertDialog), findsOneWidget);
  });

  testWidgets('a figure that isn\'t complete isn\'t saved', (tester) async {
    final popped = await _open(tester, guess: [_halfHey]);
    await tester.tap(find.byKey(const ValueKey('figure-add')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('figure-add-meanwhile')));
    await tester.pumpAndSettle();
    await tester.tap(_save);
    await tester.pumpAndSettle();
    expect(popped(), isNull);
    const error = 'At least one figure is missing required details.';
    expect(find.textContaining(error), findsOneWidget);
    // It goes once something is done about it.
    await tester.tap(_onlyThisLine);
    await tester.pumpAndSettle();
    await _delete(tester, 1);
    expect(find.textContaining(error), findsNothing);
  });

  testWidgets('a side of a meanwhile takes no other, and a line does', (
    tester,
  ) async {
    final group = Figure.meanwhile(figures: [_halfHey, _halfHey], beats: 8);
    for (final isSide in [true, false]) {
      final popped = await _open(tester, guess: [group], isSide: isSide);
      await tester.tap(_save);
      await tester.pumpAndSettle();
      expect(
        find.text(
          'This line is one side of a meanwhile. Choose one figure, or several '
          'without a group.',
        ),
        isSide ? findsOneWidget : findsNothing,
      );
      expect(popped(), isSide ? isNull : isNotNull);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('a group that was started counts as a change', (tester) async {
    final popped = await _open(tester, guess: [_halfHey]);
    await tester.tap(find.byKey(const ValueKey('figure-add')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('figure-add-meanwhile')));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(popped(), isNull);
    expect(find.byType(AlertDialog), findsOneWidget);
  });

  testWidgets('a note with no move isn\'t dropped', (tester) async {
    final popped = await _open(
      tester,
      guess: [
        _halfHey,
        _halfHey.copyWith(note: 'smile'),
      ],
    );
    await tester.tap(find.byKey(const ValueKey('figure-1-summary')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('figure-1-move-input')),
      '',
    );
    await tester.pumpAndSettle();
    await tester.tap(_save);
    await tester.pumpAndSettle();
    expect(popped(), isNull);
    expect(
      find.textContaining('At least one figure is missing required details.'),
      findsOneWidget,
    );
  });

  testWidgets('Save takes a move that is still being typed', (tester) async {
    final popped = await _open(tester);
    await tester.enterText(
      find.byKey(const ValueKey('figure-0-move-input')),
      'hey',
    );
    await tester.pump();
    await tester.tap(_save);
    await tester.pumpAndSettle();
    expect(popped()!.answer!.figures.single.move, 'hey');
  });

  testWidgets('words that are no figure can\'t be the answer', (tester) async {
    // The same words would teach the app nothing.
    final popped = await _open(tester);
    final box = find.byKey(const ValueKey('figure-0-move-input'));
    await tester.enterText(box, 'zork');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    await tester.tap(_save);
    await tester.pumpAndSettle();
    expect(find.text('Add at least one figure.'), findsOneWidget);
    expect(popped(), isNull);
  });

  testWidgets('a figure whose words name no move isn\'t left out in silence', (
    tester,
  ) async {
    final popped = await _open(tester, guess: [_halfHey]);
    await tester.tap(find.byKey(const ValueKey('figure-add')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('figure-add-figure')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('figure-1-move-input')),
      'neighbors swing',
    );
    await tester.pumpAndSettle();
    await tester.tap(_save);
    await tester.pumpAndSettle();
    expect(find.text(_incomplete), findsOneWidget);
    expect(popped(), isNull);
    await _delete(tester, 1);
    await tester.tap(_save);
    await tester.pumpAndSettle();
    expect(popped()!.answer!.figures.single.move, 'hey');
  });

  testWidgets('what a lesson doesn\'t keep isn\'t offered, nor a default for '
      'what it lacks', (tester) async {
    await _open(
      tester,
      guess: [
        Figure(move: 'balance', params: const {'beats': 4}),
      ],
      guessTaught: {0},
      moveParamDefaults: const {
        'balance': {'formation': 'ring'},
      },
    );
    final draft = tester
        .widget<FigureListEditor>(find.byType(FigureListEditor))
        .drafts
        .single;
    expect(draft.params['formation'], isNull);
    await tester.tap(find.byKey(const ValueKey('figure-0-menu')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('figure-0-delete')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('figure-0-toggle-progression')),
      findsNothing,
    );
    await tester.tap(find.byKey(const ValueKey('figure-0-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('figure-0-summary')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('figure-0-move')), findsOneWidget);
    expect(find.byKey(const ValueKey('figure-0-progression')), findsNothing);
  });

  testWidgets('nor is it in a group, or text for one of its figures', (
    tester,
  ) async {
    final popped = await _open(
      tester,
      guess: [
        Figure.meanwhile(
          figures: [
            _halfHey,
            Figure.sequence(figures: [_halfHey, _halfHey], beats: 16),
          ],
          beats: 16,
        ),
      ],
    );
    await tester.tap(find.byKey(const ValueKey('figure-0-summary')));
    await tester.pumpAndSettle();
    for (final editor in tester.widgetList<FigureListEditor>(
      find.byType(FigureListEditor),
    )) {
      expect(editor.allowProgression, isFalse);
      expect(editor.allowCustom, isFalse);
    }
    expect(find.byType(FigureListEditor), findsNWidgets(2));
    final box = find.byKey(const ValueKey('figure-0-side-0-move-input'));
    await tester.enterText(box, 'zork');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    await tester.tap(_save);
    await tester.pumpAndSettle();
    // The words are dropped, and the side is the figure it was.
    expect(popped()!.answer!.figures.single.subFigures.map((f) => f.move), [
      'hey',
      sequenceMove,
    ]);
  });

  testWidgets('a guess that lacks a value can be left without asking', (
    tester,
  ) async {
    final popped = await _open(tester, guess: [Figure(move: 'pass_by')]);
    await tester.tap(_save);
    await tester.pumpAndSettle();
    expect(find.text(_incomplete), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(popped(), (answer: null));
  });

  testWidgets('nor can a guess that holds some', (tester) async {
    final popped = await _open(
      tester,
      guess: [
        _halfHey,
        testFigure(move: customMove, params: {'text': 'zork'}),
      ],
    );
    await tester.tap(_save);
    await tester.pumpAndSettle();
    expect(
      find.textContaining('At least one figure is missing required details.'),
      findsOneWidget,
    );
    await _delete(tester, 1);
    await tester.tap(_save);
    await tester.pumpAndSettle();
    expect(popped()!.answer!.figures.single.move, 'hey');
  });

  testWidgets('nor can a figure that a lesson can\'t hold', (tester) async {
    final popped = await _open(
      tester,
      guess: [
        _halfHey.copyWith(params: {..._halfHey.params, 'beats': 100}),
      ],
    );
    await tester.tap(_save);
    await tester.pumpAndSettle();
    expect(
      find.textContaining('At least one figure is missing required details.'),
      findsOneWidget,
    );
    expect(popped(), isNull);
  });

  testWidgets('"Match this exact line only" is said, and given back', (
    tester,
  ) async {
    final popped = await _open(tester, guess: [_halfHey]);
    await tester.tap(_onlyThisLine);
    await tester.pumpAndSettle();
    expect(
      _learnedText(tester),
      'Once you save, the app reads this line as shown above.',
    );
    await tester.tap(_save);
    await tester.pumpAndSettle();
    expect(popped()!.answer!.exactOnly, isTrue);
  });

  testWidgets('a line with no value in it teaches that line alone', (
    tester,
  ) async {
    await _open(tester, line: 'the usual', guess: [_halfHey]);
    expect(
      _learnedText(tester),
      'Once you save, the app reads this line as shown above.',
    );
  });

  testWidgets('what an earlier lesson shows is counted in', (tester) async {
    // On its own this lesson can't tell whose "partner" it is; with the other,
    // it is both figures'.
    List<Figure> figures(String who) => [
      for (final move in ['shoulder_round', 'swing'])
        testFigure(
          move: move,
          params: {
            ...contraTaxonomy.effectiveParams(testFigure(move: move)),
            'who': who,
            if (move == 'shoulder_round') 'shoulder': 'right',
          },
        ),
    ];
    const line = 'partner right-shoulder and swing';
    await _open(tester, line: line, guess: figures('partners'));
    expect(_learnedText(tester), isNot(contains('"partner"')));
    await tester.pumpWidget(const SizedBox());

    await _open(
      tester,
      line: line,
      guess: figures('partners'),
      lessons: [
        WordingLesson(
          id: 'one',
          text: 'neighbor right-shoulder and swing',
          figures: figures('neighbors'),
        ),
      ],
    );
    expect(_learnedText(tester), contains('"partner"'));
  });

  testWidgets('a word that can change in two places is named once', (
    tester,
  ) async {
    Figure figure(String move) => testFigure(
      move: move,
      params: {
        ...contraTaxonomy.effectiveParams(testFigure(move: move)),
        'who': 'partners',
      },
    );
    await _open(
      tester,
      line: 'partner whirl then partner back to back',
      guess: [figure('swing'), figure('do_si_do')],
    );
    expect('"partner"'.allMatches(_learnedText(tester)), hasLength(1));
  });

  testWidgets('a figure can be entered twice', (tester) async {
    final popped = await _open(tester, guess: [_halfHey]);
    await tester.tap(find.byKey(const ValueKey('figure-0-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('figure-0-duplicate')));
    await tester.pumpAndSettle();
    await tester.tap(_save);
    await tester.pumpAndSettle();
    expect(popped()!.answer!.figures.map((f) => f.move), ['hey', 'hey']);
  });

  testWidgets('leaving with a change asks first', (tester) async {
    final popped = await _open(tester, guess: [_halfHey]);
    await tester.tap(_onlyThisLine);
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(popped(), isNull);
    expect(find.byType(AlertDialog), findsOneWidget);
  });

  testWidgets('leaving with no change gives no answer', (tester) async {
    final popped = await _open(tester, guess: [_halfHey]);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(popped(), (answer: null));
  });

  testWidgets('a figure has to say what the dance editor wants it to', (
    tester,
  ) async {
    final popped = await _open(tester, line: 'zork');
    await _pick(tester, 'pass by');
    await tester.tap(_save);
    await tester.pumpAndSettle();
    expect(popped(), isNull);
    // Said to a screen reader too.
    expect(
      tester.getSemantics(find.text(_incomplete)),
      isSemantics(isLiveRegion: true),
    );
  });

  for (final (what, params) in [
    ('says it is open', const {'where': 'unspecified'}),
    ('leaves it out', const <String, Object?>{}),
    // Which the dance editor assumes nothing for either.
    ('leaves out who', const {'where': 'across'}),
  ]) {
    testWidgets('and so does one in the guess that $what', (tester) async {
      final popped = await _open(
        tester,
        line: 'zork',
        guess: [testFigure(move: 'pass_by', params: params)],
      );
      await tester.tap(_save);
      await tester.pumpAndSettle();
      expect(popped(), isNull);
      expect(find.text(_incomplete), findsOneWidget);
    });
  }

  testWidgets('and so does one inside a group', (tester) async {
    final popped = await _open(
      tester,
      line: 'zork',
      guess: [
        Figure.meanwhile(
          beats: 8,
          figures: [
            _halfHey,
            Figure(move: 'pass_by', params: const {'where': 'unspecified'}),
          ],
        ),
      ],
    );
    await tester.tap(_save);
    await tester.pumpAndSettle();
    expect(popped(), isNull);
    expect(find.text(_incomplete), findsOneWidget);
  });

  group('the count of the line', () {
    testWidgets('goes to the figure chosen for it', (tester) async {
      final popped = await _open(tester, line: 'robins frobnicate (12)');
      await _pick(tester, 'swing');
      expect(_countNotice, findsNothing);
      await tester.tap(_save);
      await tester.pumpAndSettle();
      expect(popped()!.answer!.figures.single.beats, 12);
    });

    testWidgets('stays when something else of the figure changes', (
      tester,
    ) async {
      final popped = await _open(tester, line: 'robins frobnicate (12)');
      await _pick(tester, 'swing');
      final prefix = find.byKey(const ValueKey('figure-0-prefix'));
      await tester.ensureVisible(prefix);
      await tester.tap(prefix);
      await tester.pumpAndSettle();
      await tester.tap(find.text('meltdown').last);
      await tester.pumpAndSettle();
      await tester.tap(_save);
      await tester.pumpAndSettle();
      expect(popped()!.answer!.figures.single.beats, 12);
    });

    testWidgets('gives way to another the caller enters', (tester) async {
      final popped = await _open(tester, line: 'robins frobnicate (12)');
      await _pick(tester, 'swing');
      await tester.tap(find.byKey(const ValueKey('figure-0-more-options')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('figure-0-beats')),
        '10',
      );
      await tester.pumpAndSettle();
      await tester.tap(_save);
      await tester.pumpAndSettle();
      expect(popped()!.answer!.figures.single.beats, 10);
    });

    testWidgets('comes before the caller\'s own default', (tester) async {
      final popped = await _open(
        tester,
        line: 'frobnicate (12)',
        moveParamDefaults: const {
          'swing': {'beats': 16},
        },
      );
      await _pick(tester, 'swing');
      await tester.tap(_save);
      await tester.pumpAndSettle();
      expect(popped()!.answer!.figures.single.beats, 12);
    });

    testWidgets('isn\'t given to a figure that can\'t have it', (tester) async {
      final popped = await _open(tester, line: 'frobnicate (80)');
      await _pick(tester, 'swing');
      expect(
        tester.widget<Text>(_countNotice).data,
        startsWith('The line says 80 beats,'),
      );
      await tester.tap(_save);
      await tester.pumpAndSettle();
      expect(popped()!.answer!.figures.single.move, 'swing');
    });

    testWidgets('is said when the figures have another', (tester) async {
      final popped = await _open(
        tester,
        line: 'robins frobnicate (12)',
        guess: [_halfHey, _halfHey],
      );
      expect(
        tester.widget<Text>(_countNotice).data,
        'The line says 12 beats, but the figures total 16.',
      );
      expect(
        tester.getSemantics(_countNotice),
        isSemantics(isLiveRegion: true),
      );
      // Not while there is more to fill in.
      await tester.tap(find.byKey(const ValueKey('figure-add')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('figure-add-meanwhile')));
      await tester.pumpAndSettle();
      expect(_countNotice, findsNothing);
      await _delete(tester, 2);
      expect(_countNotice, findsOneWidget);
      // It may be right so.
      await tester.tap(_save);
      await tester.pumpAndSettle();
      expect(popped()!.answer!.figures, hasLength(2));
    });

    testWidgets('leaves the beats of a guess', (tester) async {
      final popped = await _open(
        tester,
        line: 'robins frobnicate (12)',
        guess: [_halfHey.copyWith(note: 'zork')],
      );
      await tester.tap(find.byKey(const ValueKey('figure-0-summary')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('figure-0-note')),
        'smile',
      );
      await tester.pumpAndSettle();
      expect(_countNotice, findsOneWidget);
      await tester.tap(_save);
      await tester.pumpAndSettle();
      expect(popped()!.answer!.figures.single.beats, 8);
    });

    testWidgets('is not said while there is no figure', (tester) async {
      await _open(tester, line: 'zork (12)', guess: [_halfHey]);
      expect(_countNotice, findsOneWidget);
      await _delete(tester, 0);
      expect(_countNotice, findsNothing);
    });

    testWidgets('is not one with another count in the line', (tester) async {
      final popped = await _open(tester, line: 'frobnicate (4) zork (12)');
      await _pick(tester, 'swing');
      expect(_countNotice, findsNothing);
      await tester.tap(_save);
      await tester.pumpAndSettle();
      expect(popped()!.answer!.figures.single.beats, 8);
    });
  });

  testWidgets('a figure starts with the caller\'s own defaults', (
    tester,
  ) async {
    final popped = await _open(
      tester,
      line: 'zork',
      moveParamDefaults: const {
        'swing': {'beats': 16},
      },
    );
    await _pick(tester, 'swing');
    await tester.tap(_save);
    await tester.pumpAndSettle();
    expect(popped()!.answer!.figures.single.beats, 16);
  });

  testWidgets('the figures are entered as in the dance the line is in', (
    tester,
  ) async {
    final wording = Dialect.larksRobins;
    Future<void> open(DanceForm form, {bool mixer = false}) => _open(
      tester,
      line: 'zork',
      form: form,
      wordingDialect: wording,
      mixer: mixer,
      formationShape: FormationShape.fourFaceFour,
    );
    final list = find.byType(FigureListEditor);
    await open(DanceForm.contra);
    final editor = tester.widget<FigureListEditor>(list);
    expect(editor.mixer, isFalse);
    expect(editor.formationShape, FormationShape.fourFaceFour);
    final scope = BorrowedFiguresScope.maybeOf(tester.element(list))!;
    expect(scope.danceForm, DanceForm.contra);
    expect(scope.wordingDialect, same(wording));
    expect(SequenceSpanScope.maybeOf(tester.element(list)), isNull);
    await tester.pumpWidget(const SizedBox());
    // A sequence of an English dance has bars of its own.
    await open(DanceForm.ecd, mixer: true);
    expect(tester.widget<FigureListEditor>(list).mixer, isTrue);
    expect(SequenceSpanScope.maybeOf(tester.element(list)), isNotNull);
  });

  testWidgets('the figures are not put in phrases', (tester) async {
    await _open(tester, line: 'zork', guess: [_halfHey, _halfHey]);
    expect(find.byKey(const ValueKey('figure-0-summary')), findsOneWidget);
    expect(find.byKey(const ValueKey('figure-beats-total')), findsNothing);
    expect(find.text('A1'), findsNothing);
  });

  testWidgets('what is wrong is brought into view', (tester) async {
    await _open(
      tester,
      height: 600,
      guess: [
        for (var i = 0; i < 12; i++) _halfHey,
        Figure(move: 'pass_by', params: const {}),
      ],
    );
    await tester.drag(find.byType(ListView).first, const Offset(0, -3000));
    await tester.pumpAndSettle();
    expect(find.text('robins half hey right').hitTestable(), findsNothing);
    await tester.tap(_save);
    await tester.pumpAndSettle();
    expect(find.text(_incomplete).hitTestable(), findsOneWidget);
  });

  testWidgets('a figure can be one the dance borrows', (tester) async {
    final popped = await _open(tester, line: 'zork');
    await tester.enterText(
      find.byKey(const ValueKey('figure-0-move-input')),
      'siding',
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('figure-0-move-option-ecd_siding')),
    );
    await tester.pumpAndSettle();
    await tester.tap(_save);
    await tester.pumpAndSettle();
    expect(popped()!.answer!.figures.single.move, 'ecd_siding');
  });

  testWidgets('says that the caller\'s own figures are not offered', (
    tester,
  ) async {
    final notice = find.byKey(const ValueKey('explain-line-own-figures'));
    await _open(tester);
    expect(notice, findsNothing);
    await tester.pumpWidget(const SizedBox());
    await _open(tester, ownFigures: true);
    expect(notice, findsOneWidget);
  });

  testWidgets('the words of a figure are in the caller\'s dialect, and come '
      'back in the app\'s', (tester) async {
    final popped = await _open(
      tester,
      guess: [
        testFigure(
          move: 'forward_and_back',
          params: {
            ...contraTaxonomy.effectiveParams(Figure(move: 'forward_and_back')),
            'formation': 'custom',
            forwardAndBackFormationTextParam: 'role2s in front',
          },
          note: 'role1s wait',
        ),
      ],
    );
    expect(find.textContaining('robins in front'), findsWidgets);
    // Also where they are edited.
    await tester.tap(find.byKey(const ValueKey('figure-0-summary')));
    await tester.pumpAndSettle();
    final texts = [
      for (final field in tester.widgetList<EditableText>(
        find.byType(EditableText),
      ))
        field.controller.text,
    ];
    expect(texts, containsAll(['robins in front', 'larks wait']));
    await tester.tap(_save);
    await tester.pumpAndSettle();
    final figure = popped()!.answer!.figures.single;
    expect(figure.params[forwardAndBackFormationTextParam], 'role2s in front');
    expect(figure.note, 'role1s wait');
  });

  testWidgets('leaving while a note is being typed is safe', (tester) async {
    final popped = await _open(
      tester,
      guess: [_halfHey.copyWith(note: 'smile')],
    );
    await tester.tap(find.byKey(const ValueKey('figure-0-summary')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('figure-0-note')),
      'smile a',
    );
    await tester.pump();
    await tester.enterText(
      find.byKey(const ValueKey('figure-0-note')),
      ' smile a lot ',
    );
    await tester.tap(_save);
    await tester.pumpAndSettle();
    expect(popped()!.answer!.figures.single.note, 'smile a lot');
  });

  testWidgets('so is the screen going away between two letters of one', (
    tester,
  ) async {
    await _open(tester, guess: [_halfHey]);
    await tester.tap(find.byKey(const ValueKey('figure-0-summary')));
    await tester.pumpAndSettle();
    if (find.byKey(const ValueKey('figure-0-note')).evaluate().isEmpty) {
      await tester.tap(find.byKey(const ValueKey('figure-0-add-note')));
      await tester.pumpAndSettle();
    }
    for (final note in ['s', 'sm']) {
      await tester.enterText(find.byKey(const ValueKey('figure-0-note')), note);
      await tester.pump();
    }
    await tester.pumpWidget(const SizedBox());
    // Nothing is worked out for a screen that is gone.
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });
}
