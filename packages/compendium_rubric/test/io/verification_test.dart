/// [verifyDance]: the ADR-008 §3.1 state an app shows for a stored dance.
library;

import 'dart:io';

import 'package:compendium_core/compendium_core.dart' as core;
import 'package:compendium_core/testing.dart' as core_test;
import 'package:compendium_rubric/compendium_rubric.dart';
import 'package:test/test.dart';

/// The Caller's Box #14948 fixture `callersbox_integration_test.dart`
/// describes: it structures completely and compiles with the progression
/// the import assumes on its last figure.
Future<core.Dance> _onceMoreWithFeeling() async {
  final payload = File(
    'test/io/callersbox/once_more_with_feeling.json',
  ).readAsStringSync().replaceFirst('﻿', '');
  final adapter = core.CallersBoxAdapter();
  final discovered = await adapter.discover(
    core.ImportRequest(payload: payload),
  );
  return adapter.parse(await adapter.fetch(discovered.single)).dance;
}

List<core.Figure> _figures(core.Dance dance) => [...decodedFigures(dance)!];

/// [dance] with its own record marking figure [at] as the progression.
core.Dance _marking(core.Dance dance, int at) {
  final figures = _figures(dance);
  figures[at] = figures[at].copyWith(progression: true);
  return dance.copyWith(figures: figures);
}

DanceRun _run(
  DanceOutcome outcome, {
  int? stoppedAt,
  List<int> assumed = const [],
  bool deferred = false,
}) => DanceRun(
  title: 't',
  outcome: outcome,
  sourceId: null,
  label: 'l',
  assumedProgressionAt: assumed.isEmpty ? null : assumed.first,
  warnings: [
    for (final at in assumed)
      Warning(WarningKind.assumedProgression, opIndex: at, detail: 'x'),
  ],
  stoppedAt: stoppedAt,
  blockedByDeferral: deferred,
);

