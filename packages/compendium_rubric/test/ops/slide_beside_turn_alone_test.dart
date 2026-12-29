// One role slides past each other in a short wave while the other role turns
// alone (`docs/fundamentals.md` §8.5.4). It leaves a wave standing whose pairs
// each share a row, which used to settle two dancers into one cell and crash
// (Caller's Box #541 and #19639).
import 'dart:io';

import 'package:compendium_rubric/compendium_rubric.dart';
import 'package:compendium_rubric/src/ops/transforms.dart'
    show normalizeWaveOffsets;
import 'package:test/test.dart';

Formation _applyOk(Operation op, Formation input) => switch (op.apply(input)) {
  Ok(:final value) => value,
  Err(:final error) => fail('$op refused: ${error.message}'),
};

const _neighborWave = FormShortWaves(
  sides: WhoSet.neighbors,
  center: WhoSet.role2s,
  centerHand: Hand.right,
);
const _partnerWave = FormShortWaves(
  sides: WhoSet.partners,
  center: WhoSet.role2s,
  centerHand: Hand.left,
);
Meanwhile _slide(Hand slide) => Meanwhile([
  RoryOMore(balance: false, slide: slide, who: WhoSet.role2s),
  const TurnAlone(who: WhoSet.role1s),
]);

void main() {
  // You Can Get Your Own (#19639) as it starts, robins facing up.
  final waved = _applyOk(
    _neighborWave,
    parseRolesNotation(const [
      'L2-B . . . R2-B',
      'R1-A . . . L1-A',
      'L2-D . . . R2-D',
      'R1-C . . . L1-C',
    ], type: FormationType.dupleImproper),
  );
  final slid = _applyOk(_slide(Hand.right), waved);

  test('the slide leaves each partner pair sharing a row', () {
    expect(slid.toRolesNotation(), [
      'L2-B R2-B . . .',
      '. . . R1-A L1-A',
      'L2-D R2-D . . .',
      '. . . R1-C L1-C',
    ]);
  });

  test('settling takes each pair\'s rows from the way it faces', () {
    expect(normalizeWaveOffsets(slid).toRolesNotation(), [
      'R2-B . . . L1-A',
      'L2-B . . . R1-A',
      'R2-D . . . L1-C',
      'L2-D . . . R1-C',
    ]);
  });

  test('the stated partner wave is the one they stand in: nobody changes '
      'column', () {
    final formed = _applyOk(_partnerWave, slid);

    for (final id in slid.dancers.keys) {
      expect(formed.stateOf(id).col, slid.stateOf(id).col, reason: '$id');
      expect(formed.stateOf(id).facing, slid.stateOf(id).facing);
    }
  });

  test('sliding back beside another turn alone returns the first wave', () {
    final back = _applyOk(_slide(Hand.left), _applyOk(_partnerWave, slid));

    expect(
      _applyOk(_neighborWave, back).toRolesNotation(),
      waved.toRolesNotation(),
    );
  });

  test('a pair facing the same way beside a wave\'s pair settles too', () {
    // Only the ones' lark turns, so one half is a wave's pair and the other a
    // two-faced line's.
    final mixed = slid.withUpdates({
      for (final id in slid.dancers.keys)
        if (id.role == Role.lark && slid.stateOf(id).col == 0)
          id: slid.stateOf(id).copyWith(facing: Facing.down),
    });

    expect(normalizeWaveOffsets(mixed).toRolesNotation(), [
      'L2-B . . . L1-A',
      'R2-B . . . R1-A',
      'L2-D . . . L1-C',
      'R2-D . . . R1-C',
    ]);
  });

  test('between figures the wave is seated in its own rows', () {
    final seated = OperationInvocation(
      _slide(Hand.right),
    ).apply(waved).valueOrNull!;

    expect(seated.toRolesNotation(), [
      '. R2-B . . L1-A',
      'L2-B . . R1-A .',
      '. R2-D . . L1-C',
      'L2-D . . R1-C .',
    ]);
  });

  test('two progressions flagged from the wave do not collide', () {
    // The slide flagged, then a figure that keeps the wave flagged, then one
    // that settles it.
    for (final kept in const [
      Balance(),
      StandStill(),
      EnglishInPlace('ecd_set'),
      ForwardAndBack(formation: 'linesOfFour'),
    ]) {
      var state = startingFormation(FormationType.dupleImproper, handsFour: 3);
      for (final figure in [
        const OperationInvocation(_neighborWave),
        OperationInvocation(_slide(Hand.right), progression: true),
        OperationInvocation(kept, progression: true),
        const OperationInvocation(
          Circle(turn: CircleDirection.left, places: 4),
        ),
      ]) {
        state = switch (figure.apply(state)) {
          Ok(:final value) => value,
          Err(:final error) => fail('$figure refused: ${error.message}'),
        };
      }
      expect(state.dancers, hasLength(12), reason: '$kept');
    }
  });

  test(
    'Here\'s To You Mrs. Robinson (#541) compiles, where it crashed',
    () async {
      final payload = File(
        'test/io/callersbox/heres_to_you_mrs_robinson.json',
      ).readAsStringSync().replaceFirst('\uFEFF', '');
      final run = (await runCallersBoxPayload(payload, label: '541')).single;

      expect(run.outcome, DanceOutcome.compiled, reason: '$run');
    },
  );
}
