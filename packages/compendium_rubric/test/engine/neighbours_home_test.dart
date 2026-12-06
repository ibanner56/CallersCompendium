import 'dart:convert';

import 'package:compendium_core/compendium_core.dart' as core;
import 'package:compendium_rubric/compendium_rubric.dart';
import 'package:compendium_rubric/src/engine/end_effects.dart';
import 'package:test/test.dart';

/// Neighbours back home (`docs/fundamentals.md` §10.12), from Hudson's
/// positions for Song in the Night (Caller's Box #2030, 2026-12-05).
final _songInTheNight = {
  'ID': '2030',
  'Name': 'Song in the Night',
  'Permission': 'full',
  'FormationBase': 'Duple Minor - Improper',
  'FormationDetail': '',
  'Progression': 'Single',
  'phrases': [
    {
      'name': 'A1',
      'figures': [
        '(8) Neighbor allemande left 1 & 1/2',
        '(6) Neighbor promenade across',
        '(2) Shift right',
      ],
    },
    {
      'name': 'A2',
      'figures': ['(8) Star left 3/4 [with shadow]', '(8) Partner swing'],
    },
    {
      'name': 'B1',
      'figures': [
        '(8) Partner promenade across',
        '(2) Shift right',
        '(6) Star left 3/4 [with N2]',
      ],
    },
    {
      'name': 'B2',
      'figures': [
        '(8) N1 neighbor swing',
        '(8) In long lines, go forward and back',
      ],
    },
  ],
};

Future<Dance> _dance() async {
  final adapter = core.CallersBoxAdapter();
  final records = await adapter.discover(
    core.ImportRequest(payload: jsonEncode(_songInTheNight)),
  );
  final draft = adapter.parse(await adapter.fetch(records.single));
  return (parseDance(bridgeCoreDance(danceAsDanced(draft)).record)
          as Ok<Dance, DanceParseError>)
      .value;
}

/// [dance] folded through its first [count] figures, from the plain start,
/// with the partners stranded at the ends rejoining before the partner
/// swing (figure 4), as the compiler's earlier end trades do (§10.7.2).
Formation _fold(Dance dance, int count) {
  final fold = FigureFold();
  var state = dance.instantiate();
  for (var i = 0; i < count; i++) {
    if (i == 4) state = partnersRejoinAtEnds(state)!;
    state =
        (fold.step(dance.figures[i], state, index: i) as Ok<Formation, OpError>)
            .value;
  }
  return state;
}

/// The couples standing in [row] of [state], by couple index.
Set<int> _couplesIn(Formation state, int row) => {
  for (final id in state.dancersInRow(row)) id.coupleIndex,
};

const _swing = OperationInvocation(Swing(who: WhoSet.neighbors));

/// [figure] stepped on [state] by a fresh fold.
Result<Formation, OpError> _step(OperationInvocation figure, Formation state) =>
    FigureFold().step(figure, state, index: 0);

Formation _ok(Result<Formation, OpError> result) =>
    (result as Ok<Formation, OpError>).value;

void main() {
  test('the N1 swing after the star with N2 is with the original '
      'neighbours', () async {
    final dance = await _dance();
    expect(dance.figures[8].operation, isA<Swing>());
    final plain = _fold(dance, 9);
    final home = withNeighboursHome(() => _fold(dance, 9));
    // Plain, couple A (index 0) swings couple D (index 3), the couple the
    // star reached, and couple B waits at the top.
    expect(_couplesIn(plain, 0), {1});
    expect(_couplesIn(plain, 1), {3});
    expect(_couplesIn(plain, 2), {0});
    // Home, B crosses over at the top and swings A, as in Hudson's grid.
    expect(_couplesIn(home, 0), {1});
    expect(_couplesIn(home, 1), {0});
    expect(_couplesIn(home, 2), {3});
    expect(waitingOutRows(home), isEmpty);
  });

  test('Song in the Night compiles', () async {
    final runs = await runCallersBoxPayload(jsonEncode(_songInTheNight));
    expect(
      runs.single.outcome,
      DanceOutcome.compiled,
      reason: '${runs.single.detail}',
    );
  });

  group('a neighbour swing in the shifted grouping', () {
    final start = startingFormation(FormationType.dupleImproper, handsFour: 3);
    final shifted = toggleBandPhase(start);
    final atHome = _ok(_step(_swing, start)).toRolesNotation();

    test('is danced in the starting grouping', () {
      expect(waitingOutRows(shifted), [0, shifted.lastRow]);
      final plain = _ok(_step(_swing, shifted));
      final home = withNeighboursHome(() => _ok(_step(_swing, shifted)));
      expect(plain.toRolesNotation(), isNot(atHome));
      expect(home.toRolesNotation(), atHome);
    });

    test('crosses a couple waiting at an end over to come back in', () {
      final top = shifted.dancersInRow(0).toList();
      final crossed = tradeInPlace(shifted, (top[0], top[1]));
      final home = withNeighboursHome(() => _ok(_step(_swing, crossed)));
      expect(home.toRolesNotation(), atHome);
    });

    test('stays where it is when flagged', () {
      const flagged = OperationInvocation(
        Swing(who: WhoSet.neighbors),
        progression: true,
      );
      final plain = _step(flagged, shifted);
      final home = withNeighboursHome(() => _step(flagged, shifted));
      expect(home.toString(), plain.toString());
    });

    test('stays where it is under the Ring of Power', () {
      final plain = withRingOfPower(() => _step(_swing, shifted));
      final home = withRingOfPower(
        () => withNeighboursHome(() => _step(_swing, shifted)),
      );
      expect(home.toString(), plain.toString());
    });

    test('stays where it is after a progression', () {
      Formation run() {
        final fold = FigureFold();
        final progressed = _ok(
          fold.step(
            const OperationInvocation(LongLines(), progression: true),
            start,
            index: 0,
          ),
        );
        expect(isShiftedBandPhase(progressed), isTrue);
        return _ok(fold.step(_swing, progressed, index: 1));
      }

      expect(
        withNeighboursHome(run).toRolesNotation(),
        run().toRolesNotation(),
      );
    });

    test('names partners: stays where it is', () {
      const partners = OperationInvocation(Swing(who: WhoSet.partners));
      final plain = _step(partners, shifted);
      final home = withNeighboursHome(() => _step(partners, shifted));
      expect(home.toString(), plain.toString());
    });

    test('is linted and read on from the set it was danced from', () {
      final top = shifted.dancersInRow(0).toList();
      final crossed = tradeInPlace(shifted, (top[0], top[1]));
      final from = withNeighboursHome(
        () => FigureFold().dancedFrom(_swing, crossed),
      );
      // The top couple crossed back over to come in, as the swing needs.
      expect(from.toRolesNotation(), start.toRolesNotation());
      expect(
        from.toRolesNotation(),
        isNot(clearWaitingOut(crossed).toRolesNotation()),
      );
    });

    test('inside a container: stays where it is', () {
      const inOrder = OperationInvocation(
        FiguresInOrder([Swing(who: WhoSet.neighbors)], name: 'sequence'),
      );
      final plain = _step(inOrder, shifted);
      final home = withNeighboursHome(() => _step(inOrder, shifted));
      expect(home.toString(), plain.toString());
    });

    test('also naming a distance set: stays where it is', () {
      const reaching = OperationInvocation(
        Poussette(who: WhoSet.neighbors, whom: WhoSet.nextNeighbors),
      );
      final plain = _step(reaching, shifted);
      final home = withNeighboursHome(() => _step(reaching, shifted));
      expect(home.toString(), plain.toString());
    });
  });
}
