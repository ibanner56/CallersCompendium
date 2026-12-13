import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

/// A hall walk's `face` ender and whom it faces (contra taxonomy v41, #2911).
///
/// The maintainer (2026-12-13) chose one `face` ender plus a dancer param for
/// whom, over a fixed set of `faceNeighbor`/`facePartner`/… enders (which
/// grows with every wording and puts the dancer into the ender's name) and over
/// a bare `face` with every word in the note (which leaves whom unfilterable).
/// The param is a dancer, as a courtesy turn's `endFacing` is; the agent named
/// it `faceWhom`, because a swing's `endFacing` is a direction.
void main() {
  final tax = contraTaxonomy;
  final renderer = FigureRenderer(tax);

  Figure hall(String move, Map<String, Object?> params) =>
      Figure(move: move, params: {...params, 'beats': 8});

  group('the taxonomy', () {
    for (final move in hallMoveIds) {
      test('$move offers the face ender and a dancer to face', () {
        final def = tax.resolve(move)!;
        expect(def.params['ender']!.choices, contains(hallEnderFace));
        final whom = def.params[hallFaceWhomParam]!;
        expect(whom.kind, ParamKind.dancerSet);
        expect(whom.defaultValue, ParamVocab.unspecified);
        expect(whom.choices, containsAll(['neighbors', 'twosRole2']));
      });

      test('$move validates with a face ender facing a dancer', () {
        expect(
          tax.validateFigure(
            hall(move, {'ender': hallEnderFace, hallFaceWhomParam: 'partners'}),
          ),
          isEmpty,
        );
      });
    }
  });

  group('faceWhom is stored only beside a face ender', () {
    test('dropUnstatedParams keeps a stated dancer beside face', () {
      final params = <String, Object?>{
        'ender': hallEnderFace,
        hallFaceWhomParam: 'neighbors',
      };
      tax.dropUnstatedParams('up_the_hall', params);
      expect(params[hallFaceWhomParam], 'neighbors');
    });

    test('dropUnstatedParams drops it beside another ender', () {
      final params = <String, Object?>{
        'ender': 'circle',
        hallFaceWhomParam: 'neighbors',
      };
      tax.dropUnstatedParams('up_the_hall', params);
      expect(params.containsKey(hallFaceWhomParam), isFalse);
    });

    test('dropUnstatedParams drops it with no ender stated', () {
      // Neither hall's default ender is `face`.
      final params = <String, Object?>{hallFaceWhomParam: 'neighbors'};
      tax.dropUnstatedParams('down_the_hall', params);
      expect(params.containsKey(hallFaceWhomParam), isFalse);
    });

    test('dropUnstatedParams drops the unstated sentinel', () {
      final params = <String, Object?>{
        'ender': hallEnderFace,
        hallFaceWhomParam: ParamVocab.unspecified,
      };
      tax.dropUnstatedParams('down_the_hall', params);
      expect(params.containsKey(hallFaceWhomParam), isFalse);
    });

    test('the entry state carries no faceWhom', () {
      expect(
        tax.entryParams('down_the_hall').containsKey(hallFaceWhomParam),
        isFalse,
      );
    });

    test('search knows the sentinel is never stored', () {
      expect(
        tax.neverStoresParamValue(
          'up_the_hall',
          hallFaceWhomParam,
          ParamVocab.unspecified,
        ),
        isTrue,
      );
      expect(
        tax.neverStoresParamValue('up_the_hall', hallFaceWhomParam, 'partners'),
        isFalse,
      );
    });
  });

  group('editing', () {
    String change(Map<String, Object?> params, String key, Object? value) =>
        applyParamChange(
          tax,
          move: 'up_the_hall',
          params: params,
          key: key,
          value: value,
          beatsTouched: false,
          aggressiveBeats: false,
        );

    test('changing the ender away from face clears whom', () {
      final params = <String, Object?>{
        'ender': hallEnderFace,
        hallFaceWhomParam: 'neighbors',
        'beats': 8,
      };
      change(params, 'ender', 'circle');
      expect(params['ender'], 'circle');
      expect(params.containsKey(hallFaceWhomParam), isFalse);
    });

    test('clearing whom removes the key', () {
      final params = <String, Object?>{
        'ender': hallEnderFace,
        hallFaceWhomParam: 'neighbors',
        'beats': 8,
      };
      change(params, hallFaceWhomParam, ParamVocab.unspecified);
      expect(params.containsKey(hallFaceWhomParam), isFalse);
    });

    test('whom beside another ender stores nothing', () {
      final params = <String, Object?>{'ender': 'circle', 'beats': 8};
      change(params, hallFaceWhomParam, 'neighbors');
      expect(params.containsKey(hallFaceWhomParam), isFalse);
    });

    test('whom beside face is stored', () {
      final params = <String, Object?>{'ender': hallEnderFace, 'beats': 8};
      change(params, hallFaceWhomParam, 'partners');
      expect(params[hallFaceWhomParam], 'partners');
    });

    test('the editor shows whom only beside face', () {
      expect(
        hidesDependentParam(hallFaceWhomParam, {'ender': hallEnderFace}),
        isFalse,
      );
      expect(hidesDependentParam(hallFaceWhomParam, {'ender': 'circle'}), isTrue);
      expect(hidesDependentParam(hallFaceWhomParam, const {}), isTrue);
    });
  });

  group('display', () {
    test('a stated dancer is named', () {
      expect(
        renderer.renderSummary(
          hall('up_the_hall', {
            'ender': hallEnderFace,
            hallFaceWhomParam: 'neighbors',
          }),
          Dialect.canonical,
        ),
        endsWith(' and turn to face neighbor'),
      );
    });

    test('a single dancer is named in the dialect', () {
      expect(
        renderer.renderSummary(
          hall('up_the_hall', {
            'ender': hallEnderFace,
            hallFaceWhomParam: 'twosRole2',
          }),
          Dialect.larksRobins,
        ),
        endsWith(' and turn to face second robin'),
      );
    });

    test('an unstated dancer ends the clause at face', () {
      expect(
        renderer.renderSummary(
          hall('down_the_hall', {'ender': hallEnderFace}),
          Dialect.canonical,
        ),
        endsWith(' and turn to face'),
      );
    });

    test('the canonical render does not change', () {
      // The ender is display-only, like every hall ender: no FTS or dedupe
      // change, so no derived rebuild.
      expect(
        renderer.renderCanonical(
          hall('up_the_hall', {
            'ender': hallEnderFace,
            hallFaceWhomParam: 'neighbors',
          }),
        ),
        renderer.renderCanonical(hall('up_the_hall', {'ender': 'none'})),
      );
    });
  });
}
