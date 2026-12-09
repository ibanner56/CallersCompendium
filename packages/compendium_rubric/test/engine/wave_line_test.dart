import 'dart:convert';

import 'package:compendium_core/compendium_core.dart' as core;
import 'package:compendium_rubric/compendium_rubric.dart';
import 'package:test/test.dart';

/// The long wave down the centre that pairs standing across each row leave
/// when they turn an odd number of quarters (`docs/fundamentals.md`
/// §8.5.17), from Hudson's grids on the Wave Turns sheet for Pinehurst Road
/// (Caller's Box 14037), and a single pair's shoulder round three quarters
/// into the centre column, from his grid for For Brinda (15221). Reading the
/// order along the line from the rotation is the agent's call.

Formation _set(List<String> rows) =>
    parseRolesNotation(rows, type: FormationType.becketCw);

Formation _ok(Operation op, Formation input) {
  final result = op.apply(input);
  expect(result, isA<Ok<Formation, OpError>>(), reason: '$op: $result');
  return (result as Ok<Formation, OpError>).value;
}

Map<String, Facing> _facings(Formation state) => {
  for (final entry in state.dancers.entries) '${entry.key}': entry.value.facing,
};

/// Pinehurst Road after its star right ¾: partners across each row.
final _across = _set(const [
  'R1-A . . . L1-A',
  'L2-B . . . R2-B',
  'R1-C . . . L1-C',
  'L2-D . . . R2-D',
]);

const _partnersRight = Allemande(
  who: WhoSet.partners,
  hand: Hand.right,
  turn: 0.75,
);

const _robinsTradeLarksOrbit = Meanwhile([
  Allemande(who: WhoSet.role2s, hand: Hand.left, turn: 1.5),
  Orbit(who: WhoSet.role1s, turn: SpinDirection.clockwise, amount: 0.5),
]);

final _pinehurstRoad = {
  'ID': '14037',
  'Name': 'Pinehurst Road',
  'Permission': 'full',
  'FormationBase': 'Duple Minor - Improper',
  'FormationDetail': '',
  'Progression': 'Single',
  'phrases': [
    {
      'name': 'A1',
      'figures': [
        '(4) Men allemande left 1',
        '(4) Neighbor balance',
        '(8) Neighbor swing',
      ],
    },
    {
      'name': 'A2',
      'figures': ['(6) Circle left 3/4', '(10) Partner swing'],
    },
    {
      'name': 'B1',
      'figures': [
        '(8) In long lines, go forward and back',
        '(8) Star right 3/4',
      ],
    },
    {
      'name': 'B2',
      'figures': [
        '(4) Partner allemande right 3/4',
        '(8) Women allemande left 1 & 1/2 || Men orbit clockwise 1/2',
        '(4) Partner allemande right 3/4',
      ],
    },
  ],
};

final _forBrinda = {
  'ID': '15221',
  'Name': 'For Brinda',
  'Permission': 'full',
  'FormationBase': 'Duple Minor - Improper',
  'FormationDetail': '',
  'Progression': 'Single',
  'phrases': [
    {
      'name': 'A1',
      'figures': ['(4) Neighbor balance', '(12) Neighbor swing'],
    },
    {
      'name': 'A2',
      'figures': [
        '(4) Women right shoulder round 3/4 || Men shift right',
        '(12) Shadow swing',
      ],
    },
    {
      'name': 'B1',
      'figures': ['(16) Partner swing'],
    },
    {
      'name': 'B2',
      'figures': [
        '(8) In long lines, go forward and back',
        '(8) Ladies chain to neighbor',
      ],
    },
  ],
};

/// [state] with each dancer of [facings] turned to face that way.
Formation _faced(Formation state, Map<String, Facing> facings) =>
    state.withUpdates({
      for (final entry in state.dancers.entries)
        if (facings['${entry.key}'] case final facing?)
          entry.key: entry.value.copyWith(facing: facing),
    });

