// The list of the lines a caller has explained (ADR-015), to change or delete,
// and the abbreviations worked out from them.
import 'package:compendium_app/l10n/app_localizations.dart';
import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/confirm_before_delete_scope.dart';
import 'package:compendium_app/src/data/display_defaults.dart';
import 'package:compendium_app/src/data/keep_remarks.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/data/unread_lines_review.dart';
import 'package:compendium_app/src/data/wording_lessons_controller.dart';
import 'package:compendium_app/src/data/wording_lessons_scope.dart';
import 'package:compendium_app/src/editor/figure_draft.dart';
import 'package:compendium_app/src/screens/explain_line_screen.dart';
import 'package:compendium_app/src/screens/explained_lines_screen.dart';
import 'package:compendium_app/src/widgets/figure_list_editor.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/l10n_harness.dart';
import '../support/test_repositories.dart';

Finder _k(String key) => find.byKey(ValueKey(key));

Figure _swing(String who) => testFigure(move: 'swing', params: {'who': who});
final _hey = Figure(
  move: 'hey',
  params: const {'pass1': 'role2s', 'length': 'half', 'shoulder': 'right'},
);

/// The [CompendiumRepositories.wordingLessons], whose writes can be refused.
class _Lessons extends WordingLessonRepository {
  _Lessons(super.settings);

  bool isFull = false;

  @override
  Future<void> deleteAll(Iterable<String> ids, {DateTime? at}) =>
      isFull ? throw StateError('disk full') : super.deleteAll(ids, at: at);

  @override
  Future<TaughtLesson> teach({
    required String text,
    required List<Figure> figures,
    required DanceForm form,
    bool exactOnly = false,
    bool isCorrection = false,
    DateTime? at,
  }) => isFull
      ? throw StateError('disk full')
      : super.teach(
          text: text,
          figures: figures,
          form: form,
          exactOnly: exactOnly,
          isCorrection: isCorrection,
          at: at,
        );
}

/// "Confirm before delete", off at first.
late ValueNotifier<bool> _asksFirst;

Future<(CompendiumRepositories, _Lessons, WordingLessonsController)> _pump(
  WidgetTester tester, {
  List<(String, List<Figure>, DanceForm, bool)> lessons = const [],
  int unreadable = 0,
  Size size = const Size(420, 1600),
  ValueNotifier<DialectsByForm>? dialects,
}) async {
  final repos = openTestRepositories();
  final stored = _Lessons(repos.settings);
  for (final (i, (text, figures, form, exactOnly)) in lessons.indexed) {
    await stored.teach(
      text: text,
      figures: figures,
      form: form,
      exactOnly: exactOnly,
      at: DateTime.utc(2026, 1, 1 + i),
    );
  }
  for (var i = 0; i < unreadable; i++) {
    await repos.settings.set('${wordingLessonKeyPrefix}newer$i', {'v': 99});
  }
  final controller = WordingLessonsController(stored);
  addTearDown(controller.dispose);
  await controller.load();
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  _asksFirst = ValueNotifier(false);
  addTearDown(_asksFirst.dispose);
  final standard = ValueNotifier(DialectsByForm.all(Dialect.larksRobins));
  addTearDown(standard.dispose);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      builder: (context, child) => RepositoriesScope(
        repositories: repos,
        child: ActiveDialectScope.byForm(
          dialects: dialects ?? standard,
          child: ConfirmBeforeDeleteScope(
            notifier: _asksFirst,
            child: KeepRemarksScope(
              notifier: controller.keepRemarks,
              child: WordingLessonsScope(controller: controller, child: child!),
            ),
          ),
        ),
      ),
      home: const ExplainedLinesScreen(),
    ),
  );
  await tester.pumpAndSettle();
  return (repos, stored, controller);
}

/// The texts of the row or rows that [row] finds, in order.
List<String> _texts(WidgetTester tester, Finder row) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(of: row, matching: find.byType(Text)),
  ))
    text.data!,
];

Iterable<Figure> _withParts(List<Figure> figures) => [
  for (final figure in figures) ...[figure, ...figure.subFigures],
];

/// What [figure] says, with the app's usual values for what it leaves out.
Map<String, Object?> _meaning(Figure figure) => {
  'move': figure.move,
  if (figure.isContainer)
    'beats': figure.params['beats']
  else
    ...contraTaxonomy.effectiveParams(figure),
};

Finder _row(TaughtLesson taught) => _k('explained-line-${taught.id}');

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _menu(
  WidgetTester tester,
  TaughtLesson taught,
  String action,
) async {
  await _tap(tester, _k('explained-line-menu-${taught.id}'));
  await _tap(tester, find.text(action).last);
}

