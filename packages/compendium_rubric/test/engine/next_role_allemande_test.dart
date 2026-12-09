import 'dart:convert';

import 'package:compendium_core/compendium_core.dart' as core;
import 'package:compendium_rubric/compendium_rubric.dart';
import 'package:compendium_rubric/src/engine/allemande_waves.dart';
import 'package:test/test.dart';

/// Allemandes of one role with the next neighbours' dancers of that role
/// (`docs/fundamentals.md` §10.14), from Hudson's rulings and positions for
/// Half Nelson (Caller's Box #8039, 2026-12-06), counted from the start.
final _halfNelson = {
  'ID': '8039',
  'Name': 'Half Nelson',
  'Permission': 'full',
  'FormationBase': 'Duple Minor - Becket',
  'FormationDetail': '',
  'Progression': 'Double',
  'phrases': [
    {
      'name': 'A1',
      'figures': [
        '(8) In long lines, go forward and back',
        '(4) Men allemande left 3/4',
        '(4) N2 men allemande right 3/4',
      ],
    },
    {
      'name': 'A2',
      'figures': ['(4) N2 neighbor balance', '(12) N2 neighbor swing'],
    },
    {
      'name': 'B1',
      'figures': [
        '(8) Right and left through with neighbor N2',
        '(4) Women allemande right 3/4',
        '(4) N2 women allemande left 3/4',
      ],
    },
    {
      'name': 'B2',
      'figures': ['(8) Partner right shoulder round', '(8) Partner swing'],
    },
  ],
};

/// Riding the Waves (Caller's Box #15963): the robins its "N2 women
/// allemande left 1 & 1/2" names stand neither in the hands four nor one
/// grouping over (Hudson excludes this record).
final _ridingTheWaves = {
  'ID': '15963',
  'Name': 'Riding the Waves {contradb.com version}',
  'Permission': 'full',
  'FormationBase': 'Duple Minor - Improper',
  'FormationDetail': 'Wave of four (NR,WL)',
  'Progression': 'Single',
  'phrases': [
    {
      'name': 'A1',
      'figures': [
        '(4) Balance wave of four (NR,WL)',
        '(4) Walk forward; form wave of four with N2',
        '(4) Balance wave of four (N2R,WL)',
        '(4) N2 neighbor allemande right 3/4',
      ],
    },
    {
      'name': 'A2',
      'figures': ['(4) N1 neighbor balance', '(12) N1 neighbor swing'],
    },
    {
      'name': 'B1',
      'figures': ['(6) Circle left 3/4', '(10) Partner swing'],
    },
    {
      'name': 'B2',
      'figures': [
        '(8) In long lines, go forward and back',
        '(8) N2 women allemande left 1 & 1/2; form wave of four with N2',
      ],
    },
  ],
};

/// The Country of Marriage (Caller's Box #5481): "N2 men allemande left 3/4
/// || Women shift left" from the long line down the centre the men's ¾
/// leaves, the roles of Maid Marian's Fancy swapped (Hudson's note,
/// 2026-12-06).
final _countryOfMarriage = {
  'ID': '5481',
  'Name': 'The Country of Marriage',
  'Permission': 'full',
  'FormationBase': 'Duple Minor - Becket',
  'FormationDetail': '',
  'Progression': 'Single',
  'Direction': 'CW',
  'phrases': [
    {
      'name': 'A1',
      'figures': [
        '(8) Circle left 3/4',
        '(8) Neighbor do-si-do 1 & 1/4; form wave of four',
      ],
    },
    {
      'name': 'A2',
      'figures': [
        '(4) Balance wave of four (NR,WL)',
        '(4) Women allemande left 1',
        '(8) Neighbor swing',
      ],
    },
    {
      'name': 'B1',
      'figures': [
        '(8) Neighbor promenade across',
        '(4) Men allemande right 3/4',
        '(4) N2 men allemande left 3/4 || Women shift left',
      ],
    },
    {
      'name': 'B2',
      'figures': ['(4) Partner balance', '(12) Partner swing'],
    },
  ],
};

