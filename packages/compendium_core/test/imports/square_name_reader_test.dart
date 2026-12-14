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
}
