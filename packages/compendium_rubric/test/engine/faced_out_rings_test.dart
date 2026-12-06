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

const _circle = Circle(turn: CircleDirection.left, places: 2);

/// [state] with every dancer in each hands four facing out of it (top row
/// up, bottom row down), and anyone waiting out at an end facing into the
/// set when [endsIn], out of it when not.
Formation _facingOut(Formation state, {bool? endsIn}) {
  final updates = <DancerId, DancerState>{};
  for (final band in handsFourBands(state)) {
    for (final (row, facing) in [
      (band.topRow, Facing.up),
      (band.bottomRow, Facing.down),
    ]) {
      for (final id in state.dancersInRow(row)) {
        updates[id] = state.stateOf(id).copyWith(facing: facing);
      }
    }
  }
  for (final id in state.dancers.keys) {
    final at = state.stateOf(id);
    if (at.waitingOut && endsIn != null) {
      final top = at.position.row == 0;
      updates[id] = at.copyWith(
        facing: top == endsIn ? Facing.down : Facing.up,
      );
    }
  }
  return state.withUpdates(updates);
}

/// [figure] stepped on [state] by a fresh fold, under the faced-out reading.
Formation _step(OperationInvocation figure, Formation state) =>
    withFacedOutRings(
      () =>
          (FigureFold().step(figure, state, index: 0) as Ok<Formation, OpError>)
              .value,
    );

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

  group('a faced-out circle', () {
    final start = startingFormation(FormationType.dupleImproper, handsFour: 3);
    final out = _facingOut(start);

    test('is danced one grouping over', () {
      final circled = _step(const OperationInvocation(_circle), out);
      expect(_coupleIn(circled, 0), {0});
      expect(_coupleIn(circled, 1), {2});
      expect(_coupleIn(circled, 2), {1});
    });

    test('stays in its ring when flagged', () {
      final circled = _step(
        const OperationInvocation(_circle, progression: true),
        out,
      );
      expect(_coupleIn(circled, 1), isNot({2}));
    });

    test('stays in its ring under the Ring of Power', () {
      final circled = withRingOfPower(
        () => _step(const OperationInvocation(_circle), out),
      );
      expect(_coupleIn(circled, 0), {1});
    });

    test('stays in its ring in a Becket set', () {
      final becket = _facingOut(
        startingFormation(FormationType.becketCw, handsFour: 3),
      );
      final plain =
          (FigureFold().step(
                    const OperationInvocation(_circle),
                    becket,
                    index: 0,
                  )
                  as Ok<Formation, OpError>)
              .value;
      final circled = _step(const OperationInvocation(_circle), becket);
      expect(circled.toRolesNotation(), plain.toRolesNotation());
    });

    test('needs the end couples coming back in to face in', () {
      // The set in its shifted phase, the end couples waiting out.
      final shifted = toggleBandPhase(start);
      expect(waitingOutRows(shifted), [0, shifted.lastRow]);
      final inward = _step(
        const OperationInvocation(_circle),
        _facingOut(shifted, endsIn: true),
      );
      final wrong = _step(
        const OperationInvocation(_circle),
        _facingOut(shifted, endsIn: false),
      );
      // Facing in, the top couple comes back in and circles with row 1.
      expect(_coupleIn(inward, 0), _coupleIn(shifted, 1));
      expect(_coupleIn(wrong, 0), _coupleIn(shifted, 0));
    });

    test('carries nothing after it into that grouping', () {
      const chain = OperationInvocation(Chain(who: WhoSet.role2s));
      final both = withFacedOutRings(() {
        final fold = FigureFold();
        final circled =
            (fold.step(const OperationInvocation(_circle), out, index: 0)
                    as Ok<Formation, OpError>)
                .value;
        final chained =
            (fold.step(chain, circled, index: 1) as Ok<Formation, OpError>)
                .value;
        final fresh =
            (FigureFold().step(chain, circled, index: 1)
                    as Ok<Formation, OpError>)
                .value;
        return (chained, fresh);
      });
      expect(both.$1.toRolesNotation(), both.$2.toRolesNotation());
    });
  });
}
