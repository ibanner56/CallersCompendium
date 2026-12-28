import 'dart:convert';

import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/src/imports/borrowed_figure_reading.dart';
import 'package:compendium_core/src/imports/square_name_reader.dart';
import 'package:test/test.dart';

import '../storage/test_database.dart';

/// ADR-010 §4.4: free-text entry, Re-check unrecognized figures and the
/// importers read another form's figures, in a dance of every form.
///
/// Other sessions edit the contra and ECD taxonomies, so each test first
/// checks what it relies on of them (its positive control): that the dance's
/// own grammar leaves the line unread, that the other grammar reads it, and
/// whether the figure it reads is shadowed.
void main() {
  final contra = shippedTaxonomies.forForm(DanceForm.contra);
  final ecd = shippedTaxonomies.forForm(DanceForm.ecd);
  final square = shippedTaxonomies.forForm(DanceForm.square);
  final counterparts = shippedCounterparts;

  List<String> moves(List<Figure> figures) => [
    for (final f in figures)
      f.isContainer
          ? '${f.move}(${moves(f.subFigures).join(', ')})'
          : f.isCustom
          ? 'custom'
          : f.move,
  ];

  List<Figure> typed(String line, Taxonomy taxonomy, {DanceForm? danceForm}) =>
      parseFreeTextFigureEntry(line, taxonomy: taxonomy, danceForm: danceForm);

  // Every form borrows, in the maintainer's fixed orders (#2903, comment
  // 7691973473), as shipped since squares joined (ADR-010 §9, "the flip").
  // These counterparts name the three forms outright, so a test written
  // before the flip still reads with all three whatever the shipped set.
  final withSquares = FigureCounterparts(
    borrowingForms: DanceForm.values.toSet(),
  );

  // A line read with [lender]'s grammar, as free-text entry reads it: a
  // square lender by the name-only square reader (ADR-010 §9).
  List<Figure>? readAsLender(String line, Taxonomy lender) =>
      switch (lender.form) {
        DanceForm.contra || DanceForm.ecd => typed(line, lender),
        DanceForm.square => switch (readSquareCallName(line)) {
          null => null,
          final call => [call],
        },
      };

  List<Figure>? borrowedWith(
    FigureCounterparts c,
    String line,
    DanceForm danceForm,
    List<Figure>? Function(String line, Taxonomy lender) read,
  ) => readBorrowedFigures(
    danceForm,
    (lender) => read(line, lender),
    line: line,
    counterparts: c,
  );

  // The figures of a Caller's Box dance whose one phrase holds [lines].
  Dance tcbImportedDance(List<String> lines) {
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
    expect(draft.dance.form, DanceForm.contra);
    return draft.dance;
  }

  List<Figure> tcbImported(List<String> lines) =>
      (tcbImportedDance(lines).figuresSource as DecodedFigures).figures;

  // A Caller's Companion dance of [type] whose one section holds [lines].
  Dance ccImported(
    String type,
    List<String> lines, {
    CcFigureLineCache? lineCache,
  }) => mapCallersCompanionDance(
    CcDanceRecord(
      name: 'Probe',
      type: type,
      body: [CcBodySection(label: 'A1', lines: lines)],
    ),
    lineCache: lineCache,
  ).dance;

  // The figures of a ContraDB dance page whose rows are [rows], each a count
  // and a figure cell's text.
  List<Figure> contraDbImported(List<(int, String)> rows) {
    final trs = [
      for (final (beats, text) in rows)
        '<tr><td>A1</td><td class=dance-show-beats>$beats</td>'
            '<td><div class="show-figure">$text</div></td></tr>',
    ].join();
    final draft = ContraDbHtmlAdapter().parse(
      RawRecord(
        source: ProvenanceSource.contradb,
        externalId: '1',
        payload:
            '<!DOCTYPE html><html><head><title>x</title></head>'
            '<body class="dances-show-body">'
            '<h1 class="dance-show-title">Probe</h1>'
            '<table class="contra-table-nonfluid">$trs</table>'
            '</body></html>',
        contentType: 'text/html',
      ),
    );
    expect(draft.dance.form, DanceForm.contra);
    return (draft.dance.figuresSource as DecodedFigures).figures;
  }

  group('lendingFormsOf', () {
    test('as shipped, every form borrows and lends, squares included, in '
        "the maintainer's order (ADR-010 §9, the flip)", () {
      expect(shippedBorrowingForms, DanceForm.values.toSet());
      expect(counterparts.borrowingForms, DanceForm.values.toSet());
      expect(counterparts.lendingFormsOf(DanceForm.contra), [
        DanceForm.ecd,
        DanceForm.square,
      ]);
      expect(counterparts.lendingFormsOf(DanceForm.ecd), [
        DanceForm.contra,
        DanceForm.square,
      ]);
      expect(counterparts.lendingFormsOf(DanceForm.square), [
        DanceForm.contra,
        DanceForm.ecd,
      ]);
    });

    test("with squares borrowing, each form's lenders are in the "
        "maintainer's order (#2903)", () {
      expect(withSquares.lendingFormsOf(DanceForm.contra), [
        DanceForm.ecd,
        DanceForm.square,
      ]);
      expect(withSquares.lendingFormsOf(DanceForm.ecd), [
        DanceForm.contra,
        DanceForm.square,
      ]);
      expect(withSquares.lendingFormsOf(DanceForm.square), [
        DanceForm.contra,
        DanceForm.ecd,
      ]);
    });

    test('only borrowing forms lend', () {
      final contraAndSquare = FigureCounterparts(
        borrowingForms: {DanceForm.contra, DanceForm.square},
      );
      expect(contraAndSquare.lendingFormsOf(DanceForm.contra), [
        DanceForm.square,
      ]);
      expect(contraAndSquare.lendingFormsOf(DanceForm.square), [
        DanceForm.contra,
      ]);
      expect(contraAndSquare.lendingFormsOf(DanceForm.ecd), isEmpty);
    });
  });

  group('three borrowing forms', () {
    test('contra and English text borrowing still works with a third '
        'lending form', () {
      // Control: contra's grammar leaves `siding` unread, ECD's reads it as
      // a figure contra has no counterpart for; and English's leaves `star
      // through` unread, contra's reads it.
      expect(moves(typed('siding', contra)), ['custom']);
      expect(moves(typed('siding', ecd)), ['ecd_siding']);
      expect(withSquares.isShadowed('ecd_siding', DanceForm.contra), isFalse);
      expect(moves(typed('star through', ecd)), ['custom']);
      expect(moves(typed('star through', contra)), ['star_through']);
      expect(withSquares.isShadowed('star_through', DanceForm.ecd), isFalse);

      expect(withSquares.lendingFormsOf(DanceForm.contra), isNotEmpty);
      expect(
        moves(
          borrowedWith(withSquares, 'siding', DanceForm.contra, readAsLender)!,
        ),
        ['ecd_siding'],
      );
      expect(
        moves(
          borrowedWith(
            withSquares,
            'star through',
            DanceForm.ecd,
            readAsLender,
          )!,
        ),
        ['star_through'],
      );
    });

    test('the first lender that reads the whole line decides: shadowed, it '
        'stays unread, though a later lender would be taken', () {
      // Square's hey is listed with ECD's hey for four (ADR-010 §9), so
      // that pair is left out here: with it, no line that contra and ECD
      // both read whole has contra's figure shadowed in a square dance and
      // ECD's not (every contra and ECD figure's name was tried, #2903).
      final heyUnpaired = FigureCounterparts(
        borrowingForms: DanceForm.values.toSet(),
        listedPairs: [
          for (final pair in listedFigurePairs)
            if (pair != ('sq_hey', 'ecd_hey_for_four')) pair,
        ],
      );
      expect(
        withSquares.isShadowed('ecd_hey_for_four', DanceForm.square),
        isTrue,
      );
      // Control: in a square dance, contra reads `hey for four` first, as
      // its hey, which the square's own hey shadows; ECD, the next lender,
      // reads it as its hey for four, which, unpaired, no square call
      // shadows.
      expect(moves(typed('hey for four', contra)), ['hey']);
      expect(heyUnpaired.isShadowed('hey', DanceForm.square), isTrue);
      expect(moves(typed('hey for four', ecd)), ['ecd_hey_for_four']);
      expect(
        heyUnpaired.isShadowed('ecd_hey_for_four', DanceForm.square),
        isFalse,
      );
      expect(heyUnpaired.lendingFormsOf(DanceForm.square), [
        DanceForm.contra,
        DanceForm.ecd,
      ]);

      expect(
        borrowedWith(
          heyUnpaired,
          'hey for four',
          DanceForm.square,
          readAsLender,
        ),
        isNull,
      );
    });

    test('a lender that leaves the line unread passes it to the next', () {
      // Control: in a square dance, contra's grammar leaves `siding` unread;
      // ECD's reads it as a figure no square call shadows.
      expect(moves(typed('siding', contra)), ['custom']);
      expect(withSquares.isShadowed('ecd_siding', DanceForm.square), isFalse);

      expect(
        moves(
          borrowedWith(withSquares, 'siding', DanceForm.square, readAsLender)!,
        ),
        ['ecd_siding'],
      );
      // A reader that has nothing for a lender passes the line on too.
      expect(
        moves(
          borrowedWith(
            withSquares,
            'siding',
            DanceForm.square,
            (line, lender) =>
                lender.form == DanceForm.ecd ? typed(line, lender) : null,
          )!,
        ),
        ['ecd_siding'],
      );
    });

    test("a reading of the whole line that is not the lender's own figures "
        'still decides', () {
      // A fake contra reader that reads the whole line as an ECD figure:
      // the reading is whole, so contra decides, and it is not taken.
      final siding = typed('siding', ecd).single;
      expect(
        borrowedWith(
          withSquares,
          'siding',
          DanceForm.square,
          (line, lender) => switch (lender.form) {
            DanceForm.contra => [siding],
            DanceForm.ecd => typed(line, lender),
            DanceForm.square => null,
          },
        ),
        isNull,
      );
    });

    test("a line saying `loop` skips English's grammar for the next lender, "
        'an exception to the first reader deciding', () {
      // Control: in a contra dance, contra's grammar leaves the line unread,
      // and ECD's reads the whole of it, as a turn single no contra figure
      // shadows: but for the loop rule, English would decide and take it.
      const line = '1s and 2s loop right';
      expect(moves(typed(line, contra)), ['custom']);
      expect(moves(typed(line, ecd)), ['ecd_turn_single']);
      expect(
        withSquares.isShadowed('ecd_turn_single', DanceForm.contra),
        isFalse,
      );
      expect(withSquares.lendingFormsOf(DanceForm.contra), [
        DanceForm.ecd,
        DanceForm.square,
      ]);

      // A fake square reader, as no square grammar exists yet and the
      // name-only reader reads no such line, that reads the line as a square
      // call no contra figure shadows.
      expect(withSquares.isShadowed('sq_separate', DanceForm.contra), isFalse);
      final asked = <DanceForm>[];
      final read = borrowedWith(withSquares, line, DanceForm.contra, (
        line,
        lender,
      ) {
        asked.add(lender.form);
        return switch (lender.form) {
          DanceForm.square => [Figure(move: 'sq_separate')],
          _ => typed(line, lender),
        };
      });
      // English is treated as not reading the line, so the square decides.
      expect(asked, [DanceForm.square]);
      expect(moves(read!), ['sq_separate']);
    });

    test('a line that is no square call\'s name reaches the square lender '
        'and is not read', () {
      // In an English dance with squares borrowing, a line contra leaves
      // unread reaches the square lender, whose name-only reader (ADR-010
      // §9) reads nothing of it.
      final asked = <DanceForm>[];
      expect(
        borrowedWith(withSquares, 'siding', DanceForm.ecd, (line, lender) {
          asked.add(lender.form);
          return readAsLender(line, lender);
        }),
        isNull,
      );
      expect(asked, [DanceForm.contra, DanceForm.square]);
    });
  });

  group('free-text entry', () {
    test("an ECD-only line in a contra dance is ECD's figure", () {
      // Control: contra's grammar does not read it; ECD's does, as a figure
      // contra has no counterpart for.
      expect(moves(typed('siding', contra)), ['custom']);
      expect(moves(typed('siding', ecd)), ['ecd_siding']);
      expect(counterparts.isShadowed('ecd_siding', DanceForm.contra), isFalse);

      final read = typed('siding', contra, danceForm: DanceForm.contra);
      expect(moves(read), ['ecd_siding']);
      expect(
        counterparts.isLabelledBorrowing('ecd_siding', DanceForm.contra),
        isTrue,
      );
    });

    test("each unread side of a meanwhile is read on its own (the "
        'maintainer, 13 December 2026)', () {
      // Control: contra reads one side, and English reads none of the line,
      // so it is not borrowed whole.
      const line = 'Men allemande left 1/2 || Women turn single right';
      expect(moves(typed(line, contra)), ['meanwhile(allemande, custom)']);
      expect(moves(typed(line, ecd)), ['custom']);

      expect(moves(typed(line, contra, danceForm: DanceForm.contra)), [
        'meanwhile(allemande, ecd_turn_single)',
      ]);
      // A typed `while` is a meanwhile too, and Re-check cannot tell the two
      // apart, so it borrows per side as well (the agent's call).
      expect(
        moves(
          typed(
            'Men allemande left half while women turn single right',
            contra,
            danceForm: DanceForm.contra,
          ),
        ),
        ['meanwhile(allemande, ecd_turn_single)'],
      );
    });

    test('a sequence of unshadowed ECD figures is read whole', () {
      expect(moves(typed('set and turn single', contra)), ['custom']);
      expect(
        moves(
          typed('set and turn single', contra, danceForm: DanceForm.contra),
        ),
        ['sequence(ecd_set, ecd_turn_single)'],
      );
    });

    test("a line contra's grammar reads keeps contra's reading, though ECD's "
        'reads it too', () {
      // Control: each grammar reads `lead up`, ECD's as a figure contra has
      // no counterpart for, so only the order decides.
      expect(moves(typed('lead up', contra)), ['up_the_hall']);
      expect(moves(typed('lead up', ecd)), ['ecd_lead']);
      expect(counterparts.isShadowed('ecd_lead', DanceForm.contra), isFalse);

      expect(moves(typed('lead up', contra, danceForm: DanceForm.contra)), [
        'up_the_hall',
      ]);
    });

    test('a line whose ECD reading holds a shadowed figure stays custom', () {
      // Control: ECD reads the whole line, one of its figures a circle,
      // which contra's circle shadows.
      expect(moves(typed('siding; circle left', contra)), ['custom']);
      expect(moves(typed('siding; circle left', ecd)), [
        'ecd_siding',
        'ecd_circle',
      ]);
      expect(counterparts.isShadowed('ecd_circle', DanceForm.contra), isTrue);

      expect(
        moves(
          typed('siding; circle left', contra, danceForm: DanceForm.contra),
        ),
        ['custom'],
      );
    });

    test('a line ECD reads only in part stays custom', () {
      expect(moves(typed('siding; zork', contra)), ['custom']);
      expect(moves(typed('siding; zork', ecd)), ['custom']);
      expect(
        moves(typed('siding; zork', contra, danceForm: DanceForm.contra)),
        ['custom'],
      );
    });

    test("a contra-only line in an English dance is contra's figure", () {
      expect(moves(typed('star through', ecd)), ['custom']);
      expect(moves(typed('star through', contra)), ['star_through']);
      expect(counterparts.isShadowed('star_through', DanceForm.ecd), isFalse);

      expect(moves(typed('star through', ecd, danceForm: DanceForm.ecd)), [
        'star_through',
      ]);
    });

    test("contra's pass by, an alias, stays custom in an English dance: "
        'ECD\'s pass through stands for the figure it names', () {
      // Control: contra reads the whole line as its alias.
      expect(moves(typed('pass by', ecd)), ['custom']);
      expect(moves(typed('pass by', contra)), ['pass_by']);
      expect(counterparts.isShadowed('pass_by', DanceForm.ecd), isTrue);

      expect(moves(typed('pass by', ecd, danceForm: DanceForm.ecd)), [
        'custom',
      ]);
    });

    test('a square dance falls back to contra, then English (ADR-010 §9, '
        'the flip)', () {
      // Control: the square dance's own reading leaves each line unread;
      // contra's grammar reads `California twirl` and `neighbors swing`,
      // ECD's alone reads `siding`; squares have a swing of their own.
      for (final line in ['siding', 'California twirl', 'neighbors swing']) {
        expect(moves(typed(line, square)), ['custom'], reason: line);
      }
      expect(moves(typed('siding', contra)), ['custom']);
      expect(moves(typed('California twirl', contra)), ['california_twirl']);
      expect(
        counterparts.isShadowed('california_twirl', DanceForm.square),
        isFalse,
      );
      expect(moves(typed('neighbors swing', contra)), ['swing']);
      expect(counterparts.isShadowed('swing', DanceForm.square), isTrue);

      expect(moves(typed('siding', square, danceForm: DanceForm.square)), [
        'ecd_siding',
      ]);
      expect(
        moves(typed('California twirl', square, danceForm: DanceForm.square)),
        ['california_twirl'],
      );
      // Contra reads `neighbors swing` first and decides: its swing is
      // shadowed, so the line stays text rather than going on to English.
      expect(
        moves(typed('neighbors swing', square, danceForm: DanceForm.square)),
        ['custom'],
      );
    });

    test('with no dance form (a combination) nothing is borrowed', () {
      expect(moves(typed('siding', contra)), ['custom']);
    });
  });

  group('takesBorrowedReading', () {
    final siding = parseFreeTextFigureEntry('siding', taxonomy: ecd).single;

    test("takes a reading of the lender's unshadowed figures", () {
      expect(siding.move, 'ecd_siding');
      expect(
        takesBorrowedReading([siding], DanceForm.contra, DanceForm.ecd),
        isTrue,
      );
    });

    test('refuses a reading with an unread part', () {
      expect(
        takesBorrowedReading(
          [siding, customFigure('zork', origin: CustomOrigin.importGap)],
          DanceForm.contra,
          DanceForm.ecd,
        ),
        isFalse,
      );
    });

    test('refuses a contra reading with an unread part in an English '
        'dance', () {
      // A custom line's ID is contra's own, so only the custom check turns
      // it away when contra lends.
      final starThrough = parseFreeTextFigureEntry(
        'star through',
        taxonomy: contra,
      ).single;
      expect(starThrough.move, 'star_through');
      expect(
        takesBorrowedReading([starThrough], DanceForm.ecd, DanceForm.contra),
        isTrue,
      );
      expect(
        takesBorrowedReading(
          [starThrough, customFigure('zork', origin: CustomOrigin.importGap)],
          DanceForm.ecd,
          DanceForm.contra,
        ),
        isFalse,
      );
    });

    test('refuses an empty reading, and a figure of another form', () {
      expect(
        takesBorrowedReading([], DanceForm.contra, DanceForm.ecd),
        isFalse,
      );
      expect(
        takesBorrowedReading(
          [Figure(move: 'swing')],
          DanceForm.contra,
          DanceForm.ecd,
        ),
        isFalse,
      );
    });
  });

  group('Re-check unrecognized figures', () {
    Figure gap(String text) =>
        customFigure(text, origin: CustomOrigin.importGap);

    test("upgrades an ECD-only line in a contra dance to ECD's figure", () {
      final out = reparseImportGapFigures([gap('siding')], taxonomy: contra);
      expect(out.upgradedCount, 1);
      expect(moves(out.figures), ['ecd_siding']);
    });

    test('keeps a line whose ECD reading is shadowed', () {
      // Control: ECD's grammar reads `circle left`, as a figure contra's
      // circle shadows; contra's own reading is what the line is upgraded to.
      expect(moves(typed('circle left', ecd)), ['ecd_circle']);
      final out = reparseImportGapFigures([
        gap('circle left'),
      ], taxonomy: contra);
      expect(moves(out.figures), ['circle']);
    });

    test("upgrades a contra-only line in an English dance to contra's "
        'figure', () {
      final out = reparseImportGapFigures([gap('star through')], taxonomy: ecd);
      expect(moves(out.figures), ['star_through']);
    });

    test('falls back to contra, then English, in a square dance (ADR-010 '
        '§9, the flip)', () {
      // Control: see free-text entry's test of the same lines.
      expect(counterparts.isShadowed('swing', DanceForm.square), isTrue);
      final out = reparseImportGapFigures([
        gap('siding'),
        gap('California twirl'),
        gap('neighbors swing'),
      ], taxonomy: square);
      expect(moves(out.figures), ['ecd_siding', 'california_twirl', 'custom']);
      expect(out.upgradedCount, 2);
    });
  });

  group('importers', () {
    test("a spreadsheet's contra row reads an ECD-only line as ECD's "
        'figure', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final pipeline = ImportPipeline(
        DanceRepository(db, contraTaxonomy),
        ChoreographerRepository(db),
      );
      final batch = await pipeline.plan(
        CsvAdapter(),
        ImportRequest(
          payload:
              'Title,Form,Figures\r\n'
              'A,contra,"A1  siding\nA2  lead up\nB1  siding; circle left"\r\n',
          options: {
            CsvAdapter.mappingOption: CsvImportMapping(
              separator: ',',
              hasHeader: true,
              columns: const [
                CsvColumnMapping(CsvColumnTarget.title),
                CsvColumnMapping(CsvColumnTarget.form),
                CsvColumnMapping(CsvColumnTarget.figures),
              ],
            ),
          },
        ),
      );
      final dance = batch.records.single.draft.dance;
      expect(dance.form, DanceForm.contra);
      expect(moves((dance.figuresSource as DecodedFigures).figures), [
        'ecd_siding',
        'up_the_hall',
        'custom',
      ]);
    });

    test("an English row's borrowed contra figure keeps its count in bars, "
        "as the app's own export writes it", () async {
      // Positive control: the ECD grammar leaves the line unread and the
      // contra grammar reads it, unshadowed, at a default other than the
      // stated count.
      const line = 'box circulate (4 bars)';
      expect(typed(line, ecd).single.isCustom, isTrue);
      final contraReading = typed('box circulate', contra);
      expect(moves(contraReading), ['box_circulate']);
      expect(contraReading.single.params['beats'], isNot(12));
      expect(counterparts.isShadowed('box_circulate', DanceForm.ecd), isFalse);

      final db = openTestDatabase();
      addTearDown(db.close);
      final pipeline = ImportPipeline(
        DanceRepository(db, contraTaxonomy),
        ChoreographerRepository(db),
      );
      final batch = await pipeline.plan(
        CsvAdapter(),
        ImportRequest(
          payload:
              'Title,Form,Meter,Figures\r\n'
              'A,english,3/4,"A1  $line"\r\n',
          options: {
            CsvAdapter.mappingOption: CsvImportMapping(
              separator: ',',
              hasHeader: true,
              columns: const [
                CsvColumnMapping(CsvColumnTarget.title),
                CsvColumnMapping(CsvColumnTarget.form),
                CsvColumnMapping(CsvColumnTarget.meter),
                CsvColumnMapping(CsvColumnTarget.figures),
              ],
            ),
          },
        ),
      );
      final dance = batch.records.single.draft.dance;
      expect(dance.form, DanceForm.ecd);
      final figures = (dance.figuresSource as DecodedFigures).figures;
      expect(moves(figures), ['box_circulate']);
      expect(figures.single.params['beats'], 12);
    });

    test("a contra row's borrowed line in the caller's dialect reads back, "
        "as the app's own export writes it", () async {
      // Positive control: in Leads/Follows words, neither grammar reads the
      // line as written; ECD's reads it in canonical words, unshadowed. A
      // single dancer (`first follow`): ECD's reader reads the plural
      // `follows` as written, in any dialect (#2954).
      const line = 'first follow cross right shoulder';
      final canonical = canonicalizeText(line, Dialect.leadsFollows);
      expect(moves(readEcdLineFigures(line, beats: 4)), ['custom']);
      expect(moves(readEcdLineFigures(canonical, beats: 4)), ['ecd_cross']);
      expect(moves(typed(canonical, contra)), ['custom']);
      expect(counterparts.isShadowed('ecd_cross', DanceForm.contra), isFalse);

      Future<List<String>> imported({required bool withDialect}) async {
        final db = openTestDatabase();
        addTearDown(db.close);
        final pipeline = ImportPipeline(
          DanceRepository(db, contraTaxonomy),
          ChoreographerRepository(db),
        );
        final batch = await pipeline.plan(
          CsvAdapter(),
          ImportRequest(
            payload: 'Title,Form,Figures\r\nA,contra,"A1  $line"\r\n',
            options: {
              CsvAdapter.mappingOption: CsvImportMapping(
                separator: ',',
                hasHeader: true,
                columns: const [
                  CsvColumnMapping(CsvColumnTarget.title),
                  CsvColumnMapping(CsvColumnTarget.form),
                  CsvColumnMapping(CsvColumnTarget.figures),
                ],
                vocabulary: withDialect
                    ? CsvValueVocabulary(
                        dialects: DialectsByForm.all(Dialect.leadsFollows),
                      )
                    : const CsvValueVocabulary(),
              ),
            },
          ),
        );
        final dance = batch.records.single.draft.dance;
        return moves((dance.figuresSource as DecodedFigures).figures);
      }

      expect(await imported(withDialect: false), ['custom']);
      expect(await imported(withDialect: true), ['ecd_cross']);
    });
  });
  // The maintainer, 13 December 2026: a `||` line that mixes the forms
  // borrows per side; 22 December 2026: every contra import path reads
  // borrowed figures, not the Caller's Box import alone.
  group("the spreadsheet import: a meanwhile's sides", () {
    // Real lines (Caller's Box dances 11842 and 1045), as a row's figures
    // cell holds them.
    const mixed = 'Men allemande left 1/2 || Women turn single right';
    const archLine = 'Ones arch || Others lead up under arch';

    late ImportPipeline pipeline;
    setUp(() {
      final db = openTestDatabase();
      addTearDown(db.close);
      pipeline = ImportPipeline(
        DanceRepository(db, contraTaxonomy),
        ChoreographerRepository(db),
      );
    });

    Future<Dance> planned(String csv, CsvImportMapping mapping) async {
      final batch = await pipeline.plan(
        CsvAdapter(),
        ImportRequest(
          payload: csv,
          options: {CsvAdapter.mappingOption: mapping},
        ),
      );
      return batch.records.single.draft.dance;
    }

    // The figures of a row of a dance of [form] whose figures cell is [cell].
    Future<List<Figure>> imported(
      DanceForm form,
      String cell, {
      CsvValueVocabulary vocabulary = const CsvValueVocabulary(),
    }) async {
      final dance = await planned(
        'Title,Form,Figures\r\nA,${form.name},"$cell"\r\n',
        CsvImportMapping(
          separator: ',',
          hasHeader: true,
          columns: const [
            CsvColumnMapping(CsvColumnTarget.title),
            CsvColumnMapping(CsvColumnTarget.form),
            CsvColumnMapping(CsvColumnTarget.figures),
          ],
          vocabulary: vocabulary,
        ),
      );
      expect(dance.form, form);
      return (dance.figuresSource as DecodedFigures).figures;
    }

    // The maintainer, 27 December 2026: "if neither side reads the whole thing
    // should stay text", and the same day of a `||`.
    group('a `while` or `||` line neither side of which reads is one text', () {
      // Dances 6590, 20161, 18293 and 12616, in The Caller's Box's words.
      const lines = [
        'Stomp; stomp; stomp while falling back from partner',
        'Ones turn away from each other under own hands, forming arch while '
            'still holding onto other lines',
        'Ones push back from each other || Twos meet',
        'Left-hand side turn as couples || Right-hand side turn alone',
      ];
      for (final line in lines) {
        test('"$line"', () async {
          for (final (path, read, typed) in [
            (
              'typed',
              parseFreeTextFigureEntry(
                '$line (4)',
                taxonomy: contra,
                danceForm: DanceForm.contra,
              ),
              true,
            ),
            (
              'spreadsheet',
              await imported(DanceForm.contra, 'A1  $line (4 beats)'),
              false,
            ),
            (
              "Caller's Companion",
              (ccImported('Contra', ['(4) $line']).figuresSource
                      as DecodedFigures)
                  .figures,
              false,
            ),
            ('ContraDB', contraDbImported([(4, line)]), false),
            ("The Caller's Box", tcbImported(['(4) $line']), false),
          ]) {
            expect(moves(read), ['custom'], reason: path);
            expect(read.single.beats, 4, reason: path);
            // Typed entry keeps an unread line with its count, as typed.
            expect(
              read.single.params['text'],
              typed ? '$line (4)' : line,
              reason: path,
            );
          }
        });
      }

      test('but one with a side that reads keeps its two sides', () async {
        // Dance 11452.
        const line =
            'Partner right shoulder round 1 & 3/4, while falling back from '
            'center';
        const split = ['meanwhile(shoulder_round, custom)'];
        expect(
          moves(
            parseFreeTextFigureEntry(
              line,
              taxonomy: contra,
              danceForm: DanceForm.contra,
            ),
          ),
          split,
        );
        expect(
          moves(await imported(DanceForm.contra, 'A1  $line (12 beats)')),
          split,
        );
        expect(moves(contraDbImported([(12, line)])), split);
      });

      test('also where a side reads on a line of its own, which Re-check then '
          'reads', () async {
        // Dance 16357. A side's own reader leaves the roll away's brackets
        // unread.
        const line =
            '[All eight] In a ring, go forward and back while partner roll away '
            '(M roll L, W side-step R)';
        for (final (path, read) in [
          (
            'typed',
            parseFreeTextFigureEntry(
              line,
              taxonomy: contra,
              danceForm: DanceForm.contra,
            ),
          ),
          (
            'spreadsheet',
            await imported(DanceForm.contra, 'A1  $line (8 beats)'),
          ),
          (
            "Caller's Companion",
            (ccImported('Contra', ['(8) $line']).figuresSource
                    as DecodedFigures)
                .figures,
          ),
        ]) {
          expect(moves(read), ['custom'], reason: path);
          expect(
            moves(
              reparseImportGapFigures(
                read,
                taxonomy: contra,
                phraseStructure: PhraseStructure.standard,
              ).figures,
            ),
            ['meanwhile(custom, roll_away)'],
            reason: path,
          );
        }
        expect(moves(contraDbImported([(8, line)])), [
          'meanwhile(custom, roll_away)',
        ]);
      });

      test(
        'and where Re-check reads no side, though one reads on a line of its '
        'own',
        () async {
          // Dance 10834, whose first side The Caller's Box import reads.
          const line =
              '(4) Men walk forward; form long wave in center || Women stay';
          expect(moves(tcbImported([line])), [
            'meanwhile(form_a_long_wave, custom)',
          ]);
          for (final (path, read) in [
            (
              'typed',
              parseFreeTextFigureEntry(
                line,
                taxonomy: contra,
                danceForm: DanceForm.contra,
              ),
            ),
            // (Among other lines: a cell of one line is read at its `;` before
            // its `||`.)
            (
              'spreadsheet',
              (await imported(
                DanceForm.contra,
                'A1  $line\nA2  (8) Neighbor swing',
              )).take(1).toList(),
            ),
            (
              "Caller's Companion",
              (ccImported('Contra', [line]).figuresSource as DecodedFigures)
                  .figures,
            ),
          ]) {
            expect(moves(read), ['custom'], reason: path);
            expect(
              moves(
                reparseImportGapFigures(
                  read,
                  taxonomy: contra,
                  phraseStructure: PhraseStructure.standard,
                ).figures,
              ),
              ['custom'],
              reason: path,
            );
          }
        },
      );

      test('a facing on each side is one text with its count in front', () {
        // Dance 18327. A `Women face up` typed as a line of its own is English's
        // face.
        const line = '(0) Men face down || Women face up';
        expect(
          moves(
            parseFreeTextFigureEntry(
              line,
              taxonomy: contra,
              danceForm: DanceForm.contra,
            ),
          ),
          ['custom'],
        );
      });

      test('a line with both `||` and `while` is split at the `||`', () async {
        // Dance 10171. A ContraDB row is only ever split at a `while`, and
        // neither piece reads there.
        const line =
            'Men petronella turn || Women trade by left while spinning right; '
            'finish back-to-back in center facing neighbor';
        final read = tcbImported(['(4) $line']);
        expect(moves(read), ['meanwhile(petronella, custom)']);
        for (final (path, other) in [
          (
            'typed',
            parseFreeTextFigureEntry(
              '(4) $line',
              taxonomy: contra,
              danceForm: DanceForm.contra,
            ),
          ),
          (
            'spreadsheet',
            await imported(DanceForm.contra, 'A1  $line (4 beats)'),
          ),
          (
            "Caller's Companion",
            (ccImported('Contra', ['(4) $line']).figuresSource
                    as DecodedFigures)
                .figures,
          ),
        ]) {
          expect(other, read, reason: path);
        }
        expect(moves(contraDbImported([(4, line)])), ['custom']);
        // Re-check splits one that an earlier version kept whole.
        expect(
          moves(
            reparseImportGapFigures(
              [customFigure(line, beats: 4, origin: CustomOrigin.importGap)],
              taxonomy: contra,
              phraseStructure: PhraseStructure.standard,
            ).figures,
          ),
          ['meanwhile(petronella, custom)'],
        );
      });

      test('and is one text where neither side of the `||` reads', () {
        // Dance 10171's line in Leads and Follows, words the Caller's Companion
        // import does not know.
        const sides = [
          'Leads petronella turn',
          'Follows trade by left while spinning right; '
              'finish back-to-back in center facing neighbor',
        ];
        final read =
            (ccImported('Contra', ['(4) ${sides.join(' || ')}']).figuresSource
                    as DecodedFigures)
                .figures;
        expect(moves(read), ['custom']);
        expect(read.single.beats, 4);
        expect(read.single.params['text'], sides.join(' || '));
      });

      test('three things at once are one text too', () {
        // Dance 16493.
        const line =
            '(8) Man one go down center to bottom || Woman one go down outside '
            'to bottom || Others arch';
        final read = tcbImported([line]).single;
        expect(read.isCustom, isTrue);
        expect(read.beats, 8);
        expect(
          read.params['text'],
          'role1 one go down center to bottom || role2 one go down outside to '
          'bottom || Others arch',
        );
      });

      test('a step under a title keeps its two sides, so the steps beside it '
          'that read stay', () {
        // Dance 17611. A block with a step of text is all text.
        final block = tcbImported([
          '(8) [Bottom two couples] Modified ladies chain to neighbor (along the '
              'set):',
          '     (4) Women pull by right',
          '     (4) Bottom couple courtesy turn || Center couple allemande left 1',
        ]).single;
        expect(moves([block]), [
          'sequence(pull_by, meanwhile(custom, custom))',
        ]);
        expect(
          block.params['title'],
          '[Bottom two couples] Modified role2s chain to neighbor (along the '
          'set)',
        );
      });

      test('the one text keeps a note and a progression mark', () {
        // No import gives such a pair either today; dance 12616's words.
        final pair = Figure.meanwhile(
          figures: [
            for (final side in [
              'Left-hand side turn as couples',
              'Right-hand side turn alone',
            ])
              customFigure(side, origin: CustomOrigin.importGap),
          ],
          beats: 4,
          progression: true,
        ).copyWith(note: 'with N2');
        final one = withUnreadPairsWhole([pair]).single;
        expect(
          one.params['text'],
          'Left-hand side turn as couples || Right-hand side turn alone',
        );
        expect(one.beats, 4);
        expect(one.note, 'with N2');
        expect(one.progression, isTrue);
        expect(one.customOrigin, CustomOrigin.importGap);
        // A side the caller wrote as a custom figure of their own is not unread.
        final own = pair.copyWith(
          params: {
            ...pair.params,
            'figures': [pair.subFigures.first, customFigure('Twos meet')],
          },
        );
        expect(withUnreadPairsWhole([own]).single, own);
      });

      test("a caller's shorthand for two such texts keeps them", () {
        // Dance 12616's words, as a shorthand saved while a line gave the pair.
        final pair = Figure.meanwhile(
          figures: [
            for (final side in [
              'Left-hand side turn as couples',
              'Right-hand side turn alone',
            ])
              customFigure(side, origin: CustomOrigin.importGap),
          ],
          beats: 4,
        );
        final shorthands = ShorthandMappings([
          ShorthandMapping(token: 'HST', figures: [pair]),
        ]);
        for (final form in [null, DanceForm.contra]) {
          for (final (line, beats) in [('hst', 4), ('(8) hst', 8)]) {
            final read = parseFreeTextFigureEntry(
              line,
              taxonomy: contra,
              danceForm: form,
              shorthands: shorthands,
            ).single;
            expect(moves([read]), ['meanwhile(custom, custom)'], reason: line);
            expect(read.subFigures, pair.subFigures, reason: line);
            expect(read.beats, beats, reason: line);
          }
        }
      });

      test(
        'so it is no figure in a spreadsheet cell that is a comment',
        () async {
          // Dance 6590's words behind a comment mark, which no corpus line has.
          // The cell would be a list if a step after the mark were a figure.
          final read = await imported(
            DanceForm.contra,
            '» All home; stomp while falling back from partner',
          );
          expect(
            read.single.params['text'],
            'All home; stomp while falling back from partner',
          );
        },
      );

      test("a ContraDB row's progression mark stays on the text", () {
        final read = contraDbImported([(4, '${lines.first} ⁋')]);
        expect(moves(read), ['custom']);
        expect(read.single.progression, isTrue);
      });

      test("a Caller's Companion square dance's line too", () {
        // Not corpus wording for a square dance: The Caller's Box has none.
        expect(
          moves(
            (ccImported('Square', ['(4) ${lines.first}']).figuresSource
                    as DecodedFigures)
                .figures,
          ),
          ['custom'],
        );
        // Dance 16959's words with their count last, which only a contra line's
        // is read off for the text.
        final counted =
            (ccImported('Square', [
                      'Birdie in the cage: Monkey in center while others circle '
                          'left around (8)',
                    ]).figuresSource
                    as DecodedFigures)
                .figures;
        expect(moves(counted), ['custom']);
        expect(counted.single.beats, 8);
        // Dance 1340's line in Follows and Leads. English reads the first side on
        // a line of its own.
        expect(
          moves(
            (ccImported('Square', [
                      '(4) Follows fall back while leads turn alone; face P1',
                    ]).figuresSource
                    as DecodedFigures)
                .figures,
          ),
          ['custom'],
        );
      });
    });

    test(
      "a side the row's own reading leaves unread is read as English",
      () async {
        // Control: contra's reading splits the line and leaves one side
        // unread, which contra has no figure like.
        final unread = parseFigureLinesFanOut(mixed, beats: 4);
        expect(moves(unread), ['meanwhile(allemande, custom)']);
        expect(
          counterparts.isShadowed('ecd_turn_single', DanceForm.contra),
          isFalse,
        );

        final figures = await imported(DanceForm.contra, 'A1  (4) $mixed');
        expect(moves(figures), ['meanwhile(allemande, ecd_turn_single)']);
        // The meanwhile holds the line's count, and the borrowed side none of
        // its own, as the side read beside it holds none.
        expect(figures.single.params['beats'], 4);
        expect(figures.single.subFigures.last.params, {
          'who': ['role2s'],
          'shoulder': 'right',
        });
        // What Re-check made of the line while the import left the side
        // unread.
        expect(
          figures,
          reparseImportGapFigures(unread, taxonomy: contra).figures,
        );
      },
    );

    test('a `while` line borrows per side as well, with a count the '
        "app's own export writes", () async {
      // Not corpus wording.
      const line = 'Neighbors balance while ones turn single right';
      expect(moves(parseFigureLinesFanOut(line, beats: 4)), [
        'meanwhile(balance, custom)',
      ]);
      final figures = await imported(DanceForm.contra, 'A1  $line (4 beats)');
      expect(moves(figures), ['meanwhile(balance, ecd_turn_single)']);
      expect(figures.single.params['beats'], 4);
    });

    test('a side neither form reads stays custom beside one that is '
        'borrowed', () async {
      final figures = await imported(DanceForm.contra, 'A1  (8) $archLine');
      expect(moves(figures), ['meanwhile(ecd_arch, custom)']);
      expect(
        figures.single.subFigures.last.params['text'],
        'Others lead up under arch',
      );
    });

    test('a side whose English reading is shadowed in the dance stays '
        'custom', () async {
      // Not corpus wording. Control: contra's reading leaves the side
      // unread, and English reads it as a circle, which contra has its own.
      const side = 'Hands four half way';
      expect(moves(parseFigureLinesFanOut(side, beats: 8)), ['custom']);
      expect(moves(readEcdLineFigures(side, beats: 8)), ['ecd_circle']);
      expect(counterparts.isShadowed('ecd_circle', DanceForm.contra), isTrue);

      final figures = await imported(
        DanceForm.contra,
        'A1  (8) Ones zork || $side',
      );
      expect(moves(figures), ['custom']);
      expect(figures.single.params['text'], 'Ones zork || $side');
    });

    test('a side that reads as one sequence is that sequence', () async {
      // Not corpus wording.
      expect(
        moves(
          await imported(
            DanceForm.contra,
            'A1  (8) Men zork || Women set and turn single',
          ),
        ),
        ['meanwhile(custom, sequence(ecd_set, ecd_turn_single))'],
      );
    });

    test("a side in the caller's dialect is read as the row's own lines "
        'are', () async {
      // Not corpus wording. Control: in Leads/Follows words English reads
      // the side only in canonical words (the whole-line test above).
      const side = 'first follow cross right shoulder';
      expect(moves(readEcdLineFigures(side, beats: 4)), ['custom']);
      expect(
        moves(
          readEcdLineFigures(
            canonicalizeText(side, Dialect.leadsFollows),
            beats: 4,
          ),
        ),
        ['ecd_cross'],
      );
      const cell = 'A1  (4) Neighbors balance || $side';
      expect(moves(await imported(DanceForm.contra, cell)), [
        'meanwhile(balance, custom)',
      ]);
      expect(
        moves(
          await imported(
            DanceForm.contra,
            cell,
            vocabulary: CsvValueVocabulary(
              dialects: DialectsByForm.all(Dialect.leadsFollows),
            ),
          ),
        ),
        ['meanwhile(balance, ecd_cross)'],
      );
    });

    test("a side in a caller's dialect is read with contra's grammar in that "
        'dialect, before the lenders', () async {
      final leadsFollows = CsvValueVocabulary(
        dialects: DialectsByForm.all(Dialect.leadsFollows),
      );
      Future<List<Figure>> inSheet(
        String cell, [
        CsvValueVocabulary vocabulary = const CsvValueVocabulary(),
      ]) => imported(DanceForm.contra, cell, vocabulary: vocabulary);

      // Dance 2659's line, as this app exports it in Leads/Follows: both sides.
      const both =
          'A1  leads allemande left twice (1 & 7/8) while follows orbit '
          'clockwise once (6 beats)';
      expect(moves(await inSheet(both)), ['custom']);
      final read = await inSheet(both, leadsFollows);
      expect(moves(read), ['meanwhile(allemande, orbit)']);
      expect(read.single.beats, 6);
      expect(read.single.subFigures.first.note, '(1 & 7/8)');
      expect(
        read,
        await inSheet(
          'A1  men allemande left twice (1 & 7/8) while women orbit clockwise '
          'once (6 beats)',
        ),
      );

      // Dance 15257's: one side reads, and the other keeps the sheet's words.
      final one = await inSheet(
        'A1  follows allemande left 1½ while leads shift left (one place) '
        '(8 beats)',
        leadsFollows,
      );
      expect(moves(one), ['meanwhile(allemande, custom)']);
      expect(
        one.single.subFigures.last.params['text'],
        'leads shift left (one place)',
      );

      // Contra's reading comes before English's change of places.
      const traded = 'A1  (8) Leads trade || Follows zork';
      expect(moves(await inSheet(traded)), [
        'meanwhile(ecd_change_places, custom)',
      ]);
      expect(moves(await inSheet(traded, leadsFollows)), [
        'meanwhile(pass_by, custom)',
      ]);

      // A line English reads whole is borrowed whole, before its sides are
      // looked at. Control: contra's own grammar reads the first side of this
      // line.
      const whole = 'Men trade while women turn single right';
      expect(moves(parseFigureLinesFanOut(whole, beats: 8)), [
        'meanwhile(pass_by, custom)',
      ]);
      expect(moves(await inSheet('A1  (8) $whole')), [
        'meanwhile(ecd_change_places, ecd_turn_single)',
      ]);
    });

    test("a line that reads as one figure in the caller's dialect is not kept "
        'as two sides', () async {
      // Three lines as this app exports them in Leads/Follows. The first two
      // figures are worded with a `while` of their own (dances 10 and 10082);
      // the third is a meanwhile whose last side is in the star's note (3434).
      Future<List<Figure>> inSheet(String line, Dialect dialect) => imported(
        DanceForm.contra,
        'A1  $line (8 beats)',
        vocabulary: CsvValueVocabulary(dialects: DialectsByForm.all(dialect)),
      );
      for (final (line, read) in [
        (
          'follows dance out while leads dance in to a long wave in the center - '
              'balance the wave',
          'form_a_long_wave',
        ),
        (
          'balance & box circulate - leads cross while follows loop left',
          'box_circulate',
        ),
        (
          'follows chain (to partner; Top group of four) while star right 4 '
              'places (Middle groups of four) while right left through (Bottom '
              'group of four)',
          'meanwhile(chain, star)',
        ),
      ]) {
        final figures = await inSheet(line, Dialect.leadsFollows);
        expect(moves(figures), [read], reason: line);
        expect(
          figures,
          await inSheet(
            line.replaceAll('follows', 'role2s').replaceAll('leads', 'role1s'),
            Dialect.canonical,
          ),
          reason: line,
        );
      }
    });

    test("a line the caller's dialect does not split is not split, and one "
        'that reads as written is not read again', () async {
      Future<List<Figure>> inSheet(String line) => imported(
        DanceForm.contra,
        'A1  $line (8 beats)',
        vocabulary: CsvValueVocabulary(
          dialects: DialectsByForm.all(Dialect.leadsFollows),
        ),
      );
      // Lines as this app exports them in Leads/Follows. A line that is one
      // text in the app's own words is one in the sheet's (dance 9716).
      const text =
          'leads allemande left 1 to place while follows orbit clockwise ½';
      final whole = (await inSheet(text)).single;
      expect(whole.params['text'], text);
      expect(whole.beats, 8);
      // One with a `;` is one text too, not the turn and then the cast (dance
      // 9578).
      expect(
        moves(
          await inSheet(
            "leads allemande right 3/4; finish in N1 neighbor's place while "
            'follows cast right',
          ),
        ),
        ['custom'],
      );
      // The last step of a titled sequence is not a side beside the rest
      // (dance 13264).
      const titled =
          'Spin the top - partner allemande right ½ and leads allemande left ¾ '
          'while follows orbit clockwise ¼';
      final spin = (await inSheet(titled)).single;
      expect(spin.isCustom, isTrue);
      expect(spin.params['text'], titled);
      // Dance 100: read as written, with the words after the wave as its note.
      final waves = await inSheet(
        'form long waves - second neighbor by the left, follows facing in, '
        'leads facing out - and balance',
      );
      expect(moves(waves), ['form_long_waves']);
      expect(waves.single.note, contains('follows facing in'));
    });

    test("a square row's sides are not read in the caller's dialect", () async {
      // Dance 2659's line again, which a contra row reads: a square dance's
      // sides stay as they were read (ADR-010 §9).
      Future<List<Figure>> inRow(DanceForm form) => imported(
        form,
        'A1  leads allemande left twice (1 & 7/8) while follows orbit '
        'clockwise once (6 beats)',
        vocabulary: CsvValueVocabulary(
          dialects: DialectsByForm.all(Dialect.leadsFollows),
        ),
      );
      expect(moves(await inRow(DanceForm.contra)), [
        'meanwhile(allemande, orbit)',
      ]);
      expect(moves(await inRow(DanceForm.square)), ['custom']);
    });

    test("no word or count of a line in a caller's dialect is lost", () async {
      // Guards against taking a side from the line's reading in the caller's
      // dialect by its position among the sides where the two readings split
      // the line at different places.
      Future<List<Figure>> inSheet(String cell) => imported(
        DanceForm.contra,
        cell,
        vocabulary: CsvValueVocabulary(
          dialects: DialectsByForm.all(Dialect.leadsFollows),
        ),
      );
      // Dance 16493's line, as this app exports it: one side reads, and the
      // other keeps the sheet's words, its own `while` among them.
      final arched = await inSheet(
        'A1  first lead up the hall while follow one go up center while Others '
        'arch (8 beats)',
      );
      expect(moves(arched), ['meanwhile(up_the_hall, custom)']);
      expect(
        arched.single.subFigures.last.params['text'],
        'follow one go up center while Others arch',
      );
      // Not corpus wording. A line with both `||` and `while`, which both
      // readings split at the `||`: every word is in a figure or in a side's
      // text.
      final both = await inSheet(
        'A1  (8) Follows chain || leads orbit clockwise 1/2 while twos turn '
        'single right',
      );
      expect(moves(both), ['meanwhile(chain, custom)']);
      expect(both.single.params['beats'], 8);
      expect(
        both.single.subFigures.last.params['text'],
        'leads orbit clockwise 1/2 while twos turn single right',
      );
      // A count the line's own reading does not take stays with the side
      // that is read.
      final counted = await inSheet('A1  (4,4) Leads trade || Follows zork');
      expect(moves(counted), ['meanwhile(pass_by, custom)']);
      expect(counted.single.subFigures.first.note, '4,4');
      expect(counted.single.subFigures.last.params['text'], 'Follows zork');
    });

    test("a sheet's dialect changes no side that holds none of its words: "
        "the row's own side reading stays as strict as it was", () async {
      // The app always passes a dialect, Larks/Robins unless the caller
      // chose another. Real lines (Caller's Box dances 10157 and 3320, and
      // two more of that corpus), whose sides the row's own reading keeps
      // custom though the same words read on a line of their own: an
      // either-or beside another (`A // B || C // D` does not mean the first
      // alternatives danced together), and a balance or a swing with words
      // after it.
      const lines = [
        "(6) Women allemande left 1 // Men allemande right 1 || Women star "
            "left 3/4 // Men star right 3/4 (caller's choice)",
        '(4) Men balance long wave in center || Women balance wave of two',
        '(4) Men walk forward; form long wave in center || Women stay',
        '(8) Men zork || Ones swing, twos follow',
      ];
      // Control: a side of each reads on a line of its own, so a reader
      // that read a side as a line would change it.
      expect(
        moves(
          await imported(
            DanceForm.contra,
            'A1  (4) Men balance long wave in center',
          ),
        ),
        ['balance'],
      );
      for (final line in lines) {
        // In a cell of its own, and among other lines.
        for (final cell in ['A1  $line', 'A1  $line\nA2  (8) Neighbor swing']) {
          final plain = await imported(DanceForm.contra, cell);
          expect(leavesLineUnread(plain), isTrue, reason: cell);
          for (final (name, dialect) in [
            ('Larks/Robins', Dialect.larksRobins),
            ('Leads/Follows', Dialect.leadsFollows),
          ]) {
            expect(
              await imported(
                DanceForm.contra,
                cell,
                vocabulary: CsvValueVocabulary(
                  dialects: DialectsByForm.all(dialect),
                ),
              ),
              plain,
              reason: '$name: $cell',
            );
          }
        }
      }
    });

    test(
      'a side read as a sequence has no count when it states none',
      () async {
        // Not corpus wording: English's reading counts the two steps.
        final figures = await imported(
          DanceForm.contra,
          'A1  (8) Men zork || Women set and turn single',
        );
        final steps = figures.single.subFigures.last;
        expect(moves([steps]), ['sequence(ecd_set, ecd_turn_single)']);
        expect(steps.beats, 0);
      },
    );

    test('a side that states a count of its own has it as its beats', () async {
      // Not corpus wording: the Caller's Box writes no count after a figure,
      // and its import keeps the number as the side's note.
      const line = '(8) Men zork || Women turn single right (4)';
      final figures = await imported(DanceForm.contra, 'A1  $line');
      expect(moves(figures), ['meanwhile(custom, ecd_turn_single)']);
      expect(figures.single.params['beats'], 8);
      expect(figures.single.subFigures.last.params['beats'], 4);
      expect(figures.single.subFigures.last.note, isNull);
      expect(tcbImported([line]).single.subFigures.last.note, '4');
      // Typed, with a count on each side.
      final typed = parseFreeTextFigureEntry(
        'Women turn single right (4) || Ones cast down (8)',
        taxonomy: contra,
        danceForm: DanceForm.contra,
      ).single;
      expect(moves([typed]), ['meanwhile(ecd_turn_single, cast)']);
      expect(typed.params['beats'], 8);
      expect(typed.subFigures.first.params['beats'], 4);
    });

    test("a count after a borrowed figure is the row's; two that disagree "
        'keep it text', () async {
      // An English figure with its count after it.
      final siding = (await imported(DanceForm.contra, 'Siding (8)')).single;
      expect(siding.move, 'ecd_siding');
      expect(siding.params['beats'], 8);
      expect(siding.note, isNull);
      final text = (await imported(
        DanceForm.contra,
        '(8) Circle left (4 beats)',
      )).single;
      expect(text.params['text'], '(8) Circle left');
      expect(text.params['beats'], 4);
    });

    test('a side whose `;` steps read only as several figures is not read, as a '
        'typed side is not', () async {
      // Dance 9705. Read alone, each side is two figures, and a side is one
      // figure or none ([withBorrowedSides]), so the line is one text. The
      // second line keeps the cell from being read as one line, which the import
      // would split at its `;`.
      const line =
          'Ones go up outside; turn alone || Twos lead down; turn alone';
      List<Figure> typed(String text) => parseFreeTextFigureEntry(
        text,
        taxonomy: contra,
        danceForm: DanceForm.contra,
      );
      for (final side in line.split(' || ')) {
        final alone = typed(side);
        expect(alone, hasLength(2), reason: side);
        expect(alone.any((f) => f.isCustom), isFalse, reason: side);
      }
      final figures = await imported(
        DanceForm.contra,
        'A1  (8) $line\nA2  (8) Neighbor swing',
      );
      expect(moves(figures), ['custom', 'swing']);
      expect(figures.first.params['text'], line);
      expect(figures.first.beats, 8);
      // Typed, a line kept as text keeps its count's words too.
      final text = typed('(8) $line').single;
      expect(text.params['text'], '(8) $line');
      expect(text.beats, 8);
    });

    test("a square row's sides are not offered to the lenders", () async {
      // Not corpus wording, but for the arch line. Control: the same sides
      // are read in a contra row. With no side read, the line is one text.
      const called = 'A1  (32) Ones zork || Grand square';
      expect(moves(await imported(DanceForm.contra, called)), [
        'meanwhile(custom, sq_grand_square)',
      ]);
      expect(moves(await imported(DanceForm.contra, 'A1  (8) $archLine')), [
        'meanwhile(ecd_arch, custom)',
      ]);
      const waved = 'Men walk forward; form long wave in center (2H)';

      expect(moves(await imported(DanceForm.square, called)), ['custom']);
      expect(moves(await imported(DanceForm.square, 'A1  (8) $archLine')), [
        'custom',
      ]);
      // (Among other lines: a cell of one line is read at its `;` before
      // its `||`.)
      final kept = await imported(
        DanceForm.square,
        'A1  (8) Heads zork || $waved\nA2  (8) Sides zork',
      );
      expect(moves(kept), ['custom', 'custom']);
      expect(
        kept.first.params['text'],
        'Heads zork || role1s walk forward; form long wave in center (2H)',
      );
      expect(kept.first.params['beats'], 8);
    });

    test("a side that is a square call's name reads in the caller's "
        'dialect, as a line does', () async {
      // Not corpus wording.
      const boxed = 'A1  (32) Ones zork || big box';
      final bigBox = CsvValueVocabulary(
        dialects: DialectsByForm.all(
          Dialect(name: 'Custom', moves: const {'sq_grand_square': 'big box'}),
        ),
      );
      expect(moves(await imported(DanceForm.contra, boxed)), ['custom']);
      final read = await imported(DanceForm.contra, boxed, vocabulary: bigBox);
      expect(moves(read), ['meanwhile(custom, sq_grand_square)']);
      expect(read.single.params['beats'], 32);
    });

    test('a side that says `loop` is not read as English into a contra '
        'dance, as a line that says it is not', () async {
      // Not corpus wording. English reads a loop as a turn single, and
      // contra as a cast of no places, so the line is never borrowed (#2967).
      // Control: English reads the side alone.
      const side = '1s and 2s loop right';
      expect(moves(readEcdLineFigures(side, beats: 0)), ['ecd_turn_single']);
      final looped = await imported(
        DanceForm.contra,
        'A1  (8) Men zork || $side',
      );
      expect(moves(looped), ['custom']);
      expect(looped.single.params['text'], 'role1s zork || $side');
      // The word on one side does not keep the other from being read.
      expect(
        moves(
          await imported(
            DanceForm.contra,
            'A1  (8) $side || Women turn single right',
          ),
        ),
        ['meanwhile(custom, ecd_turn_single)'],
      );
    });

    test("a side's bar range is counted in the row's meter, as a line's "
        'is', () async {
      // Not corpus wording. Four bars are 8 beats with no meter stated and
      // 12 in 3/4, on a side as on a line of its own.
      Future<List<Figure>> inMeter(String meter, String cell) async {
        final dance = await planned(
          'Title,Form,Meter,Figures\r\nA,contra,$meter,"$cell"\r\n',
          CsvImportMapping(
            separator: ',',
            hasHeader: true,
            columns: const [
              CsvColumnMapping(CsvColumnTarget.title),
              CsvColumnMapping(CsvColumnTarget.form),
              CsvColumnMapping(CsvColumnTarget.meter),
              CsvColumnMapping(CsvColumnTarget.figures),
            ],
          ),
        );
        return (dance.figuresSource as DecodedFigures).figures;
      }

      const barred = '5-8 Women turn single right';
      for (final (meter, beats) in [('', 8), ('3/4', 12)]) {
        final line = await inMeter(meter, 'A1  $barred');
        expect(moves(line), ['ecd_turn_single'], reason: meter);
        expect(line.single.params['beats'], beats, reason: meter);
        final sided = await inMeter(meter, 'A1  (8) Men zork || $barred');
        expect(moves(sided), ['meanwhile(custom, ecd_turn_single)']);
        expect(
          sided.single.subFigures.last.params['beats'],
          beats,
          reason: meter,
        );
      }
    });

    test('the import reads no count or mark off a side: a count that opens '
        "it is the lender's to read, as a note, and a progression mark "
        'keeps it text', () async {
      // Not corpus wording. The line's count and progression mark were read
      // off before it was split, so the import reads neither off a side.
      final counted = await imported(
        DanceForm.contra,
        'A1  (8) Men zork || (4) Women turn single right',
      );
      expect(moves(counted), ['meanwhile(custom, ecd_turn_single)']);
      expect(counted.single.params['beats'], 8);
      expect(counted.single.subFigures.last.note, '4');
      expect(counted.single.subFigures.last.params.containsKey('beats'), false);
      expect(counted.single.subFigures.last.progression, isFalse);

      final marked = await imported(
        DanceForm.contra,
        'A1  (8) Women turn single right ¶ || Men zork',
      );
      expect(moves(marked), ['custom']);
      // (A custom figure's text holds the import's canonical role words.)
      expect(
        marked.single.params['text'],
        'role2s turn single right ¶ || role1s zork',
      );
      expect(marked.single.progression, isFalse);
    });

    test('a side that reads as written is not read again in the '
        "caller's dialect", () async {
      // Not corpus wording. A caller's own dialect calls its first role
      // `ones`. Control: in that dialect's canonical words the side reads
      // too, as a turn single of another `who`.
      final ownWords = Dialect(
        name: 'Custom',
        roles: const {'role1': RoleTerm('one'), 'role2': RoleTerm('two')},
      );
      const side = 'Ones turn single right';
      expect(
        readEcdLineFigures(
          canonicalizeText(side, ownWords),
          beats: 0,
        ).single.params['who'],
        ['role1s'],
      );
      final read = await imported(
        DanceForm.contra,
        'A1  (8) Men zork || $side',
        vocabulary: CsvValueVocabulary(dialects: DialectsByForm.all(ownWords)),
      );
      expect(moves(read), ['meanwhile(custom, ecd_turn_single)']);
      expect(read.single.subFigures.last.params['who'], ['ones']);
    });

    test("these sides read the same from every import, as the Caller's "
        "Box import reads them: a lender reads a side's words as it reads "
        "a line's", () async {
      // Not corpus wording. What the English reader does with a line it
      // does with a side: an aside is the note, an aside that repeats the
      // note so far is not added again and a note joined from several
      // asides is cut; a bar range that opens the side, with its phrase
      // label, is its count; steps joined into one sequence share one
      // note, which the second step's `4` repeats. The square reader takes
      // a count for the call's. (A facing side has a test of its own,
      // later.)
      final repeated = 'Women turn single right ${'(and so on) ' * 3}'.trim();
      final long =
          'Women turn single right (${'alpha ' * 40}) (${'bravo ' * 40})';
      final sides = [
        'Women turn single right',
        'Women turn single right (slowly)',
        'Women turn single right (2H)',
        '(4) Women turn single right',
        'B1: 5-8 Women turn single right',
        'Grand square (4)',
        repeated,
        long,
        'Women set (4), turn single right (4)',
      ];
      final read = <String, Figure>{};
      for (final side in sides) {
        final line = '(8) Men zork || $side';
        final fromCallersBox = tcbImported([line]);
        expect(fromCallersBox.single.params['beats'], 8, reason: side);
        expect(
          await imported(DanceForm.contra, 'A1  $line'),
          fromCallersBox,
          reason: side,
        );
        expect(
          (ccImported('Contra', [line]).figuresSource as DecodedFigures)
              .figures,
          fromCallersBox,
          reason: side,
        );
        expect(
          contraDbImported([(8, 'Men zork while $side')]),
          fromCallersBox,
          reason: side,
        );
        read[side] = fromCallersBox.single.subFigures.last;
        expect(read[side]!.isCustom, isFalse, reason: side);
      }
      expect(read['Women turn single right (slowly)']!.note, 'slowly');
      expect(read['Women turn single right (2H)']!.note, '2H');
      final counted = read['(4) Women turn single right']!;
      expect(counted.note, '4');
      expect(counted.params.containsKey('beats'), isFalse);
      final barred = read['B1: 5-8 Women turn single right']!;
      expect(barred.move, 'ecd_turn_single');
      expect(barred.params['beats'], 8);
      expect(barred.note, isNull);
      expect(read['Grand square (4)']!.move, 'sq_grand_square');
      expect(read['Grand square (4)']!.params['beats'], 4);
      expect(read[repeated]!.note, 'and so on');
      expect(read[long]!.note, hasLength(kMaxFigureNote));
      final joined = read['Women set (4), turn single right (4)']!;
      expect(moves([joined]), ['sequence(ecd_set, ecd_turn_single)']);
      expect(joined.note, '4');
    });

    test('these sides whose steps a `;` separates are one sequence from every '
        'import where the English reader reads the side whole, and from the '
        "Caller's Box where it reads two figures", () async {
      // Not corpus wording. The cell's second line keeps the spreadsheet
      // import from reading the cell as one line, which it would split at
      // its `;`.
      Future<List<Figure>> expectAlike(String side, String reading) async {
        final line = '(8) Men zork || $side';
        final sheet = await imported(
          DanceForm.contra,
          'A1  $line\nA2  (8) Neighbor swing',
        );
        expect(moves(sheet), hasLength(2), reason: side);
        // Where neither side reads, the line is one text.
        expect(
          moves(sheet).first,
          reading == 'custom' ? 'custom' : 'meanwhile(custom, $reading)',
          reason: side,
        );
        final read = [sheet.first];
        expect(
          (ccImported('Contra', [line]).figuresSource as DecodedFigures)
              .figures,
          read,
          reason: side,
        );
        // A ContraDB row joins the two with `while`.
        final row = contraDbImported([(8, 'Men zork while $side')]);
        if (reading == 'custom') {
          expect(moves(row), ['custom'], reason: side);
        } else {
          expect(row, read, reason: side);
        }
        return read;
      }

      for (final side in [
        'Women set (4); turn single right (4)',
        'Twos lead up; turn single',
      ]) {
        await expectAlike(side, 'custom');
      }
      // The maintainer, 26 December 2026, of the Caller's Box's lines of several
      // figures: "Import as one sequence".
      expect(
        moves(tcbImported(['(8) Men zork || Twos lead up; turn single'])),
        ['meanwhile(custom, sequence(up_the_hall, ecd_turn_single))'],
      );
      for (final side in [
        'Women set; turn single right;',
        '1-4 Women set; turn single right',
        '(1-4) Women set; turn single right',
      ]) {
        final read = await expectAlike(
          side,
          'sequence(ecd_set, ecd_turn_single)',
        );
        expect(tcbImported(['(8) Men zork || $side']), read, reason: side);
      }
    });

    test('a facing side the text export writes with `while` stays text when '
        'the line is read back', () async {
      // Caller's Box 4492 and 18360 as the app exports them. Control:
      // English's grammar reads the whole line.
      const line = 'ones fall back while [Twos and threes] face neighbor';
      expect(moves(readEcdLineFigures(line)), [
        'meanwhile(ecd_fall_back, ecd_face)',
      ]);
      final dance = tcbImportedDance([
        '(2) Ones fall back || [Twos and threes] face neighbor',
      ]);
      final stored = (dance.figuresSource as DecodedFigures).figures;
      final text = danceToPlainText(
        dance,
        dialect: Dialect.canonical,
        authorNames: const [],
        formationLabel: 'Duple Improper',
        statusLabel: 'Active',
      );
      expect(text, contains('$line (2 beats)'));
      expect(
        typed('$line (2 beats)', contra, danceForm: DanceForm.contra),
        stored,
      );
      expect(await imported(DanceForm.contra, 'A1  $line (2 beats)'), stored);
      expect(
        moves(
          (ccImported('Contra', ['(2) $line']).figuresSource as DecodedFigures)
              .figures,
        ),
        ['meanwhile(ecd_fall_back, custom)'],
      );
      expect(moves(contraDbImported([(2, line)])), [
        'meanwhile(ecd_fall_back, custom)',
      ]);
    });

    test('a facing side of a contra `||` line stays text on import, and '
        'Re-check leaves it', () async {
      // Caller's Box 4492 and 18360. Control: English reads the words.
      const side = '[Twos and threes] face neighbor';
      const line = '(2) Ones fall back || $side';
      expect(moves(readEcdLineFigures(side)), ['ecd_face']);
      final read = await imported(DanceForm.contra, 'A1  $line');
      expect(moves(read), ['meanwhile(ecd_fall_back, custom)']);
      expect(read.single.subFigures.last.params['text'], side);
      expect(tcbImported([line]), read);
      expect(
        (ccImported('Contra', [line]).figuresSource as DecodedFigures).figures,
        read,
      );
      expect(reparseImportGapFigures(read, taxonomy: contra).upgradedCount, 0);
    });

    test('a line whose every side is a facing stays one line, typed and from '
        'every import', () async {
      // Caller's Box 18327 and 18328 as that import stores the line, and as
      // the app exports a copy stored with two face figures.
      const now = 'role1s face down || role2s face up';
      const before = 'role1s face down while role2s face up';
      for (final line in [now, before]) {
        final read = typed(line, contra, danceForm: DanceForm.contra);
        expect(moves(read), ['custom'], reason: line);
        expect(read.single.params['text'], line);
        expect(await imported(DanceForm.contra, 'A1  $line'), read);
        expect(
          (ccImported('Contra', [line]).figuresSource as DecodedFigures)
              .figures,
          read,
        );
        final row = contraDbImported([(0, line)]);
        expect(moves(row), ['custom'], reason: line);
        expect(row.single.params['text'], line);
        expect(
          reparseImportGapFigures(read, taxonomy: contra).upgradedCount,
          0,
        );
      }
    });

    test('the import leaves Re-check nothing to borrow', () async {
      final figures = await imported(
        DanceForm.contra,
        'A1  (4) $mixed\n'
        'A2  (8) $archLine\n'
        'B1  (8) Men zork || Women set and turn single\n'
        'B2  (4) Neighbors balance while ones turn single right',
      );
      // Control: each line came in as one meanwhile.
      expect(figures, hasLength(4));
      expect(figures.map((f) => f.isMeanwhile), everyElement(isTrue));
      final out = reparseImportGapFigures(figures, taxonomy: contra);
      expect(out.upgradedCount, 0);
      expect(out.figures, figures);
    });

    test('a text or Markdown file, read as a spreadsheet, borrows per side '
        'too', () async {
      final csv = textDocumentToCsv(
        readTextDocument('# Probe\n\nA1 (4) $mixed\n'),
      );
      final header = readCsv(csv).first;
      final dance = await planned(
        csv,
        CsvImportMapping(
          separator: ',',
          hasHeader: true,
          columns: textDocumentDefaultColumns(header, [
            for (final _ in header) CsvColumnMapping.ignore,
          ]),
        ),
      );
      expect(dance.form, DanceForm.contra);
      expect(moves((dance.figuresSource as DecodedFigures).figures), [
        'meanwhile(allemande, ecd_turn_single)',
      ]);
    });
  });

  // Real lines, from the frozen import corpus
  // (`test/imports/fixtures/figure_text_corpus.txt`).
  const crossLine = 'Robins cross Right shoulder';
  const shadowedLine = 'Partner swing; fall back';

  group("the Caller's Box import", () {
    List<Figure> imported(List<String> lines) => tcbImported(lines);

    List<Figure> tcbRead(String line) => parseFigureLines(
      line,
      beats: 4,
      frontEnd: tcbFigureFrontEnd,
      laterClausesShareLineCount: true,
    );

    test("reads a line its own reading leaves unrecognized as ECD's "
        'figure', () {
      // Control: the Caller's Box reading leaves it unread; ECD's reads it as
      // a figure contra has none like.
      expect(moves(tcbRead(crossLine)), ['custom']);
      expect(moves(readEcdLineFigures(crossLine, beats: 4)), ['ecd_cross']);
      expect(counterparts.isShadowed('ecd_cross', DanceForm.contra), isFalse);

      final figures = imported(['(4) $crossLine', '(4) Neighbor balance']);
      expect(moves(figures), ['ecd_cross', 'balance']);
      expect(figures.first.params['who'], ['role2s']);
      expect(figures.first.beats, 4);
    });

    test('an arm turn with a bare number is borrowed as that many times '
        'round', () {
      // Dance 2267.
      final arms = imported([
        '(8) Partner arm left 1',
        '(8) Partner arm right 1',
      ]);
      expect(
        [for (final f in arms) (f.move, f.params['hand'], f.params['travel'])],
        [('ecd_arm_turn', 'left', 1.0), ('ecd_arm_turn', 'right', 1.0)],
      );
    });

    test("reads an English turn's amount written with `&`, where contra's "
        'own turn keeps its reading', () {
      // Caller's Box dance 11218.
      final arm = imported(['(8) Ones arm right 1 & 1/2']).single;
      expect(arm.move, 'ecd_arm_turn');
      expect(arm.params, {
        'who': ['ones'],
        'hand': 'right',
        'travel': 1.5,
        'beats': 8,
      });
      // Control: contra's reader reads its own turn, so no lender is asked.
      final allemande = imported([
        '(8) Neighbor allemande right 1 & 1/2',
      ]).single;
      expect(allemande.move, 'allemande');
      expect(allemande.params['travel'], 1.5);
    });

    test("reads a compound's unrecognized heading as ECD's figure, its "
        'steps kept as the note', () {
      // Control: a step the Caller's Box reading leaves unread keeps the
      // block from reading as its steps.
      expect(moves(tcbRead('Robins zork')), ['custom']);

      final figures = imported([
        '(4) $crossLine:',
        '    (2) Robins zork',
        '    (2) Neighbor balance',
      ]);
      expect(moves(figures), ['ecd_cross']);
      expect(figures.single.beats, 4);
      expect(figures.single.note, contains('(2) role2s zork'));
    });

    test(
      'takes contra\'s figure, not the English one it shadows, for a step of a '
      'line',
      () {
        // Control: ECD reads the whole line, its swing shadowed by contra's.
        expect(moves(tcbRead(shadowedLine)), ['custom']);
        expect(moves(readEcdLineFigures(shadowedLine, beats: 4)), [
          'ecd_swing',
          'ecd_fall_back',
        ]);
        expect(counterparts.isShadowed('ecd_swing', DanceForm.contra), isTrue);

        expect(
          readTcbBorrowedFigures(
            shadowedLine,
            beats: 8,
            danceForm: DanceForm.contra,
          ),
          isNull,
        );
        expect(moves(imported(['(8) $shadowedLine'])), [
          'sequence(swing, ecd_fall_back)',
        ]);
      },
    );

    test(
      "reads a numbered dancer's code through English's grammar (#2981)",
      () {
        // Control: contra's reader leaves both lines, which name `N2`; English
        // country dance reads the code, so the lines are borrowed whole.
        Figure only(String line) => readTcbBorrowedFigures(
          line,
          beats: 8,
          danceForm: DanceForm.contra,
        )!.single;
        final set = only('ones set to N2');
        expect(set.move, 'ecd_set');
        expect(set.params['whom'], 'nextNeighbors');
        final cross = only("ones cross to N2's place");
        expect(cross.params['destination'], 'placeOf');
        expect(cross.params['destinationOf'], 'nextNeighbors');
      },
    );

    // The maintainer, 13 December 2026: a `||` line that mixes contra and
    // English figures borrows per side.
    group("a `||` line's sides", () {
      // Real lines (Caller's Box dances 11842 and 1045).
      const mixed = 'Men allemande left 1/2 || Women turn single right';
      const archLine = 'Ones arch || Others lead up under arch';

      test('a side its own reading leaves unread is read as English', () {
        // Control: the whole line reads as neither form's figures.
        expect(moves(tcbRead(mixed)), ['meanwhile(allemande, custom)']);
        expect(
          readTcbBorrowedFigures(mixed, beats: 4, danceForm: DanceForm.contra),
          isNull,
        );

        final figures = imported(['(4) $mixed']);
        expect(moves(figures), ['meanwhile(allemande, ecd_turn_single)']);
        final turn = figures.single.subFigures.last;
        expect(turn.params['who'], ['role2s']);
        expect(turn.params['shoulder'], 'right');
      });

      test('a side neither form reads stays custom beside one that is '
          'borrowed', () {
        expect(moves(imported(['(8) $archLine'])), [
          'meanwhile(ecd_arch, custom)',
        ]);
      });

      test('a side that reads only as several figures is one sequence of them '
          '(the maintainer, 26 December 2026)', () {
        // Not corpus wording. Control: English reads the side as two steps.
        const side = 'Women set; turn single';
        expect(
          readTcbBorrowedFigures(side, beats: 4, danceForm: DanceForm.contra),
          hasLength(2),
        );
        expect(moves(imported(['(4) Men allemande left 1/2 || $side'])), [
          'meanwhile(allemande, sequence(ecd_set, ecd_turn_single))',
        ]);
      });

      test('a `;` line is not a meanwhile: its steps are one sequence', () {
        // Not corpus wording. Control: English reads the clause alone, but the
        // line as a whole holds a swing, which contra's shadows, so it is not
        // borrowed.
        const clause = 'Women turn single right';
        const line = 'Partner swing; $clause';
        expect(
          readTcbBorrowedFigures(line, beats: 8, danceForm: DanceForm.contra),
          isNull,
        );
        expect(moves(imported(['(8) $line'])), [
          'sequence(swing, ecd_turn_single)',
        ]);
      });

      test('a side that reads as one sequence is that sequence', () {
        // Not corpus wording.
        expect(
          moves(
            imported([
              '(8) Men allemande left 1/2 || Women set and turn single',
            ]),
          ),
          ['meanwhile(allemande, sequence(ecd_set, ecd_turn_single))'],
        );
      });

      test('a line whose every side is a facing is one line of text, or the '
          'note of the figure before it', () {
        // Caller's Box 18327 and 18328, the first line of each dance.
        const both = '(0) Men face down || Women face up';
        final first = imported([both]);
        expect(moves(first), ['custom']);
        expect(
          first.single.params['text'],
          'role1s face down || role2s face up',
        );
        // Not in the corpus after a figure; the maintainer's ruling says so.
        final after = imported(['(8) Neighbor swing', both]);
        expect(moves(after), ['swing']);
        expect(after.single.note, 'role1s face down || role2s face up');
        // 16206: beside a side that reads, the facing is a side of text.
        final beside = imported([
          '(8) Women left shoulder round 1 & 1/2; face up || Men face down',
        ]);
        expect(moves(beside), ['meanwhile(shoulder_round, custom)']);
        expect(beside.single.subFigures.first.note, 'face up');
        expect(
          beside.single.subFigures.last.params['text'],
          'role1s face down',
        );
        // Re-check gives neither a face figure.
        for (final figures in [first, beside]) {
          expect(
            reparseImportGapFigures(
              figures,
              taxonomy: contra,
              source: ProvenanceSource.callersbox,
            ).upgradedCount,
            0,
          );
        }
        // Control: an English dance's own side does read as its face.
        expect(
          moves(
            reparseImportGapFigures(
              beside,
              taxonomy: shippedTaxonomies.forForm(DanceForm.ecd),
            ).figures,
          ),
          ['meanwhile(shoulder_round, ecd_face)'],
        );
      });

      test('a facing line of its own is still not borrowed, and a side that '
          'says what shape dancers form stays custom', () {
        // The facing line is the figure before it's `endFacing` or note, or
        // custom text (the maintainer's rulings of 11 and 12 December 2026).
        // Control: English reads the line alone.
        expect(moves(readEcdLineFigures('Face neighbor', beats: 2)), [
          'ecd_face',
        ]);
        expect(moves(imported(['(2) Face neighbor'])), ['custom']);
        expect(
          readTcbBorrowedFigures(
            'Face neighbor',
            beats: 2,
            danceForm: DanceForm.contra,
          ),
          isNull,
        );
        final after = imported(['(8) Neighbor swing', '(0) Face partner']);
        expect(moves(after), ['swing']);
        // Not corpus wording.
        for (final side in [
          'Form a ring',
          'Form square',
          'Form facing star',
          'Women form a ring',
          'Face across',
          'Others face up',
          'Men face left',
        ]) {
          expect(moves(imported(['(4) Men allemande left 1/2 || $side'])), [
            'meanwhile(allemande, custom)',
          ], reason: side);
        }
        // Controls: the import's own guard names each of these.
        for (final statement in [
          'Form a ring',
          'Form square',
          'Face across',
          'Others face up',
          'role1s face left',
        ]) {
          expect(
            isTcbFacingOrFormingStatement(statement),
            isTrue,
            reason: statement,
          );
        }
      });

      test('a side read as a container that would nest too deep stays '
          'custom', () {
        final gapLine = tcbRead(mixed).single;
        final sequence = readTcbBorrowedFigures(
          'role2s set and turn single',
          beats: 0,
          danceForm: DanceForm.contra,
        )!.single;
        expect(sequence.isSequence, isTrue);
        final nested = sequence.copyWith(
          params: {
            ...sequence.params,
            'figures': [sequence.subFigures.first, gapLine],
          },
        );
        // A pass-list sequence (a grand right and left read from its passes)
        // stays custom on a side, as Re-check keeps one.
        final passList = sequence.copyWith(
          params: {...sequence.params, 'title': 'Grand right and left'},
        );
        expect(isPassListSequence(passList), isTrue);
        for (final read in [gapLine, nested, passList]) {
          expect(moves(withBorrowedSides([gapLine], (_, _) => [read])), [
            'meanwhile(allemande, custom)',
          ], reason: moves([read]).single);
        }
        // Control: a sequence of figures is taken.
        expect(moves(withBorrowedSides([gapLine], (_, _) => [sequence])), [
          'meanwhile(allemande, sequence(ecd_set, ecd_turn_single))',
        ]);
      });

      test('a side typed by the user is not read again', () {
        List<Figure> borrowSides(Figure line) => withBorrowedSides(
          [line],
          (text, beats) => readTcbBorrowedFigures(
            text,
            beats: beats,
            danceForm: DanceForm.contra,
          ),
        );
        // Control: the reader's own unread side, an import gap, is read.
        final gapLine = tcbRead(mixed).single;
        expect(gapLine.subFigures.last.customOrigin, CustomOrigin.importGap);
        expect(moves(borrowSides(gapLine)), [
          'meanwhile(allemande, ecd_turn_single)',
        ]);

        final typedSide = customFigure('role2s turn single right');
        expect(typedSide.customOrigin, CustomOrigin.userEntered);
        final typedLine = gapLine.copyWith(
          params: {
            ...gapLine.params,
            'figures': [gapLine.subFigures.first, typedSide],
          },
        );
        expect(moves(borrowSides(typedLine)), ['meanwhile(allemande, custom)']);
      });

      test('the import leaves Re-check nothing to borrow', () {
        // Re-check reads each side of a stored meanwhile on its own; the
        // import now reads them as it does.
        final figures = imported([
          '(4) $mixed',
          '(8) $archLine',
          '(8) Men allemande left 1/2 || Women set and turn single',
        ]);
        final out = reparseImportGapFigures(figures, taxonomy: contra);
        expect(out.upgradedCount, 0);
        expect(moves(out.figures), moves(figures));
      });
    });

    group("a titled block's steps", () {
      // A title line ending in a colon, then its counted steps, indented.
      List<String> block(String title, List<String> steps) => [
        title,
        for (final step in steps) '     $step',
      ];

      // Re-check unrecognized figures, given what the app gives it of the
      // dance [lines] import as, finds nothing more in that dance's figures,
      // which must be [figures].
      void recheckFindsNothing(List<String> lines, List<Figure> figures) {
        final dance = tcbImportedDance(lines);
        expect((dance.figuresSource as DecodedFigures).figures, figures);
        final out = reparseImportGapFigures(
          figures,
          taxonomy: contra,
          meter: dance.meter,
          phraseStructure: dance.phraseStructure,
          beatsPerBar: dance.beatsPerBar,
          source: dance.provenance?.source,
          formation: dance.formation.shape,
        );
        expect(out.upgradedCount, 0);
        expect(out.figures, figures);
      }

      test('a block whose steps all read once a lender reads one is its '
          'steps under its title', () {
        // Caller's Box dance 16876. Control: the Caller's Box reading leaves
        // the second step unread, which kept the block one custom figure.
        expect(moves(tcbRead('Turn single left')), ['custom']);

        final lines = [
          ...block('(8) Hey 1/2 with phantoms:', [
            '(4) Partner pass right',
            '(4) Turn single left',
          ]),
          '(8) Partner swing',
        ];
        final figures = imported(lines);
        expect(moves(figures), ['sequence(pass_by, ecd_turn_single)', 'swing']);
        final hey = figures.first;
        expect(hey.containerTitle, 'Hey 1/2 with phantoms');
        expect(hey.beats, 8);
        final turn = hey.subFigures.last;
        expect(turn.params['shoulder'], 'left');
        expect(turn.beats, 4);
        recheckFindsNothing(lines, figures);
      });

      test("a step's unread side is read by the lenders, and Re-check finds "
          'nothing more', () {
        // Caller's Box dance 18211. Control: contra reads every step as a
        // meanwhile, one side of two left unread, so the block was already
        // its steps.
        expect(moves(tcbRead('Twos cross down || Ones go up outside')), [
          'meanwhile(custom, up_the_hall)',
        ]);

        final lines = block('(16) Twos figure eight down while ones shuttle:', [
          '(4) Twos cross down || Ones go up outside',
          '(4) Twos cast up || Ones lead down',
          '(4) Twos cross down || Ones go up outside',
          '(4) Twos cast up || Ones lead down',
        ]);
        final figures = imported(lines);
        expect(moves(figures), [
          'sequence(meanwhile(ecd_cross, up_the_hall), '
              'meanwhile(cast, down_the_hall), '
              'meanwhile(ecd_cross, up_the_hall), '
              'meanwhile(cast, down_the_hall))',
        ]);
        final cross = figures.single.subFigures.first.subFigures.first;
        expect(cross.params['who'], ['twos']);
        recheckFindsNothing(lines, figures);
      });

      test('a step reads as the same line of its own does', () {
        for (final line in [
          // A lender reads the line whole: English, then a square call.
          'Turn single left',
          crossLine,
          'Sweep a quarter',
          // A lender reads one side; the other stays text, or is contra's.
          'Men zork || Women turn single right',
          'Men trade || Women turn single right',
        ]) {
          final alone = imported(['(4) $line']);
          // Control: the lenders read something in the line.
          expect(
            alone.expand((f) => f.isContainer ? f.subFigures : [f]),
            contains(
              predicate<Figure>(
                (f) => f.move.startsWith('ecd_') || f.move.startsWith('sq_'),
              ),
            ),
            reason: line,
          );
          final lines = block('(8) Fancy thing:', [
            '(4) $line',
            '(4) Neighbor swing',
          ]);
          final figures = imported(lines);
          final steps = figures.single.subFigures;
          expect(figures.single.containerTitle, 'Fancy thing', reason: line);
          expect(steps.sublist(0, steps.length - 1), alone, reason: line);
          expect(steps.last.move, 'swing', reason: line);
          recheckFindsNothing(lines, figures);
        }
      });

      test('a step that is two figures gives the block both', () {
        // Not corpus wording. On a line of its own it is one sequence, which a
        // block's sequence cannot hold.
        final lines = block('(8) Fancy thing:', [
          '(4) Women set; turn single',
          '(4) Neighbor swing',
        ]);
        final figures = imported(lines);
        expect(moves(figures), ['sequence(ecd_set, ecd_turn_single, swing)']);
        recheckFindsNothing(lines, figures);
      });

      test('a step contra reads keeps contra\'s reading in a block the '
          'lenders complete', () {
        // Not corpus wording. Controls: contra reads the second step, and
        // English would read it as a figure of its own.
        expect(moves(imported(['(4) Twos lead up'])), ['up_the_hall']);
        expect(moves(readEcdLineFigures('Twos lead up', beats: 4)), [
          'ecd_lead',
        ]);
        expect(moves(imported(['(4) Honor partner'])), ['ecd_honor']);

        final lines = block('(8) Fancy thing:', [
          '(4) Honor partner',
          '(4) Twos lead up',
        ]);
        final figures = imported(lines);
        expect(moves(figures), ['sequence(ecd_honor, up_the_hall)']);
        expect(figures.single.containerTitle, 'Fancy thing');
        recheckFindsNothing(lines, figures);
      });

      test('a block with a text step and a step with an unread side reads '
          'both', () {
        // Not corpus wording. Control: neither step reads whole by contra,
        // and nor does the title, so the lenders are asked.
        expect(moves(tcbRead('Men zork || Women turn single right')), [
          'meanwhile(custom, custom)',
        ]);
        final lines = block('(8) Fancy thing:', [
          '(4) Men zork || Women turn single right',
          '(4) Turn single left',
        ]);
        final figures = imported(lines);
        expect(moves(figures), [
          'sequence(meanwhile(custom, ecd_turn_single), ecd_turn_single)',
        ]);
        expect(figures.single.containerTitle, 'Fancy thing');
        recheckFindsNothing(lines, figures);
      });

      test('a side that reads only as a sequence stays text in a step, so '
          'the block keeps its title', () {
        // Not corpus wording. Control: as a line of its own the side is a
        // sequence inside the meanwhile, which a titled block's own
        // sequence cannot hold.
        const step = 'Men allemande left 1/2 || Women set and turn single';
        expect(moves(imported(['(4) $step'])), [
          'meanwhile(allemande, sequence(ecd_set, ecd_turn_single))',
        ]);

        final lines = block('(8) Fancy thing:', [
          '(4) $step',
          '(4) Neighbor swing',
        ]);
        final figures = imported(lines);
        expect(moves(figures), [
          'sequence(meanwhile(allemande, custom), swing)',
        ]);
        expect(figures.single.containerTitle, 'Fancy thing');
        final side = figures.single.subFigures.first.subFigures.last;
        expect(side.params['text'], 'role2s set and turn single');
        recheckFindsNothing(lines, figures);
      });

      test('a block that stays flat takes that side as a line of its own '
          'does', () {
        // Not corpus wording. One step is no sequence, so the block is its
        // step with the title as a note, and nothing is too deep.
        const step = 'Men allemande left 1/2 || Women set and turn single';
        final lines = block('(4) Fancy thing:', ['(4) $step']);
        final figures = imported(lines);
        expect(moves(figures), [
          'meanwhile(allemande, sequence(ecd_set, ecd_turn_single))',
        ]);
        expect(figures.single.note, 'Fancy thing');
        expect(
          figures.single.subFigures,
          imported(['(4) $step']).single.subFigures,
        );
        recheckFindsNothing(lines, figures);
      });

      test('a step the lenders read with another count than its own keeps '
          'the block custom, and the count it had', () {
        // Not corpus wording. Controls: English reads the first line as a
        // sequence with its own count, more than the line's 0; and the
        // second as two figures of 4 where the line counts 4 in all.
        const zeroCount = 'Twos arch, ones lead up to place';
        final sequence = imported(['(0) $zeroCount']).single;
        expect(moves([sequence]), ['sequence(ecd_arch, ecd_lead)']);
        expect(sequence.beats, isNot(0));
        const twoCounts = 'Fall back; men turn single left while women set';
        final two = imported(['(4) $twoCounts']);
        expect(moves(two), [
          'ecd_fall_back',
          'meanwhile(ecd_turn_single, ecd_set)',
        ]);
        expect(two.map((f) => f.beats), [4, 4]);
        // And a line that states its bars is counted by them, here fewer
        // than the line's 8.
        const fewer = '1-2 Turn single left';
        final barred = imported(['(8) $fewer']).single;
        expect(barred.move, 'ecd_turn_single');
        expect(barred.beats, 4);

        for (final (count, steps) in [
          (8, ['(8) Neighbor swing', '(0) $zeroCount']),
          (8, ['(4) Neighbor swing', '(4) $twoCounts']),
          (12, ['(4) Neighbor swing', '(8) $fewer']),
        ]) {
          final figure = imported(block('($count) Fancy thing:', steps)).single;
          expect(figure.isCustom, isTrue, reason: '$steps');
          expect(figure.params['text'], 'Fancy thing', reason: '$steps');
          expect(figure.beats, count, reason: '$steps');
          expect(figure.note, startsWith(steps.first), reason: '$steps');
        }
      });

      test('a block that cannot be one sequence stays one text figure with '
          'its steps in the note', () {
        // Caller's Box dance 15823. Control: English reads the step as a
        // sequence, and a sequence holds no sequence.
        const step = 'Ones arch, men trade by right';
        expect(moves(imported(['(4) $step'])), [
          'sequence(ecd_arch, ecd_change_places)',
        ]);

        final figures = imported(
          block('(16) Modified corner trade 4 (Colonnade):', [
            '(4) $step',
            '(4) Ones arch, women trade by right',
            '(4) $step',
            '(4) Ones arch, women trade by right',
          ]),
        );
        expect(moves(figures), ['custom']);
        expect(
          figures.single.params['text'],
          'Modified corner trade 4 (Colonnade)',
        );
        expect(
          figures.single.note,
          '(4) Ones arch, role1s trade by right; '
          '(4) Ones arch, role2s trade by right; '
          '(4) Ones arch, role1s trade by right; '
          '(4) Ones arch, role2s trade by right',
        );
        expect(figures.single.beats, 16);
      });

      test('a line after the block is not folded into its last step', () {
        // Caller's Box dance 16661. Control: the same line folds into a
        // figure that is no step of a block.
        const wave = '(0) Form wave of two';
        expect(moves(imported(['(4) Turn single left', wave])), [
          'ecd_turn_single',
        ]);

        final figures = imported([
          ...block('(16) Hey with phantoms:', [
            '(4) Partner pass right',
            '(4) Turn single left',
            '(4) Partner pass right',
            '(4) Turn single left',
          ]),
          wave,
        ]);
        expect(moves(figures), [
          'sequence(pass_by, ecd_turn_single, pass_by, ecd_turn_single)',
          'custom',
        ]);
        expect(figures.first.containerTitle, 'Hey with phantoms');
        expect(figures.last.params['text'], 'Form wave of two');
      });

      test('the steps are tried before a title that reads only with a '
          'qualifier or as a lender\'s figure', () {
        // Caller's Box dance 17009: contra reads the title as its chain, marked
        // modified, and the second step is English's.
        final chain = imported(
          block('(8) Modified ladies chain:', [
            '(4) Partner pull by right',
            '(4) Turn single left',
          ]),
        ).single;
        expect(moves([chain]), ['sequence(pull_by, ecd_turn_single)']);
        expect(chain.params['title'], 'Modified role2s chain');
        expect(chain.beats, 8);
        expect(chain.note, isNull);

        // Caller's Box dance 8220: English reads the title as its chevron.
        final chevron = imported(
          block('(8) Women chevron:', [
            '(4) Women trade by right; face out',
            "(4) Women fall back into neighbor's position",
          ]),
        ).single;
        expect(moves([chevron]), ['sequence(pass_by, ecd_fall_back)']);
        expect(chevron.params['title'], 'role2s chevron');
        expect(chevron.beats, 8);

        // Where a step does not read, the title's own reading stays, with the
        // steps in its note: dance 6932's gate, and 17482's walk.
        for (final (title, steps, move) in [
          (
            'Modified ladies chain to neighbor',
            ['Women allemande right 1/2', 'Neighbor gate counterclockwise'],
            'chain',
          ),
          (
            'P1 partner right shoulder siding',
            ['Walk forward until right shoulders are adjacent', 'Fall back'],
            'ecd_siding',
          ),
        ]) {
          final kept = imported(
            block('(8) $title:', [for (final step in steps) '(4) $step']),
          ).single;
          expect(kept.move, move);
          expect(kept.beats, 8);
          expect(kept.note, contains('; (4) ${steps.last}'));
        }

        // Steps contra reads are the block, as before.
        expect(
          moves(
            imported(
              block('(8) Fancy thing:', [
                '(4) Partner pass right',
                '(4) Neighbor swing',
              ]),
            ),
          ),
          ['sequence(pass_by, swing)'],
        );
      });

      test('a block with a step no lender takes stays one custom figure, '
          'its steps in the note', () {
        // Controls: no form reads the first step; English reads the second
        // with a swing contra's shadows; the third only says which way to
        // face, which a line of its own does not borrow.
        expect(moves(imported(['(4) Robins zork'])), ['custom']);
        expect(
          readTcbBorrowedFigures(
            shadowedLine,
            beats: 4,
            danceForm: DanceForm.contra,
          ),
          isNull,
        );
        expect(
          readTcbBorrowedFigures(
            'Face partner',
            beats: 4,
            danceForm: DanceForm.contra,
          ),
          isNull,
        );
        expect(moves(readEcdLineFigures('Face partner', beats: 4)), [
          'ecd_face',
        ]);

        for (final step in ['Robins zork', shadowedLine, 'Face partner']) {
          final figure = imported(
            block('(8) Fancy thing:', ['(4) Turn single left', '(4) $step']),
          ).single;
          expect(figure.isCustom, isTrue, reason: step);
          expect(figure.params['text'], 'Fancy thing', reason: step);
          expect(figure.beats, 8, reason: step);
          expect(figure.note, startsWith('(4) Turn single left; (4) '));
          expect(
            figure.note,
            endsWith(step == 'Robins zork' ? 'role2s zork' : step),
            reason: step,
          );
        }

        // Nor is a block with a weave the ring step read as its steps once
        // a lender reads another step: such a step keeps a block custom
        // whoever reads the rest.
        const weave = 'Weave the ring (P1R;N2L;P3R;N4L)';
        expect(moves(imported(['(8) $weave'])), [
          'sequence(pass_by, pass_by, pass_by, pass_by)',
        ]);
        final woven = imported(
          block('(12) Fancy thing:', ['(8) $weave', '(4) Turn single left']),
        ).single;
        expect(woven.isCustom, isTrue);
        expect(woven.params['text'], 'Fancy thing');
        expect(woven.beats, 12);
        expect(woven.note, '(8) $weave; (4) Turn single left');
      });
    });

    test("reads a square dance's line again as every import does: a square "
        "call's name, then contra's, then English's (the flip)", () {
      // The Caller's Box import makes every dance a contra; its reading of a
      // line takes the form it is given. This line is no square call's name
      // (`square_name_reader_test.dart` has one that is), nor read by
      // contra's grammar (the contra dance borrows it), and squares have no
      // counterpart for the ECD figure.
      expect(counterparts.isShadowed('ecd_cross', DanceForm.square), isFalse);
      expect(
        moves(
          readTcbBorrowedFigures(
            crossLine,
            beats: 4,
            danceForm: DanceForm.contra,
          )!,
        ),
        ['ecd_cross'],
      );
      expect(
        moves(
          readTcbBorrowedFigures(
            crossLine,
            beats: 4,
            danceForm: DanceForm.square,
          )!,
        ),
        ['ecd_cross'],
      );
      expect(
        readTcbBorrowedFigures(crossLine, beats: 4, danceForm: null),
        isNull,
      );
    });
  });

  group('the ContraDB import', () {
    List<Figure> imported(List<(int, String)> rows) => contraDbImported(rows);

    List<Figure> contraDbRead(String line) => [
      ?parseContraDbFigureLine(
        scrubFigureText(line),
        beats: 4,
        fromContraDb: true,
      ),
    ];

    test("reads a row its own reading leaves unrecognized as ECD's "
        'figure', () {
      expect(moves(contraDbRead(crossLine)), ['custom']);
      expect(moves(readEcdLineFigures(crossLine, beats: 4)), ['ecd_cross']);
      expect(counterparts.isShadowed('ecd_cross', DanceForm.contra), isFalse);

      final figures = imported([(4, crossLine), (4, 'neighbors balance')]);
      expect(moves(figures), ['ecd_cross', 'balance']);
      expect(figures.first.beats, 4);
    });

    test('carries the row\'s progression mark onto the borrowed figure', () {
      final figures = imported([(4, '$crossLine ⁋')]);
      expect(moves(figures), ['ecd_cross']);
      expect(figures.single.progression, isTrue);
    });

    test('keeps a row whose ECD reading holds a shadowed figure', () {
      expect(moves(contraDbRead(shadowedLine)), ['custom']);
      expect(moves(readEcdLineFigures(shadowedLine, beats: 8)), [
        'ecd_swing',
        'ecd_fall_back',
      ]);
      expect(counterparts.isShadowed('ecd_swing', DanceForm.contra), isTrue);

      expect(moves(imported([(8, shadowedLine)])), ['custom']);
    });

    test("reads a square dance's row again as every import does: a square "
        "call's name, then contra's, then English's (the flip)", () {
      // This row is no square call's name (`square_name_reader_test.dart`
      // has one that is), nor read by ContraDB's reading (the contra dance
      // borrows it), and squares have no counterpart for the ECD figure.
      expect(counterparts.isShadowed('ecd_cross', DanceForm.square), isFalse);
      expect(
        moves(
          readContraDbBorrowedFigures(
            crossLine,
            beats: 4,
            danceForm: DanceForm.contra,
          )!,
        ),
        ['ecd_cross'],
      );
      expect(
        moves(
          readContraDbBorrowedFigures(
            crossLine,
            beats: 4,
            danceForm: DanceForm.square,
          )!,
        ),
        ['ecd_cross'],
      );
    });

    // The maintainer, 13 December 2026: a line that mixes the forms borrows
    // per side. A ContraDB row is a meanwhile where its text says `while`.
    // None of these rows is ContraDB's own wording: a ContraDB dance holds
    // another form's figure only as text its author typed.
    group("a `while` row's sides", () {
      const mixed = 'neighbors balance while ones turn single right';

      test('a side its own reading leaves unread is read as English', () {
        // Control: ContraDB's reading splits the row and leaves one side
        // unread, and the row as a whole reads as neither form's figures.
        final unread = contraDbRead(mixed);
        expect(moves(unread), ['meanwhile(balance, custom)']);
        expect(
          readContraDbBorrowedFigures(
            mixed,
            beats: 4,
            danceForm: DanceForm.contra,
          ),
          isNull,
        );
        expect(
          counterparts.isShadowed('ecd_turn_single', DanceForm.contra),
          isFalse,
        );

        final figures = imported([(4, mixed)]);
        expect(moves(figures), ['meanwhile(balance, ecd_turn_single)']);
        // The meanwhile holds the row's count, and the borrowed side none
        // of its own, as the side read beside it holds none.
        expect(figures.single.params['beats'], 4);
        expect(figures.single.subFigures.last.params, {
          'who': ['ones'],
          'shoulder': 'right',
        });
        // What Re-check made of the row while the import left the side
        // unread.
        expect(
          figures,
          reparseImportGapFigures(
            unread,
            taxonomy: contra,
            source: ProvenanceSource.contradb,
          ).figures,
        );
      });

      test("the row's progression mark stays on the meanwhile", () {
        final figures = imported([(4, '$mixed ⁋')]);
        expect(moves(figures), ['meanwhile(balance, ecd_turn_single)']);
        expect(figures.single.progression, isTrue);
        expect(
          figures.single.subFigures.map((side) => side.progression),
          everyElement(isFalse),
        );
      });

      test('a side neither form reads stays custom beside one that is '
          'borrowed', () {
        final figures = imported([(8, 'ones siding while twos zork')]);
        expect(moves(figures), ['meanwhile(ecd_siding, custom)']);
        expect(figures.single.subFigures.last.params['text'], 'twos zork');
      });

      test('a side whose English reading is shadowed in the dance stays '
          'custom', () {
        // Control: ContraDB's reading leaves the side unread, and English
        // reads it as a circle, which contra has its own.
        const side = 'hands four half way';
        expect(moves(contraDbRead(side)), ['custom']);
        expect(moves(readEcdLineFigures(side, beats: 8)), ['ecd_circle']);
        expect(counterparts.isShadowed('ecd_circle', DanceForm.contra), isTrue);

        final figures = imported([(8, 'ones zork while $side')]);
        expect(moves(figures), ['custom']);
        expect(figures.single.params['text'], 'ones zork while $side');
      });

      test("a side that is a square call's name is that call", () {
        // Control: neither contra's nor English's grammar reads the name.
        const side = 'grand square';
        expect(moves(contraDbRead(side)), ['custom']);
        expect(moves(readEcdLineFigures(side, beats: 32)), ['custom']);
        expect(
          counterparts.isShadowed('sq_grand_square', DanceForm.contra),
          isFalse,
        );

        final figures = imported([(32, 'ones zork while $side')]);
        expect(moves(figures), ['meanwhile(custom, sq_grand_square)']);
        expect(figures.single.params['beats'], 32);
      });

      test('a side that says `loop` is not read as English, as a row '
          'that says it is not', () {
        // Not corpus wording (#2967). Control: English reads the side alone.
        const side = '1s and 2s loop right';
        expect(moves(readEcdLineFigures(side, beats: 0)), ['ecd_turn_single']);
        final looped = imported([(8, 'men zork while $side')]);
        expect(moves(looped), ['custom']);
        expect(looped.single.params['text'], 'role1s zork while $side');
        // The word on one side does not keep the other from being read.
        expect(moves(imported([(8, '$side while women turn single right')])), [
          'meanwhile(custom, ecd_turn_single)',
        ]);
      });

      test("contra's typed grammar reads a row, or a side, before the lenders "
          'do', () {
        // Lines of dances 1259 and 20251 in The Caller's Box's words, since no
        // ContraDB corpus is held. English reads both, as a lead and a change
        // of places.
        for (final (line, move, note) in [
          ('Ones lead up (past twos)', 'up_the_hall', 'past twos'),
          ('[Groups of four] Men trade by left', 'pass_by', 'Groups of four'),
        ]) {
          expect(moves(contraDbRead(line)), ['custom'], reason: line);
          expect(moves(readEcdLineFigures(line, beats: 8)), [
            startsWith('ecd_'),
          ], reason: line);
          final row = imported([(8, line)]).single;
          expect((row.move, row.note), (move, note));
          expect(row.beats, 8);
          final side = imported([
            (8, 'men zork while $line'),
          ]).single.subFigures.last;
          expect((side.move, side.note), (move, note));
          expect(side.params.containsKey('beats'), isFalse);
        }
      });

      test("a row only contra's typed grammar reads is its figure, with the "
          'balance its count implies', () {
        // Dance 6551's line.
        const line = '[Ones and threes] Square through 4 (PR;NL;PR;NL)';
        expect(moves(contraDbRead(line)), ['custom']);
        final figure = imported([(16, line)]).single;
        expect(figure.move, 'square_through');
        expect(figure.params['balance'], isTrue);
        expect(figure.note, 'Ones and threes');
        expect(figure.progression, isFalse);
        expect(imported([(16, '$line ⁋')]).single.progression, isTrue);
      });

      test('a move and the way its dancers face after it are one figure', () {
        // Dances 10256 and 16824. English reads the second as a lead.
        for (final (line, move, facing) in [
          ('Neighbor swing; face across', 'swing', 'in'),
          ('Lead up; face partner', 'up_the_hall', null),
        ]) {
          expect(moves(contraDbRead(line)), ['custom'], reason: line);
          final row = imported([(8, line)]).single;
          expect((row.move, row.beats), (move, 8));
          expect(row.params['endFacing'], facing);
          expect(row.note, facing == null ? 'face partner' : null);
          // The mark of a row that progresses, which no page held here has on
          // such a row, is the figure's.
          expect(imported([(8, '$line ⁋')]).single, _progressing(row));
          final stored = customFigure(
            line,
            beats: 8,
            origin: CustomOrigin.importGap,
          );
          expect(
            reparseImportGapFigures([
              _progressing(stored),
            ], taxonomy: contra).figures.single,
            _progressing(row),
          );
        }
      });

      test('words in brackets beside such a facing are kept, by the import and '
          'by Re-check', () {
        // Dance 12616's line.
        const line =
            'In a line of four, go up the hall (M2-W1-W2-M1); face neighbor';
        final row = imported([(4, line)]).single;
        expect((row.move, row.beats), ('up_the_hall', 4));
        expect(
          row.note,
          'second role1, first role2, second role2, first role1; face neighbor',
        );
        final stored = customFigure(
          line,
          beats: 4,
          origin: CustomOrigin.importGap,
        );
        expect(
          reparseImportGapFigures([stored], taxonomy: contra).figures.single,
          row,
        );
      });

      test("a row contra's typed grammar reads but for a turn amount stays "
          'text', () {
        // Dance 1595's line: read, its amount would be a note.
        const line = 'N1 women allemande left 1 & 2/3';
        expect(moves(parseFigureLinesFanOut(line)), ['allemande']);
        expect(moves(imported([(8, line)])), ['custom']);
      });

      test("a star promenade it does not read stays text, since ContraDB's "
          "dancer is the center and contra's typed grammar's is not", () {
        // Dance 14556's line.
        const line = 'Neighbor star promenade 1/2 (MR)';
        expect(moves(parseFigureLinesFanOut(line)), ['star_promenade']);
        expect(moves(imported([(8, line)])), ['custom']);
      });

      test('a row a lender reads whole is borrowed whole, before its sides '
          'are tried', () {
        // Not corpus wording. Control: ContraDB's reading reads one side,
        // as contra's pass by, and English reads the whole row.
        const row = 'men trade while women turn single right';
        expect(moves(contraDbRead(row)), ['meanwhile(pass_by, custom)']);
        expect(moves(imported([(8, row)])), [
          'meanwhile(ecd_change_places, ecd_turn_single)',
        ]);
      });

      test('the import leaves Re-check nothing to borrow', () {
        final figures = imported([
          (4, mixed),
          (8, 'ones siding while twos zork'),
          (32, 'ones zork while grand square'),
        ]);
        // Control: each row came in as one meanwhile.
        expect(figures.map((f) => f.isMeanwhile), everyElement(isTrue));
        final out = reparseImportGapFigures(
          figures,
          taxonomy: contra,
          source: ProvenanceSource.contradb,
        );
        expect(out.upgradedCount, 0);
        expect(out.figures, figures);
      });
    });
  });

  group("the Caller's Companion import", () {
    Dance imported(
      String type,
      List<String> lines, {
      CcFigureLineCache? lineCache,
    }) => ccImported(type, lines, lineCache: lineCache);
    List<Figure> figures(Dance dance) =>
        (dance.figuresSource as DecodedFigures).figures;

    test("reads a contra dance's unrecognized line as ECD's figure", () {
      // Control: Caller's Companion's contra reading leaves it unread.
      expect(moves(parseFigureLinesFanOut(crossLine, beats: 4)), ['custom']);
      expect(moves(readEcdLineFigures(crossLine, beats: 4)), ['ecd_cross']);
      expect(counterparts.isShadowed('ecd_cross', DanceForm.contra), isFalse);

      final dance = imported('Contra', [
        '(4) $crossLine',
        '(4) Neighbor swing',
      ]);
      expect(dance.form, DanceForm.contra);
      expect(moves(figures(dance)), ['ecd_cross', 'swing']);
    });

    test("reads an English dance's unrecognized line as contra's "
        'figure', () {
      // Control: the ECD grammar leaves `Box circulate` unread; contra's
      // reads it as a figure ECD has none like.
      const line = 'Box circulate';
      expect(moves(readEcdLineFigures(line, beats: 4)), ['custom']);
      expect(moves(parseFigureLinesFanOut(line, beats: 4)), ['box_circulate']);
      expect(counterparts.isShadowed('box_circulate', DanceForm.ecd), isFalse);

      final dance = imported('English', ['(4) $line']);
      expect(dance.form, DanceForm.ecd);
      expect(moves(figures(dance)), ['box_circulate']);
    });

    test('keeps a line whose other reading holds a shadowed figure', () {
      expect(moves(parseFigureLinesFanOut(shadowedLine, beats: 8)), ['custom']);
      expect(moves(readEcdLineFigures(shadowedLine, beats: 8)), [
        'ecd_swing',
        'ecd_fall_back',
      ]);
      expect(counterparts.isShadowed('ecd_swing', DanceForm.contra), isTrue);

      expect(moves(figures(imported('Contra', ['(8) $shadowedLine']))), [
        'custom',
      ]);
    });

    test("a shared line cache never hands a contra dance's borrowed reading "
        'to a square dance', () {
      // A contra dance and a square dance share the contra-grammar cache
      // key, and both borrow; but ECD's back to back, which a contra dance
      // has no counterpart for, is shadowed in a square dance by the square
      // dosido (a listed pair). Were the borrowed choice cached, the square
      // would read `ecd_back_to_back` from it.
      const line = 'Neighbors back to back';
      expect(moves(parseFigureLinesFanOut(line, beats: 8)), ['custom']);
      expect(moves(readEcdLineFigures(line, beats: 8)), ['ecd_back_to_back']);
      expect(
        counterparts.isShadowed('ecd_back_to_back', DanceForm.contra),
        isFalse,
      );
      expect(
        counterparts.isShadowed('ecd_back_to_back', DanceForm.square),
        isTrue,
      );
      final cache = CcFigureLineCache();
      final contraDance = imported('Contra', ['(8) $line'], lineCache: cache);
      expect(moves(figures(contraDance)), ['ecd_back_to_back']);
      final squareDance = imported('Square', ['(8) $line'], lineCache: cache);
      expect(moves(figures(squareDance)), ['custom']);
      // And back: the contra dance's line borrows again, from the cache.
      expect(
        moves(figures(imported('Contra', ['(8) $line'], lineCache: cache))),
        ['ecd_back_to_back'],
      );
    });

    test("reads a square dance's unread line with its lenders, contra then "
        'English (ADR-010 §9, the flip)', () {
      // Control: the same line borrows in a contra dance (above); a square
      // dance's own reading leaves it unread, contra's grammar too, and ECD's
      // reads it as a figure squares have no counterpart for.
      expect(counterparts.isShadowed('ecd_cross', DanceForm.square), isFalse);
      final dance = imported('Square', ['(4) $crossLine']);
      expect(dance.form, DanceForm.square);
      expect(moves(figures(dance)), ['ecd_cross']);
    });

    test("a square dance's line contra's grammar reads comes in as contra's "
        'figure only where squares have none like it', () {
      // Control: contra's grammar reads both; squares have a swing of their
      // own, and nothing like a California twirl.
      expect(
        counterparts.isShadowed('california_twirl', DanceForm.square),
        isFalse,
      );
      expect(counterparts.isShadowed('swing', DanceForm.square), isTrue);
      expect(moves(parseFigureLinesFanOut('Neighbor swing', beats: 8)), [
        'swing',
      ]);
      final dance = imported('Square', [
        '(4) California twirl',
        '(8) Neighbor swing',
      ]);
      expect(moves(figures(dance)), ['california_twirl', 'custom']);
      // The line kept as text keeps its count and words.
      expect(figures(dance).last.beats, 8);
      expect(figures(dance).last.params['text'], 'Neighbor swing');
    });

    // The maintainer, 13 December 2026: a `||` line that mixes the forms
    // borrows per side.
    group("a `||` or `while` line's sides", () {
      // Real lines (Caller's Box dances 11842 and 1045), as a Caller's
      // Companion library holds a dance copied from there.
      const mixed = 'Men allemande left 1/2 || Women turn single right';
      const archLine = 'Ones arch || Others lead up under arch';

      test('a side the contra reading leaves unread is read as English', () {
        // Control: contra's reading splits the line and leaves one side
        // unread.
        final unread = parseFigureLinesFanOut(mixed, beats: 4);
        expect(moves(unread), ['meanwhile(allemande, custom)']);
        expect(
          counterparts.isShadowed('ecd_turn_single', DanceForm.contra),
          isFalse,
        );

        final read = figures(imported('Contra', ['(4) $mixed']));
        expect(moves(read), ['meanwhile(allemande, ecd_turn_single)']);
        // The meanwhile holds the line's count, and the borrowed side none
        // of its own, as the side read beside it holds none.
        expect(read.single.params['beats'], 4);
        expect(read.single.subFigures.last.params, {
          'who': ['role2s'],
          'shoulder': 'right',
        });
        // What Re-check made of the line while the import left the side
        // unread.
        expect(
          read,
          reparseImportGapFigures(
            unread,
            taxonomy: contra,
            source: ProvenanceSource.callersCompanion,
          ).figures,
        );
      });

      test('a `while` line borrows per side as well', () {
        // Not corpus wording.
        const line = 'Neighbors balance while ones turn single right';
        expect(moves(parseFigureLinesFanOut(line, beats: 4)), [
          'meanwhile(balance, custom)',
        ]);
        expect(moves(figures(imported('Contra', ['(4) $line']))), [
          'meanwhile(balance, ecd_turn_single)',
        ]);
      });

      test('a side neither form reads stays custom beside one that is '
          'borrowed', () {
        final read = figures(imported('Contra', ['(8) $archLine']));
        expect(moves(read), ['meanwhile(ecd_arch, custom)']);
        expect(
          read.single.subFigures.last.params['text'],
          'Others lead up under arch',
        );
      });

      test('a side that reads as one sequence is that sequence', () {
        // Not corpus wording. A side is one sequence joined with `and`.
        const line = '(8) Men allemande left 1/2 || Women set and turn single';
        final read = figures(imported('Contra', [line]));
        expect(moves(read), [
          'meanwhile(allemande, sequence(ecd_set, ecd_turn_single))',
        ]);
        expect(read, tcbImported([line]));
      });

      test("Re-check reads a side in the caller's dialect, which the import "
          'does not', () {
        // A line of a tester's library, in Leads/Follows words.
        final read = figures(
          imported('Contra', [
            'Follows allemande left 3/4 while Leads step left to meet P',
          ]),
        );
        expect(moves(read), ['custom']);
        expect(
          moves(
            reparseImportGapFigures(
              read,
              taxonomy: contra,
              source: ProvenanceSource.callersCompanion,
              dialects: DialectsByForm.all(Dialect.leadsFollows),
            ).figures,
          ),
          ['meanwhile(allemande, custom)'],
        );
      });

      test("these `;` sides stay text, as ContraDB's import keeps them, though "
          'this import reads such a line as one sequence', () {
        // Not corpus wording. Control: read as a line, these steps are one
        // sequence with one note, which the second `now` repeats.
        final whole = figures(
          imported('Contra', ['(8) Women set (now); turn single right (now)']),
        );
        expect(moves(whole), ['sequence(ecd_set, ecd_turn_single)']);
        expect(whole.single.note, 'now');
        for (final side in [
          'set; turn single right',
          'set (now); turn single right (now)',
          'set (4); turn single right (4)',
        ]) {
          final line = '(8) Men zork || Women $side';
          final read = figures(imported('Contra', [line]));
          expect(moves(read), ['custom'], reason: side);
          expect(
            read.single.params['text'],
            'role1s zork || role2s $side',
            reason: side,
          );
          expect(moves(contraDbImported([(8, 'Men zork while Women $side')])), [
            'custom',
          ], reason: side);
        }
        // Re-check joins the steps of a side that states no count, as it
        // did before the import read sides, and gives the side none (17913).
        final joined = reparseImportGapFigures(
          figures(
            imported('Contra', [
              '(4) Ones cast down || Twos lead up; '
                  'cloverleaf turn single (ML,WR)',
            ]),
          ),
          taxonomy: contra,
          source: ProvenanceSource.callersCompanion,
        );
        expect(moves(joined.figures), [
          'meanwhile(cast, sequence(ecd_lead, ecd_turn_single))',
        ]);
        expect(joined.figures.single.subFigures.last.beats, 0);
      });

      test('Re-check gives a side read as a sequence the count its text '
          'states', () {
        // Not corpus wording: no side in the corpus states a count.
        const words = 'role2s set and turn single';
        Figure stored(String text) => Figure.meanwhile(
          figures: [
            Figure(move: 'cast', params: const {'who': 'ones'}),
            customFigure(text, origin: CustomOrigin.importGap),
          ],
          beats: 8,
        );
        for (final (text, beats) in [(words, 0), ('$words (4)', 4)]) {
          final read = reparseImportGapFigures([
            stored(text),
          ], taxonomy: contra).figures;
          expect(moves(read), [
            'meanwhile(cast, sequence(ecd_set, ecd_turn_single))',
          ], reason: text);
          final side = read.single.subFigures.last;
          expect(side.beats, beats, reason: text);
          expect(side.note, isNull, reason: text);
        }
      });

      test('a side that states a count of its own has it as its beats', () {
        // Not corpus wording, as for the spreadsheet.
        const line = '(8) Men zork || Women turn single right (4)';
        final read = figures(imported('Contra', [line]));
        expect(moves(read), ['meanwhile(custom, ecd_turn_single)']);
        expect(read.single.params['beats'], 8);
        expect(read.single.subFigures.last.params['beats'], 4);
        expect(read.single.subFigures.last.note, isNull);
      });

      test("a square dance's sides are not offered to the lenders", () {
        // Not corpus wording, but for the arch line. Control: the same sides
        // are read in a contra dance. With no side read, a line is one text.
        const lines = ['(32) Ones zork || Grand square', '(8) $archLine'];
        expect(moves(figures(imported('Contra', lines))), [
          'meanwhile(custom, sq_grand_square)',
          'meanwhile(ecd_arch, custom)',
        ]);
        const waved = 'Men walk forward; form long wave in center (2H)';

        final dance = imported('Square', [
          ...lines,
          '(8) Heads zork || $waved',
        ]);
        expect(dance.form, DanceForm.square);
        expect(moves(figures(dance)), ['custom', 'custom', 'custom']);
        expect(
          figures(dance).last.params['text'],
          'Heads zork || role1s walk forward; form long wave in center (2H)',
        );
        expect(figures(dance).last.params['beats'], 8);
      });

      test('a line a lender reads whole is borrowed whole, before its sides '
          'are tried', () {
        // Not corpus wording. Control: contra's reading reads one side, as
        // its pass by, and English reads the whole line.
        const line = 'Men trade while women turn single right';
        expect(
          moves(
            parseFigureLinesFanOut(
              line,
              beats: 8,
              laterClausesShareLineCount: true,
            ),
          ),
          ['meanwhile(pass_by, custom)'],
        );
        expect(moves(figures(imported('Contra', ['(8) $line']))), [
          'meanwhile(ecd_change_places, ecd_turn_single)',
        ]);
      });

      test('a side that says `loop` is not read as English into a contra '
          'dance, as a line that says it is not', () {
        // Not corpus wording (#2967). Control: English reads the side alone.
        const side = '1s and 2s loop right';
        expect(moves(readEcdLineFigures(side, beats: 0)), ['ecd_turn_single']);
        final looped = figures(imported('Contra', ['(8) Men zork || $side']));
        expect(moves(looped), ['custom']);
        expect(looped.single.params['text'], 'role1s zork || $side');
        // The word on one side does not keep the other from being read.
        expect(
          moves(
            figures(
              imported('Contra', ['(8) $side || Women turn single right']),
            ),
          ),
          ['meanwhile(custom, ecd_turn_single)'],
        );
      });

      test("a shared line cache never hands a contra dance's borrowed side "
          'to a square dance', () {
        // Not corpus wording. English's back to back is borrowed in a contra
        // dance and shadowed in a square dance by the square dosido (the
        // whole-line cache test above). Were a line's borrowed side cached
        // under the contra-grammar key the two forms share, the square
        // dance would read `ecd_back_to_back` from it.
        const line = '(8) Ones zork || Neighbors back to back';
        final cache = CcFigureLineCache();
        final contraDance = imported('Contra', [line], lineCache: cache);
        expect(moves(figures(contraDance)), [
          'meanwhile(custom, ecd_back_to_back)',
        ]);
        final squareDance = imported('Square', [line], lineCache: cache);
        expect(moves(figures(squareDance)), ['custom']);
        // And back: the contra dance's side borrows again, from the cache.
        expect(moves(figures(imported('Contra', [line], lineCache: cache))), [
          'meanwhile(custom, ecd_back_to_back)',
        ]);
        // The cache changes what reading costs, never what it returns.
        expect(moves(figures(imported('Contra', [line]))), [
          'meanwhile(custom, ecd_back_to_back)',
        ]);
      });

      test("nor a square dance's unread side to a contra dance", () {
        // The other way round, with a cache a square dance fills first: its
        // side stays text, and the contra dance still borrows the side.
        const line = '(8) Ones zork || Neighbors back to back';
        final cache = CcFigureLineCache();
        expect(moves(figures(imported('Square', [line], lineCache: cache))), [
          'custom',
        ]);
        expect(moves(figures(imported('Contra', [line], lineCache: cache))), [
          'meanwhile(custom, ecd_back_to_back)',
        ]);
        expect(moves(figures(imported('Square', [line], lineCache: cache))), [
          'custom',
        ]);
      });

      test('the import leaves Re-check nothing to borrow', () {
        final read = figures(
          imported('Contra', [
            '(4) $mixed',
            '(8) $archLine',
            '(8) Men allemande left 1/2 || Women set and turn single',
            '(4) Neighbors balance while ones turn single right',
          ]),
        );
        // Control: each line came in as one meanwhile.
        expect(read.map((f) => f.isMeanwhile), everyElement(isTrue));
        expect(read, hasLength(4));
        final out = reparseImportGapFigures(
          read,
          taxonomy: contra,
          source: ProvenanceSource.callersCompanion,
        );
        expect(out.upgradedCount, 0);
        expect(out.figures, read);
      });
    });
  });

  group('a contra line that only says which way the dancers face', () {
    // The figures of a spreadsheet row whose A2 column holds [cell], and A1
    // column [a1].
    List<Figure> csvPhrase(String cell, {String a1 = '', Dialect? dialect}) =>
        (csvRowToDraft(
                  ['Probe', a1, cell],
                  CsvImportMapping(
                    separator: ',',
                    hasHeader: true,
                    columns: const [
                      CsvColumnMapping(CsvColumnTarget.title),
                      CsvColumnMapping.phrase('A1'),
                      CsvColumnMapping.phrase('A2'),
                    ],
                    vocabulary: CsvValueVocabulary(
                      dialects: dialect == null
                          ? null
                          : DialectsByForm.all(dialect),
                    ),
                  ),
                  raw: const RawRecord(
                    source: ProvenanceSource.manual,
                    payload: '',
                  ),
                ).dance.figuresSource
                as DecodedFigures)
            .figures;

    // The figures each of the three imports gives [lines], a phrase as the
    // Caller's Box writes it: a `(count)`, then the words.
    Map<String, List<Figure>> imports(List<String> lines) => {
      "Caller's Companion":
          (ccImported('Contra', lines).figuresSource as DecodedFigures).figures,
      'spreadsheet': csvPhrase(lines.join('\n')),
      'ContraDB': contraDbImported([
        for (final line in lines)
          (
            int.parse(line.substring(1, line.indexOf(')'))),
            line.substring(line.indexOf(')') + 2),
          ),
      ]),
    };

    void check(List<String> lines, void Function(List<Figure>) matches) {
      for (final MapEntry(key: name, value: figures) in imports(
        lines,
      ).entries) {
        printOnFailure('$name: ${moves(figures)}');
        matches(figures);
      }
    }

    test('ends the hall walk above it, counts added', () {
      // The end of dance 17918.
      check(['(6) Partner lead up', '(2) Face neighbor N2'], (figures) {
        expect(moves(figures), ['up_the_hall']);
        expect(figures.single.params['ender'], 'face');
        expect(figures.single.params['faceWhom'], 'nextNeighbors');
        expect(figures.single.beats, 8);
      });
    });

    test('with no count is the note of the figure above it', () {
      // Dance 16919's A1 ends with this promenade, its count written
      // `(13-16)`, and its A2 starts with the facing line.
      check(['(4) Threes promenade across the set', '(0) Face partner'], (
        figures,
      ) {
        expect(moves(figures), ['promenade']);
        expect(figures.single.note, endsWith('face partner'));
        expect(figures.single.beats, 4);
      });
    });

    test('at the start of a phrase is folded into the phrase before', () {
      // Dance 16919 as its two phrases: A1 ends with the promenade.
      final figures = csvPhrase(
        '(0) Face partner',
        a1: '(4) Threes promenade across the set',
      );
      expect(moves(figures), ['promenade']);
      expect(figures.single.note, endsWith('face partner'));
    });

    test('that holds a progression mark or a note keeps it as text', () {
      // The app's text export of two such lines.
      final figures = csvPhrase(
        'partner promenade (8 beats)\n'
        'Face partner (0 beats) \u00b6\n'
        'partner swing (8 beats)\n'
        'Face partner (0 beats)\n'
        '    smile',
      );
      expect(moves(figures), ['promenade', 'custom', 'swing', 'custom']);
      expect(figures[1].progression, isTrue);
      expect(figures[3].note, 'smile');
    });

    test('is no face figure behind a spreadsheet label either', () {
      // Dance 10544's D2.
      final figures = csvPhrase(
        '(Unphrased) Ones face down; progressive dip and dive to place',
      );
      expect(moves(figures), everyElement('custom'));
    });

    test("is known in the role words of the caller's own sheet", () {
      // Not corpus wording, which has no Leads/Follows.
      const lines = 'Neighbor promenade counterclockwise\nLeads face down';
      final figures = csvPhrase(lines, dialect: Dialect.leadsFollows);
      expect(moves(figures), ['promenade']);
      expect(figures.single.note, 'role1s face down');
      // To another caller, `leads` may be the verb.
      expect(moves(csvPhrase(lines, dialect: Dialect.larksRobins)), [
        'promenade',
        'custom',
      ]);
    });

    test('is the ending facing of a swing', () {
      // Dance 1312's B1, which a spreadsheet cell of one line holds as two.
      final figures = csvPhrase('(16) Ones swing; face up');
      expect(moves(figures), ['swing']);
      expect(figures.single.params['endFacing'], 'up');
    });

    test('with a count after any other figure stays text', () {
      // Dance 11522's A1.
      check(['(4) Shadow balance', '(4) Face partner'], (figures) {
        expect(moves(figures), ['balance', 'custom']);
        expect(figures.last.params['text'], 'Face partner');
        expect(figures.last.beats, 4);
      });
    });

    test('with nothing above it stays text', () {
      // Dance 11522's first line.
      check(['(4) Face shadow'], (figures) {
        expect(moves(figures), ['custom']);
        expect(figures.single.params['text'], 'Face shadow');
      });
    });

    test('stays text in Re-check, and typed is still a face', () {
      // Dance 1432's `(0) Face partner`, which its import keeps as text.
      final stored = [
        customFigure('Face partner', origin: CustomOrigin.importGap),
      ];
      final out = reparseImportGapFigures(stored, taxonomy: contra);
      expect(out.upgradedCount, 0);
      expect(moves(out.figures), ['custom']);
      // Control: Re-check does upgrade the line in an English dance.
      expect(moves(reparseImportGapFigures(stored, taxonomy: ecd).figures), [
        'ecd_face',
      ]);
      expect(
        moves(typed('Face partner', contra, danceForm: DanceForm.contra)),
        ['ecd_face'],
      );
    });
  });
}

Figure _progressing(Figure figure) => figure.copyWith(progression: true);
