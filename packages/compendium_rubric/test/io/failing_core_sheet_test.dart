// Guard tests for Hudson's answers on the Failing Core Dances positioning
// sheet (2026-12-21) and his 1/2-numbers ruling of 2026-12-22. Each dance is the Caller's
// Box record verbatim (permission `full`), kept under
// test/io/callersbox/failing_core/.
import 'dart:io';

import 'package:compendium_core/compendium_core.dart' as core;
import 'package:compendium_core/testing.dart' as core_test;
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

/// Whether [run] carries no near-miss warning: with only 1/2 numbers off,
/// the dance is a plain pass (Hudson, 2026-12-22).
bool _noEndWarning(DanceRun run) => !run.warnings.any(
  (w) =>
      w.kind == WarningKind.endCoupleChangedOver ||
      w.kind == WarningKind.endedColumnOffset,
);

Future<core.Dance> _danced(String id) async {
  final adapter = core.CallersBoxAdapter();
  final found = await adapter.discover(
    core.ImportRequest(payload: _record(id)),
  );
  return danceAsDanced(adapter.parse(await adapter.fetch(found.single)));
}

void main() {
  test('Happy Jew Queer (#18425) compiles with the end couples\' numbers '
      'right: the couple round each end takes its line\'s number', () async {
    final run = await withExactEnds(
      () => _run(_record('18425'), '18425'),
    ).result;

    expect(run.outcome, DanceOutcome.compiled, reason: '$run');
    expect(_noEndWarning(run), isTrue, reason: '$run');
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
    expect(_noEndWarning(run), isTrue, reason: '$run');
  });

  test('Three of a Kind (#13706) compiles with the end couples\' numbers '
      'right', () async {
    final run = await withExactEnds(
      () => _run(_record('13706'), '13706'),
    ).result;

    expect(run.outcome, DanceOutcome.compiled, reason: '$run');
    expect(_noEndWarning(run), isTrue, reason: '$run');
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

  group('only 1/2 numbers off is a pass (Hudson, 2026-12-22)', () {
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

    test('an end couple with the other number compiles, with no warning', () {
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
      expect(result.warnings, isEmpty);
    });

    test('numbers off anywhere, even within one couple, compile', () {
      final ended = set([
        'L2-A . . . R1-A',
        'L2-B . . . R2-B',
        'L2-C . . . R2-C',
        'L1-D . . . R2-D',
        'L1-E . . . R1-E',
        'L2-F . . . R2-F',
      ]);
      final result = judgeEnd(ended, expected);
      expect(result, isA<Compiled>(), reason: '$result');
      expect(result.warnings, isEmpty);
    });

    test('a couple out of place still does not, whatever the numbers', () {
      // C and D trade rows: the numbers match the rows, the letters do not.
      final ended = set([
        'L1-A . . . R1-A',
        'L2-B . . . R2-B',
        'L1-D . . . R1-D',
        'L2-C . . . R2-C',
        'L1-E . . . R1-E',
        'L2-F . . . R2-F',
      ]);
      expect(judgeEnd(ended, expected), isA<Mismatch>());
    });

    test('under withExactEnds it is a mismatch, and the run says why', () {
      final ended = set([
        'L2-A . . . R2-A',
        'L2-B . . . R2-B',
        'L1-C . . . R1-C',
        'L2-D . . . R2-D',
        'L1-E . . . R1-E',
        'L2-F . . . R2-F',
      ]);
      final run = withExactEnds(() => judgeEnd(ended, expected));
      expect(run.result, isA<Mismatch>());
      expect(run.refusedNumbersOnly, isTrue);
      expect(
        withExactEnds(() => judgeEnd(expected, expected)).refusedNumbersOnly,
        isFalse,
      );
    });
  });

  group('the two-place weave', () {
    test('in an improper set, each pass is the one-place weave', () {
      final start = startingFormation(
        FormationType.dupleImproper,
        handsFour: 3,
      );
      Formation weave(List<Operation> steps) {
        var formation = start;
        for (final step in steps) {
          formation = (step.apply(formation) as Ok<Formation, OpError>).value;
        }
        return formation;
      }

      expect(
        weave(const ZigZag(places: 2).progressionSteps.toList()),
        weave(const [ZigZag(), ZigZag()]),
      );
    });

    test('in a Becket set, a first pass from the shifted bands is refused, '
        'not guessed', () {
      final shifted = toggleBandPhase(
        startingFormation(FormationType.becketCw, handsFour: 3),
      );
      expect(isShiftedBandPhase(shifted), isTrue);

      final result = const ZigZag(
        places: 2,
      ).progressionSteps.first.apply(shifted);
      expect(
        result,
        isA<Err<Formation, OpError>>().having(
          (e) => e.error.kind,
          'kind',
          ErrorKind.unsupportedParam,
        ),
      );
    });
  });

  test('a first-shadows roll away never rolls partners, even at an end', () {
    // Each side column of the top hands four holds one couple's lark and
    // robin: partners, not shadows.
    final partnered = parseRolesNotation([
      'L1-A . . . L1-B',
      'R1-A . . . R1-B',
      'L2-C . . . R2-C',
      'L2-D . . . R2-D',
    ], type: FormationType.dupleImproper);
    expect(RollAway.firstShadowRollPairs(partnered), isNull);
  });

  test('the two-leg weave note is two places only on the reading that '
      'makes it the progression', () async {
    final imported = await _danced('10865');
    final weave = decodedFigures(imported)![5];
    expect(weave.params['places'], 2);

    // The same dance imported before 2026-12-29, when the import kept the two
    // legs only as a note.
    final dance = imported.copyWith(
      figures: [
        for (final (i, f) in decodedFigures(imported)!.indexed)
          i == 5
              ? core_test.testFigure(
                  move: 'zig_zag',
                  params: {'beats': ?weave.params['beats']},
                  note: 'R;L to S1; L;R to partner',
                )
              : f,
      ],
    );
    Object? places(BridgedDance bridged) =>
        ((bridged.record['figures']! as List)[5] as Map)['params'] is Map
        ? (((bridged.record['figures']! as List)[5] as Map)['params']
              as Map)['places']
        : null;

    expect(places(bridgeCoreDance(dance, useDiagonalTradeReading: true)), 2);
    expect(places(bridgeCoreDance(dance)), isNull);

    // Flagged as the progression, it weaves two places; with another figure
    // flagged too, it stays one place.
    core.Dance flagged(Set<int> at) => dance.copyWith(
      figures: [
        for (final (i, f) in decodedFigures(dance)!.indexed)
          f.copyWith(progression: at.contains(i)),
      ],
    );
    expect(places(bridgeCoreDance(flagged({5}))), 2);
    expect(places(bridgeCoreDance(flagged({0, 5}))), isNull);
  });

  group('right hand high, left hand low (Hudson, 2026-12-22)', () {
    Map<Object?, Object?> hallParams(BridgedDance bridged, String move) =>
        ((bridged.record['figures']! as List)
                .cast<Map<Object?, Object?>>()
                .firstWhere((f) => f['move'] == move)['params'])!
            as Map<Object?, Object?>;

    test('Quern of the Century (#9721) compiles', () async {
      final run = await _run(_record('9721'), '9721');

      expect(run.outcome, DanceOutcome.compiled, reason: '$run');
    });

    test('the ender, not the note, says who raises the hand', () async {
      // "Man one right hand high and left hand low || Man two turn alone";
      // Cross Current's note has another clause before it ("with N2; ...").
      for (final id in ['9721', '19284']) {
        final params = hallParams(
          bridgeCoreDance(await _danced(id)),
          'down_the_hall',
        );
        expect(params['ender'], 'rightHandHigh', reason: id);
        expect(params, isNot(contains('raisedBy')), reason: id);
      }

      // Notes must not affect compilation (the maintainer, 2026-12-22): a
      // note naming the other role, or none at all, changes nothing.
      final dance = await _danced('9721');
      HallFigure walk(String? note) =>
          (parseDance(
                    bridgeCoreDance(
                      dance.copyWith(
                        figures: [
                          for (final f in decodedFigures(dance)!)
                            f.move == 'down_the_hall'
                                ? f.copyWith(note: note)
                                : f,
                        ],
                      ),
                      useNextNeighborsFallback: true,
                    ).record,
                  )
                  as Ok<Dance, DanceParseError>)
              .value
              .figures
              .map((f) => f.operation)
              .whereType<DownTheHall>()
              .single;
      for (final note in ['', 'role2 one right hand high and left hand low']) {
        expect(walk(note).ender, HallEnder.rightHandHigh, reason: note);
      }
    });

    test(
      'Quern\'s figures 10 and 11 land where Hudson\'s grids put them',
      () async {
        // The reading the run compiles on: progression by the first N2.
        final bridged = bridgeCoreDance(
          await _danced('9721'),
          useNextNeighborsFallback: true,
        );
        final dance =
            (parseDance(bridged.record) as Ok<Dance, DanceParseError>).value;
        var state = dance.instantiate();
        final fold = FigureFold();
        final after = <List<String>>[];
        for (var i = 0; i < dance.figures.length; i++) {
          final step = fold.step(dance.figures[i], state, index: i);
          expect(
            step,
            isA<Ok<Formation, OpError>>(),
            reason: 'figure ${i + 1}',
          );
          state = (step as Ok<Formation, OpError>).value;
          // Numbers are not compared (Hudson, 2026-12-22).
          after.add([
            for (final row in state.toRolesNotation())
              row.replaceAll(RegExp('[12]'), ''),
          ]);
        }
        // Hudson's grid after the down the hall (figure 10): A and F out, the
        // robins traded in each line, everyone facing up.
        expect(after[9], [
          'L-A . . . R-A',
          '. . . . .',
          'R-C L-B . R-B L-C',
          '. . . . .',
          'R-E L-D . R-D L-E',
          'R-F . . . L-F',
        ]);
        // And after the up the hall and bend the line (figure 11).
        expect(after[10], [
          'L-A . . . R-A',
          'R-C . . . L-C',
          'L-B . . . R-B',
          'R-E . . . L-E',
          'L-D . . . R-D',
          'R-F . . . L-F',
        ]);
        expect(
          state.dancers.keys
              .where((id) => state.stateOf(id).position.row == 2)
              .map((id) => state.stateOf(id).facing)
              .toSet(),
          {Facing.acrossEast, Facing.acrossWest},
        );
      },
    );
  });
}