/// Spin Your Top after its partner allemande ½, as Hudson drew it: the
/// short waves the neighbours' do-si-do 1¼ formed, robins in their centres.
final _spinYourTopWaves = _faced(
  _set(const [
    '. R1-A . . L2-B',
    'L1-A . . R2-B .',
    '. R1-C . . L2-D',
    'L1-C . . R2-D .',
  ]),
  {
    for (final c in 'ABCD'.split('')) ...{
      'R-$c': 'AC'.contains(c) ? Facing.down : Facing.up,
      'L-$c': 'AC'.contains(c) ? Facing.up : Facing.down,
    },
  },
);

const _robinsLeftLarksOrbit = Meanwhile([
  Allemande(who: WhoSet.role2s, hand: Hand.left, turn: 0.75),
  Orbit(who: WhoSet.role1s, turn: SpinDirection.clockwise, amount: 0.25),
]);

final _spinYourTop = {
  'ID': '483',
  'Name': 'Spin Your Top',
  'Permission': 'full',
  'FormationBase': 'Duple Minor - Improper',
  'FormationDetail': '',
  'Progression': 'Single',
  'phrases': [
    {
      'name': 'A1',
      'figures': [
        '(8) Neighbor do-si-do 1 & 1/4; form wave of four',
        '(4) Balance wave of four (NR,WL)',
        '(2) Neighbor allemande right 1/2',
        '(2) Men allemande left 1/2',
      ],
    },
    {
      'name': 'A2',
      'figures': [
        '(4) Balance wave of four (PR,ML)',
        '(6) Spin the top:',
        '     (2) Partner allemande right 1/2',
        '     (4) Women allemande left 3/4 || Men orbit clockwise 1/4',
        '(6) Right and left through with neighbor',
      ],
    },
    {
      'name': 'B1',
      'figures': ['(2) Women pass right', '(14) Partner swing'],
    },
    {
      'name': 'B2',
      'figures': [
        '(8) In long lines, go forward and back',
        '(6) Circle left 3/4',
        '(2) Pass through along (NR)',
      ],
    },
  ],
};

/// New Be Do Be Do after its slide right, the larks sliding two places, as
/// Hudson drew it: the larks in the centres of the short waves.
final _newBeDoWaves = _faced(
  _set(const [
    'R2-B L2-B . . .',
    '. . . L1-A R1-A',
    'R2-D L2-D . . .',
    '. . . L1-C R1-C',
  ]),
  {
    for (final c in 'ABCD'.split('')) ...{
      'R-$c': 'AC'.contains(c) ? Facing.up : Facing.down,
      'L-$c': 'AC'.contains(c) ? Facing.up : Facing.down,
    },
  },
);

const _larksLeftRobinsOrbit = Meanwhile([
  Allemande(who: WhoSet.role1s, hand: Hand.left, turn: 0.75),
  Orbit(who: WhoSet.role2s, turn: SpinDirection.clockwise, amount: 0.25),
]);

final _newBeDoBeDo = {
  'ID': '12358',
  'Name': 'New Be Do Be Do',
  'Permission': 'full',
  'FormationBase': 'Duple Minor - Improper',
  'FormationDetail': '',
  'Progression': 'Single',
  'phrases': [
    {
      'name': 'A1',
      'figures': ['(4) Neighbor balance', '(12) Neighbor swing'],
    },
    {
      'name': 'A2',
      'figures': [
        '(4) Pass the ocean',
        '(4) Balance wave of four (NR,WL)',
        '(4) Slide right, men slide two places (W past N, M past (N;M))',
        '(4) Men allemande left 3/4 || Women orbit clockwise 1/4',
      ],
    },
    {
      'name': 'B1',
      'figures': [
        '(4) Men allemande left 3/4 || Women orbit clockwise 1/4',
        '(12) Partner swing',
      ],
    },
    {
      'name': 'B2',
      'figures': [
        '(8) Circle left 3/4',
        '(4) Balance ring',
        '(4) Partner California twirl',
      ],
    },
  ],
};

Future<DanceRun> _run(Map<String, Object?> record) async {
  final adapter = core.CallersBoxAdapter();
  final records = await adapter.discover(
    core.ImportRequest(payload: jsonEncode(record)),
  );
  return runCoreDance(adapter.parse(await adapter.fetch(records.single)));
}

