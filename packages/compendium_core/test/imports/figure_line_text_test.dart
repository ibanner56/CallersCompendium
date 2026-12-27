import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:test/test.dart';

import '../figure_lines_support.dart';
import '../storage/test_database.dart';

/// How a dance's text and spreadsheet exports write a heading, a comment and a
/// diagram, and that each import reads them back (ADR-014 §7).
void main() {
  String asWritten(String text) => text;

  Figure swing([String? note]) =>
      testFigure(move: 'swing', params: const {'beats': 16}, note: note);
  Figure circle() => testFigure(move: 'circle', params: const {'beats': 8});

  /// Every kind of line, with the shapes that are hard to write as text: words
  /// on several lines with a blank one among them, a picture whose spacing is
  /// part of it, a picture alone, a caption alone, and notes.
  final hard = <String, Figure>{
    'a heading': headingLine('Part 2'),
    'a heading on two lines': headingLine('Part 2\nSecond time'),
    'a heading with a note': headingLine(
      'Part 2',
    ).copyWith(note: 'Slower\nand softer'),
    'a heading that reads as a phrase label': headingLine('A1'),
    'a heading that reads as a count': headingLine('(8) bars'),
    'a comment': commentLine('All home'),
    'a comment that reads as a detail': commentLine('Music: slow'),
    'a comment that reads as a list': commentLine('- first; second'),
    'a comment on several lines': commentLine('All home\n\nand face the top'),
    'a comment with a note': commentLine('All home').copyWith(note: 'Bow'),
    'a picture': diagramLine(sampleDrawing),
    'a captioned picture': diagramLine(
      sampleDrawing,
      caption: 'The lines\nafter the cast',
    ),
    'a picture whose rows look like marks': diagramLine(
      '┌ x\n│ x\n└\n— x —\n» x\n#\n---\nA1',
    ),
    'a caption alone': diagramLine('', caption: 'Everyone home'),
    'a picture with a note': diagramLine('x o').copyWith(note: 'Wide sets'),
  };

  /// What [line] should come back as: a caption alone has no empty picture.
  Figure stored(Figure line) => figureLineOf(
    line.lineKind!,
    text: line.lineText,
    drawing: line.drawing,
  ).copyWith(note: line.note);

  group('written and read back', () {
    for (final MapEntry(key: name, value: line) in hard.entries) {
      test(name, () {
        final rows = figureLineToText(line, words: asWritten);
        expect(rows, isNotEmpty);
        // Among other lines, so it neither takes one nor leaves one behind.
        final all = ['before', ...rows, 'after'];
        final read = readFigureLineText(all, 1, words: asWritten)!;
        expect(read.line, stored(line));
        expect(all[read.end], 'after');
        // Each on a line of its own, whatever its words hold.
        expect(rows.where((row) => row.contains('\n')), isEmpty);
      });
    }

    test('two lines beside each other stay two', () {
      for (final first in hard.values) {
        for (final second in hard.values) {
          final rows = [
            ...figureLineToText(first, words: asWritten),
            ...figureLineToText(second, words: asWritten),
          ];
          final one = readFigureLineText(rows, 0, words: asWritten)!;
          expect(one.line, stored(first));
          final two = readFigureLineText(rows, one.end, words: asWritten)!;
          expect(two.line, stored(second));
          expect(two.end, rows.length);
        }
      }
    });

    test('what the lines look like', () {
      expect(figureLineToText(headingLine('Part 2'), words: asWritten), [
        '— Part 2 —',
      ]);
      expect(
        figureLineToText(commentLine('All home\nFace up'), words: asWritten),
        ['» All home', '│ Face up'],
      );
      expect(
        figureLineToText(
          diagramLine('  ↓ M1\n\nW1', caption: 'Facing down'),
          words: asWritten,
        ),
        ['┌ Facing down', '│   ↓ M1', '│', '│ W1', '└'],
      );
    });

    test('a heading or a comment that is a note alone is a comment', () {
      for (final line in [
        headingLine('').copyWith(note: 'From memory\n\nAsk Pat'),
        commentLine(' ').copyWith(note: 'From memory\nAsk Pat'),
      ]) {
        final rows = figureLineToText(line, words: asWritten);
        expect(rows, ['» From memory', '│ Ask Pat']);
        // Not the note of the line above, which an indented line would be.
        expect(
          readFigureLineText(rows, 0, words: asWritten)!.line,
          commentLine('From memory\nAsk Pat'),
        );
      }
    });

    test('a step, and a line that holds nothing, write nothing', () {
      for (final nothing in [
        swing(),
        customFigure('Part 2'),
        headingLine('  '),
        commentLine(''),
        diagramLine(' \n '),
      ]) {
        expect(figureLineToText(nothing, words: asWritten), isEmpty);
      }
    });

    test('role words are replaced in the words, never in the picture', () {
      final rows = figureLineToText(
        diagramLine('role1 x', caption: 'role1 up').copyWith(note: 'role1 in'),
        words: (text) => text.replaceAll('role1', 'lark'),
      );
      expect(rows, ['┌ lark up', '│ role1 x', '└', '    » lark in']);
      final read = readFigureLineText(
        ['┌ lark up', '│ lark x', '└', '    » lark in'],
        0,
        words: (text) => text.replaceAll('lark', 'role1'),
      )!.line!;
      expect(
        (read.lineText, read.drawing, read.note),
        ('role1 up', 'lark x', 'role1 in'),
      );
    });
  });

  group('an ordinary line is not one', () {
    for (final line in [
      'Circle left',
      'A1  partner swing (8 beats)',
      '—',
      '— —',
      '— — —',
      '— — — — —',
      '— - —',
      '— Part 2',
      'Part 2 —',
      '—Part 2—',
      '--- Part 2 ---',
      '»',
      '»All home«',
      // The top, a row and the foot of a table drawn in text.
      '┌───┬───┐',
      '│ A1 │ swing │',
      '└───┴───┘',
      '└',
      '',
    ]) {
      test('"$line"', () {
        expect(readFigureLineText([line], 0, words: asWritten), isNull);
        expect(opensFigureLine(line), isFalse);
      });
    }
  });

  test('a diagram that lost its end stops at the next step', () {
    final rows = ['┌', '│ x o', 'A1  circle left'];
    final read = readFigureLineText(rows, 0, words: asWritten)!;
    expect(read.line, diagramLine('x o'));
    expect(read.end, 2);
  });

  test('an empty diagram is read past and gives no line', () {
    final read = readFigureLineText(
      ['┌', '│  ', '└', 'x'],
      0,
      words: asWritten,
    );
    expect(read!.line, isNull);
    expect(read.end, 3);
  });

  group('a whole dance comes back from its exports', () {
    final figures = [
      headingLine('Part 1'),
      swing('End facing down'),
      commentLine('All home\nand face the top'),
      circle(),
      diagramLine(sampleDrawing, caption: 'role1s are where they began'),
      headingLine('Part 2').copyWith(note: 'Slower'),
      diagramLine('x o'),
      circle(),
      commentLine('role2s lead the next one'),
    ];

    late CompendiumDatabase db;
    late ImportPipeline pipeline;
    setUp(() {
      db = openTestDatabase();
      pipeline = ImportPipeline(
        DanceRepository(db, shippedTaxonomies.anyForm),
        ChoreographerRepository(db),
      );
    });
    tearDown(() => db.close());

    Dance danceOf(List<Figure> figures, DanceForm form) => Dance(
      id: 'd1',
      title: 'The Paper Lantern',
      form: form,
      formation: Formation(offeredFormationShapes(form).first),
      figures: figures,
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
    );

    String exported(Dance dance, Dialect dialect) => danceToPlainText(
      dance,
      dialect: dialect,
      authorNames: const ['Pat Example'],
      formationLabel: dance.formation.shape.name,
      statusLabel: 'Active',
    );

    /// The figures cell the dances spreadsheet writes.
    String cellOf(Dance dance, Dialect dialect) {
      final renderer = FigureRenderer(shippedTaxonomies.anyForm);
      return danceCardFigureLines(
        dance,
        DanceCardContent.build(
          dance,
          dialect: dialect,
          authorNames: const [],
          formationLabel: '',
          statusLabel: '',
          renderer: renderer,
        ),
        renderer: renderer,
      ).join('\n');
    }

    Future<ImportBatchResult> planned(
      List<List<String>> rows,
      List<CsvColumnMapping> columns,
      Dialect dialect,
    ) => pipeline.plan(
      CsvAdapter(),
      ImportRequest(
        payload: encodeCsv(rows),
        options: {
          CsvAdapter.mappingOption: CsvImportMapping(
            separator: ',',
            hasHeader: true,
            columns: columns,
            vocabulary: CsvValueVocabulary(
              dialects: DialectsByForm.all(dialect),
            ),
          ),
        },
      ),
    );

    Future<List<Figure>> imported(
      List<List<String>> rows,
      List<CsvColumnMapping> columns,
      Dialect dialect,
    ) async {
      final batch = await planned(rows, columns, dialect);
      final dance = batch.records.single.draft.dance;
      return (dance.figuresSource as DecodedFigures).figures;
    }

    Future<List<Figure>> fromSpreadsheet(Dance dance, Dialect dialect) =>
        imported(
          [
            ['Title', 'Type', 'Figures'],
            [dance.title, dance.form.name, cellOf(dance, dialect)],
          ],
          const [
            CsvColumnMapping(CsvColumnTarget.title),
            CsvColumnMapping(CsvColumnTarget.form),
            CsvColumnMapping(CsvColumnTarget.figures),
          ],
          dialect,
        );

    Future<List<Figure>> fromTextFile(String text, Dialect dialect) async {
      final dances = readTextDocument(text);
      expect(dances, hasLength(1));
      final rows = readCsv(textDocumentToCsv(dances));
      return imported(
        rows,
        textDocumentDefaultColumns(rows.first, [
          for (final header in rows.first)
            CsvColumnMapping(
              header == 'Type' ? CsvColumnTarget.form : CsvColumnTarget.ignore,
            ),
        ]),
        dialect,
      );
    }

    /// Every line back as it was, in the stored words, in its place among as
    /// many steps. The steps are contra's, so only a contra dance reads each
    /// as itself.
    void expectSame(List<Figure> read, DanceForm form) {
      Object? key(Figure figure) => !figure.isStep
          ? figure
          : form == DanceForm.contra
          ? (figure.move, figure.beats, figure.note)
          : ('a step', figure.note);
      expect(
        [for (final figure in read) key(figure)],
        [for (final figure in figures) key(figure)],
      );
    }

    for (final form in DanceForm.values) {
      for (final dialect in [Dialect.larksRobins, Dialect.leadsFollows]) {
        final reader = '${form.name}, ${dialect.name}';
        test('from a spreadsheet: $reader', () async {
          expectSame(
            await fromSpreadsheet(danceOf(figures, form), dialect),
            form,
          );
        });

        test('from a text file: $reader', () async {
          expectSame(
            await fromTextFile(
              exported(danceOf(figures, form), dialect),
              dialect,
            ),
            form,
          );
        });
      }
    }

    test("a step's note of several lines is one note", () async {
      final dance = danceOf([
        swing('End facing down\n\n— slowly —\r\n- and softly'),
        circle(),
      ], DanceForm.contra);
      for (final read in [
        await fromSpreadsheet(dance, Dialect.canonical),
        await fromTextFile(
          exported(dance, Dialect.canonical),
          Dialect.canonical,
        ),
      ]) {
        expect(
          [for (final figure in read) (figure.move, figure.note)],
          [
            ('swing', 'End facing down; — slowly —; - and softly'),
            ('circle', null),
          ],
        );
      }
    });

    test('and is saved as it was read', () async {
      final dance = danceOf(figures, DanceForm.ecd);
      final batch = await planned(
        [
          ['Title', 'Figures'],
          [dance.title, cellOf(dance, Dialect.larksRobins)],
        ],
        const [
          CsvColumnMapping(CsvColumnTarget.title),
          CsvColumnMapping(CsvColumnTarget.figures),
        ],
        Dialect.larksRobins,
      );
      final session = await pipeline.commit(
        batch,
        now: DateTime.utc(2026),
        newId: () => 'saved',
      );
      final id = session.insertedDanceIds.single;
      final saved = await DanceRepository(
        db,
        shippedTaxonomies.anyForm,
      ).getById(id);
      expectSame(
        (saved!.figuresSource as DecodedFigures).figures,
        DanceForm.ecd,
      );
    });

    test('a dance that opens with each kind of line', () async {
      for (final first in hard.values) {
        final dance = danceOf([first, swing()], DanceForm.contra);
        for (final read in [
          await fromSpreadsheet(dance, Dialect.canonical),
          await fromTextFile(
            exported(dance, Dialect.canonical),
            Dialect.canonical,
          ),
        ]) {
          expect(read.first, stored(first));
          expect(read.last.move, 'swing');
          expect(read, hasLength(2));
        }
      }
    });

    test('a free-form square of steps alone', () async {
      final dance = danceOf([
        swing('Gently'),
        customFigure('4 ladies chain'),
        circle(),
      ], DanceForm.square).copyWith(freeForm: true);
      final text = exported(dance, Dialect.canonical);
      expect(text, isNot(contains('A1')));
      final read = await fromTextFile(text, Dialect.canonical);
      expect([for (final figure in read) figure.note], ['Gently', null, null]);
    });

    // A free-form square is exported with no phrase labels (ADR-007 §8.1).
    test('a text file of steps with no phrase labels', () async {
      for (final line in [
        headingLine('Part 2'),
        commentLine('All home'),
        diagramLine('x o'),
      ]) {
        for (final figures in [
          [swing(), line, circle()],
          [line, swing(), circle()],
          [swing(), circle(), line],
          // A figure that starts with a count is no end of the list.
          [swing(), customFigure('4 ladies chain'), line, circle()],
        ]) {
          final dance = danceOf(
            figures,
            DanceForm.square,
          ).copyWith(freeForm: true);
          final text = exported(dance, Dialect.canonical);
          expect(text, isNot(contains('A1')));
          final read = await fromTextFile(text, Dialect.canonical);
          expect(
            [for (final figure in read) figure.isStep ? 'a step' : figure],
            [for (final figure in figures) figure.isStep ? 'a step' : figure],
          );
        }
      }
    });

    test('a one-line cell that lists figures is read part by part', () async {
      Future<List<Object?>> read(String cell) async => [
        for (final figure in await imported(
          [
            ['Title', 'Figures'],
            ['The Paper Lantern', cell],
          ],
          const [
            CsvColumnMapping(CsvColumnTarget.title),
            CsvColumnMapping(CsvColumnTarget.figures),
          ],
          Dialect.larksRobins,
        ))
          figure.isStep ? figure.move : figure,
      ];
      expect(await read('» slow start; partner swing; circle left'), [
        commentLine('slow start'),
        'swing',
        'circle',
      ]);
      expect(await read('— Part 1 —; partner swing (8); — Part 2 —'), [
        headingLine('Part 1'),
        'swing',
        headingLine('Part 2'),
      ]);
      // The heading is whole in its part, whatever the others are.
      expect(await read('— Part 1 —; do the odd thing; — Part 2 —'), [
        headingLine('Part 1'),
        customMove,
        headingLine('Part 2'),
      ]);
      expect(await read('partner swing; » all home; circle left'), [
        'swing',
        commentLine('all home'),
        'circle',
      ]);
      // With no figure in it, the line is the comment's own words.
      expect(await read('» Smile; then rest'), [
        commentLine('Smile; then rest'),
      ]);
      expect(await read('— Heads; then sides —'), [
        headingLine('Heads; then sides'),
      ]);
    });

    test('a lone free-text step keeps its semicolon beside any line', () async {
      for (final form in DanceForm.values) {
        for (final line in [
          headingLine('Part 1'),
          commentLine('All home'),
          diagramLine('x o'),
        ]) {
          for (final text in [
            'wander off; find a friend',
            'circle left; mystery; swing',
          ]) {
            final step = customFigure(text, beats: 8);
            for (final figures in [
              [line, step],
              [step, line],
            ]) {
              final dance = danceOf(figures, form);
              for (final read in [
                await fromSpreadsheet(dance, Dialect.canonical),
                await fromTextFile(
                  exported(dance, Dialect.canonical),
                  Dialect.canonical,
                ),
              ]) {
                expect(
                  [
                    for (final figure in read)
                      figure.isStep ? figure.params['text'] : figure,
                  ],
                  [for (final figure in figures) figure.isStep ? text : figure],
                );
                // An English count is in bars, read only beside a meter.
                if (form != DanceForm.ecd) {
                  expect(
                    [
                      for (final figure in read)
                        if (figure.isStep) figure.beats,
                    ],
                    [8],
                  );
                }
              }
            }
          }
        }
      }
    });

    test('a text file of headings alone', () async {
      final only = [headingLine('Part 1'), headingLine('Part 2')];
      expect(
        await fromTextFile(
          exported(danceOf(only, DanceForm.contra), Dialect.canonical),
          Dialect.canonical,
        ),
        only,
      );
    });

    test('a step\'s own note that starts with a mark stays its note', () async {
      for (final note in ['» gently', '— slowly —', '┌ x', '│ x']) {
        final step = swing(note);
        expect(
          await fromSpreadsheet(
            danceOf([step, circle()], DanceForm.contra),
            Dialect.canonical,
          ),
          [
            isA<Figure>().having((f) => f.note, 'note', note),
            isA<Figure>().having((f) => f.move, 'move', circle().move),
          ],
          reason: note,
        );
      }
    });

    group("a step's marks", () {
      Figure marked(
        String move,
        int beats, {
        String? label,
        bool uncounted = false,
        String? note,
        bool progression = false,
      }) => testFigure(
        move: move,
        params: {'beats': beats},
        note: note,
        progression: progression,
      ).withStepMarks(uncounted: uncounted, phraseLabel: label);

      List<Object?> keys(List<Figure> figures) => [
        for (final figure in figures)
          figure.isStep
              ? (
                  figure.move,
                  figure.beats,
                  figure.isUncounted,
                  figure.phraseLabel,
                  figure.progression,
                )
              : figure,
      ];

      // Labels that move the place, that don't, and that hold for a later
      // step; two endings, one on a joined line; and a mark on every kind of
      // step a line holds.
      final marks = [
        headingLine('Part 1'),
        marked('circle', 8),
        marked('star', 8),
        marked('swing', 8, label: 'A3'),
        marked('circle', 8),
        marked('star', 16, label: 'B2'),
        commentLine('Every second time'),
        marked('swing', 16, uncounted: true),
        commentLine('Last time'),
        marked('circle', 8, uncounted: true, label: 'Tag'),
        marked('star', 0, uncounted: true),
        marked('swing', 8, uncounted: true, progression: true),
        marked('circle', 8, label: '2nd A1, slowly'),
      ];

      test('what their lines look like', () {
        expect(
          cellOf(danceOf(marks, DanceForm.contra), Dialect.larksRobins),
          '— Part 1 —\n'
          'A1  circle left 3 places (8 beats)\n'
          'A1  star left 4 places (8 beats)\n'
          '[A3]  partner swing (8 beats)\n'
          '[A3]  circle left 3 places (8 beats)\n'
          '[B2]  star left 4 places (16 beats)\n'
          '» Every second time\n'
          '[B2]  partner swing (16 beats, not counted)\n'
          '» Last time\n'
          '[Tag]  circle left 3 places; star left 4 places (8 beats, not counted)\n'
          '[Tag]  partner swing (8 beats, not counted) ¶\n'
          '[2nd A1, slowly]  circle left 3 places (8 beats)',
        );
      });

      for (final dialect in [Dialect.larksRobins, Dialect.leadsFollows]) {
        test('from a spreadsheet: ${dialect.name}', () async {
          final dance = danceOf(marks, DanceForm.contra);
          expect(keys(await fromSpreadsheet(dance, dialect)), keys(marks));
        });

        test('from a text file: ${dialect.name}', () async {
          final text = exported(danceOf(marks, DanceForm.contra), dialect);
          expect(keys(await fromTextFile(text, dialect)), keys(marks));
        });
      }

      test('with a note, from a spreadsheet', () async {
        final figures = [
          marked('swing', 16, uncounted: true, label: 'A3', note: 'Slowly'),
          marked('circle', 8),
        ];
        final read = await fromSpreadsheet(
          danceOf(figures, DanceForm.contra),
          Dialect.canonical,
        );
        expect(keys(read), keys(figures));
        expect(read.first.note, 'Slowly');
      });

      test('are not read from a note, whose words are all kept', () async {
        const notes = [
          '[Pat]  go twice (2 times)',
          'Or balance first (4 beats, not counted)',
          '[Pat]  go twice, not counted',
        ];
        for (final note in notes) {
          final figures = [marked('swing', 16, note: note), marked('star', 8)];
          final read = await fromSpreadsheet(
            danceOf(figures, DanceForm.contra),
            Dialect.canonical,
          );
          expect(keys(read), keys(figures), reason: note);
          expect(read.first.note, note);
        }
      });

      test("are not read from a source's line with no count of ours", () async {
        for (final cell in [
          '[Pat]  go twice (2 times)',
          'A1  walk (8 beats)\n[Pat]  go twice (2 times)',
        ]) {
          final read = await imported(
            [
              ['Title', 'Figures'],
              ['Winter Reel', cell],
            ],
            const [
              CsvColumnMapping(CsvColumnTarget.title),
              CsvColumnMapping(CsvColumnTarget.figures),
            ],
            Dialect.canonical,
          );
          expect(read.last.params['text'], contains('[Pat]'), reason: cell);
          expect(read.last.phraseLabel, isNull);
        }
      });

      test('in a cell of one line', () async {
        final figure = marked('swing', 16, uncounted: true, label: 'A3');
        final dance = danceOf([figure], DanceForm.contra);
        for (final read in [
          await fromSpreadsheet(dance, Dialect.canonical),
          await fromTextFile(
            exported(dance, Dialect.canonical),
            Dialect.canonical,
          ),
        ]) {
          expect(keys(read), keys([figure]));
        }
      });

      test('steps joined on a line share them, so others stay apart', () {
        String cell(List<Figure> figures) =>
            cellOf(danceOf(figures, DanceForm.contra), Dialect.canonical);
        final first = marked('circle', 8);
        // The control: two that agree are joined.
        expect(cell([first, marked('star', 0)]), isNot(contains('\n')));
        expect(
          cell([first, marked('star', 0, uncounted: true)]).split('\n'),
          hasLength(2),
        );
        expect(
          cell([first, marked('star', 0, label: 'A3')]).split('\n'),
          hasLength(2),
        );
      });

      test('the set-list layout has the labels and no counts', () {
        final dance = danceOf([
          marked('swing', 16, label: 'A3', uncounted: true),
        ], DanceForm.contra);
        final renderer = FigureRenderer(shippedTaxonomies.anyForm);
        expect(
          danceCardFigureLines(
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
            compact: true,
          ),
          ['A3', 'partner swing'],
        );
      });

      test('are read only from a line that ends with a count', () {
        for (final line in [
          '[A3]  partner swing',
          'swing, not counted',
          '(8 beats, not counted) swing',
          '[A3] partner swing (8)',
          '[Reel]  From an old book of dances (1998)',
          'swing (slowly, not counted)',
        ]) {
          final read = readStepMarks(line);
          expect(read.line, line);
          expect((read.uncounted, read.phraseLabel), (false, null));
        }
        final read = readStepMarks(
          '[Tag]  swing (4½ Takte, NICHT mitgezählt) ¶',
          notCounted: {', nicht mitgezählt'},
        );
        expect(read.line, 'swing (4½ Takte) ¶');
        expect((read.uncounted, read.phraseLabel), (true, 'Tag'));
      });
    });

    test('a dance of one line alone', () async {
      for (final only in hard.values) {
        final dance = danceOf([only], DanceForm.ecd);
        expect(await fromSpreadsheet(dance, Dialect.canonical), [stored(only)]);
      }
    });

    test('the text added to a dance in the editor', () {
      final text = cellOf(
        danceOf(figures, DanceForm.contra),
        Dialect.larksRobins,
      );
      final read = splitFigureTextLines(
        text,
        dropPhraseLabels: true,
        words: (text) => canonicalizeText(text, Dialect.larksRobins),
      ).lines;
      expect(
        [for (final line in read) ?line.line],
        [
          for (final figure in figures)
            if (!figure.isStep) figure,
        ],
      );
    });
  });
}
