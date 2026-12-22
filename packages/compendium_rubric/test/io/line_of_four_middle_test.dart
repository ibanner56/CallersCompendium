// Guard tests for the line of four a couple forms after swinging in its own
// row ahead of the other two (`docs/taxonomy.md`, `down_the_hall`): that
// couple keeps the middle of the line. Each dance's figure lines are the
// Caller's Box record's own (permission `full`); the order a record states
// for its line is not read, and is quoted here only as what the line should
// be.
import 'dart:convert';

import 'package:compendium_rubric/compendium_rubric.dart';
import 'package:test/test.dart';

/// A Caller's Box payload of a Duple Improper dance from its figure lines.
String _payload(String id, List<List<String>> phrases) => jsonEncode({
  'ID': id,
  'Name': 'Caller\'s Box #$id',
  'Authors': ['Test'],
  'Permission': 'full',
  'FormationBase': 'Duple Minor - Improper',
  'FormationDetail': '',
  'Progression': 'Single',
  'Direction': '',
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

/// Ray's Ribs (Caller's Box #17792). The neighbour swing leaves the ones in
/// the lower row of their hands four, so their own swing ends below the
/// twos, facing down, and the line the record states has them in the middle.
final String _raysRibs = _payload('17792', [
  ['(8) Neighbor do-si-do', '(8) Neighbor swing'],
  ['(8) In long lines, go forward and back', '(8) Ones swing'],
  [
    '(6) In a line of four, go down the hall (W2-M1-W1-M2)',
    '(2) Turn alone',
    '(6) In a line of four, go up the hall (W2-M1-W1-M2)',
    '(2) Bend the line',
  ],
  ['(8) Circle left 1', '(8) Star left 1'],
]);

/// A Pocketful of Pumpernickel (Caller's Box #17964), the mirror: the twos
/// swing above the ones and the line goes up the hall first, twos in the
/// middle.
final String _pocketfulOfPumpernickel = _payload('17964', [
  ['(8) Neighbor do-si-do', '(8) Neighbor swing'],
  ['(8) In long lines, go forward and back', '(8) Twos swing'],
  [
    '(6) In a line of four, go up the hall (M1-W2-M2-W1)',
    '(2) Turn alone',
    '(6) In a line of four, go down the hall (M1-W2-M2-W1)',
    '(2) Bend the line',
  ],
  ['(8) Circle left 1', '(8) Ones swing'],
]);

Future<DanceRun> _run(String payload) async =>
    (await runCallersBoxPayload(payload, label: 'test')).single;

void main() {
  test('Ray\'s Ribs (#17792) compiles: the ones, swung below their twos, '
      'go down the hall in the middle', () async {
    final run = await _run(_raysRibs);

    expect(run.outcome, DanceOutcome.compiled, reason: '$run');
    expect(run.warnings.map((w) => w.kind), [WarningKind.assumedProgression]);
  });

  test('A Pocketful of Pumpernickel (#17964) compiles: the twos, swung '
      'above their ones, go up the hall in the middle', () async {
    final run = await _run(_pocketfulOfPumpernickel);

    expect(run.outcome, DanceOutcome.compiled, reason: '$run');
    expect(run.warnings.map((w) => w.kind), [WarningKind.assumedProgression]);
  });
}
