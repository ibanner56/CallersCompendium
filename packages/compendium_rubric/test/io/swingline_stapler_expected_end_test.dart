// Guard for the Swingline Stapler's expected end (docs/fundamentals.md
// §10.10) on a multiple progression. The dance is the Caller's Box record
// verbatim (permission `full`), kept under test/io/callersbox/.
import 'dart:io';

import 'package:compendium_core/compendium_core.dart' as core;
import 'package:compendium_rubric/compendium_rubric.dart';
import 'package:test/test.dart';

String _record(String name) => File(
  'test/io/callersbox/$name.json',
).readAsStringSync().replaceFirst('\uFEFF', '');

Future<core.Dance> _danced(String name) async {
  final adapter = core.CallersBoxAdapter();
  final found = await adapter.discover(
    core.ImportRequest(payload: _record(name)),
  );
  return danceAsDanced(adapter.parse(await adapter.fetch(found.single)));
}

/// [dance] with exactly the figures [at] marked as its progressions.
core.Dance _marked(core.Dance dance, Set<int> at) => dance.copyWith(
  figures: [
    for (final (i, figure) in decodedFigures(dance)!.indexed)
      figure.copyWith(progression: at.contains(i)),
  ],
);

void main() {
  group('Penguin Quits! (#2109), a Double dance that starts in a line of '
      'four and ends with a swing', () {
    test('is a record the import staples, in a line facing down', () async {
      // The import's side only: this is the gate that makes the pipeline
      // tests below try the Stapler at all. The compile test sets the
      // Stapler itself and does not depend on it.
      expect(
        stapleLineFacing(await _danced('penguin_quits')),
        FaceDirection.down,
      );
    });

    test('is judged against the Stapler\'s end on the reading that places '
        'both progressions, instead of throwing from the oracle', () async {
      final bridged = bridgeCoreDance(
        await _danced('penguin_quits'),
        useNextNeighborsFallback: true,
      );
      final dance =
          (parseDance(bridged.record) as Ok<Dance, DanceParseError>).value;
      expect(dance.figures.where((f) => f.progression), hasLength(2));

      final result = withSwinglineStapler(
        FaceDirection.down,
        () => compile(dance),
      );

      // Every figure ran, so the end check was made: a reading stopped at a
      // figure would never reach the expected end this guard is about.
      expect(result, isNot(isA<CompileError>()), reason: '$result');
      // And the end it was judged against is the Stapler's: the plain start
      // progressed twice, then taken into its lines, a whole hands four in
      // one row.
      final end =
          (const Swing(who: WhoSet.ones, face: FaceDirection.down).staplerStart(
                    const ProgressionCriterion(
                      count: 2,
                    ).expected(dance.instantiate()),
                  )
                  as Ok<Formation, OpError>)
              .value;
      expect(end.dancersInRow(0), hasLength(4));
      expect(switch (result) {
        Mismatch(:final expected) => expected,
        Compiled(:final finalFormation) => finalFormation,
        CompileError() => null,
      }, end);
    });

    test('gets an answer from the app\'s check with both progressions '
        'marked, not an internal error', () async {
      final dance = await _danced('penguin_quits');
      final figures = decodedFigures(dance)!;
      expect(figures, hasLength(7));
      expect(figures[1].move, 'swing');
      expect(figures[6].move, 'swing');

      expect(
        verifyDance(_marked(dance, {1, 6})),
        isNot(const CannotCheckYet(CannotCheckReason.internalError)),
      );
    });

    test('is not reported as a crash by the import', () async {
      final run = (await runCallersBoxPayload(
        _record('penguin_quits'),
        label: '2109',
      )).single;

      expect(run.outcome, isNot(DanceOutcome.crashed), reason: '$run');
    });
  });
}
