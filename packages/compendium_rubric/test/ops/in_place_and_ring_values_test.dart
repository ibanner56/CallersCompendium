// The figure values that leave everyone where they were, or move the ring a
// distance a circle already moves it: a balance in a stated shape, a forward
// and back outside long lines, the English figures in place, and a petronella
// of any distance either way. Also a pass through by one couple.
import 'package:compendium_core/compendium_core.dart' as core;
import 'package:compendium_rubric/compendium_rubric.dart';
import 'package:test/test.dart';

Result<Dance, DanceParseError> _parse(
  String move,
  Map<String, Object?> params,
) => parseDance({
  'title': 'probe',
  'formation': {'shape': 'dupleImproper'},
  'progression': 'single',
  'figures': [
    {'move': move, 'params': params},
  ],
});

Operation _build(String move, [Map<String, Object?> params = const {}]) =>
    switch (_parse(move, params)) {
      Ok(:final value) => value.figures.single.operation,
      Err(:final error) => fail('$move $params: ${error.message}'),
    };

/// Expects [move] with [params] to be deferred at the parameter [key].
void _expectDeferred(String move, Map<String, Object?> params, String key) {
  final error = _parse(move, params).errorOrNull;
  expect(error, isNotNull, reason: '$move $params parsed');
  expect(error!.deferred, isTrue, reason: '$move $params');
  expect(error.path, endsWith('.$key'), reason: '$move $params');
}

Formation _applyOk(Operation op, Formation input) => switch (op.apply(input)) {
  Ok(:final value) => value,
  Err(:final error) => fail('$op refused: ${error.message}'),
};

