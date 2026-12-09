import 'dart:convert';

import 'package:compendium_core/compendium_core.dart' as core;
import 'package:compendium_rubric/compendium_rubric.dart';
import 'package:compendium_rubric/src/ops/transforms.dart'
    show DancerPair, WaveHoldShape, normalizeWaveOffsets, waveHoldOf;
import 'package:test/test.dart';

/// A diagonal pair's quarter turn from the side lines goes to the corners
/// (`docs/fundamentals.md` §8.5.6), a swing walks a centre dancer forward to
/// the side it faces (§8.5.19), and a Triple dance's diagonal couples trade
/// carries two of its progressions (§10.16), from Hudson's positioning-sheet
/// notes on The Chinese Shoe Breakdown (Caller's Box 1012) and Sail the
/// Breakers (14276), 2026-12-09. How each note is read is the agent's call.

Formation _set(List<String> rows, Map<String, Facing> facing) {
  final set = parseRolesNotation(rows, type: FormationType.dupleImproper);
  return set.withUpdates({
    for (final entry in set.dancers.entries)
      if (facing.containsKey('${entry.key}'))
        entry.key: entry.value.copyWith(facing: facing['${entry.key}']),
  });
}

Formation _ok(Operation op, Formation input) {
  final result = op.apply(input);
  expect(result, isA<Ok<Formation, OpError>>(), reason: '$op: $result');
  return (result as Ok<Formation, OpError>).value;
}

String _at(Formation state, String id) {
  final dancer = state.dancers.entries
      .firstWhere((entry) => '${entry.key}' == id)
      .value;
  return '${dancer.position.row},${dancer.position.col} ${dancer.facing.name}';
}

/// The improper start, neighbours facing along the set.
final _improper = _set(
  const [
    'R1-A . . . L1-A',
    'L2-B . . . R2-B',
    'R1-C . . . L1-C',
    'L2-D . . . R2-D',
  ],
  const {
    'R-A': Facing.down,
    'L-A': Facing.down,
    'L-B': Facing.up,
    'R-B': Facing.up,
    'R-C': Facing.down,
    'L-C': Facing.down,
    'L-D': Facing.up,
    'R-D': Facing.up,
  },
);

Map<String, Object?> _record(
  String id,
  String name,
  String progression,
  List<(String, List<String>)> phrases,
) => {
  'ID': id,
  'Name': name,
  'Permission': 'full',
  'FormationBase': 'Duple Minor - Improper',
  'FormationDetail': '',
  'Progression': progression,
  'phrases': [
    for (final (phrase, figures) in phrases)
      {'name': phrase, 'figures': figures},
  ],
};

Future<DanceRun> _run(Map<String, Object?> record) async {
  final adapter = core.CallersBoxAdapter();
  final records = await adapter.discover(
    core.ImportRequest(payload: jsonEncode(record)),
  );
  return runCoreDance(adapter.parse(await adapter.fetch(records.single)));
}

/// The Chinese Shoe Breakdown (Caller's Box 1012).
final _chineseShoe = _record('1012', 'The Chinese Shoe Breakdown', 'Single', [
  ('A1', ['(8) Hands-across star right 1', '(8) Hands-across star left 1']),
  ('A2', ['(2) Men allemande left 1/4', '(14) Hey (ML;NR;WL;PR;ML;NR;WL)']),
  ('B1', ['(16) Partner swing']),
  (
    'B2',
    ['(8) Right and left through with partner', '(8) Ladies chain to neighbor'],
  ),
]);

/// Sail the Breakers (Caller's Box 14276).
final _sailTheBreakers = _record('14276', 'Sail the Breakers', 'Triple', [
  (
    'A1',
    [
      '(4) Men walk forward; form long wave in center',
      '(4) Men balance long wave in center',
      '(4) N0 men allemande right 3/4',
      '(4) Balance wave of four (N0L,MR) [with shadow]',
    ],
  ),
  (
    'A2',
    [
      '(2) N0 neighbor allemande left 1/2',
      '(2) Women allemande right 1/3',
      '(12) Partner swing',
    ],
  ),
  (
    'B1',
    [
      '(8) On left diagonal, right and left through with partner',
      '(8) N3 men do-si-do 1 & 1/2',
    ],
  ),
  ('B2', ['(4) N3 neighbor balance', '(12) N3 neighbor swing']),
]);

/// Snake in the Hey (Caller's Box 294): its robins' allemande ¾ "form long
/// wave in center".
final _snakeInTheHey = _record('294', 'Snake in the Hey', 'Single', [
  (
    'A1',
    [
      '(4) Women allemande right 3/4; form long wave in center',
      '(4) Women balance long wave in center',
      '(4) Men walk forward; form long wave in center || Women fall back',
      '(4) Men balance long wave in center',
    ],
  ),
  (
    'A2',
    [
      '(4) Men allemande left 3/4',
      '(4) Partner box the gnat',
      '(8) Hey 1/2 (PR;ML;NR;WL)',
    ],
  ),
  ('B1', ['(4) Partner balance', '(12) Partner swing']),
  (
    'B2',
    ['(8) Right and left through with partner', '(8) Ladies chain to neighbor'],
  ),
]);

