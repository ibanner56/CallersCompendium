// The app's check on a Becket dance whose couples go round the ends in the
// lines (`docs/fundamentals.md` §10.2.5): giving such a couple its new
// number must cost no placement of the progression marks that verified
// before. Bubba's Dance #2 is the Caller's Box record verbatim (permission
// `full`), kept under test/io/callersbox/.
import 'dart:io';

import 'package:compendium_core/compendium_core.dart' as core;
import 'package:compendium_rubric/compendium_rubric.dart';
import 'package:test/test.dart';

Future<core.Dance> _bubbasDance2() async {
  final payload = File(
    'test/io/callersbox/bubbas_dance_2.json',
  ).readAsStringSync().replaceFirst('\uFEFF', '');
  final adapter = core.CallersBoxAdapter();
  final found = await adapter.discover(core.ImportRequest(payload: payload));
  return adapter.parse(await adapter.fetch(found.single)).dance;
}

/// [dance] with exactly the figures [at] marked as its progressions.
core.Dance _marked(core.Dance dance, Set<int> at) => dance.copyWith(
  figures: [
    for (final (i, figure) in decodedFigures(dance)!.indexed)
      figure.copyWith(progression: at.contains(i)),
  ],
);

void main() {
  test('Bubba\'s Dance #2, its progressions marked on the second circle and '
      'the partner swing, still verifies', () async {
    final dance = await _bubbasDance2();
    final figures = decodedFigures(dance)!;
    expect(figures, hasLength(9));
    expect(figures[6].move, 'circle');
    expect(figures[8].move, 'swing');

    // A couple round each end is renumbered on the way, and with the right
    // numbers its last pass through is refused (the count of third
    // neighbours cannot go round the corner of the set). The check passes
    // on the numbers as danced, as it did before the number rule.
    final (verdict, renumbered) = watchRoundTheEnds(
      () => verifyDance(_marked(dance, {6, 8})),
    );
    expect(renumbered, isTrue);
    expect(verdict, const Works());
  });
}
