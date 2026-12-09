import 'dart:convert';

import 'package:compendium_core/compendium_core.dart' as core;
import 'package:compendium_rubric/compendium_rubric.dart';
import 'package:test/test.dart';

/// The Celtic knot (`docs/fundamentals.md` §8.5.18), from Hudson's grids on
/// the Wave Turns sheet for Knit the Knot (Caller's Box 18652, a right
/// shoulder) and Winter in the Highlands (20241, a left shoulder), with the
/// couples renamed to fit two bands. The moves are the agent's reading of
/// his grids.

Formation _set(List<String> rows, {Set<int> outRows = const {}}) {
  final parsed = parseRolesNotation(rows, type: FormationType.becketCw);
  return parsed.withUpdates({
    for (final entry in parsed.dancers.entries)
      entry.key: entry.value.copyWith(
        facing: entry.value.col == 0 ? Facing.acrossEast : Facing.acrossWest,
        waitingOut: outRows.contains(entry.value.row),
      ),
  });
}

/// [formation] reflected east to west: every dancer to the mirror column,
/// facing the mirror way.
Formation _mirror(Formation formation) => formation.withUpdates({
  for (final entry in formation.dancers.entries)
    entry.key: entry.value.copyWith(
      position: Position(entry.value.row, kColumnCount - 1 - entry.value.col),
      facing: switch (entry.value.facing) {
        Facing.acrossEast => Facing.acrossWest,
        Facing.acrossWest => Facing.acrossEast,
        final other => other,
      },
    ),
});

Map<String, Facing> _facings(Formation state) => {
  for (final entry in state.dancers.entries) '${entry.key}': entry.value.facing,
};

Formation _ok(Operation op, Formation input) {
  final result = op.apply(input);
  expect(result, isA<Ok<Formation, OpError>>(), reason: '$op: $result');
  return (result as Ok<Formation, OpError>).value;
}

Facing _facing(Formation state, String id) => state.dancers.entries
    .firstWhere((entry) => '${entry.key}' == id)
    .value
    .facing;

/// Knit the Knot after its right and left throughs, its bands B over A and
/// D over C here.
final _knit = _set(const [
  'L2-B . . . R1-A',
  'R2-B . . . L1-A',
  'L2-D . . . R1-C',
  'R2-D . . . L1-C',
]);

const _robinsQuarter = Meanwhile([
  ShoulderRound(who: WhoSet.role2s, shoulder: Hand.right, turn: 0.75),
  Orbit(who: WhoSet.role1s, turn: SpinDirection.counterclockwise, amount: 0.25),
]);

const _larksQuarter = Meanwhile([
  ShoulderRound(who: WhoSet.role1s, shoulder: Hand.right, turn: 0.75),
  Orbit(who: WhoSet.role2s, turn: SpinDirection.counterclockwise, amount: 0.25),
]);

const _pass = PassBy(who: WhoSet.partners, shoulder: Hand.left);

Future<DanceRun> _run(Map<String, Object?> record) async {
  final adapter = core.CallersBoxAdapter();
  final records = await adapter.discover(
    core.ImportRequest(payload: jsonEncode(record)),
  );
  return runCoreDance(adapter.parse(await adapter.fetch(records.single)));
}

final _knitTheKnot = {
  'ID': '18652',
  'Name': 'Knit the Knot',
  'Permission': 'full',
  'FormationBase': 'Duple Minor - Becket',
  'FormationDetail': '',
  'Progression': 'Double',
  'Direction': 'CW',
  'phrases': [
    {
      'name': 'A1',
      'figures': [
        '(8) In long lines, go forward and back',
        '(8) Circle left 1',
      ],
    },
    {
      'name': 'A2',
      'figures': [
        '(8) On left diagonal, right and left through with partner',
        '(8) Right and left through with partner',
      ],
    },
    {
      'name': 'B1',
      'figures': [
        '(16) Celtic knot:',
        '     (4) Women right shoulder round 3/4 || Men orbit '
            'counterclockwise 1/4',
        '     (2) Partner pass left',
        '     (4) Men right shoulder round 3/4 || Women orbit '
            'counterclockwise 1/4',
        '     (2) Partner pass left',
        '     (4) Women right shoulder round 3/4 || Men orbit '
            'counterclockwise 1/4',
      ],
    },
    {
      'name': 'B2',
      'figures': [
        '(8) Celtic knot (continued):',
        '     (2) Partner pass left',
        '     (4) Men right shoulder round 3/4 || Women orbit '
            'counterclockwise 1/4',
        '     (2) Partner pass left',
        '(8) Partner do-si-do',
      ],
    },
    {
      'name': 'C1',
      'figures': ['(4) Partner balance', '(12) Partner swing'],
    },
  ],
};

