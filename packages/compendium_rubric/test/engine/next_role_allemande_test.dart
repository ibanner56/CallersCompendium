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
/// 1 & 1/2" comes before any figure Rubric can progress on.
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

Future<Dance> _roleAllemandeReading(Map<String, Object?> record) async =>
    (parseDance(await _roleAllemandeRecord(record))
            as Ok<Dance, DanceParseError>)
        .value;

Future<DanceRun> _run(Map<String, Object?> record) async =>
    (await runCallersBoxPayload(jsonEncode(record))).single;

void main() {
  test(
    "Half Nelson counts B1's N2 from the start, so its partner swing refuses",
    () async {
      // Hudson (2026-12-06): "N2/3/etc measure from starting positions,
      // along with next/prev role1s and role2s." After the A1 progression
      // B1's robins' allemande pairs within the hands four, and the B2
      // partner swing finds dancers who are not partners. Whether the
      // record should name N3 in B1 is Hudson's call.
      final result = compile(await _roleAllemandeReading(_halfNelson));
      expect(result, isA<CompileError>(), reason: '$result');
      final error = result as CompileError;
      expect(error.opIndex, 7, reason: '$error');
      expect(error.opName, 'swing');
      expect('${error.error}', contains('are not partners'));
    },
  );

  test(
    'a 1 1/2 turn before the progression is refused: Riding the Waves',
    () async {
      // Hudson (2026-12-08): next neighbours are counted from the start on a
      // 1½ turn too, so its robins are not the ones in the hands four.
      final run = await _run(_ridingTheWaves);
      expect(run.outcome, DanceOutcome.figureRefused, reason: '${run.detail}');
      expect(run.detail, contains('figure 9 (allemande) whoMismatch'));
    },
  );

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

    for (final turn in [0.5, 1.0, 1.5]) {
      final even = Allemande(
        who: WhoSet.role1s,
        turn: turn,
        amongNeighbours: 1,
      );
      final plainEven = Allemande(who: WhoSet.role1s, turn: turn);
      test('a $turn turn is refused until the progression covers it', () {
        final before = even.apply(start, progressions: 0);
        expect(before, isA<Err<Formation, OpError>>());
        expect(
          (before as Err<Formation, OpError>).error.kind,
          ErrorKind.whoMismatch,
        );
        expect(
          '${even.apply(start, progressions: 1)}',
          '${plainEven.apply(start, progressions: 1)}',
        );
      });
    }

    ErrorKind? refusal(Allemande a, int progressions) =>
        switch (a.apply(start, progressions: progressions)) {
          Err(:final error) => error.kind,
          Ok() => null,
        };

    test('a previous neighbour after a progression is refused', () {
      const prev = Allemande(who: WhoSet.role1s, amongNeighbours: -1);
      expect(refusal(prev, 1), ErrorKind.whoMismatch);
      // Two groupings away on a 3/4 turn: neither over nor within.
      const prevThreeQuarter = Allemande(
        who: WhoSet.role1s,
        turn: 0.75,
        amongNeighbours: -1,
      );
      expect(prevThreeQuarter.reachesOver(1), isFalse);
      expect(refusal(prevThreeQuarter, 1), ErrorKind.whoMismatch);
    });

    test(
      'a next neighbour on a whole turn after two progressions is refused',
      () {
        const next = Allemande(who: WhoSet.role1s, amongNeighbours: 1);
        expect(refusal(next, 2), ErrorKind.whoMismatch);
      },
    );
  });
}
