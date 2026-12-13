import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/src/imports/borrowed_figure_reading.dart';
import 'package:test/test.dart';

import '../storage/test_database.dart';

/// ADR-010 §4.4: free-text entry, Re-check unrecognized figures and the
/// importers read another form's figures, between contra and English dances.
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

  group('lendingFormOf', () {
    test('contra and English lend to each other; squares neither lend nor '
        'borrow', () {
      expect(lendingFormOf(DanceForm.contra), DanceForm.ecd);
      expect(lendingFormOf(DanceForm.ecd), DanceForm.contra);
      expect(lendingFormOf(DanceForm.square), isNull);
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
      expect(moves(typed('California twirl', ecd)), ['custom']);
      expect(moves(typed('California twirl', contra)), ['california_twirl']);
      expect(
        counterparts.isShadowed('california_twirl', DanceForm.ecd),
        isFalse,
      );

      expect(moves(typed('California twirl', ecd, danceForm: DanceForm.ecd)), [
        'california_twirl',
      ]);
    });

    test('a square dance never falls back', () {
      expect(moves(typed('siding', square)), ['custom']);
      expect(moves(typed('siding', square, danceForm: DanceForm.square)), [
        'custom',
      ]);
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
      final twirl = parseFreeTextFigureEntry(
        'California twirl',
        taxonomy: contra,
      ).single;
      expect(twirl.move, 'california_twirl');
      expect(
        takesBorrowedReading([twirl], DanceForm.ecd, DanceForm.contra),
        isTrue,
      );
      expect(
        takesBorrowedReading(
          [twirl, customFigure('zork', origin: CustomOrigin.importGap)],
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
      final out = reparseImportGapFigures([
        gap('California twirl'),
      ], taxonomy: ecd);
      expect(moves(out.figures), ['california_twirl']);
    });

    test('never falls back in a square dance', () {
      final out = reparseImportGapFigures([gap('siding')], taxonomy: square);
      expect(out.upgradedCount, 0);
    });

    test('"Convert English dances" re-reads with the ECD grammar alone', () {
      final out = migrateEcdDance(
        figures: [gap('California twirl')],
        formation: const Formation(FormationShape.dupleImproper),
      );
      expect(out.linesReread, 0);
      expect(moves(out.figures), ['custom']);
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
  });
}