final _winterInTheHighlands = {
  'ID': '20241',
  'Name': 'Winter in the Highlands',
  'Permission': 'full',
  'FormationBase': 'Duple Minor - Becket',
  'FormationDetail': '',
  'Progression': 'Single',
  'Direction': 'CCW',
  'phrases': [
    {
      'name': 'A1',
      'figures': [
        '(8) Ladies chain to neighbor',
        '(4) Pass the ocean',
        '(4) Balance wave of four (NR,WL)',
      ],
    },
    {
      'name': 'A2',
      'figures': [
        '(4) Walk forward to N2',
        '(12) Celtic knot 1/2 [with N2]:',
        '     (2) N2 neighbor pass right',
        '     (4) Men left shoulder round 3/4 || Women orbit clockwise 1/4',
        '     (2) N2 neighbor pass right',
        '     (4) Women left shoulder round 3/4 || Men orbit clockwise 1/4',
      ],
    },
    {
      'name': 'B1',
      'figures': ['(4) N2 neighbor balance', '(12) N2 neighbor swing'],
    },
    {
      'name': 'B2',
      'figures': ['(6) Circle left 3/4 [with N2]', '(10) Partner swing'],
    },
  ],
};

void main() {
  group('a Celtic knot with the right shoulder, as Hudson drew Knit the '
      'Knot', () {
    Formation down() => _ok(_robinsQuarter, _knit);

    test('the first quarter leaves each couple in its own row of the line '
        'down the set, the turners in c2 facing their partners', () {
      final down = _ok(_robinsQuarter, _knit);
      expect(down.toRolesNotation(), const [
        '. . R1-A L1-A .',
        '. L2-B R2-B . .',
        '. . R1-C L1-C .',
        '. L2-D R2-D . .',
      ]);
      expect(_facing(down, 'R-A'), Facing.acrossEast);
      expect(_facing(down, 'L-A'), Facing.acrossWest);
      expect(_facing(down, 'L-B'), Facing.acrossEast);
      expect(_facing(down, 'R-B'), Facing.acrossWest);
      expect(standsInCelticKnot(down), isTrue);
    });

    test('partners pass by, trading cells and keeping their facing', () {
      final passed = _ok(_pass, down());
      expect(passed.toRolesNotation(), const [
        '. . L1-A R1-A .',
        '. R2-B L2-B . .',
        '. . L1-C R1-C .',
        '. R2-D L2-D . .',
      ]);
      expect(_facing(passed, 'L-A'), Facing.acrossWest);
      expect(_facing(passed, 'R-A'), Facing.acrossEast);
    });

    test(
      'the second quarter turns the line across the set, mirrored from '
      'the left shoulder\'s (Hudson\'s ruling), and the third back down it',
      () {
        final across = _ok(_larksQuarter, _ok(_pass, down()));
        expect(across.toRolesNotation(), const [
          'R1-A . . L2-B .',
          '. L1-A . . R2-B',
          'R1-C . . L2-D .',
          '. L1-C . . R2-D',
        ]);
        expect(_facing(across, 'R-A'), Facing.acrossEast);
        expect(_facing(across, 'L-A'), Facing.acrossWest);
        final passed = _ok(_pass, across);
        expect(passed.toRolesNotation(), const [
          'L1-A . . R2-B .',
          '. R1-A . . L2-B',
          'L1-C . . R2-D .',
          '. R1-C . . L2-D',
        ]);
        expect(_ok(_robinsQuarter, passed).toRolesNotation(), const [
          '. . R2-B L2-B .',
          '. L1-A R1-A . .',
          '. . R2-D L2-D .',
          '. L1-C R1-C . .',
        ]);
      },
    );

    test('every step of the whole knot is the mirror image of the same knot '
        'danced with the left shoulder', () {
      Meanwhile left(Meanwhile quarter) {
        final round = quarter.figures.whereType<ShoulderRound>().single;
        final orbit = quarter.figures.whereType<Orbit>().single;
        return Meanwhile([
          ShoulderRound(who: round.who, shoulder: Hand.left, turn: round.turn),
          Orbit(
            who: orbit.who,
            turn: SpinDirection.clockwise,
            amount: orbit.amount,
          ),
        ]);
      }

      // Winter in the Highlands' sides, the end couples out: a left knot
      // with nobody out is read as the long wave down the centre.
      final sides = _set(
        const [
          'R2-A . . . L2-A',
          'L1-C . . . R1-C',
          'R2-B . . . L2-B',
          'L1-D . . . R1-D',
        ],
        outRows: {0, 3},
      );
      Formation pass(Formation state) {
        for (final who in const [WhoSet.partners, WhoSet.neighbors]) {
          if (PassBy(who: who).apply(state) case Ok(:final value)) {
            return value;
          }
        }
        fail('no pass by: ${state.toRolesNotation()}');
      }

      var right = sides;
      var mirrored = _mirror(sides);
      for (final quarter in const [
        _robinsQuarter,
        _larksQuarter,
        _robinsQuarter,
        _larksQuarter,
      ]) {
        right = pass(_ok(quarter, right));
        mirrored = pass(_ok(left(quarter), mirrored));
        expect(
          _mirror(right).toRolesNotation(),
          mirrored.toRolesNotation(),
          reason: 'after $quarter',
        );
        expect(
          _facings(_mirror(right)),
          _facings(mirrored),
          reason: '$quarter',
        );
      }
      // A whole knot brings everyone round to where they began.
      expect(
        settleCelticKnot(right)!.toRolesNotation(),
        sides.toRolesNotation(),
      );
      expect(
        settleCelticKnot(mirrored)!.toRolesNotation(),
        _mirror(sides).toRolesNotation(),
      );
    });

    test('after the whole knot, partners swing on the sides they began on: '
        'the knot turns them a whole way round', () {
      var state = _knit;
      for (final op in const [
        _robinsQuarter,
        _pass,
        _larksQuarter,
        _pass,
        _robinsQuarter,
        _pass,
        _larksQuarter,
        _pass,
        Swing(who: WhoSet.partners),
      ]) {
        state = _ok(op, state);
      }
      expect(state.toRolesNotation(), _knit.toRolesNotation());
    });

    test(
      'a figure other than a pass by is refused in the line down the set',
      () {
        for (final op in const [
          Swing(who: WhoSet.partners),
          Meanwhile([Swing(who: WhoSet.partners)]),
        ]) {
          final result = op.apply(down());
          expect(
            result,
            isA<Err<Formation, OpError>>(),
            reason: '$op: $result',
          );
          expect('$result', contains('Celtic knot'), reason: '$op: $result');
        }
      },
    );

    test('a pass by of pairs that do not face each other in the line is '
        'refused', () {
      final passed = _ok(_pass, down());
      final result = _pass.apply(passed);
      expect(result, isA<Err<Formation, OpError>>(), reason: '$result');
    });

    test('a quarter whose orbit goes the same way round as the turners is '
        'not read as the knot', () {
      expect(celticKnotQuarter(_knit, _robinsQuarter.figures), isNotNull);
      expect(
        celticKnotQuarter(_knit, const [
          ShoulderRound(who: WhoSet.role2s, shoulder: Hand.right, turn: 0.75),
          Orbit(
            who: WhoSet.role1s,
            turn: SpinDirection.clockwise,
            amount: 0.25,
          ),
        ]),
        isNull,
      );
    });

    test('a dance that ends in a knot line is deferred', () async {
      final phrases = [
        for (final phrase in _knitTheKnot['phrases']! as List)
          phrase as Map<String, Object?>,
      ];
      final run = await _run({
        ..._knitTheKnot,
        'phrases': [
          ...phrases.take(2),
          {
            'name': 'B1',
            'figures': [
              '(16) Women right shoulder round 3/4 || Men orbit '
                  'counterclockwise 1/4',
            ],
          },
        ],
      });
      expect(run.outcome, isNot(DanceOutcome.compiled));
      expect(run.detail, contains('Celtic knot'));
    });

    test('Knit the Knot compiles', () async {
      final run = await _run(_knitTheKnot);
      expect(run.outcome, DanceOutcome.compiled, reason: '${run.detail}');
    });
  });

  group('a Celtic knot with the left shoulder, as Hudson drew Winter in the '
      'Highlands', () {
    // After its walk forward to N2: one band, the end couples out.
    final sides = _set(
      const [
        'R2-A . . . L2-A',
        'L1-C . . . R1-C',
        'R2-B . . . L2-B',
        'L1-D . . . R1-D',
      ],
      outRows: {0, 3},
    );
    const larksQuarter = Meanwhile([
      ShoulderRound(who: WhoSet.role1s, shoulder: Hand.left, turn: 0.75),
      Orbit(who: WhoSet.role2s, turn: SpinDirection.clockwise, amount: 0.25),
    ]);
    const robinsQuarter = Meanwhile([
      ShoulderRound(who: WhoSet.role2s, shoulder: Hand.left, turn: 0.75),
      Orbit(who: WhoSet.role1s, turn: SpinDirection.clockwise, amount: 0.25),
    ]);
    const passRight = PassBy(who: WhoSet.neighbors);

    test('the end couples wait while the band knots: down the set, then '
        'across it', () {
      final down = _ok(larksQuarter, sides);
      expect(down.toRolesNotation(), const [
        'R2-A . . . L2-A',
        '. R2-B L1-C . .',
        '. . L2-B R1-C .',
        'L1-D . . . R1-D',
      ]);
      final across = _ok(robinsQuarter, _ok(passRight, down));
      expect(across.toRolesNotation(), const [
        'R2-A . . . L2-A',
        '. R1-C . . L1-C',
        'L2-B . . R2-B .',
        'L1-D . . . R1-D',
      ]);
      // Drawn as danced for a left shoulder: each half settles on its side.
      final swung = _ok(const Swing(who: WhoSet.neighbors), across);
      expect(swung.toRolesNotation(), const [
        'R2-A . . . L2-A',
        'L2-B . . . R2-B',
        'R1-C . . . L1-C',
        'L1-D . . . R1-D',
      ]);
    });

    test('with the end couples out, a pass by is only of the line\'s facing '
        'pairs: it is not retried one band phase over, where the line is not '
        'read', () {
      final down = _ok(larksQuarter, sides);
      for (final who in const [WhoSet.partners, WhoSet.shadows]) {
        final result = PassBy(who: who).apply(down);
        expect(result, isA<Err<Formation, OpError>>(), reason: '$who: $result');
      }
      final back = _ok(passRight, down);
      final result = const PassBy(who: WhoSet.partners).apply(back);
      expect(result, isA<Err<Formation, OpError>>(), reason: '$result');
      expect(
        _ok(const PassBy(who: WhoSet.nextNeighbors), down).toRolesNotation(),
        _ok(passRight, down).toRolesNotation(),
      );
    });

    test('Winter in the Highlands compiles', () async {
      final run = await _run(_winterInTheHighlands);
      expect(run.outcome, DanceOutcome.compiled, reason: '${run.detail}');
    });
  });

  test('the long wave down the centre is not read as the knot', () {
    final wave = _ok(
      const Allemande(who: WhoSet.partners, hand: Hand.right, turn: 0.75),
      parseRolesNotation(const [
        'R1-A . . . L1-A',
        'L2-B . . . R2-B',
        'R1-C . . . L1-C',
        'L2-D . . . R2-D',
      ], type: FormationType.becketCw),
    );
    expect(standsInWaveLine(wave), isTrue);
    expect(standsInCelticKnot(wave), isFalse);
  });
}
