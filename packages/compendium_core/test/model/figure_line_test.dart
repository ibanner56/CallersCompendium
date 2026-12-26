import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:test/test.dart';

import '../figure_lines_support.dart';

/// A heading, a comment and a diagram (ADR-014 §3.1): how the model tells one
/// from a step, places it, checks it and stores it.
void main() {
  final swing = Figure(move: 'swing', params: const {'beats': 16});
  final circle = Figure(move: 'circle', params: const {'beats': 8});
  final star = Figure(move: 'star', params: const {'beats': 8});

  group('telling a line from a step', () {
    test('each kind is read from its stored name, and is not a step', () {
      expect(headingLine('Part 2').lineKind, FigureLineKind.heading);
      expect(commentLine('All home').lineKind, FigureLineKind.comment);
      expect(diagramLine('x o').lineKind, FigureLineKind.diagram);
      for (final kind in FigureLineKind.values) {
        expect(figureLine(kind, 'words').isStep, isFalse, reason: kind.name);
      }
      // The names are stored, so renaming one loses every line already saved.
      expect(FigureLineKind.values.map((k) => k.name), [
        'heading',
        'comment',
        'diagram',
      ]);
      expect((lineKindParam, drawingParam), ('lineKind', 'drawing'));
    });

    test('a figure, a plain free-text line and a group are steps', () {
      for (final figure in [
        swing,
        customFigure('weave the ring', beats: 8),
        Figure.meanwhile(figures: [circle, star], beats: 8),
      ]) {
        expect(figure.isStep, isTrue, reason: figure.move);
        expect(figure.countedBeats, figure.beats);
        expect(figure.lineText, '');
        expect(figure.drawing, '');
        expect(figure.isEmptyLine, isFalse);
      }
    });

    test('a kind this build does not know, and one on another move, is a '
        'step', () {
      final unknown = testFigure(
        move: customMove,
        params: const {'text': 'Encore', 'beats': 4, lineKindParam: 'chorus'},
      );
      expect(unknown.lineKind, isNull);
      expect(unknown.isStep, isTrue);
      expect(unknown.countedBeats, 4);
      // invalid-fixture: a kind that is not text, as a damaged file could hold
      final notText = Figure(
        move: customMove,
        params: const {'text': 'Encore', lineKindParam: 7},
      );
      expect(notText.isStep, isTrue);
      // invalid-fixture: the marker on a move that is not free text
      final onSwing = Figure(
        move: 'swing',
        params: const {'beats': 8, lineKindParam: 'heading'},
      );
      expect(onSwing.isStep, isTrue);
    });

    test('the marker decides, not the beats', () {
      final counted = headingLine('Part 2', beats: 8);
      expect(counted.isStep, isFalse);
      expect(counted.countedBeats, 0);
      expect(customFigure('Part 2').isStep, isTrue);
    });

    test('a diagram without a caption has no words of its own', () {
      expect(diagramLine('x o').lineText, '');
      expect(diagramLine('x o', caption: 'The start').lineText, 'The start');
      // Only a diagram's: the word is a heading's or a comment's own.
      expect(headingLine(uncaptionedDiagramText).lineText, 'Diagram');
    });

    test('a line holds nothing only with no words and no picture', () {
      expect(diagramLine('').isEmptyLine, isTrue);
      expect(diagramLine(' \n\t ').isEmptyLine, isTrue);
      expect(diagramLine('', caption: '  ').isEmptyLine, isTrue);
      expect(diagramLine('', caption: 'The start').isEmptyLine, isFalse);
      expect(diagramLine('x').isEmptyLine, isFalse);
      // Words of its own are something it holds.
      final bare = diagramLine('');
      expect(bare.copyWith(note: 'Set the lines').isEmptyLine, isFalse);
      expect(
        bare.copyWith(walkthroughOverride: 'Set the lines').isEmptyLine,
        isFalse,
      );
      expect(bare.copyWith(note: '  ').isEmptyLine, isTrue);
      for (final line in [headingLine, commentLine]) {
        expect(line('').isEmptyLine, isTrue);
        expect(line(' \n ').isEmptyLine, isTrue);
        expect(line('Part 2').isEmptyLine, isFalse);
        expect(line('').copyWith(note: 'Set the lines').isEmptyLine, isFalse);
      }
      // A free-text step with no words is still a step, with its count.
      expect(customFigure('').isEmptyLine, isFalse);
      final kept = [swing, diagramLine('x'), headingLine('Part 2')];
      expect(withoutEmptyLines(kept), same(kept));
      expect(
        withoutEmptyLines([
          headingLine(''),
          swing,
          diagramLine(''),
          commentLine(''),
          circle,
        ]),
        [swing, circle],
      );
    });

    test('a step is numbered without the lines before it', () {
      final figures = [
        headingLine('Part 1'),
        swing,
        commentLine('All home'),
        diagramLine('x'),
        circle,
      ];
      expect([figures.stepNumber(1), figures.stepNumber(4)], [1, 2]);
    });

    test('a picture is drawn row by row, its tabs and odd spaces as plain '
        'spaces', () {
      expect(diagramLine('').drawingRows, isEmpty);
      expect(headingLine('Part 2').drawingRows, isEmpty);
      expect(diagramLine('a\tb\r\n12345678\tc\n\n x\u00a0y ').drawingRows, [
        'a       b',
        '12345678        c',
        '',
        ' x y ',
      ]);
      // Blank rows around the picture draw nothing; one inside it is part of it.
      expect(diagramLine('\n  \n  x\n\ny\n\t\n').drawingRows, ['  x', '', 'y']);
    });

    test('a line lifted out of a container is a step', () {
      final step = headingLine('Part 2', beats: 4).asStep;
      expect(step, customFigure('Part 2', beats: 4));
      expect(diagramLine('x').asStep.params, isNot(contains(drawingParam)));
      expect(swing.asStep, same(swing));
    });

    test('a list gives its steps', () {
      expect(
        [headingLine('Part 1'), swing, commentLine('All home'), circle].steps,
        [swing, circle],
      );
      final source = DecodedFigures([headingLine('Part 1'), swing]);
      expect(source.steps, [swing]);
      expect(source.figures, hasLength(2));
    });
  });

  group('where a phrase label prints', () {
    List<String?> labels(List<Figure> figures, {bool freeForm = false}) =>
        phraseHeadings(
          deriveSections(figures, PhraseStructure.standard, freeForm: freeForm),
        );

    test('above the first step of each phrase', () {
      expect(labels([circle, star, swing]), ['A1', null, 'A2']);
    });

    test('and again above the first step after a heading, never on it', () {
      expect(
        labels([
          headingLine('Part 1'),
          circle,
          headingLine('Part 2'),
          star, // A1 still
          headingLine('Part 3'),
          commentLine('Slower'),
          swing, // A2
          circle, // B1
        ]),
        [null, 'A1', null, 'A1', null, null, 'A2', 'B1'],
      );
    });

    test('a comment or a diagram never has one, nor prints one again', () {
      expect(
        labels([
          commentLine('Long lines'),
          circle,
          commentLine('All home'),
          diagramLine('x o'),
          star,
          diagramLine('x o'),
          swing,
        ]),
        [null, 'A1', null, null, null, null, 'A2'],
      );
    });

    test('an untimed step keeps the label above it', () {
      final untimed = customFigure('honour your partner');
      expect(labels([swing, untimed, circle]), ['A1', null, 'A2']);
    });

    test('and again on the first step of a passage left out of the count, and '
        'on the first counted step after it (§5)', () {
      final tag = star.withStepMarks(uncounted: true);
      expect(
        labels([
          circle, // A1
          tag, // A1 again, and not counted
          tag,
          commentLine('Second time'),
          tag, // another passage
          diagramLine('x o'),
          tag, // which a diagram doesn't end
          star, // A1 still
          swing, // A2
        ]),
        ['A1', 'A1', null, null, 'A1', null, null, 'A1', 'A2'],
      );
    });

    test('and on the first counted step after a passage that a comment ends, '
        'however the comments and diagrams fall', () {
      final tag = star.withStepMarks(uncounted: true);
      expect(
        labels([
          circle,
          tag,
          commentLine('Then'),
          diagramLine('x o'),
          commentLine('All home'),
          star, // A1 still
          commentLine('Slower'),
          circle, // A2
          star, // no passage since, so nothing again
        ]),
        ['A1', 'A1', null, null, null, 'A1', null, 'A2', null],
      );
    });

    test('a dance without phrases prints none', () {
      expect(labels([headingLine('Break'), circle, swing], freeForm: true), [
        null,
        null,
        null,
      ]);
      expect(
        labels([
          circle,
          swing.withStepMarks(uncounted: true),
          swing,
        ], freeForm: true),
        [null, null, null],
      );
    });
  });

  group('a line takes no time', () {
    // The stored count is one an older build, which takes the line for a
    // step, may have given it.
    for (final beats in [0, 8]) {
      test('and never moves a later step, stored with $beats beats', () {
        final lines = [
          headingLine('Part 1', beats: beats),
          circle, // A1, 0
          commentLine('All face out', beats: beats),
          star, // A1, 8
          diagramLine('x o', beats: beats),
          swing, // A2, 16
          commentLine('All home', beats: beats),
        ];
        final sections = deriveSections(lines, PhraseStructure.standard);
        expect(
          [for (final s in sections) s.startBeat],
          [0, 0, 8, 8, 16, 16, 32],
        );
        expect(
          [for (final s in sections.where((s) => s.figure.isStep)) s.label],
          ['A1', 'A1', 'A2'],
        );
        // The phrase each line sits in, as a zero-beat figure's is.
        expect(
          [for (final s in sections.where((s) => !s.figure.isStep)) s.label],
          ['A1', 'A1', 'A1', 'A2'],
        );
        // Every entry keeps its place in the list.
        expect([for (final s in sections) s.index], [0, 1, 2, 3, 4, 5, 6]);
      });

      test('nor in a dance without phrases, stored with $beats beats', () {
        final sections = deriveSections(
          [circle, headingLine('Break', beats: beats), star],
          PhraseStructure.standard,
          freeForm: true,
        );
        expect([for (final s in sections) s.startBeat], [0, 8, 8]);
      });

      test('and adds no warning, stored with $beats beats', () {
        List<String> codes(List<Figure> figures) {
          final issues = <ValidationIssue>[];
          deriveSections(
            figures,
            PhraseStructure.standard,
            issues: issues,
            checkPhraseFill: true,
          );
          return [for (final issue in issues) issue.code];
        }

        final full = [swing, swing, swing, swing];
        expect(codes(full), isEmpty);
        // No heading, which would leave no warning to give (ADR-014 §4).
        expect(
          codes([
            swing,
            commentLine('All home', beats: beats),
            swing,
            swing,
            swing,
            diagramLine('x o', beats: beats),
          ]),
          isEmpty,
        );
        // A dance of headings alone is not a dance that is short of beats.
        expect(codes([headingLine('Part 1', beats: beats)]), isEmpty);
        expect(codes([swing]), ['phrase_underflow']);
      });
    }

    test("a dance's own warnings read it the same", () {
      Dance dance(List<Figure> figures) => Dance(
        id: 'd1',
        title: 'The Paper Lantern',
        form: DanceForm.ecd,
        figures: figures,
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      );
      Iterable<String> codes(Dance dance) =>
          dance.validate().map((issue) => issue.code);
      expect(
        codes(
          dance([commentLine('Slowly', beats: 8), swing, swing, swing, swing]),
        ),
        isEmpty,
      );
    });
  });

  group('the count of a dance with a heading is information (ADR-014 §4)', () {
    final structure = PhraseStructure.parse('2*4*2');
    final swing = testFigure(move: 'swing', params: const {'beats': 8});
    List<ValidationIssue> issues(List<Figure> figures) {
      final issues = <ValidationIssue>[];
      deriveSections(figures, structure, issues: issues);
      return issues;
    }

    test('over or under, with a warning only where there is no heading', () {
      for (final steps in [1, 3, 4]) {
        final figures = [for (var i = 0; i < steps; i++) swing];
        expect(issues(figures), hasLength(1), reason: '$steps steps');
        for (final line in [
          commentLine('Part 2'),
          diagramLine(sampleDrawing),
        ]) {
          expect(
            issues([line, ...figures]),
            hasLength(1),
            reason: '${line.lineKind} above $steps steps',
          );
        }
        expect(
          issues([headingLine('Part 1'), ...figures]),
          isEmpty,
          reason: '$steps steps under a heading',
        );
        expect(
          issues([...figures, headingLine('Coda')]),
          isEmpty,
          reason: '$steps steps above a heading',
        );
      }
    });

    test('its other warnings stay', () {
      final long = [
        headingLine('Part 1'),
        swing.copyWith(params: {'beats': 12}),
      ];
      final found = <ValidationIssue>[];
      deriveSections(long, structure, issues: found, checkPhraseFill: true);
      expect(found.single.code, figureCrossesPhraseCode);
    });

    test('says how many times through, and what is over', () {
      TuneCount count(int steps) => TuneCount.of([
        headingLine('Part 1', beats: 8),
        for (var i = 0; i < steps; i++) swing,
      ], structure)!;
      expect(
        [
          for (final steps in [1, 2, 3, 4, 7])
            (count(steps).beats, count(steps).times, count(steps).beatsOver),
        ],
        [(8, 0, 8), (16, 1, 0), (24, 1, 8), (32, 2, 0), (56, 3, 8)],
      );
      expect(count(3).hasHeading, isTrue);
      expect(
        TuneCount.of([commentLine('Slowly'), swing], structure)!.warns,
        isTrue,
      );
      expect(TuneCount.of([swing, swing], structure)!.warns, isFalse);
      expect(TuneCount.of([headingLine('Part 1')], structure), isNull);
    });
  });

  group('checking a line against the taxonomy', () {
    List<String> codes(Figure figure, [Taxonomy? taxonomy]) => [
      for (final issue in (taxonomy ?? contraTaxonomy).validateFigure(figure))
        issue.code,
    ];

    test('each kind is valid in every form, and so is one not known yet', () {
      for (final taxonomy in [
        contraTaxonomy,
        for (final form in DanceForm.values) shippedTaxonomies.forForm(form),
      ]) {
        expect(codes(headingLine('Part 2'), taxonomy), isEmpty);
        expect(codes(commentLine('All home'), taxonomy), isEmpty);
        expect(codes(diagramLine(sampleDrawing), taxonomy), isEmpty);
        expect(
          codes(
            testFigure(
              move: customMove,
              params: const {'text': 'Encore', lineKindParam: 'chorus'},
            ),
            taxonomy,
          ),
          isEmpty,
        );
      }
    });

    test('a kind or a drawing that is not text, and a drawing over the limit, '
        'is an error', () {
      Figure custom(Map<String, Object?> extra) =>
          // invalid-fixture: the caller passes a value that is not text
          Figure(move: customMove, params: {'text': 'x', ...extra});
      expect(codes(custom({lineKindParam: 3})), ['invalid_param_value']);
      expect(codes(custom({drawingParam: 3})), ['invalid_param_value']);
      expect(codes(diagramLineOf(kMaxDrawingLength)), isEmpty);
      expect(codes(diagramLineOf(kMaxDrawingLength + 1)), [
        'invalid_param_value',
      ]);
    });

    test('the keys stay unknown on any other move', () {
      expect(
        codes(
          // invalid-fixture: both keys on a move that is not free text
          Figure(
            move: 'swing',
            params: const {lineKindParam: 'heading', drawingParam: 'x'},
          ),
        ),
        ['unknown_param', 'unknown_param'],
      );
    });

    test('a shorthand never holds one', () {
      List<Object?> entry(Figure figure) => [
        {
          'token': 'p2',
          'figures': [figureToJson(figure)],
        },
      ];
      final plain = ShorthandMappings.decode(
        entry(customFigure('weave the ring')),
        taxonomy: contraTaxonomy,
      );
      final heading = ShorthandMappings.decode(
        entry(headingLine('Part 2')),
        taxonomy: contraTaxonomy,
      );
      // The control: the same entry without the marker is kept.
      expect(plain.mappings, hasLength(1));
      expect(heading.mappings, isEmpty);
    });
  });

  group('a free-text step made a line', () {
    final step = customFigure(
      ' All *home* ',
      beats: 8,
      origin: CustomOrigin.importGap,
    ).copyWith(progression: true);

    test('keeps its words as stored, and no count, mark or origin', () {
      for (final kind in FigureLineKind.values) {
        expect(
          figureAsLine(step, kind),
          figureLineOf(kind, text: ' All *home* '),
          reason: kind.name,
        );
      }
    });

    test('keeps its note, with its walkthrough step after it', () {
      for (final (note, walkthrough, kept) in [
        ('Smile.', null, 'Smile.'),
        (null, 'Wave to them. ', 'Wave to them.'),
        ('Smile', 'wave to them', 'Smile; wave to them'),
        ('Smile.', '  ', 'Smile.'),
      ]) {
        final line = figureAsLine(
          step.copyWith(note: note, walkthroughOverride: walkthrough),
          FigureLineKind.heading,
        );
        expect(line.note, kept);
        expect(line.walkthroughOverride, isNull);
      }
    });
  });

  group('storing a line', () {
    test('keeps every kind and the drawing exactly', () {
      final figures = [
        headingLine('Part 2'),
        commentLine('All home'),
        diagramLine(sampleDrawing, caption: 'The start'),
        diagramLine(sampleDrawing),
      ];
      final back = decodeFigures(encodeFigures(figures));
      expect(back, figures);
      expect(back[2].drawing, sampleDrawing);
      expect(
        [for (final f in back) f.customOrigin],
        [for (final _ in figures) CustomOrigin.userEntered],
      );
    });

    test('keeps a kind this build does not know', () {
      final unknown = testFigure(
        move: customMove,
        params: const {'text': 'Encore', lineKindParam: 'chorus'},
      );
      expect(decodeFigures(encodeFigures([unknown])), [unknown]);
    });

    test('cuts an oversized drawing at a whole character, and only a '
        "diagram's own key", () {
      final long = '${'x' * (kMaxDrawingLength - 1)}\u{1F483}tail';
      final figure = figureFromJson({
        'move': customMove,
        'params': {
          'text': 'Diagram',
          lineKindParam: 'diagram',
          drawingParam: long,
        },
      });
      expect(figure.drawing, 'x' * (kMaxDrawingLength - 1));
      expect(contraTaxonomy.validateFigure(figure), isEmpty);
      final elsewhere = figureFromJson({
        'move': 'swing',
        'params': {drawingParam: long},
      });
      expect(elsewhere.params[drawingParam], long);
    });
  });
}

/// A diagram whose drawing is [length] characters long.
// invalid-fixture: a length over the limit is what the caller is testing
Figure diagramLineOf(int length) => Figure(
  move: customMove,
  params: {
    'text': uncaptionedDiagramText,
    lineKindParam: FigureLineKind.diagram.name,
    drawingParam: 'x' * length,
  },
);
