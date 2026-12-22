// Guard tests for Hudson's ruling of 2026-12-22: read a record's neighbour
// numbers one higher "only for dances that open with their progression"
// (`docs/fundamentals.md` §10.18). Each dance's figure lines are the
// Caller's Box record's own (permission `full`).
import 'dart:convert';

import 'package:compendium_core/compendium_core.dart' as core;
import 'package:compendium_rubric/compendium_rubric.dart';
import 'package:test/test.dart';

/// A Caller's Box payload of a Becket CW dance from its figure lines.
String _payload(
  String id, {
  String progression = 'Single',
  required List<List<String>> phrases,
}) => jsonEncode({
  'ID': id,
  'Name': 'Caller\'s Box #$id',
  'Authors': ['Test'],
  'Permission': 'full',
  'FormationBase': 'Duple Minor - Becket',
  'FormationDetail': '',
  'Progression': progression,
  'Direction': 'CW',
  'Mixer?': '',
  'phrases': [
    for (final (i, lines) in phrases.indexed)
      {
        'name': ['A1', 'A2', 'B1', 'B2'][i],
        'figures': lines,
      },
  ],
  'CallingNotes': <Object?>[],
});

/// Oil Cake (Caller's Box #6905): after the opening shift it numbers the
/// neighbours the dancers started beside N0 and the ones the shift brought
/// N1.
final String _oilCake = _payload(
  '6905',
  phrases: [
    ['(2) Shift left', '(6) Ladies chain to neighbor', '(8) Circle right 1'],
    ['(8) Neighbor allemande left 1 & 1/2', '(8) N0 neighbor do-si-do'],
    ['(4) N1 neighbor balance', '(12) N1 neighbor swing'],
    ['(8) Women allemande right 1 & 1/2', '(8) Partner swing'],
  ],
);

/// Time For a Change (Caller's Box #18672). Hudson's failure-sheet note on
/// it (2026-12-05): "This is the same issue as Warrens Roadhouse, where
/// Chris will annotate neighbors one lower than he ought to when the
/// progression is right at the start of the dance."
final String _timeForAChange = _payload(
  '18672',
  phrases: [
    [
      '(2) Shift left',
      '(6) Circle left 3/4',
      '(4) Balance ring',
      '(4) Partner California twirl',
    ],
    ['(8) N0 neighbor do-si-do', '(8) N1 neighbor swing'],
    [
      '(8) Revolving door:',
      '     (4) N1 neighbor star promenade 1/2 (WR)',
      '     (4) Women allemande right 1/2',
      '(8) Partner do-si-do',
    ],
    ['(4) Partner balance', '(12) Partner swing'],
  ],
);

/// Doubling Back (Caller's Box #13799): its N0 figure is a swing, which
/// moves the dancers, where Oil Cake's do-si-do does not.
final String _doublingBack = _payload(
  '13799',
  phrases: [
    ['(8) Slice left', '(8) Ladies chain to neighbor'],
    ['(6) Cross trail through (PR;NL)', '(10) N0 neighbor swing'],
    ['(6) Cross trail through (PR;N0L)', '(10) N1 neighbor swing'],
    ['(6) Circle left 3/4', '(10) Partner swing'],
  ],
);

/// Warren's Roadhouse Reel (Caller's Box #14561), Double: its opening double
/// slice carries both progressions, and the record calls the neighbours it
/// brings N2, where Rubric counts them third.
final String _warrensRoadhouseReel = _payload(
  '14561',
  progression: 'Double',
  phrases: [
    [
      '(8) Double slice left:',
      '     (4) On left diagonal, go forward to N1',
      '     (4) On other diagonal, fall back to N2',
      '(8) Ladies chain to neighbor N2',
    ],
    ['(16) Hey (WR;PL;MR;N2L;WR;PL;MR)'],
    ['(4) N2 neighbor balance', '(12) N2 neighbor swing'],
    ['(6) Circle left 3/4 [with N2]', '(10) Partner swing'],
  ],
);

