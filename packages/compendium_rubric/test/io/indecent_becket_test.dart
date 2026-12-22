// Guard tests for Hudson's ruling of 2026-12-22 on Caller's Box records whose
// formation detail reads "Indecent becket": read it strictly, each couple's
// lark and robin in each other's places, with no second try from the plain
// Becket start. Each dance's figure lines are the Caller's Box record's own
// (permission `full`).
import 'dart:convert';
import 'dart:io';

import 'package:compendium_core/compendium_core.dart' as core;
import 'package:compendium_rubric/compendium_rubric.dart';
import 'package:test/test.dart';

/// A Caller's Box payload from its figure lines.
String _payload(
  String id, {
  required String detail,
  required String direction,
  required List<List<String>> phrases,
}) => jsonEncode({
  'ID': id,
  'Name': 'Caller\'s Box #$id',
  'Authors': ['Test'],
  'Permission': 'full',
  'FormationBase': 'Duple Minor - Becket',
  'FormationDetail': detail,
  'Progression': 'Single',
  'Direction': direction,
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

/// Contradiction (Caller's Box #2662), Becket CW.
String _contradiction({String detail = 'Indecent becket'}) => _payload(
  '2662',
  detail: detail,
  direction: 'CW',
  phrases: [
    ['(8) Women swing', '(8) Partner swing'],
    ['(8) Right and left through with partner', '(8) Hey 1/2 (WR;NL;MR;PL)'],
    ['(8) Women allemande left 1 & 1/2', '(8) Neighbor swing'],
    [
      '(8) In long lines, go forward and back',
      '(6) Circle left 3/4',
      '(2) Shift left',
    ],
  ],
);

/// Overbalanced (Caller's Box #4556), Becket CCW.
String _overbalanced({String detail = 'Indecent becket'}) => _payload(
  '4556',
  detail: detail,
  direction: 'CCW',
  phrases: [
    ['(4) Partner balance', '(12) Partner swing'],
    [
      '(8) Women allemande right 1 & 1/2',
      '(4) Neighbor star promenade 1/2 (WR)',
      '(4) Neighbor butterfly whirl clockwise',
    ],
    ['(6) Men right shoulder round 1', '(10) Neighbor swing'],
    [
      '(4) Balance ring',
      '(4) Partner Jersey twirl',
      '(4) Balance ring [with N2]',
      '(4) Petronella turn',
    ],
  ],
);

/// Becket Lines (Caller's Box #18302), a plain Becket CW dance that ends in a
/// partner swing, so that every couple ends normalized.
String _becketLines({String detail = ''}) => _payload(
  '18302',
  detail: detail,
  direction: 'CW',
  phrases: [
    ['(8) Slice left', '(8) In long lines, go forward and back'],
    ['(8) Circle left 1', '(8) Star right 1'],
    ['(8) Star left 1', '(8) Circle right 1'],
    ['(16) Partner swing'],
  ],
);

Future<DanceRun> _run(String payload) async =>
    (await runCallersBoxPayload(payload, label: 'test')).single;

core.Formation _becket(String? detail, {bool ccw = false}) => core.Formation(
  ccw ? core.FormationShape.becketCcw : core.FormationShape.becketCw,
  detail: detail,
);

void main() {
  group('rubricFormationKey', () {
    test('a Becket whose detail says Indecent is an Indecent Becket of the '
        'same sense', () {
      for (final detail in [
        'Indecent becket',
        'indecent Becket',
        'indecent_becket',
        'Indecent becket; Wave of four (PL,MR)',
        'Long wave (PR, women face in); INDECENT',
      ]) {
        expect(
          FormationType.fromKey(rubricFormationKey(_becket(detail))),
          FormationType.indecentBecketCw,
          reason: detail,
        );
        expect(
          FormationType.fromKey(rubricFormationKey(_becket(detail, ccw: true))),
          FormationType.indecentBecketCcw,
          reason: detail,
        );
      }
    });

    test('any other Becket keeps its shape', () {
      for (final detail in [
        null,
        '',
        'Line of four facing down',
        'Decent becket',
        'Indecently fast',
        'Unindecent',
      ]) {
        expect(
          FormationType.fromKey(rubricFormationKey(_becket(detail))),
          FormationType.becketCw,
          reason: '$detail',
        );
        expect(
          FormationType.fromKey(rubricFormationKey(_becket(detail, ccw: true))),
          FormationType.becketCcw,
          reason: '$detail',
        );
      }
    });

    test('a shape that is not Becket keeps its name whatever its detail', () {
      for (final shape in core.FormationShape.values) {
        if (shape == core.FormationShape.becketCw ||
            shape == core.FormationShape.becketCcw) {
          continue;
        }
        expect(
          rubricFormationKey(core.Formation(shape, detail: 'Indecent becket')),
          shape.name,
          reason: shape.name,
        );
      }
    });
  });

  test('Contradiction (#2662, Becket CW) compiles from the Indecent Becket '
      'start, unwarned about its formation', () async {
    final run = await _run(_contradiction());

    expect(run.outcome, DanceOutcome.compiled, reason: '$run');
    expect(
      run.warnings.map((w) => w.kind),
      isNot(contains(WarningKind.unrecognizedFormation)),
    );
  });

  test('started as a plain Becket, Contradiction lands elsewhere', () async {
    final run = await _run(_contradiction(detail: ''));

    expect(run.outcome, DanceOutcome.mismatch, reason: '$run');
  });

  test('Overbalanced (#4556, Becket CCW) compiles from the Indecent Becket '
      'start', () async {
    final run = await _run(_overbalanced());

    expect(run.outcome, DanceOutcome.compiled, reason: '$run');
  });

  test('started as a plain Becket, Overbalanced lands elsewhere', () async {
    final run = await _run(_overbalanced(detail: ''));

    expect(run.outcome, DanceOutcome.mismatch, reason: '$run');
  });

  group('the detail is read strictly: the plain Becket start is not tried', () {
    test('Becket Lines (#18302) compiles as the plain Becket it is', () async {
      final run = await _run(_becketLines());

      expect(run.outcome, DanceOutcome.compiled, reason: '$run');
    });

    test('marked Indecent, the same dance lands elsewhere: its last swing '
        'leaves each couple normalized', () async {
      final run = await _run(_becketLines(detail: 'Indecent becket'));

      expect(run.outcome, DanceOutcome.mismatch, reason: '$run');
    });
  });

  group('the app\'s check reads a stored dance\'s detail the same way', () {
    Future<core.Dance> stored(String payload) async {
      final adapter = core.CallersBoxAdapter();
      final found = await adapter.discover(
        core.ImportRequest(payload: payload),
      );
      return adapter.parse(await adapter.fetch(found.single)).dance;
    }

    /// [dance] with its last figure marked as the progression, as the app's
    /// user marks it, and no import behind it when [byHand].
    core.Dance marked(core.Dance dance, {bool byHand = false}) {
      final figures = [...decodedFigures(dance)!];
      figures[figures.length - 1] = figures.last.copyWith(progression: true);
      final now = DateTime.utc(2020);
      return byHand
          ? core.Dance(
              id: 'by-hand',
              title: dance.title,
              formation: dance.formation,
              progression: dance.progression,
              figures: figures,
              createdAt: now,
              updatedAt: now,
            )
          : dance.copyWith(figures: figures);
    }

    test('an imported Contradiction works; as a plain Becket it does not '
        'progress', () async {
      expect(
        verifyDance(marked(await stored(_contradiction()))),
        const Works(),
      );
      expect(
        verifyDance(marked(await stored(_contradiction(detail: '')))),
        isA<DoesNotProgress>(),
      );
    });

    test('so does one entered by hand, with no import behind it', () async {
      final byHand = marked(await stored(_contradiction()), byHand: true);
      expect(byHand.provenance, isNull);
      expect(verifyDance(byHand), const Works());

      final plain = marked(
        await stored(_contradiction(detail: '')),
        byHand: true,
      );
      expect(verifyDance(plain), isA<DoesNotProgress>());
    });
  });

  group('an Indecent Becket is not stapled into a line of four', () {
    /// The Dance Gypsy (Caller's Box #10371), a Becket record that starts in
    /// a line of four and compiles only through the Swingline Stapler.
    String danceGypsy({required String detail}) {
      final record =
          jsonDecode(
                File(
                  'test/io/callersbox/failing_core/10371.json',
                ).readAsStringSync().replaceFirst('\uFEFF', ''),
              )
              as Map<String, Object?>;
      return jsonEncode({...record, 'FormationDetail': detail});
    }

    const line = 'Line of four facing down (M1-W1-M2-W2)';

    test('the record as it is compiles stapled', () async {
      final run = await _run(danceGypsy(detail: line));

      expect(run.outcome, DanceOutcome.compiled, reason: '$run');
    });

    test('marked Indecent as well, it is read from the Indecent Becket '
        'start alone, as it is with no line of four stated', () async {
      final both = await _run(danceGypsy(detail: 'Indecent becket; $line'));
      final indecentOnly = await _run(danceGypsy(detail: 'Indecent becket'));

      expect(both.outcome, isNot(DanceOutcome.compiled), reason: '$both');
      expect(both.outcome, indecentOnly.outcome);
      expect(both.detail, indecentOnly.detail);
    });

    test('stapleLineFacing reads no line for it', () async {
      final adapter = core.CallersBoxAdapter();
      Future<core.Dance> danced(String detail) async {
        final found = await adapter.discover(
          core.ImportRequest(payload: danceGypsy(detail: detail)),
        );
        return danceAsDanced(adapter.parse(await adapter.fetch(found.single)));
      }

      expect(stapleLineFacing(await danced(line)), FaceDirection.down);
      expect(stapleLineFacing(await danced('Indecent becket; $line')), isNull);
    });
  });
}