void main() {
  group('a stored dance', () {
    test('compiles as the import does, with the same assumption', () async {
      final dance = await _onceMoreWithFeeling();
      final last = _figures(dance).length - 1;

      final stored = runStoredDance(dance);
      expect(stored.outcome, DanceOutcome.compiled);
      expect(stored.assumedProgressionAt, last);
      expect(verifyDance(dance), WorksIfProgressionAssumed([last]));
    });

    test('works outright once its own record marks the progression', () async {
      final dance = await _onceMoreWithFeeling();
      final figures = _figures(dance);
      figures[figures.length - 1] = figures.last.copyWith(progression: true);

      expect(verifyDance(dance.copyWith(figures: figures)), const Works());
    });

    test('that refuses names the refusing line', () async {
      // Rotated to open with the closing partner swing, so it no longer
      // dances as written (as in failure_report_test.dart).
      final dance = await _onceMoreWithFeeling();
      final figures = _figures(dance);
      final rotated = [
        figures.last.copyWith(progression: true),
        ...figures.take(figures.length - 1),
      ];

      final run = runStoredDance(dance.copyWith(figures: rotated));
      expect(run.outcome, DanceOutcome.figureRefused);
      // The reading the harness keeps refuses later than the swing; the index
      // is whichever figure its detail names ("figure N", counted from 1).
      final at = run.stoppedAt!;
      expect(run.detail, startsWith('figure ${at + 1} ('));
      expect(
        verifyDance(dance.copyWith(figures: rotated)),
        isA<FigureDidNotFit>().having((v) => v.figure, 'figure', at),
      );
    });

    test('with a free-text figure cannot be checked yet', () async {
      final dance = await _onceMoreWithFeeling();
      final figures = _figures(dance);
      figures[2] = core_test.testFigure(move: core.customMove);

      expect(
        verifyDance(dance.copyWith(figures: figures)),
        const CannotCheckYet(CannotCheckReason.freeText),
      );
    });

    test(
      'a Double on the import\'s assumption reads as the rule says',
      () async {
        final dance = (await _onceMoreWithFeeling()).copyWith(
          progression: core.Progression.double,
        );
        final last = _figures(dance).length - 1;
        final run = runStoredDance(dance);
        final assumed = {
          for (final warning in run.warnings)
            if (warning.kind == WarningKind.assumedProgression)
              topLevelFigureOf(dance, warning.opIndex!),
        };

        expect(run.assumedProgressionAt, isNotNull);
        expect(
          verifyDance(dance),
          run.outcome == DanceOutcome.compiled &&
                  assumed.every((f) => f == last)
              ? WorksIfProgressionAssumed([last])
              : const CannotCheckYet(CannotCheckReason.progressionNotMarked),
        );
      },
    );

    group('that does not mark its progression', () {
      test('is not checked on a guess at an earlier figure', () async {
        // Rotated so the import's guess can no longer be the last figure.
        final dance = await _onceMoreWithFeeling();
        final figures = _figures(dance);
        final rotated = [figures.last, ...figures.take(figures.length - 1)];

        expect(
          verifyDance(dance.copyWith(figures: rotated)),
          const CannotCheckYet(CannotCheckReason.progressionNotMarked),
        );
      });

      test('is checked once its record marks one', () async {
        final dance = await _onceMoreWithFeeling();
        final last = _figures(dance).length - 1;

        expect(verifyDance(_marking(dance, last)), const Works());
      });
    });

    test('a deferred move names its line', () async {
      final dance = await _onceMoreWithFeeling();
      final figures = _figures(dance);
      figures[1] = core_test.testFigure(move: 'trade_the_wave');

      expect(
        verifyDance(dance.copyWith(figures: figures)),
        const CannotCheckYet(CannotCheckReason.deferred, figure: 1),
      );
    });

    group('a promenade with no where', () {
      Future<core.Dance> withBarePromenade({
        required core.ProvenanceSource? source,
      }) async {
        final dance = await _onceMoreWithFeeling();
        final figures = _figures(dance);
        figures[4] = core_test.testFigure(
          move: 'promenade',
          params: const {'who': 'partners'},
        );
        return dance.copyWith(
          figures: figures,
          provenance: source == null
              ? null
              : core.Provenance(source: source, importedAt: DateTime.utc(2020)),
        );
      }

      test('stops a Caller\'s Box dance as an import problem', () async {
        final dance = await withBarePromenade(
          source: core.ProvenanceSource.callersbox,
        );
        expect(runStoredDance(dance).outcome, DanceOutcome.unstructured);
        expect(
          verifyDance(dance),
          const CannotCheckYet(CannotCheckReason.freeText),
        );
      });

      for (final source in [null, core.ProvenanceSource.contradb]) {
        test(
          'is compiled for ${source?.name ?? 'a hand-entered'} dance',
          () async {
            final run = runStoredDance(await withBarePromenade(source: source));
            expect(run.outcome, isNot(DanceOutcome.unstructured));
            expect(run.attempted, isTrue);
          },
        );
      }
    });

    test('with no figures cannot be checked yet', () async {
      final dance = await _onceMoreWithFeeling();

      expect(
        verifyDance(dance.copyWith(figures: const [])),
        const CannotCheckYet(CannotCheckReason.noFigures),
      );
    });
  });

  group('each outcome maps to its ADR-008 state', () {
    late core.Dance dance;
    late int last;
    setUpAll(() async {
      final unmarked = await _onceMoreWithFeeling();
      last = _figures(unmarked).length - 1;
      dance = _marking(unmarked, last);
    });

    final cases = <String, (DanceRun, Verification)>{
      'compiled as recorded': (_run(DanceOutcome.compiled), const Works()),
      'compiled on an assumption at an earlier figure': (
        _run(DanceOutcome.compiled, assumed: [3]),
        const CannotCheckYet(CannotCheckReason.progressionNotMarked),
      ),
      'compiled on two assumptions': (
        _run(DanceOutcome.compiled, assumed: [1, 3]),
        const CannotCheckYet(CannotCheckReason.progressionNotMarked),
      ),
      'mismatch': (_run(DanceOutcome.mismatch), const DoesNotProgress()),
      'mismatch on an assumption': (
        _run(DanceOutcome.mismatch, assumed: [5]),
        const CannotCheckYet(CannotCheckReason.progressionNotMarked),
      ),
      'refused on an assumption': (
        _run(DanceOutcome.figureRefused, stoppedAt: 2, assumed: [5]),
        const CannotCheckYet(CannotCheckReason.progressionNotMarked),
      ),
      'refused at a figure': (
        _run(DanceOutcome.figureRefused, stoppedAt: 4),
        const FigureDidNotFit(4),
      ),
      'refused for the whole dance': (
        _run(DanceOutcome.figureRefused),
        const FigureDidNotFit(null),
      ),
      'refused on a deferred parameter': (
        _run(DanceOutcome.figureRefused, stoppedAt: 4, deferred: true),
        const CannotCheckYet(CannotCheckReason.deferred, figure: 4),
      ),
      'crashed': (
        _run(DanceOutcome.crashed),
        const CannotCheckYet(CannotCheckReason.internalError),
      ),
      'unsupported, deferred': (
        _run(DanceOutcome.unsupported, deferred: true),
        const CannotCheckYet(CannotCheckReason.deferred),
      ),
      'unsupported, deferred at a figure': (
        _run(DanceOutcome.unsupported, stoppedAt: 1, deferred: true),
        const CannotCheckYet(CannotCheckReason.deferred, figure: 1),
      ),
      'unsupported': (
        _run(DanceOutcome.unsupported),
        const CannotCheckYet(CannotCheckReason.unsupported),
      ),
      'unstructured': (
        _run(DanceOutcome.unstructured),
        const CannotCheckYet(CannotCheckReason.freeText),
      ),
      'empty': (
        _run(DanceOutcome.empty),
        const CannotCheckYet(CannotCheckReason.noFigures),
      ),
      'adapter failed': (
        _run(DanceOutcome.adapterFailed),
        const CannotCheckYet(CannotCheckReason.unreadable),
      ),
    };

    test('every outcome has a case', () {
      expect({
        for (final (run, _) in cases.values) run.outcome,
      }, DanceOutcome.values.toSet());
    });

    for (final MapEntry(key: name, value: (run, expected)) in cases.entries) {
      test(name, () => expect(verificationOf(run, dance), expected));
    }

    group('an assumption at the very last figure is the accepted gap', () {
      test('compiled', () async {
        final unmarked = await _onceMoreWithFeeling();
        for (final d in [unmarked, dance]) {
          expect(
            verificationOf(_run(DanceOutcome.compiled, assumed: [last]), d),
            WorksIfProgressionAssumed([last]),
          );
          expect(
            verificationOf(
              _run(DanceOutcome.compiled, assumed: [last, last]),
              d,
            ),
            WorksIfProgressionAssumed([last]),
          );
        }
      });

      test('but not a mismatch or a refusal', () {
        for (final run in [
          _run(DanceOutcome.mismatch, assumed: [last]),
          _run(DanceOutcome.figureRefused, stoppedAt: 2, assumed: [last]),
        ]) {
          expect(
            verificationOf(run, dance),
            const CannotCheckYet(CannotCheckReason.progressionNotMarked),
          );
        }
      });
    });

    test(
      'an unmarked dance that runs without a guess is not checked',
      () async {
        final unmarked = await _onceMoreWithFeeling();
        for (final run in [
          _run(DanceOutcome.compiled),
          _run(DanceOutcome.mismatch),
          _run(DanceOutcome.figureRefused, stoppedAt: 2),
        ]) {
          expect(
            verificationOf(run, unmarked),
            const CannotCheckYet(CannotCheckReason.progressionNotMarked),
          );
        }
        // A reason that is not the progression's still wins.
        expect(
          verificationOf(
            _run(DanceOutcome.figureRefused, stoppedAt: 2, deferred: true),
            unmarked,
          ),
          const CannotCheckYet(CannotCheckReason.deferred, figure: 2),
        );
      },
    );
  });

  group('figure indexes are the lines the app lists', () {
    test('a sequence\'s children all report the sequence\'s line', () async {
      final dance = await _onceMoreWithFeeling();
      final figures = _figures(dance);
      final count = figures.length;
      figures[2] = core.Figure.sequence(
        figures: [
          core_test.testFigure(move: 'swing'),
          core_test.testFigure(move: 'balance'),
          core_test.testFigure(move: 'swing'),
        ],
        beats: 16,
      );
      final withSequence = _marking(dance.copyWith(figures: figures), 0);

      // Danced positions 0, 1 | 2, 3, 4 (the sequence) | 5 ... count + 1.
      expect(topLevelFigureOf(withSequence, 1), 1);
      expect(topLevelFigureOf(withSequence, 2), 2);
      expect(topLevelFigureOf(withSequence, 4), 2);
      expect(topLevelFigureOf(withSequence, 5), 3);
      expect(topLevelFigureOf(withSequence, count + 1), count - 1);
      expect(topLevelFigureOf(withSequence, count + 2), isNull);
      expect(topLevelFigureOf(withSequence, -1), isNull);
      expect(
        verificationOf(
          _run(DanceOutcome.figureRefused, stoppedAt: 3),
          withSequence,
        ),
        const FigureDidNotFit(2),
      );
      expect(
        verificationOf(
          _run(DanceOutcome.compiled, assumed: [count + 1]),
          withSequence,
        ),
        WorksIfProgressionAssumed([count - 1]),
      );
      expect(
        verificationOf(
          _run(DanceOutcome.unsupported, stoppedAt: 3, deferred: true),
          withSequence,
        ),
        const CannotCheckYet(CannotCheckReason.deferred, figure: 2),
      );
    });
  });
}