/// Maid Marian's Fancy (Caller's Box #10574): the women's N2 ¾ beside the
/// men's shift.
final _maidMarian = {
  'ID': '10574',
  'Name': "Maid Marian's Fancy",
  'Permission': 'full',
  'FormationBase': 'Duple Minor - Becket',
  'FormationDetail': '',
  'Progression': 'Single',
  'Direction': 'CW',
  'phrases': [
    {
      'name': 'A1',
      'figures': ['(6) Circle left 3/4', '(10) Neighbor swing'],
    },
    {
      'name': 'A2',
      'figures': [
        '(8) In long lines, go forward and back',
        '(4) Women allemande right 3/4',
        '(4) N2 women allemande left 3/4 || Men shift left',
      ],
    },
    {
      'name': 'B1',
      'figures': ['(16) Hey (PR;ML;N2R;WL;PR;ML;N2R;WL)'],
    },
    {
      'name': 'B2',
      'figures': ['(4) Partner balance', '(12) Partner swing'],
    },
  ],
};

Future<Map<String, Object?>> _roleAllemandeRecord(
  Map<String, Object?> record,
) async {
  final adapter = core.CallersBoxAdapter();
  final records = await adapter.discover(
    core.ImportRequest(payload: jsonEncode(record)),
  );
  final draft = adapter.parse(await adapter.fetch(records.single));
  return bridgeCoreDance(
    danceAsDanced(draft),
    useRoleAllemandeFallback: true,
  ).record;
}

Future<DanceRun> _run(Map<String, Object?> record) async =>
    (await runCallersBoxPayload(jsonEncode(record))).single;

