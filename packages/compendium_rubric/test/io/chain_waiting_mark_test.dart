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
  test('The Second Ring (#10722) compiles: after "On left diagonal, ladies '
      'chain to shadow" the robins who chained to the couples waiting out at '
      'the ends wait out there, and "Ladies chain to neighbor N3" is danced '
      'in the hands fours between them', () async {
    final run = (await runCallersBoxPayload(
      _record('the_second_ring'),
      label: '10722',
    )).single;

    expect(run.outcome, DanceOutcome.compiled, reason: '$run');
    // The reading, not only the outcome: the progression is assumed on the
    // diagonal chain, as it was while the dance landed elsewhere.
    expect(run.assumedProgressionAt, 4, reason: '$run');
  });
}
