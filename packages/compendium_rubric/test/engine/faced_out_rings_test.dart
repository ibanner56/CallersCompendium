import 'dart:convert';

import 'package:compendium_core/compendium_core.dart' as core;
import 'package:compendium_rubric/compendium_rubric.dart';
import 'package:test/test.dart';

/// Facing out of the ring (`docs/fundamentals.md` §10.11), from Hudson's
/// positions for Sure Shot (Caller's Box #18967, 2026-12-05).
final _sureShot = {
  'ID': '18967',
  'Name': 'Sure Shot',
  'Permission': 'full',
  'FormationBase': 'Duple Minor - Improper',
  'FormationDetail': '',
  'Progression': 'Single',
  'phrases': [
    {
      'name': 'A1',
      'figures': [
        '(4) Balance ring',
        '(4) Partner California twirl',
        '(4) Balance ring [with N0]',
        '(4) Circle left 1/2 [with N0]',
      ],
    },
    {
      'name': 'A2',
      'figures': ['(2) Pass through along (N0R)', '(14) N1 neighbor swing'],
    },
    {
      'name': 'B1',
      'figures': ['(8) Women allemande right 1 & 1/2', '(8) Partner swing'],
    },
    {
      'name': 'B2',
      'figures': [
        '(8) Ladies chain to neighbor N1',
        '(8) Circle right 1; turn alone',
      ],
    },
  ],
};

Future<Dance> _dance() async {
  final adapter = core.CallersBoxAdapter();
  final records = await adapter.discover(
    core.ImportRequest(payload: jsonEncode(_sureShot)),
  );
  final draft = adapter.parse(await adapter.fetch(records.single));
  return (parseDance(bridgeCoreDance(danceAsDanced(draft)).record)
          as Ok<Dance, DanceParseError>)
      .value;
}

/// [dance] folded through its first [count] figures, from the plain start.
Formation _fold(Dance dance, int count) {
  final fold = FigureFold();
  var state = dance.instantiate();
  for (var i = 0; i < count; i++) {
    state =
        (fold.step(dance.figures[i], state, index: i) as Ok<Formation, OpError>)
            .value;
  }
  return state;
}

/// The couple standing in [row] of [state], by couple index.
Set<int> _coupleIn(Formation state, int row) => {
  for (final id in state.dancersInRow(row)) id.coupleIndex,
};

void main() {
  test('after the twirl, the circle is danced with the couple faced', () async {
    final dance = await _dance();
    expect(dance.figures[1].operation, isA<CaliforniaTwirl>());
    expect(dance.figures[3].operation, isA<Circle>());
    final plain = _fold(dance, 4);
    final facedOut = withFacedOutRings(() => _fold(dance, 4));
    // Plain, couples A and B circle ½ in their own ring and trade rows.
    expect(_coupleIn(plain, 0), {1});
    expect(_coupleIn(plain, 1), {0});
    // Faced out, A waits at the top while B and C, who face each other
    // across the next grouping, circle ½ and trade rows.
    expect(_coupleIn(facedOut, 0), {0});
    expect(_coupleIn(facedOut, 1), {2});
    expect(_coupleIn(facedOut, 2), {1});
  });

  test('a ring figure where the couples face in stays in its ring', () {
    final start = startingFormation(FormationType.dupleImproper, handsFour: 2);
    final circled = withFacedOutRings(() {
      final fold = FigureFold();
      return (fold.step(
                const OperationInvocation(
                  Circle(turn: CircleDirection.left, places: 2),
                ),
                start,
                index: 0,
              )
              as Ok<Formation, OpError>)
          .value;
    });
    expect(_coupleIn(circled, 0), {1});
    expect(_coupleIn(circled, 1), {0});
  });

  test('Sure Shot compiles', () async {
    final runs = await runCallersBoxPayload(jsonEncode(_sureShot));
    expect(
      runs.single.outcome,
      DanceOutcome.compiled,
      reason: '${runs.single.detail}',
    );
  });
}