void main() {
  test(
    'Half Nelson compiles, both N2 allemandes pairing who they name',
    () async {
      // Hudson (2026-12-08): "you check based on who you know nextNeighbors
      // should be, based on starting positions". B1's robins named stand one
      // grouping over, though the dance has progressed once.
      final run = await _run(_halfNelson);
      expect(run.outcome, DanceOutcome.compiled, reason: '${run.detail}');
      final placed = [
        for (final w in run.warnings)
          if (w.kind == WarningKind.assumedProgression) w.opIndex,
      ];
      expect(placed, [2, 6]);
    },
  );

  group('beside a shift, the turners cross into the rows the shifters '
      'leave', () {
    for (final (name, record) in [
      ('The Country of Marriage (men turn, women shift)', _countryOfMarriage),
      ("Maid Marian's Fancy (women turn, men shift)", _maidMarian),
    ]) {
      test('$name compiles', () async {
        final run = await _run(record);
        expect(run.outcome, DanceOutcome.compiled, reason: '${run.detail}');
      });
    }
  });

  test('a 1 1/2 turn naming robins who stand together in neither grouping is '
      'refused: Riding the Waves', () async {
    // Hudson (2026-12-08): next neighbours are told from the start on a
    // 1½ turn too; neither grouping holds the robins named.
    final run = await _run(_ridingTheWaves);
    expect(run.outcome, DanceOutcome.figureRefused, reason: '${run.detail}');
    expect(run.detail, contains('figure 9 (allemande) whoMismatch'));
  });

  test(
    'the bridge flags both N2 allemandes, with no distance of its own',
    () async {
      final record = await _roleAllemandeRecord(_halfNelson);
      final figures = (record['figures']! as List).cast<Map<String, Object?>>();
      Map<String, Object?> params(int i) =>
          figures[i]['params']! as Map<String, Object?>;
      for (final i in [2, 6]) {
        expect(params(i)['who'], i == 2 ? 'nextRole1s' : 'nextRole2s');
        expect(params(i).keys, isNot(contains('amongAfter')));
        expect(figures[i]['progression'], isTrue);
      }
    },
  );

  group('Allemande.amongNeighbours', () {
    final start = startingFormation(FormationType.becketCw, handsFour: 3);
    final over = toggleBandPhase(start);

    String apply(Allemande a, Formation f) => '${a.apply(f)}';

    for (final turn in [0.5, 0.75, 1.0, 1.5]) {
      final next = Allemande(
        who: WhoSet.role1s,
        turn: turn,
        amongNeighbours: 1,
      );
      final plain = Allemande(who: WhoSet.role1s, turn: turn);

      test('from the start a $turn turn pairs one grouping over', () {
        expect(next.apply(start), isA<Ok<Formation, OpError>>());
        // A whole turn lands every dancer back in place either way.
        if (turn != 1.0) {
          expect(apply(next, start), isNot(apply(plain, start)));
        }
      });

      test('a $turn turn pairs within a hands four holding the named', () {
        // Grouped one over, the larks standing together started one
        // grouping apart, whatever the count of progressions.
        expect(apply(next, over), apply(plain, over));
        expect('${next.apply(over, progressions: 1)}', apply(plain, over));
      });
    }

    test('a half turn one grouping over swaps the two larks', () {
      const next = Allemande(who: WhoSet.role1s, turn: 0.5, amongNeighbours: 1);
      final danced = (next.apply(start) as Ok<Formation, OpError>).value;
      final larkCells = {
        for (final id in start.dancers.keys)
          if (id.role == Role.lark) start.stateOf(id).position,
      };
      var moved = 0;
      for (final id in start.dancers.keys) {
        final from = start.stateOf(id).position;
        final to = danced.stateOf(id).position;
        if (id.role != Role.lark) {
          expect(to, from);
        } else {
          // Each lark takes another lark's place.
          expect(larkCells, contains(to));
          if (to != from) moved++;
        }
      }
      expect(moved, greaterThan(0));
    });

    test('previous neighbours, never standing together from the start, '
        'are refused', () {
      const prev = Allemande(who: WhoSet.role1s, amongNeighbours: -1);
      final result = prev.apply(start);
      expect(result, isA<Err<Formation, OpError>>());
      expect(
        (result as Err<Formation, OpError>).error.kind,
        ErrorKind.whoMismatch,
      );
    });

    Formation fold(List<OperationInvocation> figures, Formation from) {
      final steps = FigureFold();
      var state = from;
      for (final (i, figure) in figures.indexed) {
        state = (steps.step(figure, state, index: i) as Ok<Formation, OpError>)
            .value;
      }
      return state;
    }

    const chain = OperationInvocation(Chain(who: WhoSet.role2s));

    test('danced within the hands four, its change-over and the chain after '
        'it are those of a plain role allemande', () {
      // The fold reads where it was danced, not the arithmetic of its turn
      // and the count (from review, 2026-12-08).
      const next = Allemande(
        who: WhoSet.role1s,
        turn: 0.75,
        amongNeighbours: 1,
      );
      const plain = Allemande(who: WhoSet.role1s, turn: 0.75);
      expect(
        fold(const [
          OperationInvocation(next, progression: true),
          chain,
        ], over).toRolesNotation(),
        fold(const [
          OperationInvocation(plain, progression: true),
          chain,
        ], over).toRolesNotation(),
      );
    });

    test('a chain across straight after a half turn danced one grouping '
        'over is danced there too', () {
      const next = Allemande(who: WhoSet.role1s, turn: 0.5, amongNeighbours: 1);
      final turned = fold(const [OperationInvocation(next)], start);
      final chained =
          (const Chain(who: WhoSet.role2s).apply(toggleBandPhase(turned))
                  as Ok<Formation, OpError>)
              .value;
      expect(
        fold(const [OperationInvocation(next), chain], start).toRolesNotation(),
        toggleBandPhase(chained).toRolesNotation(),
      );
    });

    test('in a meanwhile, the chain after it follows where it was danced', () {
      const next = Allemande(who: WhoSet.role1s, turn: 0.5, amongNeighbours: 1);
      expect(
        fold(const [
          OperationInvocation(Meanwhile([next])),
          chain,
        ], start).toRolesNotation(),
        fold(const [OperationInvocation(next), chain], start).toRolesNotation(),
      );
    });

    test('danced within the hands four, a whole turn reads as a plain one', () {
      const next = Allemande(who: WhoSet.role1s, amongNeighbours: 1);
      const plain = Allemande(who: WhoSet.role1s);
      final danced = (plain.apply(over) as Ok<Formation, OpError>).value;
      final reading = allemandeWaveReading(over, danced, plain);
      expect(reading, isNotNull);
      expect(
        allemandeWaveReading(over, danced, next)?.toRolesNotation(),
        reading!.toRolesNotation(),
      );
    });

    test(
      'danced one grouping over, a whole turn has no short-wave reading',
      () {
        const next = Allemande(who: WhoSet.role1s, amongNeighbours: 1);
        final danced = (next.apply(start) as Ok<Formation, OpError>).value;
        expect(allemandeWaveReading(start, danced, next), isNull);
      },
    );

    test('reach is sized by arithmetic on odd quarter turns only', () {
      const threeQuarter = Allemande(
        who: WhoSet.role1s,
        turn: 0.75,
        amongNeighbours: 1,
      );
      const whole = Allemande(who: WhoSet.role1s, amongNeighbours: 1);
      expect(threeQuarter.reachAfter(0), 1);
      expect(threeQuarter.reachAfter(1), 0);
      expect(whole.reachAfter(0), 0);
    });
  });
}
