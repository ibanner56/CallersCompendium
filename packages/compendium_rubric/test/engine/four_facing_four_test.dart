import 'dart:convert';

import 'package:compendium_rubric/compendium_rubric.dart';
import 'package:test/test.dart';

/// Four facing four (`docs/fundamentals.md` §13): two Duple Improper groups
/// of four side by side in each hands eight, the centre column empty
/// *(Hudson, 2026-12-21)*.
Map<String, Object?> _record(
  List<Map<String, Object?>> figures, {
  bool swapsSides = false,
}) => {
  'title': 'test',
  'formation': {
    'shape': 'fourFaceFour',
    if (swapsSides) 'detail': 'Improper; Swap sides',
  },
  'progression': 'single',
  'figures': figures,
};

Map<String, Object?> _figure(
  String move, [
  Map<String, Object?> params = const {},
  Map<String, Object?> extra = const {},
]) => {'move': move, 'params': params, ...extra};

CompileResult _compile(
  List<Map<String, Object?>> figures, {
  bool swapsSides = false,
}) {
  final parsed = parseDance(_record(figures, swapsSides: swapsSides));
  return compile((parsed as Ok<Dance, DanceParseError>).value);
}

/// The Caller's Box fields the bridge reads, for Constellation (#14123), whose
/// couples swap sides each time through.
const Map<String, Object?> _constellation = {
  'ID': '14123',
  'Name': 'Constellation',
  'Permission': 'full',
  'FormationBase': 'Four Facing Four',
  'FormationDetail': 'Improper',
  'Progression': 'Single. Swap sides',
  'phrases': [
    {
      'name': 'A1',
      'figures': [
        '(8) In lines of four, go forward and back',
        '(8) Ladies chain to opposite neighbor (along the set)',
      ],
    },
    {
      'name': 'A2',
      'figures': [
        '(4) [Groups of four] Star left 1/2',
        '(4) [Center four] Star right 1/2',
        '(4) [Groups of four] Star left 1/2',
        '(4) [Center four] Star right 1/2',
      ],
    },
    {
      'name': 'B1',
      'figures': [
        '(4) Opposite neighbor balance',
        '(12) Opposite neighbor swing',
      ],
    },
    {
      'name': 'B2',
      'figures': ['(6) [Groups of four] Circle left 3/4', '(10) Partner swing'],
    },
  ],
};

