import 'dart:convert';
import 'dart:io';

import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart' show testFigure;
import 'package:flutter_test/flutter_test.dart';

import 'package:compendium_app/src/editor/editor_draft_codec.dart';
import 'package:compendium_app/src/editor/figure_draft.dart';
import 'package:compendium_app/src/editor/line_reading.dart';
import 'package:compendium_app/src/data/display_defaults.dart';
import 'package:compendium_app/src/data/settings_keys.dart';
import 'package:compendium_app/src/data/validation_issue_labels.dart';
import 'package:compendium_app/src/screens/dance_editor/dance_editor_controller.dart';

import 'support/fake_clock.dart';
import 'support/figure_lines.dart';
import 'support/starting_figures.dart';
import 'support/test_repositories.dart';
import 'support/new_dance_draft.dart';
import 'figures_support.dart';

/// Pure-Dart unit tests for [DanceEditorController]: they construct the
/// controller directly (no widget tree) and drive its mutation methods to
/// assert undo/redo, debounced autosave, and save-assembly behaviour. This
/// complements the widget-level `editor_autosave_undo_test.dart` by exercising
/// the extracted controller in isolation.
///
/// Tests build the controller with a short [testDebounce]. A test that waits a
/// fixed time for its debounce timers (`settleDebounce`) runs on a fake clock
/// (`testOnFakeClock`), so the timers have fired when the wait ends. One that
/// polls until the draft is written (`draftPersisted`) may run on real timers.
extension on DanceEditorController {
  /// What a line read as [figures] does in a row just added: [addFigure], then
  /// Enter in its Move box. Returns the rows it gave.
  int typeNewFigure(List<Figure> figures) {
    addFigure();
    return replaceWithFreeTextFigures(figureDrafts.last, figures);
  }
}

