// A dance's own reading of its text gives only its own form's calls (Hudson,
// 24 November 2026: "we should not parse out figures from the wrong taxonomy -
// we need to match the selected dance type"). Contra's grammar reads a
// square's line into contra's calls, so until squares have a grammar of their
// own (ADR-007 phase 3) a square dance's own reading keeps such a line custom:
// in free-text entry and in the re-read of import-gap lines. Contra's figures
// then reach a square dance only through the contra lender, as borrowed
// figures, when squares have no counterpart for them (ADR-010 §4.4, §9).
import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:test/test.dart';

final _square = shippedTaxonomies.forForm(DanceForm.square);
final _contra = shippedTaxonomies.forForm(DanceForm.contra);

Figure _gap(String text, {int beats = 8}) =>
    customFigure(text, beats: beats, origin: CustomOrigin.importGap);

void main() {
  group('figureFitsForm', () {
    test("each form's own moves fit only it", () {
      final swing = Figure(move: 'swing');
      final sqSwing = Figure(move: 'sq_swing');
      final ecdSet = Figure(move: 'ecd_set');
      expect(figureFitsForm(swing, DanceForm.contra), isTrue);
      expect(figureFitsForm(swing, DanceForm.square), isFalse);
      expect(figureFitsForm(swing, DanceForm.ecd), isFalse);
      expect(figureFitsForm(sqSwing, DanceForm.square), isTrue);
      expect(figureFitsForm(sqSwing, DanceForm.contra), isFalse);
      expect(figureFitsForm(ecdSet, DanceForm.ecd), isTrue);
      expect(figureFitsForm(ecdSet, DanceForm.square), isFalse);
    });

    test('a custom line fits every form, and a stand still a square too', () {
      for (final form in DanceForm.values) {
        expect(figureFitsForm(_gap('zoom'), form), isTrue, reason: '$form');
      }
      final standStill = testFigure(move: standStillMove);
      expect(figureFitsForm(standStill, DanceForm.square), isTrue);
      expect(figureFitsForm(standStill, DanceForm.contra), isTrue);
      expect(figureFitsForm(standStill, DanceForm.ecd), isFalse);
    });

    test('a container fits when every figure in it does', () {
      Figure group(Figure second) => Figure.sequence(
        figures: [
          Figure(move: 'sq_forward_and_back', params: const {'beats': 8}),
          second,
        ],
        beats: 16,
      );
      expect(
        figureFitsForm(
          group(Figure(move: 'sq_swing', params: const {'beats': 8})),
          DanceForm.square,
        ),
        isTrue,
      );
      expect(
        figureFitsForm(
          group(Figure(move: 'swing', params: const {'beats': 8})),
          DanceForm.square,
        ),
        isFalse,
      );
    });
  });

  group('free-text entry', () {
    test("a square's line that only contra's grammar reads stays custom, "
        'with its count', () {
      final read = parseFreeTextFigureEntry(
        'swing your partner (8)',
        taxonomy: _square,
      );
      expect(read.single.isCustom, isTrue);
      expect(read.single.params['text'], 'swing your partner (8)');
      expect(read.single.beats, 8);
      expect(read.single.customOrigin, CustomOrigin.importGap);
      // A `;` line too.
      final clauses = parseFreeTextFigureEntry(
        'box the gnat; swing',
        taxonomy: _square,
      );
      expect(clauses.single.isCustom, isTrue);
    });

    test("a `;` line's plain clause beside a shorthand stays custom too", () {
      final shorthands = ShorthandMappings([
        ShorthandMapping(
          token: 'pbs',
          figures: [
            Figure(move: 'sq_swing', params: const {'whom': 'partners'}),
          ],
        ),
      ]);
      final read = parseFreeTextFigureEntry(
        'pbs; hey',
        taxonomy: _square,
        shorthands: shorthands,
      );
      expect(read.single.isCustom, isTrue, reason: '$read');
      expect(read.single.params['text'], 'pbs; hey');
      // In a contra dance the same line expands and reads as ever.
      expect(
        parseFreeTextFigureEntry(
          'pbs; hey',
          taxonomy: _contra,
          shorthands: shorthands,
        ).map((f) => f.move),
        ['sq_swing', 'hey'],
      );
    });

    test('contra reads the same line as ever', () {
      expect(
        parseFreeTextFigureEntry(
          'swing your partner (8)',
          taxonomy: _contra,
        ).single.move,
        'swing',
      );
    });
  });

  group('the re-read of import-gap lines', () {
    test("a square's lines that only contra's grammar reads come in as "
        "contra's figures, borrowed, inside containers too (ADR-010 §9)", () {
      // Control: squares have no counterpart for either contra figure.
      final c = shippedCounterparts;
      expect(c.isShadowed('box_the_gnat', DanceForm.square), isFalse);
      expect(c.isShadowed('square_through', DanceForm.square), isFalse);
      final figures = [
        _gap('box the gnat'),
        Figure.sequence(
          figures: [
            _gap('square through two'),
            Figure(move: 'sq_swing', params: const {'beats': 8}),
          ],
          beats: 16,
        ),
      ];
      final outcome = reparseImportGapFigures(figures, taxonomy: _square);
      expect(outcome.upgradedCount, 2);
      expect(outcome.figures.first.move, 'box_the_gnat');
      expect(outcome.figures.last.subFigures.map((f) => f.move), [
        'square_through',
        'sq_swing',
      ]);
      // The square dance's own reading alone, as before squares borrowed,
      // leaves them as they are.
      final ownOnly = reparseImportGapFigures(
        figures,
        taxonomy: _square,
        counterparts: FigureCounterparts(
          borrowingForms: {DanceForm.contra, DanceForm.ecd},
        ),
      );
      expect(ownOnly.upgradedCount, 0);
      expect(ownOnly.figures, same(figures));
    });

    test('upgrades the same lines in a contra dance', () {
      final outcome = reparseImportGapFigures([
        _gap('box the gnat'),
      ], taxonomy: _contra);
      expect(outcome.upgradedCount, 1);
      expect(outcome.figures.single.move, 'box_the_gnat');
    });
  });
}
