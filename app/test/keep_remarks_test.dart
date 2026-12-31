// "Keep words in brackets as a note" (ADR-015 §5): off until the caller turns it
// on, where they say what such a line means or in the list of learned figures.
import 'package:compendium_app/src/data/keep_remarks.dart';
import 'package:compendium_app/src/editor/figure_draft.dart';
import 'package:compendium_app/src/screens/explain_line_screen.dart';
import 'package:compendium_app/src/widgets/figure_list_editor.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/lessons_editor.dart';
import 'support/type_figure.dart';

final _swing = testFigure(
  move: 'swing',
  params: const {'who': 'neighbors', 'beats': 8},
);

Finder _k(String key) => find.byKey(ValueKey(key));
Finder _line(String text) => _k('unread-line-contra-$text');
final _box = _k('explain-line-keep-remarks');
final _screen = find.byType(ExplainLineScreen);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Pastes [lines], and opens the first one's question.
Future<void> _ask(WidgetTester tester, List<String> lines) async {
  await _tap(tester, _k('figure-add'));
  await _tap(tester, _k('figure-add-from-text'));
  await tester.enterText(_k('figure-text-sheet-field'), lines.join('\n'));
  await tester.pumpAndSettle();
  await _tap(tester, _k('figure-text-sheet-add'));
  await _tap(tester, _k('unread-lines-review'));
  await _tap(tester, _line(lines.first));
}

Future<void> _choose(WidgetTester tester, String move, {int row = 0}) async {
  final field = find.descendant(
    of: _screen,
    matching: _k('figure-$row-move-input'),
  );
  await tester.enterText(field, move);
  await tester.pumpAndSettle();
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await tester.pumpAndSettle();
}

