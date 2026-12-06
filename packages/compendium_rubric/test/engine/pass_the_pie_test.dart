import 'dart:convert';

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
}
