// A new dance starts with stand stills that only hold places in it, and the
// figures added to it take those places.
import 'dart:convert';

import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/display_defaults.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/editor/editor_draft_codec.dart';
import 'package:compendium_app/src/editor/figure_draft.dart';
import 'package:compendium_app/src/screens/dance_editor/dance_editor_controller.dart';
import 'package:compendium_app/src/screens/dance_editor_screen.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'figures_support.dart';
import 'support/dance_editor_setup.dart';
import 'support/l10n_harness.dart';
import 'support/test_repositories.dart';
import 'support/type_figure.dart';

Figure _still([int beats = 8]) =>
    testFigure(move: 'stand_still', params: {'beats': beats});

FigureDraft _swing(int beats) =>
    FigureDraft(move: 'swing', params: {'who': 'partners', 'beats': beats});

/// Each row as its move and count, a stand still as `-`.
List<String> _rows(DanceEditorController c) => [
  for (final d in c.figureDrafts)
    d.isLine
        ? d.lineKind!.name
        : '${d.move == 'stand_still' ? '-' : d.move ?? 'group'} ${d.beats}',
];

int _total(DanceEditorController c) =>
    c.figureDrafts.fold(0, (sum, d) => sum + d.beats);

Future<DanceEditorController> _newDance({List<Figure>? starting}) async {
  final repos = openTestRepositories();
  if (starting != null) {
    await repos.settings.set(
      kDefaultDanceFiguresTemplateKey,
      encodeFigures(starting),
    );
  }
  final c = DanceEditorController(
    repositories: repos,
    danceId: null,
    dialects: DialectsByForm.all(Dialect.larksRobins),
    debounce: const Duration(milliseconds: 10),
  );
  addTearDown(c.dispose);
  await c.load(dance: null, fieldDefs: const []);
  return c;
}