void main() {
  final start = startingFormation(FormationType.dupleImproper, handsFour: 2);
  final waved = _applyOk(
    const FormShortWaves(centerHand: Hand.left, center: WhoSet.role2s),
    start,
  );

  group('figures that leave everyone in place', () {
    final figures = [
      for (final shape in core.balanceFormations)
        _build('balance', {
          'who': 'everyone',
          'formation': shape,
          'hand': 'left',
        }),
      for (final shape in core.forwardAndBackFormations)
        if (shape != 'longLines')
          _build('forward_and_back', {'formation': shape}),
      for (final move in [
        'ecd_clap',
        'ecd_honor',
        'ecd_set',
        'ecd_siding',
        'ecd_turn_single',
      ])
        _build(move),
    ];
    test('nobody moves or turns, from the side lines or from a wave', () {
      expect(figures, hasLength(25));
      for (final figure in figures) {
        for (final from in [start, waved]) {
          expect(_applyOk(figure, from), from, reason: '$figure');
          for (final id in from.dancers.keys) {
            expect(
              _applyOk(figure, from).stateOf(id).facing,
              from.stateOf(id).facing,
              reason: '$figure',
            );
          }
        }
      }
    });

    test('an English figure that names dancers, a side or a style is danced '
        'the same', () {
      for (final (move, params) in const [
        (
          'ecd_set',
          {
            'who': ['ones'],
            'whom': 'partners',
            'where': 'across',
            'direction': 'left',
            'bothSides': false,
          },
        ),
        (
          'ecd_turn_single',
          {
            'who': ['role2s'],
            'shoulder': 'cloverleaf',
            'destination': 'place',
          },
        ),
        (
          'ecd_siding',
          {
            'who': ['partners'],
            'shoulder': 'mirror',
            'style': 'swirly',
          },
        ),
        (
          'ecd_honor',
          {
            'who': ['everyone'],
            'whom': 'nextNeighbors',
          },
        ),
      ]) {
        expect(_build(move, params), EnglishInPlace(move));
      }
    });

    test('one that would move or turn a dancer is deferred', () {
      _expectDeferred('ecd_set', const {'where': 'forward'}, 'where');
      _expectDeferred('ecd_set', const {'where': 'elsewhere'}, 'where');
      for (final move in ['balance', 'forward_and_back']) {
        _expectDeferred(move, const {'formation': 'noSuchShape'}, 'formation');
      }
      for (final move in ['ecd_turn_single', 'ecd_siding']) {
        for (final destination in core.ecdDestinations) {
          if (const {'place', 'unspecified'}.contains(destination)) continue;
          _expectDeferred(move, {'destination': destination}, 'destination');
        }
        for (final facing in core.ecdEndFacings) {
          if (facing == 'unspecified') continue;
          _expectDeferred(move, {'endFacing': facing}, 'endFacing');
        }
      }
    });

    test('going forward and not back is deferred outside long lines', () {
      for (final shape in core.forwardAndBackFormations) {
        if (shape == 'longLines') continue;
        _expectDeferred('forward_and_back', {
          'formation': shape,
          'goBack': false,
        }, 'goBack');
      }
    });
  });

  group('petronella', () {
    test('moves the ring as the circle of its direction and places does', () {
      for (final direction in CircleDirection.values) {
        for (var places = 1; places <= 5; places++) {
          final petronella = _build('petronella', {
            'direction': direction.key,
            'places': places,
          });
          expect(petronella, Petronella(direction: direction, places: places));
          expect(
            _applyOk(petronella, start),
            _applyOk(Circle(turn: direction, places: places), start),
            reason: '$petronella',
          );
        }
      }
    });

    test('one place to the left is the top row crossing east', () {
      // The reverse of the plain petronella's grid (`docs/taxonomy.md`).
      final from = parseRolesNotation(const [
        'R1-A . . . L1-A',
        'L2-B . . . R2-B',
      ], type: FormationType.dupleImproper);

      expect(
        _applyOk(
          const Petronella(direction: CircleDirection.left),
          from,
        ).toRolesNotation(),
        ['L2-B . . . R1-A', 'R2-B . . . L1-A'],
      );
    });

    test('two places trade a couple sent out as a circle of two does', () {
      List<String> after(Operation ring) {
        final fold = FigureFold();
        var state = startingFormation(FormationType.becketCw, handsFour: 3);
        for (final (index, figure) in [
          const SlideAlongSet(slide: SlideDirection.left),
          ring,
        ].indexed) {
          state = switch (fold.step(
            OperationInvocation(figure),
            state,
            index: index,
          )) {
            Ok(:final value) => value,
            Err(:final error) => fail('$figure refused: ${error.message}'),
          };
        }
        return state.toRolesNotation();
      }

      for (final direction in CircleDirection.values) {
        expect(
          after(Petronella(direction: direction, places: 2)),
          after(Circle(turn: direction, places: 2)),
        );
      }
    });

    test('by a pair, or by part of the ring, is deferred', () {
      _expectDeferred('petronella', const {'twoPerson': true}, 'twoPerson');
      _expectDeferred('petronella', const {'who': 'role2s'}, 'who');
      _expectDeferred('petronella', const {'places': 0}, 'places');
    });
  });

  group('a pass through by one couple', () {
    const onesAcross = PassThrough(dir: Direction.across, who: WhoSet.ones);

    test('trades that couple across the set and leaves the other', () {
      final from = parseRolesNotation(const [
        'R1-A . . . L1-A',
        'L2-B . . . R2-B',
        'R1-C . . . L1-C',
        'L2-D . . . R2-D',
      ], type: FormationType.dupleImproper);

      expect(
        _build('pass_through', const {'who': 'ones', 'where': 'across'}),
        onesAcross,
      );
      expect(_applyOk(onesAcross, from).toRolesNotation(), [
        'L1-A . . . R1-A',
        'L2-B . . . R2-B',
        'L1-C . . . R1-C',
        'L2-D . . . R2-D',
      ]);
      expect(
        _applyOk(
          const PassThrough(dir: Direction.across, who: WhoSet.twos),
          from,
        ).toRolesNotation(),
        [
          'R1-A . . . L1-A',
          'R2-B . . . L2-B',
          'R1-C . . . L1-C',
          'R2-D . . . L2-D',
        ],
      );
    });

    test('is refused where that couple stands on one side of the set', () {
      final becket = startingFormation(FormationType.becketCw, handsFour: 2);
      final error = onesAcross.apply(becket).errorOrNull;

      expect(error?.kind, ErrorKind.notAdjacent, reason: '$error');
    });

    test('warns only of the facing of the couple who pass', () {
      Formation facing(CoupleNumber number, Facing way) => start.withUpdates({
        for (final id in start.dancers.keys)
          id: start
              .stateOf(id)
              .copyWith(
                facing: start.stateOf(id).number == number
                    ? way
                    : (start.stateOf(id).col == 0
                          ? Facing.acrossEast
                          : Facing.acrossWest),
              ),
      });

      expect(onesAcross.lint(facing(CoupleNumber.two, Facing.up)), isEmpty);
      expect(
        onesAcross.lint(facing(CoupleNumber.one, Facing.down)),
        hasLength(1),
      );
    });

    test('is deferred by a role, or any way but across', () {
      for (final role in ['role1s', 'role2s']) {
        _expectDeferred('pass_through', {
          'who': role,
          'where': 'across',
        }, 'who');
      }
      for (final who in ['ones', 'twos']) {
        _expectDeferred('pass_through', {'who': who}, 'where');
        _expectDeferred('pass_through', {
          'who': who,
          'where': 'leftDiagonal',
        }, 'where');
      }
      expect(
        const PassThrough(who: WhoSet.ones).apply(start).errorOrNull?.kind,
        ErrorKind.unsupportedParam,
      );
    });
  });
}
