// Taxonomy v41 (#2847): half a contra corners. `contra_corners` takes a
// `fraction` of half or full (default full), stored only while half; half is
// 8 beats and reads "halfway" after the move, and a full one keeps the
// canonical text, display and stored params it had before v41.
//
// The shape (half and full only, default full, stored only while half, half 8
// beats and full 16, "ones contra corners halfway") is the maintainer's, on
// 2026-12-12.
import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:test/test.dart';

void main() {
  final tax = contraTaxonomy;
  final renderer = FigureRenderer(tax);
  final larks = Dialect.larksRobins;

  Figure corners(Map<String, Object?> params) =>
      testFigure(move: 'contra_corners', params: {'who': 'ones', ...params});

  group('the param', () {
    final spec = tax
        .resolve('contra_corners')!
        .params[contraCornersFractionParam]!;

    test('is a fraction of half or full, default full', () {
      expect(contraCornersFractionParam, 'fraction');
      expect(spec.kind, ParamKind.fraction);
      expect(spec.defaultValue, 'full');
      expect(spec.choices, ['half', 'full']);
    });

    test('refuses every other fraction, other included', () {
      for (final value in ['quarter', 'threeQuarter', 'other', 'unspecified']) {
        expect(spec.validate(value), isFalse, reason: value);
      }
      expect(tax.resolve('contra_corners')!.params, isNot(contains('amount')));
    });

    test('a half contra corners of 8 beats validates cleanly', () {
      expect(
        tax.validateFigure(corners({'fraction': 'half', 'beats': 8})),
        isEmpty,
      );
    });
  });

  group('beats', () {
    test('half is 8 and full 16', () {
      expect(canonicalBeatsFor(tax, 'contra_corners', {'fraction': 'half'}), 8);
      expect(
        canonicalBeatsFor(tax, 'contra_corners', {'fraction': 'full'}),
        16,
      );
      expect(canonicalBeatsFor(tax, 'contra_corners', const {}), 16);
    });
  });

  group('rendering', () {
    test('a full contra corners reads as it did before v41', () {
      // Stored with no fraction (every figure before v41), and with one
      // written out: neither says anything more.
      for (final figure in [
        corners(const {}),
        corners({'fraction': 'full'}),
      ]) {
        expect(renderer.renderCanonical(figure), 'ones contra corners');
        expect(renderer.render(figure, larks), 'ones contra corners');
        expect(renderer.renderVerbose(figure, larks), 'ones contra corners');
      }
    });

    test('a half contra corners reads "halfway" after the move', () {
      final figure = corners({'fraction': 'half', 'beats': 8});
      expect(renderer.renderCanonical(figure), 'ones contra corners halfway');
      expect(renderer.render(figure, larks), 'ones contra corners halfway');
      expect(
        renderer.renderVerbose(figure, larks),
        'ones contra corners halfway',
      );
    });

    test('the dialect words the dancers, not the fraction', () {
      final figure = testFigure(
        move: 'contra_corners',
        params: {'who': 'role1s', 'fraction': 'half'},
      );
      expect(renderer.render(figure, larks), 'larks contra corners halfway');
      expect(renderer.renderCanonical(figure), 'role1s contra corners halfway');
    });
  });

  group('stored only while half', () {
    test('picking the move seeds no fraction', () {
      final params = tax.entryParams('contra_corners');
      expect(params, isNot(contains(contraCornersFractionParam)));
      expect(params['beats'], 16);
    });

    test('a full fraction is dropped, a half one kept', () {
      final full = {'who': 'ones', 'fraction': 'full'};
      tax.dropUnstatedParams('contra_corners', full);
      expect(full, {'who': 'ones'});
      final half = {'who': 'ones', 'fraction': 'half'};
      tax.dropUnstatedParams('contra_corners', half);
      expect(half, {'who': 'ones', 'fraction': 'half'});
    });

    test('a figure 8 keeps its full fraction', () {
      // The drop is the contra corners' own, not every `fraction` param's.
      final params = {'fraction': 'full'};
      tax.dropUnstatedParams('figure_8', params);
      expect(params, {'fraction': 'full'});
    });
  });

  group('editing the fraction', () {
    Map<String, Object?> change(
      Map<String, Object?> params,
      Object? value, {
      bool beatsTouched = false,
    }) {
      applyParamChange(
        tax,
        move: 'contra_corners',
        params: params,
        key: contraCornersFractionParam,
        value: value,
        beatsTouched: beatsTouched,
        aggressiveBeats: false,
      );
      return params;
    }

    test('half stores the fraction and takes 8 beats', () {
      final params = change(tax.entryParams('contra_corners'), 'half');
      expect(params[contraCornersFractionParam], 'half');
      expect(params['beats'], 8);
    });

    test('back to full removes the key and gives the 16 back', () {
      final params = change({
        'who': 'ones',
        'fraction': 'half',
        'beats': 8,
      }, 'full');
      expect(params, isNot(contains(contraCornersFractionParam)));
      expect(params['beats'], 16);
      expect(tax.validateFigure(corners(params)), isEmpty);
    });

    test('a count the caller set is kept', () {
      final params = change(
        {'who': 'ones', 'beats': 12},
        'half',
        beatsTouched: true,
      );
      expect(params[contraCornersFractionParam], 'half');
      expect(params['beats'], 12);
    });
  });

  group('stored figures', () {
    test('a contra corners stored before v41 loads and reads as before', () {
      // The JSON a v40 build writes: no fraction key.
      final figure = figureFromJson({
        'schemaVersion': 1,
        'move': 'contra_corners',
        'params': {'who': 'twos', 'custom': '', 'beats': 16},
      });
      expect(tax.validateFigure(figure), isEmpty);
      expect(renderer.renderCanonical(figure), 'twos contra corners');
      expect(tax.effectiveParams(figure)[contraCornersFractionParam], 'full');
    });

    test('a half contra corners survives a JSON round trip', () {
      final figure = corners({'fraction': 'half', 'beats': 8});
      final back = figureFromJson(figureToJson(figure));
      expect(back, figure);
      expect(renderer.renderCanonical(back), 'ones contra corners halfway');
    });
  });

  group('reading text', () {
    test('the display of a half one reads back as half', () {
      final read = parseFreeTextFigureEntry(
        'ones contra corners halfway',
        dialect: larks,
      );
      expect(read, hasLength(1));
      expect(read.single.move, 'contra_corners');
      expect(read.single.params[contraCornersFractionParam], 'half');
      expect(read.single.note, isNull);
    });

    test('a ContraDB line never sets the fraction', () {
      // ContraDB's contra corners has no fraction: a tail is its note, even
      // one that spells the display's word.
      final f = parseFigureLine(
        'ones contra corners halfway',
        beats: 16,
        frontEnd: contraDbHtmlFigureFrontEnd,
      )!;
      expect(f.move, 'contra_corners');
      expect(f.params, isNot(contains(contraCornersFractionParam)));
      expect(f.note, 'halfway');
    });

    test('without "halfway" the shared grammar still needs "turn"', () {
      final f = parseFigureLine('ones contra corners', beats: 16);
      expect(f!.isCustom, isTrue);
    });
  });

  group('ECD migration', () {
    test('a full contra corners becomes its ECD twin, as before', () {
      expect(
        ecdTwinOfContraMove(corners({'beats': 16}))?.move,
        'ecd_contra_corners',
      );
    });

    test('a half one is not: the twin has no fraction to hold', () {
      expect(
        ecdTwinOfContraMove(corners({'fraction': 'half', 'beats': 8})),
        isNull,
      );
    });
  });
}
