import 'dart:convert';

import 'package:compendium_core/compendium_core.dart' as core;
import 'package:compendium_rubric/compendium_rubric.dart';
import 'package:test/test.dart';

/// The long line down the centre that a star promenade a quarter past leaves
/// (`docs/fundamentals.md` §8.5.16), from Hudson's grids on the Wave Turns
/// sheet for "There is no Way to Peace; Peace is the Way" (Caller's Box
/// 10821). The rules are the agent's reading of those grids.

Formation _becket(List<String> rows, Map<String, Facing> facing) {
  final set = parseRolesNotation(rows, type: FormationType.becketCw);
  return set.withUpdates({
    for (final entry in set.dancers.entries)
      if (facing.containsKey('${entry.key}'))
        entry.key: entry.value.copyWith(facing: facing['${entry.key}']),
  });
}

Formation _ok(Operation op, Formation input) {
  final result = op.apply(input);
  expect(result, isA<Ok<Formation, OpError>>(), reason: '$op: $result');
  return (result as Ok<Formation, OpError>).value;
}

Map<String, Facing> _facings(Formation state) => {
  for (final entry in state.dancers.entries) '${entry.key}': entry.value.facing,
};

const _robinsRight = StarPromenade(
  who: WhoSet.partners,
  turn: 0.75,
  centre: WhoSet.role2s,
  centreHand: Hand.right,
);

const _larksLeft = StarPromenade(
  who: WhoSet.partners,
  turn: 0.75,
  centre: WhoSet.role1s,
  centreHand: Hand.left,
);

/// The set after the robins' allemande 1½, before the star promenades.
final _sides = _becket(const [
  'L1-A . . . R2-B',
  'R1-A . . . L2-B',
  'L1-C . . . R2-D',
  'R1-C . . . L2-D',
], const {});

/// "There is no Way to Peace; Peace is the Way" (Caller's Box 10821).
final _noWayToPeace = {
  'ID': '10821',
  'Name': '"There is no Way to Peace; Peace is the Way"',
  'Permission': 'full',
  'FormationBase': 'Duple Minor - Becket',
  'FormationDetail': '',
  'Progression': 'Single',
  'phrases': [
    {
      'name': 'A1',
      'figures': ['(8) Women do-si-do', '(8) Partner swing'],
    },
    {
      'name': 'A2',
      'figures': ['(8) Men allemande left 1 & 1/2', '(8) Neighbor swing'],
    },
    {
      'name': 'B1',
      'figures': [
        '(8) In long lines, go forward and back',
        '(8) Women allemande right 1 & 1/2',
      ],
    },
    {
      'name': 'B2',
      'figures': [
        '(6) Partner star promenade 3/4 (WR)',
        '(6) Partner star promenade 3/4 (ML) [with N2]',
        '(4) Partner butterfly whirl counterclockwise',
      ],
    },
  ],
};

Future<DanceRun> _run(Map<String, Object?> record) async {
  final adapter = core.CallersBoxAdapter();
  final records = await adapter.discover(
    core.ImportRequest(payload: jsonEncode(record)),
  );
  return runCoreDance(adapter.parse(await adapter.fetch(records.single)));
}

