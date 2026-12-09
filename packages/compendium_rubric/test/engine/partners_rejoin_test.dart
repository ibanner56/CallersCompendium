import 'dart:convert';

import 'package:compendium_rubric/compendium_rubric.dart';
import 'package:compendium_rubric/src/engine/end_effects.dart';
import 'package:test/test.dart';

/// Stranded partners rejoin at the ends (`docs/fundamentals.md` §10.7.2),
/// from Hudson's positions for The Law Firm of Rob and Sue (Caller's Box
/// #7214, 2026-12-05).
final _lawFirm = {
  'ID': '7214',
  'Name': 'The Law Firm of Rob and Sue',
  'Permission': 'full',
  'FormationBase': 'Duple Minor - Improper',
  'FormationDetail': '',
  'Progression': 'Single',
  'phrases': [
    {
      'name': 'A1',
      'figures': ['(8) Neighbor right shoulder round', '(8) Neighbor swing'],
    },
    {
      'name': 'A2',
      'figures': [
        '(2) Shift left with neighbor',
        '(6) Star right 3/4 [with shadow S1]',
        '(6) S1 shadow allemande right 1',
        '(2) Pass through along (PL)',
      ],
    },
    {
      'name': 'B1',
      'figures': ['(6) S-1 shadow allemande left 1', '(10) Partner swing'],
    },
    {
      'name': 'B2',
      'figures': [
        '(4) Balance ring',
        '(4) Petronella turn',
        '(4) Balance ring',
        '(4) Pass through along (NR)',
      ],
    },
  ],
};

const _ra = DancerId(0, Role.robin);
const _la = DancerId(0, Role.lark);
const _lb = DancerId(1, Role.lark);
const _rb = DancerId(1, Role.robin);

/// A two-hands-four Duple Improper start with A's robin and B's lark alone
/// in the top row, both waiting out, B's robin and A's lark below them.
Formation _stranded({bool bothWaiting = true, bool partnersSwapped = false}) {
  final start = startingFormation(FormationType.dupleImproper, handsFour: 2);
  DancerState at(DancerId id, int row, int col, {required bool out}) =>
      start.stateOf(id).copyWith(position: Position(row, col), waitingOut: out);
  return start.withUpdates({
    _ra: at(_ra, 0, 0, out: true),
    _lb: at(_lb, 0, 4, out: bothWaiting),
    _rb: at(_rb, 1, partnersSwapped ? 4 : 0, out: false),
    _la: at(_la, 1, partnersSwapped ? 0 : 4, out: false),
  });
}

void main() {
  group('partnersRejoinAtEnds', () {
    test('trades the pair beside their partners and clears the marks', () {
      final rejoined = partnersRejoinAtEnds(_stranded())!;
      expect(rejoined.stateOf(_lb).position, const Position(0, 0));
      expect(rejoined.stateOf(_ra).position, const Position(0, 4));
      expect(waitingOutRows(rejoined), isEmpty);
    });

    test('leaves a row where only one of the two waits out', () {
      expect(partnersRejoinAtEnds(_stranded(bothWaiting: false)), isNull);
    });

    test('leaves a set with a whole middle row waiting out', () {
      final stranded = _stranded();
      expect(
        partnersRejoinAtEnds(
          stranded.withUpdates({
            for (final id in stranded.dancersInRow(2))
              id: stranded.stateOf(id).copyWith(waitingOut: true),
          }),
        ),
        isNull,
      );
    });

    test('leaves a pair whose partner is waiting out too', () {
      final stranded = _stranded();
      expect(
        partnersRejoinAtEnds(
          stranded.withUpdates({
            _la: stranded.stateOf(_la).copyWith(waitingOut: true),
          }),
        ),
        isNull,
      );
    });

    test('leaves a pair whose partners are not straight along the column', () {
      expect(partnersRejoinAtEnds(_stranded(partnersSwapped: true)), isNull);
    });

    test('leaves a Becket set, whose petronella end pairs come back later', () {
      final becket = _stranded();
      expect(
        partnersRejoinAtEnds(
          Formation(
            type: FormationType.becketCw,
            rowCount: becket.rowCount,
            dancers: becket.dancers,
          ),
        ),
        isNull,
      );
    });

    test('leaves a start with nobody waiting out', () {
      expect(
        partnersRejoinAtEnds(
          startingFormation(FormationType.dupleImproper, handsFour: 2),
        ),
        isNull,
      );
    });
  });

  test(
    'The Law Firm of Rob and Sue compiles with its ends rejoining',
    () async {
      final runs = await runCallersBoxPayload(jsonEncode(_lawFirm));
      final run = runs.single;
      expect(run.outcome, DanceOutcome.compiled, reason: '${run.detail}');
      expect(
        run.warnings.any(
          (w) => '${w.detail}'.contains('beside their partners'),
        ),
        isTrue,
        reason: '${run.warnings}',
      );
    },
  );
}