void main() {
  const testDebounce = Duration(milliseconds: 10);
  final now = DateTime.utc(2026, 1, 1);

  Dance sampleDance({
    String id = 'd1',
    String title = 'My Dance',
    List<String> tunes = const [],
  }) => Dance(
    id: id,
    title: title,
    figures: const [],
    tunes: tunes,
    createdAt: now,
    updatedAt: now,
  );

  /// Builds a loaded controller for a new (danceId == null) dance.
  Future<DanceEditorController> newDanceController(
    CompendiumRepositories repos,
  ) async {
    final controller = DanceEditorController(
      repositories: repos,
      danceId: null,
      dialects: DialectsByForm.all(Dialect.larksRobins),
      debounce: testDebounce,
    );
    await controller.load(dance: null, fieldDefs: const []);
    return controller;
  }

  /// Appends an empty row, as clearing a row's move leaves one.
  void addBlankRow(DanceEditorController controller) {
    controller.figureDrafts.add(FigureDraft());
    controller.onFiguresChanged();
  }

  /// Waits past the injected undo/autosave [testDebounce] window, then lets the
  /// async draft write settle. Its callers run on a fake clock
  /// ([testOnFakeClock]), so the timer has fired when the wait ends, however
  /// loaded the machine is.
  Future<void> settleDebounce() => Future<void>.delayed(testDebounce * 2);

  /// Polls until the autosave draft exists (or times out), tolerating the async
  /// db write kicked off by the debounce timer.
  Future<bool> draftPersisted(CompendiumRepositories repos, String key) async {
    for (var i = 0; i < 40; i++) {
      if (await repos.settings.contains(key)) return true;
      await Future<void>.delayed(const Duration(milliseconds: 25));
    }
    return false;
  }

  test('opening and saving a dance keeps its headings, comments and diagrams '
      'as they are', () async {
    final repos = openTestRepositories();
    Figure line(String kind, String text, [String? drawing]) => testFigure(
      move: customMove,
      params: {
        'text': text,
        'beats': 0,
        lineKindParam: kind,
        drawingParam: ?drawing,
      },
    );
    final figures = [
      line('heading', 'Part 1: role1s active'),
      testFigure(move: 'swing', params: const {'who': 'partners', 'beats': 16}),
      line('comment', 'All home'),
      // Its letters are role words and its spaces are the picture.
      line('diagram', 'Diagram', '  Lark   Robin \n x  o\t\n '),
      // Holds nothing, so it isn't written back (ADR-014 §3.4).
      line('diagram', 'Diagram', ' \n '),
    ];
    final dance = sampleDance().copyWith(figures: figures);
    await repos.dances.create(dance);
    final controller = DanceEditorController(
      repositories: repos,
      danceId: dance.id,
      dialects: DialectsByForm.all(Dialect.larksRobins),
      debounce: testDebounce,
    );
    addTearDown(controller.dispose);
    await controller.load(dance: dance, fieldDefs: const []);
    expect(
      (controller.buildDance().figuresSource as DecodedFigures).figures,
      figures.take(4),
    );
  });

  group("a step's marks (ADR-014 §5 and §6)", () {
    Future<DanceEditorController> open(List<Figure> figures) async {
      final repos = openTestRepositories();
      final dance = sampleDance().copyWith(figures: figures);
      await repos.dances.create(dance);
      final controller = DanceEditorController(
        repositories: repos,
        danceId: dance.id,
        dialects: DialectsByForm.all(Dialect.larksRobins),
        debounce: testDebounce,
      );
      addTearDown(controller.dispose);
      await controller.load(dance: dance, fieldDefs: const []);
      return controller;
    }

    /// The warnings about how the figures fill the tune's phrases.
    List<String> phraseCodes(DanceEditorController controller) => [
      for (final issue in controller.warnings)
        if (issue.code.contains('phrase') || issue.code.contains('beats'))
          issue.code,
    ];

    Figure freeText(String text, int beats) =>
        testFigure(move: customMove, params: {'text': text, 'beats': beats});

    List<Figure> built(DanceEditorController controller) =>
        (controller.buildDance().figuresSource as DecodedFigures).figures;

    Figure circle({String? label, bool uncounted = false}) => testFigure(
      move: 'circle',
      params: const {'direction': 'left', 'beats': 16},
    ).withStepMarks(uncounted: uncounted, phraseLabel: label);

    final figures = [
      circle(),
      circle(label: 'A3'),
      Figure.sequence(
        figures: [circle(), circle()],
        beats: 32,
      ).withStepMarks(uncounted: true, phraseLabel: 'B2'),
      freeText('Rest', 8).withStepMarks(uncounted: true),
    ];

    test('are saved as they were opened, with nothing changed', () async {
      final controller = await open(figures);
      expect(built(controller), figures);
      expect(controller.dirty, isFalse);
    });

    test('stay on the row when another move is picked or typed', () async {
      final controller = await open([
        figures[1],
        circle(uncounted: true, label: 'Tag'),
      ]);
      controller.figureDrafts.first
        ..move = 'swing'
        ..params.clear()
        ..params['beats'] = 16;
      expect(
        controller.replaceWithFreeTextFigures(controller.figureDrafts.last, [
          testFigure(move: 'star', params: const {'beats': 8}),
          testFigure(move: 'chain', params: const {'beats': 8}),
        ]),
        2,
      );
      expect(
        [
          for (final figure in built(controller))
            (figure.move, figure.isUncounted, figure.phraseLabel),
        ],
        [('swing', false, 'A3'), ('star', true, 'Tag'), ('chain', true, null)],
      );
    });

    test('survive undo, a copy, and an unsaved draft', () async {
      final controller = await open(figures);
      List<Figure> figuresFrom(Iterable<FigureDraft> rows) => [
        for (final row in rows) ...row.toFigures(resolveCompound: (_) => null),
      ];
      expect(
        figuresFrom([for (final row in controller.figureDrafts) row.clone()]),
        figures,
      );
      final stored = decodeDraft(encodeDraft(controller.captureSnapshot()));
      expect(
        figuresFrom([for (final row in stored.figureDrafts) row.toDraft()]),
        figures,
      );
      controller.figureDrafts.first.phraseLabel = 'Tag';
      controller.figureDrafts.last.uncounted = false;
      controller.pushUndoNow();
      controller.undo();
      expect(built(controller), figures);
      controller.redo();
      expect(built(controller).first.phraseLabel, 'Tag');
      expect(built(controller).last.isUncounted, isFalse);
    });

    test('mean nothing on a row made a heading, or inside a group', () async {
      final controller = await open([
        freeText('Part 2', 0).withStepMarks(uncounted: true, phraseLabel: 'A3'),
        Figure.sequence(
          figures: [
            circle(label: 'A3', uncounted: true),
            circle(),
          ],
          beats: 32,
        ),
      ]);
      controller.figureDrafts.first.makeLine(FigureLineKind.heading);
      final [heading, group] = built(controller);
      expect(heading.lineKind, FigureLineKind.heading);
      expect(heading.hasStepMarks, isFalse);
      expect(group.subFigures.any((child) => child.hasStepMarks), isFalse);
      // Nor do they come back when the rows are figures of the dance again.
      controller
        ..replaceWithFreeTextFigures(controller.figureDrafts.first, [circle()])
        ..ungroupContainer(controller.figureDrafts.last);
      expect(
        [for (final figure in built(controller)) figure.hasStepMarks],
        [false, false, false],
      );
    });

    int total(DanceEditorController controller) =>
        built(controller).fold(0, (sum, figure) => sum + figure.countedBeats);

    test('are set on every figure of a passage in one step, and undone in one, '
        'with the labels kept', () async {
      final before = [
        circle(),
        figureLineOf(FigureLineKind.heading, text: 'Tag'),
        circle(label: 'A3'),
        circle(uncounted: true),
      ];
      final controller = await open(before);
      controller.setUncounted(controller.figureDrafts.skip(1), uncounted: true);
      // A heading takes no mark, and no label is stored.
      final after = [
        before[0],
        before[1],
        circle(label: 'A3', uncounted: true),
        before[3],
      ];
      expect(built(controller), after);
      expect(controller.dirty, isTrue);
      controller.undo();
      expect(built(controller), before);
      controller.redo();
      expect(built(controller), after);

      controller.setUncounted(controller.figureDrafts, uncounted: false);
      expect(built(controller), [before[0], before[1], before[2], circle()]);
    });

    test('setting what is set already is no edit', () async {
      final before = [
        circle(),
        figureLineOf(FigureLineKind.heading, text: 'Tag'),
        circle(uncounted: true),
      ];
      final controller = await open(before);
      controller
        ..setUncounted([controller.figureDrafts[1]], uncounted: true)
        ..setUncounted([controller.figureDrafts.last], uncounted: true)
        ..setUncounted([controller.figureDrafts.first], uncounted: false)
        ..setUncounted([FigureDraft(move: 'circle')], uncounted: true);
      expect(controller.dirty, isFalse);
      expect(controller.canUndo, isFalse);
    });

    // ADR-014 §5: a group with one marked step in it would count it again, and
    // one with a label on its second would lose it.
    test('stop two figures being grouped where they differ, and are the '
        "group's and then the figures' again where they don't", () async {
      final kinds = {
        modifierMove: (DanceEditorController c) =>
            c.groupFigureWithNextAsModifier(c.figureDrafts.first),
        meanwhileMove: (DanceEditorController c) =>
            c.groupFigureWithNext(c.figureDrafts.first),
        sequenceMove: (DanceEditorController c) =>
            c.groupFigureWithNextAsSequence(c.figureDrafts.first),
      };
      Figure eight({String? label, bool uncounted = false}) => testFigure(
        move: 'circle',
        params: const {'direction': 'left', 'beats': 8},
      ).withStepMarks(uncounted: uncounted, phraseLabel: label);

      for (final MapEntry(key: kind, value: group) in kinds.entries) {
        for (final apart in [
          [eight(uncounted: true), eight()],
          [eight(), eight(uncounted: true)],
          [eight(), eight(label: 'Tag')],
          [eight(label: 'A3'), eight(label: 'A3')],
        ]) {
          final controller = await open(apart);
          group(controller);
          expect(built(controller), apart, reason: kind);
        }
        for (final together in [
          [eight(uncounted: true, label: 'Tag'), eight(uncounted: true)],
          [eight(uncounted: true), eight(uncounted: true)],
          [eight(label: 'A3'), eight()],
        ]) {
          final controller = await open(together);
          final counted = total(controller);
          group(controller);
          final grouped = built(controller).single;
          expect(grouped.move, kind);
          expect(grouped.isUncounted, together.first.isUncounted);
          expect(grouped.phraseLabel, together.first.phraseLabel);
          expect(grouped.subFigures.any((f) => f.hasStepMarks), isFalse);
          if (kind == sequenceMove || counted == 0) {
            expect(total(controller), counted, reason: kind);
          }

          controller.ungroupContainer(controller.figureDrafts.single);
          expect(built(controller), [
            together[0],
            together[1],
          ], reason: '$kind ungrouped');
        }
      }
    });

    test("are the group's alone while it holds the figures", () async {
      final controller = await open([
        circle(uncounted: true, label: 'Tag'),
        circle(uncounted: true),
      ]);
      controller.groupFigureWithNext(controller.figureDrafts.first);
      final group = controller.figureDrafts.single;
      controller.setUncounted([group], uncounted: false);
      group.phraseLabel = null;
      controller.ungroupContainer(group);
      expect(built(controller), [circle(), circle()]);
    });

    test('go to the figure left when a group loses its others', () async {
      final controller = await open([
        Figure.meanwhile(
          figures: [circle(), circle()],
          beats: 16,
        ).withStepMarks(uncounted: true, phraseLabel: 'Tag'),
      ]);
      final group = controller.figureDrafts.single;
      controller.collapseMeanwhileGroup(group, group.containerChildren!.last);
      expect(built(controller), [circle(label: 'Tag', uncounted: true)]);
    });

    test('are kept by a copy, but for the label', () async {
      // Said again on the copy, B1 would start the phrase over.
      final controller = await open([circle(label: 'B1', uncounted: true)]);
      controller.duplicateFigure(controller.figureDrafts.single);
      expect(built(controller), [
        circle(label: 'B1', uncounted: true),
        circle(uncounted: true),
      ]);
    });

    test('are what the count and the warnings go by', () async {
      final counted = [for (var i = 0; i < 4; i++) circle()];
      final controller = await open([...counted, circle(uncounted: true)]);
      expect(phraseCodes(controller), isEmpty);
      // The control: counted, it is a phrase too many.
      final longer = await open([...counted, circle()]);
      expect(phraseCodes(longer), isNotEmpty);
    });

    test('are what a new row\'s place is worked out from', () async {
      final controller = await open([
        circle(),
        circle(uncounted: true),
        circle(label: 'B2'),
      ]);
      int startAfter(int rows, {bool replacing = false}) => figureStartBeat(
        controller.figureDrafts.take(rows),
        structure: controller.figurePhraseStructure,
        replacing: replacing ? controller.figureDrafts[rows] : null,
      );
      expect([for (var i = 0; i < 4; i++) startAfter(i)], [0, 16, 16, 64]);
      // What is typed over a row starts where that row's marks put it.
      expect(startAfter(1, replacing: true), 0);
      expect(startAfter(2, replacing: true), 48);
    });
  });

  test("opening and saving a Caller's Box dance keeps the beats of a line of "
      'steps', () async {
    // Dances 985 and 7217.
    final imported = CallersBoxAdapter()
        .parse(
          RawRecord(
            source: ProvenanceSource.callersbox,
            externalId: '985',
            permission: 'full',
            payload: jsonEncode({
              'ID': '985',
              'Name': 'Steps',
              'Permission': 'full',
              'phrases': [
                {
                  'name': 'A1',
                  'figures': [
                    '(8) Ones lead down through twos; separate; cast up to '
                        'place',
                    '(8) Men cast right; orbit clockwise 1/2 || Women turn '
                        'single right',
                  ],
                },
              ],
            }),
          ),
        )
        .dance;
    final figures = (imported.figuresSource as DecodedFigures).figures;
    expect(figures.first.isSequence, isTrue);
    expect(figures.last.subFigures.first.isSequence, isTrue);
    final repos = openTestRepositories();
    final dance = sampleDance().copyWith(figures: figures);
    await repos.dances.create(dance);
    final controller = DanceEditorController(
      repositories: repos,
      danceId: dance.id,
      dialects: DialectsByForm.all(Dialect.larksRobins),
      debounce: testDebounce,
    );
    addTearDown(controller.dispose);
    await controller.load(dance: dance, fieldDefs: const []);
    expect(
      (controller.buildDance().figuresSource as DecodedFigures).figures,
      figures,
    );
  });

  for (final existing in [false, true]) {
    test(
      'roll away restore, save and two reopens (${existing ? 'existing' : 'new'} dance)',
      () async {
        final repos = openTestRepositories();
        final original = sampleDance();
        if (existing) await repos.dances.create(original);
        final raw = jsonDecode(
          File('test/fixtures/draft_0_11_2_roll_away.json').readAsStringSync(),
        );
        final key = danceEditorDraftKey(existing ? original.id : 'new');
        await repos.settings.set(key, raw);
        final controller = DanceEditorController(
          repositories: repos,
          danceId: existing ? original.id : null,
          dialects: DialectsByForm.all(Dialect.larksRobins),
        );
        addTearDown(controller.dispose);
        await controller.load(
          dance: existing ? original : null,
          fieldDefs: const [],
        );
        final pending = controller.pendingDraft!;
        expect(() => controller.applyRestoredDraft(pending), throwsStateError);
        expect(() => controller.applySnapshot(pending), throwsStateError);
        expect(await repos.settings.get(key), raw);
        controller.applyRestoredDraft(
          confirmDraftRollAways(pending, {
            '1': true,
            '2.1': false,
            '2.2': true,
          }),
        );
        final dance = controller.buildDance();
        if (existing) {
          await repos.dances.update(dance);
        } else {
          await repos.dances.create(dance);
        }
        for (var reopen = 0; reopen < 2; reopen++) {
          final loaded = (await repos.dances.getById(dance.id))!;
          expect(figuresOf(loaded).first.params['halfSashay'], isTrue);
          expect(
            figuresOf(loaded)[1].subFigures.first.params['halfSashay'],
            isFalse,
          );
          expect(
            figuresOf(loaded)[1].subFigures.last.params['halfSashay'],
            isTrue,
          );
          final editor = DanceEditorController(
            repositories: repos,
            danceId: loaded.id,
            dialects: DialectsByForm.all(Dialect.larksRobins),
          );
          await editor.load(dance: loaded, fieldDefs: const []);
          await repos.dances.update(editor.buildDance());
          editor.dispose();
        }
      },
    );
  }

  group("a square's own fields (ADR-007 §8.1)", () {
    test(
      'load, set, undo and save them; a text is saved only with `other`',
      () async {
        final repos = openTestRepositories();
        final controller = DanceEditorController(
          repositories: repos,
          danceId: 'd1',
          dialects: DialectsByForm.all(Dialect.larksRobins),
          debounce: testDebounce,
        );
        addTearDown(controller.dispose);
        await controller.load(
          dance: sampleDance(id: 'd1', title: 'Square').copyWith(
            form: DanceForm.square,
            squareKind: SquareKind.patter,
            repeatOrder: SquareRepeatOrder.other,
            repeatOrderText: 'Heads once, sides once',
            singing: true,
          ),
          fieldDefs: const [],
        );
        expect(controller.showsSquareFieldsUpFront, isTrue);
        expect(controller.squareKind, SquareKind.patter);
        expect(controller.repeatOrder, SquareRepeatOrder.other);
        expect(
          controller.repeatOrderTextController.text,
          'Heads once, sides once',
        );
        expect(controller.singing, isTrue);

        controller.setNewPartner(SquareNewPartner.other);
        controller.newPartnerTextController.text = '  The original corner ';
        controller.setRepeatOrder(SquareRepeatOrder.headsSidesHeadsSides);
        controller.setSquareKind(SquareKind.main);
        controller.setSinging(false);
        var built = controller.buildDance();
        expect(built.squareKind, SquareKind.main);
        expect(built.repeatOrder, SquareRepeatOrder.headsSidesHeadsSides);
        // Off `other`, the text is not saved, but the field still holds it.
        expect(built.repeatOrderText, '');
        expect(
          controller.repeatOrderTextController.text,
          'Heads once, sides once',
        );
        expect(built.newPartner, SquareNewPartner.other);
        expect(built.newPartnerText, 'The original corner');
        expect(built.singing, isFalse);

        // Back on `other`, the text is saved again.
        controller.setRepeatOrder(SquareRepeatOrder.other);
        expect(
          controller.buildDance().repeatOrderText,
          'Heads once, sides once',
        );

        controller.undo();
        expect(controller.repeatOrder, SquareRepeatOrder.headsSidesHeadsSides);

        // Kept for another form, so a form changed and back loses nothing.
        controller.setForm(DanceForm.contra);
        expect(controller.showsSquareFieldsUpFront, isFalse);
        built = controller.buildDance();
        expect(built.repeatOrder, SquareRepeatOrder.headsSidesHeadsSides);
        expect(built.newPartnerText, 'The original corner');
      },
    );

    test('a snapshot round-trips them, as undo and drafts need', () async {
      final repos = openTestRepositories();
      final controller = await newDanceController(repos);
      addTearDown(controller.dispose);
      controller
        ..setForm(DanceForm.square)
        ..setSquareKind(SquareKind.breakPart)
        ..setNewPartner(SquareNewPartner.corner)
        ..setSinging(true);
      controller.repeatOrderTextController.text = 'typed';
      final snapshot = controller.captureSnapshot();

      final other = await newDanceController(repos);
      addTearDown(other.dispose);
      other.applySnapshot(snapshot);
      expect(other.squareKind, SquareKind.breakPart);
      expect(other.newPartner, SquareNewPartner.corner);
      expect(other.singing, isTrue);
      expect(other.repeatOrderTextController.text, 'typed');
    });
  });

  // Pre-release audit finding A2-01: a Meter typed on an English dance with
  // unnamed phrases changed the beats in a bar (ADR-006 §5.5: with no stated
  // beats per bar, the Meter counts the bars) but left each phrase 16 beats
  // long.
  group('the Meter sets the beats to the bar of unnamed English phrases', () {
    Future<DanceEditorController> openEnglish(
      CompendiumRepositories repos, {
      DanceForm form = DanceForm.ecd,
      String meter = '',
      String phraseStructure = '',
      int beats = 12,
    }) async {
      await repos.dances.create(
        Dance(
          id: 'd1',
          title: 'Triple Time',
          form: form,
          formation: Formation(
            form == DanceForm.ecd
                ? FormationShape.dupleMinor
                : FormationShape.dupleImproper,
          ),
          meter: meter,
          phraseStructure: phraseStructure,
          // Eight figures of 4 bars of 3/2: the ordinary 32-bar tune.
          figures: [
            for (var i = 0; i < 8; i++)
              testFigure(move: 'ecd_set', params: {'beats': beats}),
          ],
          createdAt: now,
          updatedAt: now,
        ),
      );
      final controller = DanceEditorController(
        repositories: repos,
        danceId: 'd1',
        dialects: DialectsByForm.all(Dialect.larksRobins),
        debounce: testDebounce,
      );
      await controller.load(
        dance: await repos.dances.getById('d1'),
        fieldDefs: const [],
      );
      return controller;
    }

    List<String> labels(DanceEditorController controller) => [
      for (final f in controller.buildDance().sectionedFigures) f.label,
    ];

    Iterable<String> codes(DanceEditorController controller) =>
        controller.warnings.map((w) => w.code);

    test('typing 3/2 writes the structure an import writes, so a 32-bar dance '
        'fits its phrases; one Undo takes back both', () async {
      final repos = openTestRepositories();
      // Eight figures of 4 bars, entered before the Meter: 8 beats each in
      // two beats a bar, and 12 in 3/2 once the Meter is typed (A2-02).
      final controller = await openEnglish(repos, beats: 8);
      addTearDown(controller.dispose);
      expect(codes(controller), isEmpty);

      controller.meterController.text = '3/2';
      controller.onMeterChanged();
      expect(controller.phraseController.text, '4*8*3');
      expect(codes(controller), isNot(contains('phrase_overflow')));
      expect(labels(controller), [
        'A1',
        'A1',
        'A2',
        'A2',
        'B1',
        'B1',
        'B2',
        'B2',
      ]);

      controller.undo();
      expect(controller.meterController.text, '');
      expect(controller.phraseController.text, '');
      controller.redo();
      expect(controller.meterController.text, '3/2');
      expect(controller.phraseController.text, '4*8*3');
    });

    test('a Meter typed again after an Undo sets the phrases again', () async {
      final repos = openTestRepositories();
      final controller = await openEnglish(repos);
      addTearDown(controller.dispose);
      controller.meterController.text = '3/2';
      controller.onMeterChanged();
      expect(controller.phraseController.text, '4*8*3');
      controller.undo();
      expect(controller.phraseController.text, '');
      controller.meterController.text = '3/2';
      controller.onMeterChanged();
      expect(controller.phraseController.text, '4*8*3');
    });

    test('a Meter back in two beats to the bar gives the standard structure '
        'again', () async {
      final repos = openTestRepositories();
      final controller = await openEnglish(
        repos,
        meter: '3/2',
        phraseStructure: '4*8*3',
      );
      addTearDown(controller.dispose);
      controller.meterController.text = '2/2';
      controller.onMeterChanged();
      expect(controller.phraseController.text, '');
    });

    test('every part of a uniform unnamed structure keeps its phrases and '
        'bars', () async {
      final repos = openTestRepositories();
      final controller = await openEnglish(
        repos,
        meter: '2/2',
        phraseStructure: '3*8*2 + 1*4*2',
      );
      addTearDown(controller.dispose);
      controller.meterController.text = '4/4';
      controller.onMeterChanged();
      expect(controller.phraseController.text, '3*8*4 + 1*4*4');
    });

    test('an unnamed structure whose parts differ in beats to the bar is '
        'kept', () async {
      final repos = openTestRepositories();
      final controller = await openEnglish(
        repos,
        meter: '3/4',
        phraseStructure: '2*8*3 + 1*8*2',
      );
      addTearDown(controller.dispose);
      controller.meterController.text = '2/4';
      controller.onMeterChanged();
      expect(controller.phraseController.text, '2*8*3 + 1*8*2');
    });

    test('a Meter that states the same beats to the bar as before keeps the '
        'structure a caller set', () async {
      final repos = openTestRepositories();
      // Set to 2 beats a bar by hand under a Meter of 3/4.
      final controller = await openEnglish(
        repos,
        meter: '3/4',
        phraseStructure: '6*8*2',
      );
      addTearDown(controller.dispose);
      controller.meterController.text = '3/4 waltz';
      controller.onMeterChanged();
      expect(controller.phraseController.text, '6*8*2');
      // Nor does choosing English again for a dance that already is.
      controller.setForm(DanceForm.ecd);
      expect(controller.phraseController.text, '6*8*2');
    });

    test('a Meter typed before the dance is made English sets the phrases '
        'when it becomes English, in the same undo step', () async {
      final repos = openTestRepositories();
      final controller = await openEnglish(repos);
      addTearDown(controller.dispose);
      controller.setForm(DanceForm.contra);
      controller.meterController.text = '3/2';
      controller.onMeterChanged();
      expect(controller.phraseController.text, '');
      controller.setForm(DanceForm.ecd);
      expect(controller.phraseController.text, '4*8*3');
      controller.undo();
      expect(controller.form, DanceForm.contra);
      expect(controller.phraseController.text, '');
    });

    test('changing the type away from English and back leaves phrases the '
        'Meter left alone (ADR-006 §9.2 point 8)', () async {
      final repos = openTestRepositories();
      // Set to 2 beats a bar by hand under a Meter of 3/4.
      final controller = await openEnglish(
        repos,
        meter: '3/4',
        phraseStructure: '6*8*2',
      );
      addTearDown(controller.dispose);
      controller.setForm(DanceForm.contra);
      controller.setForm(DanceForm.ecd);
      expect(controller.phraseController.text, '6*8*2');
      // A Meter edited while it was contra that ends where it started is no
      // change either.
      controller.setForm(DanceForm.contra);
      controller.meterController.text = '2/2';
      controller.onMeterChanged();
      controller.meterController.text = '3/4';
      controller.onMeterChanged();
      controller.setForm(DanceForm.ecd);
      expect(controller.phraseController.text, '6*8*2');
    });

    // An undo step taken while the dance was
    // contra forgot the beats the Meter had last given the phrases, so
    // choosing English again applied the unchanged Meter to phrases set by
    // hand.
    test('an undo while the dance is another form keeps phrases the Meter '
        'left alone', () async {
      final repos = openTestRepositories();
      // Set to 2 beats a bar by hand under a Meter of 3/4.
      final controller = await openEnglish(
        repos,
        meter: '3/4',
        phraseStructure: '6*8*2',
      );
      addTearDown(controller.dispose);
      controller.setForm(DanceForm.contra);
      controller.titleController.text = 'Triple Time, reworked';
      controller.onTextEdited();
      controller.pushUndoNow();
      controller.undo();
      expect(controller.form, DanceForm.contra);
      controller.setForm(DanceForm.ecd);
      expect(controller.phraseController.text, '6*8*2');
      // Redo, back to the contra step, forgets it no more than undo does.
      controller.undo(); // contra
      controller.undo(); // English, as loaded
      controller.redo(); // contra
      expect(controller.form, DanceForm.contra);
      controller.setForm(DanceForm.ecd);
      expect(controller.phraseController.text, '6*8*2');
    });

    testOnFakeClock(
      'a draft restored while the dance is another form keeps phrases the '
      'Meter left alone',
      () async {
        final repos = openTestRepositories();
        final first = await openEnglish(
          repos,
          meter: '3/4',
          phraseStructure: '6*8*2',
        );
        first.setForm(DanceForm.contra);
        expect(await draftPersisted(repos, first.draftKey), isTrue);
        await settleDebounce();
        first.dispose();

        final second = DanceEditorController(
          repositories: repos,
          danceId: 'd1',
          dialects: DialectsByForm.all(Dialect.larksRobins),
          debounce: testDebounce,
        );
        addTearDown(second.dispose);
        await second.load(
          dance: await repos.dances.getById('d1'),
          fieldDefs: const [],
        );
        second.applyRestoredDraft(second.pendingDraft!);
        expect(second.form, DanceForm.contra);
        second.setForm(DanceForm.ecd);
        expect(second.phraseController.text, '6*8*2');
      },
    );

    testOnFakeClock(
      'a draft written before it recorded the Meter\'s beats still '
      'restores, and the Meter applies as for a dance just opened',
      () async {
        final repos = openTestRepositories();
        final first = await openEnglish(
          repos,
          meter: '3/4',
          phraseStructure: '6*8*2',
        );
        first.setForm(DanceForm.contra);
        expect(await draftPersisted(repos, first.draftKey), isTrue);
        await settleDebounce();
        first.dispose();
        // The draft as a build before the key wrote it.
        final json =
            jsonDecode(await repos.settings.get('editor_draft:d1') as String)
                as Map<String, Object?>;
        json.remove('meterBeatsApplied');
        await repos.settings.set('editor_draft:d1', jsonEncode(json));

        final second = DanceEditorController(
          repositories: repos,
          danceId: 'd1',
          dialects: DialectsByForm.all(Dialect.larksRobins),
          debounce: testDebounce,
        );
        addTearDown(second.dispose);
        await second.load(
          dance: await repos.dances.getById('d1'),
          fieldDefs: const [],
        );
        second.applyRestoredDraft(second.pendingDraft!);
        expect(second.form, DanceForm.contra);
        expect(second.phraseController.text, '6*8*2');
        expect(second.meterController.text, '3/4');
        second.setForm(DanceForm.ecd);
        expect(second.phraseController.text, '6*8*3');
      },
    );

    testOnFakeClock(
      'an English draft written before it recorded the Meter\'s beats '
      'takes them from its Meter',
      () async {
        final repos = openTestRepositories();
        final first = await openEnglish(
          repos,
          meter: '3/4',
          phraseStructure: '6*8*2',
        );
        first.titleController.text = 'Triple Time, reworked';
        first.onTextEdited();
        expect(await draftPersisted(repos, first.draftKey), isTrue);
        await settleDebounce();
        first.dispose();
        final json =
            jsonDecode(await repos.settings.get('editor_draft:d1') as String)
                as Map<String, Object?>;
        expect(json.remove('meterBeatsApplied'), 3);
        await repos.settings.set('editor_draft:d1', jsonEncode(json));

        final second = DanceEditorController(
          repositories: repos,
          danceId: 'd1',
          dialects: DialectsByForm.all(Dialect.larksRobins),
          debounce: testDebounce,
        );
        addTearDown(second.dispose);
        await second.load(
          dance: await repos.dances.getById('d1'),
          fieldDefs: const [],
        );
        second.applyRestoredDraft(second.pendingDraft!);
        expect(second.titleController.text, 'Triple Time, reworked');
        // The Meter's 3/4 counted these phrases, so a word added to it is no
        // change to them.
        second.meterController.text = '3/4 waltz';
        second.onMeterChanged();
        expect(second.phraseController.text, '6*8*2');
      },
    );

    test('a contra dance saved with a Meter takes its beats when it is made '
        'English', () async {
      final repos = openTestRepositories();
      final controller = await openEnglish(
        repos,
        form: DanceForm.contra,
        meter: '3/2',
      );
      addTearDown(controller.dispose);
      controller.setForm(DanceForm.ecd);
      expect(controller.phraseController.text, '4*8*3');
    });

    test('a contra dance\'s structure is not the Meter\'s to set', () async {
      final repos = openTestRepositories();
      final controller = await openEnglish(repos);
      addTearDown(controller.dispose);
      controller.setForm(DanceForm.contra);
      controller.meterController.text = '3/2';
      controller.onMeterChanged();
      expect(controller.phraseController.text, '');
    });
  });

  // Pre-release audit finding A2-02: a Meter typed or corrected after the
  // figures re-read every figure's stored beats in the new bar length, so the
  // 4 bars a caller typed read "8 beats" in 3/2 and 2 bars in 4/4. The
  // maintainer chose to keep each figure's length in bars instead.
  group('a Meter edit keeps each figure\'s length in bars (A2-02)', () {
    Future<DanceEditorController> openDance(
      CompendiumRepositories repos, {
      DanceForm form = DanceForm.ecd,
      String meter = '',
      String phraseStructure = '',
      List<Figure>? figures,
    }) async {
      await repos.dances.create(
        Dance(
          id: 'd1',
          title: 'Figures First',
          form: form,
          formation: Formation(switch (form) {
            DanceForm.ecd => FormationShape.dupleMinor,
            DanceForm.square => FormationShape.square,
            _ => FormationShape.dupleImproper,
          }),
          meter: meter,
          phraseStructure: phraseStructure,
          // Eight figures of 4 bars of two beats: a 32-bar dance with no
          // Meter yet.
          figures:
              figures ??
              [
                for (var i = 0; i < 8; i++)
                  testFigure(move: 'ecd_set', params: {'beats': 8}),
              ],
          createdAt: now,
          updatedAt: now,
        ),
      );
      final controller = DanceEditorController(
        repositories: repos,
        danceId: 'd1',
        dialects: DialectsByForm.all(Dialect.larksRobins),
        debounce: testDebounce,
      );
      await controller.load(
        dance: await repos.dances.getById('d1'),
        fieldDefs: const [],
      );
      return controller;
    }

    List<int> counts(DanceEditorController controller) => [
      for (final d in controller.figureDrafts) d.beats,
    ];

    void typeMeter(DanceEditorController controller, String meter) {
      controller.meterController.text = meter;
      controller.onMeterChanged();
    }

    /// How many bars [beats] are in the dance as the editor now times it.
    String? bars(DanceEditorController controller, int beats) => barTimingFor(
      controller.form,
      controller.phraseStructure,
      meter: controller.meterController.text,
    )?.barsTextAt(0, beats)?.text;

    test('the 4 bars typed before the Meter stay 4 bars in 3/2 and in 4/4, '
        'and the dance still fills its phrases', () async {
      final repos = openTestRepositories();
      final controller = await openDance(
        repos,
        phraseStructure: 'A:2*8*2 + B:2*8*2',
      );
      addTearDown(controller.dispose);
      expect(bars(controller, counts(controller).first), '4');
      expect(controller.warnings, isEmpty);

      typeMeter(controller, '3/2');
      expect(controller.phraseController.text, 'A:2*8*3 + B:2*8*3');
      expect(counts(controller), List.filled(8, 12));
      expect(bars(controller, 12), '4');
      expect(controller.warnings, isEmpty);

      typeMeter(controller, '4/4');
      expect(controller.phraseController.text, 'A:2*8*4 + B:2*8*4');
      expect(counts(controller), List.filled(8, 16));
      expect(bars(controller, 16), '4');
      expect(controller.warnings, isEmpty);
      // What Save writes.
      expect(
        controller.buildDance().figuresSource,
        isA<DecodedFigures>().having(
          (s) => [for (final f in s.figures) f.beats],
          'beats',
          List.filled(8, 16),
        ),
      );
    });

    testOnFakeClock(
      'one Undo takes back the Meter, the phrases and the counts, and '
      'Redo puts them all back',
      () async {
        for (final settle in [false, true]) {
          final repos = openTestRepositories();
          final controller = await openDance(repos);
          addTearDown(controller.dispose);

          typeMeter(controller, '3/2');
          if (settle) await settleDebounce();
          expect(counts(controller), List.filled(8, 12), reason: '$settle');

          controller.undo();
          expect(controller.meterController.text, '', reason: '$settle');
          expect(controller.phraseController.text, '', reason: '$settle');
          expect(counts(controller), List.filled(8, 8), reason: '$settle');
          expect(controller.canUndo, isFalse, reason: '$settle');

          controller.redo();
          expect(controller.meterController.text, '3/2', reason: '$settle');
          expect(controller.phraseController.text, '4*8*3', reason: '$settle');
          expect(counts(controller), List.filled(8, 12), reason: '$settle');
        }
      },
    );

    test('the autosave draft holds the counts in the new bars', () async {
      final repos = openTestRepositories();
      final controller = await openDance(repos);
      addTearDown(controller.dispose);

      typeMeter(controller, '3/2');
      expect(await draftPersisted(repos, controller.draftKey), isTrue);
      final draft = decodeDraft(await repos.settings.get(controller.draftKey));
      expect(draft.meter, '3/2');
      expect(draft.phrase, '4*8*3');
      expect(
        [for (final d in draft.figureDrafts) d.params['beats']],
        [for (var i = 0; i < 8; i++) 12],
      );
    });

    test('typing the Meter a character at a time converts the counts '
        'once', () async {
      final repos = openTestRepositories();
      final controller = await openDance(repos);
      addTearDown(controller.dispose);
      for (final text in ['3', '3/', '3/2', '3/2 ', '3/2 slow']) {
        typeMeter(controller, text);
      }
      expect(counts(controller), List.filled(8, 12));
      // And back, through the texts that state no meter on the way.
      for (final text in ['3/', '', '6', '6/', '6/8']) {
        typeMeter(controller, text);
      }
      expect(controller.phraseController.text, '');
      expect(counts(controller), List.filled(8, 8));
    });

    test('a dance in 3/2 keeps its bars in 6/8, and again in 3/2', () async {
      final repos = openTestRepositories();
      final controller = await openDance(
        repos,
        meter: '3/2',
        phraseStructure: '4*8*3',
        figures: [
          for (var i = 0; i < 8; i++)
            testFigure(move: 'ecd_set', params: {'beats': 12}),
        ],
      );
      addTearDown(controller.dispose);
      typeMeter(controller, '6/8');
      expect(controller.phraseController.text, '');
      expect(counts(controller), List.filled(8, 8));
      typeMeter(controller, '3/2');
      expect(controller.phraseController.text, '4*8*3');
      expect(counts(controller), List.filled(8, 12));
    });

    test('a Meter the phrases do not follow still keeps the bars: with no '
        'stated beats per bar, the Meter outranks the phrases', () async {
      final repos = openTestRepositories();
      // Timed in bars of 3 by the Meter, over the standard structure (two
      // beats a bar) a caller left as it was.
      final controller = await openDance(
        repos,
        meter: '3/2',
        figures: [
          for (var i = 0; i < 8; i++)
            testFigure(move: 'ecd_set', params: {'beats': 12}),
        ],
      );
      addTearDown(controller.dispose);
      expect(bars(controller, 12), '4');
      // 2/2 leaves the standard structure as it is, but the bars are now two
      // beats long.
      typeMeter(controller, '2/2');
      expect(controller.phraseController.text, '');
      expect(counts(controller), List.filled(8, 8));
      expect(bars(controller, 8), '4');
    });

    test('a Meter that leaves the bar length as it was changes no '
        'count', () async {
      final repos = openTestRepositories();
      final controller = await openDance(
        repos,
        meter: '3/2',
        phraseStructure: '4*8*3',
        figures: [
          for (var i = 0; i < 8; i++)
            testFigure(move: 'ecd_set', params: {'beats': 12}),
        ],
      );
      addTearDown(controller.dispose);
      // The same beats in a bar, more words.
      typeMeter(controller, '3/4 slow');
      expect(counts(controller), List.filled(8, 12));
      // No Meter at all: the phrases, still three beats a bar, time it.
      typeMeter(controller, '');
      expect(controller.phraseController.text, '4*8*3');
      expect(counts(controller), List.filled(8, 12));
      // Two meters of different bars state none either.
      typeMeter(controller, '3/4 and 6/8');
      expect(counts(controller), List.filled(8, 12));
    });

    test('a tune whose phrases differ in beats to the bar keeps every '
        'count', () async {
      final repos = openTestRepositories();
      final controller = await openDance(
        repos,
        meter: '3/4',
        phraseStructure: 'A:2*4*3 + B:1*8*2',
        figures: [
          for (var i = 0; i < 4; i++)
            testFigure(move: 'ecd_set', params: {'beats': 12}),
        ],
      );
      addTearDown(controller.dispose);
      typeMeter(controller, '2/4');
      expect(controller.phraseController.text, 'A:2*4*3 + B:1*8*2');
      expect(counts(controller), List.filled(4, 12));
    });

    for (final (why, figures, meter) in [
      (
        'one count is a bar and a half of two beats, which is no whole '
            'number of beats in 3/2',
        [8, 3],
        '3/2',
      ),
      (
        'one count is a quarter of a bar of 4/4, no whole or half bar',
        [16, 1],
        '8/4',
      ),
      ('one count would pass the 64 beats a figure can hold', [64, 8], '3/2'),
    ]) {
      test('no count changes when $why', () async {
        final repos = openTestRepositories();
        final controller = await openDance(
          repos,
          meter: meter == '8/4' ? '4/4' : '',
          phraseStructure: meter == '8/4' ? '4*8*4' : '',
          figures: [
            for (final beats in figures)
              testFigure(move: 'ecd_set', params: {'beats': beats}),
          ],
        );
        addTearDown(controller.dispose);
        typeMeter(controller, meter);
        // The phrases still follow the Meter.
        expect(controller.phraseController.text, isNot(''));
        expect(counts(controller), figures);
      });
    }

    test('a meanwhile, a modifier and a sequence keep their bars, steps and '
        'span alike', () async {
      final repos = openTestRepositories();
      final controller = await openDance(
        repos,
        figures: [
          Figure.meanwhile(
            figures: [
              testFigure(move: 'ecd_set', params: {'beats': 8}),
              testFigure(move: 'ecd_circle', params: {'beats': 8}),
            ],
            beats: 8,
          ),
          Figure.modifier(
            figures: [
              testFigure(move: 'ecd_circle', params: {'beats': 8}),
              testFigure(move: 'ecd_set', params: {'beats': 4}),
            ],
            beats: 8,
          ),
          // Counts its steps: 2 bars and 2 bars.
          Figure.sequence(
            figures: [
              testFigure(move: 'ecd_set', params: {'beats': 4}),
              testFigure(move: 'ecd_circle', params: {'beats': 4}),
            ],
            beats: 8,
          ),
          // States a span of 4 bars over steps with no timing of their own.
          Figure.sequence(
            figures: [
              testFigure(move: 'ecd_set'),
              testFigure(move: 'ecd_circle'),
            ],
            beats: 8,
          ),
        ],
      );
      addTearDown(controller.dispose);
      final spanned = controller.figureDrafts[3];
      expect(spanned.sequenceSpanStated, isTrue);

      typeMeter(controller, '3/2');
      List<int?> stepCounts(int row) => [
        for (final child in controller.figureDrafts[row].containerChildren!)
          child.params['beats'] as int?,
      ];
      expect(counts(controller), [12, 12, 12, 12]);
      expect(stepCounts(0), [12, 12]);
      expect(stepCounts(1), [12, 6]);
      expect(stepCounts(2), [6, 6]);
      // The span's steps stay untimed.
      expect(stepCounts(3), [null, null]);
      expect(controller.figureDrafts[3].sequenceSpanStated, isTrue);
    });

    test('a dance with no figures takes the Meter as before', () async {
      final repos = openTestRepositories();
      final controller = await openDance(
        repos,
        phraseStructure: 'A:2*8*2 + B:2*8*2',
        figures: const [],
      );
      addTearDown(controller.dispose);
      typeMeter(controller, '3/2');
      expect(controller.phraseController.text, 'A:2*8*3 + B:2*8*3');
      expect(controller.figureDrafts, isEmpty);
    });

    test('says what it did to the counts, and only when it changed or kept '
        'them', () async {
      final repos = openTestRepositories();
      final controller = await openDance(repos);
      addTearDown(controller.dispose);
      // No stated meter yet: nothing to say.
      controller.meterController.text = '3';
      expect(controller.onMeterChanged(), isNull);
      controller.meterController.text = '3/2';
      final kept = controller.onMeterChanged()!;
      expect(kept.outcome, FigureBarsRescale.rescaled);
      expect(kept.beatsPerBar, 3);
      expect(controller.figureBarsChange, same(kept));
      // More words, the same bars.
      controller.meterController.text = '3/2 slow';
      expect(controller.onMeterChanged(), isNull);
      expect(controller.figureBarsChange, same(kept));
      // On the way to another meter, a text that states none leaves the
      // phrases' three beats a bar: the notice still holds.
      controller.meterController.text = '3/';
      expect(controller.onMeterChanged(), isNull);
      expect(controller.canUndoFigureBarsChange(kept), isTrue);

      // One count of a bar and a half of 4/4 cannot be whole beats in 3/2.
      final repos2 = openTestRepositories();
      final uneven = await openDance(
        repos2,
        meter: '4/4',
        phraseStructure: '4*8*4',
        figures: [
          testFigure(move: 'ecd_set', params: {'beats': 16}),
          testFigure(move: 'ecd_set', params: {'beats': 6}),
        ],
      );
      addTearDown(uneven.dispose);
      uneven.meterController.text = '3/2';
      final left = uneven.onMeterChanged()!;
      expect(left.outcome, FigureBarsRescale.notExact);
      expect(left.beatsPerBar, 3);
    });

    test('says nothing for a dance with no counts to change', () async {
      final repos = openTestRepositories();
      final controller = await openDance(repos, figures: const []);
      addTearDown(controller.dispose);
      controller.meterController.text = '3/2';
      expect(controller.onMeterChanged(), isNull);
      expect(controller.figureBarsChange, isNull);
    });

    testOnFakeClock(
      "the notice's Undo takes back the Meter change while it is the "
      'latest step, and nothing after',
      () async {
        final repos = openTestRepositories();
        final controller = await openDance(repos);
        addTearDown(controller.dispose);
        controller.titleController.text = 'Renamed';
        controller.onTextEdited();
        await settleDebounce();

        controller.meterController.text = '3/2';
        final change = controller.onMeterChanged()!;
        // While its step waits out the debounce.
        expect(controller.canUndoFigureBarsChange(change), isTrue);
        await settleDebounce();
        expect(controller.canUndoFigureBarsChange(change), isTrue);
        expect(controller.undoFigureBarsChange(change), isTrue);
        expect(controller.meterController.text, '');
        expect(counts(controller), List.filled(8, 8));
        expect(controller.titleController.text, 'Renamed');
        // Undone already: a second tap does not undo the title too.
        expect(controller.canUndoFigureBarsChange(change), isFalse);
        expect(controller.undoFigureBarsChange(change), isFalse);
        expect(controller.titleController.text, 'Renamed');
        // Redone, it is the latest step again.
        controller.redo();
        expect(controller.canUndoFigureBarsChange(change), isTrue);

        // A later edit, pending or pushed, is not the Meter's to take back.
        controller.notesController.text = 'Later';
        controller.onTextEdited();
        expect(controller.canUndoFigureBarsChange(change), isFalse);
        await settleDebounce();
        expect(controller.canUndoFigureBarsChange(change), isFalse);
        expect(controller.undoFigureBarsChange(change), isFalse);
        expect(controller.notesController.text, 'Later');
        expect(counts(controller), List.filled(8, 12));
      },
    );

    test('a Meter corrected back after counts that could not follow it '
        'leaves them as they were', () async {
      final repos = openTestRepositories();
      // 3 bars and a bar and a half of 2/2.
      final controller = await openDance(
        repos,
        meter: '2/2',
        figures: [
          testFigure(move: 'ecd_set', params: {'beats': 6}),
          testFigure(move: 'ecd_set', params: {'beats': 3}),
        ],
      );
      addTearDown(controller.dispose);
      controller.meterController.text = '3/2';
      final left = controller.onMeterChanged()!;
      expect(left.outcome, FigureBarsRescale.notExact);
      expect(counts(controller), [6, 3]);
      // Typed back: the counts mean what they meant, and nothing changes.
      controller.meterController.text = '2/2';
      expect(controller.onMeterChanged(), isNull);
      expect(counts(controller), [6, 3]);
      // The figures read in their bars again: the notice that said they
      // read in bars of 3 goes, though its step is still waiting.
      expect(controller.canUndoFigureBarsChange(left), isFalse);
    });

    test('a Meter edited in place through meters the counts cannot follow '
        'ends with them in the bars they had', () async {
      final repos = openTestRepositories();
      final controller = await openDance(
        repos,
        meter: '2/2',
        figures: [
          testFigure(move: 'ecd_set', params: {'beats': 8}),
          testFigure(move: 'ecd_set', params: {'beats': 32}),
        ],
      );
      addTearDown(controller.dispose);
      // 2/2 to 12/8 by typing a 1 before the 2, then fixing the 2 below.
      for (final text in ['12/2', '12/', '12/8']) {
        typeMeter(controller, text);
      }
      // 4 bars and 16 bars of four beats.
      expect(counts(controller), [16, 64]);
    });

    test('once a count is edited in the bars a Meter left them in, the next '
        'Meter counts from those bars', () async {
      final repos = openTestRepositories();
      final controller = await openDance(
        repos,
        meter: '2/2',
        figures: [
          testFigure(move: 'ecd_set', params: {'beats': 6}),
          testFigure(move: 'ecd_set', params: {'beats': 3}),
        ],
      );
      addTearDown(controller.dispose);
      typeMeter(controller, '3/2');
      // Set to 1 bar of 3/2.
      controller.figureDrafts[1].params['beats'] = 3;
      controller.figureDrafts[0].params['beats'] = 9;
      controller.onFiguresChanged();
      typeMeter(controller, '2/2');
      expect(counts(controller), [6, 2]);
    });

    test('an edit that makes its own undo step while the Meter step waits '
        'takes the Meter change with it, so the notice cannot undo it '
        'alone', () async {
      final repos = openTestRepositories();
      final controller = await openDance(repos);
      addTearDown(controller.dispose);
      controller.meterController.text = '3/2';
      final change = controller.onMeterChanged()!;
      controller.setWalkthroughText('Walk it.');
      expect(controller.canUndoFigureBarsChange(change), isFalse);
      expect(controller.undoFigureBarsChange(change), isFalse);
      expect(controller.walkthroughController.text, 'Walk it.');
    });

    testOnFakeClock(
      'typing after the Meter step tells the editor at once that the '
      "notice's Undo no longer applies",
      () async {
        final repos = openTestRepositories();
        final controller = await openDance(repos);
        addTearDown(controller.dispose);
        controller.meterController.text = '3/2';
        final change = controller.onMeterChanged()!;
        await settleDebounce();
        var notified = 0;
        controller.addListener(() => notified++);
        controller.titleController.text = 'Renamed';
        controller.onTextEdited();
        expect(controller.canUndoFigureBarsChange(change), isFalse);
        expect(notified, greaterThan(0));
      },
    );

    // Decision sheet question 48 (the maintainer, building on question 14):
    // the same rule for a named phrase's Beats per bar and for a structure
    // typed with no Meter.
    void typePhrases(DanceEditorController controller, String raw) {
      controller.phraseController.text = raw;
      controller.onPhraseChanged();
    }

    testOnFakeClock(
      'a structure typed with no Meter keeps each figure\'s bars, in one '
      'undo step with the typing',
      () async {
        final repos = openTestRepositories();
        final controller = await openDance(repos);
        addTearDown(controller.dispose);
        for (final text in ['4', '4*', '4*8', '4*8*', '4*8*3']) {
          typePhrases(controller, text);
        }
        expect(counts(controller), List.filled(8, 12));
        expect(bars(controller, 12), '4');
        expect(controller.warnings, isEmpty);
        await settleDebounce();
        controller.undo();
        expect(controller.phraseController.text, '');
        expect(counts(controller), List.filled(8, 8));
        controller.redo();
        expect(counts(controller), List.filled(8, 12));
      },
    );

    test("a named phrase's Beats per bar keeps the bars of the figures in "
        'it, and the next keeps them all', () async {
      final repos = openTestRepositories();
      // No Meter: the phrases set the bars.
      final controller = await openDance(
        repos,
        phraseStructure: 'A:2*8*2 + B:2*8*2',
      );
      addTearDown(controller.dispose);
      // A in 3/2 and B still in 2/2: the four figures in A are 4 bars of 3.
      controller.setPhraseStructureText('A:2*8*3 + B:2*8*2');
      expect(counts(controller), [12, 12, 12, 12, 8, 8, 8, 8]);
      expect(controller.warnings, isEmpty);
      controller.setPhraseStructureText('A:2*8*3 + B:2*8*3');
      expect(counts(controller), List.filled(8, 12));
      expect(controller.warnings, isEmpty);
    });

    // The maintainer's ruling, 2026-11-28: any edit that changes bar timing
    // keeps the figures' bars, as the beats to the bar does.
    test(
      "a named phrase's Bars, where the phrases differ in beats to the "
      'bar, keeps the bars of the figures it moves into another phrase',
      () async {
        final repos = openTestRepositories();
        final controller = await openDance(
          repos,
          phraseStructure: 'A:2*4*3 + B:1*8*2',
          figures: [
            for (var i = 0; i < 2; i++)
              testFigure(move: 'ecd_set', params: {'beats': 12}),
            for (var i = 0; i < 2; i++)
              testFigure(move: 'ecd_set', params: {'beats': 8}),
          ],
        );
        addTearDown(controller.dispose);
        // A grows to 8 bars of 3: the two figures of 4 bars of 2 now fall in
        // A, and stay 4 bars there.
        controller.setPhraseStructureText('A:2*8*3 + B:1*8*2');
        expect(counts(controller), [12, 12, 12, 12]);
        expect(
          controller.figureBarsChange?.outcome,
          FigureBarsRescale.rescaled,
        );
      },
    );

    test("a named phrase's Bars, where every phrase has the same beats to "
        'the bar, changes no count', () async {
      final repos = openTestRepositories();
      final controller = await openDance(
        repos,
        phraseStructure: 'A:2*4*3 + B:1*8*3',
        figures: [
          for (var i = 0; i < 4; i++)
            testFigure(move: 'ecd_set', params: {'beats': 12}),
        ],
      );
      addTearDown(controller.dispose);
      controller.setPhraseStructureText('A:2*8*3 + B:1*8*3');
      expect(counts(controller), List.filled(4, 12));
      expect(controller.figureBarsChange, isNull);
    });

    test('Once or Twice, where the phrases differ in beats to the bar, keeps '
        'the bars, and the notice\'s Undo takes back the edit and the counts '
        'in one step', () async {
      final repos = openTestRepositories();
      final controller = await openDance(
        repos,
        phraseStructure: 'A:1*4*3 + B:1*8*2',
        figures: [
          testFigure(move: 'ecd_set', params: {'beats': 12}),
          for (var i = 0; i < 2; i++)
            testFigure(move: 'ecd_set', params: {'beats': 8}),
        ],
      );
      addTearDown(controller.dispose);
      // A played twice: the next figure, 4 bars of 2 in B, falls in A.
      controller.setPhraseStructureText('A:2*4*3 + B:1*8*2', typed: false);
      expect(counts(controller), [12, 12, 8]);
      final change = controller.figureBarsChange!;
      expect(change.outcome, FigureBarsRescale.rescaled);
      expect(controller.canUndoFigureBarsChange(change), isTrue);
      expect(controller.undoFigureBarsChange(change), isTrue);
      expect(controller.phraseController.text, 'A:1*4*3 + B:1*8*2');
      expect(counts(controller), [12, 8, 8]);
    });

    test('a label and a step left out of the count are read where the editor '
        'shows them', () async {
      final repos = openTestRepositories();
      Figure figure(int beats, {bool uncounted = false, String? label}) =>
          testFigure(
            move: 'ecd_set',
            params: {'beats': beats},
          ).withStepMarks(uncounted: uncounted, phraseLabel: label);
      final controller = await openDance(
        repos,
        phraseStructure: 'A:1*4*3 + B:1*4*2',
        figures: [
          figure(6),
          figure(4, label: 'B'),
          figure(4),
          figure(8, uncounted: true),
        ],
      );
      addTearDown(controller.dispose);
      controller.setPhraseStructureText('A:1*4*3 + B:1*4*4');
      expect(counts(controller), [6, 8, 8, 16]);
      // Typed on within the same undo step: from the bars it started with.
      controller.setPhraseStructureText('A:1*4*3 + B:1*4*6');
      expect(counts(controller), [6, 12, 12, 24]);
      // A new name: the label moves nothing, so its figure is in A.
      controller.setPhraseStructureText('A:1*4*3 + C:1*4*4');
      expect(counts(controller), [6, 6, 8, 16]);
    });

    test('renaming a phrase is not a change of timing: the notice a phrase '
        'edit left stays the same one', () async {
      final repos = openTestRepositories();
      final controller = await openDance(
        repos,
        phraseStructure: 'A:1*4*2 + B:1*4*2',
        figures: [
          testFigure(move: 'ecd_set', params: {'beats': 3}),
          testFigure(move: 'ecd_set', params: {'beats': 8}),
        ],
      );
      addTearDown(controller.dispose);
      controller.setPhraseStructureText('A:1*4*3 + B:1*4*2');
      final left = controller.figureBarsChange!;
      expect(left.outcome, FigureBarsRescale.notExact);
      controller.setPhraseStructureText('A:1*4*3 + C:1*4*2', typed: false);
      expect(controller.figureBarsChange, same(left));
      expect(counts(controller), [3, 8]);
    });

    testOnFakeClock(
      'a phrase\'s Bars after counts were left in their bars counts from '
      'the bars they were entered in',
      () async {
        final repos = openTestRepositories();
        final controller = await openDance(
          repos,
          phraseStructure: 'A:1*4*2 + B:1*4*2',
          figures: [
            testFigure(move: 'ecd_set', params: {'beats': 3}),
            testFigure(move: 'ecd_set', params: {'beats': 8}),
          ],
        );
        addTearDown(controller.dispose);
        // A bar and a half of 2/2 cannot follow A into 3/4: left as it was.
        controller.setPhraseStructureText('A:1*4*3 + B:1*4*2');
        expect(
          controller.figureBarsChange!.outcome,
          FigureBarsRescale.notExact,
        );
        // In an undo step of its own, so the counts are read in the bars they
        // were left in.
        await settleDebounce();
        // A down to one bar of 3: the figure's bar and a half (entered in 2/2)
        // is that bar, then half a bar of 2 in B.
        controller.setPhraseStructureText('A:1*1*3 + B:1*4*2');
        expect(counts(controller), [4, 8]);
        expect(
          controller.figureBarsChange!.outcome,
          FigureBarsRescale.rescaled,
        );
      },
    );

    test('removing the last named phrase of a dance with no Meter keeps the '
        'bars in the two beats it falls back to', () async {
      final repos = openTestRepositories();
      final controller = await openDance(
        repos,
        phraseStructure: 'A:1*8*3',
        figures: [
          for (var i = 0; i < 2; i++)
            testFigure(move: 'ecd_set', params: {'beats': 12}),
        ],
      );
      addTearDown(controller.dispose);
      controller.setPhraseStructureText('', typed: false);
      expect(counts(controller), [8, 8]);
      expect(controller.figureBarsChange?.beatsPerBar, 2);
    });

    test('naming phrases that flatten to the first part\'s beats keeps the '
        'bars, or says it could not', () async {
      final repos = openTestRepositories();
      final controller = await openDance(
        repos,
        phraseStructure: '1*8*3 + 1*8*2',
        figures: [
          for (var i = 0; i < 2; i++)
            testFigure(move: 'ecd_set', params: {'beats': 12}),
          testFigure(move: 'ecd_set', params: {'beats': 8}),
          // At beat 32, in the second part: half a bar of 2/2.
          testFigure(move: 'ecd_set', params: {'beats': 1}),
        ],
      );
      addTearDown(controller.dispose);
      // Half a bar of 2/2 cannot be whole beats in 3/2: nothing moves, and
      // the notice says so.
      controller.setPhraseStructureText('A:1*8*3 + B:1*8*3', typed: false);
      expect(counts(controller), [12, 12, 8, 1]);
      expect(controller.figureBarsChange?.outcome, FigureBarsRescale.notExact);
    });

    test('a structure typed under a stated Meter, which keeps the bar '
        'length, changes no count', () async {
      final repos = openTestRepositories();
      final controller = await openDance(
        repos,
        meter: '3/2',
        phraseStructure: '4*8*3',
        figures: [
          for (var i = 0; i < 8; i++)
            testFigure(move: 'ecd_set', params: {'beats': 12}),
        ],
      );
      addTearDown(controller.dispose);
      typePhrases(controller, '4*8*4');
      expect(counts(controller), List.filled(8, 12));
    });

    test('a phrase edit no count can follow exactly changes none', () async {
      final repos = openTestRepositories();
      // A bar and a half of 2/2 in phrase A: 4½ beats in 3/2.
      final controller = await openDance(
        repos,
        phraseStructure: 'A:2*8*2 + B:2*8*2',
        figures: [
          testFigure(move: 'ecd_set', params: {'beats': 8}),
          testFigure(move: 'ecd_set', params: {'beats': 3}),
        ],
      );
      addTearDown(controller.dispose);
      controller.setPhraseStructureText('A:2*8*3 + B:2*8*2');
      expect(counts(controller), [8, 3]);
    });

    testOnFakeClock(
      'a phrase edit says what it did, with the beats to the bar only '
      'where the phrases agree, and its Undo takes it back',
      () async {
        final repos = openTestRepositories();
        final controller = await openDance(
          repos,
          phraseStructure: 'A:2*8*2 + B:2*8*2',
        );
        addTearDown(controller.dispose);
        controller.setPhraseStructureText('A:2*8*3 + B:2*8*2');
        final mixed = controller.figureBarsChange!;
        expect(mixed.outcome, FigureBarsRescale.rescaled);
        expect(mixed.beatsPerBar, isNull);
        await settleDebounce();
        controller.setPhraseStructureText('A:2*8*3 + B:2*8*3');
        final uniform = controller.figureBarsChange!;
        expect(uniform, isNot(same(mixed)));
        expect(uniform.beatsPerBar, 3);
        expect(controller.canUndoFigureBarsChange(mixed), isFalse);
        expect(controller.undoFigureBarsChange(uniform), isTrue);
        expect(controller.phraseController.text, 'A:2*8*3 + B:2*8*2');
        expect(counts(controller), [12, 12, 12, 12, 8, 8, 8, 8]);
      },
    );

    test('counts a Meter edit could not move keep their bars through a '
        'phrase edit', () async {
      final repos = openTestRepositories();
      // A bar and a half of two beats cannot be whole beats in 3/2.
      final controller = await openDance(
        repos,
        figures: [
          testFigure(move: 'ecd_set', params: {'beats': 8}),
          testFigure(move: 'ecd_set', params: {'beats': 3}),
        ],
      );
      addTearDown(controller.dispose);
      typeMeter(controller, '3/2');
      expect(controller.figureBarsChange?.outcome, FigureBarsRescale.notExact);
      expect(counts(controller), [8, 3]);
      // The Meter goes, and the phrases are typed in four beats to the bar:
      // the counts were entered in bars of two, and keep those bars.
      typeMeter(controller, '');
      typePhrases(controller, '4*8*4');
      expect(counts(controller), [16, 6]);
    });

    test('a Meter edit over phrases that differ in beats to the bar changes '
        'no count and says nothing', () async {
      final repos = openTestRepositories();
      final controller = await openDance(
        repos,
        phraseStructure: 'A:1*4*2 + B:1*4*2',
        figures: [
          testFigure(move: 'ecd_set', params: {'beats': 3}),
          testFigure(move: 'ecd_set', params: {'beats': 8}),
        ],
      );
      addTearDown(controller.dispose);
      // A in three beats to the bar: a bar and a half cannot follow it.
      controller.setPhraseStructureText('A:1*4*3 + B:1*4*2');
      final left = controller.figureBarsChange!;
      expect(left.outcome, FigureBarsRescale.notExact);
      // A Meter the phrases do not follow. (A phrase's Bars here once
      // changed no count either; since the maintainer's ruling, 2026-11-28,
      // it keeps the bars like any edit that changes bar timing: see the
      // Bars tests above.)
      typeMeter(controller, '3/4');
      typeMeter(controller, '2/4');
      expect(counts(controller), [3, 8]);
      expect(controller.figureBarsChange, same(left));
    });

    test('typing a phrase\'s beats to the bar a digit at a time counts from '
        'where the edit started', () async {
      final repos = openTestRepositories();
      // 8 bars of two beats.
      final controller = await openDance(
        repos,
        figures: [
          testFigure(move: 'ecd_set', params: {'beats': 16}),
        ],
      );
      addTearDown(controller.dispose);
      // "12" passes through 1 beat to the bar, which 8 bars would fit.
      typePhrases(controller, '4*8*1');
      typePhrases(controller, '4*8*12');
      // 8 bars of twelve would pass 64 beats: no count changes.
      expect(counts(controller), [16]);
      expect(controller.figureBarsChange?.outcome, FigureBarsRescale.notExact);
      // Typed back within the same step: as the step started, and nothing
      // to say.
      typePhrases(controller, '4*8*1');
      typePhrases(controller, '4*8*2');
      expect(counts(controller), [16]);
    });

    for (final form in [DanceForm.contra, DanceForm.square]) {
      test('a ${form.name} dance, timed in beats, keeps its counts', () async {
        final repos = openTestRepositories();
        final controller = await openDance(
          repos,
          form: form,
          figures: [
            for (var i = 0; i < 4; i++)
              testFigure(
                move: form == DanceForm.square
                    ? 'sq_forward_and_back'
                    : 'circle',
                params: {'beats': 8},
              ),
          ],
        );
        addTearDown(controller.dispose);
        typeMeter(controller, '3/2');
        expect(counts(controller), List.filled(4, 8));
      });
    }
  });

  group(
    'a stated beats per bar (#2970) counts the bars and sets the phrases',
    () {
      Future<DanceEditorController> openDance(
        CompendiumRepositories repos, {
        String meter = '4/4',
        String phraseStructure = '4*8*4',
        int? beatsPerBar,
        int beats = 16,
      }) async {
        await repos.dances.create(
          Dance(
            id: 'd1',
            title: 'Counted in Two',
            form: DanceForm.ecd,
            formation: const Formation(FormationShape.dupleMinor),
            meter: meter,
            phraseStructure: phraseStructure,
            beatsPerBar: beatsPerBar,
            // Eight figures of 4 bars of the dance as stored.
            figures: [
              for (var i = 0; i < 8; i++)
                testFigure(move: 'ecd_set', params: {'beats': beats}),
            ],
            createdAt: now,
            updatedAt: now,
          ),
        );
        final controller = DanceEditorController(
          repositories: repos,
          danceId: 'd1',
          dialects: DialectsByForm.all(Dialect.larksRobins),
          debounce: testDebounce,
        );
        await controller.load(
          dance: await repos.dances.getById('d1'),
          fieldDefs: const [],
        );
        return controller;
      }

      List<int> counts(DanceEditorController controller) => [
        for (final d in controller.figureDrafts) d.beats,
      ];

      void typeCount(DanceEditorController controller, String count) {
        controller.beatsPerBarController.text = count;
        controller.onBeatsPerBarChanged();
      }

      String? bars(DanceEditorController controller, int beats) => barTimingFor(
        controller.form,
        controller.phraseStructure,
        meter: controller.meterController.text,
        beatsPerBar: controller.beatsPerBar,
      )?.barsTextAt(0, beats)?.text;

      test(
        'counting a 4/4 dance in 2 sets the phrases to 2 beats a bar and '
        'keeps each figure 4 bars, in one undo step with the notice',
        () async {
          final repos = openTestRepositories();
          final controller = await openDance(repos);
          addTearDown(controller.dispose);
          expect(bars(controller, 16), '4');

          typeCount(controller, '2');
          expect(controller.statedBeatsPerBar, 2);
          expect(controller.phraseController.text, '');
          expect(counts(controller), List.filled(8, 8));
          expect(bars(controller, 8), '4');
          expect(controller.warnings, isEmpty);
          final change = controller.figureBarsChange!;
          expect(change.outcome, FigureBarsRescale.rescaled);
          expect(change.beatsPerBar, 2);

          final dance = controller.buildDance();
          expect(dance.beatsPerBar, 2);
          expect(dance.meter, '4/4');
          expect(barTimingForDance(dance), const BarTiming.fixed(2));

          expect(controller.undoFigureBarsChange(change), isTrue);
          expect(controller.beatsPerBarController.text, '');
          expect(controller.phraseController.text, '4*8*4');
          expect(counts(controller), List.filled(8, 16));
        },
      );

      test('clearing the count gives the Meter back the bars', () async {
        final repos = openTestRepositories();
        final controller = await openDance(
          repos,
          phraseStructure: '',
          beatsPerBar: 2,
          beats: 8,
        );
        addTearDown(controller.dispose);
        expect(controller.beatsPerBarController.text, '2');
        expect(bars(controller, 8), '4');

        typeCount(controller, '');
        expect(controller.statedBeatsPerBar, 4);
        expect(controller.phraseController.text, '4*8*4');
        expect(counts(controller), List.filled(8, 16));
        expect(controller.buildDance().beatsPerBar, isNull);
      });

      test(
        'a Meter edit while a count is stated leaves the bars to the count',
        () async {
          final repos = openTestRepositories();
          final controller = await openDance(
            repos,
            phraseStructure: '',
            beatsPerBar: 2,
            beats: 8,
          );
          addTearDown(controller.dispose);
          controller.meterController.text = '3/2';
          expect(controller.onMeterChanged(), isNull);
          expect(controller.phraseController.text, '');
          expect(counts(controller), List.filled(8, 8));
        },
      );

      test(
        'a count out of range counts nothing: the Meter counts the bars, and '
        'the built dance states no count (the field refuses it on save)',
        () async {
          final repos = openTestRepositories();
          final controller = await openDance(repos);
          addTearDown(controller.dispose);
          typeCount(controller, '13');
          expect(controller.statedBeatsPerBar, 4);
          expect(controller.phraseController.text, '4*8*4');
          expect(counts(controller), List.filled(8, 16));
          expect(controller.buildDance().beatsPerBar, isNull);
        },
      );

      test(
        'a dance with no count reads its bars by its Meter, as before',
        () async {
          final repos = openTestRepositories();
          final controller = await openDance(repos);
          addTearDown(controller.dispose);
          expect(controller.beatsPerBar, isNull);
          expect(controller.statedBeatsPerBar, 4);
          expect(controller.buildDance().beatsPerBar, isNull);
        },
      );

      test('the count survives a snapshot and a draft', () async {
        final repos = openTestRepositories();
        final controller = await openDance(repos);
        addTearDown(controller.dispose);
        typeCount(controller, '2');
        final snapshot = controller.captureSnapshot();
        expect(snapshot.beatsPerBar, '2');
        final restored = decodeDraft(jsonDecode(encodeDraft(snapshot)));
        expect(restored.beatsPerBar, '2');
        final other = await openDance(openTestRepositories());
        addTearDown(other.dispose);
        other.applySnapshot(restored);
        expect(other.beatsPerBar, 2);
        expect(other.buildDance().beatsPerBar, 2);
      });
    },
  );

  group('an undecodable transcription survives editing (#1347)', () {
    /// Loads a dance whose [column] holds text the decoder cannot read.
    /// Parameterised because the figures and tunes preservation rules are two
    /// separate pieces of code (`_preserveStoredFigures`, `_preserveStoredTunes`)
    /// with the same hazard: corrupting only `figures_json` leaves the tune
    /// half of the contract untested.
    Future<DanceEditorController> loadUnreadable(
      CompendiumRepositories repos, {
      String column = 'figures_json',
      String raw = '[{"kind":',
    }) async {
      await repos.dances.create(
        sampleDance(id: 'd1', title: 'Corrupt', tunes: const ['Placeholder']),
      );
      await repos.ensureMigrated();
      await repos.db.customStatement(
        'UPDATE dances SET $column = ? WHERE id = ?',
        [raw, 'd1'],
      );
      final loaded = await repos.dances.getById('d1');
      final controller = DanceEditorController(
        repositories: repos,
        danceId: 'd1',
        dialects: DialectsByForm.all(Dialect.larksRobins),
      );
      await controller.load(dance: loaded, fieldDefs: const []);
      return controller;
    }

    test('a title edit does not replace the stored transcription', () async {
      final repos = openTestRepositories();
      final controller = await loadUnreadable(repos);
      addTearDown(controller.dispose);

      controller.titleController.text = 'Renamed';
      final built = controller.buildDance();

      expect(built.figuresSource, isA<UnreadableFigures>());
    });

    test('undo after adding a figure restores the preservation', () async {
      // `EditorSnapshot` captures `figureDrafts` and `tunes` as plain lists and
      // restores them with `..addAll(...)` — the exact shape that would have
      // destroyed the stored text on the Collection Undo path. It is safe here
      // only because `_preserveStoredFigures` is computed from LIVE content
      // rather than from a captured flag, so restoring an empty list turns
      // preservation back on. This pins that property rather than the current
      // implementation of it: a refactor to a snapshot-captured flag would fail
      // here.
      final repos = openTestRepositories();
      final controller = await loadUnreadable(repos);
      addTearDown(controller.dispose);

      controller.typeNewFigure([
        Figure(move: 'swing', params: const {'who': 'partners', 'beats': 8}),
      ]);
      // The figure read from the line, then the row it was typed into.
      controller
        ..undo()
        ..undo();
      controller.titleController.text = 'Renamed';

      expect(controller.buildDance().figuresSource, isA<UnreadableFigures>());
    });

    test('a row with no move does not replace it either', () async {
      // The placeholder trap: a blank row makes `figureDrafts` non-empty
      // while the draft still yields no figure, so a guard keyed on the draft
      // list stops protecting the bytes the moment there is such a row.
      final repos = openTestRepositories();
      final controller = await loadUnreadable(repos);
      addTearDown(controller.dispose);

      addBlankRow(controller);
      controller.titleController.text = 'Renamed';
      final built = controller.buildDance();

      expect(
        built.figuresSource,
        isA<UnreadableFigures>(),
        reason: 'an empty placeholder is not an authored transcription',
      );
    });

    test('undo after adding a tune restores the preservation', () async {
      // The tune half of the undo hazard above, and a separate piece of code:
      // `_preserveStoredTunes` reads `tunes.isEmpty`, and `EditorSnapshot`
      // restores `tunes` with `..addAll(...)` from a plain `List<String>` that
      // never held the stored bytes. Preservation therefore has to come back on
      // by itself when the list empties again. A refactor that captured the
      // unreadable state into the snapshot instead would pass the figures tests
      // and silently overwrite the stored tune text here.
      final repos = openTestRepositories();
      final controller = await loadUnreadable(
        repos,
        column: 'tunes_json',
        raw: '[1,2,3]',
      );
      addTearDown(controller.dispose);

      expect(
        controller.buildDance().tunesSource,
        isA<UnreadableTunes>(),
        reason: 'precondition: the editor opened on an unreadable tune list',
      );

      controller.tuneController.text = 'Whiskey Before Breakfast';
      controller.addTune();
      controller.undo();
      controller.titleController.text = 'Renamed';

      expect(controller.buildDance().tunesSource, isA<UnreadableTunes>());
    });
  });

  test('load seeds a new dance with a single initial undo entry', () async {
    final repos = openTestRepositories();
    final controller = await newDanceController(repos);
    addTearDown(controller.dispose);

    expect(controller.loaded, isTrue);
    expect(controller.isExistingDance, isFalse);
    // Only the initial snapshot is on the stack: nothing to undo or redo.
    expect(controller.canUndo, isFalse);
    expect(controller.canRedo, isFalse);
    expect(controller.dirty, isFalse);
  });

  test(
    'an enum mutation pushes undo immediately and can be undone/redone',
    () async {
      final repos = openTestRepositories();
      final controller = await newDanceController(repos);
      addTearDown(controller.dispose);

      expect(controller.status, DanceStatus.active);

      controller.setStatus(DanceStatus.deprecated);
      expect(controller.status, DanceStatus.deprecated);
      expect(controller.canUndo, isTrue);
      expect(controller.canRedo, isFalse);
      expect(controller.dirty, isTrue);

      controller.undo();
      expect(controller.status, DanceStatus.active);
      expect(controller.canUndo, isFalse);
      expect(controller.canRedo, isTrue);

      controller.redo();
      expect(controller.status, DanceStatus.deprecated);
      expect(controller.canRedo, isFalse);
    },
  );

  testOnFakeClock(
    'a text edit is debounced into a single undo entry',
    () async {
      final repos = openTestRepositories();
      final controller = await newDanceController(repos);
      addTearDown(controller.dispose);

      // Simulate rapid typing: several edits within one debounce window.
      controller.titleController.text = 'A';
      controller.onTextEdited();
      controller.titleController.text = 'Ab';
      controller.onTextEdited();
      controller.titleController.text = 'Abc';
      controller.onTextEdited();

      // Not yet flushed to the undo stack.
      expect(controller.canUndo, isFalse);

      await settleDebounce();

      // Exactly one undo entry captured for the whole burst.
      expect(controller.canUndo, isTrue);
      controller.undo();
      expect(controller.titleController.text, isEmpty);
    },
  );

  test('undo during the typing debounce undoes the typing, not the step '
      'before it (AUTH-6)', () async {
    final repos = openTestRepositories();
    final controller = await newDanceController(repos);
    addTearDown(controller.dispose);

    controller.setStatus(DanceStatus.deprecated);
    controller.titleController.text = 'Petronella Mixer';
    controller.onTextEdited();

    // Before the debounce has pushed the typing.
    controller.undo();
    expect(controller.titleController.text, isEmpty);
    expect(controller.status, DanceStatus.deprecated);

    controller.redo();
    expect(controller.titleController.text, 'Petronella Mixer');
  });

  test('redo during the typing debounce keeps the typing (AUTH-6)', () async {
    final repos = openTestRepositories();
    final controller = await newDanceController(repos);
    addTearDown(controller.dispose);

    controller.setStatus(DanceStatus.deprecated);
    controller.undo();
    expect(controller.canRedo, isTrue);
    controller.titleController.text = 'Typed after undo';
    controller.onTextEdited();

    var notified = 0;
    controller.addListener(() => notified++);

    // The typing is newer than the redo entry, so redo has nothing to do.
    controller.redo();
    expect(controller.titleController.text, 'Typed after undo');
    expect(controller.status, DanceStatus.active);
    // The Undo and Redo buttons hear that the typing is now undoable and
    // there is nothing left to redo.
    expect(controller.canUndo, isTrue);
    expect(controller.canRedo, isFalse);
    expect(notified, greaterThan(0));
  });

  testOnFakeClock('the injected debounce governs the autosave timer', () async {
    final repos = openTestRepositories();
    final controller = DanceEditorController(
      repositories: repos,
      danceId: null,
      dialects: DialectsByForm.all(Dialect.larksRobins),
      debounce: const Duration(milliseconds: 10),
    );
    await controller.load(dance: null, fieldDefs: const []);
    addTearDown(controller.dispose);

    controller.titleController.text = 'Quick';
    controller.onTextEdited();
    expect(await hasNewDanceDraft(repos), isFalse);

    // Well inside the 500 ms default, so only the injected value can have
    // fired the timer.
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(await hasNewDanceDraft(repos), isTrue);
  });

  group('initialTitle seed (issue #881 program-slot "create a dance")', () {
    test('seeds a new dance\'s title field', () async {
      final repos = openTestRepositories();
      final controller = DanceEditorController(
        repositories: repos,
        danceId: null,
        dialects: DialectsByForm.all(Dialect.larksRobins),
        initialTitle: 'Petronella',
      );
      addTearDown(controller.dispose);
      await controller.load(dance: null, fieldDefs: const []);

      expect(controller.titleController.text, 'Petronella');
    });

    test('an empty seed leaves the title field empty', () async {
      final repos = openTestRepositories();
      final controller = DanceEditorController(
        repositories: repos,
        danceId: null,
        dialects: DialectsByForm.all(Dialect.larksRobins),
        initialTitle: '',
      );
      addTearDown(controller.dispose);
      await controller.load(dance: null, fieldDefs: const []);

      expect(controller.titleController.text, isEmpty);
    });

    test('is ignored when editing an EXISTING dance', () async {
      final repos = openTestRepositories();
      // ignore: unused_result
      await repos.dances.create(sampleDance(id: 'd1', title: 'Real Title'));
      final controller = DanceEditorController(
        repositories: repos,
        danceId: 'd1',
        dialects: DialectsByForm.all(Dialect.larksRobins),
        initialTitle: 'Should Not Apply',
      );
      addTearDown(controller.dispose);
      await controller.load(
        dance: await repos.dances.getById('d1'),
        fieldDefs: const [],
      );

      expect(controller.titleController.text, 'Real Title');
    });

    test(
      'a seeded new dance is not offered another new dance\'s draft (AUTH-10)',
      () async {
        final repos = openTestRepositories();

        // An abandoned new dance leaves its draft behind.
        final abandoned = DanceEditorController(
          repositories: repos,
          danceId: null,
          dialects: DialectsByForm.all(Dialect.larksRobins),
        );
        await abandoned.load(dance: null, fieldDefs: const []);
        abandoned.titleController.text = 'Old Draft Title';
        abandoned.onTextEdited();
        expect(await draftPersisted(repos, abandoned.draftKey), isTrue);
        abandoned.dispose();

        // A dance started from a program slot is that dance, not the
        // abandoned one: it offers no draft, and leaves the old one stored
        // for the next plain new dance.
        final controller = DanceEditorController(
          repositories: repos,
          danceId: null,
          dialects: DialectsByForm.all(Dialect.larksRobins),
          initialTitle: 'New Seed Title',
        );
        addTearDown(controller.dispose);
        await controller.load(dance: null, fieldDefs: const []);

        expect(controller.titleController.text, 'New Seed Title');
        expect(controller.pendingDraft, isNull);
        expect(controller.draftKey, isNot(abandoned.draftKey));
        expect(await repos.settings.contains(abandoned.draftKey), isTrue);
      },
    );
  });

  test(
    'editing schedules a debounced autosave draft that clearDraft removes',
    () async {
      final repos = openTestRepositories();
      final controller = await newDanceController(repos);
      addTearDown(controller.dispose);

      expect(await hasNewDanceDraft(repos), isFalse);

      controller.titleController.text = 'Autosaved Title';
      controller.onTextEdited();

      expect(
        await draftPersisted(repos, controller.draftKey),
        isTrue,
        reason: 'the debounced autosave should persist a draft',
      );

      final raw = await newDanceDraft(repos);
      final decoded = decodeDraft(raw);
      expect(decoded.title, 'Autosaved Title');

      await controller.clearDraft();
      expect(await hasNewDanceDraft(repos), isFalse);
    },
  );

  testOnFakeClock(
    'shutdown flush writes the newest edit before the debounce fires',
    () async {
      final delayed = openTestRepositoriesWithDelayedSettings();
      final controller = await newDanceController(delayed.repos);

      controller.titleController.text = 'Final title';
      controller.onTextEdited();
      delayed.settings.holdNextWrite();

      final flush = controller.prepareShutdownFlush()();
      var completed = false;
      final observed = flush.whenComplete(() => completed = true);

      // Half the debounce: on the fake clock the autosave timer cannot have
      // fired yet, so only the flush can have started this write.
      await Future<void>.delayed(testDebounce ~/ 2);
      expect(
        delayed.settings.writesStarted,
        1,
        reason:
            'shutdown must enqueue the pending snapshot immediately instead '
            'of waiting for the autosave timer',
      );
      expect(completed, isFalse);

      controller.dispose();
      delayed.settings.releaseWrite();
      await observed;

      final draft = decodeDraft(await newDanceDraft(delayed.repos));
      expect(draft.title, 'Final title');
    },
  );

  testOnFakeClock(
    'a pending-autosave flush writes the edit now and leaves autosave '
    'running (PLAT-19)',
    () async {
      final repos = openTestRepositories();
      final controller = await newDanceController(repos);
      addTearDown(controller.dispose);

      await controller.flushPendingAutosave();
      expect(
        await repos.settings.contains(controller.draftKey),
        isFalse,
        reason: 'nothing was waiting on the debounce, so nothing is written',
      );

      controller.titleController.text = 'Backgrounded title';
      controller.onTextEdited();
      // Awaited directly, with no time for the debounce to fire.
      await controller.flushPendingAutosave();
      expect(
        decodeDraft(await repos.settings.get(controller.draftKey)).title,
        'Backgrounded title',
      );

      // Not a final flush: an edit after resuming still autosaves.
      controller.titleController.text = 'Resumed title';
      controller.onTextEdited();
      await settleDebounce();
      expect(
        decodeDraft(await repos.settings.get(controller.draftKey)).title,
        'Resumed title',
      );
    },
  );

  testOnFakeClock(
    'clearDraft awaits an in-flight autosave so it cannot resurrect the '
    'draft afterwards (issue #616)',
    () async {
      final delayed = openTestRepositoriesWithDelayedSettings();
      final controller = await newDanceController(delayed.repos);
      addTearDown(controller.dispose);

      controller.titleController.text = 'Racing Title';
      controller.onTextEdited();

      // Arm the gate so the debounced autosave's settings.set() suspends
      // right after starting, simulating a write already "in flight" when
      // cleanup runs.
      delayed.settings.holdNextWrite();
      await settleDebounce();
      await delayed.settings.writeStarted;

      // Fire the cleanup while the autosave write is still suspended. If
      // clearDraft() didn't wait for it, the held write would complete after
      // the remove() below and resurrect the draft.
      final clearFuture = controller.clearDraft();
      delayed.settings.releaseWrite();
      await clearFuture;

      expect(
        await hasNewDanceDraft(delayed.repos),
        isFalse,
        reason:
            'the draft must stay removed even though an autosave write was '
            'in flight when clearDraft ran',
      );
    },
  );

  testOnFakeClock(
    'a late autosave scheduled before clearDraft cannot resurrect the draft '
    'once cleanup has started (issue #616)',
    () async {
      final repos = openTestRepositories();
      final controller = await newDanceController(repos);
      addTearDown(controller.dispose);

      controller.titleController.text = 'Discarded Title';
      controller.onTextEdited();
      await controller.clearDraft();

      // Autosave was scheduled before the discard; clearDraft cancels the
      // timer, so waiting past the debounce window must not resurrect it.
      await settleDebounce();
      expect(await hasNewDanceDraft(repos), isFalse);
    },
  );

  test('autosave preserves staged tags for restored drafts', () async {
    final repos = openTestRepositories();
    final controller = await newDanceController(repos);

    controller.stageTag(
      Tag(id: 'provisional', name: 'New tag', color: 0xFFFF0000),
    );
    controller.addTag('provisional');

    expect(
      await draftPersisted(repos, controller.draftKey),
      isTrue,
      reason: 'the staged tag draft should be persisted',
    );
    // An editor still open keeps its draft to itself.
    controller.dispose();

    final restored = DanceEditorController(
      repositories: repos,
      danceId: null,
      dialects: DialectsByForm.all(Dialect.larksRobins),
    );
    addTearDown(restored.dispose);
    await restored.load(dance: null, fieldDefs: const []);

    final draft = restored.pendingDraft;
    expect(draft, isNotNull);
    restored.clearPendingDraft();
    restored.applyRestoredDraft(draft!);

    expect(restored.tagIds, ['provisional']);
    expect(restored.stagedTags, {
      'provisional': Tag(id: 'provisional', name: 'New tag', color: 0xFFFF0000),
    });
  });

  testOnFakeClock(
    'clearDraft awaits every queued autosave, not just the most recently '
    'scheduled one, when writes overlap (issue #616)',
    () async {
      final delayed = openTestRepositoriesWithDelayedSettings();
      final controller = await newDanceController(delayed.repos);
      addTearDown(controller.dispose);

      // First autosave: fire the debounce and hold its write open.
      controller.titleController.text = 'First Edit';
      controller.onTextEdited();
      delayed.settings.holdNextWrite();
      await settleDebounce();
      await delayed.settings.writeStarted;

      // While the first write is still suspended, make a second edit. Its
      // debounced autosave is scheduled (and later fires) while the first
      // write is still in flight — an overlapping-writes scenario. Tracking
      // only "the most recent" in-flight future would let clearDraft miss
      // this still-earlier write.
      controller.titleController.text = 'Second Edit';
      controller.onTextEdited();
      delayed.settings.holdNextWrite();
      await settleDebounce();

      // The second write is queued behind the still-suspended first write,
      // so it hasn't started yet.
      expect(delayed.settings.secondWriteStarted, isFalse);

      // Fire cleanup while both writes are outstanding (one in flight, one
      // queued behind it), then release the first write so the queue can
      // drain.
      final clearFuture = controller.clearDraft();
      delayed.settings.releaseWrite();
      await clearFuture;

      expect(
        await hasNewDanceDraft(delayed.repos),
        isFalse,
        reason:
            'the draft must stay removed even though an earlier autosave '
            'was still queued behind an in-flight write when clearDraft ran',
      );
    },
  );

  test('buildDance assembles a new Dance from the trimmed draft', () async {
    final repos = openTestRepositories();
    final controller = await newDanceController(repos);
    addTearDown(controller.dispose);

    controller.titleController.text = '  Petronella  ';
    controller.onTextEdited();
    controller.setProgression(Progression.single);

    final dance = controller.buildDance();
    expect(dance.title, 'Petronella');
    expect(dance.id, isNotEmpty);
    // A brand-new dance gets fresh timestamps rather than reusing an original.
    expect(dance.createdAt, isNotNull);
  });

  test('buildDance for an existing dance preserves id via copyWith', () async {
    final repos = openTestRepositories();
    final controller = DanceEditorController(
      repositories: repos,
      danceId: 'd1',
      dialects: DialectsByForm.all(Dialect.larksRobins),
    );
    addTearDown(controller.dispose);

    await controller.load(
      dance: sampleDance(id: 'd1'),
      fieldDefs: const [],
    );
    expect(controller.isExistingDance, isTrue);

    controller.titleController.text = 'Renamed Dance';
    controller.onTextEdited();

    final dance = controller.buildDance();
    expect(dance.id, 'd1');
    expect(dance.title, 'Renamed Dance');
    expect(dance.createdAt, now);
  });

  test('a stored whole number opens in its box as "3", not "3.0"', () async {
    final repos = openTestRepositories();
    final def = CustomFieldDef(
      id: 'f-num',
      key: 'number',
      label: 'Number',
      type: CustomFieldType.number,
    );
    for (final (stored, shown) in [
      (3.0, '3'),
      (2.5, '2.5'),
      (1e20, '100000000000000000000'),
    ]) {
      final controller = DanceEditorController(
        repositories: repos,
        danceId: 'd1',
        dialects: DialectsByForm.all(Dialect.larksRobins),
      );
      addTearDown(controller.dispose);
      await controller.load(
        dance: Dance(
          id: 'd1',
          title: 'Numbered',
          customFields: [CustomFieldValue(fieldId: 'f-num', value: stored)],
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
        ),
        fieldDefs: [def],
      );
      expect(
        controller.customTextControllers['f-num']!.text,
        shown,
        reason: '$stored',
      );
      // Opening it is no edit: the box parses back to the stored value.
      expect(controller.collectCustomFields().single.value, stored);
    }
  });

  test('collectCustomFields ignores non-finite number input', () async {
    final repos = openTestRepositories();
    final def = CustomFieldDef(
      id: 'f-num',
      key: 'number',
      label: 'Number',
      type: CustomFieldType.number,
    );
    final controller = DanceEditorController(
      repositories: repos,
      danceId: null,
      dialects: DialectsByForm.all(Dialect.larksRobins),
    );
    addTearDown(controller.dispose);
    await controller.load(dance: null, fieldDefs: [def]);

    for (final raw in ['1e400', '-1e400', 'Infinity', 'NaN']) {
      controller.customTextControllers['f-num']!.text = raw;
      expect(controller.hasInvalidCustomFieldNumber, isTrue, reason: raw);
      expect(controller.collectCustomFields(), isEmpty, reason: raw);
    }
  });

  test('buildDance stores typed prose VERBATIM, never canonicalized '
      '(issue #613)', () async {
    final repos = openTestRepositories();
    final controller = DanceEditorController(
      repositories: repos,
      danceId: null,
      dialects: DialectsByForm.all(Dialect.larksRobins),
    );
    addTearDown(controller.dispose);
    await controller.load(dance: null, fieldDefs: const []);

    // A caller types their own role terms into the prose fields. Canonicalizing
    // these was reverted: the substitution's always-on synonym set includes
    // ordinary English and proper nouns, so it corrupted dance titles, tune
    // names and people's names in long-form prose.
    controller.titleController.text = 'Larks in the Larch';
    controller.hookController.text = 'Larks and Robins balance the ring.';
    controller.notesController.text = 'Robins chain across to the Larks.';
    controller.walkthroughController.text =
        'A1: Larks allemande left. Balance the ring.';
    controller.onTextEdited();

    final dance = controller.buildDance();
    expect(dance.hook, 'Larks and Robins balance the ring.');
    expect(dance.callingNotes, 'Robins chain across to the Larks.');
    expect(dance.walkthrough, 'A1: Larks allemande left. Balance the ring.');
    expect(dance.title, 'Larks in the Larch');
    // No canonical token was written into anything the caller typed.
    for (final field in [dance.hook, dance.callingNotes, dance.walkthrough]) {
      expect(field, isNot(contains('role1')));
      expect(field, isNot(contains('role2')));
    }
  });

  test('buildDance preserves proper nouns and ordinary English in prose '
      '(issue #613 regression)', () async {
    final repos = openTestRepositories();
    final controller = DanceEditorController(
      repositories: repos,
      danceId: null,
      dialects: DialectsByForm.all(Dialect.larksRobins),
    );
    addTearDown(controller.dispose);
    await controller.load(dance: null, fieldDefs: const []);

    // Every one of these was corrupted while prose canonicalization was active.
    controller.titleController.text = 'Lady of the Lake';
    controller.hookController.text = 'Taught to me by Robin Hayden at NEFFA.';
    controller.notesController.text = 'The ladies room is past the stage.';
    controller.walkthroughController.text =
        'We opened with Larks in the Morning. One man short.';
    controller.onTextEdited();

    final dance = controller.buildDance();
    expect(dance.title, 'Lady of the Lake');
    expect(dance.hook, 'Taught to me by Robin Hayden at NEFFA.');
    expect(dance.callingNotes, 'The ladies room is past the stage.');
    expect(
      dance.walkthrough,
      'We opened with Larks in the Morning. One man short.',
    );
  });

  test(
    'buildDance leaves non-role prose byte-for-byte as typed (#613)',
    () async {
      final repos = openTestRepositories();
      final controller = await newDanceController(repos);
      addTearDown(controller.dispose);

      controller.titleController.text = 'Plain Sailing';
      controller.hookController.text = 'Balance and swing, then promenade.';
      controller.walkthroughController.text =
          'A1: Long lines forward and back. Star right.';
      controller.onTextEdited();

      final dance = controller.buildDance();
      expect(dance.hook, 'Balance and swing, then promenade.');
      expect(dance.walkthrough, 'A1: Long lines forward and back. Star right.');
    },
  );

  test('load shows stored prose exactly as stored, with no dialect rewrite '
      '(#613)', () async {
    final repos = openTestRepositories();
    final controller = DanceEditorController(
      repositories: repos,
      danceId: 'd1',
      dialects: DialectsByForm.all(Dialect.larksRobins),
    );
    addTearDown(controller.dispose);

    final stored = sampleDance(id: 'd1').copyWith(
      hook: 'Larks and Robins balance the ring.',
      callingNotes: 'Robins chain across to the Larks.',
    );
    await controller.load(dance: stored, fieldDefs: const []);

    expect(controller.hookController.text, stored.hook);
    expect(controller.notesController.text, stored.callingNotes);

    // Saving without edits is a true no-op on the prose fields.
    final rebuilt = controller.buildDance();
    expect(rebuilt.hook, stored.hook);
    expect(rebuilt.callingNotes, stored.callingNotes);
  });

  test('markSaved clears the dirty flag', () async {
    final repos = openTestRepositories();
    final controller = await newDanceController(repos);
    addTearDown(controller.dispose);

    controller.setStatus(DanceStatus.deprecated);
    expect(controller.dirty, isTrue);

    controller.markSaved();
    expect(controller.dirty, isFalse);
  });

  test('load renders a canonical figure note into the active dialect, and '
      'buildDance canonicalizes it back (#715)', () async {
    final repos = openTestRepositories();
    final controller = DanceEditorController(
      repositories: repos,
      danceId: 'd1',
      dialects: DialectsByForm.all(Dialect.larksRobins),
    );
    addTearDown(controller.dispose);

    // Storage is canonical (as written by imports / a previous save).
    final stored = sampleDance(id: 'd1').copyWith(
      figures: [
        Figure(
          move: 'allemande',
          params: const {'beats': 8},
          note: 'Open role2s chain to neighbor',
        ),
      ],
    );
    await controller.load(dance: stored, fieldDefs: const []);

    // The editor shows the caller's own dialect terms, not the canonical
    // token — mirroring how hook/callingNotes/walkthrough already render.
    expect(
      controller.figureDrafts.single.note,
      'Open robins chain to neighbor',
    );

    // Saving without edits round-trips back to the same canonical storage.
    final rebuilt = controller.buildDance();
    expect(figuresOf(rebuilt).single.note, 'Open role2s chain to neighbor');
  });

  test('load renders a group title into the active dialect, nested too, and '
      'buildDance canonicalizes it back', () async {
    final repos = openTestRepositories();
    final controller = DanceEditorController(
      repositories: repos,
      danceId: 'd1',
      dialects: DialectsByForm.all(Dialect.larksRobins),
    );
    addTearDown(controller.dispose);

    Figure step(String move) =>
        testFigure(move: move, params: const {'beats': 4});
    final stored = sampleDance(id: 'd1').copyWith(
      figures: [
        Figure.sequence(
          beats: 8,
          figures: [step('balance'), step('swing')],
          title: 'Open role2s chain to neighbor',
        ),
        Figure.meanwhile(
          beats: 8,
          figures: [
            Figure.sequence(
              beats: 8,
              figures: [step('balance'), step('swing')],
              title: 'role1s lead',
            ),
            Figure(move: 'orbit', params: const {'beats': 8}),
          ],
        ),
      ],
    );
    await controller.load(dance: stored, fieldDefs: const []);

    final [sequence, meanwhile] = controller.figureDrafts;
    expect(sequence.containerTitle, 'Open robins chain to neighbor');
    expect(meanwhile.meanwhileSides!.first.containerTitle, 'larks lead');

    final [top, nested] = figuresOf(controller.buildDance());
    expect(top.containerTitle, 'Open role2s chain to neighbor');
    expect(nested.subFigures.first.containerTitle, 'role1s lead');
  });

  test('buildDance canonicalizes a typed figure note before persistence '
      '(#715)', () async {
    final repos = openTestRepositories();
    final controller = await newDanceController(repos);
    addTearDown(controller.dispose);

    addBlankRow(controller);
    final draft = controller.figureDrafts.last;
    draft.move = 'allemande';
    draft.note = 'Open Robins chain to neighbor';
    controller.titleController.text = 'Some Dance';
    controller.onTextEdited();

    final dance = controller.buildDance();
    expect(figuresOf(dance).last.note, 'Open role2s chain to neighbor');
  });

  test('a figure note typed as a legacy synonym canonicalizes to the correct '
      'role regardless of the active dialect (#715)', () async {
    final repos = openTestRepositories();
    // Active dialect is Leads/Follows (NOT Larks/Robins) while the user
    // types the legacy synonym "Robins" — canonicalizeText's built-in
    // legacy synonym map resolves it to role2s independent of which
    // dialect is currently active.
    final controller = DanceEditorController(
      repositories: repos,
      danceId: null,
      dialects: DialectsByForm.all(Dialect.leadsFollows),
    );
    addTearDown(controller.dispose);
    await controller.load(dance: null, fieldDefs: const []);

    addBlankRow(controller);
    final draft = controller.figureDrafts.last;
    draft.move = 'allemande';
    draft.note = 'Robins chain to neighbor';
    controller.titleController.text = 'Some Dance';
    controller.onTextEdited();

    final dance = controller.buildDance();
    expect(figuresOf(dance).last.note, 'role2s chain to neighbor');
  });

  // parser-1 / #715: role words that are also move words are not rewritten
  // in figure notes and custom text — the move name "mad robin" in every
  // dialect, and the verbs "lead"/"follow" under Leads/Follows — while the
  // same words used as roles are still canonicalised.
  group('move words in notes and custom text survive a save (parser-1)', () {
    Future<DanceEditorController> controllerIn(Dialect dialect) async {
      final controller = DanceEditorController(
        repositories: openTestRepositories(),
        danceId: null,
        dialects: DialectsByForm.all(dialect),
        debounce: testDebounce,
      );
      await controller.load(dance: null, fieldDefs: const []);
      return controller;
    }

    for (final (dialect, typed, stored) in [
      (Dialect.larksRobins, 'then mad robin twice', 'then mad robin twice'),
      (Dialect.leadsFollows, 'then mad robin twice', 'then mad robin twice'),
      (
        Dialect.leadsFollows,
        'Ones lead down the hall, leads turn alone',
        'Ones lead down the hall, role1s turn alone',
      ),
      (
        Dialect.leadsFollows,
        'Twos follow the ones down',
        'Twos follow the ones down',
      ),
    ]) {
      test('note "$typed" in ${dialect.name}', () async {
        final controller = await controllerIn(dialect);
        addTearDown(controller.dispose);
        addBlankRow(controller);
        final draft = controller.figureDrafts.last;
        draft.move = 'allemande';
        draft.note = typed;
        controller.titleController.text = 'Some Dance';
        controller.onTextEdited();
        expect(figuresOf(controller.buildDance()).last.note, stored);
      });
    }

    test('custom "Ones lead down the hall" keeps the verb under '
        'Leads/Follows and reads the same under Larks/Robins', () async {
      final controller = await controllerIn(Dialect.leadsFollows);
      addTearDown(controller.dispose);
      addBlankRow(controller);
      final draft = controller.figureDrafts.last;
      draft.move = customMove;
      draft.params['text'] = 'Ones lead down the hall four abreast';
      controller.titleController.text = 'Some Dance';
      controller.onTextEdited();
      final saved = figuresOf(controller.buildDance()).last;
      expect(saved.params['text'], 'Ones lead down the hall four abreast');

      final again = DanceEditorController(
        repositories: openTestRepositories(),
        danceId: 'd1',
        dialects: DialectsByForm.all(Dialect.larksRobins),
      );
      addTearDown(again.dispose);
      await again.load(
        dance: sampleDance(id: 'd1').copyWith(figures: [saved]),
        fieldDefs: const [],
      );
      expect(
        again.figureDrafts.first.params['text'],
        'Ones lead down the hall four abreast',
      );
    });
  });

  // Copilot review of #1699: a custom dialect whose move substitution holds a
  // role word ("robins chain") must not shield that word on a no-edit save,
  // so the text still follows a later dialect switch.
  test('a no-edit save under a custom move substitution keeps custom text '
      'canonical across a dialect switch', () async {
    final custom = Dialect.larksRobins.copyWith(
      name: 'Custom',
      moves: {'chain': 'robins chain'},
    );
    final stored = sampleDance(id: 'd1').copyWith(
      figures: [
        testFigure(move: 'custom', params: {'text': 'role2s chain wide'}),
      ],
    );
    final controller = DanceEditorController(
      repositories: openTestRepositories(),
      danceId: 'd1',
      dialects: DialectsByForm.all(custom),
    );
    addTearDown(controller.dispose);
    await controller.load(dance: stored, fieldDefs: const []);
    expect(controller.figureDrafts.first.params['text'], 'robins chain wide');
    final saved = figuresOf(controller.buildDance()).first;
    expect(saved.params['text'], 'role2s chain wide');

    final again = DanceEditorController(
      repositories: openTestRepositories(),
      danceId: 'd1',
      dialects: DialectsByForm.all(Dialect.leadsFollows),
    );
    addTearDown(again.dispose);
    await again.load(
      dance: sampleDance(id: 'd1').copyWith(figures: [saved]),
      fieldDefs: const [],
    );
    expect(again.figureDrafts.first.params['text'], 'follows chain wide');
  });

  test('a figure note round-trips canonical -> render -> canonicalize '
      'idempotently (#715)', () async {
    final repos = openTestRepositories();
    final controller = DanceEditorController(
      repositories: repos,
      danceId: 'd1',
      dialects: DialectsByForm.all(Dialect.larksRobins),
    );
    addTearDown(controller.dispose);

    const canonicalNote = 'role1s allemande, then role2s orbit';
    final stored = sampleDance(id: 'd1').copyWith(
      figures: [
        Figure(
          move: 'allemande',
          params: const {'beats': 8},
          note: canonicalNote,
        ),
      ],
    );
    await controller.load(dance: stored, fieldDefs: const []);
    final rebuilt = controller.buildDance();
    expect(figuresOf(rebuilt).single.note, canonicalNote);
  });

  test(
    'non-role figure note prose survives load/save byte-identical (#715)',
    () async {
      final repos = openTestRepositories();
      final controller = DanceEditorController(
        repositories: repos,
        danceId: 'd1',
        dialects: DialectsByForm.all(Dialect.larksRobins),
      );
      addTearDown(controller.dispose);

      const plainNote = 'end facing across, smooth swing';
      final stored = sampleDance(id: 'd1').copyWith(
        figures: [
          Figure(move: 'swing', params: const {'beats': 16}, note: plainNote),
        ],
      );
      await controller.load(dance: stored, fieldDefs: const []);
      expect(controller.figureDrafts.single.note, plainNote);

      final rebuilt = controller.buildDance();
      expect(figuresOf(rebuilt).single.note, plainNote);
    },
  );

  test(
    'a meanwhile group side note renders and canonicalizes too (#715)',
    () async {
      final repos = openTestRepositories();
      final controller = DanceEditorController(
        repositories: repos,
        danceId: 'd1',
        dialects: DialectsByForm.all(Dialect.larksRobins),
      );
      addTearDown(controller.dispose);

      final stored = sampleDance(id: 'd1').copyWith(
        figures: [
          Figure.meanwhile(
            beats: 8,
            figures: [
              Figure(
                move: 'allemande',
                params: const {'beats': 8},
                note: 'role2s lead',
              ),
              Figure(move: 'orbit', params: const {'beats': 8}),
            ],
          ),
        ],
      );
      await controller.load(dance: stored, fieldDefs: const []);

      final group = controller.figureDrafts.single;
      expect(group.meanwhileSides!.first.note, 'robins lead');

      final rebuilt = controller.buildDance();
      expect(figuresOf(rebuilt).single.subFigures.first.note, 'role2s lead');
    },
  );

  test(
    'a sequence step note renders and canonicalizes, nested too (#715)',
    () async {
      final repos = openTestRepositories();
      final controller = DanceEditorController(
        repositories: repos,
        danceId: 'd1',
        dialects: DialectsByForm.all(Dialect.larksRobins),
      );
      addTearDown(controller.dispose);

      Figure noted(String move, String note) =>
          testFigure(move: move, params: const {'beats': 8}, note: note);
      final stored = sampleDance(id: 'd1').copyWith(
        figures: [
          Figure.sequence(
            beats: 16,
            figures: [
              noted('balance', 'role2s lead'),
              Figure(move: 'swing', params: const {'beats': 8}),
            ],
          ),
          Figure.meanwhile(
            beats: 16,
            figures: [
              Figure.sequence(
                beats: 16,
                figures: [
                  noted('balance', 'role1s wait'),
                  Figure(move: 'swing', params: const {'beats': 8}),
                ],
              ),
              Figure(move: 'orbit', params: const {'beats': 16}),
            ],
          ),
        ],
      );
      await controller.load(dance: stored, fieldDefs: const []);

      final [sequence, meanwhile] = controller.figureDrafts;
      expect(sequence.sequenceFigures!.first.note, 'robins lead');
      expect(
        meanwhile.meanwhileSides!.first.sequenceFigures!.first.note,
        'larks wait',
      );

      final [top, nested] = figuresOf(controller.buildDance());
      expect(top.subFigures.first.note, 'role2s lead');
      expect(nested.subFigures.first.subFigures.first.note, 'role1s wait');
    },
  );

  test('replaceWithFreeTextFigures renders an imported canonical note into the '
      'active dialect (#715)', () async {
    final repos = openTestRepositories();
    final controller = await newDanceController(repos);
    addTearDown(controller.dispose);

    controller.typeNewFigure([
      Figure(
        move: 'allemande',
        params: const {'beats': 8},
        note: 'role2s allemande right 1/2',
        customOrigin: CustomOrigin.importGap,
      ),
    ]);

    expect(controller.figureDrafts.last.note, 'robins allemande right 1/2');
  });

  group(
    'custom figure text is canonical on save, dialect on read (DIA-02)',
    () {
      Dance customDance() => sampleDance(id: 'd1').copyWith(
        figures: [
          Figure(move: 'custom', params: const {'text': 'role1s chain wide'}),
          Figure.meanwhile(
            figures: [
              Figure(move: 'custom', params: const {'text': 'role2s wait'}),
              Figure(move: 'swing'),
            ],
            beats: 8,
          ),
        ],
      );

      for (final (dialect, first, nested) in [
        (Dialect.larksRobins, 'larks chain wide', 'robins wait'),
        (Dialect.leadsFollows, 'leads chain wide', 'follows wait'),
      ]) {
        test('load renders stored text in ${dialect.name}', () async {
          final controller = DanceEditorController(
            repositories: openTestRepositories(),
            danceId: 'd1',
            dialects: DialectsByForm.all(dialect),
          );
          addTearDown(controller.dispose);
          await controller.load(dance: customDance(), fieldDefs: const []);
          expect(controller.figureDrafts.first.params['text'], first);
          expect(
            controller.figureDrafts.last.meanwhileSides!.first.params['text'],
            nested,
          );
          // Saving round-trips to the canonical form.
          final rebuilt = figuresOf(controller.buildDance());
          expect(rebuilt.first.params['text'], 'role1s chain wide');
          expect(rebuilt.last.subFigures.first.params['text'], 'role2s wait');
        });
      }

      test('typed custom text is saved canonically', () async {
        final controller = await newDanceController(openTestRepositories());
        addTearDown(controller.dispose);
        addBlankRow(controller);
        final draft = controller.figureDrafts.last;
        draft.move = customMove;
        draft.params['text'] = 'Larks chain wide';
        controller.titleController.text = 'Some Dance';
        controller.onTextEdited();
        expect(
          figuresOf(controller.buildDance()).last.params['text'],
          'role1s chain wide',
        );
      });

      // Role words in typed custom text are stored lowercase, whatever case
      // they were typed in. This is the accepted behaviour (parser-2,
      // maintainer decision 2026-10-06): imports already store `role1s`, and
      // preserving the caller's case (`Role1s`, `ROLE2S`) would give the same
      // words different canonical bytes, so `figureCanonicalKey` — the
      // line-level dedupe/diff identity — would split a typed figure from the
      // identical imported one.
      //
      // The import side is the real import scrub (`scrubFigureText`), not the
      // editor's own expected bytes. It agrees for role words and for the
      // move name "mad robin", which both sides store in lowercase
      // (maintainer choice B, 2026-10-06), so an all-caps "MAD ROBIN" line
      // dedupes with its imported twin too.
      for (final (typed, stored, shown, matchesImport) in [
        ('Larks chain wide', 'role1s chain wide', 'larks chain wide', true),
        ('LADIES chain', 'role2s chain', 'robins chain', true),
        (
          'MAD ROBIN, LADIES IN',
          'mad robin, role2s IN',
          'mad robin, robins IN',
          true,
        ),
      ]) {
        test('typed "$typed" stores role words lowercase (parser-2)', () async {
          final controller = await newDanceController(openTestRepositories());
          addTearDown(controller.dispose);
          addBlankRow(controller);
          final draft = controller.figureDrafts.last;
          draft.move = customMove;
          draft.params['text'] = typed;
          controller.titleController.text = 'Some Dance';
          controller.onTextEdited();
          final saved = figuresOf(controller.buildDance()).last;
          expect(saved.params['text'], stored);
          // Dedupe identity against what an import of the same text stores.
          final imported = testFigure(
            move: 'custom',
            params: {'text': scrubFigureText(typed)},
          );
          final sameKey =
              figureCanonicalKey(saved, contraTaxonomy) ==
              figureCanonicalKey(imported, contraTaxonomy);
          expect(sameKey, matchesImport);
          // Read back in the dialect: role words come back lowercase.
          final again = DanceEditorController(
            repositories: openTestRepositories(),
            danceId: 'd1',
            dialects: DialectsByForm.all(Dialect.larksRobins),
          );
          addTearDown(again.dispose);
          await again.load(
            dance: sampleDance(id: 'd1').copyWith(figures: [saved]),
            fieldDefs: const [],
          );
          expect(again.figureDrafts.first.params['text'], shown);
        });
      }

      // "mad robin" is a move name, not the role, so saving custom text must
      // not rewrite it to "mad role2" (which reads "mad follow" under
      // Leads/Follows). It is stored in lowercase, as the import scrub stores
      // it, so typed and imported text deduplicate (maintainer choice B,
      // 2026-10-06; this reverses #1678's "kept as typed").
      for (final dialect in [Dialect.larksRobins, Dialect.leadsFollows]) {
        test(
          'the move name "mad robin" survives a save in ${dialect.name}',
          () async {
            final controller = DanceEditorController(
              repositories: openTestRepositories(),
              danceId: null,
              dialects: DialectsByForm.all(dialect),
              debounce: testDebounce,
            );
            await controller.load(dance: null, fieldDefs: const []);
            addTearDown(controller.dispose);
            addBlankRow(controller);
            final draft = controller.figureDrafts.last;
            draft.move = customMove;
            draft.params['text'] = 'Mad robin twice, then MAD ROBINS';
            controller.titleController.text = 'Some Dance';
            controller.onTextEdited();
            final saved = figuresOf(
              controller.buildDance(),
            ).last.params['text'];
            expect(saved, 'mad robin twice, then mad robins');
            // And it stays put on the next load and save.
            final again = DanceEditorController(
              repositories: openTestRepositories(),
              danceId: 'd1',
              dialects: DialectsByForm.all(dialect),
            );
            addTearDown(again.dispose);
            await again.load(
              dance: sampleDance(id: 'd1').copyWith(
                figures: [
                  testFigure(move: 'custom', params: {'text': saved}),
                ],
              ),
              fieldDefs: const [],
            );
            expect(again.figureDrafts.first.params['text'], saved);
            expect(figuresOf(again.buildDance()).first.params['text'], saved);
          },
        );
      }

      // The shield swaps each "mad robin" for a placeholder and swaps it
      // back afterwards; text that already contains placeholder-shaped
      // words must come through untouched rather than be rewritten or crash.
      test('placeholder-shaped text beside "mad robin" is kept', () async {
        final controller = await newDanceController(openTestRepositories());
        addTearDown(controller.dispose);
        addBlankRow(controller);
        final draft = controller.figureDrafts.last;
        draft.move = customMove;
        const text = 'xmadrobinx1x, mad robin, XMADROBINX0X';
        draft.params['text'] = text;
        controller.titleController.text = 'Some Dance';
        controller.onTextEdited();
        expect(figuresOf(controller.buildDance()).last.params['text'], text);
      });

      test('role words beside "mad robin" are still canonicalized', () async {
        final controller = await newDanceController(openTestRepositories());
        addTearDown(controller.dispose);
        addBlankRow(controller);
        final draft = controller.figureDrafts.last;
        draft.move = customMove;
        draft.params['text'] = 'mad robin, larks in the middle';
        controller.titleController.text = 'Some Dance';
        controller.onTextEdited();
        expect(
          figuresOf(controller.buildDance()).last.params['text'],
          'mad robin, role1s in the middle',
        );
      });

      test(
        'replaceWithFreeTextFigures shows custom text in the active dialect',
        () async {
          final controller = await newDanceController(openTestRepositories());
          addTearDown(controller.dispose);
          controller.typeNewFigure([
            Figure(
              move: 'custom',
              params: const {'text': 'role1s chain wide'},
              customOrigin: CustomOrigin.importGap,
            ),
          ]);
          expect(
            controller.figureDrafts.last.params['text'],
            'larks chain wide',
          );
        },
      );
    },
  );

  test('duplicateFigure preserves the assumed-subject marker on the copy '
      '(#460)', () async {
    final repos = openTestRepositories();
    final controller = DanceEditorController(
      repositories: repos,
      danceId: 'd1',
      dialects: DialectsByForm.all(Dialect.larksRobins),
    );
    addTearDown(controller.dispose);

    // An imported figure whose subject the parser DEFAULTED carries the
    // non-authoritative provenance marker.
    final assumed = Figure(
      move: 'allemande',
      params: const {'who': 'neighbors', 'hand': 'left', 'beats': 8},
      assumedSubject: true,
    );
    await controller.load(
      dance: Dance(
        id: 'd1',
        title: 'My Dance',
        figures: [assumed],
        createdAt: now,
        updatedAt: now,
      ),
      fieldDefs: const [],
    );
    expect(controller.figureDrafts, hasLength(1));
    expect(controller.figureDrafts.single.assumedSubject, isTrue);

    controller.duplicateFigure(controller.figureDrafts.single);

    // The clone lands right after the source; BOTH keep the marker (the #460
    // regression dropped it on the copy), and the copy has a distinct id.
    expect(controller.figureDrafts, hasLength(2));
    expect(controller.figureDrafts[0].assumedSubject, isTrue);
    expect(controller.figureDrafts[1].assumedSubject, isTrue);
    expect(controller.figureDrafts[1].id, isNot(controller.figureDrafts[0].id));

    // And it survives assembly back into the immutable dance.
    final dance = controller.buildDance();
    expect(figuresOf(dance), hasLength(2));
    expect(figuresOf(dance).every((f) => f.assumedSubject), isTrue);
  });

  group('meanwhile grouping (#590/#593)', () {
    test('addMeanwhile seeds configured side defaults', () async {
      final repos = openTestRepositories();
      await clearStartingFigures(repos);
      await repos.settings.set(
        kDefaultMeanwhileSideFiguresKey,
        encodeFigures([
          Figure(move: 'balance', params: const {'beats': 4}),
          Figure(move: 'swing', params: const {'who': 'partners', 'beats': 8}),
        ]),
      );
      final controller = await newDanceController(repos);
      addTearDown(controller.dispose);

      await controller.addMeanwhile();

      final group = controller.figureDrafts.single;
      expect(group.isMeanwhileGroup, isTrue);
      expect(group.meanwhileSides, hasLength(2));
      expect(group.meanwhileSides![0].move, 'balance');
      expect(group.meanwhileSides![1].move, 'swing');
      // The sides are danced at once, so the group takes the longer one's
      // count (AUTH-11), not the first side's.
      expect(group.beats, 8);
      expect(group.beatsTouched, isFalse);
    });

    test(
      'addMeanwhile keeps an empty preference in editor-only draft state',
      () async {
        final repos = openTestRepositories();
        await clearStartingFigures(repos);
        await repos.settings.set(kDefaultMeanwhileSideFiguresKey, '[]');
        final controller = await newDanceController(repos);
        addTearDown(controller.dispose);

        await controller.addMeanwhile();

        final group = controller.figureDrafts.last;
        expect(group.isMeanwhileGroup, isTrue);
        expect(group.meanwhileSides, hasLength(2));
        expect(group.toFigure(), isNull);
      },
    );

    test(
      'groupFigureWithNext merges two adjacent figures into one group draft',
      () async {
        final repos = openTestRepositories();
        final controller = DanceEditorController(
          repositories: repos,
          danceId: 'd1',
          dialects: DialectsByForm.all(Dialect.larksRobins),
        );
        addTearDown(controller.dispose);
        await controller.load(
          dance: Dance(
            id: 'd1',
            title: 'My Dance',
            figures: [
              Figure(
                move: 'swing',
                params: const {'who': 'partners', 'beats': 8},
              ),
              Figure(
                move: 'allemande',
                params: const {'who': 'neighbors', 'hand': 'left', 'beats': 8},
              ),
              Figure(move: 'balance', params: const {'beats': 4}),
            ],
            createdAt: now,
            updatedAt: now,
          ),
          fieldDefs: const [],
        );
        expect(controller.figureDrafts, hasLength(3));

        controller.groupFigureWithNext(controller.figureDrafts[0]);

        // Two sides merged into one group row; the third figure is untouched.
        expect(controller.figureDrafts, hasLength(2));
        final group = controller.figureDrafts[0];
        expect(group.isMeanwhileGroup, isTrue);
        expect(group.meanwhileSides, hasLength(2));
        expect(group.meanwhileSides![0].move, 'swing');
        expect(group.meanwhileSides![1].move, 'allemande');
        expect(controller.figureDrafts[1].move, 'balance');

        // Section/beat warnings count the group's beats exactly once — the
        // existing `_figures` getter already flattens via toFigure(), so this
        // falls out of the design without controller-side beat math.
        final dance = controller.buildDance();
        expect(figuresOf(dance), hasLength(2));
        expect(figuresOf(dance)[0].isMeanwhile, isTrue);
      },
    );

    test(
      'collapseMeanwhileGroup replaces the group with its remaining side',
      () async {
        final repos = openTestRepositories();
        final controller = DanceEditorController(
          repositories: repos,
          danceId: 'd1',
          dialects: DialectsByForm.all(Dialect.larksRobins),
        );
        addTearDown(controller.dispose);
        await controller.load(
          dance: Dance(
            id: 'd1',
            title: 'My Dance',
            figures: [
              Figure.meanwhile(
                figures: [
                  Figure(move: 'swing', params: const {'who': 'partners'}),
                  Figure(move: 'allemande', params: const {'who': 'neighbors'}),
                ],
                beats: 16,
              ),
            ],
            createdAt: now,
            updatedAt: now,
          ),
          fieldDefs: const [],
        );
        final group = controller.figureDrafts.single;
        final remaining = group.meanwhileSides!.first;

        controller.collapseMeanwhileGroup(group, remaining);

        expect(controller.figureDrafts, hasLength(1));
        expect(controller.figureDrafts.single.isMeanwhileGroup, isFalse);
        expect(controller.figureDrafts.single.move, 'swing');
      },
    );

    test(
      'groupFigureWithNext is a no-op when either row is already a meanwhile '
      'group, even if called directly without the menu guard (#679 review)',
      () async {
        final repos = openTestRepositories();
        final controller = DanceEditorController(
          repositories: repos,
          danceId: 'd1',
          dialects: DialectsByForm.all(Dialect.larksRobins),
        );
        addTearDown(controller.dispose);
        await controller.load(
          dance: Dance(
            id: 'd1',
            title: 'My Dance',
            figures: [
              Figure.meanwhile(
                figures: [
                  Figure(move: 'swing', params: const {'who': 'partners'}),
                  Figure(move: 'allemande', params: const {'who': 'neighbors'}),
                ],
                beats: 16,
              ),
              Figure(move: 'balance', params: const {'beats': 4}),
            ],
            createdAt: now,
            updatedAt: now,
          ),
          fieldDefs: const [],
        );
        expect(controller.figureDrafts, hasLength(2));
        final before = List.of(controller.figureDrafts);

        // The first row is already a group — grouping it with the next row
        // would nest a meanwhile inside a meanwhile (flat-only violation).
        controller.groupFigureWithNext(controller.figureDrafts[0]);

        expect(controller.figureDrafts, equals(before));
        expect(controller.figureDrafts[0].isMeanwhileGroup, isTrue);
        expect(controller.figureDrafts[0].meanwhileSides, hasLength(2));
      },
    );

    test('groupFigureWithNext permits a modifier inside meanwhile', () async {
      final repos = openTestRepositories();
      final controller = DanceEditorController(
        repositories: repos,
        danceId: 'd1',
        dialects: DialectsByForm.all(Dialect.larksRobins),
      );
      addTearDown(controller.dispose);
      await controller.load(
        dance: Dance(
          id: 'd1',
          title: 'My Dance',
          figures: [
            Figure.modifier(
              beats: 8,
              figures: [
                Figure(move: 'swing'),
                Figure(move: 'balance'),
              ],
            ),
            Figure(move: 'balance'),
          ],
          createdAt: now,
          updatedAt: now,
        ),
        fieldDefs: const [],
      );

      controller.groupFigureWithNext(controller.figureDrafts.first);

      expect(controller.figureDrafts.single.isMeanwhileGroup, isTrue);
      expect(
        controller.figureDrafts.single.meanwhileSides!.first.isModifierGroup,
        isTrue,
      );
    });

    test(
      'groupFigureWithNextAsModifier permits meanwhile inside modifier',
      () async {
        final repos = openTestRepositories();
        final controller = DanceEditorController(
          repositories: repos,
          danceId: 'd1',
          dialects: DialectsByForm.all(Dialect.larksRobins),
        );
        addTearDown(controller.dispose);
        await controller.load(
          dance: Dance(
            id: 'd1',
            title: 'My Dance',
            figures: [
              Figure.meanwhile(
                beats: 8,
                figures: [
                  Figure(move: 'swing'),
                  Figure(move: 'balance'),
                ],
              ),
              Figure(move: 'balance'),
            ],
            createdAt: now,
            updatedAt: now,
          ),
          fieldDefs: const [],
        );

        controller.groupFigureWithNextAsModifier(controller.figureDrafts.first);

        expect(controller.figureDrafts.single.isModifierGroup, isTrue);
        expect(
          controller
              .figureDrafts
              .single
              .modifierFigures!
              .first
              .isMeanwhileGroup,
          isTrue,
        );
      },
    );

    test('grouping rejects a third structural container level', () async {
      final repos = openTestRepositories();
      final controller = DanceEditorController(
        repositories: repos,
        danceId: 'd1',
        dialects: DialectsByForm.all(Dialect.larksRobins),
      );
      addTearDown(controller.dispose);
      await controller.load(
        dance: Dance(
          id: 'd1',
          title: 'My Dance',
          figures: [
            Figure(move: 'swing'),
            Figure(move: 'balance'),
          ],
          createdAt: now,
          updatedAt: now,
        ),
        fieldDefs: const [],
      );
      final nested = FigureDraft(
        modifierFigures: [
          FigureDraft(
            meanwhileSides: [
              FigureDraft(move: 'swing'),
              FigureDraft(move: 'balance'),
            ],
          ),
          FigureDraft(move: 'balance'),
        ],
      );
      controller.figureDrafts
        ..clear()
        ..addAll([nested, FigureDraft(move: 'swing')]);

      controller.groupFigureWithNextAsModifier(nested);

      expect(controller.figureDrafts, hasLength(2));
      expect(controller.figureDrafts.first, same(nested));
    });
  });

  group('a line typed into a new row (#419)', () {
    /// A controller loaded from an existing dance with no figures.
    Future<DanceEditorController> emptyExistingController(
      CompendiumRepositories repos,
    ) async {
      final controller = DanceEditorController(
        repositories: repos,
        danceId: 'd1',
        dialects: DialectsByForm.all(Dialect.larksRobins),
      );
      await controller.load(
        dance: Dance(
          id: 'd1',
          title: 'My Dance',
          figures: const [],
          createdAt: now,
          updatedAt: now,
        ),
        fieldDefs: const [],
      );
      return controller;
    }

    test('a recognised line appends one structured figure', () async {
      final repos = openTestRepositories();
      final controller = await emptyExistingController(repos);
      addTearDown(controller.dispose);

      controller.typeNewFigure(parseFreeTextFigureEntry('Neighbor swing'));

      expect(controller.figureDrafts, hasLength(1));
      final built = figuresOf(controller.buildDance()).single;
      expect(built.move, 'swing');
      expect(built.params['who'], 'neighbors');
      expect(built.customOrigin, CustomOrigin.userEntered);
      // An insert is undoable.
      expect(controller.canUndo, isTrue);
    });

    test('a line with no stated count reads its derived beats and keeps '
        're-deriving them (#1820)', () async {
      final repos = openTestRepositories();
      final controller = await emptyExistingController(repos);
      addTearDown(controller.dispose);

      controller.typeNewFigure(
        parseFreeTextFigureEntry('neighbor balance & swing'),
      );

      final draft = controller.figureDrafts.single;
      expect(draft.beats, 16);
      expect(draft.beatsTouched, isFalse);
      expect(figuresOf(controller.buildDance()).single.beats, 16);

      // The count was a default fill, not an override: a prefix change still
      // re-derives it.
      draft.move = applyParamChange(
        contraTaxonomy,
        move: draft.move!,
        params: draft.params,
        key: 'prefix',
        value: 'none',
        beatsTouched: draft.beatsTouched,
        aggressiveBeats: false,
      );
      expect(draft.beats, 8);
    });

    test('a typed figure 8 stores no `double` key unless it is double', () {
      final plain = FigureDraft.fromFreeTextFigure(
        Figure(move: 'figure_8', params: {'where': 'above'}),
        contraTaxonomy,
      );
      expect(plain.params.containsKey('double'), isFalse);
      expect(plain.params.containsKey(fractionAmountParam), isFalse);
      final dbl = FigureDraft.fromFreeTextFigure(
        Figure(move: 'figure_8', params: {'double': true}),
        contraTaxonomy,
      );
      expect(dbl.params['double'], isTrue);
    });

    test('children of a container line get their derived beats (#1820)', () {
      final draft = FigureDraft.fromFreeTextFigure(
        Figure.meanwhile(
          figures: [
            Figure(move: 'swing'),
            Figure(move: 'custom'),
          ],
          beats: 8,
        ),
        contraTaxonomy,
      );
      expect(draft.meanwhileSides![0].beats, 8);
      expect(draft.meanwhileSides![0].beatsTouched, isFalse);
      // A custom is left to its own seeding.
      expect(draft.meanwhileSides![1].params.containsKey('beats'), isFalse);
      expect(draft.beats, 8);
    });

    test('a `;`-compound appends one row per clause', () async {
      final repos = openTestRepositories();
      final controller = await emptyExistingController(repos);
      addTearDown(controller.dispose);

      controller.typeNewFigure(
        parseFreeTextFigureEntry('circle left 3/4; turn alone'),
      );

      expect(controller.figureDrafts, hasLength(2));
      final figures = figuresOf(controller.buildDance());
      expect(figures[0].move, 'circle');
      expect(figures[1].move, 'turn_alone');
    });

    test('an unparsed line appends an importGap custom that survives '
        'assembly (reparse-eligible)', () async {
      final repos = openTestRepositories();
      final controller = await emptyExistingController(repos);
      addTearDown(controller.dispose);

      controller.typeNewFigure(
        parseFreeTextFigureEntry('do a barrel roll into the sunset'),
      );

      expect(controller.figureDrafts, hasLength(1));
      final built = figuresOf(controller.buildDance()).single;
      expect(built.isCustom, isTrue);
      // The parser-gap origin is NOT laundered off by the editor round-trip,
      // so the saved custom keeps its #398 marker and stays reparse-eligible.
      expect(built.customOrigin, CustomOrigin.importGap);
    });

    test('a line read as nothing changes nothing', () async {
      final repos = openTestRepositories();
      final controller = await emptyExistingController(repos);
      addTearDown(controller.dispose);
      controller.addFigure();
      final row = controller.figureDrafts.single;

      expect(controller.replaceWithFreeTextFigures(row, const []), 0);
      expect(controller.figureDrafts, [same(row)]);
    });

    test('a typed line replaces its row in place, undoably, with derived '
        'beats (#1177)', () async {
      final repos = openTestRepositories();
      final controller = await emptyExistingController(repos);
      addTearDown(controller.dispose);
      controller.typeNewFigure([
        Figure(move: 'stand_still', params: const {'beats': 8}),
        Figure(move: 'stand_still', params: const {'beats': 8}),
        Figure(move: 'turn_alone', params: const {'beats': 4}),
      ]);
      final replaced = controller.figureDrafts[1];

      final count = controller.replaceWithFreeTextFigures(
        replaced,
        parseFreeTextFigureEntry('neighbor balance & swing; circle left'),
      );

      expect(count, 2);
      final figures = figuresOf(controller.buildDance());
      expect(figures.map((f) => f.move), [
        'stand_still',
        'swing',
        'circle',
        'turn_alone',
      ]);
      expect(figures[1].beats, 16);
      expect(controller.figureDrafts[1].beatsTouched, isFalse);

      controller.undo();
      expect(controller.figureDrafts.map((d) => d.move), [
        'stand_still',
        'stand_still',
        'turn_alone',
      ]);
    });

    test(
      'replacing a row no longer in the list changes nothing (#1177)',
      () async {
        final repos = openTestRepositories();
        final controller = await emptyExistingController(repos);
        addTearDown(controller.dispose);

        final count = controller.replaceWithFreeTextFigures(
          FigureDraft(),
          parseFreeTextFigureEntry('Neighbor swing'),
        );

        expect(count, 0);
        expect(controller.figureDrafts, isEmpty);
        expect(controller.canUndo, isFalse);
      },
    );
  });

  // October behaviour audit, batch F3: every way of making a row behaves the
  // same as picking its move.
  group('typed rows behave as picked ones', () {
    Future<DanceEditorController> controllerWith(
      CompendiumRepositories repos, {
      List<Figure> figures = const [],
    }) async {
      final controller = DanceEditorController(
        repositories: repos,
        danceId: 'd1',
        dialects: DialectsByForm.all(Dialect.larksRobins),
      );
      await controller.load(
        dance: Dance(
          id: 'd1',
          title: 'My Dance',
          figures: figures,
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
        ),
        fieldDefs: const [],
      );
      return controller;
    }

    group('Move defaults (AUTH-7)', () {
      const fullHey = {
        'hey': {'length': 'full', 'beats': 16},
        // Not the parser's own assumption for a bare `swing` (partners).
        'swing': {'who': 'neighbors'},
      };

      test('fill what a typed line leaves unstated', () async {
        final controller = await controllerWith(openTestRepositories());
        addTearDown(controller.dispose);
        controller.moveParamDefaults = fullHey;

        for (final line in ['hey', 'swing']) {
          controller.typeNewFigure(parseFreeTextFigureEntry(line));
        }

        final [hey, swing] = controller.figureDrafts;
        expect(hey.params['length'], 'full');
        expect(hey.beats, 16);
        // A default count is the user's own, as when the move is picked.
        expect(hey.beatsTouched, isTrue);
        expect(swing.params['who'], 'neighbors');
        // The default is the user's stated choice, not one the parser
        // assumed, as when the move is picked (#460).
        expect(swing.assumedSubject, isFalse);
      });

      test('never override what the line states', () async {
        final controller = await controllerWith(openTestRepositories());
        addTearDown(controller.dispose);
        controller.moveParamDefaults = fullHey;

        for (final line in ['half hey', 'partners swing', '12 hey']) {
          controller.typeNewFigure(parseFreeTextFigureEntry(line));
        }

        final [half, swing, counted] = controller.figureDrafts;
        expect(half.params['length'], 'half');
        // The default 16 went with the full hey the line overruled.
        expect(half.beats, 8);
        expect(half.beatsTouched, isFalse);
        expect(swing.params['who'], 'partners');
        expect(counted.params['length'], 'full');
        expect(counted.beats, 12);
      });

      test('a default without a count derives one', () async {
        final controller = await controllerWith(openTestRepositories());
        addTearDown(controller.dispose);
        controller.moveParamDefaults = const {
          'hey': {'length': 'full'},
        };

        controller.typeNewFigure(parseFreeTextFigureEntry('hey'));

        final hey = controller.figureDrafts.single;
        expect(hey.beats, 16);
        expect(hey.beatsTouched, isFalse);
      });

      test('apply to a row retyped in its Move box, and to a group\'s '
          'sides', () async {
        final controller = await controllerWith(
          openTestRepositories(),
          figures: [
            Figure(move: 'turn_alone', params: const {'beats': 4}),
          ],
        );
        addTearDown(controller.dispose);
        controller.moveParamDefaults = fullHey;

        controller.replaceWithFreeTextFigures(
          controller.figureDrafts.single,
          parseFreeTextFigureEntry('circle left || swing'),
        );

        final group = controller.figureDrafts.single;
        expect(group.meanwhileSides![1].params['who'], 'neighbors');
      });
    });

    group('a retyped row keeps what it had beside its move (AUTH-9)', () {
      Future<DanceEditorController> marked() async {
        final controller = await controllerWith(
          openTestRepositories(),
          figures: [
            Figure(
              move: 'stand_still',
              params: const {'beats': 8},
              note: 'to new neighbors',
              progression: true,
              walkthroughOverride: 'wait for it',
            ),
          ],
        );
        addTearDown(controller.dispose);
        return controller;
      }

      test('its note and walkthrough step on the first row, its '
          'progression mark on the last', () async {
        final controller = await marked();

        controller.replaceWithFreeTextFigures(
          controller.figureDrafts.single,
          parseFreeTextFigureEntry('neighbor balance & swing; circle left'),
        );

        final figures = figuresOf(controller.buildDance());
        expect(figures.map((f) => f.move), ['swing', 'circle']);
        expect(figures.first.note, 'to new neighbors');
        expect(figures.first.walkthroughOverride, 'wait for it');
        expect(figures.first.progression, isFalse);
        expect(figures.last.progression, isTrue);
        expect(figures.last.note, isNull);
      });

      test('after a note typed with the line', () async {
        final controller = await marked();

        controller.replaceWithFreeTextFigures(
          controller.figureDrafts.single,
          parseFreeTextFigureEntry('neighbors swing slowly'),
        );

        expect(controller.figureDrafts.single.note, 'slowly; to new neighbors');
      });

      test('from a shorthand\'s rows too', () async {
        final controller = await marked();

        controller.placeShorthandDrafts([
          FigureDraft(move: 'balance', params: {'beats': 4}),
          FigureDraft(move: 'swing', params: {'beats': 12}),
        ], replacing: controller.figureDrafts.single);

        final [first, last] = controller.figureDrafts;
        expect(first.note, 'to new neighbors');
        expect(last.progression, isTrue);
      });

      test('undo brings the row back as it was', () async {
        final controller = await marked();

        controller.replaceWithFreeTextFigures(
          controller.figureDrafts.single,
          parseFreeTextFigureEntry('neighbors swing'),
        );
        controller.undo();

        final row = controller.figureDrafts.single;
        expect(row.move, 'stand_still');
        expect(row.progression, isTrue);
      });
    });

    group('a group\'s shared count follows its sides (AUTH-11)', () {
      test('a typed group with no count of its own', () async {
        final controller = await controllerWith(openTestRepositories());
        addTearDown(controller.dispose);

        for (final line in [
          'circle left || neighbor balance and swing',
          'long lines while roll away',
        ]) {
          controller.typeNewFigure(parseFreeTextFigureEntry(line));
        }

        final [meanwhile, modifier] = controller.figureDrafts;
        // The longer side: the balance and swing.
        expect(meanwhile.beats, 16);
        expect(meanwhile.beatsTouched, isFalse);
        // The core: long lines.
        expect(modifier.beats, 8);
      });

      test('a count typed for the group is kept', () async {
        final controller = await controllerWith(openTestRepositories());
        addTearDown(controller.dispose);

        controller.typeNewFigure(
          parseFreeTextFigureEntry('12 circle left || neighbor swing'),
        );

        final group = controller.figureDrafts.single;
        expect(group.beats, 12);
        expect(group.beatsTouched, isTrue);
      });

      test('grouping with next takes the longer side, and a modifier its '
          'core', () async {
        final controller = await controllerWith(
          openTestRepositories(),
          figures: [
            Figure(move: 'balance', params: const {'beats': 4}),
            Figure(move: 'swing', params: const {'beats': 12}),
            Figure(move: 'long_lines', params: const {'beats': 8}),
            Figure(move: 'roll_away', params: const {'beats': 4}),
          ],
        );
        addTearDown(controller.dispose);

        controller.groupFigureWithNext(controller.figureDrafts[0]);
        controller.groupFigureWithNextAsModifier(controller.figureDrafts[1]);

        final [meanwhile, modifier] = controller.figureDrafts;
        expect(meanwhile.beats, 12);
        expect(modifier.beats, 8);

        // Converting changes which rule applies.
        controller.convertContainerToModifier(meanwhile);
        expect(meanwhile.beats, 4);
      });

      test('a saved group whose count matches its sides still follows them '
          'when the dance is reopened; one typed apart does not', () {
        FigureDraft reopened(int beats) => FigureDraft.fromFigure(
          Figure.meanwhile(
            figures: [
              Figure(move: 'circle', params: const {'beats': 8}),
              Figure(move: 'swing', params: const {'beats': 16}),
            ],
            beats: beats,
          ),
        );
        expect(reopened(16).beatsTouched, isFalse);
        expect(reopened(12).beatsTouched, isTrue);
        // A side keeps its own stated count.
        expect(reopened(16).meanwhileSides!.first.beatsTouched, isTrue);
      });

      test('a group saved with no count follows its sides when one '
          'changes', () async {
        final group = FigureDraft.fromFigure(
          Figure.meanwhile(
            figures: [
              Figure(move: 'circle', params: const {'beats': 8}),
              Figure(move: 'swing', params: const {'beats': 16}),
            ],
            beats: 0,
          ),
        );
        expect(group.beatsTouched, isFalse);
        expect(group.syncContainerBeats(), isTrue);
        expect(group.beats, 16);

        group.beatsTouched = true;
        group.meanwhileSides![0].params['beats'] = 32;
        expect(group.syncContainerBeats(), isFalse);
        expect(group.beats, 16);
      });
    });
  });

  group('addChoiceOption (inline choice-field option add, #373)', () {
    CustomFieldDef choiceDef({List<String> choices = const ['driving']}) =>
        CustomFieldDef(
          id: 'adj',
          key: 'adjectives',
          label: 'Adjectives',
          type: CustomFieldType.choice,
          choices: choices,
        );

    Future<DanceEditorController> controllerWith(
      CompendiumRepositories repos,
      CustomFieldDef def,
    ) async {
      // ignore: unused_result
      await repos.customFieldDefs.upsert(def);
      final controller = DanceEditorController(
        repositories: repos,
        danceId: null,
        dialects: DialectsByForm.all(Dialect.larksRobins),
      );
      await controller.load(dance: null, fieldDefs: [def]);
      return controller;
    }

    test('appends, persists, and selects a new option', () async {
      final repos = openTestRepositories();
      final controller = await controllerWith(repos, choiceDef());
      addTearDown(controller.dispose);

      final result = await controller.addChoiceOption('adj', '  lyrical  ');

      expect(result, AddChoiceResult.added);
      // Trimmed, appended to the in-memory def, and selected for the dance.
      expect(controller.fieldDefs.single.choices, ['driving', 'lyrical']);
      expect(controller.customValues['adj'], 'lyrical');
      // Persisted to the repository so it round-trips like any other option.
      final stored = await repos.customFieldDefs.getById('adj');
      expect(stored!.choices, ['driving', 'lyrical']);
    });

    test('keeps every other flag, including a private field private', () async {
      final repos = openTestRepositories();
      // Every flag off its constructor default, so a property dropped from the
      // rebuilt definition shows up as a difference.
      final def = CustomFieldDef(
        id: 'adj',
        key: 'adjectives',
        label: 'Adjectives',
        type: CustomFieldType.choice,
        choices: const ['driving'],
        showInList: true,
        searchable: false,
        shareable: false,
      );
      final controller = await controllerWith(repos, def);
      addTearDown(controller.dispose);

      final result = await controller.addChoiceOption('adj', 'lyrical');

      expect(result, AddChoiceResult.added);
      final expected = CustomFieldDef(
        id: 'adj',
        key: 'adjectives',
        label: 'Adjectives',
        type: CustomFieldType.choice,
        choices: const ['driving', 'lyrical'],
        showInList: true,
        searchable: false,
        shareable: false,
      );
      expect(controller.fieldDefs.single, expected);
      expect(await repos.customFieldDefs.getById('adj'), expected);
    });

    test('rejects a case-sensitive duplicate without persisting', () async {
      final repos = openTestRepositories();
      final controller = await controllerWith(repos, choiceDef());
      addTearDown(controller.dispose);

      final result = await controller.addChoiceOption('adj', 'driving');

      expect(result, AddChoiceResult.duplicate);
      expect(controller.fieldDefs.single.choices, ['driving']);
      expect(controller.customValues['adj'], isNull);
    });

    test('rejects an empty / whitespace-only option', () async {
      final repos = openTestRepositories();
      final controller = await controllerWith(repos, choiceDef());
      addTearDown(controller.dispose);

      expect(
        await controller.addChoiceOption('adj', '   '),
        AddChoiceResult.empty,
      );
      expect(controller.fieldDefs.single.choices, ['driving']);
    });

    test('soft-clamps an over-length option to the shared bound', () async {
      final repos = openTestRepositories();
      final controller = await controllerWith(repos, choiceDef());
      addTearDown(controller.dispose);

      final long = 'x' * (kMaxCustomFieldChoiceLength + 50);
      final result = await controller.addChoiceOption('adj', long);

      expect(result, AddChoiceResult.added);
      final added = controller.fieldDefs.single.choices!.last;
      expect(added.length, kMaxCustomFieldChoiceLength);
    });
  });

  group('new-dance starting figures', () {
    Future<DanceEditorController> load(CompendiumRepositories repos) async {
      final controller = DanceEditorController(
        repositories: repos,
        danceId: null,
        dialects: DialectsByForm.all(Dialect.larksRobins),
        debounce: testDebounce,
      );
      addTearDown(controller.dispose);
      await controller.load(dance: null, fieldDefs: const []);
      return controller;
    }

    void expectEightStandStills(DanceEditorController controller) => expect([
      for (final row in controller.figureDrafts) (row.move, row.beats),
    ], List.filled(8, ('stand_still', 8)));

    test('with no saved template: eight stand stills', () async {
      expectEightStandStills(await load(openTestRepositories()));
    });

    test(
      'a stored "Free-text entry" switch, on or off, changes nothing',
      () async {
        // Older versions stored it, and with it on a new dance began empty.
        for (final stored in [true, false]) {
          final repos = openTestRepositories();
          await repos.settings.set(kFreeTextEntryKey, stored);
          expectEightStandStills(await load(repos));
        }
      },
    );

    test('with an unreadable template: eight stand stills', () async {
      final repos = openTestRepositories();
      await repos.settings.set(kDefaultDanceFiguresTemplateKey, 'not json');
      expectEightStandStills(await load(repos));
    });

    test('with a cleared template: no figures', () async {
      final repos = openTestRepositories();
      await clearStartingFigures(repos);
      expect((await load(repos)).figureDrafts, isEmpty);
    });

    test('with a saved template: the template', () async {
      final repos = openTestRepositories();
      await repos.settings.set(
        kDefaultDanceFiguresTemplateKey,
        encodeFigures([
          Figure(move: 'stand_still', params: const {'beats': 8}),
        ]),
      );
      final controller = await load(repos);
      expect(controller.figureDrafts.single.move, 'stand_still');
    });
  });

  group('snapshots and drafts round-trip what the editor holds (F2)', () {
    /// A dialect whose role words are not among the always-on legacy
    /// synonyms, so text in it canonicalizes only against this dialect.
    final ravens = Dialect(
      name: 'Ravens',
      roles: const {'role1': RoleTerm('raven'), 'role2': RoleTerm('crow')},
    );

    Dance noteDance() => sampleDance(id: 'd1').copyWith(
      figures: [
        Figure(
          move: 'allemande',
          params: const {'beats': 8},
          note: 'role1s go first',
        ),
        Figure(move: 'custom', params: const {'text': 'role2s wait'}),
      ],
    );

    testOnFakeClock(
      'undo keeps a typed beat count protected (AUTH-5)',
      () async {
        final controller = DanceEditorController(
          repositories: openTestRepositories(),
          danceId: 'd1',
          dialects: DialectsByForm.all(Dialect.larksRobins),
          debounce: testDebounce,
        );
        addTearDown(controller.dispose);
        await controller.load(dance: noteDance(), fieldDefs: const []);
        expect(controller.figureDrafts.first.beatsTouched, isTrue);

        controller.titleController.text = 'Renamed';
        controller.onTextEdited();
        await settleDebounce();
        controller.undo();

        expect(controller.figureDrafts.first.beatsTouched, isTrue);
      },
    );

    testOnFakeClock(
      'a restored draft keeps which counts were typed (AUTH-5)',
      () async {
        final repos = openTestRepositories();
        final first = await newDanceController(repos);
        addBlankRow(first);
        first.figureDrafts.last
          ..move = 'swing'
          ..params['beats'] = 12
          ..beatsTouched = true;
        addBlankRow(first);
        first.figureDrafts.last
          ..move = 'swing'
          ..params['beats'] = 8
          ..beatsTouched = false;
        first.onFiguresChanged();
        expect(await draftPersisted(repos, first.draftKey), isTrue);
        await settleDebounce();
        first.dispose();

        final second = await newDanceController(repos);
        addTearDown(second.dispose);
        second.applyRestoredDraft(second.pendingDraft!);
        final touched = [
          for (final d in second.figureDrafts)
            if (d.move == 'swing') d.beatsTouched,
        ];
        expect(touched, [true, false]);
      },
    );

    test('a draft records when it was saved and the dance version it was '
        'edited from (AUTH-10)', () async {
      final repos = openTestRepositories();
      final controller = DanceEditorController(
        repositories: repos,
        danceId: 'd1',
        dialects: DialectsByForm.all(Dialect.larksRobins),
        debounce: testDebounce,
      );
      await controller.load(dance: noteDance(), fieldDefs: const []);
      final before = DateTime.now().toUtc();
      controller.titleController.text = 'Draft title';
      controller.onTextEdited();
      expect(await draftPersisted(repos, 'editor_draft:d1'), isTrue);
      controller.dispose();

      final draft = decodeDraft(await repos.settings.get('editor_draft:d1'));
      expect(draft.baseUpdatedAt, now);
      expect(draft.savedAt, isNotNull);
      expect(
        draft.savedAt!.isBefore(before.subtract(const Duration(seconds: 1))),
        isFalse,
      );

      // Reopened unchanged: the draft is for the dance as it still is.
      final same = DanceEditorController(
        repositories: repos,
        danceId: 'd1',
        dialects: DialectsByForm.all(Dialect.larksRobins),
      );
      addTearDown(same.dispose);
      await same.load(dance: noteDance(), fieldDefs: const []);
      expect(same.pendingDraft, isNotNull);
      expect(same.danceChangedSince(same.pendingDraft!), isFalse);
      expect(same.pendingDraftIsAnotherNewDance, isFalse);

      // Changed since, by a bulk tag, a rating, a sync or a re-check.
      final changed = DanceEditorController(
        repositories: repos,
        danceId: 'd1',
        dialects: DialectsByForm.all(Dialect.larksRobins),
      );
      addTearDown(changed.dispose);
      await changed.load(
        dance: noteDance().copyWith(
          rating: 5,
          updatedAt: now.add(const Duration(hours: 1)),
        ),
        fieldDefs: const [],
      );
      expect(changed.danceChangedSince(changed.pendingDraft!), isTrue);
    });

    test('a draft from before baselines does not claim a change', () async {
      final repos = openTestRepositories();
      await repos.settings.set(
        'editor_draft:d1',
        '{"v":13,"title":"Old","form":"contra",'
            '"formationShape":"dupleImproper","progression":"single",'
            '"status":"active","figureDrafts":[]}',
      );
      final controller = DanceEditorController(
        repositories: repos,
        danceId: 'd1',
        dialects: DialectsByForm.all(Dialect.larksRobins),
      );
      addTearDown(controller.dispose);
      await controller.load(
        dance: noteDance().copyWith(
          updatedAt: now.add(const Duration(days: 1)),
        ),
        fieldDefs: const [],
      );
      expect(controller.pendingDraft?.title, 'Old');
      expect(controller.pendingDraft?.savedAt, isNull);
      expect(controller.danceChangedSince(controller.pendingDraft!), isFalse);
    });

    group('each new dance has its own draft (AUTH-10)', () {
      testOnFakeClock('two new dances never share a draft key', () async {
        final repos = openTestRepositories();
        final a = await newDanceController(repos);
        addTearDown(a.dispose);
        final b = await newDanceController(repos);
        addTearDown(b.dispose);
        expect(
          a.draftKey,
          startsWith(danceEditorDraftKey(kNewDanceDraftIdPrefix)),
        );
        expect(
          b.draftKey,
          startsWith(danceEditorDraftKey(kNewDanceDraftIdPrefix)),
        );
        expect(a.draftKey, isNot(b.draftKey));

        a.titleController.text = 'First';
        a.onTextEdited();
        b.titleController.text = 'Second';
        b.onTextEdited();
        expect(await draftPersisted(repos, a.draftKey), isTrue);
        expect(await draftPersisted(repos, b.draftKey), isTrue);
        await settleDebounce();
        expect(
          decodeDraft(await repos.settings.get(a.draftKey)).title,
          'First',
        );
        expect(
          decodeDraft(await repos.settings.get(b.draftKey)).title,
          'Second',
        );
      });

      test('an open new dance\'s draft is not offered to another', () async {
        final repos = openTestRepositories();
        final open = await newDanceController(repos);
        addTearDown(open.dispose);
        open.titleController.text = 'Still editing';
        open.onTextEdited();
        expect(await draftPersisted(repos, open.draftKey), isTrue);

        final other = await newDanceController(repos);
        addTearDown(other.dispose);
        expect(other.pendingDraft, isNull);
      });

      testOnFakeClock(
        'an abandoned new dance is offered as itself; restoring continues '
        'it under its own key, and saving clears it',
        () async {
          final repos = openTestRepositories();
          final abandoned = await newDanceController(repos);
          abandoned.titleController.text = 'Abandoned';
          abandoned.onTextEdited();
          expect(await draftPersisted(repos, abandoned.draftKey), isTrue);
          await settleDebounce();
          final abandonedKey = abandoned.draftKey;
          abandoned.dispose();

          final next = await newDanceController(repos);
          addTearDown(next.dispose);
          expect(next.pendingDraft?.title, 'Abandoned');
          expect(next.pendingDraftIsAnotherNewDance, isTrue);

          final draft = next.pendingDraft!;
          next.clearPendingDraft();
          next.applyRestoredDraft(draft);
          expect(next.draftKey, abandonedKey);
          expect(next.pendingDraftIsAnotherNewDance, isFalse);

          next.titleController.text = 'Abandoned, finished';
          next.onTextEdited();
          await settleDebounce();
          await settleDebounce();
          expect(await newDanceDraftKeys(repos), [abandonedKey]);
          expect(
            decodeDraft(await repos.settings.get(abandonedKey)).title,
            'Abandoned, finished',
          );

          await next.clearDraft();
          expect(await hasNewDanceDraft(repos), isFalse);
        },
      );

      test('a draft one editor is offering is not offered to another until '
          'that editor lets it go', () async {
        final repos = openTestRepositories();
        await repos.settings.set(
          danceEditorDraftKey(kLegacyNewDanceDraftId),
          '{"v":13,"title":"Legacy","form":"contra",'
          '"formationShape":"dupleImproper","progression":"single",'
          '"status":"active","figureDrafts":[]}',
        );
        final offering = await newDanceController(repos);
        expect(offering.pendingDraft?.title, 'Legacy');

        final second = await newDanceController(repos);
        addTearDown(second.dispose);
        expect(second.pendingDraft, isNull);

        // Closed without an answer: the draft is free for the next editor.
        offering.dispose();
        final third = await newDanceController(repos);
        addTearDown(third.dispose);
        expect(third.pendingDraft?.title, 'Legacy');
      });

      test(
        'discarding removes the abandoned draft, not this editor\'s',
        () async {
          final repos = openTestRepositories();
          await repos.settings.set(
            danceEditorDraftKey(kLegacyNewDanceDraftId),
            '{"v":13,"title":"Legacy","form":"contra",'
            '"formationShape":"dupleImproper","progression":"single",'
            '"status":"active","figureDrafts":[]}',
          );
          final controller = await newDanceController(repos);
          addTearDown(controller.dispose);
          expect(controller.pendingDraft?.title, 'Legacy');
          expect(controller.pendingDraftIsAnotherNewDance, isTrue);
          controller.clearPendingDraft();
          await controller.discardPendingDraft();
          expect(await hasNewDanceDraft(repos), isFalse);
        },
      );

      test('of several abandoned new dances, the newest is offered', () async {
        final repos = openTestRepositories();
        String draftJson(String title, String? savedAt) =>
            '{"v":13,"title":"$title",'
            '${savedAt == null ? '' : '"savedAt":"$savedAt",'}'
            '"form":"contra","formationShape":"dupleImproper",'
            '"progression":"single","status":"active","figureDrafts":[]}';
        await repos.settings.set(
          danceEditorDraftKey(kLegacyNewDanceDraftId),
          draftJson('Undated', null),
        );
        await repos.settings.set(
          '${danceEditorDraftKey(kNewDanceDraftIdPrefix)}a',
          draftJson('Newest', '2026-10-28T12:00:00.000Z'),
        );
        await repos.settings.set(
          '${danceEditorDraftKey(kNewDanceDraftIdPrefix)}b',
          draftJson('Older', '2026-10-27T12:00:00.000Z'),
        );
        final controller = await newDanceController(repos);
        addTearDown(controller.dispose);
        expect(controller.pendingDraft?.title, 'Newest');
      });
    });

    group('figure text follows the dialect it was written in (AUTH-17)', () {
      testOnFakeClock(
        'a draft restored under another dialect saves the right roles',
        () async {
          final repos = openTestRepositories();
          final first = DanceEditorController(
            repositories: repos,
            danceId: 'd1',
            dialects: DialectsByForm.all(ravens),
            debounce: testDebounce,
          );
          await first.load(dance: noteDance(), fieldDefs: const []);
          expect(first.figureDrafts.first.note, 'ravens go first');
          first.titleController.text = 'Edited';
          first.onTextEdited();
          expect(await draftPersisted(repos, 'editor_draft:d1'), isTrue);
          await settleDebounce();
          first.dispose();

          // Crash, change dialect, Restore, Save.
          final second = DanceEditorController(
            repositories: repos,
            danceId: 'd1',
            dialects: DialectsByForm.all(Dialect.larksRobins),
          );
          addTearDown(second.dispose);
          await second.load(dance: noteDance(), fieldDefs: const []);
          second.applyRestoredDraft(second.pendingDraft!);

          expect(second.figureDrafts.first.note, 'larks go first');
          expect(second.figureDrafts.last.params['text'], 'robins wait');
          final saved = figuresOf(second.buildDance());
          expect(saved.first.note, 'role1s go first');
          expect(saved.last.params['text'], 'role2s wait');
        },
      );

      testOnFakeClock(
        'a group title restored under another dialect saves the right roles',
        () async {
          Dance titleDance() => sampleDance(id: 'd1').copyWith(
            figures: [
              Figure.sequence(
                beats: 8,
                figures: [
                  Figure(move: 'balance', params: const {'beats': 4}),
                  Figure(move: 'swing', params: const {'beats': 4}),
                ],
                title: 'role1s flutterwheel',
              ),
            ],
          );
          final repos = openTestRepositories();
          final first = DanceEditorController(
            repositories: repos,
            danceId: 'd1',
            dialects: DialectsByForm.all(ravens),
            debounce: testDebounce,
          );
          await first.load(dance: titleDance(), fieldDefs: const []);
          expect(
            first.figureDrafts.single.containerTitle,
            'ravens flutterwheel',
          );
          first.titleController.text = 'Edited';
          first.onTextEdited();
          expect(await draftPersisted(repos, 'editor_draft:d1'), isTrue);
          await settleDebounce();
          first.dispose();

          final second = DanceEditorController(
            repositories: repos,
            danceId: 'd1',
            dialects: DialectsByForm.all(Dialect.larksRobins),
          );
          addTearDown(second.dispose);
          await second.load(dance: titleDance(), fieldDefs: const []);
          second.applyRestoredDraft(second.pendingDraft!);

          expect(
            second.figureDrafts.single.containerTitle,
            'larks flutterwheel',
          );
          expect(
            figuresOf(second.buildDance()).single.containerTitle,
            'role1s flutterwheel',
          );
        },
      );

      testOnFakeClock(
        'a draft restored under the same dialect keeps the text as typed',
        () async {
          final repos = openTestRepositories();
          final first = DanceEditorController(
            repositories: repos,
            danceId: 'd1',
            dialects: DialectsByForm.all(Dialect.larksRobins),
            debounce: testDebounce,
          );
          await first.load(dance: noteDance(), fieldDefs: const []);
          // A legacy synonym, which Save would canonicalize to role2s.
          first.figureDrafts.first.note = 'Ladies wait';
          first.onFiguresChanged();
          expect(await draftPersisted(repos, 'editor_draft:d1'), isTrue);
          await settleDebounce();
          first.dispose();

          final second = DanceEditorController(
            repositories: repos,
            danceId: 'd1',
            dialects: DialectsByForm.all(Dialect.larksRobins),
          );
          addTearDown(second.dispose);
          await second.load(dance: noteDance(), fieldDefs: const []);
          second.applyRestoredDraft(second.pendingDraft!);
          expect(second.figureDrafts.first.note, 'Ladies wait');
        },
      );

      test(
        'a dialect change while editing re-renders the figure text',
        () async {
          final controller = DanceEditorController(
            repositories: openTestRepositories(),
            danceId: 'd1',
            dialects: DialectsByForm.all(ravens),
            debounce: testDebounce,
          );
          addTearDown(controller.dispose);
          await controller.load(dance: noteDance(), fieldDefs: const []);

          controller.updateDialects(DialectsByForm.all(Dialect.leadsFollows));

          expect(controller.figureDrafts.first.note, 'leads go first');
          expect(controller.figureDrafts.last.params['text'], 'follows wait');
          final saved = figuresOf(controller.buildDance());
          expect(saved.first.note, 'role1s go first');
          expect(saved.last.params['text'], 'role2s wait');
          expect(controller.dirty, isFalse);
        },
      );

      test('a custom forward and back formation\'s words read in the dialect '
          'and save as tokens (#2808)', () async {
        final controller = DanceEditorController(
          repositories: openTestRepositories(),
          danceId: 'd1',
          dialects: DialectsByForm.all(Dialect.larksRobins),
          debounce: testDebounce,
        );
        addTearDown(controller.dispose);
        await controller.load(
          dance: sampleDance(id: 'd1').copyWith(
            figures: [
              testFigure(
                move: 'forward_and_back',
                params: const {
                  'formation': 'custom',
                  'formationText': 'role2s',
                },
              ),
            ],
          ),
          fieldDefs: const [],
        );
        expect(
          controller.figureDrafts.single.params['formationText'],
          'robins',
        );

        controller.updateDialects(DialectsByForm.all(Dialect.leadsFollows));

        expect(
          controller.figureDrafts.single.params['formationText'],
          'follows',
        );
        expect(
          figuresOf(controller.buildDance()).single.params['formationText'],
          'role2s',
        );
      });

      test(
        'a forward and back already in the dance, changed to a custom '
        'formation, holds back the save until it has words (#2808)',
        () async {
          final controller = DanceEditorController(
            repositories: openTestRepositories(),
            danceId: 'd1',
            dialects: DialectsByForm.all(Dialect.larksRobins),
            debounce: testDebounce,
          );
          addTearDown(controller.dispose);
          await controller.load(
            dance: sampleDance(id: 'd1').copyWith(
              figures: [
                testFigure(
                  move: 'forward_and_back',
                  params: const {'formation': 'inLinesAtSides'},
                ),
              ],
            ),
            fieldDefs: const [],
          );
          final draft = controller.figureDrafts.single;
          expect(draft.enteredNew, isFalse);
          expect(controller.figuresMissingRequiredParams, isEmpty);

          draft.params['formation'] = 'custom';
          expect(controller.figuresMissingRequiredParams.map((m) => m.params), [
            ['formationText'],
          ]);

          draft.params['formationText'] = 'lines of eight';
          expect(controller.figuresMissingRequiredParams, isEmpty);
        },
      );

      test('a dialect change re-renders a group title when nothing else names '
          'a role', () async {
        final controller = DanceEditorController(
          repositories: openTestRepositories(),
          danceId: 'd1',
          dialects: DialectsByForm.all(ravens),
          debounce: testDebounce,
        );
        addTearDown(controller.dispose);
        await controller.load(
          dance: sampleDance(id: 'd1').copyWith(
            figures: [
              Figure.sequence(
                beats: 8,
                figures: [
                  testFigure(move: 'balance', params: const {'beats': 4}),
                  testFigure(move: 'swing', params: const {'beats': 4}),
                ],
                title: 'role1s flutterwheel',
              ),
            ],
          ),
          fieldDefs: const [],
        );
        expect(
          controller.figureDrafts.single.containerTitle,
          'ravens flutterwheel',
        );

        controller.updateDialects(DialectsByForm.all(Dialect.larksRobins));

        expect(
          controller.figureDrafts.single.containerTitle,
          'larks flutterwheel',
        );
        expect(
          figuresOf(controller.buildDance()).single.containerTitle,
          'role1s flutterwheel',
        );
      });

      test(
        'a dialect change re-renders sequence step text, nested too',
        () async {
          final controller = DanceEditorController(
            repositories: openTestRepositories(),
            danceId: 'd1',
            dialects: DialectsByForm.all(ravens),
            debounce: testDebounce,
          );
          addTearDown(controller.dispose);
          final [note, text] = figuresOf(noteDance());
          final sequence = Figure.sequence(figures: [note, text], beats: 8);
          await controller.load(
            dance: noteDance().copyWith(
              figures: [
                sequence,
                Figure.meanwhile(
                  figures: [
                    sequence,
                    testFigure(move: 'orbit', params: const {'beats': 8}),
                  ],
                  beats: 8,
                ),
              ],
            ),
            fieldDefs: const [],
          );

          controller.updateDialects(DialectsByForm.all(Dialect.leadsFollows));

          final [top, meanwhile] = controller.figureDrafts;
          final nested = meanwhile.meanwhileSides!.first;
          for (final steps in [top.sequenceFigures!, nested.sequenceFigures!]) {
            expect(steps.first.note, 'leads go first');
            expect(steps.last.params['text'], 'follows wait');
          }
          final [savedTop, savedMeanwhile] = figuresOf(controller.buildDance());
          expect(savedTop.subFigures.first.note, 'role1s go first');
          expect(
            savedMeanwhile.subFigures.first.subFigures.last.params['text'],
            'role2s wait',
          );
        },
      );

      testOnFakeClock(
        'undo across a dialect change shows the text in the new dialect',
        () async {
          final controller = DanceEditorController(
            repositories: openTestRepositories(),
            danceId: 'd1',
            dialects: DialectsByForm.all(ravens),
            debounce: testDebounce,
          );
          addTearDown(controller.dispose);
          await controller.load(dance: noteDance(), fieldDefs: const []);
          controller.titleController.text = 'Renamed';
          controller.onTextEdited();
          await settleDebounce();

          controller.updateDialects(DialectsByForm.all(Dialect.larksRobins));
          controller.undo();

          expect(controller.figureDrafts.first.note, 'larks go first');
          expect(
            figuresOf(controller.buildDance()).first.note,
            'role1s go first',
          );
        },
      );
    });
  });

  // October behaviour audit, AUTH-2, maintainer decision
  // AUTH-2-incomplete-rows = (b): a row Save leaves out is listed under
  // Warnings, read from the drafts, since the built figures no longer hold it.
  group('rows Save leaves out are warned about (AUTH-2)', () {
    List<int?> incompletePositions(DanceEditorController controller) => [
      for (final w in controller.warnings)
        if (w.code == incompleteFigureValidationCode)
          w.data['position'] as int?,
    ];

    Future<DanceEditorController> withRows(List<FigureDraft> rows) async {
      final controller = await newDanceController(openTestRepositories());
      addTearDown(controller.dispose);
      controller.figureDrafts
        ..clear()
        ..addAll(rows);
      controller.onFiguresChanged();
      return controller;
    }

    FigureDraft swing() => FigureDraft.fromFigure(
      testFigure(move: 'swing', params: const {'who': 'neighbors', 'beats': 8}),
    );

    test('a meanwhile with one side filled in, until both are', () async {
      final group = FigureDraft(meanwhileSides: [swing(), FigureDraft()]);
      final controller = await withRows([swing(), group]);
      expect(incompletePositions(controller), [2]);
      expect(controller.builtFigures, hasLength(1));

      group.meanwhileSides![1].move = 'balance';
      controller.onFiguresChanged();
      expect(incompletePositions(controller), isEmpty);
    });

    test('a modifier group with no Core, though its other figure is filled '
        'in', () async {
      final controller = await withRows([
        FigureDraft(modifierFigures: [FigureDraft(), swing()]),
      ]);
      expect(incompletePositions(controller), [1]);
    });

    test('no warning counts a heading, a comment or a diagram, or is about '
        'one', () async {
      final controller = await withRows([
        FigureDraft.fromFigure(headingLine('Part 1')),
        FigureDraft(meanwhileSides: [swing(), FigureDraft()]),
        FigureDraft.fromFigure(commentLine('All home')),
        // Longer than its phrase of 16.
        FigureDraft(sequenceFigures: [for (var i = 0; i < 3; i++) swing()]),
        FigureDraft.line(FigureLineKind.comment),
        FigureDraft.fromFigure(diagramLine('x')),
        FigureDraft(meanwhileSides: [swing(), FigureDraft()]),
      ]);
      expect(incompletePositions(controller), [1, 3]);
      expect(
        [
          for (final w in controller.warnings)
            if (w.code == 'sequence_exceeds_phrase') w.data['position'],
        ],
        [2],
      );
    });

    test('a phrase warning numbers the same rows, not the figures Save '
        'builds', () async {
      FigureDraft step() => FigureDraft.fromFigure(
        testFigure(move: 'swing', params: const {'beats': 16}),
      );
      final controller = await withRows([
        FigureDraft(meanwhileSides: [swing(), FigureDraft()]),
        FigureDraft(sequenceFigures: [step(), step()]),
      ]);
      final long = controller.warnings.singleWhere(
        (w) => w.code == 'sequence_exceeds_phrase',
      );
      expect(incompletePositions(controller), [1]);
      expect(long.data['position'], 2);
    });

    test('grouping as a sequence follows the phrase the first row sits in '
        '(23 November 2026)', () async {
      FigureDraft step(int beats) => FigureDraft.fromFigure(
        testFigure(move: 'swing', params: {'who': 'neighbors', 'beats': beats}),
      );
      final controller = await withRows([
        step(4),
        step(8),
        step(4),
        step(4),
        step(8),
      ]);
      // A1 and A2 are 8 beats each, B is 16.
      controller.setPhraseStructureText('2*4*2 + 1*8*2', typed: false);
      controller.groupFigureWithNextAsSequence(controller.figureDrafts[0]);
      expect(controller.figureDrafts, hasLength(5));
      // The fourth row starts at 16, in B, where 4 + 8 fits.
      controller.groupFigureWithNextAsSequence(controller.figureDrafts[3]);
      expect(controller.figureDrafts, hasLength(4));
      expect(controller.figureDrafts.last.isSequenceGroup, isTrue);
    });

    test('not a blank row, which has nothing to lose', () async {
      final controller = await withRows([swing(), FigureDraft()]);
      expect(incompletePositions(controller), isEmpty);
    });

    test('even while the phrase structure does not parse', () async {
      final group = FigureDraft(meanwhileSides: [swing(), swing()]);
      final controller = await withRows([group]);
      controller.phraseController.text = 'not a phrase';
      controller.recomputeWarnings();
      expect(incompletePositions(controller), isEmpty);

      group.meanwhileSides![1] = FigureDraft();
      controller.onFiguresChanged();
      expect(incompletePositions(controller), [1]);
    });
  });

  group('replaceAuthors (an author merge, T3)', () {
    test('credits the survivor in the draft and in every undo step, dropping '
        'the duplicate', () async {
      final repos = openTestRepositories();
      final controller = await newDanceController(repos);
      addTearDown(controller.dispose);

      controller.addAuthor('loser');
      controller.addAuthor('other');
      controller.addAuthor('survivor');

      final replacement = controller.replaceAuthors({'loser'}, 'survivor');
      // The draft already credits the survivor, so it keeps its place and the
      // merged-away credit goes, as the stored dance's join rows do.
      expect(controller.authorIds, ['other', 'survivor']);

      // Undoing past the merge must not bring the merged-away id back.
      controller.undo();
      expect(controller.authorIds, ['survivor', 'other']);
      controller.undo();
      expect(controller.authorIds, ['survivor']);
      controller.redo();
      controller.redo();
      expect(controller.authorIds, ['other', 'survivor']);

      // The merge's Undo puts the draft and its history back.
      controller.restoreAuthors(replacement);
      expect(controller.authorIds, ['loser', 'other', 'survivor']);
      controller.undo();
      expect(controller.authorIds, ['loser', 'other']);
    });

    test('credits the survivor among the interpreters too, in the draft and '
        'its undo history, and the merge\'s Undo puts them back', () async {
      final repos = openTestRepositories();
      final controller = await newDanceController(repos);
      addTearDown(controller.dispose);

      controller.addInterpreter('loser');
      controller.addInterpreter('other');

      final replacement = controller.replaceAuthors({'loser'}, 'survivor');
      expect(controller.interpreterIds, ['survivor', 'other']);

      // Undoing past the merge must not bring the merged-away id back.
      controller.undo();
      expect(controller.interpreterIds, ['survivor']);
      controller.redo();

      controller.restoreAuthors(replacement);
      expect(controller.interpreterIds, ['loser', 'other']);
      controller.undo();
      expect(controller.interpreterIds, ['loser']);
    });

    test('an existing dance\'s interpreters follow the merge on save, and '
        'its Undo', () async {
      final repos = openTestRepositories();
      for (final id in ['loser', 'survivor', 'other']) {
        final _ = await repos.choreographers.upsert(
          Choreographer(id: id, name: id),
        );
      }
      await repos.dances.create(
        sampleDance(
          id: 'd1',
          title: 'Interpreted',
        ).copyWith(interpreterIds: const ['other', 'loser']),
      );
      final controller = DanceEditorController(
        repositories: repos,
        danceId: 'd1',
        dialects: DialectsByForm.all(Dialect.larksRobins),
      );
      await controller.load(
        dance: await repos.dances.getById('d1'),
        fieldDefs: const [],
      );
      addTearDown(controller.dispose);

      final replacement = controller.replaceAuthors({'loser'}, 'survivor');
      expect(controller.buildDance().interpreterIds, ['other', 'survivor']);

      controller.restoreAuthors(replacement);
      expect(controller.buildDance().interpreterIds, ['other', 'loser']);
    });

    test(
      'leaves the draft in the order the merge leaves the stored dance',
      () async {
        // Ids sort in this order, so `s` survives every merge here.
        const s = '00000000-0000-4000-8000-00000000000a';
        const l1 = '00000000-0000-4000-8000-00000000000b';
        const l2 = '00000000-0000-4000-8000-00000000000c';
        const x = '00000000-0000-4000-8000-00000000000d';
        final cases = <({List<String> credits, Set<String> merged})>[
          (credits: [l1, x, s], merged: {l1}),
          (credits: [s, x, l1], merged: {l1}),
          (credits: [l2, x, l1], merged: {l1, l2}),
          (credits: [l1, x, l2], merged: {l1, l2}),
          (credits: [l2, s, x, l1], merged: {l1, l2}),
        ];
        for (final c in cases) {
          final repos = openTestRepositories();
          final t0 = DateTime.utc(2026, 10, 1);
          for (final (id, name) in [
            (s, 'Ann'),
            (l1, 'Bea'),
            (l2, 'Cat'),
            (x, 'Dot'),
          ]) {
            // ignore: unused_result
            await repos.choreographers.upsert(
              Choreographer(id: id, name: name),
              at: t0,
            );
          }
          await repos.dances.create(
            Dance(
              id: 'd',
              title: 'D',
              authorIds: c.credits,
              createdAt: t0,
              updatedAt: t0,
            ),
          );
          // ignore: unused_result
          await repos.references.merge(
            ReferenceKind.author,
            intoId: s,
            otherIds: c.merged,
          );
          final stored = (await repos.dances.getById('d'))!.authorIds;

          final controller = await newDanceController(repos);
          addTearDown(controller.dispose);
          for (final id in c.credits) {
            controller.addAuthor(id);
          }
          final _ = controller.replaceAuthors(c.merged, s);
          expect(controller.authorIds, stored, reason: '${c.credits}');
        }
      },
    );

    test('a draft restored after its author was merged or deleted credits '
        'who is live now', () async {
      const s = '00000000-0000-4000-8000-00000000000a';
      const l = '00000000-0000-4000-8000-00000000000b';
      const gone = '00000000-0000-4000-8000-00000000000c';
      const tagKeep = '00000000-0000-4000-8000-0000000000aa';
      const tagLose = '00000000-0000-4000-8000-0000000000ab';
      const tagStaged = '00000000-0000-4000-8000-0000000000ac';
      final repos = openTestRepositories();
      final t0 = DateTime.utc(2026, 10, 1);
      for (final (id, name) in [(s, 'Ann'), (l, 'Bea'), (gone, 'Cat')]) {
        // ignore: unused_result
        await repos.choreographers.upsert(
          Choreographer(id: id, name: name),
          at: t0,
        );
      }
      for (final (id, name) in [(tagKeep, 'easy'), (tagLose, 'Easy one')]) {
        // ignore: unused_result
        await repos.tags.upsert(
          Tag(id: id, name: name),
          at: t0,
        );
      }

      // The session that saved the draft credits l and gone, and the two
      // tags, plus one staged in the draft.
      final controller = await newDanceController(repos);
      addTearDown(controller.dispose);
      controller.addAuthor(l);
      controller.addAuthor(gone);
      controller.addAuthor(s);
      controller.addTag(tagLose);
      controller.stageTag(Tag(id: tagStaged, name: 'new'));
      controller.addTag(tagStaged);
      final draft = controller.captureSnapshot();

      // Before this session restores it, the managers merge l into s and the
      // tags together, and delete gone.
      // ignore: unused_result
      await repos.references.merge(
        ReferenceKind.author,
        intoId: s,
        otherIds: [l],
      );
      // ignore: unused_result
      await repos.references.merge(
        ReferenceKind.tag,
        intoId: tagKeep,
        otherIds: [tagLose],
      );
      // ignore: unused_result
      await repos.references.deleteUnused(ReferenceKind.author, gone);

      final current = await controller.withLiveReferences(draft);
      expect(current.authorIds, [s]);
      expect(current.tagIds, [tagKeep, tagStaged]);
      // Nothing else in the draft changes.
      expect(current.title, draft.title);
      expect(current.stagedTags, draft.stagedTags);
    });

    test(
      'a restored draft orders a merged author as the merge left the dance',
      () async {
        const s = '00000000-0000-4000-8000-00000000000a';
        const l = '00000000-0000-4000-8000-00000000000b';
        const x = '00000000-0000-4000-8000-00000000000c';
        final repos = openTestRepositories();
        for (final (id, name) in [(s, 'Ann'), (l, 'Bea'), (x, 'Cat')]) {
          // ignore: unused_result
          await repos.choreographers.upsert(Choreographer(id: id, name: name));
        }
        final controller = await newDanceController(repos);
        addTearDown(controller.dispose);
        for (final id in [l, x, s]) {
          controller.addAuthor(id);
        }
        final draft = controller.captureSnapshot();
        // ignore: unused_result
        await repos.references.merge(
          ReferenceKind.author,
          intoId: s,
          otherIds: [l],
        );
        // The dance already credits s, so s keeps its place and l goes, as the
        // stored dance's rows and an open editor's replaceAuthors do.
        expect((await controller.withLiveReferences(draft)).authorIds, [x, s]);
      },
    );

    test('a restored draft credits a merged interpreter\'s survivor and drops '
        'a deleted one', () async {
      const s = '00000000-0000-4000-8000-00000000000a';
      const l = '00000000-0000-4000-8000-00000000000b';
      const x = '00000000-0000-4000-8000-00000000000c';
      final repos = openTestRepositories();
      for (final (id, name) in [(s, 'Ann'), (l, 'Bea'), (x, 'Cat')]) {
        // ignore: unused_result
        await repos.choreographers.upsert(Choreographer(id: id, name: name));
      }
      final controller = await newDanceController(repos);
      addTearDown(controller.dispose);
      controller.addInterpreter(l);
      controller.addInterpreter(x);
      final draft = controller.captureSnapshot();
      // ignore: unused_result
      await repos.references.merge(
        ReferenceKind.author,
        intoId: s,
        otherIds: [l],
      );
      // ignore: unused_result
      await repos.references.deleteUnused(ReferenceKind.author, x);

      final current = await controller.withLiveReferences(draft);
      expect(current.interpreterIds, [s]);
    });

    test('a draft whose references are all live comes back as it is', () async {
      final repos = openTestRepositories();
      final controller = await newDanceController(repos);
      addTearDown(controller.dispose);
      const a = '00000000-0000-4000-8000-00000000000a';
      // ignore: unused_result
      await repos.choreographers.upsert(Choreographer(id: a, name: 'Ann'));
      controller.addAuthor(a);
      final draft = controller.captureSnapshot();
      expect(
        identical(await controller.withLiveReferences(draft), draft),
        isTrue,
      );
    });

    test('restoreAuthors leaves a draft edited since the merge', () async {
      final repos = openTestRepositories();
      final controller = await newDanceController(repos);
      addTearDown(controller.dispose);

      controller.addAuthor('loser');
      final replacement = controller.replaceAuthors({'loser'}, 'survivor');
      controller.addAuthor('new');

      controller.restoreAuthors(replacement);
      expect(controller.authorIds, ['survivor', 'new']);
    });

    test('leaves a draft that credits none of them', () async {
      final repos = openTestRepositories();
      final controller = await newDanceController(repos);
      addTearDown(controller.dispose);

      controller.addAuthor('other');
      final _ = controller.replaceAuthors({'loser'}, 'survivor');
      expect(controller.authorIds, ['other']);
    });
  });

  group('the formation follows a change of form', () {
    test('a contra shape gives way to duple minor, proper, for ECD', () async {
      final repos = openTestRepositories();
      final controller = await newDanceController(repos);
      addTearDown(controller.dispose);
      controller.titleController.text = 'New';
      expect(controller.form, DanceForm.contra);
      expect(controller.formationShape, FormationShape.dupleImproper);

      controller.setForm(DanceForm.ecd);
      expect(controller.formationShape, FormationShape.dupleMinor);
      expect(controller.improper, isFalse);
      // The contra shape is gone from the field's list, not kept beside it.
      expect(
        controller.offeredFormationShapes,
        isNot(contains(FormationShape.dupleImproper)),
      );
      expect(
        controller.buildDance().formation.shape,
        FormationShape.dupleMinor,
      );

      controller.undo();
      expect(controller.form, DanceForm.contra);
      expect(controller.formationShape, FormationShape.dupleImproper);
    });

    test('a shape both forms offer is kept', () async {
      final repos = openTestRepositories();
      final controller = await newDanceController(repos);
      addTearDown(controller.dispose);
      controller.setFormationShape(FormationShape.tripleMinor);

      controller.setForm(DanceForm.ecd);
      expect(controller.formationShape, FormationShape.tripleMinor);
      controller.setForm(DanceForm.contra);
      expect(controller.formationShape, FormationShape.tripleMinor);
    });

    test('an English dance still on a contra shape keeps it when changed '
        'back to contra, or when English is chosen again', () async {
      final repos = openTestRepositories();
      await repos.dances.create(
        Dance(
          id: 'd1',
          title: 'Converted',
          form: DanceForm.ecd,
          formation: const Formation(FormationShape.becketCw),
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
        ),
      );
      final controller = DanceEditorController(
        repositories: repos,
        danceId: 'd1',
        dialects: DialectsByForm.all(Dialect.larksRobins),
        debounce: testDebounce,
      );
      addTearDown(controller.dispose);
      await controller.load(
        dance: await repos.dances.getById('d1'),
        fieldDefs: const [],
      );
      expect(controller.formationShape, FormationShape.becketCw);

      controller.setForm(DanceForm.ecd);
      expect(controller.formationShape, FormationShape.becketCw);
      controller.setForm(DanceForm.contra);
      expect(controller.formationShape, FormationShape.becketCw);
    });

    test('an English shape gives way to contra\'s first, and the checkbox '
        'is kept for a change back', () async {
      final repos = openTestRepositories();
      final controller = await newDanceController(repos);
      addTearDown(controller.dispose);
      controller.setForm(DanceForm.ecd);
      controller.setFormationShape(FormationShape.threeCoupleLongways);
      controller.setImproper(true);

      controller.setForm(DanceForm.contra);
      expect(controller.formationShape, FormationShape.dupleImproper);
      expect(
        controller.offeredFormationShapes,
        isNot(contains(FormationShape.threeCoupleLongways)),
      );

      controller.setForm(DanceForm.ecd);
      expect(controller.formationShape, FormationShape.dupleMinor);
      expect(controller.improper, isTrue);
    });

    test('a contra shape gives way to the square set (ADR-007 §8.1)', () async {
      final repos = openTestRepositories();
      final controller = await newDanceController(repos);
      addTearDown(controller.dispose);
      controller.setFormationShape(FormationShape.becketCw);

      controller.setForm(DanceForm.square);
      expect(controller.formationShape, FormationShape.square);
      controller.setForm(DanceForm.contra);
      expect(controller.formationShape, FormationShape.dupleImproper);
    });

    test('a circle is kept between English and square', () async {
      final repos = openTestRepositories();
      final controller = await newDanceController(repos);
      addTearDown(controller.dispose);
      controller.setForm(DanceForm.ecd);
      controller.setFormationShape(FormationShape.circle);

      controller.setForm(DanceForm.square);
      expect(controller.formationShape, FormationShape.circle);
      controller.setForm(DanceForm.ecd);
      expect(controller.formationShape, FormationShape.circle);
    });

    group('a saved dance maps its formation by ecdFormationFromContra', () {
      Future<DanceEditorController> openSaved(
        CompendiumRepositories repos,
        DanceForm form,
        Formation formation,
      ) async {
        await repos.dances.create(
          Dance(
            id: 'd1',
            title: 'Saved',
            form: form,
            formation: formation,
            createdAt: DateTime.utc(2026),
            updatedAt: DateTime.utc(2026),
          ),
        );
        final controller = DanceEditorController(
          repositories: repos,
          danceId: 'd1',
          dialects: DialectsByForm.all(Dialect.larksRobins),
          debounce: testDebounce,
        );
        await controller.load(
          dance: await repos.dances.getById('d1'),
          fieldDefs: const [],
        );
        return controller;
      }

      for (final source in const [
        Formation(FormationShape.dupleImproper),
        Formation(FormationShape.dupleProper),
        Formation(FormationShape.triplet),
        Formation(FormationShape.quadruplet),
        Formation(FormationShape.becketCw, detail: 'double progression'),
        Formation(FormationShape.becketCcw),
        Formation(FormationShape.circleMixer),
        Formation(FormationShape.tripleMinor, detail: 'slow'),
      ]) {
        test('contra ${source.shape.name} to English matches '
            'ecdFormationFromContra', () async {
          final repos = openTestRepositories();
          final controller = await openSaved(repos, DanceForm.contra, source);
          addTearDown(controller.dispose);

          controller.setForm(DanceForm.ecd);
          expect(
            controller.buildDance().formation,
            ecdFormationFromContra(source),
          );
        });
      }

      for (final (source, expected) in const [
        (Formation(FormationShape.dupleMinor), FormationShape.dupleProper),
        (
          Formation(FormationShape.dupleMinor, improper: true),
          FormationShape.dupleImproper,
        ),
        (Formation(FormationShape.threeCoupleLongways), FormationShape.triplet),
        (
          Formation(FormationShape.threeCoupleLongways, improper: true),
          FormationShape.triplet,
        ),
        (
          Formation(FormationShape.fourCoupleLongways),
          FormationShape.quadruplet,
        ),
        (Formation(FormationShape.circle), FormationShape.circle),
        (Formation(FormationShape.twoCoupleSet), FormationShape.twoCoupleSet),
        (
          Formation(FormationShape.sixCoupleLongways),
          FormationShape.sixCoupleLongways,
        ),
      ]) {
        test('English ${source.shape.name}'
            '${source.improper ? ' improper' : ''} to contra is '
            '${expected.name}, and back again restores it', () async {
          final repos = openTestRepositories();
          final controller = await openSaved(repos, DanceForm.ecd, source);
          addTearDown(controller.dispose);

          controller.setForm(DanceForm.contra);
          expect(controller.buildDance().formation.shape, expected);
          controller.setForm(DanceForm.ecd);
          expect(controller.buildDance().formation, source);
        });
      }

      test('an English Becket longways set goes back to contra as the '
          'Becket it was converted from', () async {
        final repos = openTestRepositories();
        final controller = await openSaved(
          repos,
          DanceForm.ecd,
          const Formation(
            FormationShape.longways,
            detail: 'Becket CCW; double progression',
          ),
        );
        addTearDown(controller.dispose);

        controller.setForm(DanceForm.contra);
        expect(
          controller.buildDance().formation,
          const Formation(
            FormationShape.becketCcw,
            detail: 'double progression',
          ),
        );
        controller.setForm(DanceForm.ecd);
        expect(
          controller.buildDance().formation,
          const Formation(
            FormationShape.longways,
            detail: 'Becket CCW; double progression',
          ),
        );
      });

      test('a contra duple proper chosen after a change from English to '
          'contra goes back as a proper duple minor', () async {
        final repos = openTestRepositories();
        final controller = await openSaved(
          repos,
          DanceForm.ecd,
          const Formation(FormationShape.dupleMinor, improper: true),
        );
        addTearDown(controller.dispose);

        controller.setForm(DanceForm.contra);
        controller.setFormationShape(FormationShape.dupleProper);
        controller.setForm(DanceForm.ecd);
        expect(
          controller.buildDance().formation,
          const Formation(FormationShape.dupleMinor),
        );
      });

      test('a contra duple proper chosen after a three-couple set with '
          'Starts improper went to contra goes back proper', () async {
        // The kept checkbox of a triplet must not override what a duple
        // contra shape says.
        final repos = openTestRepositories();
        final controller = await openSaved(
          repos,
          DanceForm.ecd,
          const Formation(FormationShape.threeCoupleLongways, improper: true),
        );
        addTearDown(controller.dispose);

        controller.setForm(DanceForm.contra);
        expect(controller.formationShape, FormationShape.triplet);
        controller.setFormationShape(FormationShape.dupleProper);
        controller.setForm(DanceForm.ecd);
        expect(
          controller.buildDance().formation,
          const Formation(FormationShape.dupleMinor),
        );
      });

      test('Undo puts back the shape, detail and checkbox', () async {
        final repos = openTestRepositories();
        final controller = await openSaved(
          repos,
          DanceForm.contra,
          const Formation(FormationShape.becketCw, detail: 'double'),
        );
        addTearDown(controller.dispose);

        controller.setForm(DanceForm.ecd);
        expect(controller.formationShape, FormationShape.longways);
        expect(controller.formationDetailController.text, 'Becket; double');
        controller.undo();
        expect(controller.form, DanceForm.contra);
        expect(controller.formationShape, FormationShape.becketCw);
        expect(controller.formationDetailController.text, 'double');
      });
    });

    test('choosing the form the dance already has keeps its shape', () async {
      final repos = openTestRepositories();
      final controller = await newDanceController(repos);
      addTearDown(controller.dispose);
      controller.setForm(DanceForm.ecd);
      controller.setFormationShape(FormationShape.sicilianCircle);
      controller.setImproper(true);

      controller.setForm(DanceForm.ecd);
      expect(controller.formationShape, FormationShape.sicilianCircle);
      expect(controller.improper, isTrue);
    });
  });

  group('what an English formation states beyond its shape (ADR-009)', () {
    final fields = EcdFormationFields(
      shape: EcdSetShape.longways,
      setSize: EcdSetSize.of(3),
      unit: EcdSetUnit.couple,
      minorSet: EcdMinorSet.none,
      improperCouples: const [2],
    );

    Future<DanceEditorController> openTriplet() async {
      final repos = openTestRepositories();
      await repos.dances.create(
        Dance(
          id: 'd1',
          title: 'A Test Dance',
          form: DanceForm.ecd,
          formation: fields.toFormation(),
          createdAt: now,
          updatedAt: now,
        ),
      );
      final controller = DanceEditorController(
        repositories: repos,
        danceId: 'd1',
        dialects: DialectsByForm.all(Dialect.larksRobins),
        debounce: testDebounce,
      );
      addTearDown(controller.dispose);
      await controller.load(
        dance: await repos.dances.getById('d1'),
        fieldDefs: const [],
      );
      return controller;
    }

    test('is kept by an edit of something else', () async {
      final controller = await openTriplet();
      controller.titleController.text = 'Another Title';
      controller.formationDetailController.text = 'a note';
      final saved = controller.buildDance().formation;
      expect(saved.ecdFields, fields);
      expect(saved.detail, 'a note');
    });

    test('goes when the shape or the checkbox is changed', () async {
      final controller = await openTriplet();
      controller.setImproper(false);
      expect(controller.buildDance().formation.ecdFields, isNull);
      controller.setImproper(true);
      expect(controller.buildDance().formation.ecdFields, fields);
      controller.setFormationShape(FormationShape.square);
      expect(controller.buildDance().formation.ecdFields, isNull);
    });
  });

  group('the More about the set panel (ADR-009)', () {
    Future<DanceEditorController> open(
      Formation formation, {
      DanceForm form = DanceForm.ecd,
    }) async {
      final repos = openTestRepositories();
      await repos.dances.create(
        Dance(
          id: 'd1',
          title: 'A Test Dance',
          form: form,
          formation: formation,
          createdAt: now,
          updatedAt: now,
        ),
      );
      final controller = DanceEditorController(
        repositories: repos,
        danceId: 'd1',
        dialects: DialectsByForm.all(Dialect.larksRobins),
        debounce: testDebounce,
      );
      addTearDown(controller.dispose);
      await controller.load(
        dance: await repos.dances.getById('d1'),
        fieldDefs: const [],
      );
      return controller;
    }

    final fourBecket = EcdFormationFields(
      shape: EcdSetShape.longways,
      setSize: EcdSetSize.of(4),
      unit: EcdSetUnit.couple,
      minorSet: EcdMinorSet.none,
      becket: EcdBecket.counterclockwise,
    );

    test('opening and saving any formation changes nothing', () async {
      for (final formation in [
        for (final shape in FormationShape.values)
          for (final improper in [false, true])
            Formation(shape, improper: improper, detail: 'Becket; a note'),
        fourBecket.toFormation(detail: 'a note'),
        const Formation(
          FormationShape.circle,
          fieldsJson: '{"shape":"newer","addedLater":1}',
        ),
      ]) {
        final controller = await open(formation);
        expect(controller.buildDance().formation, formation);
      }
    });

    test('fields an older build left behind are not brought back', () async {
      // 1.0.0 turned the checkbox off and sent the fields back as they were.
      final stale = Formation(
        FormationShape.longways,
        fieldsJson: EcdFormationFields(
          shape: EcdSetShape.longways,
          setSize: EcdSetSize.of(8),
          improperCouples: const [1, 3],
        ).encode(),
      );
      final controller = await open(stale);
      expect(controller.setFields, stale.fields);
      expect(controller.setFields.setSize, EcdSetSize.many);
      expect(
        controller.buildDance().formation,
        const Formation(FormationShape.longways),
      );
    });

    test('a set size moves the shape with it, and a duple minor keeps its '
        'minor set', () async {
      final controller = await open(const Formation(FormationShape.dupleMinor));
      controller.setSetSize(EcdSetSize.of(8));
      expect(controller.formationShape, FormationShape.longways);
      final saved = controller.buildDance().formation;
      expect(saved.fields.setSize, EcdSetSize.of(8));
      expect(saved.fields.minorSet, EcdMinorSet.two);

      controller.setSetSize(EcdSetSize.many);
      expect(
        controller.buildDance().formation,
        const Formation(FormationShape.dupleMinor),
      );
    });

    test('a numbered set made one for as many as will is not made a duple '
        'minor', () async {
      final controller = await open(
        const Formation(FormationShape.fourCoupleLongways),
      );
      controller.setSetSize(EcdSetSize.many);
      expect(
        controller.buildDance().formation,
        const Formation(FormationShape.longways),
      );
    });

    test('choosing couples turns Starts improper on, and unchoosing the last '
        'turns it off', () async {
      final controller = await open(
        const Formation(FormationShape.threeCoupleLongways),
      );
      controller.setSetFields(
        controller.setFields.copyWith(improperCouples: const [2]),
      );
      expect(controller.improper, isTrue);
      expect(controller.buildDance().formation.fields.improperCouples, [2]);
      controller.setSetFields(
        controller.setFields.copyWith(improperCouples: const []),
      );
      expect(controller.improper, isFalse);
      expect(
        controller.buildDance().formation,
        const Formation(FormationShape.threeCoupleLongways),
      );
    });

    test('turning Starts improper off keeps the rest of the set', () async {
      final controller = await open(
        EcdFormationFields(
          shape: EcdSetShape.longways,
          setSize: EcdSetSize.of(8),
          improperCouples: const [1, 3],
        ).toFormation(),
      );
      controller.setImproper(false);
      final off = controller.buildDance().formation;
      expect(off.improper, isFalse);
      expect(off.fields.setSize, EcdSetSize.of(8));
      controller.setImproper(true);
      expect(controller.buildDance().formation.fields.improperCouples, [1, 3]);
    });

    test('the Becket field and the words in the detail are one', () async {
      final controller = await open(
        const Formation(FormationShape.fourCoupleLongways, detail: 'a note'),
      );
      controller.setSetFields(
        controller.setFields.copyWith(becket: () => EcdBecket.counterclockwise),
      );
      expect(controller.formationDetailController.text, 'Becket CCW; a note');
      expect(
        controller.buildDance().formation,
        fourBecket.toFormation(detail: 'a note'),
      );

      // Passing through other words on the way loses nothing.
      controller.formationDetailController.text = 'Becket CC; a note';
      expect(controller.setFields.becket, isNull);
      expect(controller.formationShape, FormationShape.fourCoupleLongways);
      controller.formationDetailController.text = 'Becket; a note';
      expect(controller.setFields.becket, EcdBecket.clockwise);
      expect(controller.setFields.setSize, EcdSetSize.of(4));

      controller.setSetFields(
        controller.setFields.copyWith(becket: () => null),
      );
      expect(controller.formationDetailController.text, 'a note');
      expect(
        controller.buildDance().formation,
        const Formation(FormationShape.fourCoupleLongways, detail: 'a note'),
      );
    });

    test(
      'a circle of trios is stored as other and shown as a circle',
      () async {
        final controller = await open(const Formation(FormationShape.circle));
        controller.setSetFields(
          controller.setFields.copyWith(unit: EcdSetUnit.trio),
        );
        expect(controller.formationChoice, FormationShape.circle);
        final saved = controller.buildDance().formation;
        expect(saved.shape, FormationShape.other);
        expect(saved.ecdFields!.unit, EcdSetUnit.trio);
        expect(saved.ecdFields!.shape, EcdSetShape.circle);
      },
    );

    test('a finishing order is saved, and only a whole one', () async {
      final controller = await open(
        const Formation(FormationShape.fourCoupleLongways),
      );
      controller.finishingOrderController.text = '314';
      expect(controller.buildDance().formation.ecdFields, isNull);
      controller.finishingOrderController.text = '3142';
      expect(controller.buildDance().formation.fields.permutation, '3142');
      controller.finishingOrderController.text = '';
      expect(controller.buildDance().formation.ecdFields, isNull);
    });

    test('Undo and a restored draft bring the set back', () async {
      final controller = await open(fourBecket.toFormation());
      controller.finishingOrderController.text = '3142';
      controller.setSetFields(
        controller.setFields.copyWith(improperCouples: const [2]),
      );
      final before = controller.buildDance().formation;
      expect(before.fields.permutation, '3142');
      final draft = decodeDraft(encodeDraft(controller.captureSnapshot()));

      controller.setFormationShape(FormationShape.square);
      expect(controller.buildDance().formation.ecdFields, isNull);
      expect(controller.finishingOrderController.text, isEmpty);
      controller.undo();
      expect(controller.buildDance().formation, before);

      controller.setFormationShape(FormationShape.square);
      controller.applySnapshot(draft);
      expect(controller.buildDance().formation, before);
    });

    test('picking another formation and then the first starts over', () async {
      final controller = await open(
        EcdFormationFields(
          shape: EcdSetShape.longways,
          setSize: EcdSetSize.of(8),
          improperCouples: const [1, 3],
        ).toFormation(),
      );
      final shape = controller.formationChoice;
      controller.setFormationShape(FormationShape.square);
      controller.setFormationShape(shape);
      expect(controller.buildDance().formation.ecdFields, isNull);
    });

    test('a Becket whose words go just before a change of type is the plain '
        'set by then', () async {
      final controller = await open(
        fourBecket
            .copyWith(improperCouples: const [2])
            .toFormation(detail: 'a note'),
      );
      expect(controller.formationShape, FormationShape.longways);
      controller.formationDetailController.text = 'a note';
      final before = controller.buildDance().formation;
      expect(before.shape, FormationShape.fourCoupleLongways);
      controller.setForm(DanceForm.contra);
      expect(
        controller.buildDance().formation.shape,
        FormationShape.quadruplet,
      );
      controller.setForm(DanceForm.ecd);
      expect(controller.buildDance().formation, before);
    });

    test('picking a formation takes the Becket with it', () async {
      final controller = await open(
        const Formation(FormationShape.dupleMinor, detail: 'a note'),
      );
      controller.setSetFields(
        controller.setFields.copyWith(becket: () => EcdBecket.clockwise),
      );
      expect(controller.formationDetailController.text, 'Becket; a note');
      controller.setFormationShape(FormationShape.dupleMinor);
      expect(controller.formationDetailController.text, 'a note');
      controller.setSetSize(EcdSetSize.of(8));
      expect(controller.setFields.becket, isNull);
    });

    test('a set that is plain again by the change of type maps as one that '
        'always was', () async {
      for (final (shape, contra) in [
        (FormationShape.dupleMinor, FormationShape.dupleProper),
        (FormationShape.fourCoupleLongways, FormationShape.quadruplet),
      ]) {
        final controller = await open(Formation(shape));
        controller.setSetFields(
          controller.setFields.copyWith(becket: () => EcdBecket.clockwise),
        );
        controller.formationDetailController.text = '';
        expect(controller.formationShape, shape);
        controller.setForm(DanceForm.contra);
        expect(controller.buildDance().formation.shape, contra);
      }
    });

    test('a finishing order does not pass to another set through a change of '
        'type', () async {
      final controller = await open(
        const Formation(FormationShape.fourCoupleLongways),
      );
      controller.finishingOrderController.text = '3142';
      controller.setForm(DanceForm.square);
      controller.setForm(DanceForm.ecd);
      expect(controller.formationShape, FormationShape.square);
      expect(controller.buildDance().formation.ecdFields, isNull);

      final kept = await open(
        const Formation(FormationShape.fourCoupleLongways),
      );
      kept.finishingOrderController.text = '3142';
      kept.setForm(DanceForm.contra);
      kept.setForm(DanceForm.ecd);
      expect(kept.buildDance().formation.fields.permutation, '3142');
    });

    test('a dance an older build made contra has its whole set back as '
        'English', () async {
      final set = EcdFormationFields(
        shape: EcdSetShape.longways,
        setSize: EcdSetSize.of(8),
        permutation: '3142',
      ).toFormation();
      final controller = await open(set, form: DanceForm.contra);
      controller.setForm(DanceForm.ecd);
      expect(controller.buildDance().formation, set);
    });

    test(
      'fields only a newer build reads survive a change of type and back',
      () async {
        const formation = Formation(
          FormationShape.circle,
          fieldsJson: '{"addedLater":1,"shape":"newer"}',
        );
        final controller = await open(formation);
        controller.setForm(DanceForm.contra);
        controller.setForm(DanceForm.ecd);
        expect(controller.buildDance().formation, formation);
      },
    );

    test(
      'a type that lacks the set starts it over, Becket words and all',
      () async {
        final controller = await open(
          const Formation(FormationShape.dupleMinor, detail: 'a note'),
        );
        controller.finishingOrderController.text = '21';
        controller.setSetFields(
          controller.setFields.copyWith(
            becket: () => EcdBecket.counterclockwise,
          ),
        );
        final before = controller.buildDance().formation;
        controller.setForm(DanceForm.square);
        expect(controller.formationDetailController.text, 'a note');
        controller.setForm(DanceForm.ecd);
        controller.setFormationShape(FormationShape.longways);
        expect(controller.setFields.becket, isNull);
        controller.undo();
        controller.undo();
        controller.undo();
        expect(controller.buildDance().formation, before);
      },
    );

    test('nor does the set come back by way of a third type', () async {
      final controller = await open(const Formation(FormationShape.dupleMinor));
      controller.finishingOrderController.text = '21';
      controller.setForm(DanceForm.square);
      controller.setForm(DanceForm.contra);
      controller.setForm(DanceForm.ecd);
      expect(controller.buildDance().formation.ecdFields, isNull);
    });

    test('the form is rebuilt when the detail goes back to what it was before '
        'the panel changed it', () async {
      final controller = await open(const Formation(FormationShape.longways));
      controller.formationDetailController.text = 'x';
      controller.onFormationDetailEdited();
      controller.setSetFields(
        controller.setFields.copyWith(becket: () => EcdBecket.clockwise),
      );
      var rebuilt = 0;
      controller.addListener(() => rebuilt++);
      controller.formationDetailController.text = 'x';
      controller.onFormationDetailEdited();
      expect(rebuilt, greaterThan(0));
    });

    test('the form is rebuilt as soon as the detail says Becket', () async {
      final controller = await open(const Formation(FormationShape.longways));
      controller.formationDetailController.text = 'Becke';
      controller.onFormationDetailEdited();
      var rebuilt = 0;
      controller.addListener(() => rebuilt++);
      controller.formationDetailController.text = 'Becket';
      controller.onFormationDetailEdited();
      expect(rebuilt, greaterThan(0));
    });

    test('is not offered where English does not have the shape', () async {
      final contraShaped = await open(
        const Formation(FormationShape.progressedImproper),
      );
      expect(contraShaped.offersSetFields, isFalse);
      final contra = await open(
        const Formation(FormationShape.longways),
        form: DanceForm.contra,
      );
      expect(contra.offersSetFields, isFalse);
    });

    test('is not offered over fields only a newer build reads, until the set '
        'is started over', () async {
      const formation = Formation(
        FormationShape.circle,
        fieldsJson: '{"addedLater":1,"shape":"newer"}',
      );
      final controller = await open(formation);
      expect(controller.offersSetFields, isFalse);
      expect(controller.formationChoice, FormationShape.circle);
      expect(controller.buildDance().formation, formation);
      controller.setFormationShape(FormationShape.square);
      expect(controller.offersSetFields, isTrue);
      controller.undo();
      expect(controller.offersSetFields, isFalse);
      expect(controller.buildDance().formation, formation);
    });

    test('changing the type to contra and back keeps the set', () async {
      final controller = await open(fourBecket.toFormation(detail: 'a note'));
      final before = controller.buildDance().formation;
      controller.setForm(DanceForm.contra);
      final contra = controller.buildDance().formation;
      expect(contra.shape, FormationShape.becketCcw);
      expect(contra.fieldsJson, isNull);
      controller.setForm(DanceForm.ecd);
      expect(controller.buildDance().formation, before);
    });
  });

  group('timing by dance form (ADR-006 §5.5)', () {
    Future<DanceEditorController> openEcd(
      CompendiumRepositories repos,
      List<Figure> figures,
    ) async {
      await repos.dances.create(
        Dance(
          id: 'd1',
          title: 'English',
          form: DanceForm.ecd,
          figures: figures,
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
        ),
      );
      final controller = DanceEditorController(
        repositories: repos,
        danceId: 'd1',
        dialects: DialectsByForm.all(Dialect.larksRobins),
        debounce: testDebounce,
      );
      await controller.load(
        dance: await repos.dances.getById('d1'),
        fieldDefs: const [],
      );
      return controller;
    }

    final spanned = Figure.sequence(
      figures: [
        Figure(move: 'ecd_lead', params: const {'beats': 4}),
        Figure(move: 'ecd_set', params: const {}),
      ],
      beats: 8,
    );

    test(
      'an English sequence keeps its span and its untimed step on save',
      () async {
        final repos = openTestRepositories();
        final controller = await openEcd(repos, [spanned]);
        addTearDown(controller.dispose);

        expect(controller.figureDrafts.single.sequenceSpanStated, isTrue);
        final saved = figuresOf(controller.buildDance()).single;
        expect(saved.beats, 8);
        expect(stepStatesTiming(saved.subFigures[1]), isFalse);
      },
    );

    test('changing the dance to contra counts its steps again, and Undo '
        'brings the span back', () async {
      final repos = openTestRepositories();
      final controller = await openEcd(repos, [spanned]);
      addTearDown(controller.dispose);

      controller.setForm(DanceForm.contra);
      final sequence = controller.figureDrafts.single;
      expect(sequence.sequenceSpanStated, isFalse);
      // The untimed step takes its move's default count (ecd_set: 4).
      expect(sequence.sequenceFigures![1].params['beats'], 4);
      expect(sequence.beats, 8);

      controller.undo();
      expect(controller.form, DanceForm.ecd);
      expect(controller.figureDrafts.single.sequenceSpanStated, isTrue);
      expect(
        controller.figureDrafts.single.sequenceFigures![1].untimed,
        isTrue,
      );
    });

    test(
      'steps that miss the span are warned about, with their figure',
      () async {
        final repos = openTestRepositories();
        final controller = await openEcd(repos, [
          Figure(move: 'ecd_honor', params: const {'beats': 4}),
          Figure.sequence(
            figures: [
              Figure(move: 'ecd_lead', params: const {'beats': 4}),
              Figure(move: 'ecd_set', params: const {'beats': 4}),
            ],
            beats: 12,
          ),
        ]);
        addTearDown(controller.dispose);

        final issue = controller.warnings.singleWhere(
          (w) => w.code == 'sequence_span_mismatch',
        );
        expect(issue.data['position'], 2);
        expect(issue.data['actual'], 8);
        expect(issue.data['expected'], 12);
      },
    );

    test("a square's sequence keeps its span, its mismatch is warned "
        'about, and contra counts its steps again (ADR-007 Q10)', () async {
      final repos = openTestRepositories();
      await repos.dances.create(
        Dance(
          id: 'sq',
          title: 'Square',
          form: DanceForm.square,
          freeForm: true,
          figures: [
            Figure.sequence(
              figures: [
                Figure(move: 'sq_forward_and_back', params: const {'beats': 8}),
                Figure(move: 'sq_swing'),
              ],
              beats: 8,
            ),
          ],
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
        ),
      );
      final controller = DanceEditorController(
        repositories: repos,
        danceId: 'sq',
        dialects: DialectsByForm.all(Dialect.larksRobins),
        debounce: testDebounce,
      );
      addTearDown(controller.dispose);
      await controller.load(
        dance: await repos.dances.getById('sq'),
        fieldDefs: const [],
      );

      expect(controller.figureDrafts.single.sequenceSpanStated, isTrue);
      final issue = controller.warnings.singleWhere(
        (w) => w.code == 'sequence_span_mismatch',
      );
      expect(issue.data['allTimed'], isFalse);
      final saved = figuresOf(controller.buildDance()).single;
      expect(saved.beats, 8);
      expect(stepStatesTiming(saved.subFigures[1]), isFalse);

      controller.setForm(DanceForm.contra);
      final sequence = controller.figureDrafts.single;
      expect(sequence.sequenceSpanStated, isFalse);
      // The untimed swing takes its move's default count.
      expect(sequence.sequenceFigures![1].untimed, isFalse);
      expect(
        controller.warnings.where((w) => w.code == 'sequence_span_mismatch'),
        isEmpty,
      );
    });

    group('a typed English sequence', () {
      List<Figure> typed(String line) => parseFreeTextFigureEntry(
        line,
        taxonomy: shippedTaxonomies.forForm(DanceForm.ecd),
      );

      test('with a count of its own keeps the steps the line gave none '
          'untimed under it, with no warning', () async {
        final repos = openTestRepositories();
        final controller = await openEcd(repos, const []);
        addTearDown(controller.dispose);
        final figures = typed(
          '1st corners set forward and turn single back to place (16)',
        );
        // A control: the parser reads a span over untimed steps.
        expect(figures.single.isSequence, isTrue);
        expect(figures.single.beats, 16);
        expect(figures.single.subFigures.any(stepStatesTiming), isFalse);

        controller.typeNewFigure(figures);

        final sequence = controller.figureDrafts.single;
        expect(sequence.sequenceSpanStated, isTrue);
        expect(sequence.beats, 16);
        expect(sequence.sequenceFigures!.every((s) => s.untimed), isTrue);
        expect(
          controller.warnings.where((w) => w.code == 'sequence_span_mismatch'),
          isEmpty,
        );
      });

      test('a reading takes the user\'s Move defaults, and an answer of theirs '
          'only what it says', () async {
        final repos = openTestRepositories();
        final controller = await openEcd(repos, const []);
        addTearDown(controller.dispose);
        controller.moveParamDefaults = const {
          'balance': {'formation': 'ring'},
        };
        final figure = Figure(move: 'balance', params: const {'beats': 4});
        Object? placed({required bool isAnswer}) {
          final draft = FigureDraft();
          controller.figureDrafts
            ..clear()
            ..add(draft);
          controller.replaceWithReadings({
            draft: LineReading(
              typed: 'zork',
              line: 'zork',
              figures: [figure],
              taught: isAnswer ? {0} : {},
              hasReason: false,
            ),
          });
          return controller.figureDrafts.single.params['formation'];
        }

        expect(placed(isAnswer: false), 'ring');
        expect(placed(isAnswer: true), isNull);
      });

      test('with no count counts its steps at the user\'s Move defaults '
          'too', () async {
        final repos = openTestRepositories();
        final controller = await openEcd(repos, const []);
        addTearDown(controller.dispose);
        final figures = typed(
          '1st corners set forward and turn single back to place',
        );
        final setMove = figures.single.subFigures.first.move;
        // A control: the line's first step is a set, at its default count.
        expect(setMove, 'ecd_set');
        controller.moveParamDefaults = const {
          'ecd_set': {'beats': 8},
        };

        controller.typeNewFigure(figures);

        final sequence = controller.figureDrafts.single;
        expect(sequence.sequenceSpanStated, isFalse);
        expect(sequence.sequenceFigures!.first.params['beats'], 8);
        expect(sequence.sequenceFigures!.any((s) => s.untimed), isFalse);
      });

      test('with no count counts its steps at their defaults', () async {
        final repos = openTestRepositories();
        final controller = await openEcd(repos, const []);
        addTearDown(controller.dispose);

        controller.typeNewFigure(
          typed('1st corners set forward and turn single back to place'),
        );

        final sequence = controller.figureDrafts.single;
        expect(sequence.sequenceSpanStated, isFalse);
        expect(sequence.sequenceFigures!.any((s) => s.untimed), isFalse);
        expect(
          sequence.beats,
          sequence.sequenceFigures!.fold(0, (sum, s) => sum + s.beats),
        );
        expect(
          controller.warnings.where((w) => w.code == 'sequence_span_mismatch'),
          isEmpty,
        );
      });
    });

    test(
      'figures of another form are warned about after the form changes',
      () async {
        final repos = openTestRepositories();
        // In a contra dance, English figures contra has a figure of its own
        // for are counted (ADR-010 §4.5, case 3); one it has none for is a
        // labelled borrowing, and is not (case 4).
        for (final shadowed in ['ecd_circle', 'ecd_mad_robin']) {
          expect(
            shippedCounterparts.isShadowed(shadowed, DanceForm.contra),
            isTrue,
            reason: shadowed,
          );
        }
        expect(
          shippedCounterparts.isLabelledBorrowing(
            'ecd_siding',
            DanceForm.contra,
          ),
          isTrue,
        );
        final controller = await openEcd(repos, [
          Figure(move: 'ecd_circle', params: const {'beats': 8}),
          Figure(move: 'ecd_mad_robin', params: const {'beats': 8}),
          Figure(move: 'ecd_siding', params: const {'beats': 8}),
          Figure(move: 'custom', params: const {'text': 'x', 'beats': 4}),
        ]);
        addTearDown(controller.dispose);
        expect(
          controller.warnings.where((w) => w.code == 'other_form_figures'),
          isEmpty,
        );

        controller.setForm(DanceForm.contra);
        final issue = controller.warnings.singleWhere(
          (w) => w.code == 'other_form_figures',
        );
        expect(issue.data, {
          'count': 2,
          'figureForm': 'ecd',
          'danceForm': 'contra',
        });

        // Squares have calls of their own (ADR-007 §5.1), so a contra move
        // in a square dance is another form's, as it is in an ECD dance, and
        // since squares joined borrowing it is warned of by the same rule
        // (ADR-010 §4.5, §9; an agent's call on #2903): counted when squares
        // have a call of their own for it (a promenade, case 3), labelled
        // when they have none (a mad robin, case 4). The dance is first
        // saved as English, so each contra move is one no twin maps fully,
        // which the save would upgrade (ADR-010 §4.6).
        final shadowedMove = Figure(
          move: 'promenade',
          params: const {'beats': 8},
        );
        final labelledMove = Figure(
          move: 'mad_robin',
          params: const {'beats': 8},
        );
        for (final move in [shadowedMove, labelledMove]) {
          expect(
            shippedCounterparts.fullTwin(move, DanceForm.ecd),
            isNull,
            reason: move.move,
          );
        }
        expect(
          shippedCounterparts.isShadowed('promenade', DanceForm.square),
          isTrue,
        );
        expect(
          shippedCounterparts.isLabelledBorrowing(
            'mad_robin',
            DanceForm.square,
          ),
          isTrue,
        );
        final square = await openEcd(openTestRepositories(), [
          shadowedMove,
          labelledMove,
          Figure(move: 'sq_swing', params: const {'beats': 8}),
        ]);
        addTearDown(square.dispose);
        square.setForm(DanceForm.square);
        expect(
          square.warnings
              .singleWhere((w) => w.code == 'other_form_figures')
              .data,
          {'count': 1, 'figureForm': 'contra', 'danceForm': 'square'},
        );

        // A stand still, a placeholder some callers saved as starting figures,
        // is not counted in a square dance until squares have a placeholder of
        // their own.
        final squareTemplate = await openEcd(openTestRepositories(), [
          Figure(move: 'stand_still', params: const {'beats': 8}),
          Figure(move: 'sq_swing', params: const {'beats': 8}),
        ]);
        addTearDown(squareTemplate.dispose);
        squareTemplate.setForm(DanceForm.square);
        expect(
          squareTemplate.warnings.where((w) => w.code == 'other_form_figures'),
          isEmpty,
        );

        // An English figure squares have a call of their own for, in a square
        // dance, is counted too.
        expect(
          shippedCounterparts.isShadowed('ecd_lead', DanceForm.square),
          isTrue,
        );
        final squareEcd = await openEcd(openTestRepositories(), [
          Figure(move: 'ecd_lead', params: const {'beats': 4}),
        ]);
        addTearDown(squareEcd.dispose);
        squareEcd.setForm(DanceForm.square);
        expect(
          squareEcd.warnings
              .singleWhere((w) => w.code == 'other_form_figures')
              .data,
          {'count': 1, 'figureForm': 'ecd', 'danceForm': 'square'},
        );
      },
    );

    group('in an English dance (ADR-010 §4.5)', () {
      int? counted(DanceEditorController controller) =>
          controller.warnings
                  .where((w) => w.code == 'other_form_figures')
                  .singleOrNull
                  ?.data['count']
              as int?;

      test("the warning counts a figure's length in the dance's bars, as a "
          'save does (ADR-010 §4.6)', () async {
        final repos = openTestRepositories();
        // A contra hey for three (16 beats, eight bars) is 96 beats in a bar
        // of 12, more than a count can hold, so a save keeps it borrowed;
        // a step of a sequence with no count of its own shares the span and
        // becomes its twin whatever the bar.
        final hey = Figure(move: 'hey_for_three', params: const {});
        expect(
          shippedCounterparts.fullTwin(hey, DanceForm.ecd),
          isNotNull,
          reason: 'control: in the bar of two a twin maps it',
        );
        expect(
          shippedCounterparts.fullTwin(hey, DanceForm.ecd, beatsPerBar: 12),
          isNull,
          reason: 'control: in a bar of 12 none does',
        );
        Future<DanceEditorController> open(
          String id,
          List<Figure> figures, {
          String meter = '',
        }) async {
          await repos.dances.create(
            Dance(
              id: id,
              title: 'English',
              form: DanceForm.ecd,
              meter: meter,
              beatsPerBar: meter.isEmpty ? 12 : null,
              figures: figures,
              createdAt: DateTime.utc(2026),
              updatedAt: DateTime.utc(2026),
            ),
            upgradeBorrowedTwins: false,
          );
          final controller = DanceEditorController(
            repositories: repos,
            danceId: id,
            dialects: DialectsByForm.all(Dialect.larksRobins),
            debounce: testDebounce,
          );
          await controller.load(
            dance: await repos.dances.getById(id),
            fieldDefs: const [],
          );
          addTearDown(controller.dispose);
          return controller;
        }

        final kept = await open('kept', [hey]);
        // The meter alone sets the bar too: 11/8 is counted in 11, and eight
        // bars of it (88 beats) are more than a count holds.
        final byMeter = await open('byMeter', [hey], meter: '11/8');
        expect(
          byMeter.warnings
              .singleWhere((w) => w.code == 'other_form_figures')
              .data,
          containsPair('count', 1),
        );
        expect(
          kept.warnings.singleWhere((w) => w.code == 'other_form_figures').data,
          containsPair('count', 1),
        );

        final stepped = await open('stepped', [
          Figure.sequence(
            figures: [
              hey,
              Figure(move: 'ecd_set', params: const {'beats': 12}),
            ],
            beats: 24,
          ),
        ]);
        expect(
          stepped.warnings.where((w) => w.code == 'other_form_figures'),
          isEmpty,
        );
      });

      test('a borrowed figure English has no counterpart for is not '
          'counted (case 4)', () async {
        expect(
          shippedCounterparts.isLabelledBorrowing(
            'give_and_take',
            DanceForm.ecd,
          ),
          isTrue,
        );
        final controller = await openEcd(openTestRepositories(), [
          Figure(move: 'give_and_take', params: const {'beats': 8}),
        ]);
        addTearDown(controller.dispose);
        expect(counted(controller), isNull);
      });

      test('a shadowed figure no twin maps is counted (case 3), but not one a '
          'twin maps fully, which saving upgrades (case 2)', () async {
        final madRobin = Figure(move: 'mad_robin', params: const {'beats': 8});
        final circle = Figure(
          move: 'circle',
          params: const {'direction': 'left', 'beats': 8},
        );
        // Positive controls: the mad robin is shadowed (ECD's own) with no
        // twin; the circle has ECD's circle as a twin that maps it fully.
        expect(
          shippedCounterparts.isShadowed('mad_robin', DanceForm.ecd),
          isTrue,
        );
        expect(shippedCounterparts.fullTwin(madRobin, DanceForm.ecd), isNull);
        expect(
          shippedCounterparts.fullTwin(circle, DanceForm.ecd)?.move,
          'ecd_circle',
        );

        final controller = await openEcd(openTestRepositories(), [
          madRobin,
          Figure(move: 'give_and_take', params: const {'beats': 8}),
        ]);
        addTearDown(controller.dispose);
        expect(counted(controller), 1);

        // A save would upgrade the circle (ADR-010 §4.6), so the dance is
        // written as a peer's would be, keeping its bytes, and the editor
        // is shown to hold the contra circle.
        Future<DanceEditorController> openSynced(List<Figure> figures) async {
          final repos = openTestRepositories();
          await repos.dances.writeFromSync(
            Dance(
              id: 'd1',
              title: 'English',
              form: DanceForm.ecd,
              figures: figures,
              createdAt: DateTime.utc(2026),
              updatedAt: DateTime.utc(2026),
            ),
          );
          final controller = DanceEditorController(
            repositories: repos,
            danceId: 'd1',
            dialects: DialectsByForm.all(Dialect.larksRobins),
            debounce: testDebounce,
          );
          await controller.load(
            dance: await repos.dances.getById('d1'),
            fieldDefs: const [],
          );
          return controller;
        }

        final withTwin = await openSynced([circle]);
        addTearDown(withTwin.dispose);
        expect(withTwin.builtFigures.single.move, 'circle');
        expect(counted(withTwin), isNull);
        // Beside a case 3 figure, only that one is counted.
        final both = await openSynced([circle, madRobin]);
        addTearDown(both.dispose);
        expect(both.builtFigures.map((f) => f.move), ['circle', 'mad_robin']);
        expect(counted(both), 1);
      });

      test(
        'a square call English has a figure of its own for is counted, '
        'and named when most frequent, like any (case 3); one it has '
        'none for is labelled instead (case 4; ADR-010 §9, the flip)',
        () async {
          expect(
            shippedCounterparts.isShadowed('sq_swing', DanceForm.ecd),
            isTrue,
          );
          expect(
            shippedCounterparts.isLabelledBorrowing(
              'sq_grand_square',
              DanceForm.ecd,
            ),
            isTrue,
          );
          final controller = await openEcd(openTestRepositories(), [
            Figure(move: 'sq_swing', params: const {'beats': 8}),
            Figure(move: 'sq_swing', params: const {'beats': 8}),
            Figure(move: 'sq_grand_square', params: const {'beats': 16}),
            Figure(move: 'mad_robin', params: const {'beats': 8}),
          ]);
          addTearDown(controller.dispose);
          expect(
            controller.warnings
                .singleWhere((w) => w.code == 'other_form_figures')
                .data,
            {'count': 2, 'figureForm': 'square', 'danceForm': 'ecd'},
          );
          // With only the square call English has none of, nothing is warned.
          final labelled = await openEcd(openTestRepositories(), [
            Figure(move: 'sq_grand_square', params: const {'beats': 16}),
          ]);
          addTearDown(labelled.dispose);
          expect(
            labelled.warnings.where((w) => w.code == 'other_form_figures'),
            isEmpty,
          );
        },
      );
    });

    test(
      'a square dance warns of a figure across a phrase (ADR-007 §5.3)',
      () async {
        final controller = await openEcd(openTestRepositories(), [
          Figure(move: 'ecd_honor', params: const {'beats': 12}),
          Figure(move: 'ecd_lead', params: const {'beats': 8}),
        ]);
        addTearDown(controller.dispose);
        bool crosses() =>
            controller.warnings.any((w) => w.code == figureCrossesPhraseCode);
        expect(crosses(), isFalse);

        controller.setForm(DanceForm.square);
        expect(
          controller.warnings
              .singleWhere((w) => w.code == figureCrossesPhraseCode)
              .data,
          {'position': 2, 'label': 'A1'},
        );

        controller.setForm(DanceForm.contra);
        expect(crosses(), isFalse);
      },
    );

    test('ungrouping a spanned sequence times its untimed steps', () async {
      final repos = openTestRepositories();
      final controller = await openEcd(repos, [spanned]);
      addTearDown(controller.dispose);

      controller.ungroupContainer(controller.figureDrafts.single);
      expect(controller.figureDrafts, hasLength(2));
      expect(controller.figureDrafts[1].untimed, isFalse);
      expect(figuresOf(controller.buildDance())[1].beats, 4);
    });
    group("ungrouping keeps where an English group ended (#2875)", () {
      final cast = Figure(
        move: 'ecd_cast',
        params: const {
          'who': ['ones'],
          'direction': 'down',
          'beats': 4,
        },
      );
      final lead = Figure(
        move: 'ecd_lead',
        params: const {
          'who': ['twos'],
          'where': 'up',
          'beats': 4,
        },
      );
      Figure meanwhile(List<Figure> sides, Map<String, Object?> extra) =>
          Figure.meanwhile(figures: sides, beats: 4, extraParams: extra);

      test('a meanwhile gives its destination to its last step', () async {
        final controller = await openEcd(openTestRepositories(), [
          meanwhile(
            [cast, lead],
            const {
              'destination': 'custom',
              ecdDestinationTextParam: 'the middle',
            },
          ),
        ]);
        addTearDown(controller.dispose);

        controller.ungroupContainer(controller.figureDrafts.single);
        final [first, last] = figuresOf(controller.buildDance());
        expect(first.params.containsKey('destination'), isFalse);
        expect(last.params['destination'], 'custom');
        expect(last.params[ecdDestinationTextParam], 'the middle');

        controller.undo();
        final group = figuresOf(controller.buildDance()).single;
        expect(containerDestinationOf(group), 'custom');
        expect(
          group.subFigures.last.params.containsKey('destination'),
          isFalse,
        );
      });

      test("a modifier gives it to its core", () async {
        final controller = await openEcd(openTestRepositories(), [
          Figure.modifier(
            figures: [
              cast,
              Figure(move: 'ecd_bend_line', params: const {}),
            ],
            beats: 4,
            extraParams: const {'destination': 'lineOfFour'},
          ),
        ]);
        addTearDown(controller.dispose);

        controller.ungroupContainer(controller.figureDrafts.single);
        final [core, bend] = figuresOf(controller.buildDance());
        expect(core.params['destination'], 'lineOfFour');
        expect(bend.params.containsKey('destination'), isFalse);
      });

      test(
        'a step with its own destination, or none to take, keeps its own',
        () async {
          final controller = await openEcd(openTestRepositories(), [
            meanwhile(
              [
                cast,
                Figure(
                  move: 'ecd_lead',
                  params: const {
                    'who': ['twos'],
                    'where': 'up',
                    'destination': 'place',
                    'beats': 4,
                  },
                ),
              ],
              const {'destination': 'allImproper'},
            ),
            meanwhile(
              [
                cast,
                Figure(
                  move: 'ecd_set',
                  params: const {
                    'who': ['twos'],
                    'beats': 4,
                  },
                ),
              ],
              const {'destination': 'allImproper'},
            ),
          ]);
          addTearDown(controller.dispose);

          controller.ungroupContainer(controller.figureDrafts.last);
          controller.ungroupContainer(controller.figureDrafts.first);
          final figures = figuresOf(controller.buildDance());
          expect(figures[1].params['destination'], 'place');
          expect(figures[3].params.containsKey('destination'), isFalse);
        },
      );

      test('a collapsed meanwhile gives it to the side left', () async {
        final controller = await openEcd(openTestRepositories(), [
          meanwhile([cast, lead], const {'destination': 'allImproper'}),
        ]);
        addTearDown(controller.dispose);

        final group = controller.figureDrafts.single;
        controller.collapseMeanwhileGroup(
          group,
          group.containerChildren!.first,
        );
        expect(
          figuresOf(controller.buildDance()).single.params['destination'],
          'allImproper',
        );
      });
    });
  });

  // The maintainer's decision, 13 December 2026 (#2903): a change of Type
  // from contra to English converts the count of each contra figure with an
  // English twin into the new dance's bars (ADR-010 §9 step 5).
  group('a change of Type from contra to English counts twins in its bars '
      '(#2903)', () {
    Future<DanceEditorController> openContra(
      CompendiumRepositories repos, {
      String meter = '',
      List<Figure>? figures,
      DialectsByForm? dialects,
      String phraseStructure = '',
    }) async {
      await repos.dances.create(
        Dance(
          id: 'd1',
          title: 'Picked in Contra',
          form: DanceForm.contra,
          formation: const Formation(FormationShape.dupleImproper),
          meter: meter,
          phraseStructure: phraseStructure,
          figures:
              figures ??
              [
                Figure(move: 'pass_through', params: const {'beats': 2}),
                // No twin in English: its count stays in beats.
                Figure(move: 'mad_robin', params: const {'beats': 8}),
                Figure.sequence(
                  figures: [
                    Figure(move: 'pass_through', params: const {'beats': 2}),
                    Figure(move: 'circle', params: const {'beats': 8}),
                  ],
                  beats: 10,
                ),
              ],
          createdAt: now,
          updatedAt: now,
        ),
      );
      final controller = DanceEditorController(
        repositories: repos,
        danceId: 'd1',
        dialects: dialects ?? DialectsByForm.all(Dialect.larksRobins),
        debounce: testDebounce,
      );
      await controller.load(
        dance: await repos.dances.getById('d1'),
        fieldDefs: const [],
      );
      addTearDown(controller.dispose);
      return controller;
    }

    // Each row's count, and a sequence's steps' after it.
    List<Object?> counts(DanceEditorController controller) => [
      for (final d in controller.figureDrafts) ...[
        d.beats,
        if (d.sequenceFigures case final steps?)
          [for (final step in steps) step.beats],
      ],
    ];

    void typeMeter(DanceEditorController controller, String meter) {
      controller.meterController.text = meter;
      controller.onMeterChanged();
    }

    test('a pass through picked in contra is 3 beats once the dance is '
        'English in 3/4, and saves as a 3-beat English pass through; one '
        'Undo takes the change back', () async {
      final repos = openTestRepositories();
      final controller = await openContra(repos);
      // A Meter typed while the dance is contra counts no bars yet.
      typeMeter(controller, '3/4');
      expect(counts(controller), [
        2,
        8,
        10,
        [2, 8],
      ]);

      controller.setForm(DanceForm.ecd);
      expect(controller.phraseController.text, '4*8*3');
      expect(counts(controller), [
        3,
        8,
        15,
        [3, 12],
      ]);
      expect(
        controller.warnings.map((w) => w.code),
        isNot(contains('sequence_span_mismatch')),
      );

      await repos.dances.update(controller.buildDance());
      final saved = (await repos.dances.getById('d1'))!;
      final figures = (saved.figuresSource as DecodedFigures).figures;
      expect(
        [for (final f in figures) (f.move, f.params['beats'])],
        [('ecd_pass_through', 3), ('mad_robin', 8), (sequenceMove, 15)],
      );
      expect(
        [for (final f in figures.last.subFigures) (f.move, f.params['beats'])],
        [('ecd_pass_through', 3), ('ecd_circle', 12)],
      );

      controller.undo();
      expect(controller.form, DanceForm.contra);
      expect(counts(controller), [
        2,
        8,
        10,
        [2, 8],
      ]);
    });

    test('a dance stored as contra in 3/4 is converted the same way', () async {
      final repos = openTestRepositories();
      final controller = await openContra(repos, meter: '3/4');
      controller.setForm(DanceForm.ecd);
      expect(counts(controller), [
        3,
        8,
        15,
        [3, 12],
      ]);
    });

    test('in a bar of two no count changes', () async {
      final repos = openTestRepositories();
      final controller = await openContra(repos);
      typeMeter(controller, '2/2');
      controller.setForm(DanceForm.ecd);
      expect(counts(controller), [
        2,
        8,
        10,
        [2, 8],
      ]);
    });

    test('only a change from contra converts: by way of a square, '
        'nothing is, and a later change from contra still converts', () async {
      final repos = openTestRepositories();
      final controller = await openContra(repos, meter: '3/4');
      controller.setForm(DanceForm.square);
      controller.setForm(DanceForm.ecd);
      expect(controller.phraseController.text, '4*8*3');
      expect(counts(controller), [
        2,
        8,
        10,
        [2, 8],
      ]);
      controller.setForm(DanceForm.contra);
      controller.setForm(DanceForm.ecd);
      expect(counts(controller), [
        3,
        8,
        15,
        [3, 12],
      ]);
    });

    test('a restored draft takes from its form whether its counts are in '
        'English bars', () async {
      final english = [
        3,
        8,
        15,
        [3, 12],
      ];
      // Made English, then the app closed: the draft is English.
      final first = await openContra(openTestRepositories(), meter: '3/4');
      first.setForm(DanceForm.ecd);
      final englishDraft = first.captureSnapshot();
      // A draft of the dance still contra.
      final contraDraft = (await openContra(
        openTestRepositories(),
        meter: '3/4',
      )).captureSnapshot();

      final restoredEnglish = await openContra(
        openTestRepositories(),
        meter: '3/4',
      );
      restoredEnglish.applyRestoredDraft(englishDraft);
      expect(counts(restoredEnglish), english);
      restoredEnglish.setForm(DanceForm.contra);
      restoredEnglish.setForm(DanceForm.ecd);
      expect(counts(restoredEnglish), english);

      final restoredContra = await openContra(
        openTestRepositories(),
        meter: '3/4',
      );
      restoredContra.applyRestoredDraft(contraDraft);
      expect(restoredContra.form, DanceForm.contra);
      restoredContra.setForm(DanceForm.ecd);
      expect(counts(restoredContra), english);
    });

    test('the counts are converted once: back to contra they stay in '
        'English bars, and English again converts none', () async {
      final repos = openTestRepositories();
      final controller = await openContra(repos, meter: '3/4');
      final english = [
        3,
        8,
        15,
        [3, 12],
      ];
      controller.setForm(DanceForm.ecd);
      expect(counts(controller), english);
      controller.setForm(DanceForm.contra);
      expect(counts(controller), english);
      controller.setForm(DanceForm.ecd);
      expect(counts(controller), english);
    });

    test('made English with no Meter, then given 3/4, a change of Type to '
        'contra and back keeps the counts the Meter gave', () async {
      final repos = openTestRepositories();
      final controller = await openContra(
        repos,
        figures: [
          Figure(move: 'circle', params: const {'beats': 8}),
        ],
      );
      controller.setForm(DanceForm.ecd);
      typeMeter(controller, '3/4');
      expect(controller.figureDrafts.single.beats, 12);
      controller.setForm(DanceForm.contra);
      controller.setForm(DanceForm.ecd);
      expect(controller.figureDrafts.single.beats, 12);
    });

    test('an Undo of the change of Type that converted arms the conversion '
        'again, and a Redo disarms it', () async {
      final repos = openTestRepositories();
      final controller = await openContra(repos, meter: '3/4');
      final english = [
        3,
        8,
        15,
        [3, 12],
      ];
      final contra = [
        2,
        8,
        10,
        [2, 8],
      ];
      controller.setForm(DanceForm.ecd);
      controller.undo();
      expect(controller.form, DanceForm.contra);
      expect(counts(controller), contra);
      controller.setForm(DanceForm.ecd);
      expect(counts(controller), english);

      controller.undo();
      controller.redo();
      expect(controller.form, DanceForm.ecd);
      controller.setForm(DanceForm.contra);
      controller.setForm(DanceForm.ecd);
      expect(counts(controller), english);
    });

    test('a dance opened English, made contra and English again, converts '
        'nothing', () async {
      final repos = openTestRepositories();
      await repos.dances.create(
        Dance(
          id: 'e1',
          title: 'Opened English',
          form: DanceForm.ecd,
          formation: const Formation(FormationShape.dupleMinor),
          meter: '3/4',
          figures: [
            Figure(move: 'pass_through', params: const {'beats': 2}),
          ],
          createdAt: now,
          updatedAt: now,
        ),
        upgradeBorrowedTwins: false,
      );
      final controller = DanceEditorController(
        repositories: repos,
        danceId: 'e1',
        dialects: DialectsByForm.all(Dialect.larksRobins),
        debounce: testDebounce,
      );
      await controller.load(
        dance: await repos.dances.getById('e1'),
        fieldDefs: const [],
      );
      addTearDown(controller.dispose);
      controller.setForm(DanceForm.contra);
      controller.setForm(DanceForm.ecd);
      expect(controller.figureDrafts.single.beats, 2);
    });

    test('a merge of people keeps each undo step\'s state of the '
        'conversion', () async {
      final repos = openTestRepositories();
      final controller = await openContra(repos, meter: '3/4');
      final english = [
        3,
        8,
        15,
        [3, 12],
      ];
      controller.setForm(DanceForm.ecd);
      // Contra again, with the counts in English bars already.
      controller.setForm(DanceForm.contra);
      final replacement = controller.replaceAuthors({'p-old'}, 'p-new');
      controller.undo();
      controller.redo();
      expect(controller.form, DanceForm.contra);
      controller.setForm(DanceForm.ecd);
      expect(counts(controller), english);
      // With the merge undone, the same step as it was.
      controller.restoreAuthors(replacement);
      controller.undo();
      expect(controller.form, DanceForm.contra);
      controller.setForm(DanceForm.ecd);
      expect(counts(controller), english);
    });

    test('a later param edit keeps a converted count in the dance\'s bars '
        'rather than setting it back to its contra usual count', () async {
      final repos = openTestRepositories();
      final controller = await openContra(
        repos,
        meter: '3/4',
        figures: const [],
      );
      // Picked in this edit, so its count is the move's usual one, not the
      // caller's.
      final swing = FigureDraft(move: 'swing', params: {'beats': 8});
      controller.figureDrafts
        ..clear()
        ..add(swing);
      expect(swing.beatsTouched, isFalse);
      controller.setForm(DanceForm.ecd);
      expect(swing.params['beats'], 12);
      swing.move = applyParamChange(
        controller.figureTaxonomy,
        move: swing.move!,
        params: swing.params,
        key: 'prefix',
        value: 'balance',
        beatsTouched: swing.beatsTouched,
        aggressiveBeats: false,
      );
      expect(swing.params['beats'], 12);
      expect(swing.beatsTouched, isTrue);
    });

    test('a count its conversion would take past a count\'s bound is left '
        'as it is', () async {
      final repos = openTestRepositories();
      final controller = await openContra(
        repos,
        meter: '3/4',
        figures: [
          Figure(move: 'circle', params: const {'beats': 48}),
          Figure.meanwhile(
            figures: [
              Figure(move: 'circle', params: const {'beats': 8}),
              Figure(move: 'star', params: const {'beats': 8}),
            ],
            beats: 48,
          ),
        ],
      );
      controller.setForm(DanceForm.ecd);
      expect(controller.figureDrafts.first.beats, 48);
      final group = controller.figureDrafts.last;
      expect(
        [group.beats, for (final side in group.containerChildren!) side.beats],
        [48, 12, 12],
      );
    });

    test('a meanwhile\'s and a modifier\'s count follows the figures in it, '
        'or is converted with them when it is the group\'s own', () async {
      final repos = openTestRepositories();
      final controller = await openContra(
        repos,
        meter: '3/4',
        figures: [
          // Following its sides: the longest, 8.
          Figure.meanwhile(
            figures: [
              Figure(move: 'circle', params: const {'beats': 8}),
              Figure(move: 'mad_robin', params: const {'beats': 8}),
            ],
            beats: 8,
          ),
          // A count of its own.
          Figure.meanwhile(
            figures: [
              Figure(move: 'circle', params: const {'beats': 8}),
              Figure(move: 'star', params: const {'beats': 8}),
            ],
            beats: 16,
          ),
          // Following its core.
          Figure.modifier(
            figures: [
              Figure(move: 'circle', params: const {'beats': 8}),
              Figure(move: 'balance', params: const {'beats': 4}),
            ],
            beats: 8,
          ),
          Figure.modifier(
            figures: [
              Figure(move: 'circle', params: const {'beats': 8}),
              Figure(move: 'balance', params: const {'beats': 4}),
            ],
            beats: 16,
          ),
          // Nothing in it is converted: its own count is kept.
          Figure.meanwhile(
            figures: [
              Figure(move: 'mad_robin', params: const {'beats': 8}),
              Figure(move: 'mad_robin', params: const {'beats': 8}),
            ],
            beats: 16,
          ),
        ],
      );
      List<Object?> groups() => [
        for (final d in controller.figureDrafts)
          [d.beats, for (final c in d.containerChildren!) c.beats],
      ];
      final contra = [
        [8, 8, 8],
        [16, 8, 8],
        [8, 8, 4],
        [16, 8, 4],
        [16, 8, 8],
      ];
      expect(groups(), contra);
      controller.setForm(DanceForm.ecd);
      expect(groups(), [
        [12, 12, 8],
        [24, 12, 12],
        [12, 12, 6],
        [24, 12, 6],
        [16, 8, 8],
      ]);
    });

    test('a contra figure a twin does not map fully keeps its count', () async {
      final repos = openTestRepositories();
      final controller = await openContra(
        repos,
        meter: '3/4',
        figures: [
          // The guiding dancer stays put: no English roll away says that.
          Figure(
            move: 'roll_away',
            params: const {'halfSashay': false, 'beats': 4},
          ),
          Figure(move: 'roll_away', params: const {'beats': 4}),
        ],
      );
      expect(
        shippedCounterparts.twinIn('roll_away', DanceForm.ecd),
        isNotNull,
        reason: 'control: the move has a twin',
      );
      controller.setForm(DanceForm.ecd);
      expect([for (final d in controller.figureDrafts) d.beats], [4, 6]);
    });

    // The other path, which needed no change: a Meter typed once the dance
    // is English keeps every count's bars, borrowed contra figures' too
    // ([DanceEditorController.onMeterChanged]).
    test('made English first and given the Meter after, the counts keep '
        'their bars as before', () async {
      final repos = openTestRepositories();
      final controller = await openContra(repos);
      controller.setForm(DanceForm.ecd);
      expect(counts(controller), [
        2,
        8,
        10,
        [2, 8],
      ]);
      typeMeter(controller, '3/4');
      expect(counts(controller), [
        3,
        12,
        15,
        [3, 12],
      ]);
    });
  });
}