void main() {
  group('a star promenade a quarter past', () {
    test("goes into the line as Hudson drew it, each couple in one row", () {
      final line = _ok(_robinsRight, _sides);
      expect(line.toRolesNotation(), const [
        '. . L2-B R2-B .',
        '. R1-A L1-A . .',
        '. . L2-D R2-D .',
        '. R1-C L1-C . .',
      ]);
      expect(_facings(line), {
        'L-A': Facing.acrossWest,
        'R-A': Facing.acrossWest,
        'L-B': Facing.acrossEast,
        'R-B': Facing.acrossEast,
        'L-C': Facing.acrossWest,
        'R-C': Facing.acrossWest,
        'L-D': Facing.acrossEast,
        'R-D': Facing.acrossEast,
      });
    });

    test('comes out one grouping over when the next star turns the other '
        'way, the ends waiting out', () {
      final out = _ok(_larksLeft, _ok(_robinsRight, _sides));
      expect(out.toRolesNotation(), const [
        'R2-B . . . L2-B',
        'L2-D . . . R1-A',
        'R2-D . . . L1-A',
        'L1-C . . . R1-C',
      ]);
      expect(
        [
          for (final row in [0, 1, 2, 3])
            out.stateOf(out.dancersInRow(row).first).waitingOut,
        ],
        [true, false, false, true],
      );
      expect(handsFourBands(out), [(topRow: 1, bottomRow: 2)]);
    });

    test('comes back home when the next star turns the same way', () {
      final back = _ok(
        const StarPromenade(
          who: WhoSet.partners,
          turn: 0.25,
          centre: WhoSet.role2s,
          centreHand: Hand.right,
        ),
        _ok(_robinsRight, _sides),
      );
      expect(back.toRolesNotation(), const [
        'L1-A . . . R2-B',
        'R1-A . . . L2-B',
        'L1-C . . . R2-D',
        'R1-C . . . L2-D',
      ]);
      expect(back.dancers.values.any((state) => state.waitingOut), isFalse);
    });

    test('counter-clockwise a quarter, faces each couple the other way, as '
        'Hudson drew Whipped Butter', () {
      final line = _ok(
        const StarPromenade(
          who: WhoSet.partners,
          turn: 0.25,
          centre: WhoSet.role2s,
          centreHand: Hand.left,
        ),
        _sides,
      );
      expect(line.toRolesNotation(), const [
        '. R2-B L2-B . .',
        '. . L1-A R1-A .',
        '. R2-D L2-D . .',
        '. . L1-C R1-C .',
      ]);
      expect(
        line.stateOf(line.dancersInRow(0).first).facing,
        Facing.acrossWest,
      );
    });

    test('is refused for a star of other than partners, or a centre that is '
        'no role', () {
      for (final op in const [
        StarPromenade(
          who: WhoSet.neighbors,
          turn: 0.75,
          centre: WhoSet.role2s,
          centreHand: Hand.right,
        ),
        StarPromenade(
          who: WhoSet.partners,
          turn: 0.75,
          centre: WhoSet.partners,
          centreHand: Hand.right,
        ),
      ]) {
        expect(op.apply(_sides), isA<Err<Formation, OpError>>(), reason: '$op');
      }
    });

    test('every other figure is refused while the set stands in the line', () {
      final line = _ok(_robinsRight, _sides);
      for (final op in const [
        Swing(who: WhoSet.partners),
        ButterflyWhirl(),
        StarPromenade(who: WhoSet.partners, turn: 0.5),
        Meanwhile([Swing(who: WhoSet.partners)]),
        Allemande(who: WhoSet.role2s, turn: 0.5, amongNeighbours: 1),
      ]) {
        final result = op.apply(line);
        expect(result, isA<Err<Formation, OpError>>(), reason: '$op: $result');
        expect(
          '$result',
          contains('long line down the centre'),
          reason: '$op refused for another reason',
        );
      }
    });

    test('out of the line, a set that would leave a couple out of a star '
        'in line with row 0 is refused', () {
      // Six rows, the ends already waiting out after the progression; a
      // second star turning the same way pairs rows 2 and 3, leaving rows 1
      // and 4 without a star inside the set.
      final line = _ok(
        _robinsRight,
        _becket(const [
          'L1-A . . . R2-B',
          'R1-A . . . L2-B',
          'L1-C . . . R2-D',
          'R1-C . . . L2-D',
          'L1-E . . . R2-F',
          'R1-E . . . L2-F',
        ], const {}),
      );
      final ended = line.withUpdates({
        for (final row in [0, 5])
          for (final id in line.dancersInRow(row))
            id: line.stateOf(id).copyWith(waitingOut: true),
      });
      final result = _robinsRight.apply(ended);
      expect(result, isA<Err<Formation, OpError>>(), reason: '$result');
    });

    test('is still refused when the record states no centre', () {
      final result = const StarPromenade(
        who: WhoSet.partners,
        turn: 0.75,
      ).apply(_sides);
      expect(result, isA<Err<Formation, OpError>>());
    });

    test(
      'a dance that ends in the line is deferred, not judged settled',
      () async {
        final phrases = [
          for (final phrase in _noWayToPeace['phrases']! as List<Object?>)
            Map<String, Object?>.of(phrase! as Map<String, Object?>),
        ];
        phrases.last['figures'] = ['(6) Partner star promenade 3/4 (WR)'];
        final run = await _run({..._noWayToPeace, 'phrases': phrases});
        expect(
          run.outcome,
          DanceOutcome.figureRefused,
          reason: '${run.detail}',
        );
        expect('${run.detail}', contains('ending in the long line'));
      },
    );

    test('There is no Way to Peace compiles, progressing on its first star '
        'promenade', () async {
      final run = await _run(_noWayToPeace);
      expect(run.outcome, DanceOutcome.compiled, reason: '${run.detail}');
      expect(
        run.warnings
            .where((warning) => warning.kind == WarningKind.assumedProgression)
            .map((warning) => warning.opIndex),
        [6],
      );
    });
  });
}
