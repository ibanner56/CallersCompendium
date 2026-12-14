import 'dart:convert';

import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/src/imports/square_name_reader.dart';
import 'package:test/test.dart';

/// ADR-010 §9: the name-only square reader (the maintainer, 14 December
/// 2026, #2903 comment 7691973473, decision 1). A line that is just a square
/// call's name reads as that call, as a square dance's own first pass and as
/// a lender to contra and English dances, until ADR-007 phase 3 gives
/// squares a grammar of their own.
///
/// Other sessions edit the taxonomies, so each test first checks what it
/// relies on of them (its positive control).
void main() {
  final contra = shippedTaxonomies.forForm(DanceForm.contra);
  final ecd = shippedTaxonomies.forForm(DanceForm.ecd);
  final square = shippedTaxonomies.forForm(DanceForm.square);

  // Squares do not borrow or lend in this build (ADR-010 §4.8); these
  // counterparts let a test read with all three forms.
  final withSquares = FigureCounterparts(
    borrowingForms: DanceForm.values.toSet(),
  );

  List<String> moves(List<Figure> figures) => [
    for (final f in figures)
      f.isContainer
          ? '${f.move}(${moves(f.subFigures).join(', ')})'
          : f.isCustom
          ? 'custom'
          : f.move,
  ];

  List<Figure> inSquare(String line, {Dialect? dialect}) =>
      parseFreeTextFigureEntry(
        line,
        taxonomy: square,
        danceForm: DanceForm.square,
        dialect: dialect,
      );

  Figure gap(String text, {int beats = 0}) =>
      customFigure(text, beats: beats, origin: CustomOrigin.importGap);

  group('readSquareCallName', () {
    test("reads a square call's name, and an alias as the alias", () {
      expect(readSquareCallName('grand square')?.move, 'sq_grand_square');
      expect(readSquareCallName('Allemande Left.')?.move, 'sq_allemande_left');
      expect(readSquareCallName('swing', beats: 8)?.beats, 8);
    });

    test('reads nothing else on the line', () {
      expect(readSquareCallName('ones swing'), isNull);
      expect(readSquareCallName('swing your partner'), isNull);
      expect(readSquareCallName('swing; promenade'), isNull);
      // A contra figure's name that is no square call's.
      expect(readSquareCallName('mad robin'), isNull);
    });
  });

  group("a square dance's typed line", () {
    test("that is a square call's name is that call", () {
      // Control: contra's grammar alone keeps it custom in a square dance.
      expect(
        moves(parseFreeTextFigureEntry('grand square', taxonomy: contra)),
        ['custom'],
      );
      expect(moves(inSquare('grand square')), ['sq_grand_square']);
      expect(moves(inSquare('swing')), ['sq_swing']);
      expect(moves(inSquare('allemande left')), ['sq_allemande_left']);
      // Without a `danceForm` (a shorthand's token check), by its taxonomy.
      expect(moves(parseFreeTextFigureEntry('promenade', taxonomy: square)), [
        'sq_promenade',
      ]);
    });

    test('keeps a count typed with the name', () {
      final read = inSquare('allemande left (8)').single;
      expect(read.move, 'sq_allemande_left');
      expect(read.beats, 8);
      expect(inSquare('16 grand square').single.beats, 16);
    });

    test("reads the dialect's name for a square call", () {
      final dialect = Dialect(
        name: 'Custom',
        moves: const {'sq_grand_square': 'big box'},
      );
      expect(moves(inSquare('big box')), ['custom']);
      final read = inSquare('big box (16)', dialect: dialect).single;
      expect(read.move, 'sq_grand_square');
      expect(read.beats, 16);
    });

    test('with more than the name stays as it was', () {
      for (final line in [
        'ones swing',
        'swing your partner',
        'swing; promenade',
        'heads promenade halfway',
      ]) {
        expect(moves(inSquare(line)), ['custom'], reason: line);
      }
    });

    test('that is a contra-only name stays custom', () {
      // Control: contra reads it; it is no square call's name.
      expect(moves(parseFreeTextFigureEntry('mad robin')), ['mad_robin']);
      expect(readSquareCallName('mad robin'), isNull);
      expect(moves(inSquare('mad robin')), ['custom']);
    });

    test("keeps contra's stand still, which fits a square dance", () {
      expect(moves(inSquare('stand still')), ['stand_still']);
    });

    test("each unread side of a meanwhile that is a call's name is that "
        'call, as Re-check makes it', () {
      // Control: contra's grammar splits the line into two sides and reads
      // neither of them.
      expect(moves(parseFreeTextFigureEntry('hey || hey')), [
        'meanwhile(custom, custom)',
      ]);
      expect(readSquareCallName('hey')?.move, 'sq_hey');
      final typed = inSquare('hey || hey');
      expect(moves(typed), ['meanwhile(sq_hey, sq_hey)']);
      expect(
        moves(
          reparseImportGapFigures([
            gap('hey || hey'),
          ], taxonomy: square).figures,
        ),
        moves(typed),
      );
    });

    test('a shorthand is matched before the name', () {
      final shorthands = ShorthandMappings([
        ShorthandMapping(
          token: 'swing',
          figures: [Figure(move: 'sq_promenade')],
        ),
      ]);
      expect(
        moves(
          parseFreeTextFigureEntry(
            'swing',
            taxonomy: square,
            danceForm: DanceForm.square,
            shorthands: shorthands,
          ),
        ),
        ['sq_promenade'],
      );
    });
  });

  group('Re-check in a square dance', () {
    test("upgrades a custom line that is a square call's name", () {
      final out = reparseImportGapFigures([
        gap('grand square', beats: 16).copyWith(note: 'heads first'),
        gap('mad robin'),
      ], taxonomy: square);
      expect(out.upgradedCount, 1);
      expect(moves(out.figures), ['sq_grand_square', 'custom']);
      expect(out.figures.first.beats, 16);
      expect(out.figures.first.note, 'heads first');
    });

    test('keeps the progression mark of the line it upgrades', () {
      // As a contra line's upgrade keeps it (the line pasted with a `¶`).
      final out = reparseImportGapFigures([
        gap('grand square', beats: 16).copyWith(progression: true),
      ], taxonomy: square);
      expect(moves(out.figures), ['sq_grand_square']);
      expect(out.figures.single.progression, isTrue);
    });

    test('keeps a line with more than the name', () {
      final out = reparseImportGapFigures([
        gap('ones swing'),
      ], taxonomy: square);
      expect(out.upgradedCount, 0);
    });
  });

  group('squares as a lender', () {
    // `grand square` is a square call no contra or English figure stands
    // for, and that neither form's grammar reads; `hand turn` is one that
    // neither grammar reads but that contra's allemande and ECD's turns
    // stand for.
    test('controls', () {
      for (final t in [contra, ecd]) {
        expect(moves(parseFreeTextFigureEntry('grand square', taxonomy: t)), [
          'custom',
        ]);
        expect(moves(parseFreeTextFigureEntry('hand turn', taxonomy: t)), [
          'custom',
        ]);
      }
      for (final form in [DanceForm.contra, DanceForm.ecd]) {
        expect(withSquares.lendingFormsOf(form), contains(DanceForm.square));
        expect(withSquares.isShadowed('sq_grand_square', form), isFalse);
        expect(withSquares.isShadowed('sq_hand_turn', form), isTrue);
      }
    });

    for (final (form, taxonomy) in [
      (DanceForm.contra, contra),
      (DanceForm.ecd, ecd),
    ]) {
      group('in a ${form.name} dance', () {
        List<Figure> typed(String line, {FigureCounterparts? counterparts}) =>
            parseFreeTextFigureEntry(
              line,
              taxonomy: taxonomy,
              danceForm: form,
              counterparts: counterparts,
            );

        test('an unshadowed square call is read as that call', () {
          final read = typed('grand square (16)', counterparts: withSquares);
          expect(moves(read), ['sq_grand_square']);
          expect(read.single.beats, 16);
        });

        test('a shadowed square call stays custom', () {
          expect(moves(typed('hand turn', counterparts: withSquares)), [
            'custom',
          ]);
        });

        test('as shipped, squares lend nothing', () {
          expect(moves(typed('grand square')), ['custom']);
        });

        test('Re-check reads the unshadowed call, and only with squares '
            'lending', () {
          final lines = [gap('grand square'), gap('hand turn')];
          expect(
            moves(
              reparseImportGapFigures(
                lines,
                taxonomy: taxonomy,
                counterparts: withSquares,
              ).figures,
            ),
            ['sq_grand_square', 'custom'],
          );
          expect(
            reparseImportGapFigures(lines, taxonomy: taxonomy).upgradedCount,
            0,
          );
        });
      });
    }
  });

  // The maintainer, 14 December 2026 (#2903 comment 7703572964): the reader
  // is "part of the standard import from anywhere, like the rest of the text
  // import path", with no per-source forking. Each importer reads a square
  // dance's line its own reading leaves unread as a square call's name, and
  // its square lender reads a contra dance's unread line that way.
  group('every import path', () {
    // `grand square` is a square call that contra's grammar leaves unread
    // and no contra figure stands for; `hand turn` is one that contra's
    // allemande stands for (the lender controls above).
    test('controls', () {
      expect(moves(parseFigureLinesFanOut('Grand square', beats: 16)), [
        'custom',
      ]);
      expect(moves(parseFigureLinesFanOut('Hand turn', beats: 8)), ['custom']);
      expect(moves(parseFigureLinesFanOut('Heads grand square', beats: 16)), [
        'custom',
      ]);
      expect(readSquareCallName('Heads grand square'), isNull);
      expect(
        withSquares.isShadowed('sq_grand_square', DanceForm.contra),
        isFalse,
      );
      expect(withSquares.isShadowed('sq_hand_turn', DanceForm.contra), isTrue);
    });

    group("Caller's Companion", () {
      Dance imported(
        String type,
        List<String> lines, {
        FigureCounterparts? counterparts,
        CcFigureLineCache? lineCache,
      }) => mapCallersCompanionDance(
        CcDanceRecord(
          name: 'Probe',
          type: type,
          body: [CcBodySection(label: 'A1', lines: lines)],
        ),
        counterparts: counterparts,
        lineCache: lineCache,
      ).dance;
      List<Figure> figures(Dance dance) =>
          (dance.figuresSource as DecodedFigures).figures;

      test("a square dance's line that is a call's name is that call, with "
          'its count', () {
        final dance = imported('Square', [
          '(16) Grand square',
          'Grand square (16)',
          '(16) Heads grand square',
          // Two counts for one call are a stray count.
          '(16) Grand square (8)',
        ]);
        expect(dance.form, DanceForm.square);
        final read = figures(dance);
        expect(moves(read), [
          'sq_grand_square',
          'sq_grand_square',
          'custom',
          'custom',
        ]);
        expect(read[0].beats, 16);
        expect(read[1].beats, 16);
        expect(read[2].params['text'], 'Heads grand square');
      });

      test("a square dance's line that is a call's name is that call before "
          "contra's grammar reads it, as in free text", () {
        // Control: contra's grammar reads the line as its allemande.
        expect(moves(parseFigureLinesFanOut('allemande left', beats: 8)), [
          'allemande',
        ]);
        expect(moves(inSquare('allemande left')), ['sq_allemande_left']);
        final read = figures(
          imported('Square', ['(8) allemande left', '(8) Swing partner']),
        );
        // A line the name reader does not read keeps contra's reading, as
        // before (ADR-010 §9, an open question).
        expect(moves(read), ['sq_allemande_left', 'swing']);
        expect(read.first.beats, 8);
      });

      test("a contra dance's unread line borrows the square call only "
          'when squares lend, and not a shadowed one', () {
        final lines = ['(16) Grand square', '(8) Hand turn'];
        final read = figures(
          imported('Contra', lines, counterparts: withSquares),
        );
        expect(moves(read), ['sq_grand_square', 'custom']);
        expect(read.first.beats, 16);
        expect(moves(figures(imported('Contra', lines))), ['custom', 'custom']);
      });

      test("a shared line cache never hands a square dance's call to a "
          'contra dance', () {
        final cache = CcFigureLineCache();
        expect(
          moves(
            figures(imported('Square', ['Grand square'], lineCache: cache)),
          ),
          ['sq_grand_square'],
        );
        expect(
          moves(
            figures(imported('Contra', ['Grand square'], lineCache: cache)),
          ),
          ['custom'],
        );
        expect(
          moves(
            figures(imported('Square', ['Grand square'], lineCache: cache)),
          ),
          ['sq_grand_square'],
        );
      });
    });

    group('the spreadsheet (CSV) import', () {
      final mapping = CsvImportMapping(
        separator: ',',
        hasHeader: true,
        columns: const [
          CsvColumnMapping(CsvColumnTarget.title),
          CsvColumnMapping(CsvColumnTarget.form),
          CsvColumnMapping(CsvColumnTarget.figures),
        ],
      );
      List<Figure> imported(
        String form,
        String cell, {
        FigureCounterparts? counterparts,
      }) {
        final dance = csvRowToDraft(
          ['Probe', form, cell],
          mapping,
          raw: const RawRecord(source: ProvenanceSource.manual, payload: ''),
          counterparts: counterparts,
        ).dance;
        expect(dance.form.name, form == 'english' ? 'ecd' : form);
        return (dance.figuresSource as DecodedFigures).figures;
      }

      test("a square row's line that is a call's name is that call, with "
          'its count', () {
        final read = imported(
          'square',
          'A1  grand square (16 beats)\nA2  (8) grand square\n'
              'B1  heads grand square',
        );
        expect(moves(read), ['sq_grand_square', 'sq_grand_square', 'custom']);
        expect(read[0].beats, 16);
        expect(read[1].beats, 8);
        expect(read[2].params['text'], 'heads grand square');
      });

      test("a square row's line that is a call's name is that call before "
          "contra's grammar reads it, as in free text", () {
        expect(moves(parseFigureLinesFanOut('allemande left', beats: 8)), [
          'allemande',
        ]);
        expect(moves(inSquare('allemande left')), ['sq_allemande_left']);
        final read = imported(
          'square',
          'A1  allemande left (8 beats)\nA2  swing partner',
        );
        expect(moves(read), ['sq_allemande_left', 'swing']);
        expect(read.first.beats, 8);
        // In a contra row the line is contra's, as before.
        expect(moves(imported('contra', 'A1  allemande left')), ['allemande']);
      });

      test("a contra row's unread line borrows the square call only when "
          'squares lend, and not a shadowed one', () {
        const cell = 'A1  grand square (16 beats)\nA2  hand turn';
        final read = imported('contra', cell, counterparts: withSquares);
        expect(moves(read), ['sq_grand_square', 'custom']);
        expect(read.first.beats, 16);
        expect(moves(imported('contra', cell)), ['custom', 'custom']);
      });
    });

    // The Caller's Box and ContraDB imports make every dance a contra; their
    // reading of a line left unread takes the form it is given.
    group("Caller's Box", () {
      test("a square dance's line that is a call's name is that call", () {
        final read = readTcbBorrowedFigures(
          'Grand square',
          beats: 16,
          danceForm: DanceForm.square,
        )!;
        expect(moves(read), ['sq_grand_square']);
        expect(read.single.beats, 16);
        expect(
          readTcbBorrowedFigures(
            'Heads grand square',
            beats: 16,
            danceForm: DanceForm.square,
          ),
          isNull,
        );
      });

      test("a contra dance's unread line borrows the square call only "
          'when squares lend, and not a shadowed one', () {
        List<String>? read(String line, {FigureCounterparts? counterparts}) =>
            switch (readTcbBorrowedFigures(
              line,
              beats: 8,
              danceForm: DanceForm.contra,
              counterparts: counterparts,
            )) {
              null => null,
              final figures => moves(figures),
            };
        expect(read('Grand square', counterparts: withSquares), [
          'sq_grand_square',
        ]);
        expect(read('Hand turn', counterparts: withSquares), isNull);
        expect(read('Grand square'), isNull);
        // The import itself, as shipped: the line stays custom.
        final draft = CallersBoxAdapter().parse(
          RawRecord(
            source: ProvenanceSource.callersbox,
            externalId: '1',
            payload: jsonEncode({
              'ID': '1',
              'Name': 'Probe',
              'Permission': 'full',
              'phrases': [
                {
                  'name': 'A1',
                  'figures': ['(16) Grand square'],
                },
              ],
            }),
            contentType: 'application/json',
            permission: 'full',
          ),
        );
        expect(moves((draft.dance.figuresSource as DecodedFigures).figures), [
          'custom',
        ]);
      });
    });

    group('ContraDB', () {
      test("a square dance's row that is a call's name is that call, with "
          'its count and progression mark', () {
        final read = readContraDbBorrowedFigures(
          'Grand square',
          beats: 16,
          progression: true,
          danceForm: DanceForm.square,
        )!;
        expect(moves(read), ['sq_grand_square']);
        expect(read.single.beats, 16);
        expect(read.single.progression, isTrue);
        expect(
          readContraDbBorrowedFigures(
            'Heads grand square',
            beats: 16,
            danceForm: DanceForm.square,
          ),
          isNull,
        );
      });

      test("a contra dance's unread row borrows the square call only when "
          'squares lend, and not a shadowed one', () {
        List<String>? read(String line, {FigureCounterparts? counterparts}) =>
            switch (readContraDbBorrowedFigures(
              line,
              beats: 8,
              danceForm: DanceForm.contra,
              counterparts: counterparts,
            )) {
              null => null,
              final figures => moves(figures),
            };
        expect(read('Grand square', counterparts: withSquares), [
          'sq_grand_square',
        ]);
        expect(read('Hand turn', counterparts: withSquares), isNull);
        expect(read('Grand square'), isNull);
      });
    });

    test('the Dance Organiser import reads through free-text entry', () {
      final dance = mapDanceOrganiserDance({
        'Title': 'Probe',
        'Format': 'Square',
        'Style': 'American',
        'Instructions': 'A1: Grand square (16). Heads grand square.',
      }).dance;
      expect(dance.form, DanceForm.square);
      final read = (dance.figuresSource as DecodedFigures).figures;
      expect(moves(read), ['sq_grand_square', 'custom']);
      expect(read.first.beats, 16);
    });
  });
}
