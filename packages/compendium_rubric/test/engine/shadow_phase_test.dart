import 'dart:convert';

import 'package:compendium_core/compendium_core.dart' as core;
import 'package:compendium_rubric/compendium_rubric.dart';
import 'package:compendium_rubric/src/engine/shadow_phase.dart';
import 'package:test/test.dart';

/// The shadows' grouping kept (`docs/fundamentals.md` §10.15), from Hudson's
/// notes on three Caller's Box dances (2026-12-09), each permission `full`.
Map<String, Object?> _payload(
  String id,
  String name,
  String formation,
  List<List<String>> phrases,
) => {
  'ID': id,
  'Name': name,
  'Permission': 'full',
  'FormationBase': formation,
  'FormationDetail': '',
  'Progression': 'Single',
  'phrases': [
    for (var i = 0; i < phrases.length; i++)
      {
        'name': const ['A1', 'A2', 'B1', 'B2'][i],
        'figures': phrases[i],
      },
  ],
};

/// Its pass through passes the first shadows, one band phase over from the
/// second shadows it starred with.
final _anotherSlice = _payload(
  '10263',
  'Another Slice of Pinewoods',
  'Duple Minor - Improper',
  [
    ['(4) Neighbor balance', '(12) Neighbor swing'],
    [
      '(8) Double slice left:',
      '     (4) On left diagonal, go forward to S1',
      '     (4) On other diagonal, fall back to S2',
      '(6) Star right 3/4 [with shadow S2]',
      '(2) Pass through along (S1L)',
    ],
    ['(8) Partner right shoulder round', '(8) Partner swing'],
    ['(8) Ladies chain to neighbor', '(8) Star left 1'],
  ],
);

/// Its ladies chain is in the shadow allemande's hands fours.
final _hidebehindReel = _payload(
  '10497',
  'Hidebehind Reel',
  'Duple Minor - Indecent',
  [
    ['(8) Circle left 3/4', '(8) Partner allemande right 1 & 1/2'],
    ['(8) Shadow allemande left 1 & 1/2', '(8) Ladies chain to neighbor'],
    [
      '(4) Balance ring [with shadow]',
      '(4) Petronella turn; face next',
      '(8) Partner swing',
    ],
    [
      '(4) Balance ring',
      '(4) Petronella turn; face next',
      '(8) N2 neighbor swing',
    ],
  ],
);

/// Its second and third petronellas are in the shadow swing's hands fours.
final _petroSwing = _payload('14062', 'Petro Swing', 'Duple Minor - Improper', [
  ['(4) Balance ring', '(4) Petronella turn; face next', '(8) Shadow swing'],
  [
    '(4) Balance ring [with shadow]',
    '(4) Petronella turn',
    '(8) Neighbor swing',
  ],
  [
    '(4) Balance ring [with shadow]',
    '(4) Petronella turn; face next',
    '(8) Partner swing',
  ],
  ['(8) Men allemande left 1 & 1/2', '(8) Neighbor swing; face N2'],
]);

Formation _ok(Result<Formation, OpError> result) =>
    (result as Ok<Formation, OpError>).value;

Future<Dance> _dance(Map<String, Object?> payload) async {
  final adapter = core.CallersBoxAdapter();
  final records = await adapter.discover(
    core.ImportRequest(payload: jsonEncode(payload)),
  );
  final draft = adapter.parse(await adapter.fetch(records.single));
  return (parseDance(bridgeCoreDance(danceAsDanced(draft)).record)
          as Ok<Dance, DanceParseError>)
      .value;
}

/// The warnings of [run] other than the import's, as `kind@opIndex`.
List<String> _warnings(DanceRun run) => [
  for (final w in run.warnings) '${w.kind.key}@${w.opIndex}',
];

