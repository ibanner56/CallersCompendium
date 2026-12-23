// Corpus guard for a diagonal chain that trades a dancer with a couple
// waiting out (docs/taxonomy.md, the `chain` entry; the figure itself is
// guarded in test/ops/chain_test.dart). The dance is the Caller's Box record
// verbatim (permission `full`), kept under test/io/callersbox/.
import 'dart:io';

import 'package:compendium_rubric/compendium_rubric.dart';
import 'package:test/test.dart';

String _record(String name) => File(
  'test/io/callersbox/$name.json',
).readAsStringSync().replaceFirst('\uFEFF', '');

void main() {
  test('The Second Ring (#10722) compiles with its two progressions on its '
      'two "Petronella turn; face next": the first sends the end couples out, '
      'and after "On left diagonal, ladies chain to shadow" the robins who '
      'chained to them wait out there, so "Ladies chain to neighbor N3" is '
      'danced in the hands fours between', () async {
    final run = (await runCallersBoxPayload(
      _record('the_second_ring'),
      label: '10722',
    )).single;

    expect(run.outcome, DanceOutcome.compiled, reason: '$run');
    // The reading, not only the outcome: the first progression is the first
    // petronella, which the source ends "face next". That is the reading
    // with couples waiting out when the diagonal chain is danced.
    expect(run.assumedProgressionAt, 2, reason: '$run');
    // And it compiled as danced: nothing but the two assumed progressions,
    // so no retry and no repair at the ends stands in for the mark.
    expect(
      [for (final warning in run.warnings) warning.kind],
      [WarningKind.assumedProgression, WarningKind.assumedProgression],
      reason: '$run',
    );
  });
}
