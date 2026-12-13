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
    group('a group-wide destination stored on the last step', () {
      // Before ECD v2 the line reader left ", ending improper" on the last
      // step; 0.11.2 stored it there. The reader now gives it to the group.
      Figure leadTo(String destination) =>
          lead.copyWith(params: {...lead.params, 'destination': destination});

      bool identical(List<Figure> old, List<Figure> incoming) =>
          figuresCanonicallyIdentical(
            oldFigures: old,
            newFigures: incoming,
            taxonomy: taxonomy,
          );

      test('matches the same group with it on the group', () {
        final meanwhile = Figure.meanwhile(
          figures: [cast, lead],
          beats: 8,
          extraParams: const {'destination': 'allImproper'},
        );
        final stored = Figure.meanwhile(
          figures: [cast, leadTo('allImproper')],
          beats: 8,
        );
        expect(identical([stored], [meanwhile]), isTrue);
        expect(
          identical(
            [
              Figure.sequence(figures: [cast, leadTo('allImproper')], beats: 8),
            ],
            [
              sequence({'destination': 'allImproper'}),
            ],
          ),
          isTrue,
        );
        // A sequence's steps still match the same figures in separate rows.
        expect(
          identical(
            [cast, leadTo('allImproper')],
            [
              sequence({'destination': 'allImproper'}),
            ],
          ),
          isTrue,
        );
        expect(
          diffFigures(
            oldFigures: [stored],
            oldStructure: PhraseStructure.standard,
            newFigures: [meanwhile],
            newStructure: PhraseStructure.standard,
            taxonomy: taxonomy,
            renderer: FigureRenderer(taxonomy),
            dialect: Dialect.larksRobins,
          ).identical,
          isTrue,
        );
      });

      test('still differs from the group ending elsewhere', () {
        expect(
          identical(
            [
              Figure.sequence(figures: [cast, leadTo('allProper')], beats: 8),
            ],
            [
              sequence({'destination': 'allImproper'}),
            ],
          ),
          isFalse,
        );
      });

      test('is not assumed where the reader would not have moved it', () {
        // The last step states its own destination.
        expect(
          identical(
            [
              Figure.sequence(figures: [cast, leadTo('place')], beats: 8),
            ],
            [
              Figure.sequence(
                figures: [cast, leadTo('place')],
                beats: 8,
                extraParams: const {'destination': 'allImproper'},
              ),
            ],
          ),
          isFalse,
        );
        // The last step's move takes no destination.
        final set = Figure(
          move: 'ecd_set',
          params: const {
            'who': ['ones'],
          },
        );
        expect(
          identical(
            [cast, set],
            [
              Figure.sequence(
                figures: [cast, set],
                beats: 8,
                extraParams: const {'destination': 'allImproper'},
              ),
            ],
          ),
          isFalse,
        );
        // The destination is one step's path, not the group's.
        expect(
          identical(
            [cast, leadTo('secondPlace')],
            [
              sequence({'destination': 'secondPlace'}),
            ],
          ),
          isFalse,
        );
      });
    });

    test('keys a destination as a movement\'s: what reads it, spacing', () {
      String key(Map<String, Object?> extra) =>
          figureCanonicalKey(sequence(extra), taxonomy);
      expect(
        key({'destination': 'custom', ecdDestinationTextParam: 'the  middle '}),
        key({'destination': 'custom', ecdDestinationTextParam: 'the middle'}),
      );
      expect(
        key({'destination': 'square', ecdDestinationTextParam: 'the middle'}),
        key({'destination': 'square'}),
      );
      expect(
        key({'destination': 'square', ecdDestinationOfParam: 'firstCorners'}),
        key({'destination': 'square'}),
      );
      // A destination that reads as no words keys as none.
      expect(key({'destination': 'custom'}), key({}));
      expect(key({'destination': 'placeOf'}), key({}));
      expect(
        key({'destination': 'custom', ecdDestinationTextParam: 'the middle'}),
        isNot(key({'destination': 'custom', ecdDestinationTextParam: 'top'})),
      );
    });

    test(
      'a sequence whose destination reads as no words stands as its steps',
      () {
        expect(
          figuresCanonicallyIdentical(
            oldFigures: [
              sequence({'destination': 'custom'}),
            ],
            newFigures: [cast, lead],
            taxonomy: taxonomy,
          ),
          isTrue,
        );
      },
    );
  });
  group('moveContainerDestinationOnto', () {
    final taxonomy = shippedTaxonomies.forForm(DanceForm.ecd);
    bool move(
      Map<String, Object?> group,
      Map<String, Object?> target, {
      String? targetMove = 'ecd_lead',
      bool targetIsContainer = false,
    }) => moveContainerDestinationOnto(
      group: group,
      target: target,
      targetMove: targetMove,
      targetIsContainer: targetIsContainer,
      taxonomy: taxonomy,
    );

    test('moves the value and the param that reads it', () {
      final target = <String, Object?>{
        'who': ['ones'],
      };
      expect(
        move({
          'destination': 'placeOf',
          ecdDestinationOfParam: 'firstCorners',
          ecdDestinationTextParam: 'left over',
        }, target),
        isTrue,
      );
      expect(target, {
        'who': ['ones'],
        'destination': 'placeOf',
        ecdDestinationOfParam: 'firstCorners',
      });
    });

    test("clears the target's leftover dancers and words", () {
      final target = <String, Object?>{
        'destination': ParamVocab.unspecified,
        ecdDestinationOfParam: 'firstCorners',
        ecdDestinationTextParam: 'left over',
      };
      expect(move({'destination': 'allImproper'}, target), isTrue);
      expect(target, {'destination': 'allImproper'});
    });

    test('onto a group that states none', () {
      final target = <String, Object?>{'beats': 8};
      expect(
        move(
          {'destination': 'square'},
          target,
          targetMove: sequenceMove,
          targetIsContainer: true,
        ),
        isTrue,
      );
      expect(target['destination'], 'square');
    });

    test('not over a destination the target states, nor where it reads '
        'differently', () {
      final stated = <String, Object?>{'destination': 'place'};
      expect(move({'destination': 'allImproper'}, stated), isFalse);
      expect(stated, {'destination': 'place'});
      // A move with no destination, or one that does not offer the value.
      expect(
        move({'destination': 'allImproper'}, {}, targetMove: 'ecd_set'),
        isFalse,
      );
      expect(
        move({'destination': 'lineOfFour'}, {}, targetMove: 'cast'),
        isFalse,
      );
      expect(move({'destination': 'square'}, {}, targetMove: null), isFalse);
      // A destination that reads as no words, no value, or one no build
      // offers.
      expect(move({'destination': 'custom'}, {}), isFalse);
      expect(move({'destination': 'placeOf'}, {}), isFalse);
      expect(move({}, {}), isFalse);
      expect(move({'destination': 'nowhereYet'}, {}), isFalse);
    });
  });
}
