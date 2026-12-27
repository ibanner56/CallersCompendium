import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:test/test.dart';

import '../figure_lines_support.dart';

/// What counts, compares or reads a dance's figures takes a dance with
/// headings, comments and diagrams for the same dance without them (ADR-014
/// §7). Each test compares the two, with every line given the count an older
/// build may have stored, so a reader that trusts the beats fails too.
/// `app/test/figure_line_readers_test.dart` lists every reader.
void main() {
  final stamp = DateTime.utc(2026);

  /// [steps] with a line before, between and after them.
  List<Figure> withLines(List<Figure> steps) => [
    headingLine('Part 1', beats: 8),
    for (final step in steps) ...[
      step,
      commentLine('All home', beats: 8),
      diagramLine(sampleDrawing, caption: 'Now', beats: 8),
    ],
  ];

  Dance dance(List<Figure> figures, {DanceForm form = DanceForm.contra}) =>
      Dance(
        id: 'd1',
        title: 'The Paper Lantern',
        form: form,
        figures: figures,
        createdAt: stamp,
        updatedAt: stamp,
      );

  Figure fig(
    String move,
    int beats, [
    Map<String, Object?> params = const {},
  ]) => testFigure(move: move, params: {...params, 'beats': beats});

  final steps = [
    fig('balance', 4, {'who': 'partners'}),
    fig('swing', 12, {'who': 'partners'}),
    fig('circle', 8, {'direction': 'left'}),
    fig('star', 8, {'hand': 'left'}),
    fig('long_lines', 8),
    fig('chain', 8),
    fig('hey', 16),
  ];

  group('the program matrix', () {
    const config = MatrixColumnConfig(
      compound: [
        CompoundColumn(
          id: '${compoundColumnIdPrefix}bs',
          steps: [
            StepMatcher(move: 'balance'),
            StepMatcher(move: 'swing'),
          ],
        ),
      ],
    );

    void same(MatrixRow row, MatrixRow plain) {
      expect(row.firstMoveId, plain.firstMoveId);
      expect(row.presentMoveIds, plain.presentMoveIds);
      expect(row.phraseLabelsByMove, plain.phraseLabelsByMove);
      expect(row.beatSpansByMove, plain.beatSpansByMove);
    }

    test('gives the dance the row it has without the lines', () {
      final plain = buildMatrixRow(dance(steps), config: config);
      // The control: the run is found, and there is no free-text column.
      expect(plain.presentMoveIds, contains('${compoundColumnIdPrefix}bs'));
      expect(plain.presentMoveIds, isNot(contains(customMove)));
      same(buildMatrixRow(dance(withLines(steps)), config: config), plain);
      same(
        buildMatrixRowFromFigures(
          danceId: 'd1',
          figures: withLines(steps),
          config: config,
        ),
        plain,
      );
    });

    test('has no first figure in a dance of lines alone', () {
      final row = buildMatrixRow(dance([headingLine('Part 1')]));
      expect(row.firstMoveId, isNull);
      expect(row.presentMoveIds, isEmpty);
    });
  });

  test('suggestions score the steps alone', () {
    MatrixRow row(List<Figure> figures) => buildMatrixRowFromFigures(
      danceId: 'd1',
      figures: SuggestionCandidate.fromDance(dance(figures)).figures,
    );
    final plain = row(steps);
    expect(plain.beatSpansByMove, hasLength(steps.length));
    expect(row(withLines(steps)).presentMoveIds, plain.presentMoveIds);
    expect(row(withLines(steps)).beatSpansByMove, plain.beatSpansByMove);
  });

  test("Perform's swap offers the same figures to keep, each after the same "
      'figure', () {
    List<Object?> seed(List<Figure> figures) => [
      for (final figure in SwapKeepSeed.of(
        dance(figures),
        levels: const [],
        programMixesTypes: false,
      ).figures)
        (figure.index, figure.move, figure.section, figure.beforeMove),
    ];
    expect(seed(steps), isNotEmpty);
    expect(seed(withLines(steps)), seed(steps));
  });

  group('comparing two versions', () {
    FigureDiffResult diff(List<Figure> older, List<Figure> newer) =>
        diffFigures(
          oldFigures: older,
          oldStructure: PhraseStructure.standard,
          newFigures: newer,
          newStructure: PhraseStructure.standard,
          taxonomy: contraTaxonomy,
          renderer: FigureRenderer(contraTaxonomy),
          dialect: Dialect.canonical,
        );

    test('versions that differ only by such lines are the same dance', () {
      expect(diff(steps, withLines(steps)).identical, isTrue);
      expect(diff(withLines(steps), steps).identical, isTrue);
      expect(
        figuresCanonicallyIdentical(
          oldFigures: steps,
          newFigures: withLines(steps),
          taxonomy: contraTaxonomy,
        ),
        isTrue,
      );
      // The control: a plain free-text line is a step, and does differ.
      expect(
        diff(steps, [customFigure('Part 1'), ...steps]).identical,
        isFalse,
      );
    });

    test('a step that differs is shown in its own phrase', () {
      final changed = [...steps]..[3] = fig('star', 8, {'hand': 'right'});
      List<Object?> entries(FigureDiffResult result) => [
        for (final entry in result.entries)
          (entry.kind, entry.displayText, entry.phraseLabel),
      ];
      final plain = entries(diff(steps, changed));
      expect(plain, hasLength(2));
      expect(entries(diff(withLines(steps), withLines(changed))), plain);
    });

    test('a marked child of a sequence is compared, and timed, as a step', () {
      // As an older build leaves a heading it grouped with the next figure.
      List<Figure> inSequence(Figure first, String hand) => [
        Figure.sequence(
          figures: [
            first,
            fig('swing', 8, {'who': 'partners'}),
          ],
          beats: 16,
        ),
        fig('star', 8, {'hand': hand}),
      ];
      final marked = headingLine('Part 1', beats: 8);
      final plain = customFigure('Part 1', beats: 8);
      expect(
        diff(inSequence(marked, 'left'), inSequence(plain, 'left')).identical,
        isTrue,
      );
      final changed = diff(
        inSequence(marked, 'left'),
        inSequence(marked, 'right'),
      );
      // 8 and 8 beats before it, so it starts the second phrase.
      expect({for (final entry in changed.entries) entry.phraseLabel}, {'A2'});
    });
  });

  group('looking for the same dance on a fresh Device Sync', () {
    test('the lines are part of what is compared, so neither copy is lost', () {
      List<Object?> print(List<Figure> figures) =>
          choreographyFingerprintForDance(dance(figures));
      expect(print(withLines(steps)), print(withLines(steps)));
      expect(print(withLines(steps)), isNot(print(steps)));
      expect(
        print([headingLine('Part 1'), ...steps]),
        isNot(print([headingLine('Part 2'), ...steps])),
      );
    });
  });

  group('the walkthrough', () {
    test('is put together from the steps', () {
      final swing = fig('swing', 16, {'who': 'partners'});
      final library = WalkthroughSnippetLibrary.empty.withSnippet(
        figureSnippetSignature(swing, contraTaxonomy)!,
        'Swing your partner.',
      );
      // Words left on a line by a build that takes it for a step.
      final heading = headingLine(
        'Part 1',
      ).copyWith(walkthroughOverride: 'Teach this first.');
      String assemble(List<Figure> figures) => assembleWalkthrough(
        dance: dance(figures),
        library: library,
        taxonomy: contraTaxonomy,
      );
      expect(assemble([heading, swing]), 'Swing your partner.');
      expect(
        danceHasAssemblableWalkthrough(
          dance([heading]),
          library,
          contraTaxonomy,
        ),
        isFalse,
      );
    });
  });

  group('Re-check', () {
    test(
      'never reads a line as a step, whatever origin it was stored with',
      () {
        for (final kind in FigureLineKind.values) {
          final line = figureLine(
            kind,
            'Partner swing',
          ).copyWith(customOrigin: CustomOrigin.importGap);
          final figures = [line];
          final outcome = reparseImportGapFigures(
            figures,
            taxonomy: contraTaxonomy,
          );
          expect(outcome.upgradedCount, 0, reason: kind.name);
          expect(outcome.figures, same(figures), reason: kind.name);
        }
        // The control: the same words as an unread line are read.
        expect(
          reparseImportGapFigures([
            customFigure('Partner swing', origin: CustomOrigin.importGap),
          ], taxonomy: contraTaxonomy).upgradedCount,
          1,
        );
      },
    );

    test('reads a step after the step before it, past a line between', () {
      const balance = 'Balance wave of four (NR,WL)';
      final ocean = fig('pass_the_ocean', 4);
      final gap = customFigure(
        balance,
        beats: 4,
        origin: CustomOrigin.importGap,
      );
      int read(List<Figure> figures) => reparseImportGapFigures(
        figures,
        taxonomy: contraTaxonomy,
        source: ProvenanceSource.callersbox,
        formation: FormationShape.dupleImproper,
        phraseStructure: PhraseStructure.standard,
      ).upgradedCount;
      // The control: a balance the import joins to the wave before it stays
      // text, and one with no wave before it is read.
      expect(read([ocean, gap]), 0);
      expect(read([fig('circle', 8), gap]), 1);
      expect(read([ocean, commentLine('In waves'), gap]), 0);
      // A heading's own words form no wave.
      expect(read([headingLine('Form waves'), gap]), 1);
    });

    test('counts bars from where the steps put the line', () {
      // Bars of three beats in the first phrase and of two after it, so a
      // step read from the wrong start gets the wrong count.
      final structure = PhraseStructure.parse('1*4*3 + 1*4*2');
      final gap = customFigure(
        '5-8 Circle left',
        origin: CustomOrigin.importGap,
      );
      int beatsRead(List<Figure> figures) => reparseImportGapFigures(
        figures,
        taxonomy: shippedTaxonomies.forForm(DanceForm.ecd),
        phraseStructure: structure,
      ).figures.last.beats;
      final first = fig('circle', 12);
      final plain = beatsRead([first, gap]);
      expect(plain, isNonZero);
      expect(beatsRead([headingLine('Part 1', beats: 8), first, gap]), plain);
    });
  });

  group('what an import counts', () {
    test('a line is neither a figure nor one the import could not read', () {
      final quality = ParseQuality.ofFigures(withLines(steps));
      expect(quality.totalFigures, steps.length);
      expect(quality.customFigures, 0);
      expect(ParseQuality.ofFigures([headingLine('Part 1')]).totalFigures, 0);
    });

    test('a diagram that holds nothing is not imported', () {
      final draft = StructuredDraft(
        dance: dance([
          diagramLine(''),
          steps.first,
          diagramLine(' \n', caption: ' '),
          diagramLine('x o'),
          diagramLine('', caption: 'The start'),
        ]),
        raw: const RawRecord(source: ProvenanceSource.manual, payload: ''),
      );
      expect((draft.dance.figuresSource as DecodedFigures).figures, [
        steps.first,
        diagramLine('x o'),
        diagramLine('', caption: 'The start'),
      ]);
    });

    test('re-importing headings alone keeps the saved figures', () {
      Dance reimported(List<Figure> incoming) => withReimportedChoreography(
        dance(steps),
        dance(incoming),
        updatedAt: stamp,
      );
      final kept = reimported([headingLine('Part 1')]);
      expect((kept.figuresSource as DecodedFigures).figures, steps);
      final taken = reimported(withLines(steps));
      expect((taken.figuresSource as DecodedFigures).figures, withLines(steps));
    });
  });
}
