import 'dart:convert';

import 'package:compendium_core/compendium_core.dart' as core;
import 'package:compendium_rubric/compendium_rubric.dart';
import 'package:test/test.dart';

/// Quarter and three-quarter turns that land in a wave
/// (`docs/fundamentals.md` §8.5.6), from Hudson's positions on the
/// Wave Turns sheet (2026-12-08). The three rules are the agent's reading of
/// those positions.

Formation _set(List<String> rows) =>
    parseRolesNotation(rows, type: FormationType.dupleImproper);

Formation _ok(Operation op, Formation input) {
  final result = op.apply(input);
  expect(result, isA<Ok<Formation, OpError>>(), reason: '$op: $result');
  return (result as Ok<Formation, OpError>).value;
}

Map<String, Facing> _facings(Formation state) => {
  for (final entry in state.dancers.entries) '${entry.key}': entry.value.facing,
};

Map<String, Object?> _record(
  String id,
  String name,
  String base,
  List<(String, List<String>)> phrases,
) => {
  'ID': id,
  'Name': name,
  'Permission': 'full',
  'FormationBase': base,
  'FormationDetail': '',
  'Progression': 'Single',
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

/// It's 3 am, and I'm coming home (Caller's Box 19531).
final _comingHome = _record(
  '19531',
  "It's 3 am, and I'm coming home",
  'Duple Minor - Improper',
  [
    (
      'A1',
      ['(6) Mad robin clockwise 3/4 around neighbor', '(10) Neighbor swing'],
    ),
    ('A2', ['(16) Hey (ML;PR;WL;NR;ML;PR;WL;NR)']),
    (
      'B1',
      [
        '(2) Hey 1/8 (ML)',
        '(6) Partner right shoulder round',
        '(8) Partner swing',
      ],
    ),
    ('B2', ['(8) Partner promenade across', '(8) Ladies chain to neighbor']),
  ],
);

/// The Mad Gypsy (Caller's Box 11166), with the figure before the neighbour
/// two-hand turn 1¼ given as [before].
Map<String, Object?> _madGypsy({
  String before = '(8) Women right shoulder round 1',
}) => _record('11166', 'The Mad Gypsy', 'Duple Minor - Becket', [
  (
    'A1',
    [
      '(8) Ladies chain to neighbor',
      '(8) Mad robin counterclockwise around neighbor',
    ],
  ),
  ('A2', ['(16) Hey (WR;PL;MR;NL;WR;PL;MR;NL)']),
  ('B1', [before, '(8) Neighbor two-hand turn 1 & 1/4']),
  ('B2', ['(4) Balance ring', '(4) Women trade by right', '(8) Slice left']),
]);

void main() {
  group('a mad robin with a stated direction', () {
    final start = _set(const ['R1-A . . . L1-A', 'L2-B . . . R2-B']);

    test('three quarters clockwise keeps rows and takes the left-hand wave '
        "offsets, as in Hudson's 19531", () {
      final after = _ok(
        const MadRobin(turn: 0.75, direction: SpinDirection.clockwise),
        start,
      );
      expect(after.toRolesNotation(), const [
        'R1-A . . L1-A .',
        '. L2-B . . R2-B',
      ]);
      expect(_facings(after), {
        'R-A': Facing.acrossEast,
        'L-A': Facing.acrossWest,
        'L-B': Facing.acrossEast,
        'R-B': Facing.acrossWest,
      });
    });

    test("a quarter or 1¼ clockwise takes the right-hand wave's offsets, as "
        "in Hudson's 15817", () {
      const rightHand = ['. R1-A . . L1-A', 'L2-B . . R2-B .'];
      for (final turn in const [0.25, 1.25]) {
        expect(
          _ok(
            MadRobin(turn: turn, direction: SpinDirection.clockwise),
            start,
          ).toRolesNotation(),
          rightHand,
          reason: '$turn',
        );
      }
    });

    test('counterclockwise mirrors clockwise', () {
      expect(
        _ok(
          const MadRobin(turn: 0.75, direction: SpinDirection.counterclockwise),
          start,
        ).toRolesNotation(),
        const ['. R1-A . . L1-A', 'L2-B . . R2-B .'],
      );
    });

    test('counterclockwise, a quarter takes the left-hand wave offsets', () {
      expect(
        _ok(
          const MadRobin(turn: 0.25, direction: SpinDirection.counterclockwise),
          start,
        ).toRolesNotation(),
        const ['R1-A . . L1-A .', '. L2-B . . R2-B'],
      );
    });

    test('a hands four not standing as column-mates on the sides refuses', () {
      final line = _set(const ['R1-A L1-A . L2-B R2-B', '. . . . .']);
      final result = const MadRobin(
        turn: 0.75,
        direction: SpinDirection.clockwise,
      ).apply(line);
      expect(result, isA<Err<Formation, OpError>>(), reason: '$result');
      expect(
        (result as Err<Formation, OpError>).error.kind,
        ErrorKind.unsupportedParam,
      );
    });

    test('with no direction the quarter is still refused', () {
      final result = const MadRobin(turn: 0.75).apply(start);
      expect(result, isA<Err<Formation, OpError>>());
      expect(
        (result as Err<Formation, OpError>).error.kind,
        ErrorKind.unsupportedParam,
      );
    });

    test("It's 3 am, and I'm coming home compiles", () async {
      final run = await _run(_comingHome);
      expect(run.outcome, DanceOutcome.compiled, reason: '${run.detail}');
    });
  });

  group('a shoulder round ¾ of partners across the set', () {
    // Trip to Joy (Caller's Box 18413) after its two long-wave balances.
    final across = _set(const ['L1-A . R1-A . .', '. . R2-B . L2-B']);

    test("lands on the near side line as a wave, as in Hudson's 18413", () {
      final after = _ok(
        const ShoulderRound(who: WhoSet.partners, turn: 0.75),
        across,
      );
      expect(after.toRolesNotation(), const [
        'R1-A . . . L2-B',
        'L1-A . . . R2-B',
      ]);
      expect(_facings(after), {
        'R-A': Facing.acrossEast,
        'L-A': Facing.acrossWest,
        'L-B': Facing.acrossEast,
        'R-B': Facing.acrossWest,
      });
    });

    test('by the left shoulder lands the other way round', () {
      expect(
        _ok(
          const ShoulderRound(
            who: WhoSet.partners,
            turn: 0.75,
            shoulder: Hand.left,
          ),
          across,
        ).toRolesNotation(),
        const ['L1-A . . . R2-B', 'R1-A . . . L2-B'],
      );
    });

    test('a quarter by the right lands the other way round, facing turned', () {
      final after = _ok(
        const ShoulderRound(who: WhoSet.partners, turn: 0.25),
        across,
      );
      expect(after.toRolesNotation(), const [
        'L1-A . . . R2-B',
        'R1-A . . . L2-B',
      ]);
      expect(_facings(after), {
        'L-A': Facing.acrossEast,
        'R-A': Facing.acrossWest,
        'R-B': Facing.acrossEast,
        'L-B': Facing.acrossWest,
      });
    });

    test('two pairs landing on one side line refuse', () {
      final crowded = _set(const ['L1-A . R1-A . .', 'L2-B . R2-B . .']);
      final result = const ShoulderRound(
        who: WhoSet.partners,
        turn: 0.75,
      ).apply(crowded);
      expect(result, isA<Err<Formation, OpError>>(), reason: '$result');
    });

    test('a pair not standing so keeps the other from landing on a side', () {
      // A holds a right-hand long wave on the west side, so stands in two
      // rows; B stands across in one row. Every pair must stand in one row.
      final mixed = _set(const ['L1-A . . . .', 'R1-A . R2-B . L2-B']);
      final held = mixed.withUpdates({
        for (final entry in mixed.dancers.entries)
          if (entry.key.coupleIndex == mixed.dancers.keys.first.coupleIndex)
            entry.key: entry.value.copyWith(
              facing: entry.value.position.row == 0
                  ? Facing.acrossEast
                  : Facing.acrossWest,
            ),
      });
      final result = const ShoulderRound(
        who: WhoSet.partners,
        turn: 0.75,
      ).apply(held);
      expect(result, isA<Err<Formation, OpError>>(), reason: '$result');
    });

    test('an allemande from the same place is still refused', () {
      final result = const Allemande(
        who: WhoSet.partners,
        turn: 0.75,
      ).apply(across);
      expect(result, isA<Err<Formation, OpError>>());
    });
  });

  group('a mixed-pair turn a quarter past whole after a one-role turn', () {
    test('The Mad Gypsy compiles, with its two-hand turn 1¼ danced as a '
        'whole turn', () async {
      final run = await _run(_madGypsy());
      expect(run.outcome, DanceOutcome.compiled, reason: '${run.detail}');
      final rounded = run.warnings.where(
        (warning) => warning.kind == WarningKind.extraQuarterWholeTurn,
      );
      expect(rounded.map((warning) => warning.detail), [
        'two_hand_turn 1.25 danced as 1.0',
      ]);
    });

    test(
      'is not read so when the figure before is not a one-role turn',
      () async {
        final run = await _run(_madGypsy(before: '(8) Neighbor do si do'));
        expect(run.outcome, isNot(DanceOutcome.compiled));
        expect(run.detail, contains('lands in a wave'));
        expect(
          run.warnings.map((warning) => warning.kind),
          isNot(contains(WarningKind.extraQuarterWholeTurn)),
        );
      },
    );
  });
}
