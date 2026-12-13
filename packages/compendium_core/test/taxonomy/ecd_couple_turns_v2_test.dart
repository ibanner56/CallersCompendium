import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:test/test.dart';

/// Turn as a couple (#2964), California twirl (#2965) and courtesy turn
/// (#2966): three ECD v2 movements, each twinned with contra's of the same
/// name (ADR-010 §4.6).

final _renderer = FigureRenderer(shippedTaxonomies.anyForm);

String _show(Figure figure) => _renderer.render(figure, Dialect.canonical);

Figure _f(String move, [Map<String, Object?> params = const {}]) =>
    testFigure(move: move, params: params);

Figure? _upgraded(Figure figure) =>
    shippedCounterparts.fullTwin(figure, DanceForm.ecd);

const _twins = {
  'turn_as_couples': 'ecd_turn_as_couples',
  'california_twirl': 'ecd_california_twirl',
  'courtesy_turn': 'ecd_courtesy_turn',
};

void main() {
  group('the movements', () {
    test('take a dancer list, an end facing, a destination and 4 beats', () {
      for (final id in _twins.values) {
        final def = ecdTaxonomy.resolve(id)!;
        expect(def.params['who']?.kind, ParamKind.dancerList, reason: id);
        for (final key in [
          'endFacing',
          ecdEndFacingWhomParam,
          ecdEndFacingTextParam,
          'destination',
          ecdDestinationOfParam,
          ecdDestinationTextParam,
        ]) {
          expect(def.params, contains(key), reason: '$id.$key');
        }
        expect(ecdTaxonomy.effectiveParams(Figure(move: id))['beats'], 4);
      }
    });

    test('a California twirl has no hand: the roles say who goes under', () {
      final def = ecdTaxonomy.resolve('ecd_california_twirl')!;
      expect(def.params.containsKey('hand'), isFalse);
    });

    test("a courtesy turn's rotation is unspecified until stated (R2)", () {
      final def = ecdTaxonomy.resolve('ecd_courtesy_turn')!;
      expect(def.params['direction']?.kind, ParamKind.spinDirection);
      expect(
        ecdTaxonomy.effectiveParams(
          Figure(move: 'ecd_courtesy_turn'),
        )['direction'],
        ParamVocab.unspecified,
      );
      // Contra's keeps its own default.
      expect(
        contraTaxonomy.resolve('courtesy_turn')!.params['direction']
            ?.defaultValue,
        'counterclockwise',
      );
    });

    test('show what is stated and nothing more', () {
      expect(_show(_f('ecd_turn_as_couples')), 'turn as a couple');
      expect(
        _show(
          _f('ecd_turn_as_couples', {
            'who': ['ones'],
            'endFacing': 'up',
          }),
        ),
        'ones turn as a couple and face up',
      );
      expect(
        _show(
          _f('ecd_california_twirl', {
            'who': ['partners'],
            'destination': 'place',
          }),
        ),
        'partner California twirl, back to place',
      );
      expect(_show(_f('ecd_courtesy_turn')), 'courtesy turn');
      expect(
        _show(
          _f('ecd_courtesy_turn', {
            'who': ['partners'],
            'direction': 'clockwise',
            'endFacing': ecdEndFacingDancer,
            ecdEndFacingWhomParam: 'nextNeighbors',
          }),
        ),
        'partner courtesy turn clockwise and face second neighbor',
      );
    });

    test('each display reads back as the figure it shows', () {
      final figures = [
        _f('ecd_turn_as_couples', {
          'who': ['ones'],
        }),
        _f('ecd_california_twirl', {
          'who': ['neighbors'],
        }),
        _f('ecd_courtesy_turn', {
          'who': ['partners'],
          'direction': 'clockwise',
        }),
        _f('ecd_courtesy_turn', {
          'who': ['role1s'],
          'whom': 'role2s',
        }),
      ];
      for (final figure in figures) {
        final read = parseEcdFigureLine(_show(figure))!;
        expect(read.move, figure.move, reason: _show(figure));
        expect(read.params, figure.params, reason: _show(figure));
      }
    });
  });

  group('the twins (ADR-010 §4.6)', () {
    test("each shadows contra's in an English dance, and the reverse", () {
      for (final MapEntry(key: contra, value: ecd) in _twins.entries) {
        expect(
          shippedCounterparts.twinIn(contra, DanceForm.ecd)?.id,
          ecd,
          reason: contra,
        );
        expect(
          shippedCounterparts.isShadowed(contra, DanceForm.ecd),
          isTrue,
          reason: contra,
        );
        // A namesake both ways: contra's stands for ECD's in a contra dance.
        expect(
          shippedCounterparts.counterpartsOf(ecd, DanceForm.contra),
          {contra},
          reason: ecd,
        );
        // So neither is a labelled borrowing in the other's dances.
        expect(
          shippedCounterparts.isLabelledBorrowing(contra, DanceForm.ecd),
          isFalse,
        );
      }
    });

    test('a contra figure in an English dance upgrades with its values', () {
      final turn = _upgraded(
        _f('turn_as_couples', {'who': 'ones', 'beats': 4}),
      )!;
      expect(turn.move, 'ecd_turn_as_couples');
      expect(turn.params, {
        'who': ['ones'],
        'beats': 4,
      });

      final twirl = _upgraded(
        _f('california_twirl', {'who': 'neighbors', 'beats': 8}),
      )!;
      expect(twirl.move, 'ecd_california_twirl');
      expect(twirl.params, {
        'who': ['neighbors'],
        'beats': 8,
      });

      final courtesy = _upgraded(
        _f('courtesy_turn', {
          'who': 'partners',
          'direction': 'clockwise',
          'beats': 4,
        }),
      )!;
      expect(courtesy.move, 'ecd_courtesy_turn');
      expect(courtesy.params, {
        'who': ['partners'],
        'direction': 'clockwise',
        'beats': 4,
      });
    });

    test('an assumed pairing is not carried', () {
      final read = parseFigureLine('courtesy turn', beats: 4)!;
      expect(read.assumedSubject, isTrue);
      final twin = _upgraded(read)!;
      expect(twin.params.containsKey('who'), isFalse);
    });

    test("contra's default rotation stays unstated, not counterclockwise", () {
      final twin = _upgraded(_f('courtesy_turn', {'who': 'partners'}))!;
      expect(twin.params.containsKey('direction'), isFalse);
      expect(_show(twin), 'partner courtesy turn');
    });

    test("a contra courtesy turn made in contra's figure editor states no "
        'rotation in ECD', () {
      // Contra's editor seeds its defaults, counterclockwise and the
      // `unspecified` sentinels, which contra's display leaves unsaid.
      final picked = Figure(
        move: 'courtesy_turn',
        params: contraTaxonomy.entryParams('courtesy_turn'),
      );
      expect(picked.params['direction'], 'counterclockwise');
      final twin = _upgraded(picked)!;
      expect(twin.params, {
        'who': ['partners'],
        'beats': 4,
      });
      expect(_show(twin), 'partner courtesy turn');
      expect(ecdTwinOfContraMove(picked)?.params, twin.params);
      // A clockwise one is the user's choice, and is carried.
      expect(
        _upgraded(
          picked.copyWith(params: {...picked.params, 'direction': 'clockwise'}),
        )!.params['direction'],
        'clockwise',
      );
    });

    test('only a table into ECD may map a faced dancer', () {
      expect(
        () => FigureCounterparts(
          twinTables: const [
            FigureTwinTable(
              from: DanceForm.ecd,
              to: DanceForm.contra,
              twins: {
                'ecd_courtesy_turn': FigureTwin(
                  'courtesy_turn',
                  {'endFacing'},
                  facesDancer: {'endFacing'},
                ),
              },
            ),
          ],
        ),
        throwsArgumentError,
      );
    });

    test("contra's dancer faced is ECD's facing a dancer", () {
      final twin = _upgraded(
        _f('courtesy_turn', {
          'who': 'partners',
          'endFacing': 'nextNeighbors',
        }),
      )!;
      expect(twin.params['endFacing'], ecdEndFacingDancer);
      expect(twin.params[ecdEndFacingWhomParam], 'nextNeighbors');
      // The unspecified sentinel states nothing.
      final unstated = _upgraded(
        _f('courtesy_turn', {
          'who': 'partners',
          'endFacing': ParamVocab.unspecified,
        }),
      )!;
      expect(unstated.params.containsKey('endFacing'), isFalse);
      expect(unstated.params.containsKey(ecdEndFacingWhomParam), isFalse);
    });

    test('a dancer ECD has no selector for keeps the figure contra', () {
      // `opposites` is a contra dancer that ECD does not name.
      expect(ecdSelectors, isNot(contains('opposites')));
      expect(
        _upgraded(_f('courtesy_turn', {'endFacing': 'opposites'})),
        isNull,
      );
    });

    test('"Convert English dances" converts them too', () {
      expect(
        ecdTwinOfContraMove(_f('california_twirl', {'who': 'partners'}))?.move,
        'ecd_california_twirl',
      );
      expect(ecdMigratableContraMoves, containsAll(_twins.keys));
    });

    test('a figure in a contra dance is left alone', () {
      expect(
        shippedCounterparts.fullTwin(_f('courtesy_turn'), DanceForm.contra),
        isNull,
      );
    });
  });
}
