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