void main() {
  group('figures added to a new dance', () {
    test('take the first place left, and the rest stay', () async {
      final c = await _newDance();
      expect(_rows(c), List.filled(8, '- 8'));

      c.appendFigureDrafts([_swing(8)]);
      expect(_rows(c), ['swing 8', ...List.filled(7, '- 8')]);

      c.appendFigureDrafts([
        FigureDraft(move: 'circle', params: {'beats': 8}),
      ]);
      expect(_rows(c), ['swing 8', 'circle 8', ...List.filled(6, '- 8')]);
      expect(_total(c), 64);
    });

    test('take as many places as their beats fill', () async {
      final c = await _newDance();
      c.appendFigureDrafts([_swing(16)]);
      expect(_rows(c), ['swing 16', ...List.filled(6, '- 8')]);
    });

    test('leave the beats they do not fill of the last place', () async {
      final c = await _newDance();
      c.appendFigureDrafts([_swing(4)]);
      expect(_rows(c), ['swing 4', '- 4', ...List.filled(7, '- 8')]);

      c.appendFigureDrafts([_swing(12)]);
      expect(_rows(c), ['swing 4', 'swing 12', ...List.filled(6, '- 8')]);
      expect(_total(c), 64);
    });

    test('go at the end once no place is left', () async {
      final c = await _newDance();
      c.appendFigureDrafts([for (var i = 0; i < 4; i++) _swing(16)]);
      expect(_rows(c), List.filled(4, 'swing 16'));
      c.appendFigureDrafts([_swing(8)]);
      expect(_rows(c).last, 'swing 8');
      expect(_total(c), 72);
    });

    test('that take no time take no place', () async {
      final c = await _newDance();
      c.appendFigureDrafts([
        FigureDraft.line(FigureLineKind.heading),
        FigureDraft(move: 'form_short_waves', params: {'beats': 0}),
        _swing(8)..uncounted = true,
      ]);
      expect(_rows(c), [
        'heading',
        'form_short_waves 0',
        'swing 8',
        ...List.filled(8, '- 8'),
      ]);
    });

    test('pass over a stand still the caller changed', () async {
      for (final change in <void Function(FigureDraft)>[
        (d) => d.note = 'wait for the music',
        (d) => d.progression = true,
        (d) => d.uncounted = true,
        (d) => d.phraseLabel = 'A1',
        (d) => d.params['beats'] = 4,
        (d) => d.walkthroughOverride = 'Wait.',
        (d) => d.wordingOverride = 'wait',
        (d) => d.enteredNew = true,
      ]) {
        final c = await _newDance();
        final kept = c.figureDrafts.first;
        change(kept);
        c.appendFigureDrafts([_swing(8)]);
        expect(c.figureDrafts.first, same(kept));
        expect(c.figureDrafts[1].move, 'swing');
      }
    });

    test('pass over a stand still the caller duplicated', () async {
      final c = await _newDance(starting: [_still()]);
      c.duplicateFigure(c.figureDrafts.single);
      c.appendFigureDrafts([_swing(16)]);
      expect(_rows(c), ['swing 16', '- 8']);
    });

    test('take the places of saved starting figures, and no others', () async {
      final c = await _newDance(
        starting: [
          Figure(move: 'balance', params: const {'beats': 4}),
          _still(),
          Figure(
            move: 'stand_still',
            params: const {'beats': 8},
            note: 'musicians only',
          ),
        ],
      );
      c.appendFigureDrafts([_swing(16)]);
      expect(_rows(c), ['balance 4', 'swing 16', '- 8']);
    });

    test('in a group take its beats, and at least one place', () async {
      final c = await _newDance();
      await c.addMeanwhile();
      expect(_rows(c), ['group 8', ...List.filled(7, '- 8')]);
      await c.addSequence();
      expect(_rows(c), ['group 8', 'group 0', ...List.filled(6, '- 8')]);
      await c.addModifier();
      expect(_rows(c).length, lessThan(9));
      expect(_rows(c)[2], startsWith('group'));
    });

    test('are one step to undo, and the places can be taken again', () async {
      final c = await _newDance();
      c.appendFigureDrafts([_swing(12)]);
      c.undo();
      expect(_rows(c), List.filled(8, '- 8'));
      c.appendFigureDrafts([_swing(8)]);
      expect(_rows(c), ['swing 8', ...List.filled(7, '- 8')]);
    });

    test(
      'still find the places after an autosaved draft is restored',
      () async {
        final c = await _newDance();
        final restored = decodeDraft(encodeDraft(c.captureSnapshot()));
        expect([
          for (final row in restored.figureDrafts) row.toDraft().isOpenPlace,
        ], List.filled(8, true));

        final old = jsonDecode(encodeDraft(c.captureSnapshot())) as Map;
        for (final row in old['figureDrafts'] as List) {
          (row as Map).remove('placeBeats');
        }
        expect([
          for (final row in decodeDraft(jsonEncode(old)).figureDrafts)
            row.toDraft().isOpenPlace,
        ], List.filled(8, false));
      },
    );

    test(
      'added again as now read, take the places of the new reading',
      () async {
        for (final (first, second, rows) in [
          (8, 16, ['swing 16', ...List.filled(6, '- 8')]),
          (16, 8, ['swing 8', ...List.filled(7, '- 8')]),
          (4, 8, ['swing 8', ...List.filled(7, '- 8')]),
          (12, 4, ['swing 4', '- 4', ...List.filled(7, '- 8')]),
        ]) {
          final c = await _newDance();
          final added = [_swing(first)];
          c.appendFigureDrafts(added);
          expect(c.replaceAppendedDrafts(added, [_swing(second)]), isTrue);
          expect(_rows(c), rows, reason: '$first then $second');
          c.undo();
          expect(_rows(c).first, 'swing $first');
        }
      },
    );

    test(
      'added again leave a figure between the places where it was',
      () async {
        final c = await _newDance(
          starting: [
            _still(),
            Figure(move: 'star', params: const {'beats': 8}),
            _still(),
          ],
        );
        final added = [_swing(16)];
        c.appendFigureDrafts(added);
        expect(_rows(c), ['swing 16', 'star 8']);
        c.replaceAppendedDrafts(added, [_swing(8)]);
        expect(_rows(c), ['swing 8', 'star 8', '- 8']);
      },
    );
  });

  test('a dance opened again holds no places: its stand stills are figures, '
      'and added ones go at the end', () async {
    final c = DanceEditorController(
      repositories: openTestRepositories(),
      danceId: 'd1',
      dialects: DialectsByForm.all(Dialect.larksRobins),
      debounce: const Duration(milliseconds: 10),
    );
    addTearDown(c.dispose);
    await c.load(
      dance: Dance(
        id: 'd1',
        title: 'Saved',
        figures: [_still(), _still()],
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      ),
      fieldDefs: const [],
    );
    c.appendFigureDrafts([_swing(8)]);
    expect(_rows(c), ['- 8', '- 8', 'swing 8']);
  });

  group('in the editor', () {
    Future<CompendiumRepositories> open(
      WidgetTester tester, {
      Map<String, Object> settings = const {},
    }) async {
      final repos = openTestRepositories();
      for (final MapEntry(:key, :value) in settings.entries) {
        await repos.settings.set(key, value);
      }
      await tester.binding.setSurfaceSize(const Size(1200, 4000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final dialect = ValueNotifier<Dialect>(Dialect.larksRobins);
      addTearDown(dialect.dispose);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          builder: (context, child) => RepositoriesScope(
            repositories: repos,
            child: ActiveDialectScope(notifier: dialect, child: child!),
          ),
          home: Builder(
            builder: (context) => TextButton(
              key: const ValueKey('open-editor'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<String>(
                  builder: (_) => const DanceEditorScreen(),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('open-editor')));
      await tester.pumpAndSettle();
      return repos;
    }

    Future<List<Figure>> save(
      WidgetTester tester,
      CompendiumRepositories repos,
    ) async {
      await tester.enterText(find.byKey(const ValueKey('title-field')), 'New');
      await tester.tap(find.byKey(const ValueKey('save-dance')));
      await tester.pumpAndSettle();
      return figuresOf((await repos.dances.listAll()).single);
    }

    Future<void> addText(WidgetTester tester, String text) async {
      await tester.tap(find.byKey(const ValueKey('figure-add')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('figure-add-from-text')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('figure-text-sheet-field')),
        text,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('figure-text-sheet-add')));
      await tester.pumpAndSettle();
    }

    testWidgets('a whole dance from text takes every place', (tester) async {
      final repos = await open(tester);
      await addText(
        tester,
        'A1 (16) neighbor balance & swing\n'
        'A2 (8) circle left 3/4\n'
        '(8) partner swing\n'
        'B1 (16) right left through\n'
        'B2 (16) partner balance & swing',
      );
      expect(find.text('Total: 64 / 64 beats'), findsOneWidget);
      final saved = await save(tester, repos);
      expect(saved.map((f) => f.beats), [16, 8, 8, 16, 16]);
      expect(saved.map((f) => f.move), isNot(contains('stand_still')));
    });

    testWidgets('one line from text is the first figure, in A1', (
      tester,
    ) async {
      final repos = await open(tester);
      await addText(tester, '(8) partner swing');
      expect(find.text('Total: 64 / 64 beats'), findsOneWidget);
      final saved = await save(tester, repos);
      expect(saved.map((f) => f.move), [
        'swing',
        ...List.filled(7, 'stand_still'),
      ]);
    });

    testWidgets('Add figure opens the first place left, then adds a row', (
      tester,
    ) async {
      final repos = await open(tester);
      for (var i = 0; i < 9; i++) {
        await typeNewFigure(tester, '(8) partner swing');
      }
      final saved = await save(tester, repos);
      expect(saved.map((f) => f.move), List.filled(9, 'swing'));
    });

    testWidgets('a stand still the caller chose is theirs, and Add figure goes '
        'on to the next place', (tester) async {
      for (final choose in [true, false]) {
        final repos = await open(tester);
        final box = await addEmptyFigure(tester);
        await tester.enterText(box, 'stand still');
        await tester.pumpAndSettle();
        if (choose) {
          await tester.tap(
            find.byKey(const ValueKey('figure-0-move-option-stand_still')),
          );
        } else {
          await tester.testTextInput.receiveAction(TextInputAction.done);
        }
        await tester.pumpAndSettle();
        await typeNewFigure(tester, '(8) partner swing');
        await addText(tester, '(8) circle left');
        final saved = await save(tester, repos);
        expect(saved.map((f) => f.move), [
          'stand_still',
          'swing',
          'circle',
          ...List.filled(5, 'stand_still'),
        ]);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('a group added over text not yet entered keeps the text', (
      tester,
    ) async {
      final repos = await open(tester);
      await tester.enterText(await addEmptyFigure(tester), 'partner swing');
      await tester.tap(find.byKey(const ValueKey('figure-add')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('figure-add-meanwhile')));
      await tester.pumpAndSettle();
      final saved = await save(tester, repos);
      expect(saved.first.move, 'swing');
      expect(saved[1].isMeanwhile, isTrue);
      expect(saved, hasLength(8));
    });

    testWidgets('the stand stills of an English dance still hold places when '
        'its meter changes their counts', (tester) async {
      final repos = await open(
        tester,
        settings: {kDefaultDanceFormKey: DanceForm.ecd.name},
      );
      await openDanceEditorSetup(tester);
      await tester.enterText(find.byKey(const ValueKey('meter-field')), '3/4');
      await tester.pumpAndSettle();
      await addText(tester, '(12) partners set');
      final saved = await save(tester, repos);
      expect(saved.map((f) => f.beats), List.filled(8, 12));
      expect(saved.first.move, isNot('stand_still'));
      expect(saved.skip(1).map((f) => f.move), List.filled(7, 'stand_still'));
    });

    testWidgets('a stand still the caller changed stays theirs when the meter '
        'gives it the count a place had', (tester) async {
      final repos = await open(
        tester,
        settings: {kDefaultDanceFormKey: DanceForm.ecd.name},
      );
      await tester.tap(find.byKey(const ValueKey('figure-0-summary')));
      await tester.pumpAndSettle();
      // Two bars of 2 beats, where a place has four.
      await tester.enterText(find.byKey(const ValueKey('figure-0-beats')), '2');
      await tester.pumpAndSettle();
      await openDanceEditorSetup(tester);
      await tester.enterText(find.byKey(const ValueKey('meter-field')), '4/4');
      await tester.pumpAndSettle();
      await addText(tester, '(16) partners set');
      final saved = await save(tester, repos);
      expect(saved.map((f) => f.beats), [8, ...List.filled(7, 16)]);
      expect(saved.first.move, 'stand_still');
      expect(saved[1].move, isNot('stand_still'));
    });

    testWidgets('a meter typed over while it is being entered leaves the '
        'places as they were', (tester) async {
      final repos = await open(
        tester,
        settings: {kDefaultDanceFormKey: DanceForm.ecd.name},
      );
      await openDanceEditorSetup(tester);
      final meter = find.byKey(const ValueKey('meter-field'));
      await tester.enterText(meter, '4/4');
      await tester.pump();
      await tester.enterText(meter, '3/4');
      await tester.pumpAndSettle();
      await addText(tester, '(12) partners set');
      final saved = await save(tester, repos);
      expect(saved.map((f) => f.beats), List.filled(8, 12));
      expect(saved.first.move, isNot('stand_still'));
    });

    testWidgets('a stand still chosen in a place takes its saved defaults', (
      tester,
    ) async {
      final repos = await open(
        tester,
        settings: {
          kDefaultMoveParamOverridesKey: encodeMoveParamOverrides({
            'stand_still': {'beats': 4},
          }),
        },
      );
      await tester.enterText(await addEmptyFigure(tester), 'stand still');
      await tester.pumpAndSettle();
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      final saved = await save(tester, repos);
      expect(saved.map((f) => f.beats), [4, ...List.filled(7, 8)]);
    });

    testWidgets('a bar range from text counts from the place it takes, not the '
        'end of the list', (tester) async {
      // Bars of 3 beats in A, and of 2 in B, which starts after the third
      // stand still.
      final repos = await open(
        tester,
        settings: {
          kDefaultDanceFormKey: DanceForm.ecd.name,
          kDefaultDancePhraseStructureKey: 'A:2*4*3 + B:1*8*2',
          kDefaultDanceFiguresTemplateKey: encodeFigures([
            for (var i = 0; i < 3; i++) _still(),
          ]),
        },
      );
      await addText(tester, '1-4 lead up');
      final saved = await save(tester, repos);
      expect(saved.map((f) => f.beats), [12, 4, 8]);
    });
  });
}