void main() {
  group('Four facing four start', () {
    test('stands as two groups of four with the centre column empty', () {
      expect(
        startingFormation(
          FormationType.fourFacingFour,
          handsFour: 2,
        ).toRolesNotation(),
        [
          'R1-A L1-A . R1-B L1-B',
          'L2-C R2-C . L2-D R2-D',
          'R1-E L1-E . R1-F L1-F',
          'L2-G R2-G . L2-H R2-H',
        ],
      );
    });

    test('is read from the record spellings', () {
      for (final key in [
        'fourFaceFour',
        'four_face_four',
        'Four Facing Four',
      ]) {
        expect(FormationType.fromKey(key), FormationType.fourFacingFour);
      }
    });

    test('reads "Swap sides" in the detail', () {
      for (final (detail, swaps) in [
        ('Improper; Swap sides', true),
        ('Swap sides', true),
        ('Improper', false),
      ]) {
        final parsed = parseDance({
          ..._record([_figure('stand_still')]),
          'formation': {'shape': 'fourFaceFour', 'detail': detail},
        });
        expect(
          (parsed as Ok<Dance, DanceParseError>).value.swapsSides,
          swaps,
          reason: detail,
        );
      }
    });

    test('defers every start but the improper one', () {
      final parsed = parseDance({
        ..._record([_figure('stand_still')]),
        'formation': {'shape': 'fourFaceFour', 'detail': 'Tempest; Improper'},
      });
      expect(parsed, isA<Err<Dance, DanceParseError>>());
      expect((parsed as Err<Dance, DanceParseError>).error.deferred, isTrue);
    });
  });

  group('Four facing four progression', () {
    // Each group of four passes through along the set to its next
    // neighbours, as a Duple Improper hands four does.
    final progress = _figure(
      'pass_through',
      {'where': 'along', 'who': 'neighbors'},
      {'progression': true},
    );

    test('progresses each group of four as Duple Improper', () {
      final result = _compile([progress]);
      expect(result, isA<Compiled>(), reason: '$result');
    });

    test('a "Swap sides" dance must swap', () {
      // Each group of four progresses, and nobody changes sides.
      final kept = _compile([progress], swapsSides: true);
      expect(kept, isA<Mismatch>());
      expect(
        kept.warnings.map((warning) => warning.kind),
        contains(WarningKind.fourFacingFourSides),
      );
    });

    test('a "Swap sides" dance whose couples swap compiles', () {
      // A half ring of eight turns the hands eight right round, and a right
      // and left through in each group of four takes each couple back to its
      // own line: every couple ends on the other side of its row.
      final ring = _figure(
        'circle',
        {'direction': 'left', 'places': 2},
        {'group': 'allEight'},
      );
      final figures = [ring, _figure('right_left_through'), progress];
      final result = _compile(figures, swapsSides: true);
      expect(result, isA<Compiled>(), reason: '$result');
      final end = (result as Compiled).finalFormation;
      // A started west in row 0 and is now east.
      expect(end.stateOf(const DancerId(0, Role.lark)).col, greaterThan(2));
      // The same figures in a dance that does not say "Swap sides".
      expect(_compile(figures), isA<Mismatch>());
    });

    test('keeps the dance\'s own warnings when it compiles', () {
      final parsed = parseDance(_record([progress]));
      final dance = (parsed as Ok<Dance, DanceParseError>).value;
      final warned = Dance(
        formation: dance.formation,
        success: dance.success,
        figures: dance.figures,
        warnings: const [Warning(WarningKind.unrecognizedFormation)],
      );
      final result = compile(warned);
      expect(result, isA<Compiled>(), reason: '$result');
      expect(
        result.warnings.map((warning) => warning.kind),
        contains(WarningKind.unrecognizedFormation),
      );
    });

    test('refuses a set that did not progress', () {
      final result = _compile([_figure('stand_still')]);
      expect(result, isA<Mismatch>());
    });

    test('refuses a partner figure where partners are apart', () {
      // A swing with the first corners leaves A's lark across the empty
      // centre column from A's robin: a pull by with partners must not pass
      // quietly, moving nobody, nor pair a dancer with a trail buddy.
      final result = _compile([
        _figure('swing', {'who': 'neighbors'}, {'group': 'firstCorners'}),
        _figure('pull_by', {'who': 'partners', 'hand': 'right'}),
      ]);
      expect(result, isA<CompileError>(), reason: '$result');
      expect((result as CompileError).opIndex, 1);
      expect(result.error.kind, ErrorKind.whoMismatch);
    });

    test('refuses partners left with each other\'s trail buddies', () {
      // A quarter ring of eight carries each 1s couple one place round,
      // so both 1s couples of a hands eight end in one group of four, which
      // no lane can read.
      final result = _compile([
        _figure(
          'circle',
          {'direction': 'left', 'places': 1},
          {'group': 'allEight'},
        ),
        progress,
      ]);
      expect(result, isNot(isA<Compiled>()));
    });
  });

  group('Four facing four corners', () {
    // The hands eight after [figures], each dancer's (row, column, facing).
    Map<DancerId, (int, int, Facing)> after(
      List<Map<String, Object?>> figures,
    ) {
      final parsed = parseDance(_record(figures));
      final dance = (parsed as Ok<Dance, DanceParseError>).value;
      Formation? last;
      final result = compileFourFacingFour(
        dance,
        onStep: (index, eight) {
          if (index == figures.length - 1) last = eight;
        },
      );
      expect(last, isNotNull, reason: '$result');
      return {
        for (final MapEntry(key: id, value: state) in last!.dancers.entries)
          id: (state.row, state.col, state.facing),
      };
    }

    Map<String, Object?> swing(String corners) =>
        _figure('swing', {'who': 'neighbors'}, {'group': corners});

    // A is couple 0 (row 0, west), B couple 1 (row 0, east), C couple 2
    // (row 1, west), D couple 3 (row 1, east).
    const robinA = DancerId(0, Role.robin);
    const larkA = DancerId(0, Role.lark);
    const robinB = DancerId(1, Role.robin);
    const larkB = DancerId(1, Role.lark);
    const robinC = DancerId(2, Role.robin);
    const larkC = DancerId(2, Role.lark);

    test(
      'C1 is the same column at the ends, the trail buddy in the centre',
      () {
        final end = after([swing('firstCorners')]);
        // At the west end, A's robin swings C's lark in column 0 and they face
        // across, the lark on the left.
        expect(end[larkC], (0, 0, Facing.acrossEast));
        expect(end[robinA], (1, 0, Facing.acrossEast));
        // In the centre, A's lark swings B's robin across the empty column,
        // and they face down the hall, the lark on the left.
        expect(end[robinB], (0, 1, Facing.down));
        expect(end[larkA], (0, 3, Facing.down));
      },
    );

    test(
      'C3 is the trail buddy at the ends, the same column in the centre',
      () {
        final end = after([swing('thirdCorners')]);
        // At the ends, A's robin swings B's lark across the hands eight and
        // they face down, the lark on the left: back where they stood.
        expect(end[robinA], (0, 0, Facing.down));
        expect(end[larkB], (0, 4, Facing.down));
        // In the centre, A's lark swings C's robin in column 1 and they face
        // across, the lark on the left.
        expect(end[larkA], (0, 1, Facing.acrossEast));
        expect(end[robinC], (1, 1, Facing.acrossEast));
      },
    );

    test('reads corners from where the dancers stand', () {
      // A quarter or three-quarter ring of eight leaves two 1s (or two 2s)
      // in an end column: still each other's corners.
      for (final places in [1, 3]) {
        final ring = _figure(
          'circle',
          {'direction': 'left', 'places': places},
          {'group': 'allEight'},
        );
        expect(after([ring, swing('firstCorners')]), isNotEmpty);
      }
    });

    group('C2, the opposite,', () {
      Map<String, Object?> withOpposite(
        String move, [
        Map<String, Object?> params = const {},
      ]) => _figure(
        move,
        {'who': 'neighbors', ...params},
        {'group': 'opposites'},
      );

      // The robins' star half way round brings each robin beside their
      // opposite: D's robin to row 0, column 0, beside A's lark in column 1;
      // A's robin to row 1, column 4, beside D's lark in column 3.
      final star = _figure(
        'star',
        {'hand': 'right', 'places': 2},
        {'group': 'role2s'},
      );
      const larkD = DancerId(3, Role.lark);
      const robinD = DancerId(3, Role.robin);

      test('is refused where the opposites are not next to each other', () {
        // At the start each dancer's opposite is diagonally across the
        // hands eight (Hudson, 2026-12-22: "if they're not, we probably have
        // another bug").
        final result = _compile([withOpposite('swing')]);
        expect(result, isA<CompileError>(), reason: '$result');
        expect(
          (result as CompileError).error.message,
          contains('not next to each other'),
        );
      });

      test('swing where they stand, the lark on the left', () {
        final end = after([star, withOpposite('swing')]);
        expect(end[robinD], (0, 0, Facing.down));
        expect(end[larkA], (0, 1, Facing.down));
        expect(end[larkD], (1, 3, Facing.up));
        expect(end[robinA], (1, 4, Facing.up));
      });

      test('trade places on a half allemande, turning round', () {
        final before = after([star]);
        final end = after([
          star,
          withOpposite('allemande', {'travel': 0.5}),
        ]);
        expect(end[larkA], (0, 0, Facing.up));
        expect(end[larkD], (1, 4, Facing.down));
        expect(end[robinD]!.$1, before[larkA]!.$1);
        expect(end[robinD]!.$2, before[larkA]!.$2);
      });

      test('trade places on a do-si-do 1 1/2 or a pull by, facing on', () {
        for (final figure in [
          withOpposite('do_si_do', {'travel': 1.5}),
          withOpposite('pull_by', {'hand': 'right'}),
        ]) {
          final end = after([star, figure]);
          expect(end[larkA], (0, 0, Facing.down), reason: '$figure');
          expect(end[larkD], (1, 4, Facing.up), reason: '$figure');
        }
      });

      test('stay in place on a whole allemande or a balance', () {
        final before = after([star]);
        for (final figure in [
          withOpposite('allemande', {'travel': 1.0}),
          withOpposite('balance'),
        ]) {
          expect(after([star, figure]), before, reason: '$figure');
        }
      });

      test('defer a quarter turn', () {
        final result = _compile([
          star,
          withOpposite('allemande', {'travel': 0.25}),
        ]);
        expect((result as CompileError).error.kind, ErrorKind.unsupportedParam);
      });

      test('refuse a figure naming another pairing', () {
        final result = _compile([
          star,
          _figure('swing', {'who': 'partners'}, {'group': 'opposites'}),
        ]);
        expect((result as CompileError).error.kind, ErrorKind.unsupportedParam);
      });

      test('defer a swing with a stated facing, a two-hand turn, or the '
          'progression', () {
        for (final figure in [
          withOpposite('swing', {'endFacing': 'up'}),
          withOpposite('two_hand_turn', {'travel': 0.5}),
          {...withOpposite('swing'), 'progression': true},
        ]) {
          final result = _compile([star, figure]);
          expect(
            (result as CompileError).error.kind,
            ErrorKind.unsupportedParam,
            reason: '$figure',
          );
          expect(result.opIndex, 1, reason: '$figure');
        }
      });
    });

    test('defers a corner figure that travels', () {
      final result = _compile([
        _figure('pass_through', {'where': 'across'}, {'group': 'firstCorners'}),
      ]);
      expect(result, isA<CompileError>());
      expect((result as CompileError).error.kind, ErrorKind.unsupportedParam);
    });
  });

  group('Caller\'s Box dances in four facing four', () {
    test('defers a container whose parts name their own groups', () async {
      final runs = await runCallersBoxPayload(
        jsonEncode({
          ..._constellation,
          'phrases': [
            {
              'name': 'A1',
              'figures': [
                '(8) [Outer groups of four] Ladies chain to partner || '
                    '[Inner groups of four] Right and left through with '
                    'partner',
                '(8) Partner swing',
              ],
            },
          ],
        }),
      );
      expect(
        runs.single.outcome,
        DanceOutcome.unsupported,
        reason: '${runs.single.detail}',
      );
    });

    test('Constellation compiles, its couples swapping sides', () async {
      final runs = await runCallersBoxPayload(jsonEncode(_constellation));
      expect(
        runs.single.outcome,
        DanceOutcome.compiled,
        reason: '${runs.single.detail}',
      );
    });

    test('defers corners it cannot read', () async {
      for (final line in [
        '(8) Ladies chain to corner C2 (across the set)',
        '(4) [Centers with C3, ends with C1] Corner pull by left',
        '(16) Ladies chain to corner C1 || Men allemande left 1 & 1/2',
      ]) {
        final runs = await runCallersBoxPayload(
          jsonEncode({
            ..._constellation,
            'phrases': [
              {
                'name': 'A1',
                'figures': [line, '(8) Partner swing'],
              },
            ],
          }),
        );
        expect(
          runs.single.outcome,
          DanceOutcome.unsupported,
          reason: '$line: ${runs.single.detail}',
        );
      }
    });

    test('reads C2 as the opposite across the hands eight', () async {
      final runs = await runCallersBoxPayload(
        jsonEncode({
          ..._constellation,
          'phrases': [
            {
              'name': 'A1',
              'figures': [
                '(4) Women star right 1/2',
                '(4) C2 corner allemande left 1',
                '(4) Women star right 1/2',
                '(4) Partner balance',
              ],
            },
          ],
        }),
      );
      // Danced, not deferred: the robins star beside their opposites and
      // back home, and nobody moves on, so the set did not progress.
      expect(
        runs.single.outcome,
        DanceOutcome.mismatch,
        reason: '${runs.single.detail}',
      );
    });

    test('reads plain neighbours as the dancer sharing a column', () async {
      // Hudson, 2026-12-21: "neighbor probably means the neighbor sharing a
      // column with a given dancer".
      final runs = await runCallersBoxPayload(
        jsonEncode({
          ..._constellation,
          'phrases': [
            for (final phrase in _constellation['phrases']! as List<Object?>)
              {
                ...phrase! as Map<String, Object?>,
                'figures': [
                  for (final figure
                      in (phrase as Map<String, Object?>)['figures']!
                          as List<Object?>)
                    (figure! as String).replaceAll(
                      'Opposite neighbor',
                      'Neighbor',
                    ),
                ],
              },
          ],
        }),
      );
      expect(
        runs.single.outcome,
        DanceOutcome.compiled,
        reason: '${runs.single.detail}',
      );
    });
  });
}
