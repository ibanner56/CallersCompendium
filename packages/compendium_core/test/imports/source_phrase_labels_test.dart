import 'dart:math';

import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

const String _step = 'lead up (16 beats)';

/// The phrase labels an import keeps from its source, and the passages it asks
/// about (ADR-014 §6 rule 4, §7).
void main() {
  const plain = [
    CsvColumnMapping(CsvColumnTarget.title),
    CsvColumnMapping(CsvColumnTarget.form),
    CsvColumnMapping(CsvColumnTarget.figures),
  ];

  StructuredDraft row(List<String> cells, List<CsvColumnMapping> columns) =>
      csvRowToDraft(
        cells,
        CsvImportMapping(separator: ',', hasHeader: true, columns: columns),
        raw: const RawRecord(source: ProvenanceSource.manual, payload: ''),
      );

  StructuredDraft draftOf(String figures, {String form = 'english'}) =>
      row(['Winter Reel', form, figures], plain);

  List<Figure> stored(StructuredDraft draft) =>
      (draft.dance.figuresSource as DecodedFigures).figures;

  /// Each step's stored label, and `|` for a line that is no step.
  List<String?> labels(StructuredDraft draft) => [
    for (final figure in stored(draft))
      figure.isStep ? figure.phraseLabel : '|',
  ];

  /// A step of [beats] beats under each of [labels].
  String tune(List<String> labels, {int beats = 16}) =>
      [for (final label in labels) '$label  lead up ($beats beats)'].join('\n');

  group("a source's phrase label", () {
    test("is stored only where the app's own would differ", () {
      expect(labels(draftOf(tune(['A1', 'A2', 'B1', 'B2']))), [
        null,
        null,
        null,
        null,
      ]);
      // Half as long, so the app would show A1 A1 A2 A2.
      expect(labels(draftOf(tune(['A1', 'A2', 'B1', 'B2'], beats: 8))), [
        null,
        'A2',
        'B1',
        'B2',
      ]);
    });

    test('is read off its line, a line above it or a column', () {
      const step = 'lead up (8 beats)';
      for (final (name, cell) in [
        ('its line', 'A1 $step\nB1 $step'),
        ('a colon', 'A1: $step\nB1: $step'),
        ('a line above', 'A1\n$step\nB1:\n$step'),
        ('a line above, small', 'a1\n$step\nb1.\n$step'),
        ('its line, small', 'a1 $step\nb1 $step'),
        ('one line', 'A1 $step; B1 $step'),
        ('one line, apart', 'A1; wander off (8 beats); B1; hum (8 beats)'),
        ('its line, not the one above', 'A1 $step\nA2\nB1 $step'),
        ('a bracket', 'A1) $step\nB1) $step'),
        ('a dash', 'A1 - $step\nB1 – $step'),
        ('a long dash', 'A1 — $step\nB1 — $step'),
        ('a dash typed as two', 'A1 -- $step\nB1 -- $step'),
      ]) {
        expect(labels(draftOf(cell)), [null, 'B1'], reason: name);
      }
      for (final phrase in const ['A1', 'A2', 'B1', 'B2', 'C1', 'C2']) {
        final draft = row(
          ['Winter Reel', 'english', step],
          [
            const CsvColumnMapping(CsvColumnTarget.title),
            const CsvColumnMapping(CsvColumnTarget.form),
            CsvColumnMapping.phrase(phrase),
          ],
        );
        expect(labels(draft), [
          if (phrase == 'A1') null else phrase,
        ], reason: phrase);
      }
    });

    test('goes on over the steps under it, up to a heading', () {
      const step = 'lead up (8 beats)';
      // The app would show A2 for the third step and B1 for the fifth.
      expect(
        labels(draftOf('A1 $step\n$step\n$step\nB1 $step\n$step\n$step')),
        [null, null, 'A1', 'B1', null, 'B1'],
      );
      expect(labels(draftOf('A1 $step\n$step\n— Slower —\n$step\n$step')), [
        null,
        null,
        '|',
        null,
        null,
      ]);
      // A comment is no part of the dance.
      expect(labels(draftOf('A1 $step\n$step\n» All home\n$step')), [
        null,
        null,
        '|',
        'A1',
      ]);
    });

    test('above a step is for that step', () {
      expect(
        labels(
          draftOf(
            'A1\nlead up (16 beats)\n— Slower —\nset (16 beats)\n'
            'A1\nlead up (16 beats)',
          ),
        ),
        [null, '|', null, 'A1'],
      );
    });

    test('starts a heading, for the step under it', () {
      const step = 'lead up (16 beats)';
      final draft = draftOf(
        'B1 $step\nB2 $step\n— B2 (last time) —\n$step\n$step',
      );
      expect(labels(draft), ['B1', null, '|', 'B2', 'B2']);
      expect(draft.repeatedPassages.single.start, 3);
      // However the phrase is set off from the words after it.
      for (final (heading, label) in [
        ('B2, last time', 'B2'),
        ('**B2** (last time)', 'B2'),
        ('B2 last time', 'B2'),
        ('B (last time)', 'B'),
        ('B: slower', 'B'),
        ('B2 -- slower', 'B2'),
        ('B -- slower', 'B'),
        ('B1, B2 (last time)', 'B1, B2'),
        ('B1, B2 last time', 'B1, B2'),
        ('B2, a slower one', 'B2'),
        ('A1, 8 (bars)', 'A1'),
        ('B2, C1 leads', 'B2'),
        ('B2.', 'B2'),
        ('B2)', 'B2'),
        ('B2 -', 'B2'),
        ('B2. Last time', 'B2'),
        ('B2, B2B (last time)', 'B2'),
        ('C2 (last time)', 'C2'),
        ('B1 & B2 (last time)', 'B1 & B2'),
        ('B1 & 2 (last time)', 'B1 & 2'),
        ('B', 'B'),
        ('A bow', null),
        ('A-line', null),
        ('P1. Intro', null),
      ]) {
        expect(
          labels(draftOf('A1 $step\n— $heading —\n$step')).last,
          label,
          reason: heading,
        );
      }
      // A heading without one leaves the label above it, and a comment has none.
      expect(
        labels(draftOf('— B2 (last time) —\n— Ones —\n$step\n— Twos —\n$step')),
        ['|', '|', 'B2', '|', null],
      );
      expect(labels(draftOf('A2\n— Slower —\n$step\n» B2 is next\n$step')), [
        '|',
        'A2',
        '|',
        'A2',
      ]);
      // Not over the label of the step itself, nor taken from a dancer.
      expect(labels(draftOf('— B2, slower —\nB1 $step\n— C1 leads —\n$step')), [
        '|',
        'B1',
        '|',
        null,
      ]);
    });

    test('alone between two steps of one line is no step', () {
      final draft = draftOf('— Part 1 —\nwander off; B1; hum');
      expect(labels(draft), ['|', null, 'B1']);
      // Nor in a line read part by part since it doesn't read whole.
      expect(labels(draftOf('A1  wander off; B1; hum (8 beats)')), [
        null,
        'B1',
      ]);
    });

    test('starts a step of its own, wherever it is in a line', () {
      final draft = draftOf(
        'A1 lead up (8); set (8); B1 fall back (8)\nset (8 beats); A2; hum',
      );
      expect(labels(draft), [null, null, 'B1', null, 'A2']);
      // Each with a count of its own, however it is written.
      expect(
        labels(
          draftOf(
            'A1 lead up; set (8 beats); A2: hum (8 beats)\nB1 set (8 beats)',
          ),
        ),
        [null, null, 'A2', 'B1'],
      );
      expect(
        labels(
          draftOf('A1 lead up (8 beats); A2 set; B1 hum (8 beats)\nB2 set'),
        ),
        [null, 'A2', 'B1', 'B2'],
      );
      // A label alone is no step there either.
      expect(
        labels(draftOf('A1; wander off; A2; hum (8 beats)\nB2 set (8 beats)')),
        [null, 'A2', 'B2'],
      );
      // The app's own line is one step, whatever its words are.
      expect(
        labels(draftOf('A1  wander off; B1 hum (8 beats)\nset (8 beats)')),
        [null, null],
      );
    });

    test('in brackets has only words after it', () {
      for (final form in ['english', 'contra', 'square']) {
        final step = stored(
          draftOf('[A3]  B1 wanders off (8 beats)', form: form),
        ).single;
        expect(step.phraseLabel, 'A3', reason: form);
        expect(step.params['text'], 'B1 wanders off', reason: form);
      }
      // It is nearer than one on the line above, and over all of its own line.
      final draft = draftOf(
        'A2\n[B4]  wander off (8 beats)\n'
        '[A3]  wander off (8 beats); B1 hum (8 beats)',
      );
      expect(labels(draft), ['B4', 'A3', 'A3']);
    });

    test('is shown on every step it is over, whatever is left out', () {
      final random = Random(3339);
      T one<T>(List<T> of) => of[random.nextInt(of.length)];
      for (var dance = 0; dance < 400; dance++) {
        final lines = <String>[];
        // What the source has each step under, or null where it doesn't say.
        final source = <String?>[];
        String? above;
        for (var i = 0; i < 12; i++) {
          if (random.nextInt(5) == 0) {
            lines.add(one(['— Slower —', '— Part 2 —', '» All home']));
            if (lines.last.startsWith('—')) above = null;
          }
          final label = random.nextInt(3) == 0
              ? null
              : one(['A1', 'A2', 'A3', 'B1', 'B2', 'B4', 'A1 & A2', 'C']);
          above = label ?? above;
          source.add(above);
          final count = one(['', ' (4 beats)', ' (8 beats)', ' (16 beats)']);
          lines
            ..addAll([?label])
            ..add('wander off$count');
        }
        final cell = lines.join('\n');
        final draft = draftOf(cell);
        for (final out in [
          <int>{},
          {for (var i = 0; i < draft.repeatedPassages.length; i += 2) i},
        ]) {
          final walk = TuneWalk(PhraseStructure.parse(''));
          final shown = <String>[];
          for (final figure in stored(draft.leavingOut(out))) {
            if (figure.isStep) {
              final place = walk.step(
                figure.beats,
                phraseLabel: figure.phraseLabel,
                uncounted: figure.isUncounted,
              );
              shown.add(place.labelAt(place.beat, figure.beats));
            } else {
              walk.line(endsPassage: true);
            }
          }
          expect(shown, hasLength(source.length));
          expect(shown, [
            for (final (i, label) in source.indexed) label ?? shown[i],
          ], reason: '$cell\n$out');
        }
      }
    });

    test("isn't a dancer's code, which stays in the step's words", () {
      const step = 'cast off (8 beats)';
      List<(String?, bool)> read(String cell) => [
        for (final figure in stored(draftOf(cell)))
          (
            figure.phraseLabel,
            (figure.params['text'] as String? ?? '').contains(
              RegExp(r'\b[CLR]1\b'),
            ),
          ),
      ];
      for (final cell in [
        'C1 $step\nC2 $step\nA2 $step',
        // In a B phrase it may be a couple, as in an A: nothing says that the
        // tune has a C part.
        'A1 $step\nB1 $step\nC1 $step\n$step',
        'B1\nC1 $step',
        'B1 $step\nC1 $step\nC2 $step\nB2 $step',
        'B1 $step\nC2 $step\nC1 $step',
        'B1 $step\nC3 $step\nC2 $step',
        'A1 $step\nC1 $step\nC2 $step',
        'A1 $step\nR1 $step\nL1: $step\nR1. $step',
        // Where a phrase is named another way, a step's code is none: on a line of
        // its own, or with a mark.
        'A1: $step\nB1: $step\nC1 $step\nC2 $step',
        'A1 $step\nB1) $step\nC1 $step\nC2 $step',
        'A1  $step\nB1  $step\nC1 $step\nC2 $step',
        'A1 $step\nB2 - C1 $step',
        'A1 $step\nB2\n$step\nC1 $step\nC2 $step',
        'B1 $step\nB2 $step\nA3\n$step\nB3 $step\nC1 $step\nC2 $step',
        'B1 & C1 $step',
      ]) {
        final figures = read(cell);
        expect(
          [
            for (final (label, _) in figures)
              if (label != null && RegExp('[CLR]').hasMatch(label)) label,
          ],
          isEmpty,
          reason: cell,
        );
        expect(
          figures.where((figure) => figure.$2),
          hasLength(RegExp(r'\b[CLR]1\b').allMatches(cell).length),
          reason: cell,
        );
      }
      expect(labels(draftOf('A1 $step\nB1 $step\nC1 $step\n$step')), [
        null,
        'B1',
        null,
        'B1',
      ]);
      expect(labels(draftOf('A1 $step\nB2 - C1 $step')), [null, 'B2']);
      expect(
        labels(draftOf('A1 $step\nB1 $step\nC2 corner set\nC1 & C2 set')),
        [null, 'B1', null, null],
      );
    });

    test('is a C phrase after a B, with a C2, or with a mark', () {
      const step = 'cast off (16 beats)';
      expect(labels(draftOf('A1 $step\nB1 $step\nC1 $step\n$step\nC2 $step')), [
        null,
        'B1',
        'C1',
        'C1',
        'C2',
      ]);
      // One C phrase may be named above its step.
      expect(labels(draftOf('A1 $step\nB1 $step\nC1\n$step\nC2 $step')), [
        null,
        'B1',
        'C1',
        'C2',
      ]);
      // A label twice, and a comment, change nothing.
      expect(
        labels(draftOf('B1 $step\n» All home\nC1 $step\nC1 $step\nC2 $step')),
        ['B1', '|', 'C1', 'C1', 'C2'],
      );
      // So it is in another ending, which has only a C phrase.
      expect(
        labels(
          draftOf(
            'A1 $step\nB1 $step\nC1 $step\nC2 $step\n— Last time —\n'
            'C2 $step',
          ),
        ),
        [null, 'B1', 'C1', 'C2', '|', 'C2'],
      );
      // The next part is another tune.
      expect(
        labels(
          draftOf(
            'A1 $step\nB1 $step\nC1 $step\nC2 $step\n— Part 2 —\n'
            'A1 $step\nC1 $step',
          ),
        ).last,
        'A1',
      );
      // Nor does the C part of one tune say anything of the next's.
      expect(
        labels(
          draftOf(
            'B1 $step\nC1 $step\nC2 $step\n— Part 2 —\nA1 $step\n'
            'B1 $step\n— Last time —\nC2 $step',
          ),
        ),
        ['B1', 'C1', 'C2', '|', 'A1', 'B1', '|', null],
      );
      expect(labels(draftOf('A1 $step\nC1: $step')), [null, 'C1']);
      expect(labels(draftOf('A1 $step\nC1\n$step')), [null, 'C1']);
      expect(labels(draftOf('A1 $step\nC1 & C2: $step')), [null, 'C1 & C2']);
    });

    test('names several phrases', () {
      final draft = draftOf('B1 & B2\nlead up (16 beats)');
      expect(labels(draft), ['B1 & B2']);
      for (final label in ['B1 & B2', 'B1+2', 'B1-B2', 'B1/2']) {
        expect(labels(draftOf('$label: lead up (16 beats)')), [
          label,
        ], reason: label);
        expect(labels(draftOf('$label lead up (16 beats)')), [
          label,
        ], reason: label);
      }
      expect(labels(draftOf('B1 - B2 lead up (16 beats)')), ['B1 - B2']);
      expect(labels(draftOf('B1, B2: lead up (16 beats)')), ['B1, B2']);
      final dashed = draftOf('B1 & B2 - lead up (16 beats)');
      expect(labels(dashed), ['B1 & B2']);
      expect(stored(dashed).single.move, isNot(customMoveId));
      // A number apart counts dancers or hands.
      for (final words in ['& 2 couples wander off', '/ 2 hands wander off']) {
        final step = stored(draftOf('B1 $words (16 beats)')).single;
        expect(step.phraseLabel, 'B1');
        expect(step.params['text'], words);
      }
    });

    test('is dropped in a contra and a square dance', () {
      for (final form in ['contra', 'square']) {
        final draft = draftOf(
          'A1\nlead up (8 beats)\nB2\nlead up (8 beats)\n— Last time —\n'
          'B2: lead up (8 beats)',
          form: form,
        );
        expect(labels(draft), [null, null, '|', null], reason: form);
        // A cell reads as it does without the label.
        for (final cell in [
          '(16) balance; swing',
          'balance; swing (16 beats)',
          'A2 balance; B1 swing',
          'balance; swing\n» All home',
          'swing\nbalance; swing',
        ]) {
          expect(
            stored(draftOf('A1\n$cell', form: form)),
            stored(draftOf(cell, form: form)),
            reason: '$form: $cell',
          );
        }
        expect(stored(draft), hasLength(4), reason: form);
        expect(draft.repeatedPassages, isEmpty, reason: form);
      }
    });

    test("isn't added to a dance that comes back from its own export", () {
      final step = customFigure('wander off', beats: 8);
      final dance = Dance(
        id: 'd1',
        title: 'Winter Reel',
        form: DanceForm.ecd,
        meter: '2/2',
        formation: const Formation(FormationShape.dupleProper),
        figures: [
          figureLineOf(FigureLineKind.heading, text: 'Part 1'),
          for (var i = 0; i < 5; i++) step,
          step.withStepMarks(uncounted: false, phraseLabel: 'B2'),
          figureLineOf(FigureLineKind.heading, text: 'Last time'),
          step.withStepMarks(uncounted: true, phraseLabel: 'A1'),
        ],
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      );
      final renderer = FigureRenderer(shippedTaxonomies.anyForm);
      final cell = danceCardFigureLines(
        dance,
        DanceCardContent.build(
          dance,
          dialect: Dialect.canonical,
          authorNames: const [],
          formationLabel: '',
          statusLabel: '',
          renderer: renderer,
        ),
        renderer: renderer,
      ).join('\n');
      final draft = row(
        ['Winter Reel', 'english', '2/2', cell],
        const [
          CsvColumnMapping(CsvColumnTarget.title),
          CsvColumnMapping(CsvColumnTarget.form),
          CsvColumnMapping(CsvColumnTarget.meter),
          CsvColumnMapping(CsvColumnTarget.figures),
        ],
      );
      List<Object?> kept(List<Figure> figures) => [
        for (final figure in figures)
          (
            figure.lineKind,
            figure.beats,
            figure.isUncounted,
            figure.phraseLabel,
          ),
      ];
      expect(
        kept(stored(draft)),
        kept((dance.figuresSource as DecodedFigures).figures),
        reason: cell,
      );
      // It is left out already.
      expect(draft.repeatedPassages, isEmpty);
      // Its counts are in bars, which nothing turns into beats where the row has
      // no meter. Then the labels it came with are kept.
      expect(labels(draftOf(cell)), [
        '|',
        null,
        null,
        'A2',
        null,
        'B1',
        'B2',
        '|',
        'A1',
      ]);
    });
  });

  group('a passage that uses a phrase again', () {
    final whole = tune(['A1', 'A2', 'B1', 'B2']);

    List<(int, int, String, String, int, int)> asked(String cell) => [
      for (final p in draftOf(cell).repeatedPassages)
        (p.start, p.end, p.label, p.opening, p.steps, p.beats),
    ];

    test('is asked about, under a heading or a comment', () {
      const step = 'B2  cast off (8 beats)\nset (8 beats)';
      expect(asked('$whole\n— Last time —\n$step'), [
        (5, 7, 'B2', 'Last time', 2, 16),
      ]);
      expect(asked('$whole\n» Last time\nB1  cast off (8 beats)'), [
        (5, 6, 'B1', 'Last time', 1, 8),
      ]);
      // Up to the next one, and each on its own.
      expect(asked('$whole\n— Last time —\n$step\n— Encore —\n$step'), [
        (5, 7, 'B2', 'Last time', 2, 16),
        (8, 10, 'B2', 'Encore', 2, 16),
      ]);
      // Once, by its first label.
      expect(asked('$whole\n— Last time —\nB1  set (8 beats)\n$step'), [
        (5, 8, 'B1', 'Last time', 3, 24),
      ]);
    });

    test('goes on under a heading past a comment', () {
      const step = 'B2  cast off (8 beats)';
      expect(
        asked(
          '$whole\n— Last time —\n» slowly\n$step\n» All home\nset (4 beats)',
        ),
        [(5, 9, 'B2', 'Last time', 2, 12)],
      );
      // A comment's goes to the next one, and is asked about once.
      expect(
        asked(
          '$whole\n» Again\nB1  cast off (8 beats)\n» All home\nset (4 beats)',
        ),
        [(5, 6, 'B1', 'Again', 1, 8)],
      );
      expect(asked('$whole\n— Last time —\n$step\n» or\n$step'), [
        (5, 8, 'B2', 'Last time', 2, 16),
      ]);
      expect(
        asked('$whole\n— Last time —\n$step\n» or\nB1  cast off (8 beats)'),
        [(5, 8, 'B2', 'Last time', 2, 16)],
      );
      // Under a heading that is no passage, a comment opens its own.
      expect(asked('$whole\n— Coda —\nC1: set\n» or\n$step'), [
        (7, 8, 'B2', 'or', 1, 8),
      ]);
    });

    test('is found by the phrases that a label for several names', () {
      for (final (name, cell) in [
        ('one again', 'A1 & A2: $_step\nB1  $_step\n— Encore —\nA2  $_step'),
        ('shortened', 'A1+2 $_step\nB1  $_step\n— Encore —\nA2  $_step'),
        ('several', 'A1  $_step\nA2  $_step\n— Encore —\nA1 & A2: $_step'),
        ('the same', 'A1+2 $_step\n— Encore —\nA2  $_step'),
      ]) {
        expect(asked(cell), hasLength(1), reason: name);
      }
      expect(asked('A1+2 $_step\n» All home\nA2  $_step'), isEmpty);
      expect(asked('A1+2 $_step\n— Then —\nB1 & B2: $_step'), isEmpty);
    });

    test("isn't asked about when it is more of the dance", () {
      for (final cell in [
        // The labels go on, or start again in a numbered part.
        '$whole\n— Slower —\nC1  cast off (16 beats)',
        '— Part 1 —\n$whole\n— Part 2 —\n$whole',
        '— First Figure —\n$whole\n— Second Figure —\n$whole',
        // A turn that is a figure, not a time through.
        '— Part 1 —\n$whole\n— Part 2: turn single —\n$whole',
        '— Part 1 —\n$whole\n— Part 2 (two-hand turns) —\n$whole',
        // One label twice, with only a comment between.
        'B1  set (8 beats)\n» All home\nB1  cast off (8 beats)',
        // Nothing opens it, or nothing says where in the tune it is.
        '$whole\nB2  cast off (8 beats)',
        '$whole\n— Last time —\ncast off (8 beats)',
        // It has no count to leave out.
        '$whole\n— Last time —\nB2  cast off',
      ]) {
        expect(asked(cell), isEmpty, reason: cell);
      }
      // The control: a heading that says which time through numbers no part.
      for (final heading in [
        '3 (last time)',
        '2nd, 4th',
        '2nd and 4th',
        '1st, 3rd turns',
        'Part 2 (last turn)',
        'Part 2 (alternate)',
      ]) {
        expect(asked('$whole\n— $heading —\nB2  cast off (8 beats)'), [
          (5, 6, 'B2', heading, 1, 8),
        ], reason: heading);
      }
    });

    test('counts unless it is left out, and its labels follow', () {
      final cell =
          '$whole\n— Last time —\nB2  cast off (8 beats)\nset (8 beats)\n'
          '— Afterwards —\nlead up (16 beats)';
      final draft = draftOf(cell);
      expect(draft.leftOut, isEmpty);
      expect(stored(draft).any((figure) => figure.isUncounted), isFalse);
      // Counted, it is where the tune comes round to A1, so it needs its label,
      // and the step after that label is in B2 too.
      expect(labels(draft).sublist(4), ['|', 'B2', null, '|', null]);

      final out = draft.leavingOut({0});
      expect(out.leftOut, {0});
      expect(
        [for (final figure in stored(out)) figure.isUncounted],
        [for (final i in Iterable<int>.generate(9)) i == 5 || i == 6],
      );
      int counted(StructuredDraft draft) =>
          stored(draft).fold(0, (beats, figure) => beats + figure.countedBeats);
      expect(counted(draft) - counted(out), 16);
      // Left out, it is another way to dance the B2 above it.
      expect(labels(out).sublist(4), ['|', null, null, '|', null]);
      // A label that such a place doesn't give it is kept.
      expect(
        labels(
          draftOf('$whole\n— Last time —\nB1  set (8 beats)').leavingOut({0}),
        ).last,
        'B1',
      );
      // And back again.
      expect(stored(out.leavingOut(const {})), stored(draft));
      // Said of a copy, too.
      expect(
        stored(draft.copyWith(authorNames: const ['Pat']).leavingOut({0})),
        stored(out),
      );
    });
  });
}