/// Nothing Burger (Caller's Box #19440), Double: N2 is the neighbours after
/// the ones the opening shift brings.
final String _nothingBurger = _payload(
  '19440',
  progression: 'Double',
  phrases: [
    ['(2) Shift left', '(6) Circle left 3/4', '(8) Neighbor swing'],
    ['(4) N2 neighbor balance', '(12) N2 neighbor swing'],
    [
      '(8) In long lines, go forward and back',
      '(8) Women allemande right 1 & 1/2',
    ],
    ['(4) Partner balance', '(12) Partner swing'],
  ],
);

/// Bicycle (Caller's Box #16006), whose only numbered set is N0. Under the
/// reading that stands no grouping from the start, and the dance compiles
/// only through the compiler's whole-dance retry for a dance that reaches
/// (the Ring of Power), with a couple changed over at an end.
final String _bicycle = _payload(
  '16006',
  phrases: [
    [
      '(4) Shift left',
      '(4) Circle left 1/2 [with N1]',
      '(4) Shift left',
      '(4) Circle left 1/2 [with N0]',
    ],
    ['(4) Balance ring [with N0]', '(12) Partner swing'],
    [
      '(6) Hands-across star right 3/4 [with N0]',
      '(2) Pass through along (N0R)',
      '(8) N1 neighbor swing',
    ],
    ['(8) Ladies chain to partner', '(8) Circle left 1 [with N1]'],
  ],
);

/// 0.0238095238 or 1/42 (Caller's Box #12155), which progresses on its last
/// figure and names an N0 Rubric cannot reach. Read with every numbered
/// neighbour one further on it would compile; it does not open with its
/// progression, so it is not read so.
final String _oneFortySecond = _payload(
  '12155',
  phrases: [
    [
      '(4) Men pull by left',
      '(4) Neighbor allemande right 3/4',
      '(8) N0 neighbor swing',
    ],
    ['(6) Square through 2 (PR;N0L)', '(10) N1 neighbor swing'],
    [
      '(8) In long lines, go forward and back',
      '(6) Circle left 3/4',
      '(2) Shift left to N2',
    ],
    ['(16) Partner swing'],
  ],
);

Future<DanceRun> _run(String payload) async =>
    (await runCallersBoxPayload(payload, label: 'test')).single;

Future<core.Dance> _danced(String payload) async {
  final adapter = core.CallersBoxAdapter();
  final found = await adapter.discover(core.ImportRequest(payload: payload));
  return danceAsDanced(adapter.parse(await adapter.fetch(found.single)));
}

/// The warnings of [run] that say the numbered neighbours were counted
/// after the opening progression.
List<Warning> _counted(DanceRun run) => [
  for (final warning in run.warnings)
    if (warning.kind == WarningKind.neighboursCountedAfterOpening) warning,
];

