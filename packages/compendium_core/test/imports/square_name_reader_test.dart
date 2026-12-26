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

  // Every form borrows and lends as shipped since squares joined (ADR-010
  // §9, "the flip"); these counterparts name the three forms outright, and
  // [contraAndEnglish] are the borrowing forms as shipped before the flip,
  // so a test can show what squares joining changed.
  final withSquares = FigureCounterparts(
    borrowingForms: DanceForm.values.toSet(),
  );
  final contraAndEnglish = FigureCounterparts(
    borrowingForms: {DanceForm.contra, DanceForm.ecd},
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

  // What The Caller's Box writes after `Sweep a quarter:`.
  const sweepGlosses = [
    'With partner, shift clockwise 1/4 around group of four',
    'With partner, shift counterclockwise 1/4 around group of four',
    'With neighbor, shift clockwise 1/4 around group of four',
    'With neighbor, shift counterclockwise 1/4 around group of four',
  ];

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

    test("reads the Caller's Box's glossed sweep a quarter as the call, its "
        'gloss the note', () {
      // Control: the heading alone is the call, and has no note.
      expect(readSquareCallName('Sweep a quarter')?.move, 'sq_sweep_a_quarter');
      expect(readSquareCallName('Sweep a quarter')?.note, isNull);
      // The four glosses The Caller's Box writes (dances 5957, 6513, 17554
      // and 6505).
      for (final gloss in sweepGlosses) {
        final call = readSquareCallName('Sweep a quarter: $gloss', beats: 2);
        expect(call?.move, 'sq_sweep_a_quarter', reason: gloss);
        expect(call?.note, gloss);
        // Who sweeps is in the note alone: the call states no dancers.
        expect(call?.params, {'beats': 2}, reason: gloss);
        expect(
          square
              .validateFigure(call!)
              .where((issue) => issue.severity == ValidationSeverity.error),
          isEmpty,
          reason: gloss,
        );
      }
      expect(
        readSquareCallName('sweep a quarter:${sweepGlosses.first}')?.note,
        sweepGlosses.first,
      );
      // A colon with nothing after it is punctuation at the end of the
      // name, as before.
      expect(readSquareCallName('Sweep a quarter:')?.note, isNull);
    });

    test("reads the Caller's Box's broken circle a quarter round as the call, "
        'its direction and gloss the note', () {
      // Dances 2052, 171 and 15453.
      for (final (line, note) in [
        (
          'Broken circle left 1/4 (women draw neighbor clockwise 1/4)',
          'Broken circle left; role2s draw neighbor clockwise 1/4',
        ),
        (
          'Broken circle right 1/4 (men draw partner counterclockwise 1/4)',
          'Broken circle right; role1s draw partner counterclockwise 1/4',
        ),
        (
          'Broken circle left 1/4 (men draw partner clockwise 1/4) [with N2]',
          'Broken circle left; role1s draw partner clockwise 1/4; with N2',
        ),
      ]) {
        final call = readSquareCallName(line, beats: 4);
        expect(call?.move, 'sq_sweep_a_quarter');
        expect(call?.params, {'beats': 4});
        expect(call?.note, note);
      }
    });

    test('reads no other broken circle, which the call has no words for', () {
      // Dances 12385, 16439, 11753 and 19061.
      for (final line in [
        'Broken circle left 3/4',
        'Broken circle right 1/2 [with same-role neighbor]',
        'Partner broken circle right 1/2 (as threesomes)',
        'In lines of three, broken circle left 1/4 (ends draw lines clockwise '
            '1/4)',
      ]) {
        expect(readSquareCallName(line), isNull, reason: line);
      }
    });

    test('reads no other gloss, and that gloss under no other heading', () {
      final gloss = sweepGlosses.first;
      for (final line in [
        // Another amount, a second clause, words after the gloss.
        'Sweep a quarter: With partner, shift clockwise 1/2 around group of '
            'four',
        'Sweep a quarter: $gloss; face in',
        'Sweep a quarter: $gloss to progress',
        'Sweep a quarter: $gloss (4)',
        // Not word for word: a plural, no comma, a full stop after it.
        'Sweep a quarter: With partners, shift clockwise 1/4 around group '
            'of four',
        'Sweep a quarter: With partner shift clockwise 1/4 around group of '
            'four',
        'Sweep a quarter: $gloss.',
        // Punctuation or a space between the name and the gloss's colon,
        // punctuation before its bracket, and the same with a character
        // that shows nothing after it.
        'Sweep a quarter:: $gloss',
        'Sweep a quarter.: $gloss',
        'Sweep a quarter : $gloss',
        'Sweep a quarter. ($gloss)',
        'Sweep a quarter.\u200b: $gloss',
        'Sweep a quarter!\u200b ($gloss)',
        // Another line before or after it.
        'Ones swing\nSweep a quarter: $gloss',
        'Sweep a quarter: $gloss\nOnes swing',
        // A gloss that is not The Caller's Box's.
        'Sweep a quarter: Partner swing',
        // Dancers before the heading (dance 17621), which the name reader
        // reads on no line.
        '[Top two couples] Sweep a quarter: $gloss',
        // Another call's name, and a heading English reads as a figure.
        'Grand square: $gloss',
        'Trade: Partner California twirl without hands',
      ]) {
        expect(readSquareCallName(line), isNull, reason: line);
      }
    });

    test('reads that gloss in brackets after the name too, as the text '
        'export writes the note of one side of a line', () {
      // Control: another aside after the name is no call's name.
      expect(readSquareCallName('sweep a quarter (slowly)'), isNull);
      for (final gloss in sweepGlosses) {
        final call = readSquareCallName('sweep a quarter ($gloss)', beats: 2);
        expect(call?.move, 'sq_sweep_a_quarter', reason: gloss);
        expect(call?.note, gloss);
        expect(call?.params, {'beats': 2}, reason: gloss);
      }
      final gloss = sweepGlosses.first;
      // With or without the space before the gloss, and with spaces round
      // the line.
      for (final line in [
        'sweep a quarter($gloss)',
        'Sweep a quarter:$gloss',
        '  Sweep a quarter: $gloss  ',
      ]) {
        final call = readSquareCallName(line, beats: 2);
        expect(call?.move, 'sq_sweep_a_quarter', reason: line);
        expect(call?.note, gloss, reason: line);
      }
      for (final line in [
        'sweep a quarter ($gloss) (4)',
        'sweep a quarter ($gloss); face in',
        'sweep a quarter ($gloss) to progress',
        'sweep a quarter: ($gloss)',
        'sweep a quarter ($gloss',
        'grand square ($gloss)',
      ]) {
        expect(readSquareCallName(line), isNull, reason: line);
      }
    });

    test("reads the gloss under the dialect's name for the call, and runs "
        'of spaces as one', () {
      final dialect = Dialect(
        name: 'Custom',
        moves: const {'sq_sweep_a_quarter': 'quarter sweep'},
      );
      final gloss = sweepGlosses.first;
      // Control: the dialect's name alone is the call, and without the
      // dialect it names nothing.
      expect(
        readSquareCallName('quarter sweep', dialect: dialect)?.move,
        'sq_sweep_a_quarter',
      );
      expect(readSquareCallName('quarter sweep: $gloss'), isNull);
      for (final line in ['quarter sweep: $gloss', 'quarter sweep ($gloss)']) {
        final call = readSquareCallName(line, beats: 2, dialect: dialect);
        expect(call?.move, 'sq_sweep_a_quarter', reason: line);
        expect(call?.note, gloss, reason: line);
      }
      // A dialect's name that ends in punctuation is the call on its own
      // and takes no gloss: the name before a gloss ends in a letter or a
      // digit.
      final bracketed = Dialect(
        name: 'Custom',
        moves: const {'sq_sweep_a_quarter': 'sweep (1/4)'},
      );
      expect(
        readSquareCallName('sweep (1/4)', dialect: bracketed)?.move,
        'sq_sweep_a_quarter',
      );
      for (final line in ['sweep (1/4): $gloss', 'sweep (1/4) ($gloss)']) {
        expect(readSquareCallName(line, dialect: bracketed), isNull);
      }
      // An import stores an unread line single-spaced, so runs of spaces
      // read as one here: Re-check then finds nothing an import did not.
      for (final line in [
        'Sweep a  quarter:  With partner,  shift clockwise 1/4 around '
            'group  of four',
        'Sweep  a quarter  (With partner, shift  clockwise 1/4 around group '
            'of four)',
      ]) {
        final call = readSquareCallName(line, beats: 2);
        expect(call?.move, 'sq_sweep_a_quarter', reason: line);
        expect(call?.note, gloss, reason: line);
      }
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

    test("that is a contra-only name is contra's figure, borrowed through "
        "the contra lender, not the square dance's own reading (the "
        'flip)', () {
      // Control: contra reads it; it is no square call's name, and squares
      // have no counterpart for it.
      expect(moves(parseFreeTextFigureEntry('mad robin')), ['mad_robin']);
      expect(readSquareCallName('mad robin'), isNull);
      expect(withSquares.isShadowed('mad_robin', DanceForm.square), isFalse);
      // The square dance's own reading (no dance form to borrow for) keeps
      // it custom: contra's grammar is no square dance's own.
      expect(moves(parseFreeTextFigureEntry('mad robin', taxonomy: square)), [
        'custom',
      ]);
      expect(moves(inSquare('mad robin')), ['mad_robin']);
      // Before squares borrowed, it stayed custom.
      expect(
        moves(
          parseFreeTextFigureEntry(
            'mad robin',
            taxonomy: square,
            danceForm: DanceForm.square,
            counterparts: contraAndEnglish,
          ),
        ),
        ['custom'],
      );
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
        gap('ones swing'),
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

        test('as shipped, squares lend (the flip)', () {
          expect(moves(typed('grand square')), ['sq_grand_square']);
          expect(moves(typed('hand turn')), ['custom']);
          expect(moves(typed('grand square', counterparts: contraAndEnglish)), [
            'custom',
          ]);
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
            moves(reparseImportGapFigures(lines, taxonomy: taxonomy).figures),
            ['sq_grand_square', 'custom'],
          );
          expect(
            reparseImportGapFigures(
              lines,
              taxonomy: taxonomy,
              counterparts: contraAndEnglish,
            ).upgradedCount,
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
        // A line the name reader does not read goes to the contra lender,
        // whose swing squares' own swing shadows, so it stays text (the
        // maintainer, 14 December 2026, #2903: this importer moves to the
        // common rule with the flip). Before the flip it kept contra's swing.
        expect(withSquares.isShadowed('swing', DanceForm.square), isTrue);
        expect(moves(read), ['sq_allemande_left', 'custom']);
        expect(read.first.beats, 8);
        expect(read.last.beats, 8);
        expect(read.last.params['text'], 'Swing partner');
      });

      test("a contra dance's unread line borrows the square call only "
          'when squares lend, and not a shadowed one', () {
        final lines = ['(16) Grand square', '(8) Hand turn'];
        final read = figures(
          imported('Contra', lines, counterparts: withSquares),
        );
        expect(moves(read), ['sq_grand_square', 'custom']);
        expect(read.first.beats, 16);
        // As shipped, squares lend; before the flip they did not.
        expect(moves(figures(imported('Contra', lines))), [
          'sq_grand_square',
          'custom',
        ]);
        expect(
          moves(
            figures(imported('Contra', lines, counterparts: contraAndEnglish)),
          ),
          ['custom', 'custom'],
        );
      });

      test("a shared line cache never hands a square dance's call to a "
          'contra dance', () {
        // `Hand turn` is a square call contra's allemande stands for: the
        // square dance's own call, and no borrowing in a contra dance.
        final cache = CcFigureLineCache();
        expect(
          moves(figures(imported('Square', ['Hand turn'], lineCache: cache))),
          ['sq_hand_turn'],
        );
        expect(
          moves(figures(imported('Contra', ['Hand turn'], lineCache: cache))),
          ['custom'],
        );
        expect(
          moves(figures(imported('Square', ['Hand turn'], lineCache: cache))),
          ['sq_hand_turn'],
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
        // The line the name reader does not read goes to the contra lender,
        // whose swing is shadowed (the flip; before it, contra's swing).
        expect(moves(read), ['sq_allemande_left', 'custom']);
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
        expect(moves(imported('contra', cell)), ['sq_grand_square', 'custom']);
        expect(
          moves(imported('contra', cell, counterparts: contraAndEnglish)),
          ['custom', 'custom'],
        );
      });
    });

    group("The Caller's Box's glossed sweep a quarter", () {
      // `(3) Sweep a quarter: With partner, shift clockwise 1/4 around group
      // of four` (dance 5957) and its three other glosses: in that corpus
      // every one follows a star promenade and states the way that star
      // turned, which is what the call means (it "has no direction of its
      // own"), so the gloss says nothing the call does not and is kept as
      // the note.
      Dance tcbDance(List<String> lines) {
        final draft = CallersBoxAdapter().parse(
          RawRecord(
            source: ProvenanceSource.callersbox,
            externalId: '1',
            payload: jsonEncode({
              'ID': '1',
              'Name': 'Probe',
              'Permission': 'full',
              'phrases': [
                {'name': 'A1', 'figures': lines},
              ],
            }),
            contentType: 'application/json',
            permission: 'full',
          ),
        );
        return draft.dance;
      }

      List<Figure> tcb(List<String> lines) =>
          (tcbDance(lines).figuresSource as DecodedFigures).figures;

      test('controls', () {
        expect(
          withSquares.isShadowed('sq_sweep_a_quarter', DanceForm.contra),
          isFalse,
        );
        // English, asked before squares, reads no line with a colon.
        expect(
          readEcdLineFigures(
            'Sweep a quarter: ${sweepGlosses.first}',
            beats: 2,
          ).every((figure) => figure.isCustom),
          isTrue,
        );
      });

      test("a contra dance's line is the square call from the Caller's Box "
          'import, with its count, the gloss its note', () {
        final read = tcb([
          for (final (i, gloss) in sweepGlosses.indexed)
            '(${i.isEven ? 2 : 4}) Sweep a quarter: $gloss',
          // No count (not corpus wording).
          'Sweep a quarter: ${sweepGlosses.first}',
          // The line that stays as written.
          '[Top two couples] Sweep a quarter: ${sweepGlosses[2]}',
        ]);
        expect(moves(read), [
          for (final _ in sweepGlosses) 'sq_sweep_a_quarter',
          'sq_sweep_a_quarter',
          'custom',
        ]);
        expect([for (final f in read.take(4)) f.note], sweepGlosses);
        expect([for (final f in read.take(4)) f.beats], [2, 4, 2, 4]);
        expect(read[4].params.containsKey('beats'), isFalse);
        expect(read[4].note, sweepGlosses.first);
        expect(
          read[5].params['text'],
          '[Top two couples] Sweep a quarter: ${sweepGlosses[2]}',
        );
      });

      test("every other path reads the line as the Caller's Box import "
          'does', () {
        final line = '(2) Sweep a quarter: ${sweepGlosses.first}';
        final expected = tcb([line]);
        expect(moves(expected), ['sq_sweep_a_quarter']);
        final companion = mapCallersCompanionDance(
          CcDanceRecord(
            name: 'Probe',
            type: 'Contra',
            body: [
              CcBodySection(label: 'A1', lines: [line]),
            ],
          ),
        ).dance;
        expect((companion.figuresSource as DecodedFigures).figures, expected);
        final sheet = csvRowToDraft(
          ['Probe', 'contra', 'A1  $line'],
          CsvImportMapping(
            separator: ',',
            hasHeader: true,
            columns: const [
              CsvColumnMapping(CsvColumnTarget.title),
              CsvColumnMapping(CsvColumnTarget.form),
              CsvColumnMapping(CsvColumnTarget.figures),
            ],
          ),
          raw: const RawRecord(source: ProvenanceSource.manual, payload: ''),
        ).dance;
        expect((sheet.figuresSource as DecodedFigures).figures, expected);
        expect(
          parseFreeTextFigureEntry(
            line,
            taxonomy: contra,
            danceForm: DanceForm.contra,
          ),
          expected,
        );
        // A ContraDB row whose words its own reader does not read.
        final page = ContraDbHtmlAdapter().parse(
          RawRecord(
            source: ProvenanceSource.contradb,
            externalId: '1',
            payload:
                '<!DOCTYPE html><html><head><title>x</title></head>'
                '<body class="dances-show-body">'
                '<h1 class="dance-show-title">Probe</h1>'
                '<table class="contra-table-nonfluid">'
                '<tr><td>A1</td><td class=dance-show-beats>2</td>'
                '<td><div class="show-figure">Sweep a quarter: '
                '${sweepGlosses.first}</div></td></tr>'
                '</table></body></html>',
            contentType: 'text/html',
          ),
        );
        expect((page.dance.figuresSource as DecodedFigures).figures, expected);
        // Re-check upgrades a line an earlier import stored as text.
        final stored = gap('Sweep a quarter: ${sweepGlosses.first}', beats: 2);
        final rechecked = reparseImportGapFigures([stored], taxonomy: contra);
        expect(rechecked.upgradedCount, 1);
        expect(rechecked.figures, expected);
      });

      test('is borrowed only when squares lend, and is a side of a '
          'meanwhile too', () {
        final line = 'Sweep a quarter: ${sweepGlosses.first}';
        expect(
          moves(
            readTcbBorrowedFigures(
              line,
              beats: 2,
              danceForm: DanceForm.contra,
              counterparts: withSquares,
            )!,
          ),
          ['sq_sweep_a_quarter'],
        );
        expect(
          readTcbBorrowedFigures(
            line,
            beats: 2,
            danceForm: DanceForm.contra,
            counterparts: contraAndEnglish,
          ),
          isNull,
        );
        final sided = tcb(['(8) Men zork || $line']);
        expect(moves(sided), ['meanwhile(custom, sq_sweep_a_quarter)']);
        expect(sided.single.subFigures.last.note, sweepGlosses.first);
      });

      test("the text export's words for the call read back as the call, "
          "as a line and as one side of a line, also under a dialect's "
          'name for the call', () {
        final renamed = Dialect(
          name: 'Custom',
          moves: const {'sq_sweep_a_quarter': 'quarter sweep'},
        );
        for (final dialect in [Dialect.larksRobins, renamed]) {
          for (final (line, reading) in [
            (
              '(2) Sweep a quarter: ${sweepGlosses.first}',
              'sq_sweep_a_quarter',
            ),
            (
              '(8) Men zork || Sweep a quarter: ${sweepGlosses.first}',
              'meanwhile(custom, sq_sweep_a_quarter)',
            ),
          ]) {
            final dance = tcbDance([line]);
            final imported = (dance.figuresSource as DecodedFigures).figures;
            expect(moves(imported), [reading]);
            final renderer = FigureRenderer(shippedTaxonomies.anyForm);
            final exported = danceCardFigureLines(
              dance,
              DanceCardContent.build(
                dance,
                dialect: dialect,
                authorNames: const [],
                formationLabel: 'x',
                statusLabel: 'x',
                renderer: renderer,
              ),
              renderer: renderer,
            );
            final back = csvRowToDraft(
              ['Probe', 'contra', exported.join('\n')],
              CsvImportMapping(
                separator: ',',
                hasHeader: true,
                columns: const [
                  CsvColumnMapping(CsvColumnTarget.title),
                  CsvColumnMapping(CsvColumnTarget.form),
                  CsvColumnMapping(CsvColumnTarget.figures),
                ],
                vocabulary: CsvValueVocabulary(
                  dialects: DialectsByForm.all(dialect),
                ),
              ),
              raw: const RawRecord(
                source: ProvenanceSource.manual,
                payload: '',
              ),
            ).dance;
            expect(
              (back.figuresSource as DecodedFigures).figures,
              imported,
              reason: '${dialect.name}: ${exported.join(' / ')}',
            );
          }
        }
      });

      test('an import reads runs of spaces as one, so Re-check finds '
          'nothing it did not', () {
        final spaced = tcb([
          '(2) Sweep a  quarter:  With partner,  shift clockwise 1/4 '
              'around group of four',
        ]);
        expect(moves(spaced), ['sq_sweep_a_quarter']);
        expect(spaced.single.note, sweepGlosses.first);
        expect(
          reparseImportGapFigures(
            spaced,
            taxonomy: contra,
            source: ProvenanceSource.callersbox,
          ).figures,
          spaced,
        );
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
        expect(read('Grand square'), ['sq_grand_square']);
        expect(read('Grand square', counterparts: contraAndEnglish), isNull);
        // The import itself, as shipped: the line is the square call.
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
          'sq_grand_square',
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
        expect(read('Grand square'), ['sq_grand_square']);
        expect(read('Grand square', counterparts: contraAndEnglish), isNull);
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
