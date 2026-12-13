import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

/// A container's destination (ECD taxonomy v2, #2875): how it is read, how
/// the editor changes it, and how two dances' figures compare with it.
void main() {
  final cast = Figure(
    move: 'ecd_cast',
    params: const {
      'who': ['ones'],
      'direction': 'down',
    },
  );
  final lead = Figure(
    move: 'ecd_lead',
    params: const {
      'who': ['ones'],
      'where': 'up',
    },
  );

  Figure sequence([Map<String, Object?> extra = const {}]) =>
      Figure.sequence(figures: [cast, lead], beats: 8, extraParams: extra);

  group('containerDestinationOf', () {
    test('reads a stated ECD destination on any container', () {
      expect(
        containerDestinationOf(sequence({'destination': 'square'})),
        'square',
      );
      expect(
        containerDestinationOf(
          Figure.meanwhile(
            figures: [cast, lead],
            beats: 8,
            extraParams: const {'destination': 'allProper'},
          ),
        ),
        'allProper',
      );
    });

    test('reads none for no value, unspecified, or one no build offers', () {
      expect(containerDestinationOf(sequence()), isNull);
      for (final value in [
        ParamVocab.unspecified,
        'top',
        'bottom',
        'nope',
        7,
      ]) {
        expect(
          containerDestinationOf(sequence({'destination': value})),
          isNull,
          reason: '$value',
        );
      }
    });

    test('a movement\'s destination is not a container\'s', () {
      final moved = Figure(
        move: 'ecd_lead',
        params: const {
          'who': ['ones'],
          'destination': 'secondPlace',
        },
      );
      expect(containerDestinationOf(moved), isNull);
    });
  });

  group('applyContainerDestinationChange', () {
    Map<String, Object?> change(
      Map<String, Object?> start,
      String key,
      Object? value,
    ) {
      final params = Map<String, Object?>.of(start);
      expect(
        applyContainerDestinationChange(params, key: key, value: value),
        isTrue,
      );
      return params;
    }

    test('leaves any other key to the caller', () {
      final params = <String, Object?>{'beats': 8};
      expect(
        applyContainerDestinationChange(params, key: 'beats', value: 4),
        isFalse,
      );
      expect(params, {'beats': 8});
    });

    test('an unstated destination is not stored', () {
      expect(
        change(
          {'beats': 8, 'destination': 'square'},
          'destination',
          ParamVocab.unspecified,
        ),
        {'beats': 8},
      );
      expect(
        change({'beats': 8, 'destination': 'square'}, 'destination', null),
        {'beats': 8},
      );
    });

    test('destinationOf and destinationText stay only beside their value', () {
      final placeOf = change(
        change({}, 'destination', 'placeOf'),
        ecdDestinationOfParam,
        'firstCorners',
      );
      expect(placeOf, {
        'destination': 'placeOf',
        ecdDestinationOfParam: 'firstCorners',
      });
      expect(change(placeOf, 'destination', 'square'), {
        'destination': 'square',
      });

      final custom = change(
        change({}, 'destination', 'custom'),
        ecdDestinationTextParam,
        'the middle',
      );
      expect(custom, {
        'destination': 'custom',
        ecdDestinationTextParam: 'the middle',
      });
      expect(change(custom, ecdDestinationTextParam, '  '), {
        'destination': 'custom',
      });
      expect(change(custom, 'destination', 'allImproper'), {
        'destination': 'allImproper',
      });
    });

    test('placeOf partners is stored as the older value for it', () {
      expect(
        change({'destination': 'placeOf'}, ecdDestinationOfParam, 'partners'),
        {'destination': 'partnersPlace'},
      );
    });
  });

  group('figure comparison', () {
    final taxonomy = shippedTaxonomies.anyForm;

    test('a container destination makes two groups differ', () {
      expect(
        figureCanonicalKey(sequence({'destination': 'allImproper'}), taxonomy),
        isNot(
          figureCanonicalKey(sequence({'destination': 'allProper'}), taxonomy),
        ),
      );
      expect(
        figureCanonicalKey(sequence({'destination': 'allImproper'}), taxonomy),
        isNot(figureCanonicalKey(sequence(), taxonomy)),
      );
    });

    test('an unstated or unknown destination keys as none, as before', () {
      expect(
        figureCanonicalKey(
          sequence({'destination': ParamVocab.unspecified}),
          taxonomy,
        ),
        figureCanonicalKey(sequence(), taxonomy),
      );
    });

    test('a top-level sequence still stands as its steps without one', () {
      expect(
        figuresCanonicallyIdentical(
          oldFigures: [sequence()],
          newFigures: [cast, lead],
          taxonomy: taxonomy,
        ),
        isTrue,
      );
    });

    test('a top-level sequence with one stands whole', () {
      expect(
        figuresCanonicallyIdentical(
          oldFigures: [
            sequence({'destination': 'allImproper'}),
          ],
          newFigures: [cast, lead],
          taxonomy: taxonomy,
        ),
        isFalse,
      );
      expect(
        figuresCanonicallyIdentical(
          oldFigures: [
            sequence({'destination': 'allImproper'}),
          ],
          newFigures: [
            sequence({'destination': 'allImproper'}),
          ],
          taxonomy: taxonomy,
        ),
        isTrue,
      );
    });
  });
}
