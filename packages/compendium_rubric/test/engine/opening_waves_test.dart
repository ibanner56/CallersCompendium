import 'dart:convert';

import 'package:compendium_core/compendium_core.dart' as core;
import 'package:compendium_rubric/compendium_rubric.dart';
import 'package:test/test.dart';

/// Ending in the opening waves (`docs/fundamentals.md` §10.13), from Hudson's
/// note on Ad Vielle (Caller's Box #521, 2026-12-05).
final _adVielle = {
  'ID': '521',
  'Name': 'Ad Vielle',
  'Permission': 'full',
  'FormationBase': 'Duple Minor - Becket',
  'FormationDetail': 'Wave of four (PL,MR)',
  'Progression': 'Single',
  'phrases': [
    {
      "name": "A1",
      "figures": [
        "(4) Balance wave of four (PL,MR)",
        "(4) Walk forward; form wave of four with shadow",
        "(4) Balance wave of four (SL,MR)",
        "(4) Shadow allemande left 3/4",
      ],
    },
    {
      "name": "A2",
      "figures": ["(4) Partner balance", "(12) Partner swing"],
    },
    {
      "name": "B1",
      "figures": [
        "(6) Circle left 3/4",
        "(2) Pass through along (NR)",
        "(8) N2 neighbor swing",
      ],
    },
    {
      "name": "B2",
      "figures": [
        "(8) Women allemande right 1 & 1/2",
        "(8) Partner allemande left 1 & 1/2; form wave of four",
      ],
    },
  ],
};

void main() {
  test(
    'Ad Vielle compiles, judged against its progressed opening waves',
    () async {
      final runs = await runCallersBoxPayload(jsonEncode(_adVielle));
      expect(
        runs.single.outcome,
        DanceOutcome.compiled,
        reason: '${runs.single.detail}',
      );
    },
  );

  test('placed on the wrong figure, Ad Vielle still lands elsewhere', () async {
    final adapter = core.CallersBoxAdapter();
    final records = await adapter.discover(
      core.ImportRequest(payload: jsonEncode(_adVielle)),
    );
    final draft = adapter.parse(await adapter.fetch(records.single));
    final dance =
        (parseDance(bridgeCoreDance(danceAsDanced(draft)).record)
                as Ok<Dance, DanceParseError>)
            .value;
    Dance flaggedAt(int flag) => Dance(
      name: dance.name,
      formation: dance.formation,
      success: dance.success,
      figures: [
        for (var i = 0; i < dance.figures.length; i++)
          OperationInvocation(
            dance.figures[i].operation,
            progression: i == flag,
          ),
      ],
    );
    // The pass through along (N2 reading) is where it progresses.
    expect(compile(flaggedAt(6)), isA<Compiled>());
    // The opening wave flagged instead does not reach the progressed waves.
    expect(compile(flaggedAt(0)), isNot(isA<Compiled>()));
  });
}
