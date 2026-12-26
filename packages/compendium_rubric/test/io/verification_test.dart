/// [verifyDance]: the ADR-008 §3.1 state an app shows for a stored dance.
library;

import 'dart:convert';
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

/// Creme Fraiche (Caller's Box #16401, permission `full`), a Double whose
/// diagonal right and left through carries both progressions, as
/// `callersbox_integration_test.dart` records it.
final _cremeFraiche = jsonEncode({
  'ID': '16401',
  'Name': 'Creme Fraiche',
  'Authors': ['Test'],
  'Permission': 'full',
  'FormationBase': 'Duple Minor - Progressed improper',
  'FormationDetail': '',
  'Progression': 'Double',
  'Direction': '',
  'Mixer?': '',
  'phrases': [
    {
      'name': 'A1',
      'figures': [
        '(4) Balance ring',
        '(4) Petronella turn',
        '(4) Balance ring',
        '(4) Partner roll away (W roll R, M side-step L)',
      ],
    },
    {
      'name': 'A2',
      'figures': ['(16) Hey (ML;NR;WL;PR;ML;NR;WL)'],
    },
    {
      'name': 'B1',
      'figures': ['(4) Partner balance', '(12) Partner swing'],
    },
    {
      'name': 'B2',
      'figures': [
        '(8) On left diagonal, right and left through with partner',
        '(6) Circle right 3/4 [with N3]',
        '(2) N3 neighbor roll away (M roll L, W side-step R)',
      ],
    },
  ],
  'CallingNotes': <Object?>[],
});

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
  int customFigures = 0,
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
  customFigures: customFigures,
);

