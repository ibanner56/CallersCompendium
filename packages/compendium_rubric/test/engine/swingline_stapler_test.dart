// The Swingline Stapler (docs/fundamentals.md §10.10, user-ruled
// 2026-12-04): a dance that starts in a line of four and ends with a swing
// starts from where that swing, finishing facing the line's way, leaves the
// improper start. Tried once over the whole dance after it fails.
import 'package:compendium_core/compendium_core.dart' as core;
import 'package:compendium_core/testing.dart' as core_test;
import 'package:compendium_rubric/compendium_rubric.dart';
import 'package:test/test.dart';

Formation _improper() => parseRolesNotation(const [
  'R1-A . . . L1-A',
  'L2-B . . . R2-B',
], type: FormationType.dupleImproper);

Formation _stapled(Swing swing) {
  final result = swing.staplerStart(_improper());
  expect(result, isA<Ok<Formation, OpError>>(), reason: '$result');
  return (result as Ok<Formation, OpError>).value;
}

Map<String, Object?> _fig(String move, Map<String, Object?> params) => {
  'schemaVersion': 1,
  'move': move,
  'params': params,
};

/// Lazy Sunday (The Caller's Box 17938), as the importer reads it under the
/// Stapler: its record starts "Line of four facing down (M1-W2-M2-W1)" and
/// ends with a next-neighbour swing, here given the line's facing.
Dance _lazySunday() {
  final parsed = parseDance({
    'title': 'Lazy Sunday',
    'form': 'contra',
    'formation': {'shape': 'dupleImproper'},
    'progression': 'single',
    'figures': [
      _fig('down_the_hall', {'ender': 'turnAlone'}),
      _fig('up_the_hall', {'ender': 'none'}),
      _fig('gate', {
        'pair': 'neighbors',
        'direction': 'mirror',
        'travel': 0.5,
        'whom': 'ones',
      }),
      _fig('down_the_hall', {'ender': 'turnAlone'}),
      _fig('up_the_hall', {'ender': 'bendTheLine'}),
      _fig('hey', {
        'length': 'full',
        'pass1': 'role2s',
        'shoulder': 'right',
        'pass2': 'partners',
      }),
      _fig('star', {'hand': 'left', 'places': 4}),
      {
        ..._fig('swing', {'who': 'nextNeighbors', 'endFacing': 'down'}),
        'progression': true,
      },
    ],
  });
  if (parsed is! Ok<Dance, DanceParseError>) throw StateError('$parsed');
  return parsed.value;
}

core.Dance _cbDance({
  required String detail,
  required List<core.Figure> figures,
}) {
  final now = DateTime.utc(2020);
  return core.Dance(
    id: 'stapler-under-test',
    title: 'stapler under test',
    formation: core.Formation(
      core.FormationShape.dupleImproper,
      detail: detail,
    ),
    progression: core.Progression.single,
    figures: figures,
    createdAt: now,
    updatedAt: now,
  );
}

core.Figure _swing(Map<String, Object?> params, {String? note}) =>
    core_test.testFigure(move: 'swing', params: params, note: note);

