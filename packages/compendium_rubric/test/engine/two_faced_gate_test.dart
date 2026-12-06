import 'dart:convert';

import 'package:compendium_core/compendium_core.dart' as core;
import 'package:compendium_rubric/compendium_rubric.dart';
import 'package:test/test.dart';

/// A quarter gate from the ring into a two-faced line
/// (`docs/fundamentals.md` §8.5.12), from Hudson's positions for Aiming for
/// Phoenix (Caller's Box #18873, 2026-12-05).
final _aimingForPhoenix = {
  'ID': '18873',
  'Name': 'Aiming for Phoenix',
  'Permission': 'full',
  'FormationBase': 'Duple Minor - Becket',
  'FormationDetail': '',
  'Progression': 'Single',
  'Direction': 'CCW',
  'phrases': [
    {
      "name": "A1",
      "figures": [
        "(6) Circle left 3/4",
        "(4) Partner California twirl",
        "(4) Circle left 1/2 [with N2]",
        "(2) N2 neighbor gate clockwise 1/4",
      ],
    },
    {
      "name": "A2",
      "figures": ["(8) Hey 1/2 (N2R;ML;PR;WL)", "(8) N2 neighbor swing"],
    },
    {
      "name": "B1",
      "figures": [
        "(4) Balance ring [with N2]",
        "(4) Petronella turn",
        "(4) Balance ring [with N2]",
        "(4) Partner roll away (W roll R, M side-step L)",
      ],
    },
    {
      "name": "B2",
      "figures": ["(8) Hey 1/2 (ML;N2R;WL)", "(8) Partner swing"],
    },
  ],
};

void main() {
  test(
    'Aiming for Phoenix compiles through its gate into a two-faced line',
    () async {
      final runs = await runCallersBoxPayload(jsonEncode(_aimingForPhoenix));
      expect(
        runs.single.outcome,
        DanceOutcome.compiled,
        reason: '${runs.single.detail}',
      );
    },
  );

  test(
    'read clockwise, the reading whose gate reaches is refused, not crashed',
    () async {
      final runs = await runCallersBoxPayload(
        jsonEncode({..._aimingForPhoenix, 'Direction': ''}),
      );
      expect(runs.single.outcome, isNot(DanceOutcome.crashed));
    },
  );

  test('after the gate and the hey it stands where Hudson placed it', () async {
    // Hudson's positions for Aiming for Phoenix after the A2 half hey (his
    // step 5): the 1s (C) in the upper row, lark on the left, and the 2s (B)
    // below, robin on the left. Holding the two-faced line's halves in the
    // other rows lands the couples the other way round.
    final adapter = core.CallersBoxAdapter();
    final records = await adapter.discover(
      core.ImportRequest(payload: jsonEncode(_aimingForPhoenix)),
    );
    final draft = adapter.parse(await adapter.fetch(records.single));
    final dance =
        (parseDance(bridgeCoreDance(danceAsDanced(draft)).record)
                as Ok<Dance, DanceParseError>)
            .value;
    // The twirl is the progression, as the corpus harness reads it.
    final figures = [
      for (final (i, f) in dance.figures.indexed)
        i == 1 ? OperationInvocation(f.operation, progression: true) : f,
    ];
    final fold = FigureFold();
    var state = dance.instantiate();
    for (var i = 0; i < 5; i++) {
      state = (fold.step(figures[i], state, index: i) as Ok<Formation, OpError>)
          .value;
    }
    String at(int row, int col) {
      final id = state.dancerAt(Position(row, col))!;
      return '${id.role == Role.lark ? 'L' : 'R'}'
          '${String.fromCharCode(0x41 + id.coupleIndex)}';
    }

    expect([at(1, 0), at(1, 4), at(2, 0), at(2, 4)], ['LC', 'RC', 'RB', 'LB']);
  });
}