List<(String, String?)> _notes(List<Figure> figures) => [
  for (final figure in figures) (figure.move, figure.note),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the choice is offered with such a line, and then goes for the '
      'others', (tester) async {
    final repos = await pumpLessonsEditor(
      tester,
      lessons: {
        'zork the wibble': [_swing],
      },
    );
    await _ask(tester, [
      'zork the wibble (to N2)',
      'zork the wibble (and smile)',
    ]);
    expect(tester.widget<CheckboxListTile>(_box).value, isFalse);
    await _tap(tester, _box);
    // Nothing is kept before Save.
    expect(await repos.settings.get(kKeepBracketedRemarksKey), isNull);
    await _tap(tester, _k('explain-line-save'));
    expect(await repos.settings.get(kKeepBracketedRemarksKey), isTrue);
    expect(_line('zork the wibble (and smile)'), findsNothing);
    expect(_notes(await saveLessonsDance(tester, repos)), [
      ('swing', 'to N2'),
      ('swing', 'and smile'),
    ]);
  });

  testWidgets('left alone, it changes nothing', (tester) async {
    final repos = await pumpLessonsEditor(
      tester,
      lessons: {
        'zork the wibble': [_swing],
      },
    );
    await _ask(tester, [
      'zork the wibble (to N2)',
      'zork the wibble (and smile)',
    ]);
    await _tap(tester, _k('explain-line-save'));
    expect(await repos.settings.get(kKeepBracketedRemarksKey), isNull);
    expect(_line('zork the wibble (and smile)'), findsOneWidget);
  });

  testWidgets('a line with no such words has no such choice', (tester) async {
    await pumpLessonsEditor(tester);
    await _ask(tester, ['zork (8)', 'blit']);
    expect(_screen, findsOneWidget);
    expect(_box, findsNothing);
  });

  testWidgets('a figure chosen for the line has the words as its note, so that '
      'the rule is one for lines with others too', (tester) async {
    final repos = await pumpLessonsEditor(tester, keepRemarks: true);
    await _ask(tester, ['zork (to N2)', 'zork (and smile)', 'zork']);
    expect(_box, findsNothing);
    await _choose(tester, 'right left through');
    await _tap(tester, _k('explain-line-save'));
    expect(_notes(await saveLessonsDance(tester, repos)), [
      ('right_left_through', 'to N2'),
      ('right_left_through', 'and smile'),
      ('right_left_through', null),
    ]);
  });

  testWidgets('with several figures it is that of the last', (tester) async {
    final repos = await pumpLessonsEditor(tester, keepRemarks: true);
    await _ask(tester, ['zork (to N2)', 'zork (and smile)']);
    await _choose(tester, 'right left through');
    await addEmptyFigure(tester);
    await _choose(tester, 'long lines', row: 1);
    await _tap(tester, _k('explain-line-save'));
    expect(_notes(await saveLessonsDance(tester, repos)), [
      ('right_left_through', null),
      ('long_lines', 'to N2'),
      ('right_left_through', null),
      ('long_lines', 'and smile'),
    ]);
  });

  testWidgets('a note that the caller has changed stays where it is', (
    tester,
  ) async {
    final repos = await pumpLessonsEditor(tester, keepRemarks: true);
    await _ask(tester, ['zork (to N2)', 'blit']);
    await _choose(tester, 'right left through');
    final list = tester.widget<FigureListEditor>(
      find.descendant(of: _screen, matching: find.byType(FigureListEditor)),
    );
    list.drafts.single.note = 'to the next';
    list.onChanged();
    await tester.pumpAndSettle();
    await addEmptyFigure(tester);
    await _choose(tester, 'long lines', row: 1);
    await _tap(tester, _k('explain-line-save'));
    await _tap(tester, _k('unread-lines-done'));
    expect(_notes(await saveLessonsDance(tester, repos)).take(2), [
      ('right_left_through', 'to the next'),
      ('long_lines', null),
    ]);
  });

  testWidgets('a suggestion that has the words as its note passes them on', (
    tester,
  ) async {
    final repos = await pumpLessonsEditor(
      tester,
      lessons: {
        'zork the wibble': [_swing],
      },
    );
    await _ask(tester, ['zork the wibble (to N2)', 'blit']);
    await _tap(tester, _box);
    await addEmptyFigure(tester);
    await _choose(tester, 'long lines', row: 1);
    await _tap(tester, _k('explain-line-save'));
    await _tap(tester, _k('unread-lines-done'));
    expect(_notes(await saveLessonsDance(tester, repos)).take(2), [
      ('swing', null),
      ('long_lines', 'to N2'),
    ]);
  });

  testWidgets('whatever capitals the line has', (tester) async {
    final repos = await pumpLessonsEditor(
      tester,
      lessons: {
        'zork the wibble': [_swing],
      },
    );
    await typeNewFigure(tester, 'zork the wibble (Larks lead)');
    await _tap(tester, _k('unread-line-choose'));
    await _tap(tester, _box);
    await addEmptyFigure(tester);
    await _choose(tester, 'long lines', row: 1);
    await _tap(tester, _k('explain-line-save'));
    expect(
      [
        for (final (move, note) in _notes(
          await saveLessonsDance(tester, repos),
        ))
          (move, note?.toLowerCase()),
      ],
      [('swing', null), ('long_lines', 'role1s lead')],
    );
  });

  testWidgets('a group can have them too', (tester) async {
    final repos = await pumpLessonsEditor(tester, keepRemarks: true);
    await _ask(tester, ['zork (to N2)', 'zork (and smile)']);
    await _choose(tester, 'long lines');
    final list = tester.widget<FigureListEditor>(
      find.descendant(of: _screen, matching: find.byType(FigureListEditor)),
    );
    // As the editor adds one: it has no move until it is saved.
    list.drafts.add(
      FigureDraft(
        meanwhileSides: [
          FigureDraft.fromFigure(_swing),
          FigureDraft.fromFigure(_swing),
        ],
      ),
    );
    list.onChanged();
    await tester.pumpAndSettle();
    await _tap(tester, _k('explain-line-save'));
    expect(_notes(await saveLessonsDance(tester, repos)), [
      ('long_lines', null),
      (meanwhileMove, 'to N2'),
      ('long_lines', null),
      (meanwhileMove, 'and smile'),
    ]);
  });

  testWidgets('and keeps them when the choice goes again', (tester) async {
    final repos = await pumpLessonsEditor(
      tester,
      lessons: {
        'zork the wibble': [_swing],
      },
    );
    await _ask(tester, ['zork the wibble (to N2)', 'blit']);
    await _tap(tester, _box);
    await _tap(tester, _box);
    await _tap(tester, _k('explain-line-save'));
    await _tap(tester, _k('unread-lines-done'));
    expect(_notes(await saveLessonsDance(tester, repos)).first, (
      'swing',
      'to N2',
    ));
  });

  testWidgets('a row that waits is asked about with what it reads as now', (
    tester,
  ) async {
    await pumpLessonsEditor(tester);
    await typeNewFigure(tester, 'hey for four (slowly)');
    expect(_k('unread-line-choose'), findsOneWidget);
    KeepRemarksScope.notifierOf(
      tester.element(_k('unread-line-choose')),
    ).value = true;
    await tester.pumpAndSettle();
    expect(find.text('Review match'), findsOneWidget);
    await _tap(tester, _k('unread-line-choose'));
    expect(_notes(tester.widget<ExplainLineScreen>(_screen).guess), [
      ('hey', 'slowly'),
    ]);
  });

  testWidgets('the others are read even when the rule can\'t be saved', (
    tester,
  ) async {
    final repos = await pumpLessonsEditor(
      tester,
      keepError: WordingLessonLimitReached(),
    );
    await typeNewFigure(tester, 'zork (to N2)');
    await typeNewFigure(tester, 'hey for four (slowly)');
    await _tap(tester, _k('unread-line-choose').first);
    await _choose(tester, 'right left through');
    await _tap(tester, _box);
    await _tap(tester, _k('explain-line-save'));
    expect(_notes(await saveLessonsDance(tester, repos)), [
      ('right_left_through', 'to N2'),
      ('hey', 'slowly'),
    ]);
  });

  testWidgets(
    'a shorthand for a figure of the caller\'s own is not read as the '
    'app\'s for having a remark',
    (tester) async {
      final repos = await pumpLessonsEditor(
        tester,
        keepRemarks: true,
        ownToken: 'hey for four',
      );
      for (final line in [
        'hey for four (slowly)',
        'swing; hey for four (gently)',
        'hey for four, (calmly)',
      ]) {
        await typeNewFigure(tester, line);
      }
      await _tap(tester, _k('figure-add'));
      await _tap(tester, _k('figure-add-from-text'));
      await tester.enterText(
        _k('figure-text-sheet-field'),
        'hey for four (smoothly)',
      );
      await tester.pumpAndSettle();
      await _tap(tester, _k('figure-text-sheet-add'));
      await _tap(tester, _k('unread-lines-not-now'));
      expect([
        for (final figure in await saveLessonsDance(tester, repos))
          if (figure.move == 'hey') figure.note,
      ], isEmpty);
    },
  );

  testWidgets('chosen for a row of the dance, it reads the others that wait', (
    tester,
  ) async {
    final repos = await pumpLessonsEditor(
      tester,
      lessons: {
        'zork the wibble': [_swing],
      },
    );
    await typeNewFigure(tester, 'zork the wibble (to N2)');
    await typeNewFigure(tester, 'zork the wibble (and smile)');
    // The app's own reader takes this one without its remark.
    await typeNewFigure(tester, 'hey for four (slowly)');
    await _tap(tester, _k('unread-line-choose').first);
    await _tap(tester, _box);
    await _tap(tester, _k('explain-line-save'));
    expect(_k('unread-line-choose'), findsNothing);
    expect(_notes(await saveLessonsDance(tester, repos)), [
      ('swing', 'to N2'),
      ('swing', 'and smile'),
      ('hey', 'slowly'),
    ]);
  });

  testWidgets('the note goes again when the choice does', (tester) async {
    final repos = await pumpLessonsEditor(tester);
    await _ask(tester, ['zork (to N2)', 'blit']);
    await _choose(tester, 'right left through');
    await _tap(tester, _box);
    await _tap(tester, _box);
    await _tap(tester, _k('explain-line-save'));
    await _tap(tester, _k('unread-lines-done'));
    final figures = await saveLessonsDance(tester, repos);
    expect(
      (figures.first.move, figures.first.note),
      ('right_left_through', null),
    );
    expect(await repos.settings.get(kKeepBracketedRemarksKey), isNull);
  });
}
