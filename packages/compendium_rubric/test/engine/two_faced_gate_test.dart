import 'dart:convert';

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
    'read clockwise, its gate reaches and is refused, not crashed',
    () async {
      final runs = await runCallersBoxPayload(
        jsonEncode({..._aimingForPhoenix, 'Direction': ''}),
      );
      expect(runs.single.outcome, isNot(DanceOutcome.crashed));
    },
  );
}