void main() {
  testWidgets('words in brackets are kept as a note once that is on', (
    tester,
  ) async {
    final (repos, _, controller) = await _pump(
      tester,
      lessons: [
        ('zork the wibble', [_swing('neighbors')], DanceForm.contra, false),
      ],
    );
    String? note() => controller
        .wordingsFor(DanceForm.contra)
        .resolve('zork the wibble (to N2)', builtIn: parseFreeTextFigureEntry)
        .learned
        ?.figures
        .single
        .note;
    final keeps = _k('explained-lines-keep-remarks');
    expect(tester.widget<SwitchListTile>(keeps).value, isFalse);
    expect(note(), isNull);
    await _tap(tester, keeps);
    expect(tester.widget<SwitchListTile>(keeps).value, isTrue);
    expect(note(), 'to N2');
    expect(await repos.settings.get(kKeepBracketedRemarksKey), isTrue);
    await _tap(tester, keeps);
    expect(note(), isNull);
    expect(await repos.settings.get(kKeepBracketedRemarksKey), isFalse);
  });

  for (final isOn in [true, false]) {
    testWidgets('a rule whose figure has no such note gets none by being '
        'changed, ${isOn ? 'with the choice on' : 'or by making the choice'}', (
      tester,
    ) async {
      final (_, _, controller) = await _pump(
        tester,
        lessons: [
          ('zork (no balance)', [_swing('neighbors')], DanceForm.contra, false),
        ],
      );
      controller.keepRemarks.value = isOn;
      await _tap(tester, _row(controller.taught.single));
      final list = tester.widget<FigureListEditor>(
        find.byType(FigureListEditor),
      );
      list.drafts.single.params['beats'] = 12;
      list.onChanged();
      await tester.pumpAndSettle();
      if (!isOn) await _tap(tester, _k('explain-line-keep-remarks'));
      await _tap(tester, _k('explain-line-save'));
      expect(controller.keepRemarks.value, isTrue);
      final figure = controller.taught.single.lesson.figures.single;
      expect((figure.params['beats'], figure.note), (12, null));
    });
  }

  testWidgets('the words that a rule keeps are those of its last figure', (
    tester,
  ) async {
    final (_, _, controller) = await _pump(
      tester,
      lessons: [
        (
          'zork (to N2)',
          [_swing('neighbors'), _swing('partners').copyWith(note: 'to N2')],
          DanceForm.contra,
          false,
        ),
      ],
    );
    controller.keepRemarks.value = true;
    Future<List<String?>> edit(void Function(List<FigureDraft>) change) async {
      await _tap(tester, _row(controller.taught.single));
      final list = tester.widget<FigureListEditor>(
        find.byType(FigureListEditor),
      );
      change(list.drafts);
      list.onChanged();
      await tester.pumpAndSettle();
      await _tap(tester, _k('explain-line-save'));
      return [
        for (final figure in controller.taught.single.lesson.figures)
          figure.note,
      ];
    }

    expect(await edit((drafts) => drafts.insert(0, drafts.removeLast())), [
      null,
      'to N2',
    ]);
    expect(await edit((drafts) => drafts.removeLast()), ['to N2']);
  });

  test('at the limit it says what to do, for a rule with no figure placed', () {
    final l10n = lookupAppLocalizations(const Locale('en'));
    String message({
      required bool isPlaced,
      LessonKept kept = LessonKept.limitReached,
    }) => lessonKeptMessage(l10n, kept, 'zork', isPlaced: isPlaced);
    expect(message(isPlaced: false), l10n.explainLineRuleLimitReached(1000));
    expect(message(isPlaced: true), l10n.explainLineLimitReached(1000));
    const ofLines = LessonKept.lineLimitReached;
    expect(
      message(isPlaced: false, kept: ofLines),
      l10n.explainLineRuleTotalLimitReached(2000),
    );
    expect(
      message(isPlaced: true, kept: ofLines),
      l10n.explainLineTotalLimitReached(2000),
    );
  });

  testWidgets('it says how to get a line when there is none', (tester) async {
    await _pump(tester);
    expect(_k('explained-lines-empty'), findsOneWidget);
    expect(find.text('No learned figures'), findsOneWidget);
    expect(find.text('Learned abbreviations'), findsNothing);
    expect(_k('explained-lines-unreadable'), findsNothing);
  });

  testWidgets('it lists the lines in the caller\'s words, the latest first', (
    tester,
  ) async {
    final (_, _, controller) = await _pump(
      tester,
      lessons: [
        ('role2s half hey right', [_hey], DanceForm.contra, false),
        (
          'zork',
          [_swing('neighbors'), _swing('partners')],
          DanceForm.contra,
          true,
        ),
      ],
    );
    final [hey, zork] = controller.taught;
    expect(
      tester.getTopLeft(_row(zork)).dy,
      lessThan(tester.getTopLeft(_row(hey)).dy),
    );
    expect(_texts(tester, _row(hey)), [
      'robins half hey right',
      startsWith('robins start a half hey'),
    ]);
    expect(_texts(tester, _row(zork)), [
      'zork',
      'neighbor swing → partner swing',
      'Match this exact line only',
    ]);
    // No form is named where there is only one.
    expect(find.textContaining('Contra'), findsNothing);
  });

  testWidgets('a line is changed from its row', (tester) async {
    final (_, stored, controller) = await _pump(
      tester,
      lessons: [
        ('zork', [_swing('neighbors')], DanceForm.contra, true),
      ],
    );
    final zork = controller.taught.single;
    await _tap(tester, _row(zork));
    expect(find.byType(ExplainLineScreen), findsOneWidget);
    expect(
      find.text(
        'This is the saved rule for this figure. Make any changes, then save.',
      ),
      findsOneWidget,
    );
    final exactOnly = _k('explain-line-exact-only');
    expect(tester.widget<CheckboxListTile>(exactOnly).value, isTrue);
    // Leaving it as it was asks nothing and changes nothing.
    await _tap(tester, find.byType(BackButton));
    expect(find.byType(ExplainLineScreen), findsNothing);
    expect(controller.taught.single.taughtAt, zork.taughtAt);

    await _menu(tester, zork, 'Edit');
    await _tap(tester, exactOnly);
    await _tap(tester, _k('explain-line-save'));
    final changed = (await stored.list()).single.taught!;
    expect(changed.id, zork.id);
    expect(changed.lesson.exactOnly, isFalse);
    expect(changed.lesson.figures.single.move, 'swing');
    expect(find.text('Match this exact line only'), findsNothing);
  });

  testWidgets('a figure chosen there starts with the caller\'s own default', (
    tester,
  ) async {
    final (repos, stored, controller) = await _pump(
      tester,
      lessons: [
        ('zork', [_hey], DanceForm.contra, false),
      ],
    );
    await repos.settings.set(
      kDefaultMoveParamOverridesKey,
      encodeMoveParamOverrides({
        'swing': {'beats': 16},
      }),
    );
    await _tap(tester, _row(controller.taught.single));
    await _tap(tester, _k('figure-0-menu'));
    await _tap(tester, _k('figure-0-delete'));
    await _tap(tester, _k('figure-add'));
    await _tap(tester, _k('figure-add-figure'));
    await tester.enterText(_k('figure-0-move-input'), 'swing');
    await tester.pumpAndSettle();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    await _tap(tester, _k('explain-line-save'));
    final changed = (await stored.list()).single.taught!;
    expect(changed.lesson.figures.single.params['beats'], 16);
  });

  testWidgets('it says so when a change can\'t be stored', (tester) async {
    final (_, stored, controller) = await _pump(
      tester,
      lessons: [
        ('zork', [_swing('neighbors')], DanceForm.contra, true),
      ],
    );
    stored.isFull = true;
    await _tap(tester, _row(controller.taught.single));
    await _tap(tester, _k('explain-line-exact-only'));
    await _tap(tester, _k('explain-line-save'));
    expect(find.text("Couldn't save your changes. Try again."), findsOneWidget);
    expect(find.text('Match this exact line only'), findsOneWidget);
  });

  testWidgets('a rule keeps what the caller leaves alone', (tester) async {
    final sequence = Figure.sequence(
      figures: [
        _swing('partners'),
        Figure(move: 'long_lines'),
      ],
      beats: 16,
    );
    final (repos, stored, controller) = await _pump(
      tester,
      lessons: [
        ('zork', [_swing('neighbors')], DanceForm.contra, false),
        ('zonk', [sequence], DanceForm.contra, false),
      ],
    );
    await repos.settings.set(
      kDefaultMoveParamOverridesKey,
      encodeMoveParamOverrides({
        'swing': {'prefix': 'balance'},
      }),
    );
    for (final (i, figure) in [_swing('neighbors'), sequence].indexed) {
      await _tap(tester, _row(controller.taught[0]));
      await _tap(tester, _k('explain-line-exact-only'));
      await _tap(tester, _k('explain-line-save'));
      final kept = (await stored.list()).last.taught!.lesson;
      expect(kept.exactOnly, isTrue, reason: '$i');
      // What the rule doesn't say is the app's usual, and not the caller's.
      expect(
        [for (final f in _withParts(kept.figures)) _meaning(f)],
        [
          for (final f in _withParts([figure])) _meaning(f),
        ],
        reason: '$i',
      );
    }
  });

  testWidgets('a figure of another type of dance has its name', (tester) async {
    final (_, _, controller) = await _pump(
      tester,
      lessons: [
        ('zork', [Figure(move: 'ecd_turn_single')], DanceForm.contra, false),
      ],
    );
    expect(
      _texts(tester, _row(controller.taught.single)).last,
      startsWith('turn single'),
    );
  });

  testWidgets('a borrowed figure has the wording of its own type of dance', (
    tester,
  ) async {
    final dialects = ValueNotifier(
      DialectsByForm.all(Dialect.larksRobins).withForm(
        DanceForm.contra,
        Dialect.larksRobins.copyWith(moves: const {'swing': 'twirl'}),
      ),
    );
    addTearDown(dialects.dispose);
    final (_, _, controller) = await _pump(
      tester,
      dialects: dialects,
      lessons: [
        ('zork', [_swing('partners')], DanceForm.ecd, false),
      ],
    );
    expect(
      _texts(tester, _row(controller.taught.single)).last,
      'partner twirl',
    );
  });

  testWidgets('it says so when a line can\'t be deleted', (tester) async {
    final (_, stored, controller) = await _pump(
      tester,
      lessons: [
        ('zork', [_swing('neighbors')], DanceForm.contra, false),
      ],
    );
    stored.isFull = true;
    await _menu(tester, controller.taught.single, 'Delete');
    expect(find.text('Couldn\'t delete "zork". Try again.'), findsOneWidget);
    expect(_row(controller.taught.single), findsOneWidget);
    expect(_k('explained-line-delete-undo'), findsNothing);
  });

  testWidgets('Undo keeps what a sync brought before the line was deleted', (
    tester,
  ) async {
    final (_, stored, controller) = await _pump(
      tester,
      lessons: [
        ('zork', [_swing('neighbors')], DanceForm.contra, false),
      ],
    );
    _asksFirst.value = true;
    await tester.pumpAndSettle();
    final zork = controller.taught.single;
    await _menu(tester, zork, 'Delete');
    final synced = TaughtLesson(
      lesson: WordingLesson(id: zork.id, text: 'zork', figures: [_hey]),
      form: zork.form,
      taughtAt: zork.taughtAt,
    );
    await stored.save(synced);
    await controller.load();
    await tester.pumpAndSettle();
    await _tap(tester, find.widgetWithText(FilledButton, 'Delete'));
    expect(await stored.list(), isEmpty);
    await _tap(tester, _k('explained-line-delete-undo'));
    expect((await stored.list()).single.taught!.toJson(), synced.toJson());

    // Nor does it bring back one that a sync removed.
    ScaffoldMessenger.of(tester.element(_row(zork))).clearSnackBars();
    await tester.pumpAndSettle();
    await _menu(tester, zork, 'Delete');
    await stored.delete(zork.id);
    await controller.load();
    await tester.pumpAndSettle();
    await _tap(tester, find.widgetWithText(FilledButton, 'Delete'));
    expect(_k('explained-line-delete-undo'), findsNothing);
  });

  for (final sameId in [true, false]) {
    testWidgets('a change keeps what a sync brought meanwhile, '
        '${sameId ? 'to the rule' : 'as another rule for the line'}', (
      tester,
    ) async {
      final (_, stored, controller) = await _pump(
        tester,
        lessons: [
          ('zork', [_hey], DanceForm.contra, false),
        ],
      );
      // As the screen saves it, so that nothing is filled in.
      await _tap(tester, _row(controller.taught.single));
      await _tap(tester, _k('explain-line-exact-only'));
      await _tap(tester, _k('explain-line-save'));
      final zork = controller.taught.single;
      await _tap(tester, _row(zork));
      await _tap(tester, _k('explain-line-exact-only'));
      await stored.save(
        TaughtLesson(
          lesson: WordingLesson(
            id: sameId ? zork.id : 'peer',
            text: 'zork',
            figures: [_swing('neighbors')],
            exactOnly: true,
          ),
          form: zork.form,
          taughtAt: zork.taughtAt.add(const Duration(minutes: 1)),
        ),
      );
      await controller.load();
      await _tap(tester, _k('explain-line-save'));
      final kept = (await stored.list()).single.taught!.lesson;
      expect(kept.exactOnly, isFalse);
      expect(kept.figures.single.move, 'swing');
    });
  }

  testWidgets('a row has the note and the beats that are not usual', (
    tester,
  ) async {
    final (_, _, controller) = await _pump(
      tester,
      lessons: [
        (
          'zork',
          [
            testFigure(
              move: 'swing',
              params: {'who': 'partners', 'beats': 12},
              note: 'robins first',
            ),
          ],
          DanceForm.contra,
          false,
        ),
        (
          'zonk',
          [
            testFigure(move: 'swing', params: {'who': 'partners', 'beats': 8}),
          ],
          DanceForm.contra,
          false,
        ),
      ],
    );
    final [zork, zonk] = controller.taught;
    expect(_texts(tester, _row(zork)).last, contains('12'));
    expect(_texts(tester, _row(zork)).last, contains('robins first'));
    expect(_texts(tester, _row(zonk)).last, 'partner swing');
  });

  testWidgets('a bare count at the start of a line is given to its figure', (
    tester,
  ) async {
    final (_, stored, controller) = await _pump(
      tester,
      lessons: [
        (
          '4 zork',
          [
            testFigure(move: 'balance', params: {'beats': 4}),
          ],
          DanceForm.contra,
          false,
        ),
      ],
    );
    await _tap(tester, _row(controller.taught.single));
    await _tap(tester, _k('figure-0-menu'));
    await _tap(tester, _k('figure-0-delete'));
    await _tap(tester, _k('figure-add'));
    await _tap(tester, _k('figure-add-figure'));
    await tester.enterText(_k('figure-0-move-input'), 'do si do');
    await tester.pumpAndSettle();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    await _tap(tester, _k('explain-line-save'));
    final changed = (await stored.list()).single.taught!;
    expect(changed.lesson.figures.single.params['beats'], 4);
  });

  testWidgets('Undo is on the screen for a long line', (tester) async {
    final (_, _, controller) = await _pump(
      tester,
      lessons: [
        ('zork ' * 100, [_swing('neighbors')], DanceForm.contra, false),
      ],
    );
    await _menu(tester, controller.taught.single, 'Delete');
    expect(find.textContaining('zork zork…'), findsOneWidget);
  });

  testWidgets('a rule with a figure of a newer version is only counted', (
    tester,
  ) async {
    final (_, stored, controller) = await _pump(
      tester,
      lessons: [
        ('zork', [_swing('neighbors')], DanceForm.contra, false),
      ],
    );
    await stored.save(
      TaughtLesson(
        lesson: WordingLesson(
          id: 'newer',
          text: 'zonk',
          // invalid-fixture: a move that only a newer version has.
          figures: [Figure(move: 'no_such_move')],
        ),
        form: DanceForm.contra,
        taughtAt: DateTime.utc(2026, 2),
      ),
    );
    await controller.load();
    await tester.pumpAndSettle();
    expect(_k('explained-line-newer'), findsNothing);
    expect(_k('explained-lines-unreadable'), findsOneWidget);
  });

  testWidgets('lines that overlap are one entry, each still to change', (
    tester,
  ) async {
    final ricochet = _hey.copyWith(params: {..._hey.params, 'rico2': true});
    final (_, stored, controller) = await _pump(
      tester,
      lessons: [
        ('robins half hey right', [_hey], DanceForm.contra, false),
        ('zork', [_swing('neighbors')], DanceForm.contra, false),
        (
          'robins half hey right with a ricochet',
          [ricochet],
          DanceForm.contra,
          false,
        ),
      ],
    );
    expect(controller.entries, hasLength(2));
    TaughtLesson line(String end) => controller.taught.singleWhere(
      (taught) => taught.lesson.text.endsWith(end),
    );
    // The entry stands where its latest line does, its own line first.
    final tops = [
      for (final end in ['right', 'ricochet', 'zork'])
        tester.getTopLeft(_row(line(end))).dy,
    ];
    expect(tops, [...tops]..sort());
    expect(_texts(tester, _row(line('ricochet'))).first, '+ with a ricochet');
    expect(
      find.bySemanticsLabel(
        RegExp('robins half hey right with a ricochet', caseSensitive: false),
      ),
      findsOneWidget,
    );

    // Its first line can go by itself.
    await _menu(tester, line('right'), 'Delete');
    expect(await stored.list(), hasLength(2));
    expect(
      _texts(tester, _row(line('ricochet'))).first,
      'robins half hey right with a ricochet',
    );
  });

  testWidgets('a delete that changes how other lines read says so first', (
    tester,
  ) async {
    final (_, stored, controller) = await _pump(
      tester,
      lessons: [
        ('zork neighbors', [_swing('neighbors')], DanceForm.contra, false),
        ('zork partners', [_hey], DanceForm.contra, false),
        ('blip', [_hey], DanceForm.contra, false),
      ],
    );
    TaughtLesson line(String text) =>
        controller.taught.singleWhere((taught) => taught.lesson.text == text);

    // Nothing else is read otherwise: no question.
    await _menu(tester, line('blip'), 'Delete');
    expect(find.byType(AlertDialog), findsNothing);
    expect(controller.taught, hasLength(2));

    await _menu(tester, line('zork partners'), 'Delete');
    expect(
      tester
          .widget<Text>(
            find.descendant(
              of: _k('confirm-delete-dialog'),
              matching: find.textContaining('will be deleted'),
            ),
          )
          .data,
      '"zork partners" will be deleted. You can undo this.\n\n'
      'The app will then read that line as: partner swing.\n\n'
      'The rule for "zork neighbors" will match different lines than it does '
      'now.',
    );
    await _tap(tester, _k('confirm-delete-cancel'));
    expect(await stored.list(), hasLength(2));
    await _menu(tester, line('zork partners'), 'Delete');
    await _tap(tester, _k('confirm-delete-confirm'));
    expect(await stored.list(), hasLength(1));
  });

  testWidgets('a deleted line comes back with Undo', (tester) async {
    final (_, stored, controller) = await _pump(
      tester,
      lessons: [
        ('role2s zork', [_swing('neighbors')], DanceForm.contra, false),
        ('zonk', [_swing('partners')], DanceForm.contra, false),
      ],
    );
    final zork = controller.taught.first;
    await _menu(tester, zork, 'Delete');
    expect(_row(zork), findsNothing);
    expect(await stored.list(), hasLength(1));
    expect(find.textContaining('robins zork'), findsOneWidget);
    await _tap(tester, _k('explained-line-delete-undo'));
    expect(_row(zork), findsOneWidget);
    final kept = (await stored.list()).first.taught!;
    expect(kept.toJson(), zork.toJson());

    // With "Confirm before delete" on, it asks first.
    _asksFirst.value = true;
    await _menu(tester, zork, 'Delete');
    expect(await stored.list(), hasLength(2));
    await _tap(tester, find.text('Cancel'));
    expect(_row(zork), findsOneWidget);
  });

  testWidgets('it shows the abbreviations and where they are from', (
    tester,
  ) async {
    await _pump(
      tester,
      lessons: [
        for (final who in ['neighbors', 'partners', 'role1s', 'role2s'])
          ('$who swg', [_swing(who)], DanceForm.contra, false),
      ],
    );
    expect(find.text('Learned abbreviations'), findsOneWidget);
    expect(_texts(tester, _k('explained-word-contra-swg')), [
      '"swg": swing',
      'Source: "robins swg", "larks swg", "partners swg" and 1 more line',
    ]);
  });

  testWidgets('it names the type of dance when there are several', (
    tester,
  ) async {
    final (_, _, controller) = await _pump(
      tester,
      lessons: [
        ('neighbors swg', [_swing('neighbors')], DanceForm.contra, false),
        ('zork', [Figure(move: 'ecd_turn_single')], DanceForm.ecd, true),
      ],
    );
    final [swg, zork] = controller.taught;
    expect(_texts(tester, _row(swg)).last, 'Contra');
    expect(
      _texts(tester, _row(zork)).last,
      'English (ECD), Match this exact line only',
    );
    expect(_texts(tester, _k('explained-word-contra-swg')), [
      '"swg": swing',
      'Source: "neighbors swg"',
      'Contra',
    ]);
  });

  testWidgets('it counts the lines it can\'t read', (tester) async {
    await _pump(tester, unreadable: 2);
    expect(_k('explained-lines-empty'), findsOneWidget);
    expect(
      find.text(
        'This version of the app can\'t read 2 defined figures or rules. '
        'A newer version may be able to.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('it builds only the lines in view', (tester) async {
    await _pump(
      tester,
      size: const Size(420, 700),
      lessons: [
        for (var i = 0; i < 60; i++)
          ('zork x$i', [_swing('neighbors')], DanceForm.contra, true),
      ],
    );
    expect(find.textContaining('zork x59'), findsOneWidget);
    expect(find.textContaining('zork x0'), findsNothing);
  });

  group('unused ones', () {
    testWidgets('are offered only when the list is nearly full', (
      tester,
    ) async {
      final lessons = [
        ('nbr sw', [_swing('neighbors')], DanceForm.contra, false),
      ];
      await _pump(tester, lessons: lessons, unreadable: 898);
      expect(_k('explained-lines-nearly-full'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await _pump(tester, lessons: lessons, unreadable: 899);
      expect(
        find.text(
          'You have 900 of up to 1000 learned figures. '
          '1 hasn\'t been used recently.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('are offered by the number of lines too', (tester) async {
      final (_, stored, controller) = await _pump(tester);
      // At once, since teaching one compares it with the others.
      await stored.saveAll([
        for (var i = 0; i < wordingLessonMaxLines * 9 ~/ 10; i++)
          TaughtLesson(
            lesson: WordingLesson(
              id: 'zork$i',
              text: 'zork${i ~/ 3}${['', ' twice', ' slowly'][i % 3]}',
              figures: [_swing('neighbors')],
              exactOnly: true,
            ),
            form: DanceForm.contra,
            taughtAt: DateTime.utc(2026),
          ),
      ]);
      await controller.load();
      await tester.pumpAndSettle();
      expect(
        find.textContaining(
          'Your learned figures have 1800 of up to 2000 lines. 1800 lines '
          'haven\'t',
        ),
        findsOneWidget,
      );
    });

    testWidgets(
      'that are lines of entries in use are offered too, and go by themselves',
      (tester) async {
        final (_, stored, controller) = await _pump(tester);
        await stored.saveAll([
          for (var i = 0; i < 1801; i++)
            TaughtLesson(
              lesson: WordingLesson(
                id: 'zork$i',
                text: 'zork${i % 900}${['', ' twice', ' slowly'][i ~/ 900]}',
                figures: [_swing('neighbors')],
                exactOnly: true,
              ),
              form: DanceForm.contra,
              // None is taught at the time of another: the order is theirs.
              taughtAt: DateTime.utc(2026).add(Duration(minutes: i)),
            ),
        ]);
        await stored.markUsed([for (var i = 0; i < 900; i++) 'zork$i']);
        await controller.load();
        await tester.pumpAndSettle();
        expect(controller.held, 900);
        const notice = 'Your learned figures have 1801 of up to 2000 lines.';
        expect(
          find.text('$notice 901 lines haven\'t been used recently.'),
          findsOneWidget,
        );
        await tester.tap(_k('explained-lines-review-unused'));
        await tester.pumpAndSettle();
        expect(_texts(tester, _k('unused-line-zork900')), [
          'zork0 twice',
          allOf(
            startsWith('neighbor swing\nTaught '),
            endsWith('\nAnother line for this figure is in use'),
          ),
        ]);
        await tester.tap(_k('unused-line-zork900'));
        await tester.tap(_k('unused-line-zork901'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Delete (2)'));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('2 lines will be deleted. You can undo this.'),
          findsOneWidget,
        );
        await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
        await tester.pumpAndSettle();
        expect(find.text('2 lines deleted.'), findsOneWidget);
        expect(controller.heldLines, 1799);
        expect(controller.held, 900);
        // Under nine tenths of the limit now, but the caller isn't done.
        expect(_k('unused-line-zork902'), findsOneWidget);
        await tester.tap(_k('unused-lines-undo'));
        await tester.pumpAndSettle();
        expect(controller.heldLines, 1801);

        // A whole one counts as the lines it has.
        await stored.saveAll([
          for (final (i, text) in ['zonk', 'zonk twice'].indexed)
            TaughtLesson(
              lesson: WordingLesson(
                id: 'zonk$i',
                text: text,
                figures: [_swing('neighbors')],
                exactOnly: true,
              ),
              form: DanceForm.contra,
              taughtAt: DateTime.utc(2025).add(Duration(minutes: i)),
            ),
        ]);
        await controller.load();
        await tester.pumpAndSettle();
        await tester.tap(_k('unused-line-zonk0'));
        await tester.pumpAndSettle();
        expect(find.text('Delete (2)'), findsOneWidget);
        // A line that comes to it isn't selected with it.
        await stored.saveAll([
          TaughtLesson(
            lesson: WordingLesson(
              id: 'zonk2',
              text: 'zonk slowly',
              figures: [_swing('neighbors')],
              exactOnly: true,
            ),
            form: DanceForm.contra,
            taughtAt: DateTime.utc(2025, 1, 2),
          ),
        ]);
        await controller.load();
        await tester.pumpAndSettle();
        expect(find.text('Delete (0)'), findsOneWidget);
        await tester.tap(_k('unused-line-zonk0'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Delete (3)'));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('3 lines will be deleted. You can undo this.'),
          findsOneWidget,
        );
        await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
        await tester.pumpAndSettle();
        expect(find.text('3 lines deleted.'), findsOneWidget);
        expect(controller.heldLines, 1801);

        // With no unused line there is nothing to review.
        await tester.pageBack();
        await tester.pumpAndSettle();
        await stored.markUsed([for (var i = 900; i < 1801; i++) 'zork$i']);
        await controller.load();
        await tester.pumpAndSettle();
        expect(find.text(notice), findsOneWidget);
        expect(_k('explained-lines-review-unused'), findsNothing);
      },
    );

    testWidgets(
      'are only whole entries while the limit of figures is the near one',
      (tester) async {
        final (_, _, controller) = await _pump(
          tester,
          lessons: [
            ('zork wibble', [_swing('neighbors')], DanceForm.contra, false),
            (
              'zork wibble twice',
              [_swing('neighbors')],
              DanceForm.contra,
              false,
            ),
          ],
          unreadable: 899,
        );
        expect(_k('explained-lines-review-unused'), findsOneWidget);
        await controller.markUsed([controller.taught.first.id]);
        await controller.load();
        await tester.pumpAndSettle();
        expect(controller.isNearlyFull, isTrue);
        expect(_k('explained-lines-nearly-full'), findsNothing);
      },
    );

    testWidgets(
      'count as figures with many lines too, where those are the near limit',
      (tester) async {
        final (_, stored, controller) = await _pump(tester);
        await stored.saveAll([
          for (var i = 0; i < 1802; i++)
            TaughtLesson(
              lesson: WordingLesson(
                id: 'zork$i',
                text: 'zork${i % 950}${i < 950 ? '' : ' twice'}',
                figures: [_swing('neighbors')],
                exactOnly: true,
              ),
              form: DanceForm.contra,
              taughtAt: DateTime.utc(2026).add(Duration(minutes: i)),
            ),
        ]);
        await stored.markUsed([for (var i = 3; i < 950; i++) 'zork$i']);
        await controller.load();
        await tester.pumpAndSettle();
        expect(
          find.text(
            'You have 950 of up to 1000 learned figures. '
            '3 haven\'t been used recently.',
          ),
          findsOneWidget,
        );
        await tester.tap(_k('explained-lines-review-unused'));
        await tester.pumpAndSettle();
        await tester.tap(_k('unused-lines-select-all'));
        await tester.pumpAndSettle();
        expect(find.text('Delete (3)'), findsOneWidget);
      },
    );

    testWidgets('are deleted once selected and confirmed, and come back', (
      tester,
    ) async {
      final (repos, stored, controller) = await _pump(
        tester,
        lessons: [
          ('zork the wibble', [_swing('neighbors')], DanceForm.contra, false),
          ('zonk a wibble', [_swing('partners')], DanceForm.contra, false),
          ('zurk my wibble', [_swing('partners')], DanceForm.contra, false),
          ('zank his wibble', [_hey], DanceForm.contra, false),
        ],
        unreadable: 896,
      );
      final [zork, zonk, zurk, zank] = controller.taught;
      await stored.markUsed([zork.id], at: DateTime.utc(2020, 5, 3));
      await stored.markUsed([zank.id]);
      await controller.load();
      await tester.pumpAndSettle();
      await tester.tap(_k('explained-lines-review-unused'));
      await tester.pumpAndSettle();
      expect(_k('unused-line-${zank.id}'), findsNothing);
      final y = [
        for (final line in [zork, zonk, zurk])
          tester.getTopLeft(_k('unused-line-${line.id}')).dy,
      ];
      expect(y, [...y]..sort());
      expect(
        _texts(tester, _k('unused-line-${zork.id}')).last,
        'neighbor swing\nLast used 5/3/2020',
      );
      expect(
        _texts(tester, _k('unused-line-${zonk.id}')).last,
        contains('not used since'),
      );
      FilledButton delete() => tester.widget(_k('unused-lines-delete'));
      expect(delete().onPressed, isNull);

      await tester.tap(_k('unused-lines-select-all'));
      await tester.pumpAndSettle();
      expect(find.text('Clear selection'), findsOneWidget);
      await tester.tap(_k('unused-line-${zurk.id}'));
      await tester.pumpAndSettle();
      // "Confirm before delete" is off, and it asks all the same.
      await tester.tap(find.text('Delete (2)'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('2 learned figures will be deleted.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(await stored.list(), hasLength(900));

      await tester.tap(find.text('Delete (2)'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await tester.pumpAndSettle();
      expect(controller.taught.map((t) => t.id), [zurk.id, zank.id]);
      expect(await stored.list(), hasLength(898));
      expect(find.text('2 learned figures deleted.'), findsOneWidget);
      await tester.tap(_k('unused-lines-undo'));
      await tester.pumpAndSettle();
      expect(controller.taught, hasLength(4));
      expect(controller.lastUsedOf(zork), DateTime.utc(2020, 5, 3));
      expect(
        (await repos.wordingLessons.lastUsed())[zork.id],
        DateTime.utc(2020, 5, 3),
      );
    });

    testWidgets('fit at a large text size', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await _pump(
        tester,
        size: const Size(320, 640),
        lessons: [
          ('zork the wibble', [_swing('neighbors')], DanceForm.contra, false),
        ],
        unreadable: 899,
      );
      await tester.tap(_k('explained-lines-review-unused'));
      await tester.pumpAndSettle();
      await tester.tap(_k('unused-lines-select-all'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