void main() {
  group('a diagonal quarter turn from the sides goes to the corners', () {
    const larkA = DancerId(0, Role.lark);
    const larkB = DancerId(1, Role.lark);
    const DancerPair larks = (a: larkA, b: larkB);

    test('larks left ¼ from the improper start (The Chinese Shoe '
        'Breakdown): each ends beside the corner it reached', () {
      final turned = _ok(
        const Allemande(who: WhoSet.role1s, hand: Hand.left, turn: 0.25),
        _improper,
      );
      // L1A travels from the top-east corner across the set to the west
      // side, L2B from the bottom-west corner to the east: Hudson's grid,
      // L1A in (0,1) and L2B in (1,3). The robins stay on their side lines
      // as the waves' ends, each in the other row.
      expect(_at(turned, 'L-A'), '0,1 down');
      expect(_at(turned, 'L-B'), '1,3 up');
      expect(_at(turned, 'R-A'), '1,0 up');
      expect(_at(turned, 'R-B'), '0,4 down');
      // The centres hold the hand they turned by (§8.5.2: the hand is the
      // geometry).
      expect(waveHoldOf(turned, larks), (
        shape: WaveHoldShape.shortCentre,
        hand: Hand.left,
      ));
    });

    test('three quarters by the right hand go to the same sides as a left '
        '¼, holding right hands', () {
      final right = _ok(
        const Allemande(who: WhoSet.role1s, hand: Hand.right, turn: 0.75),
        _improper,
      );
      expect(_at(right, 'L-A'), '1,1 up');
      expect(_at(right, 'L-B'), '0,3 down');
      expect(_at(right, 'R-A'), '0,0 down');
      expect(_at(right, 'R-B'), '1,4 up');
      expect(waveHoldOf(right, larks), (
        shape: WaveHoldShape.shortCentre,
        hand: Hand.right,
      ));
    });

    test('a right ¼ runs along the side lines instead', () {
      final turned = _ok(
        const Allemande(who: WhoSet.role1s, hand: Hand.right, turn: 0.25),
        _improper,
      );
      expect(_at(turned, 'L-A'), '0,3 down');
      expect(_at(turned, 'L-B'), '1,1 up');
      expect(_at(turned, 'R-A'), '0,0 down');
      expect(_at(turned, 'R-B'), '1,4 up');
      expect(waveHoldOf(turned, larks)?.hand, Hand.right);
      // Settled, the right ¼ leaves everyone where they started: the
      // quarter only forms the wave.
      expect(normalizeWaveOffsets(turned), _improper);
    });

    test('a left ¾ runs along the side lines, holding left hands', () {
      final turned = _ok(
        const Allemande(who: WhoSet.role1s, hand: Hand.left, turn: 0.75),
        _improper,
      );
      expect(_at(turned, 'L-A'), '1,3 up');
      expect(_at(turned, 'L-B'), '0,1 down');
      expect(_at(turned, 'R-A'), '1,0 up');
      expect(_at(turned, 'R-B'), '0,4 down');
      expect(waveHoldOf(turned, larks)?.hand, Hand.left);
    });

    test('two pairs of one hands four on both diagonals do not both go to '
        'the corners', () {
      final partners = _set(
        const [
          'R1-A . . . R2-B',
          'L2-B . . . L1-A',
          'R1-C . . . R2-D',
          'L2-D . . . L1-C',
        ],
        const {
          'R-A': Facing.down,
          'R-B': Facing.down,
          'L-B': Facing.up,
          'L-A': Facing.up,
          'R-C': Facing.down,
          'R-D': Facing.down,
          'L-D': Facing.up,
          'L-C': Facing.up,
        },
      );
      const turn = Allemande(who: WhoSet.partners, hand: Hand.left, turn: 0.25);
      // Both pairs would need the other's dancers to stand still: the
      // centre column's refusal stands, as before.
      final refused = turn.apply(partners);
      expect(refused, isA<Err<Formation, OpError>>());
      expect(
        (refused as Err<Formation, OpError>).error.kind,
        ErrorKind.unsupportedParam,
      );
    });

    test('the last resort turns every such allemande into the centre, '
        'containers included', () {
      const turn = Allemande(who: WhoSet.role1s, hand: Hand.left, turn: 0.25);
      expect(turn.turnedIntoCentre?.acrossIntoCentre, isTrue);
      expect(turn.turnedIntoCentre?.turnedIntoCentre, isNull);
      expect(
        const Allemande(who: WhoSet.role1s, turn: 0.5).turnedIntoCentre,
        isNull,
      );
      const modifier = FiguresInOrder([
        turn,
        Swing(who: WhoSet.partners),
      ], name: 'modifier');
      final centred = modifier.turnedIntoCentre;
      expect(centred, isA<FiguresInOrder>());
      expect(centred!.name, 'modifier');
      expect((centred as FiguresInOrder).figures.first, turn.turnedIntoCentre);
      expect(
        const FiguresInOrder([
          Swing(who: WhoSet.partners),
        ], name: 'sequence').turnedIntoCentre,
        isNull,
      );
    });

    test('inside a meanwhile the pair turns into the centre column, as the '
        'corners would move the other part\'s dancers', () {
      final turned = _ok(
        const Meanwhile([
          Allemande(who: WhoSet.role1s, hand: Hand.left, turn: 0.25),
          StandStill(),
        ]),
        _improper,
      );
      expect(turned.stateOf(const DancerId(0, Role.lark)).position.col, 2);
      expect(_at(turned, 'R-A'), '0,0 down');
    });

    test('a pair facing across turns into the centre column as before', () {
      final across = _improper.withUpdates({
        for (final entry in _improper.dancers.entries)
          if (entry.key.role == Role.lark)
            entry.key: entry.value.copyWith(
              facing: entry.value.position.col == 0
                  ? Facing.acrossEast
                  : Facing.acrossWest,
            ),
      });
      final turned = _ok(
        const Allemande(who: WhoSet.role1s, hand: Hand.left, turn: 0.25),
        across,
      );
      expect(turned.stateOf(const DancerId(0, Role.lark)).position.col, 2);
      expect(turned.stateOf(const DancerId(1, Role.lark)).position.col, 2);
    });
  });

  group('a swing walks a centre dancer forward to the side it faces', () {
    test('robins in c2, each facing their partner on a side line, swing '
        'there (Sail the Breakers)', () {
      final set = _set(
        const [
          '. . R1-A . L1-A',
          'L2-B . R2-B . .',
          '. . R1-C . L1-C',
          'L2-D . R2-D . .',
        ],
        const {
          'R-A': Facing.acrossEast,
          'L-A': Facing.acrossWest,
          'R-B': Facing.acrossWest,
          'L-B': Facing.acrossEast,
          'R-C': Facing.acrossEast,
          'L-C': Facing.acrossWest,
          'R-D': Facing.acrossWest,
          'L-D': Facing.acrossEast,
        },
      );
      final swung = _ok(const Swing(who: WhoSet.partners), set);
      // Hudson's grid: RA (0,4) and LA (1,4); LB (0,0) and RB (1,0).
      expect(_at(swung, 'R-A'), '0,4 acrossWest');
      expect(_at(swung, 'L-A'), '1,4 acrossWest');
      expect(_at(swung, 'L-B'), '0,0 acrossEast');
      expect(_at(swung, 'R-B'), '1,0 acrossEast');
    });
  });

  test('a centre dancer facing away from the side dancer of its row does '
      'not walk', () {
    final set = _set(
      const [
        '. . R1-A . L1-A',
        'L2-B . R2-B . .',
        '. . R1-C . L1-C',
        'L2-D . R2-D . .',
      ],
      const {
        'R-A': Facing.acrossWest,
        'L-A': Facing.acrossWest,
        'R-B': Facing.acrossEast,
        'L-B': Facing.acrossEast,
        'R-C': Facing.acrossWest,
        'L-C': Facing.acrossWest,
        'R-D': Facing.acrossEast,
        'L-D': Facing.acrossEast,
      },
    );
    expect(
      const Swing(who: WhoSet.partners).apply(set),
      isA<Err<Formation, OpError>>(),
    );
  });

  group('dances', () {
    test('The Chinese Shoe Breakdown compiles', () async {
      final run = await _run(_chineseShoe);
      expect(run.outcome, DanceOutcome.compiled, reason: run.detail);
      // Compiled straight through, on the positional reading: no retry.
      expect(run.warnings.map((warning) => warning.kind).toSet(), {
        WarningKind.assumedProgression,
      });
    });

    test('Sail the Breakers compiles, its diagonal right and left through '
        'carrying two of its three progressions', () async {
      final run = await _run(_sailTheBreakers);
      expect(run.outcome, DanceOutcome.compiled, reason: run.detail);
      final placed = [
        for (final warning in run.warnings)
          if (warning.kind == WarningKind.assumedProgression) warning.opIndex,
      ];
      // Figure 7 (the right and left through) and figure 9 (the N3 swing).
      expect(placed, [6, 8]);
    });

    test('Snake in the Hey still lands its robins in the centre, as the '
        'last resort', () async {
      final run = await _run(_snakeInTheHey);
      expect(run.outcome, DanceOutcome.compiled, reason: run.detail);
      final centred = run.warnings.where(
        (warning) => warning.kind == WarningKind.turnIntoCentre,
      );
      // At the robins' allemande 3/4, the first figure.
      expect(centred.map((warning) => warning.opIndex), [0]);
    });
  });
}