void main() {
  group('a dance that opens with its progression and numbers its neighbours '
      'from there compiles, and says how it was read', () {
    final dances = {
      'Oil Cake (#6905)': _oilCake,
      'Time For a Change (#18672)': _timeForAChange,
      'Doubling Back (#13799), whose N0 figure is a swing': _doublingBack,
      'Warren\'s Roadhouse Reel (#14561), Double, by its double slice':
          _warrensRoadhouseReel,
      'Nothing Burger (#19440), Double': _nothingBurger,
      'Bicycle (#16006), which names only N0 and needs the retry for a '
              'dance that reaches':
          _bicycle,
    };
    for (final MapEntry(key: name, value: payload) in dances.entries) {
      test(name, () async {
        final run = await _run(payload);

        expect(run.outcome, DanceOutcome.compiled, reason: '$run');
        expect(run.assumedProgressionAt, 0);
        expect(_counted(run), [
          const Warning(WarningKind.neighboursCountedAfterOpening, opIndex: 0),
        ]);
      });
    }
  });

  group('as written, counted from the starting places', () {
    test('Oil Cake is refused at its N0 do-si-do', () async {
      final bridged = bridgeCoreDance(await _danced(_oilCake));
      expect(opensWithItsProgression(bridged), isTrue);
      final dance =
          (parseDance(bridged.record) as Ok<Dance, DanceParseError>).value;

      final written = compile(dance);
      expect(written, isA<CompileError>());
      expect((written as CompileError).opIndex, 4);
      expect(written.opName, 'do_si_do');

      // The same record under the reading: the engine has nothing to add.
      final counted = withNeighboursCountedAfterOpening(() => compile(dance));
      expect(counted, isA<Compiled>(), reason: '$counted');
      expect(counted.warnings, isEmpty);
    });
  });

  group('a dance that compiles as written is not read this way', () {
    test('Oil Cake with its neighbours numbered from the starting places '
        'compiles with no such warning', () async {
      // N0 and N1 as Rubric counts them: one higher, written out.
      final run = await _run(
        _oilCake
            .replaceAll('N1 neighbor', 'N2 neighbor')
            .replaceAll('N0 neighbor', 'N1 neighbor'),
      );

      expect(run.outcome, DanceOutcome.compiled, reason: '$run');
      expect(_counted(run), isEmpty);
    });

    test('nor is a dance that opens with its progression and numbers no '
        'neighbour, which would compile either way', () async {
      // Not a record: a shift, a circle and two swings.
      final run = await _run(
        _payload(
          'none',
          phrases: [
            ['(2) Shift left', '(6) Circle left 3/4', '(8) Neighbor swing'],
            [
              '(8) In long lines, go forward and back',
              '(8) Women allemande right 1 & 1/2',
            ],
            ['(4) Partner balance', '(12) Partner swing'],
            ['(8) Circle left 1', '(8) Circle right 1'],
          ],
        ),
      );

      expect(run.outcome, DanceOutcome.compiled, reason: '$run');
      expect(run.assumedProgressionAt, 0);
      expect(_counted(run), isEmpty);
    });
  });

  group('only a reading whose first figure is its progression is read this '
      'way', () {
    test('0.0238095238 or 1/42 (#12155) progresses on its last figure, and '
        'stays refused at its N0 swing', () async {
      final run = await _run(_oneFortySecond);

      expect(run.outcome, DanceOutcome.figureRefused, reason: '$run');
      expect(run.stoppedAt, 2);
      expect(_counted(run), isEmpty);
    });

    test('opensWithItsProgression reads the first figure\'s mark', () async {
      final oilCake = await _danced(_oilCake);
      // The positional rule places Oil Cake's progression on its shift.
      expect(opensWithItsProgression(bridgeCoreDance(oilCake)), isTrue);

      final last = await _danced(_oneFortySecond);
      expect(bridgeCoreDance(last).assumedProgressionAt, isNot(0));
      expect(opensWithItsProgression(bridgeCoreDance(last)), isFalse);

      expect(
        opensWithItsProgression(
          const BridgedDance(record: {'figures': <Object?>[]}),
        ),
        isFalse,
      );
    });
  });

  group('the app\'s check reads a stored dance with the numbers it carries, '
      'whatever its provenance', () {
    /// Oil Cake as a library stores it, with its opening shift marked as
    /// the progression, as the app's user marks it.
    Future<core.Dance> storedOilCake() async {
      final adapter = core.CallersBoxAdapter();
      final found = await adapter.discover(
        core.ImportRequest(payload: _oilCake),
      );
      final stored = adapter.parse(await adapter.fetch(found.single)).dance;
      final figures = [...decodedFigures(stored)!];
      figures[0] = figures[0].copyWith(progression: true);
      return stored.copyWith(figures: figures);
    }

    final provenances = <String, core.Provenance?>{
      'entered by hand': null,
      'imported from The Caller\'s Box': core.Provenance(
        source: core.ProvenanceSource.callersbox,
        externalId: '6905',
        importedAt: DateTime.utc(2026),
      ),
    };
    for (final MapEntry(key: name, value: provenance) in provenances.entries) {
      test('Oil Cake $name, its opening shift marked: its N0 do-si-do does '
          'not fit', () async {
        final marked = await storedOilCake();
        final dance = provenance == null
            ? marked
            : marked.copyWith(provenance: provenance);
        expect(dance.provenance?.source, provenance?.source);

        final run = runStoredDance(dance);
        expect(run.outcome, DanceOutcome.figureRefused, reason: '$run');
        expect(run.stoppedAt, 4);
        expect(_counted(run), isEmpty);
        expect(verifyDance(dance), const FigureDidNotFit(4));
      });
    }
  });
}
