import 'dart:convert';

import 'package:compendium_core/compendium_core.dart' as core;
import 'package:compendium_rubric/compendium_rubric.dart';
import 'package:test/test.dart';

/// A California twirl from a ring (`docs/taxonomy.md` `california_twirl`)
/// and end couples crossing over at a pass through under the faced-out ring
/// reading (`docs/fundamentals.md` §10.11), from Hudson's positions for Pass
/// the Pie (Caller's Box #16639, 2026-12-05).
final _passThePie = {
  'ID': '16639',
  'Name': 'Pass the Pie',
  'Permission': 'full',
  'FormationBase': 'Duple Minor - Improper',
  'FormationDetail': '',
  'Progression': 'Single',
  'phrases': [
    {
      'name': 'A1',
      'figures': ['(8) Neighbor do-si-do', '(8) Neighbor swing'],
    },
    {
      'name': 'A2',
      'figures': ['(6) Circle left 3/4', '(10) Partner swing'],
    },
    {
      'name': 'B1',
      'figures': [
        '(4) Balance ring',
        '(4) Petronella turn',
        '(4) Balance ring',
        '(4) Partner California twirl',
      ],
    },
    {
      'name': 'B2',
      'figures': [
        '(4) Balance ring [with N0]',
        '(4) Circle left 1/2 [with N0]',
        '(4) Balance ring [with N0]',
        '(2) Pass through along (N0R)',
        '(2) Pass through along (N1L)',
      ],
    },
  ],
};

void main() {
  test('Pass the Pie compiles', () async {
    final runs = await runCallersBoxPayload(jsonEncode(_passThePie));
    expect(
      runs.single.outcome,
      DanceOutcome.compiled,
      reason: '${runs.single.detail}',
    );
  });

  group('a California twirl from a ring', () {
    // A ring leaves facing unknown; set it so, as a petronella does.
    Formation ringed(FormationType type) {
      final start = startingFormation(type, handsFour: 2);
      return start.withUpdates({
        for (final id in start.dancers.keys)
          id: start.stateOf(id).copyWith(facing: Facing.flexible),
      });
    }

    test('across the set, faces away from the ring it started in', () {
      final twirled =
          (const CaliforniaTwirl().apply(ringed(FormationType.dupleImproper))
                  as Ok<Formation, OpError>)
              .value;
      for (final band in handsFourBands(twirled)) {
        for (final id in twirled.dancersInRow(band.topRow)) {
          expect(twirled.stateOf(id).facing, Facing.up);
        }
        for (final id in twirled.dancersInRow(band.bottomRow)) {
          expect(twirled.stateOf(id).facing, Facing.down);
        }
      }
    });

    test('on the sides, faces back in', () {
      final twirled =
          (const CaliforniaTwirl().apply(ringed(FormationType.becketCw))
                  as Ok<Formation, OpError>)
              .value;
      for (final id in twirled.dancers.keys) {
        final s = twirled.stateOf(id);
        expect(
          s.facing,
          s.col < kColumnCount ~/ 2 ? Facing.acrossEast : Facing.acrossWest,
        );
      }
    });

    test('from a known facing, still simply reverses it', () {
      final start = startingFormation(
        FormationType.dupleImproper,
        handsFour: 2,
      );
      final twirled =
          (const CaliforniaTwirl().apply(start) as Ok<Formation, OpError>)
              .value;
      for (final id in start.dancers.keys) {
        expect(twirled.stateOf(id).facing, start.stateOf(id).facing.reversed);
      }
    });
  });

  group('end couples crossing over at a pass through', () {
    Future<Dance> dance() async {
      final adapter = core.CallersBoxAdapter();
      final records = await adapter.discover(
        core.ImportRequest(payload: jsonEncode(_passThePie)),
      );
      final draft = adapter.parse(await adapter.fetch(records.single));
      return (parseDance(bridgeCoreDance(danceAsDanced(draft)).record)
              as Ok<Dance, DanceParseError>)
          .value;
    }

    /// [dance] folded through its first 11 figures (to the N0 pass through).
    /// With [copyBefore], the last figure is stepped on a copy of the fold,
    /// as a compiler retry resumes from one.
    Formation fold(Dance dance, {bool copyBefore = false}) {
      var fold = FigureFold();
      var state = dance.instantiate();
      for (var i = 0; i < 11; i++) {
        if (copyBefore && i == 10) fold = fold.copy();
        state =
            (fold.step(dance.figures[i], state, index: i)
                    as Ok<Formation, OpError>)
                .value;
      }
      return state;
    }

    String topRow(Formation state) => [
      for (final id in state.dancersInRow(0))
        '${id.role == Role.lark ? 'L' : 'R'}${id.coupleIndex}@'
            '${state.stateOf(id).col}:${state.stateOf(id).facing.name}',
    ].join(' ');

    test('after a faced-out ring, the top couple crosses over', () async {
      final d = await dance();
      final state = withFacedOutRings(() => fold(d));
      // Couple A (index 0) waited at the top facing up through the faced-out
      // circle and balances; at the N0 pass through it crosses over and
      // faces back in.
      expect(topRow(state), contains('R0@0:down'));
      expect(topRow(state), contains('L0@4:down'));
    });

    test('a copied fold still crosses the top couple over', () async {
      final d = await dance();
      final state = withFacedOutRings(() => fold(d, copyBefore: true));
      expect(topRow(state), contains('R0@0:down'));
      expect(topRow(state), contains('L0@4:down'));
    });

    test('not before any ring figure has been danced faced out', () {
      // A set one grouping over, its end couples out and facing out of the
      // set, with no ring figure danced: a pass through leaves them standing.
      final start = toggleBandPhase(
        startingFormation(FormationType.dupleImproper, handsFour: 3),
      );
      final last = start.lastRow;
      final faced = start.withUpdates({
        for (final id in start.dancersInRow(0))
          id: start.stateOf(id).copyWith(facing: Facing.up),
        for (final id in start.dancersInRow(last))
          id: start.stateOf(id).copyWith(facing: Facing.down),
      });
      final next = withFacedOutRings(
        () =>
            (FigureFold().step(
                      const OperationInvocation(PassThrough()),
                      faced,
                      index: 0,
                    )
                    as Ok<Formation, OpError>)
                .value,
      );
      for (final row in [0, last]) {
        for (final id in faced.dancersInRow(row)) {
          expect(next.stateOf(id), faced.stateOf(id), reason: '$id');
        }
      }
    });
  });
}