void main() {
  for (final (payload, warnings) in [
    (
      _anotherSlice,
      ['assumedProgression@6', 'shadowPhaseRetry@4', 'endEffectSwap@4'],
    ),
    (_hidebehindReel, ['assumedProgression@7', 'shadowPhaseRetry@3']),
    (_petroSwing, ['assumedProgression@7', 'shadowPhaseRetry@2']),
  ]) {
    test('${payload['Name']} compiles from the shadows\' grouping', () async {
      final run = (await runCallersBoxPayload(jsonEncode(payload))).single;
      expect(run.outcome, DanceOutcome.compiled, reason: '${run.detail}');
      expect(_warnings(run), warnings);
    });

    test('${payload['Name']} does not compile without the last resorts', () {
      // The shadows' grouping is a last resort (§10.15): the Caller's Box
      // import's first pass, without them, does not reach it.
      return _dance(payload).then((dance) {
        expect(
          withoutWholeDanceRetries(() => compile(dance)),
          isNot(isA<Compiled>()),
        );
        expect(compile(dance), isA<Compiled>());
      });
    });
  }

  group('shadowPhaseReadingAfter', () {
    final start = startingFormation(FormationType.dupleImproper, handsFour: 3);
    const shadowSwing = Swing(who: WhoSet.shadows);
    const shadowPass = PassThrough(who: WhoSet.shadows);

    /// Petro Swing's shadow swing (figure 2), danced one band phase over
    /// from where the petronella before it leaves the set.
    Future<(Formation, Formation)> petroShadowSwing() async {
      final dance = await _dance(_petroSwing);
      expect(dance.figures[1].operation, isA<Swing>());
      final fold = FigureFold();
      final handed = _ok(
        fold.step(dance.figures[0], dance.instantiate(), index: 0),
      );
      final left = _ok(fold.step(dance.figures[1], handed, index: 1));
      return (handed, left);
    }

    test('is off outside withShadowPhaseKept', () async {
      final (handed, left) = await petroShadowSwing();
      expect(
        shadowPhaseReadingAfter(
          const Swing(who: WhoSet.shadows),
          handed,
          left,
          flagged: false,
        ),
        isNull,
      );
      expect(
        shadowPhaseReadingAfter(shadowPass, start, start, flagged: false),
        isNull,
      );
    });

    test('keeps the set one band phase over after a figure that danced its '
        'shadows there and handed it back', () async {
      final (handed, left) = await petroShadowSwing();
      expect(shadowSwing.handsBackShadowPhase(handed), isTrue);
      expect(isShiftedBandPhase(left), isShiftedBandPhase(handed));
      final reading = withShadowPhaseKept(
        () =>
            shadowPhaseReadingAfter(shadowSwing, handed, left, flagged: false),
      );
      expect(reading, toggleBandPhase(left));
      expect(isShiftedBandPhase(reading!), isNot(isShiftedBandPhase(handed)));
    });

    test('has no reading after a figure that danced its shadows where it '
        'was handed the set', () {
      // At the Becket start the shadows stand together one phase over, so
      // handed that phase they stand together where they are.
      final start = startingFormation(FormationType.becketCw, handsFour: 3);
      expect(shadowSwing.handsBackShadowPhase(start), isTrue);
      final becket = toggleBandPhase(start);
      expect(shadowSwing.handsBackShadowPhase(becket), isFalse);
      final left = _ok(shadowSwing.apply(becket));
      expect(
        withShadowPhaseKept(
          () => shadowPhaseReadingAfter(
            shadowSwing,
            becket,
            left,
            flagged: false,
          ),
        ),
        isNull,
      );
    });

    test('dances an unflagged pass through naming shadows one band phase '
        'over', () {
      final passed = _ok(shadowPass.apply(start));
      final reading = withShadowPhaseKept(
        () =>
            shadowPhaseReadingAfter(shadowPass, start, passed, flagged: false),
      );
      expect(reading, _ok(shadowPass.apply(toggleBandPhase(start))));
      expect(reading, isNot(passed));
      expect(isShiftedBandPhase(reading!), isTrue);
      expect(
        withShadowPhaseKept(
          () =>
              shadowPhaseReadingAfter(shadowPass, start, passed, flagged: true),
        ),
        isNull,
      );
    });

    test('has no reading for a figure that names no shadows, or a diagonal '
        'pass through', () {
      withShadowPhaseKept(() {
        for (final operation in const <Operation>[
          Swing(who: WhoSet.partners),
          PassThrough(),
          PassThrough(dir: Direction.leftDiagonal, who: WhoSet.shadows),
        ]) {
          expect(
            shadowPhaseReadingAfter(operation, start, start, flagged: false),
            isNull,
            reason: '$operation',
          );
        }
      });
    });
  });
}