void main() {
  group('Swing.staplerStart', () {
    test('a side pair swing leaves the line facing decides', () {
      // Neighbours stand on the side lines of the improper start, so they
      // swing into the halves of the line; facing down puts the larks on
      // the dancers' left, the higher column, which leaves the twos in the
      // centre: M1-W2-M2-W1 read from c4, as Caller's Box states it.
      final line = _stapled(
        const Swing(who: WhoSet.nextNeighbors, face: FaceDirection.down),
      );
      expect(line.toRolesNotation(), ['R1-A L2-B . R2-B L1-A', '. . . . .']);
    });

    test('the ones swinging end in the centre, the twos on their sides', () {
      final line = _stapled(
        const Swing(who: WhoSet.ones, face: FaceDirection.down),
      );
      expect(line.toRolesNotation(), ['L2-B R1-A . L1-A R2-B', '. . . . .']);
      for (final state in line.dancers.values) {
        expect(state.facing, Facing.down);
      }
    });

    test('the twos swinging facing up end in the centre of the bottom row', () {
      final line = _stapled(
        const Swing(who: WhoSet.twos, face: FaceDirection.up),
      );
      expect(line.toRolesNotation(), ['. . . . .', 'R1-A L2-B . R2-B L1-A']);
    });

    test('a same-role swing and an across finish are refused', () {
      expect(
        const Swing(
          who: WhoSet.role1s,
          face: FaceDirection.down,
        ).staplerStart(_improper()),
        isA<Err<Formation, OpError>>(),
      );
      expect(
        const Swing(who: WhoSet.neighbors).staplerStart(_improper()),
        isA<Err<Formation, OpError>>(),
      );
    });
  });

  group('compile under the Stapler', () {
    test('Lazy Sunday lands elsewhere from the improper start', () {
      expect(compile(_lazySunday()), isNot(isA<Compiled>()));
    });

    test('and compiles from the line its last swing leaves', () {
      final result = withSwinglineStapler(
        FaceDirection.down,
        () => compile(_lazySunday()),
      );
      expect(result, isA<Compiled>(), reason: '$result');
    });

    test('a dance that does not end with a swing is not stapled', () {
      final parsed = parseDance({
        'title': 'star last',
        'form': 'contra',
        'formation': {'shape': 'dupleImproper'},
        'progression': 'single',
        'figures': [
          {
            ..._fig('swing', {'who': 'neighbors', 'endFacing': 'down'}),
            'progression': true,
          },
          _fig('star', {'hand': 'left', 'places': 4}),
        ],
      });
      final dance = (parsed as Ok<Dance, DanceParseError>).value;
      final plain = compile(dance);
      final stapled = withSwinglineStapler(
        FaceDirection.down,
        () => compile(dance),
      );
      expect(stapled.toString(), plain.toString());
    });
  });

  group('stapleLineFacing', () {
    test('reads the line facing a dance ending with a swing starts in', () {
      final dance = _cbDance(
        detail: 'Line of four facing down (M1-W2-M2-W1)',
        figures: [
          core.Figure(move: 'star', params: const {'hand': 'left'}),
          _swing(const {'who': 'nextNeighbors'}, note: 'face down'),
        ],
      );
      expect(stapleLineFacing(dance), FaceDirection.down);
    });

    test('is null with no line of four, or no swing last', () {
      expect(
        stapleLineFacing(
          _cbDance(
            detail: '',
            figures: [
              _swing(const {'who': 'partners'}),
            ],
          ),
        ),
        isNull,
      );
      expect(
        stapleLineFacing(
          _cbDance(
            detail: 'Line of four facing up (M1-W2-M2-W1)',
            figures: [
              _swing(const {'who': 'partners'}),
              core.Figure(move: 'star', params: const {'hand': 'left'}),
            ],
          ),
        ),
        isNull,
      );
    });

    test('is null when the last swing states another finishing facing', () {
      final dance = _cbDance(
        detail: 'Line of four facing down (M1-W2-M2-W1)',
        figures: [
          _swing(const {'who': 'twos'}, note: 'face up'),
        ],
      );
      expect(stapleLineFacing(dance), isNull);
    });

    test('gives the unstated last swing the line facing when bridged', () {
      final dance = _cbDance(
        detail: 'Line of four facing down (M1-W2-M2-W1)',
        figures: [
          _swing(const {'who': 'partners'}),
          core.Figure(
            move: 'swing',
            params: const {'who': 'nextNeighbors'},
            progression: true,
          ),
        ],
      );
      List<Object?> endFacings(BridgedDance bridged) => [
        for (final figure in bridged.record['figures']! as List)
          ((figure as Map)['params'] as Map)['endFacing'],
      ];
      expect(endFacings(bridgeCoreDance(dance)), [null, null]);
      expect(
        withSwinglineStapler(
          FaceDirection.down,
          () => endFacings(bridgeCoreDance(dance)),
        ),
        [null, 'down'],
      );
    });
  });
}