void main() {
  group('a stored dance', () {
    group('with headings, comments and diagrams', () {
      // A line that isn't a step (the main repository's ADR-014), with the
      // count an older build may have stored.
      core.Figure line(core.FigureLineKind kind, String text) =>
          core_test.testFigure(
            move: core.customMove,
            params: {
              'text': text,
              'beats': 8,
              core.lineKindParam: kind.name,
              if (kind == core.FigureLineKind.diagram)
                core.drawingParam: 'x o\no x',
            },
          );
      final heading = line(core.FigureLineKind.heading, 'Part 1');
      final comment = line(core.FigureLineKind.comment, 'All home');
      final diagram = line(core.FigureLineKind.diagram, 'Diagram');

      test('is checked as the dance without them', () async {
        final dance = await _onceMoreWithFeeling();
        final figures = _figures(dance);
        final lined = dance.copyWith(
          figures: [
            heading,
            figures.first,
            comment,
            ...figures.skip(1),
            diagram,
            comment,
          ],
        );
        expect(dancedFigures(lined), dancedFigures(dance));
        expect(
          verifyDance(dance),
          WorksIfProgressionAssumed([figures.length - 1]),
        );
        // The last figure danced, at its own place in the longer list: not
        // the comment that ends it.
        expect(
          verifyDance(lined),
          WorksIfProgressionAssumed([figures.length + 1]),
        );
        expect(
          (lined.figuresSource as core.DecodedFigures).figures[figures.length +
              1],
          figures.last,
        );
        // Nor is it read as free text the check cannot follow.
        final run = runStoredDance(lined);
        expect(run.outcome, DanceOutcome.compiled);
        expect(run.customFigures, 0);
      });

      test('is checked as the dance without the steps left out of the count, '
          'and says which line', () async {
        final dance = await _onceMoreWithFeeling();
        final figures = _figures(dance);
        final ending = figures.last.withStepMarks(uncounted: true);
        final marked = dance.copyWith(
          figures: [ending, ...figures, comment, ending],
        );
        expect(dancedFigures(marked), dancedFigures(dance));
        expect(
          verifyDance(marked),
          WorksIfProgressionAssumed([figures.length]),
        );
        // The control: counted, they are part of what is checked.
        expect(
          dancedFigures(
            marked.copyWith(
              figures: [
                for (final figure in _figures(marked)) figure.withoutStepMarks,
              ],
            ),
          ),
          isNot(dancedFigures(dance)),
        );
      });

      test('reads one inside a sequence as the step it is there', () async {
        // As an older build leaves a heading it grouped with the next figure.
        final dance = await _onceMoreWithFeeling();
        final figures = _figures(dance);
        CannotCheckYet check(core.Figure first) =>
            verifyDance(
                  dance.copyWith(
                    figures: [
                      core.Figure.sequence(
                        figures: [first, figures.first],
                        beats: 8 + figures.first.beats,
                      ),
                      ...figures.skip(1),
                    ],
                  ),
                )
                as CannotCheckYet;
        expect(check(heading), check(heading.asStep));
        expect(check(heading).reason, CannotCheckReason.freeText);
        expect(check(heading).figure, 0);
      });

      test('names a refusing line by its place in the whole list', () async {
        final dance = await _onceMoreWithFeeling();
        final figures = _figures(dance);
        final rotated = [
          figures.last.copyWith(progression: true),
          ...figures.take(figures.length - 1),
        ];
        final plain = verifyDance(dance.copyWith(figures: rotated));
        final lined = verifyDance(
          dance.copyWith(figures: [heading, comment, ...rotated]),
        );
        expect(
          (lined as FigureDidNotFit).figure,
          (plain as FigureDidNotFit).figure! + 2,
        );
      });

      test('names the free-text line, not a heading before it', () async {
        final dance = await _onceMoreWithFeeling();
        final figures = _figures(dance);
        expect(
          verifyDance(
            dance.copyWith(
              figures: [
                heading,
                core.customFigure('weave the ring', beats: 8),
                ...figures.skip(1),
              ],
            ),
          ),
          isA<CannotCheckYet>()
              .having((v) => v.reason, 'reason', CannotCheckReason.freeText)
              .having((v) => v.figure, 'figure', 1),
        );
      });

      test('alone has no figures to check', () async {
        final dance = await _onceMoreWithFeeling();
        expect(
          verifyDance(dance.copyWith(figures: [heading, comment])),
          verifyDance(dance.copyWith(figures: [])),
        );
      });
    });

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
        const CannotCheckYet(CannotCheckReason.freeText, figure: 2),
      );
    });

    test('with several free-text figures names the first line', () async {
      final dance = await _onceMoreWithFeeling();
      final figures = _figures(dance);
      // A sequence before it: danced positions 1 and 2, but one line. The
      // free text is the second child of the sequence on line 3.
      figures[1] = core.Figure.sequence(
        figures: [
          core_test.testFigure(move: 'swing'),
          core_test.testFigure(move: 'balance'),
        ],
        beats: 16,
      );
      figures[3] = core.Figure.sequence(
        figures: [
          core_test.testFigure(move: 'swing'),
          core_test.testFigure(move: core.customMove),
        ],
        beats: 16,
      );
      figures[5] = core_test.testFigure(move: core.customMove);

      expect(
        verifyDance(dance.copyWith(figures: figures)),
        const CannotCheckYet(CannotCheckReason.freeText, figure: 3),
      );
    });

    test('with free text inside a meanwhile names its line', () async {
      final dance = await _onceMoreWithFeeling();
      final figures = _figures(dance);
      figures[4] = core.Figure.meanwhile(
        figures: [
          core_test.testFigure(move: 'swing'),
          core_test.testFigure(move: core.customMove),
        ],
        beats: 8,
      );

      expect(
        verifyDance(dance.copyWith(figures: figures)),
        const CannotCheckYet(CannotCheckReason.freeText, figure: 4),
      );
    });

    group('that does not mark its progression', () {
      test('is tried only with its last figure as the progression', () async {
        // "face next" moved to figure 5: the harness then guesses figure 5,
        // and the app must not take that guess, only the last figure.
        final dance = await _onceMoreWithFeeling();
        final figures = _figures(dance);
        final last = figures.length - 1;
        figures[5] = figures[5].copyWith(note: 'face next');
        figures[last] = figures[last].copyWith(note: '');
        final moved = dance.copyWith(figures: figures);

        expect(runStoredDance(moved).assumedProgressionAt, 5);
        expect(verifyDance(moved), WorksIfProgressionAssumed([last]));
      });

      test('that cannot progress on its last figure is not checked', () async {
        // Rotated to end on the second balance ring: the dance does not
        // compile with that figure as its progression.
        final dance = await _onceMoreWithFeeling();
        final figures = _figures(dance);
        final rotated = [figures.last, ...figures.take(figures.length - 1)];
        final run = runStoredDance(
          _marking(dance.copyWith(figures: rotated), figures.length - 1),
        );

        expect(run.outcome, isNot(DanceOutcome.compiled));
        expect(
          verifyDance(dance.copyWith(figures: rotated)),
          const CannotCheckYet(CannotCheckReason.progressionNotMarked),
        );
      });

      test('is checked as recorded once it marks one', () async {
        final dance = await _onceMoreWithFeeling();
        final last = _figures(dance).length - 1;

        expect(verifyDance(_marking(dance, last)), const Works());
      });

      test('reads a mark on any figure it dances', () async {
        final dance = await _onceMoreWithFeeling();
        expect(marksProgression(dance), isFalse);
        expect(marksProgression(_marking(dance, 0)), isTrue);
      });
    });

    group('a progression marked inside a meanwhile or modifier', () {
      // Hudson, 2026-12-14: "We absolutely need to accept a progression on a
      // meanwhile or modifier". The closing petronella, the progression, is
      // wrapped with a figure that leaves the set where it was.
      Future<core.Dance> wrapped(
        core.Figure Function(List<core.Figure>, {required bool progression})
        container, {
        required bool onChild,
      }) async {
        final dance = await _onceMoreWithFeeling();
        final figures = _figures(dance);
        final last = figures.length - 1;
        figures[last] = container([
          figures[last].copyWith(progression: onChild),
          core_test.testFigure(move: 'long_lines'),
        ], progression: !onChild);
        return dance.copyWith(figures: figures);
      }

      final containers = {
        'modifier': (List<core.Figure> f, {required bool progression}) =>
            core.Figure.modifier(
              figures: f,
              beats: 8,
              progression: progression,
            ),
        'meanwhile': (List<core.Figure> f, {required bool progression}) =>
            core.Figure.meanwhile(
              figures: f,
              beats: 8,
              progression: progression,
            ),
      };

      test(
        'on a modifier\'s later figure progresses with its main one',
        () async {
          final dance = await _onceMoreWithFeeling();
          final figures = _figures(dance);
          final last = figures.length - 1;
          figures[last] = core.Figure.modifier(
            figures: [
              figures[last],
              core_test.testFigure(move: 'long_lines', progression: true),
            ],
            beats: 8,
          );
          final marked = dance.copyWith(figures: figures);

          expect(marksProgression(marked), isTrue);
          expect(verifyDance(marked), const Works());
        },
      );

      for (final MapEntry(key: name, value: container) in containers.entries) {
        test('on a figure inside a $name is the dance\'s mark', () async {
          final dance = await wrapped(container, onChild: true);
          expect(marksProgression(dance), isTrue);
          expect(verifyDance(dance), const Works());
        });

        test('on the $name itself is the dance\'s mark', () async {
          final dance = await wrapped(container, onChild: false);
          expect(marksProgression(dance), isTrue);
          expect(verifyDance(dance), const Works());
        });
      }
    });

    group('a Double that marks one figure', () {
      test('carries both progressions on a diagonal figure', () async {
        // Creme Fraiche: the diagonal right and left through is a Becket
        // move that spends both of a Double's progressions (Hudson,
        // 2026-12-05 and 2026-12-14).
        final adapter = core.CallersBoxAdapter();
        final found = await adapter.discover(
          core.ImportRequest(payload: _cremeFraiche),
        );
        final dance = danceAsDanced(
          adapter.parse(await adapter.fetch(found.single)),
        );
        final diagonal = _figures(
          dance,
        ).indexWhere((figure) => figure.move == 'right_left_through');

        expect(dance.progression, core.Progression.double);
        expect(diagonal, isNot(-1));
        expect(marksProgression(dance), isFalse);
        expect(verifyDance(_marking(dance, diagonal)), const Works());
      });

      test('carries one progression on any other figure', () async {
        final single = await _onceMoreWithFeeling();
        final dance = _marking(
          single.copyWith(progression: core.Progression.double),
          _figures(single).length - 1,
        );

        expect(verifyDance(dance), const DoesNotProgress());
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

      test('stops a Caller\'s Box dance and names the promenade, not free '
          'text', () async {
        final dance = await withBarePromenade(
          source: core.ProvenanceSource.callersbox,
        );
        expect(runStoredDance(dance).outcome, DanceOutcome.unstructured);
        expect(
          verifyDance(dance),
          const CannotCheckYet(CannotCheckReason.unsupported, figure: 4),
        );
      });

      test('gives way to a free-text figure', () async {
        final dance = await withBarePromenade(
          source: core.ProvenanceSource.callersbox,
        );
        final figures = _figures(dance);
        figures[6] = core_test.testFigure(move: core.customMove);
        expect(
          verifyDance(dance.copyWith(figures: figures)),
          const CannotCheckYet(CannotCheckReason.freeText, figure: 6),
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
      'compiled on a guess (never for a marked dance)': (
        _run(DanceOutcome.compiled, assumed: [3]),
        const CannotCheckYet(CannotCheckReason.progressionNotMarked),
      ),
      'compiled on two guesses': (
        _run(DanceOutcome.compiled, assumed: [1, 3]),
        const CannotCheckYet(CannotCheckReason.progressionNotMarked),
      ),
      'mismatch': (_run(DanceOutcome.mismatch), const DoesNotProgress()),
      'mismatch on a guess': (
        _run(DanceOutcome.mismatch, assumed: [5]),
        const CannotCheckYet(CannotCheckReason.progressionNotMarked),
      ),
      'refused on a guess': (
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
      'its record says it does not progress': (
        _run(DanceOutcome.noProgression),
        const CannotCheckYet(CannotCheckReason.noProgression),
      ),
      'unstructured, free text': (
        _run(DanceOutcome.unstructured, stoppedAt: 3, customFigures: 2),
        const CannotCheckYet(CannotCheckReason.freeText, figure: 3),
      ),
      'unstructured, no free text': (
        _run(DanceOutcome.unstructured, stoppedAt: 3),
        const CannotCheckYet(CannotCheckReason.unsupported, figure: 3),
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

    group('with the last figure taken as the progression', () {
      test('a compile is the accepted gap', () {
        expect(
          verificationOf(_run(DanceOutcome.compiled), dance, lastAssumed: true),
          WorksIfProgressionAssumed([last]),
        );
      });

      test('a mismatch or a refusal says the progression is not marked', () {
        for (final run in [
          _run(DanceOutcome.mismatch),
          _run(DanceOutcome.figureRefused, stoppedAt: 2),
          _run(DanceOutcome.figureRefused),
        ]) {
          expect(
            verificationOf(run, dance, lastAssumed: true),
            const CannotCheckYet(CannotCheckReason.progressionNotMarked),
          );
        }
      });

      test('a reason that is not the progression\'s still names itself', () {
        expect(
          verificationOf(
            _run(DanceOutcome.figureRefused, stoppedAt: 2, deferred: true),
            dance,
            lastAssumed: true,
          ),
          const CannotCheckYet(CannotCheckReason.deferred, figure: 2),
        );
        expect(
          verificationOf(
            _run(DanceOutcome.unstructured, stoppedAt: 3, customFigures: 1),
            dance,
            lastAssumed: true,
          ),
          const CannotCheckYet(CannotCheckReason.freeText, figure: 3),
        );
      });
    });
  });

  group('figure indexes are the lines the app lists', () {
    test('a heading holds no position, nor does a step left out of the '
        'count', () async {
      final dance = await _onceMoreWithFeeling();
      final figures = _figures(dance);
      final heading = core_test.testFigure(
        move: core.customMove,
        params: const {'text': 'Part 1', core.lineKindParam: 'heading'},
      );
      final lined = dance.copyWith(
        figures: [heading, figures.first, heading, ...figures.skip(1)],
      );
      expect(topLevelFigureOf(lined, 0), 1);
      expect(topLevelFigureOf(lined, 1), 3);
      final ending = figures.last.withStepMarks(uncounted: true);
      final marked = dance.copyWith(
        figures: [ending, figures.first, ending, ...figures.skip(1)],
      );
      expect(topLevelFigureOf(marked, 0), 1);
      expect(topLevelFigureOf(marked, 1), 3);
    });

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
          _run(DanceOutcome.compiled),
          withSequence,
          lastAssumed: true,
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
