import 'dart:convert';

import 'package:compendium_rubric/compendium_rubric.dart';
import 'package:compendium_rubric/src/engine/shadow_phase.dart';
import 'package:test/test.dart';

/// The shadows' grouping kept (`docs/fundamentals.md` §10.15), from Hudson's
/// notes on three Caller's Box dances (2026-12-09), each permission `full`.
Map<String, Object?> _payload(
  String id,
  String name,
  String formation,
  List<List<String>> phrases,
) => {
  'ID': id,
  'Name': name,
  'Permission': 'full',
  'FormationBase': formation,
  'FormationDetail': '',
  'Progression': 'Single',
  'phrases': [
    for (var i = 0; i < phrases.length; i++)
      {
        'name': const ['A1', 'A2', 'B1', 'B2'][i],
        'figures': phrases[i],
      },
  ],
};

/// Its pass through passes the first shadows, one band phase over from the
/// second shadows it starred with.
final _anotherSlice = _payload(
  '10263',
  'Another Slice of Pinewoods',
  'Duple Minor - Improper',
  [
    ['(4) Neighbor balance', '(12) Neighbor swing'],
    [
      '(8) Double slice left:',
      '     (4) On left diagonal, go forward to S1',
      '     (4) On other diagonal, fall back to S2',
      '(6) Star right 3/4 [with shadow S2]',
      '(2) Pass through along (S1L)',
    ],
    ['(8) Partner right shoulder round', '(8) Partner swing'],
    ['(8) Ladies chain to neighbor', '(8) Star left 1'],
  ],
);

/// Its ladies chain is in the shadow allemande's hands fours.
final _hidebehindReel = _payload(
  '10497',
  'Hidebehind Reel',
  'Duple Minor - Indecent',
  [
    ['(8) Circle left 3/4', '(8) Partner allemande right 1 & 1/2'],
    ['(8) Shadow allemande left 1 & 1/2', '(8) Ladies chain to neighbor'],
    [
      '(4) Balance ring [with shadow]',
      '(4) Petronella turn; face next',
      '(8) Partner swing',
    ],
    [
      '(4) Balance ring',
      '(4) Petronella turn; face next',
      '(8) N2 neighbor swing',
    ],
  ],
);

/// Its second and third petronellas are in the shadow swing's hands fours.
final _petroSwing = _payload('14062', 'Petro Swing', 'Duple Minor - Improper', [
  ['(4) Balance ring', '(4) Petronella turn; face next', '(8) Shadow swing'],
  [
    '(4) Balance ring [with shadow]',
    '(4) Petronella turn',
    '(8) Neighbor swing',
  ],
  [
    '(4) Balance ring [with shadow]',
    '(4) Petronella turn; face next',
    '(8) Partner swing',
  ],
  ['(8) Men allemande left 1 & 1/2', '(8) Neighbor swing; face N2'],
]);

Formation _ok(Result<Formation, OpError> result) =>
    (result as Ok<Formation, OpError>).value;

void main() {
  for (final (payload, retriedAt) in [
    (_anotherSlice, 4),
    (_hidebehindReel, 3),
    (_petroSwing, 2),
  ]) {
    test('${payload['Name']} compiles from the shadows\' grouping', () async {
      final runs = await runCallersBoxPayload(jsonEncode(payload));
      final run = runs.single;
      expect(run.outcome, DanceOutcome.compiled, reason: '${run.detail}');
      expect(
        [
          for (final w in run.warnings)
            if (w.kind == WarningKind.shadowPhaseRetry) w.opIndex,
        ],
        [retriedAt],
      );
    });
  }

  group('shadowPhaseReadingAfter', () {
    final start = startingFormation(FormationType.dupleImproper, handsFour: 3);
    const shadowSwing = Swing(who: WhoSet.shadows);
    const shadowPass = PassThrough(who: WhoSet.shadows);

    test('is off outside withShadowPhaseKept', () {
      final over = toggleBandPhase(start);
      expect(shadowPhaseReadingAfter(shadowSwing, over, start), isNull);
      expect(shadowPhaseReadingAfter(shadowPass, start, start), isNull);
    });

    test('keeps the set one band phase over after a figure that chooses '
        'the shadows\' phase', () {
      final reading = withShadowPhaseKept(
        () => shadowPhaseReadingAfter(shadowSwing, start, start),
      );
      expect(reading, toggleBandPhase(start));
    });

    test('dances a pass through naming shadows one band phase over', () {
      final passed = _ok(shadowPass.apply(start));
      final reading = withShadowPhaseKept(
        () => shadowPhaseReadingAfter(shadowPass, start, passed),
      );
      expect(reading, _ok(shadowPass.apply(toggleBandPhase(start))));
      expect(reading, isNot(passed));
      expect(isShiftedBandPhase(reading!), isTrue);
    });

    test('has no reading for a figure that names no shadows, or a diagonal '
        'pass through', () {
      withShadowPhaseKept(() {
        expect(
          shadowPhaseReadingAfter(
            const Swing(who: WhoSet.partners),
            start,
            start,
          ),
          isNull,
        );
        expect(
          shadowPhaseReadingAfter(
            const PassThrough(dir: Direction.along),
            start,
            start,
          ),
          isNull,
        );
        expect(
          shadowPhaseReadingAfter(
            const PassThrough(dir: Direction.leftDiagonal, who: WhoSet.shadows),
            start,
            start,
          ),
          isNull,
        );
      });
    });
  });
}