void main() {
  group('the long wave down the centre', () {
    test('partners across each row turning ¾ go into it as Hudson drew '
        'Pinehurst Road', () {
      final line = _ok(_partnersRight, _across);
      expect(line.toRolesNotation(), const [
        '. L1-A R1-A . .',
        '. . R2-B L2-B .',
        '. L1-C R1-C . .',
        '. . R2-D L2-D .',
      ]);
      expect(_facings(line), {
        'L-A': Facing.acrossEast,
        'R-A': Facing.acrossWest,
        'R-B': Facing.acrossEast,
        'L-B': Facing.acrossWest,
        'L-C': Facing.acrossEast,
        'R-C': Facing.acrossWest,
        'R-D': Facing.acrossEast,
        'L-D': Facing.acrossWest,
      });
    });

    test('a left hand puts the other dancer of each row nearer the top', () {
      final line = _ok(
        const Allemande(who: WhoSet.partners, hand: Hand.left, turn: 0.75),
        _across,
      );
      expect(line.toRolesNotation(), const [
        '. R1-A L1-A . .',
        '. . L2-B R2-B .',
        '. R1-C L1-C . .',
        '. . L2-D R2-D .',
      ]);
      expect(
        line.stateOf(line.dancersInRow(0).first).facing,
        Facing.acrossWest,
      );
    });

    test('the middle role turning 1½ while the ends orbit ½ trades the '
        "band's rows, as Hudson drew it", () {
      final traded = _ok(_robinsTradeLarksOrbit, _ok(_partnersRight, _across));
      expect(traded.toRolesNotation(), const [
        '. L2-B R2-B . .',
        '. . R1-A L1-A .',
        '. L2-D R2-D . .',
        '. . R1-C L1-C .',
      ]);
      expect(_facings(traded)['L-B'], Facing.acrossEast);
      expect(_facings(traded)['R-B'], Facing.acrossWest);
    });

    test('the trade is refused when the role in the middle is not the one '
        'turning', () {
      final line = _ok(_partnersRight, _across);
      final result = const Meanwhile([
        Allemande(who: WhoSet.role1s, hand: Hand.left, turn: 1.5),
        Orbit(who: WhoSet.role2s, turn: SpinDirection.clockwise, amount: 0.5),
      ]).apply(line);
      expect(result, isA<Err<Formation, OpError>>(), reason: '$result');
    });

    test('partners turning ¾ come out across their own rows', () {
      final out = _ok(
        _partnersRight,
        _ok(_robinsTradeLarksOrbit, _ok(_partnersRight, _across)),
      );
      // Rows 1 and 2 are Hudson's; the end rows change over at the
      // progression, which the fold does, not the figure.
      expect(out.toRolesNotation(), const [
        'L2-B . . . R2-B',
        'R1-A . . . L1-A',
        'L2-D . . . R2-D',
        'R1-C . . . L1-C',
      ]);
      expect(_facings(out)['R-A'], Facing.acrossEast);
      expect(_facings(out)['L-A'], Facing.acrossWest);
    });

    test('every other figure is refused while the set stands in it', () {
      final line = _ok(_partnersRight, _across);
      expect(standsInWaveLine(line), isTrue);
      for (final op in const [
        Swing(who: WhoSet.partners),
        Allemande(who: WhoSet.partners, hand: Hand.left, turn: 0.75),
        Meanwhile([Swing(who: WhoSet.partners)]),
      ]) {
        final result = op.apply(line);
        expect(result, isA<Err<Formation, OpError>>(), reason: '$op: $result');
        expect(
          '$result',
          contains('long line down the centre'),
          reason: '$op refused for another reason',
        );
      }
    });

    test('flagged as the progression, the entry is refused: the change-over '
        'would re-band the set under the wave', () {
      final result = const OperationInvocation(
        _partnersRight,
        progression: true,
      ).apply(_across);
      expect(result, isA<Err<Formation, OpError>>(), reason: '$result');
      expect('$result', contains('as the progression into the long wave'));
    });

    test(
      'Pinehurst Road compiles, progressing on its last allemande',
      () async {
        final run = await _run(_pinehurstRoad);
        expect(run.outcome, DanceOutcome.compiled, reason: '${run.detail}');
        expect(
          run.warnings
              .where(
                (warning) => warning.kind == WarningKind.assumedProgression,
              )
              .map((warning) => warning.opIndex),
          [8],
        );
      },
    );
  });

  group("one role's allemande ¾ while the other orbits ¼", () {
    test('turns each hands four from its short waves into the long wave, '
        'as Hudson drew Spin Your Top', () {
      final line = _ok(_robinsLeftLarksOrbit, _spinYourTopWaves);
      expect(line.toRolesNotation(), const [
        '. L1-A R1-A . .',
        '. . R2-B L2-B .',
        '. L1-C R1-C . .',
        '. . R2-D L2-D .',
      ]);
      expect(standsInWaveLine(line), isTrue);
      expect(_facings(line)['L-A'], Facing.acrossEast);
      expect(_facings(line)['R-A'], Facing.acrossWest);
      expect(_facings(line)['R-B'], Facing.acrossEast);
      expect(_facings(line)['L-B'], Facing.acrossWest);
    });

    test('an orbit the same way round as the allemande is not read so', () {
      final result = const Meanwhile([
        Allemande(who: WhoSet.role2s, hand: Hand.left, turn: 0.75),
        Orbit(
          who: WhoSet.role1s,
          turn: SpinDirection.counterclockwise,
          amount: 0.25,
        ),
      ]).apply(_spinYourTopWaves);
      expect(result, isA<Err<Formation, OpError>>(), reason: '$result');
    });

    test('a right and left through out of the wave trades the rows onto '
        'the sides, as Hudson drew it', () {
      final out = _ok(
        const RightLeftThrough(),
        _ok(_robinsLeftLarksOrbit, _spinYourTopWaves),
      );
      expect(out.toRolesNotation(), const [
        'L2-B . . . R2-B',
        'R1-A . . . L1-A',
        'L2-D . . . R2-D',
        'R1-C . . . L1-C',
      ]);
      expect(_facings(out)['L-B'], Facing.acrossEast);
      expect(_facings(out)['R-B'], Facing.acrossWest);
      expect(_facings(out)['R-A'], Facing.acrossEast);
      expect(_facings(out)['L-A'], Facing.acrossWest);
    });

    test('a right and left through is refused from a wave whose rows hold '
        'left hands', () {
      final line = _ok(
        const Allemande(who: WhoSet.partners, hand: Hand.left, turn: 0.75),
        _across,
      );
      final result = const RightLeftThrough().apply(line);
      expect(result, isA<Err<Formation, OpError>>(), reason: '$result');
      expect('$result', contains('long line down the centre'));
    });

    test('an allemande with the other hand than the centres hold is not '
        'read so', () {
      final result = const Meanwhile([
        Allemande(who: WhoSet.role2s, hand: Hand.right, turn: 0.75),
        Orbit(
          who: WhoSet.role1s,
          turn: SpinDirection.counterclockwise,
          amount: 0.25,
        ),
      ]).apply(_spinYourTopWaves);
      expect(result, isA<Err<Formation, OpError>>(), reason: '$result');
    });

    test('turners that would land level, side by side across the set, are '
        'not read so', () {
      final level = _faced(
        _set(const [
          '. . R1-A . L2-B',
          'L1-A . R2-B . .',
          '. . R1-C . L2-D',
          'L1-C . R2-D . .',
        ]),
        {
          for (final c in 'ABCD'.split('')) ...{
            'R-$c': 'AC'.contains(c) ? Facing.down : Facing.up,
            'L-$c': 'AC'.contains(c) ? Facing.up : Facing.down,
          },
        },
      );
      final result = _robinsLeftLarksOrbit.apply(level);
      expect(result, isA<Err<Formation, OpError>>(), reason: '$result');
    });

    test('turners facing the same way, a two-faced line, are not read so', () {
      final twoFaced = _faced(_spinYourTopWaves, {
        for (final c in 'ABCD'.split('')) ...{
          'R-$c': Facing.down,
          'L-$c': Facing.up,
        },
      });
      final result = _robinsLeftLarksOrbit.apply(twoFaced);
      expect(result, isA<Err<Formation, OpError>>(), reason: '$result');
    });

    test('the right hand is the same move turned the other way: the rows '
        'then hold left hands', () {
      final mirrored = _faced(
        _set(const [
          'L2-B . . R1-A .',
          '. R2-B . . L1-A',
          'L2-D . . R1-C .',
          '. R2-D . . L1-C',
        ]),
        {
          for (final c in 'ABCD'.split('')) ...{
            'R-$c': 'AC'.contains(c) ? Facing.down : Facing.up,
            'L-$c': 'AC'.contains(c) ? Facing.up : Facing.down,
          },
        },
      );
      final line = _ok(
        const Meanwhile([
          Allemande(who: WhoSet.role2s, hand: Hand.right, turn: 0.75),
          Orbit(
            who: WhoSet.role1s,
            turn: SpinDirection.counterclockwise,
            amount: 0.25,
          ),
        ]),
        mirrored,
      );
      expect(standsInWaveLine(line), isTrue);
      expect(
        line.stateOf(line.dancersInRow(0).first).facing,
        Facing.acrossWest,
      );
      final result = const RightLeftThrough().apply(line);
      expect(result, isA<Err<Formation, OpError>>(), reason: '$result');
    });

    test('a right and left through is danced the same from the wave a '
        'partner allemande ¾ leaves', () {
      final out = _ok(const RightLeftThrough(), _ok(_partnersRight, _across));
      expect(out.toRolesNotation(), const [
        'L2-B . . . R2-B',
        'R1-A . . . L1-A',
        'L2-D . . . R2-D',
        'R1-C . . . L1-C',
      ]);
    });

    test('orbiters face the way they walked, however they started: New Be '
        'Do Be Do, as Hudson drew it', () {
      final line = _ok(_larksLeftRobinsOrbit, _newBeDoWaves);
      expect(line.toRolesNotation(), const [
        '. R2-B L2-B . .',
        '. . L1-A R1-A .',
        '. R2-D L2-D . .',
        '. . L1-C R1-C .',
      ]);
      expect(_facings(line)['R-B'], Facing.acrossEast);
      expect(_facings(line)['L-B'], Facing.acrossWest);
      expect(_facings(line)['L-A'], Facing.acrossEast);
      expect(_facings(line)['R-A'], Facing.acrossWest);
    });

    test('danced again from the wave, it turns each hands four back out, '
        'the turners facing their orbiters, as Hudson drew it', () {
      final out = _ok(
        _larksLeftRobinsOrbit,
        _ok(_larksLeftRobinsOrbit, _newBeDoWaves),
      );
      expect(out.toRolesNotation(), const [
        'R1-A L1-A . . .',
        '. . . L2-B R2-B',
        'R1-C L1-C . . .',
        '. . . L2-D R2-D',
      ]);
      expect(_facings(out)['R-A'], Facing.up);
      expect(_facings(out)['L-A'], Facing.acrossWest);
      expect(_facings(out)['L-B'], Facing.acrossEast);
      expect(_facings(out)['R-B'], Facing.down);
    });

    test('the right hand is the same exit turned the other way', () {
      final line = _faced(_set(const ['. L1-A R1-A . .', '. . R2-B L2-B .']), {
        'L-A': Facing.acrossWest,
        'R-A': Facing.acrossEast,
        'R-B': Facing.acrossWest,
        'L-B': Facing.acrossEast,
      });
      expect(standsInWaveLine(line), isTrue);
      final out = _ok(
        const Meanwhile([
          Allemande(who: WhoSet.role2s, hand: Hand.right, turn: 0.75),
          Orbit(
            who: WhoSet.role1s,
            turn: SpinDirection.counterclockwise,
            amount: 0.25,
          ),
        ]),
        line,
      );
      // Counterclockwise, the robins come out across the band from where
      // a left hand takes them, each lark beside the robin next to them.
      expect(out.toRolesNotation(), const [
        '. . . R2-B L2-B',
        'L1-A R1-A . . .',
      ]);
      // Counterclockwise, the orbiters walk down the west side and up the
      // east one.
      expect(_facings(out)['L-A'], Facing.down);
      expect(_facings(out)['R-A'], Facing.acrossWest);
      expect(_facings(out)['R-B'], Facing.acrossEast);
      expect(_facings(out)['L-B'], Facing.up);
    });

    test('the exit is refused when the turners face the same way', () {
      final line = _ok(_larksLeftRobinsOrbit, _newBeDoWaves);
      final askew = _faced(line, {'L-A': Facing.acrossWest});
      expect(standsInWaveLine(askew), isFalse);
      final bothWest = _faced(line, {
        'L-A': Facing.acrossWest,
        'R-A': Facing.acrossEast,
      });
      expect(standsInWaveLine(bothWest), isTrue);
      final result = _larksLeftRobinsOrbit.apply(bothWest);
      expect(result, isA<Err<Formation, OpError>>(), reason: '$result');
    });

    test('the entry is refused when the orbiters start facing across', () {
      final across = _faced(_newBeDoWaves, {
        for (final c in 'ABCD'.split(''))
          'R-$c': 'AC'.contains(c) ? Facing.acrossEast : Facing.acrossWest,
      });
      final result = _larksLeftRobinsOrbit.apply(across);
      expect(result, isA<Err<Formation, OpError>>(), reason: '$result');
    });

    test('the exit is refused when the role in the middle is not the one '
        'turning', () {
      final line = _ok(_larksLeftRobinsOrbit, _newBeDoWaves);
      final result = _robinsLeftLarksOrbit.apply(line);
      expect(result, isA<Err<Formation, OpError>>(), reason: '$result');
    });

    test('New Be Do Be Do compiles', () async {
      final run = await _run(_newBeDoBeDo);
      expect(run.outcome, DanceOutcome.compiled, reason: '${run.detail}');
    });

    test('Spin Your Top compiles', () async {
      final run = await _run(_spinYourTop);
      expect(run.outcome, DanceOutcome.compiled, reason: '${run.detail}');
    });
  });

  group('a shoulder round ¾ of a pair across a band', () {
    // For Brinda after its neighbour swing, everyone facing across.
    final swung = _set(const [
      'L2-B . . . R2-B',
      'R1-A . . . L1-A',
      'L2-D . . . R2-D',
      'R1-C . . . L1-C',
    ]);
    final set = swung.withUpdates({
      for (final entry in swung.dancers.entries)
        entry.key: entry.value.copyWith(
          facing: entry.value.col == 0 ? Facing.acrossEast : Facing.acrossWest,
        ),
    });
    const robinsRound = ShoulderRound(
      who: WhoSet.role2s,
      shoulder: Hand.right,
      turn: 0.75,
    );

    test('while the other role shifts, lands in the centre column, as '
        'Hudson drew For Brinda', () {
      final turned = _ok(
        const Meanwhile([
          robinsRound,
          Shift(who: WhoSet.role1s, direction: 'right'),
        ]),
        set,
      );
      expect(turned.toRolesNotation(), const [
        '. . R2-B . L1-A',
        'L2-B . R1-A . .',
        '. . R2-D . L1-C',
        'L2-D . R1-C . .',
      ]);
    });

    test('a half or whole turn while the other role shifts is not moved '
        'into the centre column', () {
      for (final turn in const [0.5, 1.5]) {
        final result = Meanwhile([
          ShoulderRound(who: WhoSet.role2s, shoulder: Hand.right, turn: turn),
          const Shift(who: WhoSet.role1s, direction: 'right'),
        ]).apply(set);
        if (result case Ok(:final value)) {
          expect(
            [
              for (final row in [0, 1]) value.dancerAt(Position(row, 2)),
            ],
            everyElement(isNull),
            reason: 'turn $turn: ${value.toRolesNotation()}',
          );
        }
      }
    });

    test('on its own is still refused: Hudson drew the pair beside the other '
        'role there (One for Larry)', () {
      final result = robinsRound.apply(set);
      expect(result, isA<Err<Formation, OpError>>(), reason: '$result');
    });

    test('For Brinda compiles', () async {
      final run = await _run(_forBrinda);
      expect(run.outcome, DanceOutcome.compiled, reason: '${run.detail}');
    });
  });
}
