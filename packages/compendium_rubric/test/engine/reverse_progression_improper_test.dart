import 'dart:convert';

import 'package:compendium_rubric/compendium_rubric.dart';
import 'package:test/test.dart';

/// Reverse Progression Improper *(Hudson's note on Galena, Caller's Box #6982,
/// 2026-12-05: "This is marked as reverse progression improper - that means B
/// and C are next neighbors. Couples wait out on the ends Indecent, with the
/// lark on the right and the robin on the left")*.
const _type = FormationType.reverseProgressionImproper;

List<String> _after(int count, {int handsFour = 2}) => ProgressionCriterion(
  count: count,
).expected(startingFormation(_type, handsFour: handsFour)).toRolesNotation();

/// The Caller's Box fields the bridge reads, for two dances the formation
/// reaches: Galena (#6982, Single) and Retrograde Rotunda (#18706, Double).
Map<String, Object?> _record(
  String id,
  String name,
  String progression,
  String detail,
  Map<String, List<String>> phrases,
) => {
  'ID': id,
  'Name': name,
  'Permission': 'full',
  'FormationBase': 'Duple Minor - Reverse progression improper',
  'FormationDetail': detail,
  'Progression': progression,
  'phrases': [
    for (final MapEntry(:key, :value) in phrases.entries)
      {'name': key, 'figures': value},
  ],
};

final _galena = _record('6982', 'Galena', 'Single', '; Wave of four (NR,WL)', {
  'A1': [
    '(4) Balance wave of four (NR,WL)',
    '(4) Slide right (past N)',
    '(4) Balance wave of four (NL,MR)',
    '(4) Slide left (past N)',
  ],
  'A2': [
    '(2) Neighbor allemande right 1/2',
    '(2) Walk forward to N2',
    '(12) N2 neighbor swing',
  ],
  'B1': ['(6) Circle left 3/4 [with N2]', '(10) Partner swing'],
  'B2': [
    '(8) Circle left 3/4 [with N2]',
    '(8) N2 neighbor do-si-do 1 & 1/4; form wave of four',
  ],
});

final _retrogradeRotunda = _record(
  '18706',
  'Retrograde Rotunda',
  'Double',
  '',
  {
    'A1': [
      '(4) Circle left 1/2',
      '(4) Ones arch, twos dive',
      '(8) N2 neighbor swing',
    ],
    'A2': [
      '(4) Circle left 1/2 [with N2]',
      '(4) Ones arch, twos dive',
      '(8) N3 neighbor swing',
    ],
    'B1': ['(16) Ricochet hey (ML;PR;WL;N3R;ML;PR;W ricochet)'],
    'B2': [
      '(8) Partner swing',
      '(4) Balance ring [with N3]',
      '(4) Petronella turn',
    ],
  },
);

void main() {
  group('Reverse Progression Improper start', () {
    final formation = startingFormation(_type, handsFour: 2);

    test('stands as Duple Improper does', () {
      expect(
        formation.toRolesNotation(),
        startingFormation(
          FormationType.dupleImproper,
          handsFour: 2,
        ).toRolesNotation(),
      );
      expect(formation.type, _type);
    });

    test('sends the 1s up and the 2s down, so B and C are next neighbours', () {
      for (final id in formation.dancers.keys) {
        final number = formation.stateOf(id).number;
        expect(
          travelDirection(formation, id),
          number == CoupleNumber.one ? -1 : 1,
          reason: '$id',
        );
      }
    });

    test('takes #2 at the top, #1 at the bottom, crossed at both ends', () {
      expect(_type.topEndNumber, CoupleNumber.two);
      expect(_type.bottomEndNumber, CoupleNumber.one);
      expect(_type.topEndCrossed, isTrue);
      expect(_type.bottomEndCrossed, isTrue);
    });

    test('is read from the record spellings', () {
      for (final key in [
        'reverseProgressionImproper',
        'reverse_progression_improper',
        'Duple Minor - Reverse progression improper',
      ]) {
        expect(FormationType.fromKey(key), _type, reason: key);
      }
    });
  });

  group('Reverse Progression Improper progression', () {
    test('a single sends A out at the top and D out at the bottom', () {
      // A, a 1, runs off the top and waits as a 2; B and C trade; D, a 2,
      // runs off the bottom and waits as a 1. Both wait crossed, lark on the
      // right: c0 at the top facing down, c4 at the bottom facing up.
      expect(_after(1), [
        'L2-A . . . R2-A',
        'R1-C . . . L1-C',
        'L2-B . . . R2-B',
        'R1-D . . . L1-D',
      ]);
      final end = const ProgressionCriterion().expected(
        startingFormation(_type, handsFour: 2),
      );
      expect(waitingOutRows(end), [0, 3]);
    });

    test('a double brings the waiting couples back in by trading', () {
      expect(_after(2, handsFour: 3), [
        'R1-C . . . L1-C',
        'L2-A . . . R2-A',
        'R1-E . . . L1-E',
        'L2-B . . . R2-B',
        'R1-F . . . L1-F',
        'L2-D . . . R2-D',
      ]);
      final end = const ProgressionCriterion(
        count: 2,
      ).expected(startingFormation(_type, handsFour: 3));
      expect(waitingOutRows(end), isEmpty);
    });
  });

  group('Reverse Progression Improper triple', () {
    test('a third round sends C and D out through the usual change-over', () {
      expect(_after(3, handsFour: 3), [
        'L2-C . . . R2-C',
        'R1-E . . . L1-E',
        'L2-A . . . R2-A',
        'R1-F . . . L1-F',
        'L2-B . . . R2-B',
        'R1-D . . . L1-D',
      ]);
      final end = const ProgressionCriterion(
        count: 3,
      ).expected(startingFormation(_type, handsFour: 3));
      expect(waitingOutRows(end), [0, 5]);
    });
  });

  group('Caller\'s Box dances in Reverse Progression Improper', () {
    for (final (record, reason) in [
      (_galena, 'B and C swing as next neighbours'),
      (_retrogradeRotunda, 'a Double whose waiting couples trade back in'),
    ]) {
      test('${record['Name']} compiles: $reason', () async {
        final runs = await runCallersBoxPayload(jsonEncode(record));
        expect(
          runs.single.outcome,
          DanceOutcome.compiled,
          reason: '${runs.single.detail}',
        );
      });
    }
  });
}
