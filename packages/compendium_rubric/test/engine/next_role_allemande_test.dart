import 'dart:convert';

import 'package:compendium_core/compendium_core.dart' as core;
import 'package:compendium_rubric/compendium_rubric.dart';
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

/// Riding the Waves (Caller's Box #15963): its "N2 women allemande left
/// 1 & 1/2" is danced within the hands four.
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

Future<DanceRun> _run(Map<String, Object?> record) async =>
    (await runCallersBoxPayload(jsonEncode(record))).single;

void main() {
  test(
    "Half Nelson counts B1's N2 from the start and no longer compiles",
    () async {
      // Hudson (2026-12-06): "N2/3/etc measure from starting positions,
      // along with next/prev role1s and role2s." Counted so, no reading of
      // the dance compiles. Whether the record should name N3 in B1 is
      // Hudson's call.
      final run = await _run(_halfNelson);
      expect(run.outcome, DanceOutcome.figureRefused, reason: '${run.detail}');
    },
  );

  test(
    'a 1 1/2 turn pairs within the hands four: Riding the Waves compiles',
    () async {
      final run = await _run(_ridingTheWaves);
      expect(run.outcome, DanceOutcome.compiled, reason: '${run.detail}');
    },
  );

  test(
    'the bridge passes no distance of its own on either N2 allemande',
    () async {
      final adapter = core.CallersBoxAdapter();
      final records = await adapter.discover(
        core.ImportRequest(payload: jsonEncode(_halfNelson)),
      );
      final draft = adapter.parse(await adapter.fetch(records.single));
      final record = bridgeCoreDance(
        danceAsDanced(draft),
        useRoleAllemandeFallback: true,
      ).record;
      final figures = (record['figures']! as List).cast<Map<String, Object?>>();
      Map<String, Object?> params(int i) =>
          figures[i]['params']! as Map<String, Object?>;
      for (final i in [2, 6]) {
        expect(params(i)['who'], i == 2 ? 'nextRole1s' : 'nextRole2s');
        expect(params(i).keys, isNot(contains('amongAfter')));
      }
    },
  );

  group('Allemande.amongNeighbours', () {
    final start = startingFormation(FormationType.becketCw, handsFour: 3);
    const plain = Allemande(who: WhoSet.role1s, turn: 0.75);
    const next = Allemande(who: WhoSet.role1s, turn: 0.75, amongNeighbours: 1);

    test('a distance the progressions have covered is danced within it', () {
      expect(
        '${next.apply(start, progressions: 1)}',
        '${plain.apply(start, progressions: 1)}',
      );
      expect(next.reachAfter(1), plain.reachAfter(1));
    });

    test('an odd distance on a 3/4 turn reaches one grouping', () {
      expect(next.reachAfter(0), 1);
      expect(plain.reachAfter(0), 0);
    });
  });
}
