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
    test("a later lender's figure an earlier lender has one like stays "
        "text: the earlier lender's to read (the maintainer, 14 December "
        '2026)', () {
      // Positive control: contra has a mad robin of its own, ECD's is not
      // shadowed in a square dance, and ECD's grammar reads the name.
      expect(
        counterparts.isShadowed('ecd_mad_robin', DanceForm.contra),
        isTrue,
      );
      expect(
        counterparts.isShadowed('ecd_mad_robin', DanceForm.square),
        isFalse,
      );
      expect(moves(typed('mad robin', ecd)), ['ecd_mad_robin']);
      // A contra reader that leaves the line unread, as Re-check's and the
      // importers' contra grammar does a bare `mad robin`.
      List<Figure>? contraUnread(String line, Taxonomy lender) =>
          lender.form == DanceForm.contra ? null : readAsLender(line, lender);
      expect(
        borrowedWith(counterparts, 'mad robin', DanceForm.square, contraUnread),
        isNull,
      );
      // ECD's siding, which contra has nothing like, is still taken there.
      expect(counterparts.isShadowed('ecd_siding', DanceForm.contra), isFalse);
      expect(
        moves(
          borrowedWith(counterparts, 'siding', DanceForm.square, contraUnread)!,
        ),
        ['ecd_siding'],
      );
      // The same line in every path, for every name the probe found.
      for (final name in ['mad robin', 'orbit', 'contra corners']) {
        final recheck = reparseImportGapFigures([
          customFigure(name, beats: 8, origin: CustomOrigin.importGap),
        ], taxonomy: square).figures;
        expect(
          moves(recheck).where((m) => m.startsWith('ecd_')),
          isEmpty,
          reason: name,
        );
      }
    });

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
  // Real lines, from the frozen import corpus
  // (`test/imports/fixtures/figure_text_corpus.txt`).
  const crossLine = 'Robins cross Right shoulder';
  const shadowedLine = 'Partner swing; fall back';

  group("the Caller's Box import", () {
    List<Figure> imported(List<String> lines) {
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
      return (draft.dance.figuresSource as DecodedFigures).figures;
    }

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

    test('keeps a line whose ECD reading holds a shadowed figure', () {
      // Control: ECD reads the whole line, its swing shadowed by contra's.
      expect(moves(tcbRead(shadowedLine)), ['custom']);
      expect(moves(readEcdLineFigures(shadowedLine, beats: 4)), [
        'ecd_swing',
        'ecd_fall_back',
      ]);
      expect(counterparts.isShadowed('ecd_swing', DanceForm.contra), isTrue);

      expect(moves(imported(['(8) $shadowedLine'])), ['custom']);
    });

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

      test('a side that reads only as several figures stays custom', () {
        // Not corpus wording. Control: English reads the side as two steps.
        const side = 'Women set; turn single';
        expect(
          readTcbBorrowedFigures(side, beats: 4, danceForm: DanceForm.contra),
          hasLength(2),
        );
        expect(moves(imported(['(4) Men allemande left 1/2 || $side'])), [
          'meanwhile(allemande, custom)',
        ]);
      });

      test('a `;` line with an unread clause is not a meanwhile: it stays '
          'one custom figure', () {
        // Not corpus wording. Control: English reads the clause alone, but
        // the Caller's Box reading keeps the line whole, and the line as a
        // whole holds a swing, which contra's shadows, so it is not borrowed.
        const clause = 'Women turn single right';
        expect(
          readTcbBorrowedFigures(clause, beats: 4, danceForm: DanceForm.contra),
          hasLength(1),
        );
        final figures = imported(['(8) Partner swing; $clause']);
        expect(moves(figures), ['custom']);
        expect(figures.last.params.containsKey('figures'), isFalse);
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

      test("a facing side is not read as English's face", () {
        // Not corpus wording. Control: English reads the side alone; the
        // Caller's Box import's own facing rulings keep it out of
        // borrowing, per side as for a whole line.
        const side = 'Women face out';
        expect(moves(readEcdLineFigures(side, beats: 0)), ['ecd_face']);
        expect(moves(imported(['(4) Men allemande left 1/2 || $side'])), [
          'meanwhile(allemande, custom)',
        ]);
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
    List<Figure> imported(List<(int, String)> rows) {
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
  });

  group("the Caller's Companion import", () {
    Dance imported(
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
  });
}
