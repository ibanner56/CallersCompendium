// Guard tests for Hudson's answers on the Failing Core Dances positioning
// sheet (2026-12-21) and his card of 2026-12-22. Each dance is the Caller's
// Box record verbatim (permission `full`), kept under
// test/io/callersbox/failing_core/.
import 'dart:io';

import 'package:compendium_core/compendium_core.dart' as core;
import 'package:compendium_rubric/compendium_rubric.dart';
import 'package:test/test.dart';

String _record(String id) => File(
  'test/io/callersbox/failing_core/$id.json',
).readAsStringSync().replaceFirst('\uFEFF', '');

Future<DanceRun> _run(String payload, String id) async =>
    (await runCallersBoxPayload(payload, label: id)).single;

/// The figures the run assumed progressions on, in order.
List<int?> _assumedAt(DanceRun run) => [
  for (final w in run.warnings)
    if (w.kind == WarningKind.assumedProgression) w.opIndex,
];

/// Whether [run] compiled as the near miss with only end couples' numbers
/// off.
bool _endNumbersOff(DanceRun run) => run.warnings.any(
  (w) =>
      w.kind == WarningKind.endCoupleChangedOver &&
      (w.detail ?? '').contains('1/2 numbers in the end hands fours differ'),
);

Future<core.Dance> _danced(String id) async {
  final adapter = core.CallersBoxAdapter();
  final found = await adapter.discover(
    core.ImportRequest(payload: _record(id)),
  );
  return danceAsDanced(adapter.parse(await adapter.fetch(found.single)));
}

void main() {
  test('Happy Jew Queer (#18425) compiles as a near miss, only the end '
      'couples\' numbers off (Hudson\'s card, 2026-12-22)', () async {
    final run = await _run(_record('18425'), '18425');

    expect(run.outcome, DanceOutcome.compiled, reason: '$run');
    expect(_endNumbersOff(run), isTrue, reason: '$run');
  });

  test('The Dance Gypsy (#10371), a line-of-four start in a Becket set, '
      'compiles through the Swingline Stapler', () async {
    final run = await _run(_record('10371'), '10371');

    expect(run.outcome, DanceOutcome.compiled, reason: '$run');
  });

  test('Weaving Together (#10865) compiles, both progressions on the '
      'two-place weave', () async {
    final run = await _run(_record('10865'), '10865');

    expect(run.outcome, DanceOutcome.compiled, reason: '$run');
    expect(_assumedAt(run), [5]);
    expect(_endNumbersOff(run), isTrue, reason: '$run');
  });

  test('Three of a Kind (#13706) compiles', () async {
    final run = await _run(_record('13706'), '13706');

    expect(run.outcome, DanceOutcome.compiled, reason: '$run');
    expect(_endNumbersOff(run), isTrue, reason: '$run');
  });

  group('Ups and Downs (#19710)', () {
    test(
      'compiles once 2B1 reads "face up", as Hudson says it should',
      () async {
        final fixed = _record(
          '19710',
        ).replaceFirst('Twos swing; face down', 'Twos swing; face up');
        expect(fixed, isNot(_record('19710')));

        final run = await _run(fixed, '19710');

        expect(run.outcome, DanceOutcome.compiled, reason: '$run');
      },
    );

    test('as recorded, it still refuses: only Hudson marks a record '
        'inaccurate', () async {
      final run = await _run(_record('19710'), '19710');

      expect(run.outcome, isNot(DanceOutcome.compiled), reason: '$run');
    });
  });

  group('neighbours without their numbers (withNumberlessNeighbours)', () {
    // One hands four of three 2s and a 1, as two diagonal chains leave a
    // Becket set: L-B across from R-D, R-F across from L-A.
    Formation unbalanced() => parseRolesNotation([
      'L2-B . . . R2-D',
      'R2-F . . . L1-A',
    ], type: FormationType.becketCw);

    const lb = DancerId(1, Role.lark);
    const rd = DancerId(3, Role.robin);

    test('two 2s are not neighbours by number', () {
      expect(unbalanced().stateOf(lb).number, CoupleNumber.two);
      expect(unbalanced().stateOf(rd).number, CoupleNumber.two);
      expect(whoMatches(unbalanced(), lb, rd, WhoSet.thirdNeighbors), isFalse);
    });

    test('read without numbers in an unbalanced hands four, they are', () {
      expect(
        withNumberlessNeighbours(
          () => whoMatches(unbalanced(), lb, rd, WhoSet.thirdNeighbors),
        ),
        isTrue,
      );
    });

    test('a balanced hands four still reads its numbers', () {
      // Two 1s and two 2s: L-B and R-D, both 2s, are no one's neighbours.
      final balanced = parseRolesNotation([
        'L2-B . . . R2-D',
        'R1-A . . . L1-C',
      ], type: FormationType.becketCw);
      expect(
        withNumberlessNeighbours(
          () => whoMatches(balanced, lb, rd, WhoSet.thirdNeighbors),
        ),
        isFalse,
      );
    });
  });

  group('the end-numbers near miss (Hudson\'s card, 2026-12-22)', () {
    Formation set(List<String> rows) =>
        parseRolesNotation(rows, type: FormationType.dupleImproper);
    // Three hands fours: A-B, C-D, E-F.
    final expected = set([
      'L1-A . . . R1-A',
      'L2-B . . . R2-B',
      'L1-C . . . R1-C',
      'L2-D . . . R2-D',
      'L1-E . . . R1-E',
      'L2-F . . . R2-F',
    ]);

    test('a whole end couple with the other number compiles, with a '
        'warning', () {
      final ended = set([
        'L2-A . . . R2-A',
        'L2-B . . . R2-B',
        'L1-C . . . R1-C',
        'L2-D . . . R2-D',
        'L1-E . . . R1-E',
        'L2-F . . . R2-F',
      ]);
      final result = judgeEnd(ended, expected);
      expect(result, isA<Compiled>(), reason: '$result');
      expect(
        result.warnings.map((w) => w.kind),
        contains(WarningKind.endCoupleChangedOver),
      );
    });

    test('one dancer of a couple with the other number does not', () {
      final ended = set([
        'L2-A . . . R1-A',
        'L2-B . . . R2-B',
        'L1-C . . . R1-C',
        'L2-D . . . R2-D',
        'L1-E . . . R1-E',
        'L2-F . . . R2-F',
      ]);
      expect(judgeEnd(ended, expected), isA<Mismatch>());
    });

    test('a couple in the middle hands four with the other number does '
        'not', () {
      final ended = set([
        'L1-A . . . R1-A',
        'L2-B . . . R2-B',
        'L2-C . . . R2-C',
        'L2-D . . . R2-D',
        'L1-E . . . R1-E',
        'L2-F . . . R2-F',
      ]);
      expect(judgeEnd(ended, expected), isA<Mismatch>());
    });
  });

  test('the two-leg weave note is two places only on the reading that '
      'makes it the progression', () async {
    final dance = await _danced('10865');
    Object? places(BridgedDance bridged) =>
        ((bridged.record['figures']! as List)[5] as Map)['params'] is Map
        ? (((bridged.record['figures']! as List)[5] as Map)['params']
              as Map)['places']
        : null;

    expect(places(bridgeCoreDance(dance, useDiagonalTradeReading: true)), 2);
    expect(places(bridgeCoreDance(dance)), isNull);
  });
}
