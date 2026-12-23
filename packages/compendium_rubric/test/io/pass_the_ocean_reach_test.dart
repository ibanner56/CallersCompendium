// Corpus guard for `pass_the_ocean` naming a numbered neighbour
// (docs/taxonomy.md, the `pass_the_ocean` entry; the figure itself is
// guarded in test/ops/pass_the_ocean_reach_test.dart). The dance is the
// Caller's Box record verbatim (permission `full`), kept under
// test/io/callersbox/.
import 'dart:io';

import 'package:compendium_rubric/compendium_rubric.dart';
import 'package:test/test.dart';

String _record(String name) => File(
  'test/io/callersbox/$name.json',
).readAsStringSync().replaceFirst('\uFEFF', '');

void main() {
  test('Rum Raisin (#19752) compiles on the reading that puts the '
      'progression on its pass through along: "Pass the ocean / Balance wave '
      'of four (N2R,WL)" then comes after it, with the neighbours it '
      'brought', () async {
    final run = (await runCallersBoxPayload(
      _record('rum_raisin'),
      label: '19752',
    )).single;

    expect(run.outcome, DanceOutcome.compiled, reason: '$run');
    // The reading, not only the outcome: with the progression assumed on the
    // last figure the dance also compiles, through a whole-dance retry, and
    // would say nothing about this figure.
    expect(run.assumedProgressionAt, 1, reason: '$run');
  });
}
