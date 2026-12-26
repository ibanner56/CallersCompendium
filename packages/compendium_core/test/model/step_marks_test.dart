import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:test/test.dart';

import '../figure_lines_support.dart';

/// A step left out of its dance's count, and a phrase label its author gave it
/// (ADR-014 §5 and §6).
void main() {
  final stamp = DateTime.utc(2026);

  Figure step(
    int beats, {
    String move = 'circle',
    String? label,
    bool uncounted = false,
    Map<String, Object?> params = const {},
  }) => testFigure(
    move: move,
    params: {
      ...params,
      'beats': beats,
      if (uncounted) uncountedParam: true,
      phraseLabelParam: ?label,
    },
  );

  Dance dance(
    List<Figure> figures, {
    DanceForm form = DanceForm.contra,
    bool? freeForm,
  }) => Dance(
    id: 'd1',
    title: 'The Paper Lantern',
    form: form,
    figures: figures,
    freeForm: freeForm,
    createdAt: stamp,
    updatedAt: stamp,
  );

  List<String> labels(
    List<Figure> figures, {
    PhraseStructure structure = PhraseStructure.standard,
  }) => [for (final sf in deriveSections(figures, structure)) sf.label];

  List<int> starts(
    List<Figure> figures, {
    PhraseStructure structure = PhraseStructure.standard,
  }) => [for (final sf in deriveSections(figures, structure)) sf.startBeat];

  group("an author's label (§6)", () {
    test('that names a phrase moves the place to its start (rule 1)', () {
      // A source with no counts, whose steps would all read A1.
      expect(
        labels([
          step(0),
          step(0, label: 'A2'),
          step(0),
          step(0, label: 'B1'),
          step(0, label: 'B2'),
        ]),
        ['A1', 'A2', 'A2', 'B1', 'B2'],
      );
      // Later labels are worked out from there.
      final short = [step(8), step(16, label: 'A2'), step(16), step(16)];
      expect(labels(short), ['A1', 'A2', 'B1', 'B2']);
      expect(starts(short), [0, 16, 32, 48]);
      expect(labels([for (final figure in short) figure.withoutStepMarks]), [
        'A1',
        'A1',
        'A2',
        'B1',
      ]);
    });

    test('a copy goes on from the same place, and leaves the walk there', () {
      final walk = TuneWalk(PhraseStructure.standard)
        ..step(8)
        ..step(8, phraseLabel: 'A2')
        ..step(8, uncounted: true);
      (int, int, String, bool, int) state(TuneWalk walk) => (
        walk.nextStart().beat,
        walk.nextStart(uncounted: true).beat,
        walk.nextStart().labelAt(walk.nextStart().beat, 0),
        walk.moved,
        walk.leftOut.length,
      );
      final before = state(walk);
      expect(before, (24, 24, 'A2', true, 1));
      final copy = walk.copy();
      expect(state(copy), before);
      copy.step(8, uncounted: true);
      expect(state(copy).$2, 32, reason: 'the passage goes on');
      copy
        ..step(16)
        ..step(8, uncounted: true);
      expect(state(walk), before);
      expect(state(copy), isNot(before));
      // With no passage under way, the next one starts where it would have.
      final counted = TuneWalk(PhraseStructure.standard)
        ..step(16)
        ..step(8);
      expect(state(counted.copy()), state(counted));
      expect(state(counted).$2, 16);
    });

    test('says that the count has moved, where it has', () {
      final structure = PhraseStructure.standard;
      for (final (figures, moved) in [
        ([step(8), step(16, label: 'A2')], true),
        ([step(8), step(0, label: 'A2')], true),
        ([step(8), step(16, label: 'A2'), step(16)], true),
        // Where the step would have been, and a label that names no phrase.
        ([step(16), step(16, label: 'A2')], false),
        ([step(16), step(16, label: 'Tag')], false),
        // A passage left out of the count moves nothing.
        ([step(16), step(16, label: 'B2', uncounted: true)], false),
        ([step(8), headingLine('Part 2'), step(16)], false),
      ]) {
        final issues = <ValidationIssue>[];
        deriveSections(figures, structure, issues: issues);
        expect(TuneCount.of(figures, structure)!.moved, moved);
        // A dance with a heading has no warning to say it.
        if (figures.every((figure) => figure.isStep)) {
          expect(issues.single.data['moved'], moved ? true : null);
        }
      }
    });

    test('that names a phrase stays in the same time through', () {
      final twice = [
        for (var i = 0; i < 4; i++) step(16),
        step(8),
        step(16, label: 'B1'),
        step(16),
      ];
      expect(starts(twice).skip(4), [64, 96, 112]);
      expect(labels(twice).skip(4), ['A1', 'B1', 'B2']);
    });

    test('for several phrases is shown as written, to the end of the last', () {
      for (final written in ['A1+2', 'A1, A2', 'A1/A2', 'A1 & A2', 'A1-2']) {
        final figures = [
          step(8),
          step(16, label: written),
          step(16),
          step(16),
          step(16),
        ];
        expect(labels(figures), ['A1', written, written, 'B1', 'B2']);
        expect(starts(figures), [0, 0, 16, 32, 48], reason: written);
      }
    });

    test('for no phrase of the tune moves nothing (rule 2)', () {
      for (final written in ['A3', 'Tag', 'A1 again', 'B3+4']) {
        final figures = [
          step(16),
          step(16),
          step(16, label: written),
          step(16),
        ];
        expect(labels(figures), ['A1', 'A2', written, 'B2']);
        expect(starts(figures), [0, 16, 32, 48], reason: written);
      }
    });

    test('holds until the next phrase, or another label (rule 3)', () {
      expect(
        labels([step(16), step(8, label: 'A3'), step(8), step(16), step(16)]),
        ['A1', 'A3', 'A3', 'B1', 'B2'],
      );
      expect(labels([step(8, label: 'Tag'), step(4, label: 'Bow'), step(4)]), [
        'Tag',
        'Bow',
        'Bow',
      ]);
      // A step with no count that ends the phrase is still in it.
      expect(labels([step(16, label: 'A3'), step(0), step(16)]), [
        'A3',
        'A3',
        'A2',
      ]);
    });

    test('is one line of at most 50 characters (rule 6)', () {
      expect(normalizePhraseLabel(' 2nd \n A1 '), '2nd A1');
      expect(normalizePhraseLabel('x' * 51), 'x' * kMaxPhraseLabelLength);
      for (final none in [null, '', '  ', 3, true]) {
        expect(normalizePhraseLabel(none), isNull);
      }
    });

    test('is read in a tune whose phrases are named', () {
      final structure = PhraseStructure.parse('A:2*8*2 + B:1*8*2');
      expect(structure.labels, ['A1', 'A2', 'B']);
      expect(
        labels([step(8), step(8, label: 'B'), step(8)], structure: structure),
        ['A1', 'B', 'B'],
      );
    });

    test('names the steps inside a sequence too', () {
      final figures = [
        Figure.sequence(
          figures: [step(8), step(8)],
          beats: 16,
        ).withStepMarks(uncounted: false, phraseLabel: 'A3'),
        step(16),
      ];
      final [first, second] = deriveSections(figures, PhraseStructure.standard);
      expect(first.place.labelAt(8, 8), 'A3');
      expect(second.label, 'A2');
    });
  });

  group('a passage left out of the count', () {
    final last = [for (var i = 0; i < 3; i++) step(16), step(8), step(8)];

    test('starts where the phrase of the last counted step does (rule 5)', () {
      final figures = [
        ...last,
        commentLine('Every second time'),
        step(8, uncounted: true),
        step(8, uncounted: true),
        commentLine('Last time'),
        step(8, uncounted: true),
        step(16, uncounted: true),
      ];
      expect(starts(figures).skip(5), [64, 48, 56, 64, 48, 56]);
      expect([
        for (final (i, label) in labels(figures).indexed)
          if (figures[i].isUncounted) label,
      ], everyElement('B2'));
      // Two in a row with nothing between are one passage.
      expect(
        starts([
          ...last,
          step(16, uncounted: true),
          step(16, uncounted: true),
        ]).skip(5),
        [48, 64],
      );
    });

    test(
      'after a step with no beats starts with the phrase that step ends',
      () {
        // The step at the end of A1 is in A1, so the passage is another A1.
        final figures = [step(16), step(0), step(16, uncounted: true)];
        expect(starts(figures), [0, 16, 0]);
        expect(labels(figures), ['A1', 'A1', 'A1']);
      },
    );

    test('after a labelled step with no beats starts with the phrase its label '
        'puts it in', () {
      // A source with no counts at all.
      final verses = [
        for (final label in ['A1', 'A2', 'B1', 'B2']) step(0, label: label),
      ];
      final figures = [
        ...verses,
        step(16, uncounted: true),
        step(16, uncounted: true),
      ];
      expect(starts(figures).skip(4), [48, 64]);
      expect(labels(figures).skip(4), ['B2', 'A1']);
      // The next step with no beats is there too, and then so is the passage.
      expect(starts([...verses, step(0), step(16, uncounted: true)]).last, 48);
      // A label for no phrase of the tune holds from where it is given.
      expect(
        starts([
          step(16),
          step(0, label: 'Tag'),
          step(16, uncounted: true),
        ]).last,
        16,
      );
    });

    test('that opens with a step of no beats starts in its own phrase', () {
      final figures = [
        for (var i = 0; i < 4; i++) step(16),
        commentLine('Last time'),
        step(0, uncounted: true),
        step(16, uncounted: true),
        step(0, uncounted: true),
      ];
      expect(starts(figures).skip(5), [48, 48, 64]);
      // The last ends the phrase the one before it filled.
      expect(labels(figures).skip(5), ['B2', 'B2', 'B2']);
      // An author's label held up to where the passage opens isn't its label.
      expect(
        labels([step(16, label: 'Tag'), step(16), step(0, uncounted: true)]),
        ['Tag', 'A2', 'A2'],
      );
    });

    test('is not ended by a diagram', () {
      expect(
        starts([
          ...last,
          step(8, uncounted: true),
          diagramLine(sampleDrawing),
          step(8, uncounted: true),
        ]).skip(5),
        [48, 56, 56],
      );
    });

    test('at the start of a dance starts with the tune', () {
      expect(
        starts([
          step(8, uncounted: true),
          step(8, uncounted: true),
          step(8),
          step(8),
        ]),
        [0, 8, 0, 8],
      );
    });

    test('moves nothing after it, whatever its label', () {
      final figures = [
        step(8),
        step(8, uncounted: true, label: 'B2'),
        step(8, uncounted: true),
        step(8),
        step(16),
      ];
      expect(starts(figures), [0, 48, 56, 8, 16]);
      expect(labels(figures), ['A1', 'B2', 'B2', 'A1', 'A2']);
    });

    test('adds nothing to the total or the warnings', () {
      final figures = [...last, step(64, uncounted: true)];
      final issues = <ValidationIssue>[];
      deriveSections(figures, PhraseStructure.standard, issues: issues);
      expect(issues, isEmpty);
      final count = TuneCount.of(figures, PhraseStructure.standard)!;
      expect((count.beats, count.warns), (64, false));
      // It starts where B2 does.
      expect(count.leftOut, [(start: 48, beats: 64)]);
      expect(TuneCount.of(last, PhraseStructure.standard)!.leftOut, isEmpty);
      // The control: counted, it is too long.
      deriveSections(
        [for (final figure in figures) figure.withoutStepMarks],
        PhraseStructure.standard,
        issues: issues,
      );
      expect(issues.single.code, 'phrase_overflow');
    });

    test('is one stretch while its steps follow one another', () {
      List<({int start, int beats})> leftOut(List<Figure> figures) =>
          TuneCount.of(figures, PhraseStructure.standard)!.leftOut;
      expect(
        leftOut([
          step(20),
          step(4, uncounted: true),
          step(2, uncounted: true),
          step(0, uncounted: true),
          step(3, uncounted: true, label: 'B2'),
          step(1, uncounted: true),
          step(4),
          step(8, uncounted: true),
        ]),
        [(start: 0, beats: 6), (start: 48, beats: 4), (start: 16, beats: 8)],
      );
      expect(leftOut([step(16), step(0, uncounted: true)]), isEmpty);
    });

    test('is left out of a free-form square\'s total, with no label', () {
      final square = dance(
        [step(8, label: 'A3'), step(8, uncounted: true, label: 'Tag')],
        form: DanceForm.square,
        freeForm: true,
      );
      expect(square.isFreeForm, isTrue);
      expect(square.sectionedFigures.map((sf) => sf.label), ['', '']);
      expect(square.sectionedFigures.map((sf) => sf.startBeat), [0, 0]);
    });
  });

  group('the marks', () {
    final marked = step(8, label: 'A3', uncounted: true);

    test('mean nothing on a line that isn\'t a step', () {
      for (final kind in FigureLineKind.values) {
        final line = figureLine(kind, 'Part 2');
        final odd = line.copyWith(
          params: {
            ...line.params,
            uncountedParam: true,
            phraseLabelParam: 'A3',
          },
        );
        expect(odd.isUncounted, isFalse, reason: kind.name);
        expect(odd.phraseLabel, isNull, reason: kind.name);
        expect(odd.isCounted, isFalse, reason: kind.name);
      }
    });

    test('are given, moved and taken away', () {
      expect((marked.isUncounted, marked.phraseLabel), (true, 'A3'));
      expect(marked.isCounted, isFalse);
      final plain = marked.withoutStepMarks;
      expect(plain, step(8));
      expect(plain.withMarksOf(marked), marked);
      final two = withMarksOfReplaced([step(4), step(4)], marked);
      expect(two.map((figure) => figure.isUncounted), [true, true]);
      expect(two.map((figure) => figure.phraseLabel), ['A3', null]);
    });

    test('are accepted on any move, and checked', () {
      List<String> codes(Figure figure) => [
        for (final issue in contraTaxonomy.validateFigure(figure)) issue.code,
      ];
      for (final figure in [
        marked.copyWith(params: {...marked.params, 'direction': 'left'}),
        customFigure('Partner swing').withMarksOf(marked),
      ]) {
        final plain = codes(figure.withoutStepMarks);
        expect(codes(figure), plain, reason: figure.move);
        for (final bad in [
          const MapEntry<String, Object?>(uncountedParam, 'yes'),
          const MapEntry<String, Object?>(uncountedParam, false),
          const MapEntry<String, Object?>(phraseLabelParam, ' A3 '),
        ]) {
          expect(
            codes(
              figure.copyWith(params: {...figure.params, bad.key: bad.value}),
            ),
            [...plain, 'invalid_param_value'],
            reason: '${figure.move} ${bad.key}',
          );
        }
      }
    });

    test('are read back from a stored dance, tidied', () {
      expect(figureFromJson(figureToJson(marked)), marked);
      final odd = figureToJson(marked);
      odd['params'] = {...odd['params']! as Map, phraseLabelParam: ' 2nd\nA1 '};
      expect(figureFromJson(odd).phraseLabel, '2nd A1');
      expect(figureFromJson(odd).params[phraseLabelParam], '2nd A1');
      // A counted step has one form, whatever a file gives.
      odd['params'] = {
        for (final entry in (figureToJson(marked)['params']! as Map).entries)
          if (entry.key != phraseLabelParam) entry.key: entry.value,
        uncountedParam: false,
      };
      expect(figureFromJson(odd), marked.withoutStepMarks);
    });

    test('stay when a borrowed figure is upgraded to its own', () {
      final contra = testFigure(
        move: 'swing',
        params: {
          'who': 'partners',
          'beats': 8,
          uncountedParam: true,
          phraseLabelParam: 'B2',
        },
      );
      final twin = ecdTwinOfContraMove(contra)!;
      expect(twin.move, isNot('swing'));
      expect((twin.isUncounted, twin.phraseLabel), (true, 'B2'));
      expect(
        twin.withoutStepMarks,
        ecdTwinOfContraMove(contra.withoutStepMarks),
      );
    });

    test('stay when Re-check reads an unread line', () {
      final gap = customFigure(
        'Partner swing',
        beats: 8,
        origin: CustomOrigin.importGap,
      ).withMarksOf(marked);
      final outcome = reparseImportGapFigures([gap], taxonomy: contraTaxonomy);
      expect(outcome.upgradedCount, 1);
      final read = outcome.figures.single;
      expect(read.move, 'swing');
      expect((read.isUncounted, read.phraseLabel), (true, 'A3'));
    });
  });

  test(
    'a line of a contra dance that only says which way to face is folded into '
    'the figure above only when both have the same marks',
    () {
      final above = step(8);
      Figure facing({String? label, bool uncounted = false}) => testFigure(
        move: customMove,
        params: const {'text': 'Face partner', 'beats': 0},
      ).withStepMarks(uncounted: uncounted, phraseLabel: label);
      int entries(Figure line, [Figure? before]) {
        final figures = [before ?? above];
        addContraLine(figures, [line]);
        return figures.length;
      }

      // The control: folded.
      expect(entries(facing()), 1);
      expect(entries(facing(label: 'A3')), 2);
      expect(entries(facing(uncounted: true)), 2);
      expect(entries(facing(uncounted: true), step(8, uncounted: true)), 1);
    },
  );

  group('Re-check counts bars from the place of the step', () {
    // Bars of three beats in the first phrase and of two after it.
    final structure = PhraseStructure.parse('1*4*3 + 1*4*2');
    final gap = customFigure('1-4 Circle left', origin: CustomOrigin.importGap);
    int beatsRead(List<Figure> figures) => reparseImportGapFigures(
      figures,
      taxonomy: shippedTaxonomies.forForm(DanceForm.ecd),
      phraseStructure: structure,
    ).figures.last.beats;

    test('its author\'s label moves it to', () {
      expect(beatsRead([gap]), 12);
      expect(
        beatsRead([
          gap.withStepMarks(
            uncounted: false,
            phraseLabel: structure.labels.last,
          ),
        ]),
        8,
      );
    });

    test('a passage left out of the count starts at', () {
      expect(beatsRead([step(12), gap]), 8);
      expect(beatsRead([step(12), gap.withStepMarks(uncounted: true)]), 12);
      expect(beatsRead([step(12, uncounted: true), gap]), 12);
    });
  });

  group('what an import keeps (rule 4)', () {
    List<String?> kept(List<Figure> figures) => [
      for (final figure in withNeededPhraseLabels(
        figures,
        PhraseStructure.standard,
      ))
        figure.phraseLabel,
    ];

    test('is a label only where another would be shown', () {
      final source = [
        step(16, label: 'A1'),
        step(8, label: 'A3'),
        step(8, label: 'A3'),
        // The tune is at B1 here, and the source goes on from its own A3.
        step(16, label: 'B1'),
        step(8, label: 'B2'),
        step(8, label: 'B2'),
      ];
      expect(kept(source), [null, 'A3', null, null, null, null]);
      expect(labels(withNeededPhraseLabels(source, PhraseStructure.standard)), [
        'A1',
        'A3',
        'A3',
        'B1',
        'B2',
        'B2',
      ]);
    });

    test('is every label the source moves by', () {
      final source = [
        for (final label in ['A1', 'A2', 'A2', 'B1', 'B2'])
          step(0, label: label),
      ];
      expect(kept(source), [null, 'A2', null, 'B1', 'B2']);
    });

    test('is worked out inside a passage left out of the count', () {
      final source = [
        for (final label in ['A1', 'A2', 'B1', 'B2']) step(16, label: label),
        commentLine('Last time'),
        step(16, label: 'B2', uncounted: true),
        step(16, label: 'C1', uncounted: true),
      ];
      expect(kept(source), [null, null, null, null, null, null, 'C1']);
    });

    test('is nothing in a dance that follows no phrases', () {
      expect(
        withNeededPhraseLabels([step(8, label: 'A3')], null).single.phraseLabel,
        isNull,
      );
    });
  });

  group('the program matrix', () {
    test('has a marked step, in its own place, but never as the first', () {
      final row = buildMatrixRow(
        dance([
          step(8, move: 'swing', uncounted: true, params: {'who': 'partners'}),
          for (var i = 0; i < 4; i++) step(16),
          step(8, move: 'chain', uncounted: true),
        ]),
      );
      expect(row.firstMoveId, 'circle');
      expect(
        row.presentMoveIds,
        containsAll(['swing:partner', 'chain:robins']),
      );
      expect(row.phraseLabelsByMove['swing:partner'], {'A1'});
      expect(row.phraseLabelsByMove['chain:robins'], {'B2'});
      expect(row.beatSpansByMove['chain:robins']!.single.start, 48);
    });

    test('places no step by the label of a free-form square', () {
      final figures = [step(16), step(16, move: 'star', label: 'B2')];
      List<BeatSpan> star({required bool freeForm}) => buildMatrixRow(
        dance(figures, form: DanceForm.square, freeForm: freeForm),
      ).beatSpansByMove.values.last;
      expect(star(freeForm: true).single.start, 16);
      // The control: where the label is shown, it moves the step.
      expect(star(freeForm: false).single.start, 48);
    });

    test('and suggestions place the steps alike', () {
      for (final dance in [
        dance([
          for (var i = 0; i < 4; i++) step(16),
          step(16, uncounted: true),
          // It ends the passage, so the next one starts at B2 too.
          commentLine('Last time'),
          step(16, move: 'star', uncounted: true),
        ]),
        dance(
          [step(16), step(16, move: 'star', label: 'B2')],
          form: DanceForm.square,
          freeForm: true,
        ),
      ]) {
        final candidate = SuggestionCandidate.fromDance(dance);
        expect(
          buildMatrixRowFromFigures(
            danceId: dance.id,
            figures: candidate.figures,
            phraseStructure: candidate.phraseStructure,
          ).beatSpansByMove,
          buildMatrixRow(dance).beatSpansByMove,
        );
      }
    });

    test('has no first figure where no step is counted', () {
      final row = buildMatrixRow(dance([step(8, uncounted: true)]));
      expect(row.firstMoveId, isNull);
      expect(row.presentMoveIds, {'circle'});
    });
  });

  group('comparing two versions', () {
    FigureDiffResult compare(List<Figure> was, List<Figure> now) => diffFigures(
      oldFigures: was,
      newFigures: now,
      oldStructure: PhraseStructure.standard,
      newStructure: PhraseStructure.standard,
      taxonomy: contraTaxonomy,
      renderer: FigureRenderer(contraTaxonomy),
      dialect: Dialect.canonical,
    );
    final counted = [step(16), step(16, move: 'star')];

    test('the mark is a difference', () {
      final marked = [
        counted.first,
        counted.last.withStepMarks(uncounted: true),
      ];
      final result = compare(counted, marked);
      expect(result.identical, isFalse);
      expect(
        [for (final entry in result.entries) (entry.kind, entry.uncounted)],
        [(FigureDiffKind.removed, false), (FigureDiffKind.added, true)],
      );
      expect(result.entries.first.displayText, result.entries.last.displayText);
      expect(result.entries.last.phraseLabel, 'A1');
    });

    test('the label alone is not', () {
      final labelled = [
        counted.first,
        counted.last.withStepMarks(uncounted: false, phraseLabel: 'A3'),
      ];
      expect(compare(counted, labelled).identical, isTrue);
    });

    test("a marked sequence's steps are left out too", () {
      final group = Figure.sequence(figures: counted, beats: 32);
      expect(compare([group], counted).identical, isTrue);
      expect(
        compare(
          [group.withStepMarks(uncounted: true)],
          [for (final figure in counted) figure.withStepMarks(uncounted: true)],
        ).identical,
        isTrue,
      );
      expect(
        compare([group.withStepMarks(uncounted: true)], counted).identical,
        isFalse,
      );
    });
  });
}
