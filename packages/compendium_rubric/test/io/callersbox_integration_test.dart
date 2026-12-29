/// Integration: The Caller's Box → `compendium_core`'s adapter → this compiler.
///
/// The fixture file this test's seam check reads is deliberately **one
/// dance**. What this test proves is
/// that the seam between the two packages holds — a foreign payload becomes a
/// [core.Dance], a [core.Dance] becomes a record, and a record compiles — and
/// that is a property of the seam, not of the sample. Sample size is what
/// `bin/callersbox_harness.dart` is for, pointed at a local mirror; committing
/// thousands of source files to raise it would buy nothing this file does not
/// already establish.
///
/// The same harness runs here. Set `RUBRIC_TCB_CORPUS` to a directory of
/// Caller's Box JSON and the last group in this file sweeps it:
///
/// ```
/// $env:RUBRIC_TCB_CORPUS = 'C:\corpus\dances'; fvm dart test test/io/callersbox_integration_test.dart
/// ```
library;

import 'dart:convert';
import 'dart:io';

import 'package:compendium_core/compendium_core.dart' as core;
import 'package:compendium_core/testing.dart' as core_test;
import 'package:compendium_rubric/compendium_rubric.dart';
import 'package:test/test.dart';

/// `test/io/callersbox/once_more_with_feeling.json` — The Caller's Box #14948,
/// fetched verbatim from
/// `https://www.ibiblio.org/contradance/thecallersbox/dance.php?id=14948&format=JSON`.
///
/// Chosen because its permission tier is `full` (so the figures are actually in
/// the payload), it structures with nothing left as free text, and its
/// progression sits on the last figure — where the import rule assumes it —
/// with the source note `face next` independently saying so.
File get _fixture => File('test/io/callersbox/once_more_with_feeling.json');

String _payload() => _fixture.readAsStringSync().replaceFirst('\uFEFF', '');

Future<core.StructuredDraft> _draft() async {
  final adapter = core.CallersBoxAdapter();
  final discovered = await adapter.discover(
    core.ImportRequest(payload: _payload()),
  );
  return adapter.parse(await adapter.fetch(discovered.single));
}

/// A [core.Dance] built only to exercise [assumedProgressionIndex]'s branch
/// selection. It is never compiled, and it is not choreography: the rule under
/// test is positional and does not read what the figures do, so the figures
/// here are placeholders that make the *shape* of the dance legible.
core.Dance _shapedLike({
  required core.FormationShape shape,
  required List<core.Figure> figures,
  core.Progression progression = core.Progression.single,
}) {
  final now = DateTime.utc(2020);
  return core.Dance(
    id: 'rule-under-test',
    title: 'rule under test',
    formation: core.Formation(shape),
    progression: progression,
    figures: figures,
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  group('the fixture survives the adapter', () {
    test(
      'it is a real Caller\'s Box payload and structures completely',
      () async {
        final draft = await _draft();
        expect(draft.raw.source, core.ProvenanceSource.callersbox);
        expect(draft.raw.externalId, '14948');
        expect(draft.dance.title, 'Once More With Feeling');
        expect(draft.dance.form, core.DanceForm.contra);
        expect(draft.dance.formation.shape, core.FormationShape.dupleImproper);
        expect(draft.dance.progression, core.Progression.single);

        // The fixture earns its place by being fully structured: a `custom`
        // figure is text the compiler has no reading of, and a fixture holding
        // one could never test a compile at all.
        expect(draft.quality.customFigures, 0);
        expect(draft.quality.totalFigures, 7);
        expect(decodedFigures(draft.dance)!.map((figure) => figure.move), [
          'box_the_gnat',
          'allemande',
          'swing',
          'circle',
          'swing',
          'petronella',
          'petronella',
        ]);
      },
    );

    test('the source flags no figure as the progression', () async {
      // The premise of the whole import rule. The Caller's Box figure lines are
      // prose with nowhere to put this, so the adapter never sets it — unlike
      // the ContraDB adapter, whose source markup carries an explicit marker.
      // If this ever starts failing, the assumption below has become
      // unnecessary and should be deleted rather than kept as a fallback.
      final draft = await _draft();
      expect(
        decodedFigures(draft.dance)!.any((figure) => figure.progression),
        isFalse,
      );
    });
  });

  group('bridging a core dance into a record', () {
    test('it assumes the last figure progresses, and says so', () async {
      final bridged = bridgeCoreDance((await _draft()).dance);

      expect(bridged.assumedProgressionAt, 6);
      expect(bridged.warnings, hasLength(1));
      expect(bridged.warnings.single.kind, WarningKind.assumedProgression);
      expect(bridged.warnings.single.opIndex, 6);

      final figures = bridged.record['figures']! as List<Object?>;
      final flagged = [
        for (var i = 0; i < figures.length; i++)
          if ((figures[i]! as Map<String, Object?>)['progression'] == true) i,
      ];
      expect(flagged, [6], reason: 'exactly one figure carries the flag');
    });

    test('it carries the five fields the parser reads', () async {
      final record = bridgeCoreDance((await _draft()).dance).record;
      expect(record['title'], 'Once More With Feeling');
      expect(record['form'], 'contra');
      expect(record['formation'], {'shape': 'dupleImproper'});
      expect(record['progression'], 'single');
      expect(record['figures'], hasLength(7));
    });
  });

  group('the imported dance compiles', () {
    test('it compiles, and the warning survives into the result', () async {
      final run = runCoreDance(await _draft(), label: 'fixture');

      expect(
        run.outcome,
        DanceOutcome.compiled,
        reason: run.detail ?? 'no detail',
      );
      expect(run.sourceId, '14948');
      expect(run.assumedProgressionAt, 6);
      // The ruling that makes this test worth writing: a compile resting on an
      // assumption must not read like one resting on the record.
      expect(
        run.warnings.map((warning) => warning.kind),
        contains(WarningKind.assumedProgression),
      );
    });

    test('the compile is discriminating, not a rubber stamp', () async {
      // The mutation this whole file exists to catch: if the compiler accepted
      // any progression placement, "it compiled" would assert nothing at all
      // about the choreography. Five of the seven placements must fail. The
      // two that succeed are the final petronella, which the rule picks, and
      // the first one: a flag there finds nobody whole at an end, so it is
      // held and finishes on the second petronella (user-ruled 2026-11-23:
      // holding applies in every formation).
      final dance = (await _draft()).dance;
      final outcomes = <int, DanceOutcome>{};
      for (var index = 0; index < decodedFigures(dance)!.length; index++) {
        final record = bridgeCoreDance(dance).record;
        final figures = record['figures']! as List<Object?>;
        for (var i = 0; i < figures.length; i++) {
          final figure = figures[i]! as Map<String, Object?>;
          if (i == index) {
            figure['progression'] = true;
          } else {
            figure.remove('progression');
          }
        }
        final parsed = parseDance(record);
        outcomes[index] = switch (parsed) {
          Err() => DanceOutcome.unsupported,
          Ok(:final value) => switch (compile(value)) {
            Compiled() => DanceOutcome.compiled,
            Mismatch() => DanceOutcome.mismatch,
            CompileError() => DanceOutcome.figureRefused,
          },
        };
      }

      final compiling = outcomes.entries
          .where((entry) => entry.value == DanceOutcome.compiled)
          .map((entry) => entry.key)
          .toList();
      expect(
        compiling,
        [5, 6],
        reason:
            'only the petronellas leave the set progressed: the final one, '
            'the line the source annotates "face next", and the first, whose '
            'held change-over the second finishes; got $outcomes',
      );
    });

    test('a run reports the moves the source named', () async {
      final run = runCoreDance(await _draft(), label: 'fixture');
      expect(run.moves, {
        'box_the_gnat',
        'allemande',
        'swing',
        'circle',
        'petronella',
      });
      expect(run.totalFigures, 7);
      expect(run.customFigures, 0);
    });
  });

  group('the payload entry point', () {
    test('an undecodable transcription is the adapter\'s failure, not an '
        'empty dance', () async {
      // compendium_core holds a transcription as a sealed FigureSource so that
      // an undecodable one cannot pass for an empty list; this is the one
      // place the compiler meets that case, and it must keep it apart.
      final draft = await _draft();
      final now = DateTime.utc(2020);
      final unreadable = core.StructuredDraft(
        dance: core.Dance(
          id: 'unreadable',
          title: draft.dance.title,
          formation: draft.dance.formation,
          figuresSource: const core.UnreadableFigures('not json'),
          createdAt: now,
          updatedAt: now,
        ),
        raw: draft.raw,
      );

      final run = runCoreDance(unreadable);

      expect(run.outcome, DanceOutcome.adapterFailed);
      expect(decodedFigures(unreadable.dance), isNull);
    });

    test('it runs a raw payload end to end', () async {
      final runs = await runCallersBoxPayload(_payload(), label: _fixture.path);
      expect(runs, hasLength(1));
      expect(runs.single.outcome, DanceOutcome.compiled);
      expect(runs.single.label, _fixture.path);
    });

    test('an unreadable payload becomes a run, not an exception', () async {
      // A corpus sweep must not unwind on one bad file; the local mirror
      // contains at least one that is not valid JSON.
      final runs = await runCallersBoxPayload('{ not json', label: 'broken');
      expect(runs, hasLength(1));
      expect(runs.single.outcome, DanceOutcome.adapterFailed);
      expect(runs.single.detail, isNotNull);
    });

    test('a report divides by what the compiler was actually handed', () async {
      final runs = await runCallersBoxPayload(_payload(), label: 'fixture');
      final report = CorpusReport([
        ...runs,
        // Neither of these was ever compiled, so neither may count against the
        // compile rate — they measure the source's coverage, not ours.
        const DanceRun(
          title: 'withheld',
          outcome: DanceOutcome.empty,
          sourceId: null,
          label: 'x',
        ),
        const DanceRun(
          title: 'free text',
          outcome: DanceOutcome.unstructured,
          sourceId: null,
          label: 'x',
        ),
      ]);

      expect(report.total, 3);
      expect(report.attempted, 1);
      expect(report.compiled, 1);
      expect(report.compileRate, 1.0);
      expect(report.count(DanceOutcome.empty), 1);
      expect(report.movesMissing, isEmpty);
      expect(report.movesCovered, hasLength(5));
    });

    test('an empty report scores nothing rather than everything', () {
      final report = CorpusReport(const []);
      expect(report.compileRate, 0.0);
      expect(report.corpusCoverage, 0.0);
      expect(report.vocabularyCoverage, 0.0);
      expect(report.inScopeRate, 0.0);
    });

    test('the in-scope rate divides by what we are actually aiming at', () {
      // *(User-ruled scope.)* The headline number excludes the dances nobody
      // could compile today -- free text, and anything deferred -- so that it
      // measures the model rather than the size of the backlog. Everything
      // that could compile and did not stays in, including a plain mismatch.
      final report = CorpusReport(const [
        DanceRun(
          title: 'lands',
          outcome: DanceOutcome.compiled,
          sourceId: null,
          label: 'x',
        ),
        DanceRun(
          title: 'ran and landed wrong',
          outcome: DanceOutcome.mismatch,
          sourceId: null,
          label: 'x',
        ),
        DanceRun(
          title: 'names a move we have not written',
          outcome: DanceOutcome.unsupported,
          sourceId: null,
          label: 'x',
          blockedByDeferral: true,
        ),
        DanceRun(
          title: 'a deferred param inside a figure we do implement',
          outcome: DanceOutcome.figureRefused,
          sourceId: null,
          label: 'x',
          blockedByDeferral: true,
        ),
        DanceRun(
          title: 'a figure that genuinely disagreed with the floor',
          outcome: DanceOutcome.figureRefused,
          sourceId: null,
          label: 'x',
        ),
        DanceRun(
          title: 'free text',
          outcome: DanceOutcome.unstructured,
          sourceId: null,
          label: 'x',
        ),
        DanceRun(
          title: 'withheld',
          outcome: DanceOutcome.empty,
          sourceId: null,
          label: 'x',
        ),
      ]);

      expect(report.deferred, 2);
      // The compile, the mismatch, and the honest refusal. Not the two
      // deferrals, the free text, or the withheld record.
      expect(report.inScope, 3);
      expect(report.inScopeRate, closeTo(1 / 3, 1e-9));
      // The older rate still counts both deferred figure refusals, because it
      // answers a different question: how much of the corpus can be read at
      // all. The two numbers are meant to disagree.
      expect(report.attempted, 4);
      expect(report.compileRate, 0.25);
    });

    test(
      'a crash is in scope, so a defect here cannot hide in the backlog',
      () {
        final report = CorpusReport(const [
          DanceRun(
            title: 'threw',
            outcome: DanceOutcome.crashed,
            sourceId: null,
            label: 'x',
          ),
        ]);

        expect(report.inScope, 1);
        expect(report.inScopeRate, 0.0);
      },
    );
  });

  group('a slide after a balanced long wave is a Rory O\'More '
      '(user-ruled 2026-11-23)', () {
    core.Figure figure(String move, [Map<String, Object?> params = const {}]) =>
        core_test.testFigure(move: move, params: params);
    core.Figure wave({String whom = 'neighbors', bool balance = true}) =>
        figure('form_long_waves', {
          'whom': whom,
          'whomHand': 'right',
          'who': 'role1s',
          'balance': balance,
          'beats': 4,
        });
    Map<String, Object?> bridgedAt(List<core.Figure> figures, int index) =>
        (bridgeCoreDance(
                  _shapedLike(
                    shape: core.FormationShape.dupleImproper,
                    figures: figures,
                  ),
                ).record['figures']!
                as List<Object?>)[index]!
            as Map<String, Object?>;

    test('"Balance long wave; Slide left (past N2)" slides the wave', () {
      final slide = bridgedAt([
        wave(),
        figure('slide_along_set', {'slide': 'left', 'beats': 4}),
      ], 1);
      expect(slide['move'], 'rory_o_more');
      expect(slide['params'], {'balance': false, 'slide': 'left', 'beats': 4});
    });

    test('a wave formed with a later neighbour set slides among them', () {
      final slide = bridgedAt([
        wave(whom: 'nextNeighbors'),
        figure('slide_along_set', {'slide': 'right', 'beats': 4}),
      ], 1);
      expect(slide['move'], 'rory_o_more');
      expect((slide['params']! as Map)['who'], 'nextNeighbors');
    });

    test('a slide that states no direction slides left, as it would have', () {
      final slide = bridgedAt([wave(), figure('slide_along_set')], 1);
      expect(slide['move'], 'rory_o_more');
      expect((slide['params']! as Map)['slide'], 'left');
    });

    test('the wave itself is left as it was imported', () {
      final first = bridgedAt([
        wave(),
        figure('slide_along_set', {'slide': 'right', 'beats': 4}),
      ], 0);
      expect(first['move'], 'form_long_waves');
      expect((first['params']! as Map)['balance'], isTrue);
    });

    test('a slide with no balanced wave just before it stays a slide', () {
      expect(
        bridgedAt([
          wave(balance: false),
          figure('slide_along_set', {'slide': 'left'}),
        ], 1)['move'],
        'slide_along_set',
      );
      expect(
        bridgedAt([
          figure('swing'),
          figure('slide_along_set', {'slide': 'left'}),
        ], 1)['move'],
        'slide_along_set',
      );
      expect(
        bridgedAt([
          figure('slide_along_set', {'slide': 'left'}),
        ], 0)['move'],
        'slide_along_set',
      );
    });
  });

  group('a sequence container is danced as its children', () {
    // `compendium_core` puts a run of figures written on one line ("pass
    // through and California twirl") in a `sequence` container. It defines no
    // new motion: the children are danced in order, exactly as if they had
    // been written as separate figures. The fixture is the control here,
    // because it compiles as plain figures, so the same figures inside a
    // container must compile too.
    Future<core.StructuredDraft> withSequence(
      int start,
      int end, {
      bool progression = false,
    }) async {
      final draft = await _draft();
      final figures = decodedFigures(draft.dance)!;
      final children = figures.sublist(start, end);
      final wrapped = [
        ...figures.sublist(0, start),
        core.Figure.sequence(
          figures: children,
          beats: children.fold(0, (sum, figure) => sum + figure.beats),
          progression: progression,
        ),
        ...figures.sublist(end),
      ];
      return core.StructuredDraft(
        dance: draft.dance.copyWith(figures: wrapped),
        raw: draft.raw,
      );
    }

    test('a sequence mid-dance compiles as the figures it holds', () async {
      final draft = await withSequence(3, 5);
      expect(
        decodedFigures(draft.dance)!.map((figure) => figure.move),
        contains('sequence'),
        reason: 'the container really is in the transcription',
      );

      final figures =
          bridgeCoreDance(draft.dance).record['figures']! as List<Object?>;
      expect(
        [for (final f in figures) (f! as Map<String, Object?>)['move']],
        [
          'box_the_gnat',
          'allemande',
          'swing',
          'circle',
          'swing',
          'petronella',
          'petronella',
        ],
      );
      expect(runCoreDance(draft).outcome, DanceOutcome.compiled);
    });

    test('the assumed progression reaches inside a closing sequence', () async {
      // The positional rule takes the last figure danced, which is the last
      // child, not the container.
      final draft = await withSequence(5, 7);
      final bridged = bridgeCoreDance(draft.dance);
      expect(bridged.assumedProgressionAt, 6);
      expect(runCoreDance(draft).outcome, DanceOutcome.compiled);
    });

    test('a sequence flagged as the progression hands it to its last '
        'child', () async {
      final draft = await withSequence(5, 7, progression: true);
      final danced = dancedFigures(draft.dance)!;
      expect(
        [for (final f in danced) f.progression],
        [false, false, false, false, false, false, true],
      );
      final run = runCoreDance(draft);
      expect(run.outcome, DanceOutcome.compiled);
      expect(run.assumedProgressionAt, isNull, reason: 'the source said');
    });

    group('an open chain', () {
      // Hudson's report note on Every Second Counts (10417, 2026-11-24): the
      // courtesy allemande Caller's Box writes "3/4" is a full allemande.
      // Reading every open chain that way was ratified by the user 2026-11-24.
      core.Figure allemande(String who, num travel, {String hand = 'left'}) =>
          core_test.testFigure(
            move: 'allemande',
            params: {'who': who, 'hand': hand, 'travel': travel, 'beats': 4},
          );
      core.Dance withChain(
        String? title,
        List<core.Figure> children, {
        bool progression = false,
      }) {
        final now = DateTime.utc(2020);
        return core.Dance(
          id: 'open-chain',
          title: 'open chain',
          formation: const core.Formation(core.FormationShape.dupleImproper),
          figures: [
            core.Figure.sequence(
              figures: children,
              beats: 8,
              title: title,
              progression: progression,
            ),
          ],
          createdAt: now,
          updatedAt: now,
        );
      }

      List<Object?> travels(core.Dance dance) => [
        for (final f in dancedFigures(dance)!) f.params['travel'],
      ];

      test('closes with a full allemande', () {
        for (final who in ['role1s', 'role2s']) {
          final dance = withChain('Open $who chain to neighbor', [
            allemande(who, 0.5, hand: 'right'),
            allemande('neighbors', 0.75),
          ]);
          expect(travels(dance), [0.5, 1.0], reason: who);
        }
      });

      test('is still an open chain when the import names the next robins', () {
        // Taxonomy v40: "N2 Women allemande right 1/2" imports as who:
        // nextRole2s, where it was role2s with the note "with N2" (agent's
        // call, 2026-12-01).
        for (final who in ['nextRole1s', 'nextRole2s', 'prevRole2s']) {
          final dance = withChain('Open ladies chain to N2', [
            allemande(who, 0.5, hand: 'right'),
            allemande('nextNeighbors', 0.75),
          ]);
          expect(travels(dance), [0.5, 1.0], reason: who);
        }
      });

      test('keeps the rest of the turn and takes a flag to it', () {
        final flagged = withChain('OPEN ROLE2S CHAIN', [
          allemande('role2s', 0.5, hand: 'right'),
          allemande('neighbors', 0.75),
        ], progression: true);
        final courtesy = dancedFigures(flagged)!.last;
        expect(courtesy.params, {
          'who': 'neighbors',
          'hand': 'left',
          'travel': 1.0,
          'beats': 4,
        });
        expect(courtesy.progression, isTrue);
      });

      test('leaves a courtesy turn that is not an allemande', () {
        // "Men allemande left 1/2 / Neighbor right shoulder round 3/4".
        final dance = withChain('Modified open role1s chain', [
          allemande('role1s', 0.5),
          core_test.testFigure(
            move: 'shoulder_round',
            params: {'who': 'neighbors', 'travel': 0.75, 'beats': 4},
          ),
        ]);
        expect(travels(dance), [0.5, 0.75]);
      });

      test('is danced as written without a chain title', () {
        final dance = withChain('Allemandes', [
          allemande('role2s', 0.5, hand: 'right'),
          allemande('neighbors', 0.75),
        ]);
        expect(travels(dance), [0.5, 0.75]);
      });

      test('is danced as written when the turns differ', () {
        for (final children in [
          [allemande('neighbors', 0.5), allemande('neighbors', 0.75)],
          [allemande('role2s', 0.75), allemande('neighbors', 0.75)],
          [allemande('role2s', 0.5), allemande('neighbors', 0.5)],
          [
            core_test.testFigure(
              move: 'shoulder_round',
              params: {'who': 'role2s', 'travel': 0.5, 'beats': 4},
            ),
            allemande('neighbors', 0.75),
          ],
          [
            allemande('role2s', 0.5),
            allemande('neighbors', 0.75),
            allemande('partners', 0.75),
          ],
        ]) {
          final dance = withChain('Open role2s chain to neighbor', children);
          expect(travels(dance), [
            for (final c in children) c.params['travel'],
          ], reason: '$children');
        }
      });
    });

    test('a sequence inside another container is left inside it', () {
      // Only a top-level sequence is spliced; a meanwhile stays a meanwhile,
      // whatever it holds, and the parser builds it as one.
      final meanwhile = core.Figure.meanwhile(
        figures: [
          core_test.testFigure(move: 'swing'),
          core.Figure.sequence(
            figures: [
              core_test.testFigure(move: 'circle'),
              core_test.testFigure(move: 'star'),
            ],
            beats: 8,
          ),
        ],
        beats: 8,
      );
      final dance = _shapedLike(
        shape: core.FormationShape.dupleImproper,
        figures: [meanwhile],
      );
      final danced = dancedFigures(dance)!;
      expect(danced.single.move, 'meanwhile');
      expect(
        [for (final f in danced.single.subFigures) f.move],
        ['swing', 'sequence'],
        reason: 'the inner sequence is not spliced into the meanwhile',
      );
    });

    test('a container inside a sequence comes up to the top level', () {
      // The splice is one level deep: a meanwhile the sequence held is danced
      // in its place, as a meanwhile.
      final meanwhile = core.Figure.meanwhile(
        figures: [
          core_test.testFigure(move: 'swing'),
          core_test.testFigure(move: 'circle'),
        ],
        beats: 8,
      );
      final dance = _shapedLike(
        shape: core.FormationShape.dupleImproper,
        figures: [
          core.Figure.sequence(
            figures: [
              core_test.testFigure(move: 'star'),
              meanwhile,
            ],
            beats: 16,
          ),
        ],
      );
      expect(
        [for (final f in dancedFigures(dance)!) f.move],
        ['star', 'meanwhile'],
      );
    });

    test('a mark inside a container moves onto the container', () {
      // User-ruled 2026-12-14: a progression marked on a figure inside a
      // meanwhile or modifier is that container's mark, at any depth, and
      // a container a top-level sequence brings up gets it too.
      final marked = core_test.testFigure(move: 'circle', progression: true);
      final meanwhile = core.Figure.meanwhile(
        figures: [
          core_test.testFigure(move: 'swing'),
          core.Figure.sequence(
            figures: [
              marked,
              core_test.testFigure(move: 'star'),
            ],
            beats: 8,
          ),
        ],
        beats: 8,
      );
      final modifier = core.Figure.modifier(
        figures: [
          core_test.testFigure(move: 'long_lines'),
          marked,
        ],
        beats: 8,
      );
      final dance = _shapedLike(
        shape: core.FormationShape.dupleImproper,
        figures: [
          meanwhile,
          core.Figure.sequence(
            figures: [
              core_test.testFigure(move: 'star'),
              modifier,
            ],
            beats: 16,
          ),
          core_test.testFigure(move: 'swing'),
        ],
      );
      bool anyMarkInside(core.Figure f) => f.subFigures.any(
        (child) => child.progression || anyMarkInside(child),
      );

      final danced = dancedFigures(dance)!;
      expect(
        [for (final f in danced) f.move],
        ['meanwhile', 'star', 'modifier', 'swing'],
      );
      expect(
        [for (final f in danced) f.progression],
        [true, false, true, false],
      );
      expect(danced.any(anyMarkInside), isFalse);
      expect(
        [for (final f in danced[0].subFigures) f.move],
        ['swing', 'sequence'],
        reason: 'the figures keep their places; only the mark moves',
      );
    });
  });

  group('a slight diagonal (agent\'s call, 2026-12-08)', () {
    // The import reads "On slight left diagonal, right and left through" as
    // `where: leftDiagonal` and keeps "slight left diagonal" only as the
    // note; dancing it as a full diagonal trade is a guess, so it is deferred.
    Future<core.StructuredDraft> withRltAt(int index, {String? note}) async {
      final draft = await _draft();
      final figures = [...decodedFigures(draft.dance)!];
      figures[index] = core_test.testFigure(
        move: 'right_left_through',
        params: const {'where': 'leftDiagonal'},
        note: note,
      );
      return core.StructuredDraft(
        dance: draft.dance.copyWith(figures: figures),
        raw: draft.raw,
      );
    }

    for (final note in [
      'slight left diagonal',
      'with N2; Slight Right Diagonal',
    ]) {
      test('a note "$note" defers the dance', () async {
        final run = runCoreDance(await withRltAt(2, note: note));
        expect(run.outcome, DanceOutcome.unsupported);
        expect(run.blockedByDeferral, isTrue);
        expect(run.inScope, isFalse);
        expect(
          run.detail,
          startsWith(
            'figure 3 (right_left_through) unsupportedParam: '
            'a slight diagonal is deferred',
          ),
        );
      });
    }

    for (final note in [null, 'on slight left diagonal', 'slightly left']) {
      test('a note ${note == null ? 'left out' : '"$note"'} is not deferred '
          'as a slight diagonal', () async {
        final run = runCoreDance(await withRltAt(2, note: note));
        expect(run.detail ?? '', isNot(contains('slight diagonal')));
      });
    }
  });

  group('a Caller\'s Box promenade that states no where', () {
    // Caller's Box writes every promenade across with `where: across`; the
    // lines it imports with no `where` are whole-set, counter-rotating,
    // around-a-dancer and mixer promenades. The parser's `across` default
    // would dance them as a promenade across, so this path reports them as an
    // import problem, before the compiler is asked. *(User-ruled.)*
    Future<core.StructuredDraft> withPromenadeAt(
      int index,
      Map<String, Object?> params, {
      bool inSequence = false,
      bool inMeanwhile = false,
    }) async {
      final draft = await _draft();
      final figures = [...decodedFigures(draft.dance)!];
      final promenade = core_test.testFigure(move: 'promenade', params: params);
      final partner = core_test.testFigure(move: 'swing');
      figures[index] = inSequence
          ? core.Figure.sequence(figures: [partner, promenade], beats: 8)
          : inMeanwhile
          ? core.Figure.meanwhile(figures: [partner, promenade], beats: 8)
          : promenade;
      return core.StructuredDraft(
        dance: draft.dance.copyWith(figures: figures),
        raw: draft.raw,
      );
    }

    for (final params in <Map<String, Object?>>[
      {'who': 'partners', 'direction': 'counterclockwise'},
      {'who': 'partners'},
    ]) {
      test('$params is an import problem, not a compiler one', () async {
        final run = runCoreDance(await withPromenadeAt(2, params));
        expect(run.outcome, DanceOutcome.unstructured);
        expect(run.blockedByDeferral, isFalse);
        expect(run.inScope, isFalse);
        expect(run.attempted, isFalse);
        expect(
          run.detail,
          startsWith('figure 3 (promenade) imported with no where'),
        );
      });
    }

    test('one inside a sequence is found among the danced figures', () async {
      final run = runCoreDance(
        await withPromenadeAt(2, {'who': 'partners'}, inSequence: true),
      );
      expect(run.outcome, DanceOutcome.unstructured);
      expect(run.blockedByDeferral, isFalse);
      expect(
        run.detail,
        startsWith('figure 4 (promenade) imported with no where'),
      );
      expect(
        run.stoppedAt,
        3,
        reason: 'the danced position, as every index here',
      );
    });

    test('one inside a meanwhile is found in its slot', () async {
      // The bridge does not splice a meanwhile, but the promenade inside it is
      // still danced, so compiling it as `across` would be the same guess.
      final run = runCoreDance(
        await withPromenadeAt(2, {'who': 'partners'}, inMeanwhile: true),
      );
      expect(run.outcome, DanceOutcome.unstructured);
      expect(
        run.detail,
        startsWith('figure 3 (promenade) imported with no where'),
      );
      expect(run.stoppedAt, 2);
      expect(run.moves, containsAll(<String>['meanwhile', 'promenade']));
    });

    for (final params in <Map<String, Object?>>[
      {'who': 'partners', 'where': 'across'},
      {'who': 'partners', 'where': 'across', 'direction': 'clockwise'},
    ]) {
      test('$params reaches the compiler', () async {
        final run = runCoreDance(await withPromenadeAt(2, params));
        // Every figure dances, the promenade included; the set then lands
        // where the fixture's own figure 3 would not have taken it.
        expect(run.outcome, DanceOutcome.mismatch);
      });
    }

    test('it is reported before any compiler blocker', () async {
      // As a free-text figure is: an earlier unimplemented move does not take
      // the blame for a dance the import could not structure.
      final draft = await withPromenadeAt(4, {'who': 'partners'});
      final figures = [...decodedFigures(draft.dance)!];
      figures[1] = core_test.testFigure(move: 'hey_for_three');
      final run = runCoreDance(
        core.StructuredDraft(
          dance: draft.dance.copyWith(figures: figures),
          raw: draft.raw,
        ),
      );
      expect(run.outcome, DanceOutcome.unstructured);
      expect(run.blockedByDeferral, isFalse);
      expect(
        run.detail,
        startsWith('figure 5 (promenade) imported with no where'),
      );
    });

    test('a free-text figure still speaks first', () async {
      final draft = await withPromenadeAt(4, {'who': 'partners'});
      final figures = [...decodedFigures(draft.dance)!];
      figures[1] = core_test.testFigure(
        move: core.customMoveId,
        params: const {'text': 'something nobody structured'},
      );
      final dance = draft.dance.copyWith(figures: figures);
      final run = runCoreDance(
        core.StructuredDraft(dance: dance, raw: draft.raw),
      );
      expect(run.outcome, DanceOutcome.unstructured);
      expect(run.detail, isNot(contains('promenade')));
    });

    test('the corpus report counts it out of scope, not as deferred', () async {
      final run = runCoreDance(await withPromenadeAt(2, {'who': 'partners'}));
      final report = CorpusReport([run]);
      expect(report.deferred, 0);
      expect(report.inScope, 0);
      expect(report.attempted, 0);
      expect(report.count(DanceOutcome.unstructured), 1);
    });
  });

  group('the last readings: a hey marked "~" (user-ruled 2026-11-24), then a '
      'role allemande with N2 (user-ruled 2026-12-01)', () {
    /// A Caller's Box payload for a Becket dance, from its figure lines.
    String payload(String id, String direction, List<List<String>> phrases) =>
        jsonEncode({
          'ID': id,
          'Name': 'Caller\'s Box #$id',
          'Authors': ['Test'],
          'Permission': 'full',
          'FormationBase': 'Duple Minor - Becket',
          'FormationDetail': '',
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

    /// A Dance for Stan (Caller's Box #131, permission `full`). It flags no
    /// progression, and neither the positional nor the next-neighbours
    /// reading compiles it. (Rowdy Rendezvous, #18981, served here until its
    /// positional reading compiled with an end couple changed over,
    /// 2026-12-08.)
    String stan({bool tilde = true}) => payload('131', 'CW', [
      ['(2) Shift left', '(6) Circle left 3/4', '(8) Neighbor swing'],
      ['(16) Hey (ML;PR;WL;NR;ML;PR;WL;NR${tilde ? '~' : ''})'],
      [
        '(6) Men allemande left 1 & 1/4',
        '(6) Hands-across star left 3/4 (women behind neighbor)',
        '(4) Shadow allemande right 1',
      ],
      ['(4) Partner balance', '(12) Partner swing'],
    ]);

    test('it compiles a dance progressing on its marked hey', () async {
      final runs = await runCallersBoxPayload(stan(), label: '131');
      expect(runs.single.outcome, DanceOutcome.compiled, reason: '$runs');
      expect(runs.single.assumedProgressionAt, 3);
      expect(
        runs.single.warnings.map((w) => w.detail),
        contains(contains('marks partial ("~")')),
      );
    });

    test('without the "~" the same dance does not compile', () async {
      final runs = await runCallersBoxPayload(stan(tilde: false), label: '131');
      expect(runs.single.outcome, isNot(DanceOutcome.compiled));
    });

    test(
      "Haven't We Met Before? compiles once its waiting couple swings",
      () async {
        // Caller's Box #10129, permission `full`. The next-neighbours reading
        // places its progression on the second hey; the N0 swing of the
        // couple waiting at the top is what lets it compile. The import reads
        // "men turn around" as a turn_alone figure of its own (main #2594),
        // so every later figure sits one index further on than when the
        // clause was a note on the star: the same hey is now figure 5, not 4.
        final runs = await runCallersBoxPayload(
          payload('10129', 'CW', [
            [
              '(6) Star left 3/4; men turn around',
              '(10) N1 neighbor do-si-do 1 & 1/2',
            ],
            ['(4) N0 neighbor balance', '(12) N0 neighbor swing'],
            ['(8) Hey 1/2 (ML;PR;WL;N0R~)', '(8) Hey 1/2 (MR;PL;WR;N1L~)'],
            [
              '(6) N2 neighbor allemande right 1',
              '(2) Men cross by right',
              '(8) Partner swing',
            ],
          ]),
          label: '10129',
        );
        expect(runs.single.outcome, DanceOutcome.compiled, reason: '$runs');
        expect(runs.single.assumedProgressionAt, 5);
      },
    );

    test('the last marked hey is the one, and a flag in the source wins', () {
      core.Figure hey(String? note) => core_test.testFigure(
        move: 'hey',
        params: const {'length': 'half'},
        note: note,
      );
      core.Figure figure(String move) => core_test.testFigure(move: move);
      core.Dance shaped(List<core.Figure> figures) =>
          _shapedLike(shape: core.FormationShape.becketCw, figures: figures);
      expect(
        partialPassProgressionIndex(
          shaped([
            hey('last pass partial'),
            hey('with hands; last pass partial'),
            hey(null),
            figure('swing'),
          ]),
        ),
        1,
      );
      expect(
        partialPassProgressionIndex(shaped([hey(null), figure('swing')])),
        isNull,
      );
      expect(
        partialPassProgressionIndex(
          shaped([
            hey('last pass partial'),
            core_test.testFigure(move: 'swing', progression: true),
          ]),
        ),
        isNull,
      );
    });

    test(
      "Mary Cay's Reel compiles progressing on the robins' N2 allemande",
      () async {
        // Caller's Box #10579, permission `full`. Neither the positional
        // reading (the pass through along) nor the N2 one compiles it; the
        // role-allemande reading does, with end crossing (user-ruled
        // 2026-12-01).
        final runs = await runCallersBoxPayload(
          payload('10579', 'CW', [
            [
              '(7) Circle left 3/4',
              '(2) Pass through along (NR)',
              '(7) N2 neighbor allemande left 1',
            ],
            ['(4) N1 neighbor balance', '(12) N1 neighbor swing'],
            [
              '(8) In long lines, go forward and back',
              '(4) Women allemande right 3/4 || Men shift left',
              '(4) N2 women allemande left 3/4',
            ],
            ['(4) Partner balance', '(12) Partner swing'],
          ]),
          label: '10579',
        );
        expect(runs.single.outcome, DanceOutcome.compiled, reason: '$runs');
        expect(runs.single.assumedProgressionAt, 6);
      },
    );

    test('the first role allemande with N2 is the one, and a flag wins', () {
      core.Figure figure(String move, Map<String, Object?> params) =>
          core_test.testFigure(move: move, params: params);
      core.Dance shaped(List<core.Figure> figures) =>
          _shapedLike(shape: core.FormationShape.becketCw, figures: figures);
      expect(
        roleAllemandeProgressionIndex(
          shaped([
            figure('swing', {'who': 'nextRole2s'}),
            figure('allemande', {'who': 'nextNeighbors'}),
            figure('allemande', {'who': 'nextRole1s'}),
            figure('allemande', {'who': 'nextRole2s'}),
          ]),
        ),
        2,
      );
      expect(
        roleAllemandeProgressionIndex(
          shaped([
            figure('allemande', {'who': 'role2s'}),
            figure('swing', {'who': 'partners'}),
          ]),
        ),
        isNull,
      );
      // As a modifier's main figure, it counts too.
      expect(
        roleAllemandeProgressionIndex(
          shaped([
            figure('swing', {'who': 'partners'}),
            // invalid-fixture: a modifier container is not a taxonomy move, and testFigure only builds moves
            core.Figure(
              move: 'modifier',
              params: {
                'figures': [
                  figure('allemande', {'who': 'nextRole2s', 'hand': 'left'}),
                  figure('roll_away', {'who': 'role1s', 'whom': 'partners'}),
                ],
              },
            ),
          ]),
        ),
        1,
      );
      expect(
        roleAllemandeProgressionIndex(
          shaped([
            figure('allemande', {'who': 'nextRole2s'}),
            core_test.testFigure(move: 'swing', progression: true),
          ]),
        ),
        isNull,
      );
    });
  });

  group('which figure the import assumes progresses', () {
    // The rule itself, stated over shapes rather than over choreography. These
    // are not golden dances and are never compiled: they exist to pin the
    // branch selection, which is positional by design.
    core.Figure figure(String move, [Map<String, Object?> params = const {}]) =>
        core_test.testFigure(move: move, params: params);

    test('the last figure, in the ordinary case', () {
      final dance = _shapedLike(
        shape: core.FormationShape.dupleImproper,
        figures: [figure('circle'), figure('swing'), figure('star')],
      );
      expect(assumedProgressionIndex(dance), 2);
    });

    test(
      'a Becket dance opening with a slide left progresses on the slide',
      () {
        final dance = _shapedLike(
          shape: core.FormationShape.becketCw,
          figures: [
            figure('slide_along_set', {'slide': 'left'}),
            figure('circle'),
            figure('swing'),
          ],
        );
        expect(assumedProgressionIndex(dance), 0);
      },
    );

    test(
      'an unparameterised slide is a slide left, as upstream defines it',
      () {
        // `slide_along_set.slide` defaults to `left` in the taxonomy, so a bare
        // slide must take the same branch as an explicit one.
        final dance = _shapedLike(
          shape: core.FormationShape.becketCw,
          figures: [figure('slide_along_set'), figure('swing')],
        );
        expect(assumedProgressionIndex(dance), 0);
      },
    );

    test(
      'a Becket dance opening with a slice left progresses on the slice',
      () {
        // A slice lands like a slide (user-ruled 2026-11-22), and a bare slice
        // is a slice left: `slice.slice` defaults to `left` upstream.
        for (final opener in [
          figure('slice', {'slice': 'left'}),
          figure('slice'),
        ]) {
          final dance = _shapedLike(
            shape: core.FormationShape.becketCw,
            figures: [opener, figure('circle'), figure('swing')],
          );
          expect(assumedProgressionIndex(dance), 0, reason: '$opener');
        }
      },
    );

    test('a modifier opening a Becket dance is read by its main figure', () {
      // User-ruled 2026-11-23: a modifier carrying the progression carries it
      // for its main figure, so "slice left while partner roll away" opens the
      // dance with a slice left. Its modifier (a roll away) does not count.
      for (final (children, expected) in [
        ([figure('slice'), figure('roll_away')], 0),
        ([figure('long_lines'), figure('slice')], 2),
      ]) {
        final dance = _shapedLike(
          shape: core.FormationShape.becketCw,
          figures: [
            core.Figure.modifier(figures: children, beats: 8),
            figure('circle'),
            figure('swing'),
          ],
        );
        expect(
          assumedProgressionIndex(dance),
          expected,
          reason: children.map((child) => child.move).join(' while '),
        );
      }
    });

    test('a hall figure noted "backwards" backs along the hall', () {
      // Caller's Box "go up the hall (backwards)" is a note in a dance
      // from an older import.
      // Agent's call 2026-11-24.
      core.Figure hall(
        String? note, [
        Map<String, Object?> params = const {},
      ]) =>
          core_test.testFigure(move: 'up_the_hall', params: params, note: note);
      final dance = _shapedLike(
        shape: core.FormationShape.dupleImproper,
        figures: [
          hall('backwards'),
          hall('backwards; with nextNeighbors'),
          hall('backwards', {'facing': 'forward'}),
          hall(null),
          hall('ones follow twos'),
          hall('backwards', {'who': 'ones'}),
        ],
      );
      final facings = [
        for (final record
            in bridgeCoreDance(dance).record['figures']! as List<Object?>)
          ((record! as Map<String, Object?>)['params']!
              as Map<String, Object?>)['facing'],
      ];
      expect(facings, ['backward', 'backward', 'forward', null, null, null]);
    });

    test('a swing noted "face up" or "finish proper" finishes facing up', () {
      // Caller's Box "Ones swing; face up" arrives as a note on the swing.
      // Agent's call 2026-11-24: "face down" is not read (see
      // `_swingNoteFacing`).
      core.Figure swing(
        String? note, [
        String move = 'swing',
        Map<String, Object?> params = const {},
      ]) => core_test.testFigure(move: move, params: params, note: note);
      final dance = _shapedLike(
        shape: core.FormationShape.dupleProper,
        figures: [
          swing('face up'),
          swing('finish proper'),
          swing('with nextNeighbors; face up'),
          swing('face down'),
          swing('face up [with n0]'),
          swing('face up', 'swing', {'endFacing': 'down'}),
          swing('face up', 'allemande'),
          swing(null),
        ],
      );
      final facings = [
        for (final record
            in bridgeCoreDance(dance).record['figures']! as List<Object?>)
          ((record! as Map<String, Object?>)['params']!
              as Map<String, Object?>)['endFacing'],
      ];
      expect(facings, ['up', 'up', 'up', null, null, 'down', null, null]);
    });

    test('inside a container too', () {
      final dance = _shapedLike(
        shape: core.FormationShape.dupleImproper,
        figures: [
          core.Figure.modifier(
            figures: [
              core_test.testFigure(move: 'up_the_hall', note: 'backwards'),
              figure('turn_alone'),
            ],
            beats: 8,
          ),
        ],
      );
      final container =
          (bridgeCoreDance(dance).record['figures']! as List<Object?>).first!
              as Map<String, Object?>;
      final children =
          (container['params']! as Map<String, Object?>)['figures']!
              as List<Object?>;
      expect(
        ((children.first! as Map<String, Object?>)['params']!
            as Map<String, Object?>)['facing'],
        'backward',
      );
    });

    test('a swing inside a container reads its facing too', () {
      final dance = _shapedLike(
        shape: core.FormationShape.dupleProper,
        figures: [
          core.Figure.modifier(
            figures: [
              core_test.testFigure(move: 'swing', note: 'face up'),
              figure('turn_alone'),
            ],
            beats: 8,
          ),
        ],
      );
      final container =
          (bridgeCoreDance(dance).record['figures']! as List<Object?>).first!
              as Map<String, Object?>;
      final children =
          (container['params']! as Map<String, Object?>)['figures']!
              as List<Object?>;
      expect(
        ((children.first! as Map<String, Object?>)['params']!
            as Map<String, Object?>)['endFacing'],
        'up',
      );
    });

    test('a modifier carries a container child to the record as a figure', () {
      final dance = _shapedLike(
        shape: core.FormationShape.dupleImproper,
        figures: [
          core.Figure.modifier(
            figures: [
              figure('long_lines'),
              figure('roll_away', {'whom': 'neighbors'}),
            ],
            beats: 8,
          ),
          figure('swing'),
        ],
      );
      final record = bridgeCoreDance(dance).record;
      final container =
          (record['figures']! as List<Object?>).first! as Map<String, Object?>;
      final children =
          (container['params']! as Map<String, Object?>)['figures']!
              as List<Object?>;
      expect(children, [
        {'move': 'long_lines', 'params': <String, Object?>{}},
        {
          'move': 'roll_away',
          'params': {'whom': 'neighbors'},
        },
      ]);
      expect(parseDance(record), isA<Ok<Dance, DanceParseError>>());
    });

    test('a Becket dance opening with a double slice does not', () {
      // A diagonal return flagged is two progressions, and single-progression
      // dances open with one too, so (agent's call) the
      // bridge does not assume one there.
      final dance = _shapedLike(
        shape: core.FormationShape.becketCw,
        figures: [
          figure('slice', {'slice': 'left', 'return': 'diagonal'}),
          figure('swing'),
        ],
      );
      expect(assumedProgressionIndex(dance), 1);
    });

    test('a Becket dance progresses on its first diagonal chain', () {
      // User-ruled 2026-11-23: a Becket progression is the obvious move.
      for (final where in ['leftDiagonal', 'rightDiagonal']) {
        final dance = _shapedLike(
          shape: core.FormationShape.becketCw,
          figures: [
            figure('circle'),
            figure('chain', {'who': 'role2s', 'where': 'across'}),
            figure('chain', {'who': 'role2s', 'where': where}),
            figure('petronella'),
            figure('swing'),
          ],
        );
        expect(assumedProgressionIndex(dance), 2, reason: where);
      }
    });

    test('a Becket dance progresses on its first diagonal right and left '
        'through', () {
      // Agent's call 2026-11-24, by analogy with the diagonal chain.
      for (final where in ['leftDiagonal', 'rightDiagonal']) {
        final dance = _shapedLike(
          shape: core.FormationShape.becketCw,
          figures: [
            figure('circle'),
            figure('right_left_through', {'where': 'across'}),
            figure('right_left_through', {'where': where}),
            figure('swing'),
          ],
        );
        expect(assumedProgressionIndex(dance), 2, reason: where);
      }
    });

    test('a Becket dance progresses on a pass through along the set', () {
      for (final params in [
        {'where': 'along'},
        <String, Object?>{},
      ]) {
        final dance = _shapedLike(
          shape: core.FormationShape.becketCcw,
          figures: [
            figure('pass_through', {'where': 'across'}),
            figure('circle'),
            figure('pass_through', params),
            figure('swing'),
          ],
        );
        expect(assumedProgressionIndex(dance), 2, reason: '$params');
      }
    });

    test('a Duple Improper dance still progresses on its last figure', () {
      final dance = _shapedLike(
        shape: core.FormationShape.dupleImproper,
        figures: [
          figure('chain', {'who': 'role2s', 'where': 'leftDiagonal'}),
          figure('pass_through', {'where': 'along'}),
          figure('swing'),
        ],
      );
      expect(assumedProgressionIndex(dance), 2);
    });

    test('an arch and dive straight after a hall figure progresses', () {
      // User-ruled 2026-11-24: the line bends into a ring and the arch and
      // dive carries the couples on.
      for (final hall in ['up_the_hall', 'down_the_hall']) {
        final dance = _shapedLike(
          shape: core.FormationShape.dupleImproper,
          figures: [
            figure('down_the_hall'),
            figure(hall),
            figure('arch_and_dive', {'who': 'ones'}),
            figure('swing'),
            figure('long_lines'),
          ],
        );
        expect(assumedProgressionIndex(dance), 2, reason: hall);
      }
    });

    test('the first arch and dive after a hall figure is the one taken', () {
      final dance = _shapedLike(
        shape: core.FormationShape.dupleImproper,
        figures: [
          figure('down_the_hall'),
          figure('arch_and_dive'),
          figure('up_the_hall'),
          figure('arch_and_dive'),
          figure('swing'),
        ],
      );
      expect(assumedProgressionIndex(dance), 1);
    });

    test('a Becket dance does not progress on an arch after a hall figure', () {
      // The rule is ruled for the line of four in an improper set; a Becket
      // dance with no move along the set keeps its last figure.
      final dance = _shapedLike(
        shape: core.FormationShape.becketCw,
        figures: [
          figure('circle'),
          figure('down_the_hall'),
          figure('arch_and_dive'),
          figure('swing'),
          figure('long_lines'),
        ],
      );
      expect(assumedProgressionIndex(dance), 4);
    });

    test('an arch and dive after anything else does not', () {
      final dance = _shapedLike(
        shape: core.FormationShape.dupleImproper,
        figures: [figure('circle'), figure('arch_and_dive'), figure('swing')],
      );
      expect(assumedProgressionIndex(dance), 2);
    });

    test('a sole slide or slice right progresses', () {
      // Hudson's Apogee note (2026-11-24): "the slide_along_set right is the
      // progression". Reading every single-progression dance's only slide
      // that way was ratified by the user 2026-11-24.
      for (final slide in [
        figure('slice', {'slice': 'right'}),
        figure('slide_along_set', {'slide': 'right'}),
      ]) {
        final dance = _shapedLike(
          shape: core.FormationShape.becketCcw,
          figures: [slide, figure('swing')],
        );
        expect(assumedProgressionIndex(dance), 0, reason: '$slide');
      }
    });

    test('a sole slide progresses wherever it falls', () {
      final dance = _shapedLike(
        shape: core.FormationShape.becketCw,
        figures: [
          figure('circle'),
          figure('slide_along_set', {'slide': 'right'}),
          figure('swing'),
        ],
      );
      expect(assumedProgressionIndex(dance), 1);
    });

    test('an earlier diagonal chain still comes first', () {
      final dance = _shapedLike(
        shape: core.FormationShape.becketCw,
        figures: [
          figure('chain', {'who': 'role2s', 'where': 'leftDiagonal'}),
          figure('slide_along_set', {'slide': 'right'}),
          figure('swing'),
        ],
      );
      expect(assumedProgressionIndex(dance), 0);
    });

    test('a slide right in a dance with two slides does not', () {
      final dance = _shapedLike(
        shape: core.FormationShape.becketCcw,
        figures: [
          figure('slide_along_set', {'slide': 'right'}),
          figure('swing'),
          figure('slice', {'slice': 'right'}),
          figure('circle'),
        ],
      );
      expect(assumedProgressionIndex(dance), 3);
    });

    test('a sole slide right in a double-progression dance does not', () {
      final dance = _shapedLike(
        shape: core.FormationShape.becketCw,
        progression: core.Progression.double,
        figures: [
          figure('circle'),
          figure('slide_along_set', {'slide': 'right'}),
          figure('swing'),
        ],
      );
      expect(assumedProgressionIndex(dance), 2);
    });

    test('a sole slide left later in the dance progresses too', () {
      final dance = _shapedLike(
        shape: core.FormationShape.becketCw,
        figures: [
          figure('circle'),
          figure('slide_along_set', {'slide': 'left'}),
          figure('swing'),
        ],
      );
      expect(assumedProgressionIndex(dance), 1);
    });

    test('a sole slide is read through a modifier as its main figure', () {
      final dance = _shapedLike(
        shape: core.FormationShape.becketCw,
        figures: [
          figure('circle'),
          core.Figure.modifier(
            figures: [
              figure('slide_along_set', {'slide': 'right'}),
              figure('roll_away'),
            ],
            beats: 8,
          ),
          figure('swing'),
        ],
      );
      expect(assumedProgressionIndex(dance), 1);
    });

    test('a second slide inside a container counts against the first', () {
      final dance = _shapedLike(
        shape: core.FormationShape.becketCw,
        figures: [
          figure('slide_along_set', {'slide': 'right'}),
          figure('circle'),
          core.Figure.modifier(
            figures: [
              figure('swing'),
              figure('slide_along_set', {'slide': 'right'}),
            ],
            beats: 8,
          ),
        ],
      );
      expect(assumedProgressionIndex(dance), 2);
    });

    test("a Rory O'More's slide is not a sole slide", () {
      // The bridge reads a slide straight after a balance in a long wave as
      // a Rory O'More, which is not its own progression (agent's call).
      final rory = _shapedLike(
        shape: core.FormationShape.becketCw,
        figures: [
          figure('circle'),
          figure('form_long_waves', {'balance': true}),
          figure('slide_along_set', {'slide': 'right'}),
          figure('swing'),
        ],
      );
      expect(assumedProgressionIndex(rory), 3);
      // Nor does it count against a plain slide elsewhere.
      final both = _shapedLike(
        shape: core.FormationShape.becketCw,
        figures: [
          figure('form_long_waves', {'balance': true}),
          figure('slide_along_set', {'slide': 'right'}),
          figure('circle'),
          figure('slide_along_set', {'slide': 'right'}),
          figure('swing'),
        ],
      );
      expect(assumedProgressionIndex(both), 3);
    });

    test('a sole slice by dancer does not', () {
      final dance = _shapedLike(
        shape: core.FormationShape.becketCw,
        figures: [
          figure('circle'),
          figure('slice', {'slice': 'right', 'by': 'dancer'}),
          figure('swing'),
        ],
      );
      expect(assumedProgressionIndex(dance), 2);
    });

    test('a sole double slice later in the dance does not', () {
      final dance = _shapedLike(
        shape: core.FormationShape.becketCw,
        figures: [
          figure('circle'),
          figure('slice', {'slice': 'right', 'return': 'diagonal'}),
          figure('swing'),
        ],
      );
      expect(assumedProgressionIndex(dance), 2);
    });

    test('a slide left outside Becket does not', () {
      final dance = _shapedLike(
        shape: core.FormationShape.dupleImproper,
        figures: [
          figure('slide_along_set', {'slide': 'left'}),
          figure('swing'),
        ],
      );
      expect(assumedProgressionIndex(dance), 1);
    });

    group('a half hey noted "face N2"', () {
      // Hudson ruled 2026-11-24 that "Hey 1/2 (…); face N2", and only that
      // wording, is a less-than-half hey stopping at the next neighbours.
      core.Figure hey({String? note, Map<String, Object?> extra = const {}}) =>
          core_test.testFigure(
            move: 'hey',
            params: {
              'length': 'half',
              'pass1': 'role2s',
              'pass2': 'partners',
              'beats': 8,
              ...extra,
            },
            note: note,
          );

      Map<String, Object?> bridgedParams(core.Figure first) {
        final dance = _shapedLike(
          shape: core.FormationShape.dupleImproper,
          figures: [first, figure('swing')],
        );
        return ((bridgeCoreDance(dance).record['figures']! as List<Object?>)[0]!
                as Map<String, Object?>)['params']!
            as Map<String, Object?>;
      }

      test('is bridged as three passes stopping at the next neighbours', () {
        for (final note in ['face N2', 'with hands; face N2']) {
          final params = bridgedParams(hey(note: note));
          expect(params['length'], 'lessThanHalf', reason: note);
          expect(params['meetTarget'], 'nextNeighbors', reason: note);
        }
      });

      test('any other note, a ricochet or a partial last pass is left', () {
        for (final figure in [
          hey(),
          hey(note: 'face N2 then swing'),
          hey(note: 'face N2; with hands'),
          hey(note: 'last pass partial; face N2'),
          hey(note: 'face N2', extra: {'rico1': true}),
          hey(note: 'face N2', extra: {'rico2': true}),
          hey(note: 'face N2', extra: {'length': 'full'}),
        ]) {
          final params = bridgedParams(figure);
          expect(params['length'], isNot('lessThanHalf'), reason: '$figure');
          expect(params.containsKey('meetTarget'), isFalse, reason: '$figure');
        }
      });
    });

    group('a hey stating whom it ends facing (taxonomy v42)', () {
      // The import's reading, since v42, of the note "face N2".
      core.Figure hey(String length, String target) => core_test.testFigure(
        move: 'hey',
        params: {'length': length, 'pass1': 'role2s', 'meetTarget': target},
      );

      test('is the N2 placement, as the note was', () {
        for (final length in ['lessThanHalf', 'half', 'full']) {
          final dance = _shapedLike(
            shape: core.FormationShape.dupleImproper,
            figures: [
              figure('star'),
              hey(length, 'nextNeighbors'),
              figure('circle'),
            ],
          );
          expect(nextNeighborsProgressionIndex(dance), 1, reason: length);
        }
      });

      test('is the N3 placement of a second progression', () {
        final dance = _shapedLike(
          shape: core.FormationShape.dupleImproper,
          figures: [
            figure('star'),
            figure('circle'),
            hey('full', 'thirdNeighbors'),
            figure('swing'),
          ],
        );
        expect(laterNeighborsProgressionIndex(dance, n: 3, after: 0), 2);
      });

      test('is skipped when the dance comes back to its neighbours', () {
        final dance = _shapedLike(
          shape: core.FormationShape.dupleImproper,
          figures: [
            hey('half', 'nextNeighbors'),
            figure('swing', {'who': 'neighbors'}),
          ],
        );
        expect(nextNeighborsProgressionIndex(dance), isNull);
      });
    });

    group('a single-file promenade around the major set to N2', () {
      // Hudson ruled 2026-11-24 that this is a promenade along the set, single
      // file, which carries every dancer on to the next neighbours. The
      // import reads it as a single-file circle with the phrase as its note.
      core.Figure around(String direction, {String? tail}) =>
          core_test.testFigure(
            move: 'circle',
            params: {'direction': direction, 'singleFile': true, 'beats': 2},
            note: 'around the major set to N2${tail ?? ''}',
          );

      test('is bridged as a promenade along the set', () {
        for (final (direction, rotation) in [
          ('left', 'clockwise'),
          ('right', 'counterclockwise'),
        ]) {
          final dance = _shapedLike(
            shape: core.FormationShape.dupleImproper,
            figures: [figure('star'), around(direction), figure('circle')],
          );
          final record =
              (bridgeCoreDance(dance).record['figures']! as List<Object?>)[1]!
                  as Map<String, Object?>;
          expect(record['move'], 'promenade', reason: direction);
          expect(record['params'], {
            'where': 'along',
            'singleFile': true,
            'direction': rotation,
            'destination': 'nextNeighbors',
            'beats': 2,
          }, reason: direction);
        }
      });

      test('is where the progression is assumed, in any formation', () {
        // Agent's call: the promenade ends facing the next neighbours, so it
        // is the progression, as a Becket slide is.
        for (final shape in [
          core.FormationShape.dupleImproper,
          core.FormationShape.becketCw,
        ]) {
          final dance = _shapedLike(
            shape: shape,
            figures: [
              figure('chain', {'who': 'role2s', 'where': 'leftDiagonal'}),
              around('left'),
              figure('swing'),
            ],
          );
          expect(assumedProgressionIndex(dance), 1, reason: '$shape');
        }
      });

      test(
        'the import\'s own promenade is found too, since taxonomy v40',
        () async {
          // The importer now writes the line as a single-file promenade along
          // the set with destination nextNeighbors, noted "around the major
          // set". Read through the real adapter, not a hand-built figure.
          // The real fixture's envelope, with this one phrase in place of
          // its own.
          final payload = jsonEncode({
            ...(jsonDecode(_payload()) as Map<String, Object?>),
            'phrases': [
              {
                'name': 'A1',
                'figures': [
                  '(8) Neighbor swing',
                  '(2) Single file promenade clockwise around the major set '
                      'to N2',
                  '(6) Circle left 3/4',
                ],
              },
            ],
          });
          final adapter = core.CallersBoxAdapter();
          final discovered = await adapter.discover(
            core.ImportRequest(payload: payload),
          );
          final draft = adapter.parse(await adapter.fetch(discovered.single));
          final imported = dancedFigures(draft.dance)![1];
          expect(imported.move, 'promenade');
          expect(imported.params['destination'], 'nextNeighbors');
          final bridged = bridgeCoreDance(draft.dance);
          expect(bridged.assumedProgressionAt, 1);
          expect(
            bridged.warnings.single.detail,
            contains('single-file promenade'),
          );
          final record =
              (bridged.record['figures']! as List<Object?>)[1]!
                  as Map<String, Object?>;
          expect(record['move'], 'promenade');
          expect(record['progression'], isTrue);
          // The destination says how far it travels (user-ruled 2026-11-25).
          expect((record['params']! as Map)['destination'], 'nextNeighbors');
          final parsed =
              (parseDance(bridged.record) as Ok<Dance, DanceParseError>).value;
          expect(compile(parsed), isNot(isA<CompileError>()));
        },
      );

      test('its destination says how far it travels, taken or not', () async {
        // Hudson ruled (2026-11-25) that the destination informs how far the
        // dancers travel. So a promenade the bridge leaves alone is still
        // danced to its destination, and one with none is deferred (agent's
        // call: its distance is unknown).
        Future<core.Dance> imported(List<String> lines) async {
          final payload = jsonEncode({
            ...(jsonDecode(_payload()) as Map<String, Object?>),
            'phrases': [
              {'name': 'A1', 'figures': lines},
            ],
          });
          final adapter = core.CallersBoxAdapter();
          final discovered = await adapter.discover(
            core.ImportRequest(payload: payload),
          );
          return adapter.parse(await adapter.fetch(discovered.single)).dance;
        }

        CompileResult compiled(core.Dance dance) => compile(
          (parseDance(bridgeCoreDance(dance).record)
                  as Ok<Dance, DanceParseError>)
              .value,
        );

        final twice = await imported([
          '(8) Neighbor swing',
          '(2) Single file promenade clockwise around the major set to N2 '
              '(twice)',
          '(6) Circle left 3/4',
        ]);
        expect(dancedFigures(twice)![1].params['destination'], 'nextNeighbors');
        final flagged = _shapedLike(
          shape: core.FormationShape.dupleImproper,
          figures: [
            figure('star'),
            core_test.testFigure(
              move: 'promenade',
              params: {
                'singleFile': true,
                'where': 'along',
                'direction': 'clockwise',
                'destination': 'nextNeighbors',
                'beats': 2,
              },
              note: 'around the major set',
            ),
            core_test.testFigure(move: 'swing', progression: true),
          ],
        );
        for (final (label, dance) in [('twice', twice), ('flagged', flagged)]) {
          final result = compiled(dance);
          expect(
            result is CompileError && result.opIndex == 1,
            isFalse,
            reason: '$label: $result',
          );
        }
        // Without "to N2" the import states no destination.
        final unnamed = await imported([
          '(8) Neighbor swing',
          '(2) Single file promenade clockwise around the major set',
          '(6) Circle left 3/4',
        ]);
        expect(
          dancedFigures(unnamed)![1].params.containsKey('destination'),
          isFalse,
        );
        final refusal = compiled(unnamed);
        expect(refusal, isA<CompileError>());
        expect((refusal as CompileError).opIndex, 1);
        expect(refusal.error.kind, ErrorKind.unsupportedParam);
        expect(refusal.error.message, contains('no destination'));
      });

      test('a counter-rotating one is left as the import read it', () {
        final dance = _shapedLike(
          shape: core.FormationShape.dupleImproper,
          figures: [
            around('left', tail: ' (women ccw in center, men cw on outside)'),
            figure('swing'),
          ],
        );
        final record =
            (bridgeCoreDance(dance).record['figures']! as List<Object?>)[0]!
                as Map<String, Object?>;
        expect(record['move'], 'circle');
        expect(assumedProgressionIndex(dance), 1);
      });

      String bridgedMove(core.Figure circle) {
        final dance = _shapedLike(
          shape: core.FormationShape.dupleImproper,
          figures: [circle, figure('swing')],
        );
        return ((bridgeCoreDance(dance).record['figures']! as List<Object?>)[0]!
                as Map<String, Object?>)['move']!
            as String;
      }

      test(
        'parses as a promenade along the set and compiles without error',
        () {
          final dance = _shapedLike(
            shape: core.FormationShape.dupleImproper,
            figures: [figure('star'), around('left'), figure('circle')],
          );
          final parsed =
              (parseDance(bridgeCoreDance(dance).record)
                      as Ok<Dance, DanceParseError>)
                  .value;
          expect(
            parsed.figures[1].operation,
            const Promenade(
              where: 'along',
              singleFile: true,
              direction: SpinDirection.clockwise,
              destination: WhoSet.nextNeighbors,
            ),
          );
          expect(compile(parsed), isNot(isA<CompileError>()));
        },
      );

      test('is read in any letter case, with its annotation', () {
        // Agent's call: the import keeps the source's casing.
        core.Figure noted(String note) => core_test.testFigure(
          move: 'circle',
          params: {'direction': 'left', 'singleFile': true, 'beats': 2},
          note: note,
        );
        expect(bridgedMove(noted('Around the Major Set to N2')), 'promenade');
        expect(
          bridgedMove(noted('around the major set to N2 [8 beats]')),
          'promenade',
        );
        expect(
          bridgedMove(
            noted(
              'around the major set to N2 '
              '(role2s CCW in Center, role1s CW on Outside)',
            ),
          ),
          'circle',
        );
        expect(
          bridgedMove(noted('around the major set to N2 (bring partner)')),
          'promenade',
        );
        expect(
          bridgedMove(noted('  around the major set to N2 ')),
          'promenade',
        );
      });

      test('is left alone when its annotation says more than it reads', () {
        // Agent's call: a rotation, a place in the set or a count in the
        // annotation is something a one-place promenade would drop.
        core.Figure noted(String note) => core_test.testFigure(
          move: 'circle',
          params: {'direction': 'left', 'singleFile': true, 'beats': 2},
          note: note,
        );
        for (final annotation in [
          '(twice)',
          '(2x)',
          '(all the way around)',
          '(role2s CCW, role1s CW)',
          '(in the middle)',
          '(rings)',
          '()',
          '(8 beats]',
        ]) {
          expect(
            bridgedMove(noted('around the major set to N2 $annotation')),
            'circle',
            reason: annotation,
          );
        }
      });

      test('only the first is rewritten, and only when nothing is flagged', () {
        // Agent's call: the bridge rewrites only the one promenade it takes
        // as the progression; any other is left as the import read it.
        List<Object?> moves(core.Dance dance) => [
          for (final f in bridgeCoreDance(dance).record['figures']! as List)
            (f as Map<String, Object?>)['move'],
        ];
        final twice = _shapedLike(
          shape: core.FormationShape.dupleImproper,
          figures: [around('left'), figure('swing'), around('left')],
        );
        expect(moves(twice), ['promenade', 'swing', 'circle']);
        final flagged = _shapedLike(
          shape: core.FormationShape.dupleImproper,
          figures: [
            around('left'),
            core_test.testFigure(move: 'swing', progression: true),
          ],
        );
        expect(moves(flagged), ['circle', 'swing']);
      });

      test('is left alone when the note goes on, or places are counted', () {
        // Agent's call: trailing words or a count are something this reading
        // would drop, so the circle stays as the import read it.
        for (final tail in [' and swing', 'R', ' while partner roll away']) {
          expect(
            bridgedMove(around('left', tail: tail)),
            'circle',
            reason: tail,
          );
        }
        expect(
          bridgedMove(
            core_test.testFigure(
              move: 'circle',
              params: {
                'direction': 'left',
                'singleFile': true,
                'places': 2,
                'beats': 2,
              },
              note: 'around the major set to N2',
            ),
          ),
          'circle',
        );
      });

      test('stays the progression on the retry readings', () {
        // Agent's call: the N2 and "~" retries never move the progression
        // off the promenade, so a figure the N2 rule would pick is not taken.
        final dance = _shapedLike(
          shape: core.FormationShape.dupleImproper,
          figures: [
            figure('swing'),
            around('left'),
            figure('swing'),
            core_test.testFigure(
              move: 'circle',
              params: {'direction': 'left', 'places': 3},
              note: '[to N2]',
            ),
            figure('do_si_do', {'who': 'nextNeighbors'}),
          ],
        );
        final positional = bridgeCoreDance(dance);
        final fallback = bridgeCoreDance(dance, useNextNeighborsFallback: true);
        final partial = bridgeCoreDance(dance, usePartialPassFallback: true);
        expect(positional.assumedProgressionAt, 1);
        expect(fallback.assumedProgressionAt, 1);
        expect(partial.assumedProgressionAt, 1);
        expect(retryPlacesDifferently(positional, fallback), isFalse);
        for (final reading in [positional, fallback, partial]) {
          final detail = reading.warnings.first.detail!;
          expect(detail, contains('(promenade)'));
          expect(detail, contains('single-file promenade around'));
          expect(detail, isNot(contains('first mention of the next')));
          expect(detail, isNot(contains('marks partial')));
        }
      });

      test('a single-file circle without the phrase is a circle', () {
        final dance = _shapedLike(
          shape: core.FormationShape.dupleImproper,
          figures: [
            core_test.testFigure(
              move: 'circle',
              params: {'direction': 'left', 'singleFile': true, 'beats': 4},
              note: '[with N2]',
            ),
            figure('swing'),
          ],
        );
        final record =
            (bridgeCoreDance(dance).record['figures']! as List<Object?>)[0]!
                as Map<String, Object?>;
        expect(record['move'], 'circle');
      });
    });

    test('a dance with no figures has nothing to assume', () {
      final dance = _shapedLike(
        shape: core.FormationShape.dupleImproper,
        figures: const [],
      );
      expect(assumedProgressionIndex(dance), isNull);
      expect(bridgeCoreDance(dance).warnings, isEmpty);
    });

    test('a source that does flag a figure is taken at its word', () {
      final dance = _shapedLike(
        shape: core.FormationShape.dupleImproper,
        figures: [
          core.Figure(move: 'circle', progression: true),
          figure('swing'),
        ],
      );
      final bridged = bridgeCoreDance(dance);
      expect(bridged.assumedProgressionAt, isNull);
      expect(bridged.warnings, isEmpty);
      final figures = bridged.record['figures']! as List<Object?>;
      expect((figures[0]! as Map<String, Object?>)['progression'], true);
      expect(
        (figures[1]! as Map<String, Object?>).containsKey('progression'),
        isFalse,
      );
    });
  });

  group('the nextNeighbors fallback placement', () {
    core.Figure figure(String move, [Map<String, Object?> params = const {}]) =>
        core_test.testFigure(move: move, params: params);

    test('lands on the figure before the first nextNeighbors reach', () {
      final dance = _shapedLike(
        shape: core.FormationShape.dupleImproper,
        figures: [
          figure('circle'),
          figure('swing'),
          figure('do_si_do', {'who': 'nextNeighbors'}),
          figure('swing', {'who': 'partners'}),
        ],
      );
      expect(nextNeighborsProgressionIndex(dance), 1);
    });

    test('reads only the first reach, not the last', () {
      final dance = _shapedLike(
        shape: core.FormationShape.dupleImproper,
        figures: [
          figure('circle'),
          figure('do_si_do', {'who': 'nextNeighbors'}),
          figure('star'),
          figure('swing', {'who': 'nextNeighbors'}),
        ],
      );
      expect(nextNeighborsProgressionIndex(dance), 0);
    });

    test('accepts the singular spelling the source may emit', () {
      final dance = _shapedLike(
        shape: core.FormationShape.dupleImproper,
        figures: [
          figure('circle'),
          core_test.invalidTestFigure(
            move: 'swing',
            params: const {'who': 'nextNeighbor'},
            reason:
                'exercises the legacy singular source spelling before normalization',
          ),
        ],
      );
      expect(nextNeighborsProgressionIndex(dance), 0);
    });

    test(
      'reads a role among the next neighbours as the old "with N2" note',
      () {
        // Agent's call, 2026-12-01: since taxonomy v40 the import writes
        // "N2 Women allemande right" as who: nextRole2s where it wrote role2s
        // with the note "with N2", and that note placed the progression.
        final dance = _shapedLike(
          shape: core.FormationShape.dupleImproper,
          figures: [
            figure('circle'),
            figure('swing'),
            figure('allemande', {'who': 'nextRole2s'}),
            figure('swing', {'who': 'partners'}),
          ],
        );
        expect(nextNeighborsProgressionIndex(dance), 1);
      },
    );

    test('a role among the next neighbours is skipped as an excursion, as '
        'the note was', () {
      final dance = _shapedLike(
        shape: core.FormationShape.dupleImproper,
        figures: [
          figure('circle'),
          figure('allemande', {'who': 'nextRole1s'}),
          figure('swing', {'who': 'neighbors'}),
          figure('allemande', {'who': 'nextRole2s'}),
          figure('swing', {'who': 'partners'}),
        ],
      );
      // The first is skipped (plain neighbours follow it); the second is
      // taken. Without the role reading neither counts, and this is null.
      expect(nextNeighborsProgressionIndex(dance), 2);
    });

    test('a walk forward to N2 is the progression, as "face N2" is', () {
      // Agent's call, 2026-12-05, from Hudson's note on Mountains in Sunny
      // Windows: the import keeps "Walk forward to N2" as a pass through
      // noted "to n2"; the walk ends facing the next neighbours.
      for (final note in [
        'to n2',
        'role2s to n2',
        'to neighbor n2',
        'to n2; role2s going on slight right diagonal',
      ]) {
        final dance = _shapedLike(
          shape: core.FormationShape.dupleImproper,
          figures: [
            figure('circle'),
            core_test.testFigure(move: 'pass_through', note: note),
            figure('swing', {'who': 'partners'}),
          ],
        );
        expect(nextNeighborsProgressionIndex(dance), 1, reason: note);
      }
    });

    test('a weave the line to N2 is the progression itself', () {
      // Hudson's note on Ebb and Flow (Caller's Box #10408, 2026-12-08):
      // "Progression is on figure 1", its weave "(R;L to N2; L)".
      final dance = _shapedLike(
        shape: core.FormationShape.dupleImproper,
        figures: [
          core_test.testFigure(
            move: 'zig_zag',
            params: {'who': 'partners', 'slide': 'right'},
            note: 'R;L to N2; L; form two-faced line',
          ),
          figure('star_promenade', {'who': 'partners'}),
          figure('hey', {'pass2': 'nextNeighbors'}),
          figure('swing', {'who': 'partners'}),
        ],
      );
      expect(nextNeighborsProgressionIndex(dance), 0);
    });

    // Taxonomy v41 (#2705): the import reads "(L;R to N2)" as
    // `destination: nextNeighbors` and keeps no note.
    test('a one-place weave to the next neighbours is the progression', () {
      final dance = _shapedLike(
        shape: core.FormationShape.dupleImproper,
        figures: [
          figure('circle'),
          figure('zig_zag', {
            'who': 'partners',
            'slide': 'left',
            'destination': 'nextNeighbors',
          }),
          figure('star_promenade', {'who': 'partners'}),
          figure('swing', {'who': 'partners'}),
        ],
      );
      expect(nextNeighborsProgressionIndex(dance), 1);
    });

    test('a weave to other dancers is not the progression', () {
      final dance = _shapedLike(
        shape: core.FormationShape.dupleImproper,
        figures: [
          figure('circle'),
          figure('zig_zag', {'who': 'partners', 'destination': 'shadows'}),
          figure('swing', {'who': 'partners'}),
        ],
      );
      expect(nextNeighborsProgressionIndex(dance), isNull);
    });

    test(
      'a weave whose N2 clause speaks of one role is not the progression',
      () {
        final dance = _shapedLike(
          shape: core.FormationShape.dupleImproper,
          figures: [
            core_test.testFigure(
              move: 'zig_zag',
              params: {'who': 'partners', 'slide': 'right'},
              note: 'R;L to N2 W1; R',
            ),
            figure('star_promenade', {'who': 'partners'}),
            figure('hey', {'pass2': 'nextNeighbors'}),
            figure('swing', {'who': 'partners'}),
          ],
        );
        expect(nextNeighborsProgressionIndex(dance), isNot(0));
      },
    );

    /// Ebb and Flow (Caller's Box #10408, permission `full`), verbatim.
    test('Ebb and Flow compiles, progressing on its weave', () async {
      final runs = await runCallersBoxPayload(
        jsonEncode({
          'ID': '10408',
          'Name': 'Ebb and Flow',
          'Permission': 'full',
          'FormationBase': 'Duple Minor - Improper',
          'FormationDetail': '',
          'Progression': 'Single',
          'phrases': [
            {
              'name': 'A1',
              'figures': [
                '(6) Weave the line with partner (R;L to N2; L); '
                    'form two-faced line',
                '(4) Partner star promenade 1/2 (WR)',
                '(6) Partner butterfly whirl clockwise',
              ],
            },
            {
              'name': 'A2',
              'figures': ['(8) Hey 1/2 (ML;N2R;WL)', '(8) Partner swing'],
            },
            {
              'name': 'B1',
              'figures': [
                '(6) Circle left 3/4 [with N2]',
                '(10) N2 neighbor swing',
              ],
            },
            {
              'name': 'B2',
              'figures': [
                '(8) In long lines, go forward and back while N2 neighbor '
                    'roll away (W roll L, M side-step R)',
                '(8) Circle right 1 [with N2]',
              ],
            },
          ],
        }),
      );
      expect(runs.single.outcome, DanceOutcome.compiled, reason: '$runs');
      expect(
        [
          for (final w in runs.single.warnings)
            if (w.kind == WarningKind.assumedProgression) w.opIndex,
        ],
        [0],
      );
    });

    test('a walk forward to N2 inside a container counts', () {
      final dance = _shapedLike(
        shape: core.FormationShape.dupleImproper,
        figures: [
          figure('circle'),
          core.Figure.meanwhile(
            beats: 4,
            figures: [
              core_test.testFigure(move: 'pass_through', note: 'role1s to n2'),
              figure('stand_still'),
            ],
          ),
          figure('swing', {'who': 'partners'}),
        ],
      );
      expect(nextNeighborsProgressionIndex(dance), 1);
    });

    test('a weave to N2 inside a container counts', () {
      final dance = _shapedLike(
        shape: core.FormationShape.dupleImproper,
        figures: [
          figure('circle'),
          core.Figure.meanwhile(
            beats: 8,
            figures: [
              core_test.testFigure(
                move: 'zig_zag',
                params: {'who': 'partners', 'slide': 'right'},
                note: 'R;L to N2; L',
              ),
              figure('stand_still'),
            ],
          ),
          figure('star_promenade', {'who': 'partners'}),
          figure('swing', {'who': 'partners'}),
        ],
      );
      expect(nextNeighborsProgressionIndex(dance), 1);
    });

    test('a walk forward to other neighbours is not a mention', () {
      for (final note in ['to n1', 'to n3', 'to shadow']) {
        final dance = _shapedLike(
          shape: core.FormationShape.dupleImproper,
          figures: [
            figure('circle'),
            core_test.testFigure(move: 'pass_through', note: note),
            figure('swing', {'who': 'partners'}),
          ],
        );
        expect(nextNeighborsProgressionIndex(dance), isNull, reason: note);
      }
    });

    test('a role among the previous neighbours is not a reach', () {
      final dance = _shapedLike(
        shape: core.FormationShape.dupleImproper,
        figures: [
          figure('circle'),
          figure('allemande', {'who': 'prevRole1s'}),
          figure('swing', {'who': 'partners'}),
        ],
      );
      expect(nextNeighborsProgressionIndex(dance), isNull);
    });

    test('has nowhere to go when the opening figure is the first reach', () {
      final dance = _shapedLike(
        shape: core.FormationShape.dupleImproper,
        figures: [
          figure('swing', {'who': 'nextNeighbors'}),
          figure('circle'),
        ],
      );
      expect(nextNeighborsProgressionIndex(dance), isNull);
    });

    test('finds a reach inside a container', () {
      // Agent's call, 2026-11-23: a container's children are danced in its
      // slot, so a roll away with the next neighbours inside a modifier reaches
      // for them as surely as one on its own line.
      final dance = _shapedLike(
        shape: core.FormationShape.becketCw,
        figures: [
          figure('circle'),
          figure('swing'),
          core.Figure.modifier(
            figures: [
              figure('long_lines'),
              figure('roll_away', {'whom': 'nextNeighbors'}),
            ],
            beats: 8,
          ),
        ],
      );
      expect(nextNeighborsProgressionIndex(dance), 1);
    });

    test('declines a dance that never reaches for the next couple', () {
      final dance = _shapedLike(
        shape: core.FormationShape.dupleImproper,
        figures: [
          figure('circle'),
          figure('swing', {'who': 'partners'}),
        ],
      );
      expect(nextNeighborsProgressionIndex(dance), isNull);
    });

    group('N2 in a note (user-ruled 2026-11-23)', () {
      core.Figure noted(String move, String note) =>
          core_test.testFigure(move: move, note: note);
      core.Dance becket(List<core.Figure> figures) =>
          _shapedLike(shape: core.FormationShape.becketCw, figures: figures);

      test('a note dancing with the next neighbours is a reach', () {
        // Songbird: "Partner poussette ... [with N2]" is imported as a note.
        final dance = becket([
          figure('circle'),
          figure('poussette'),
          noted('poussette', 'with nextNeighbors'),
          figure('swing', {'who': 'partners'}),
        ]);
        expect(nextNeighborsProgressionIndex(dance), 1);
      });

      test('the source spelling and company in the note still count', () {
        final dance = becket([
          figure('circle'),
          figure('swing'),
          noted('balance', 'with N2, shadow'),
        ]);
        expect(nextNeighborsProgressionIndex(dance), 1);
      });

      test('others listed before N2 still count', () {
        final dance = becket([
          figure('circle'),
          figure('swing'),
          noted('balance', 'with shadow and N2'),
        ]);
        expect(nextNeighborsProgressionIndex(dance), 1);
      });

      test('ending face N2 places the progression on that figure', () {
        final dance = becket([
          figure('circle'),
          noted('swing', 'face N2'),
          figure('do_si_do'),
        ]);
        expect(nextNeighborsProgressionIndex(dance), 1);
      });

      test('a note reach in the opening figure has nowhere to go', () {
        final dance = becket([noted('balance', 'with N2'), figure('swing')]);
        expect(nextNeighborsProgressionIndex(dance), isNull);
      });

      test('a note inside a container counts', () {
        final dance = becket([
          figure('circle'),
          figure('swing'),
          core.Figure.modifier(
            figures: [figure('long_lines'), noted('roll_away', 'with N2')],
            beats: 8,
          ),
        ]);
        expect(nextNeighborsProgressionIndex(dance), 1);
      });

      group('an excursion', () {
        test('N2 and then plain neighbours again is skipped', () {
          final dance = becket([
            figure('circle'),
            noted('balance', 'with nextNeighbors'),
            figure('swing', {'who': 'neighbors'}),
          ]);
          expect(nextNeighborsProgressionIndex(dance), isNull);
        });

        test('the singular spelling also marks the return', () {
          final dance = becket([
            figure('circle'),
            noted('balance', 'with nextNeighbors'),
            core_test.invalidTestFigure(
              move: 'swing',
              params: const {'who': 'neighbor'},
              reason: 'exercises the legacy singular source spelling',
            ),
          ]);
          expect(nextNeighborsProgressionIndex(dance), isNull);
        });

        test('a face N2 note is skipped the same way', () {
          final dance = becket([
            figure('circle'),
            noted('swing', 'face N2'),
            figure('swing', {'who': 'neighbors'}),
          ]);
          expect(nextNeighborsProgressionIndex(dance), isNull);
        });

        test('and the scan goes on to the next mention', () {
          final dance = becket([
            figure('circle'),
            noted('balance', 'with N2'),
            figure('swing', {'who': 'neighbors'}),
            figure('star'),
            noted('balance', 'with N2'),
          ]);
          expect(nextNeighborsProgressionIndex(dance), 3);
        });

        test('a param mention is never skipped', () {
          final dance = becket([
            figure('circle'),
            figure('do_si_do', {'who': 'nextNeighbors'}),
            figure('swing', {'who': 'neighbors'}),
          ]);
          expect(nextNeighborsProgressionIndex(dance), 0);
        });
      });

      group('notes that are not a mention of the whole hands four', () {
        for (final note in const [
          'finish proper; face up',
          'pass N2 by right shoulder',
          'to N2',
          'with partner; to N2',
          'with partner, to N2',
          'with shadow, pass N2',
          'M1 with N2, W1 with N1',
          'Heads with N2, sides with N1',
          'with N2 phantoms',
          'face N2 M2, on diagonal',
        ]) {
          test('"$note"', () {
            final dance = becket([figure('circle'), noted('swing', note)]);
            expect(nextNeighborsProgressionIndex(dance), isNull);
          });
        }
      });

      test('the retry warning names the next neighbours', () {
        final dance = becket([
          figure('circle'),
          figure('swing'),
          noted('balance', 'with nextNeighbors'),
        ]);
        final bridged = bridgeCoreDance(dance, useNextNeighborsFallback: true);
        expect(bridged.assumedProgressionAt, 1);
        expect(bridged.warnings.single.detail, contains('N2'));
      });
    });

    group('N3 and N4 mark later progressions (user-ruled 2026-11-23)', () {
      core.Figure noted(String move, String note) =>
          core_test.testFigure(move: move, note: note);
      core.Dance dance(
        List<core.Figure> figures, {
        core.Progression progression = core.Progression.double,
      }) => _shapedLike(
        shape: core.FormationShape.dupleImproper,
        figures: figures,
      ).copyWith(progression: progression);
      List<int> flagged(BridgedDance bridged) => [
        for (final (i, f) in (bridged.record['figures']! as List).indexed)
          if ((f as Map)['progression'] == true) i,
      ];

      test('a double progression flags the figure before the first N3', () {
        final bridged = bridgeCoreDance(
          dance([
            figure('circle'),
            figure('swing', {'who': 'nextNeighbors'}),
            figure('long_lines'),
            figure('do_si_do', {'who': 'thirdNeighbors'}),
          ]),
          useNextNeighborsFallback: true,
        );
        expect(flagged(bridged), [0, 2]);
        expect(bridged.warnings.map((w) => w.detail), contains(contains('N3')));
      });

      // Taxonomy v41 (#2705): "(R;L to N3)" imports as a weave whose
      // destination is the third neighbours, which is that progression, as a
      // weave to N2 is the first; it is not a mention that puts it before.
      test('a one-place weave to N3 is the second progression itself', () {
        expect(
          laterNeighborsProgressionIndex(
            dance([
              figure('circle'),
              figure('zig_zag', {'destination': 'nextNeighbors'}),
              figure('swing', {'who': 'nextNeighbors'}),
              figure('circle'),
              figure('zig_zag', {'destination': 'thirdNeighbors'}),
              figure('swing', {'who': 'partners'}),
            ]),
            n: 3,
            after: 1,
          ),
          4,
        );
      });

      test('a weave ending on neighbours is not a mention of them', () {
        // A later `destination: neighbors` must not make an earlier note
        // mention of N2 an excursion.
        final d = _shapedLike(
          shape: core.FormationShape.dupleImproper,
          figures: [
            figure('circle'),
            noted('balance', 'with nextNeighbors'),
            figure('zig_zag', {'destination': 'neighbors'}),
          ],
        );
        expect(nextNeighborsProgressionIndex(d), 0);
      });

      test('a note dancing with N3 is a reach; facing N3 is the figure', () {
        expect(
          laterNeighborsProgressionIndex(
            dance([
              figure('circle'),
              figure('swing'),
              noted('balance', 'with thirdNeighbors'),
            ]),
            n: 3,
            after: 0,
          ),
          1,
        );
        expect(
          laterNeighborsProgressionIndex(
            dance([
              figure('circle'),
              figure('swing'),
              noted('allemande', 'face N3'),
            ]),
            n: 3,
            after: 0,
          ),
          2,
        );
      });

      test('a single progression places no second', () {
        final bridged = bridgeCoreDance(
          dance([
            figure('circle'),
            figure('swing', {'who': 'nextNeighbors'}),
            figure('long_lines'),
            figure('do_si_do', {'who': 'thirdNeighbors'}),
          ], progression: core.Progression.single),
          useNextNeighborsFallback: true,
        );
        expect(flagged(bridged), [0]);
      });

      test('the positional rule places no second', () {
        // A Becket dance opening with a slide left progresses there by the
        // positional rule; only the N2 retry goes on to read N3.
        final bridged = bridgeCoreDance(
          _shapedLike(
            shape: core.FormationShape.becketCw,
            figures: [
              figure('slide_along_set', {'slide': 'left'}),
              figure('swing'),
              figure('do_si_do', {'who': 'thirdNeighbors'}),
            ],
          ).copyWith(progression: core.Progression.double),
        );
        expect(flagged(bridged), [0]);
      });

      test(
        'a triple flags the third before the first N4; a double does not',
        () {
          final figures = [
            figure('circle'),
            figure('swing', {'who': 'nextNeighbors'}),
            figure('long_lines'),
            figure('do_si_do', {'who': 'thirdNeighbors'}),
            figure('star'),
            figure('swing', {'who': 'fourthNeighbors'}),
          ];
          expect(
            flagged(
              bridgeCoreDance(
                dance(figures, progression: core.Progression.triple),
                useNextNeighborsFallback: true,
              ),
            ),
            [0, 2, 4],
          );
          expect(
            flagged(
              bridgeCoreDance(dance(figures), useNextNeighborsFallback: true),
            ),
            [0, 2],
          );
        },
      );

      test('a later progression must come after the one before it', () {
        // N3 named right after the N2 reach would put the second progression
        // on the first one's figure: that is not a second progression.
        expect(
          laterNeighborsProgressionIndex(
            dance([
              figure('circle'),
              figure('swing', {'who': 'nextNeighbors'}),
              figure('do_si_do', {'who': 'thirdNeighbors'}),
            ]),
            n: 3,
            after: 1,
          ),
          isNull,
        );
      });

      test('a note-only N3 followed by N2 again is an excursion', () {
        expect(
          laterNeighborsProgressionIndex(
            dance([
              figure('circle'),
              figure('swing'),
              noted('balance', 'with N3'),
              figure('swing', {'who': 'nextNeighbors'}),
              noted('allemande', 'face N3'),
            ]),
            n: 3,
            after: 0,
          ),
          4,
        );
      });

      test('a note-only N3 followed by plain neighbours is an excursion', () {
        expect(
          laterNeighborsProgressionIndex(
            dance([
              figure('circle'),
              figure('swing'),
              noted('balance', 'with N3'),
              figure('swing', {'who': 'neighbors'}),
            ]),
            n: 3,
            after: 0,
          ),
          isNull,
        );
      });

      test('a note inside a container counts', () {
        expect(
          laterNeighborsProgressionIndex(
            dance([
              figure('circle'),
              figure('swing'),
              core.Figure.modifier(
                figures: [figure('long_lines'), noted('swing', 'face N3')],
                beats: 8,
              ),
            ]),
            n: 3,
            after: 0,
          ),
          2,
        );
      });

      test('the retry is compiled when it only adds a later progression', () {
        // A Becket double opening with a slide left: both rules put the first
        // progression on the slide, and only the retry adds the N3 one.
        final source = _shapedLike(
          shape: core.FormationShape.becketCw,
          figures: [
            figure('slide_along_set', {'slide': 'left'}),
            figure('swing', {'who': 'nextNeighbors'}),
            figure('long_lines'),
            figure('do_si_do', {'who': 'thirdNeighbors'}),
          ],
        ).copyWith(progression: core.Progression.double);
        final positional = bridgeCoreDance(source);
        final fallback = bridgeCoreDance(
          source,
          useNextNeighborsFallback: true,
        );
        expect(positional.assumedProgressionAt, 0);
        expect(fallback.assumedProgressionAt, 0);
        expect(fallback.laterProgressionsAt, [2]);
        expect(retryPlacesDifferently(positional, fallback), isTrue);
        expect(retryPlacesDifferently(positional, positional), isFalse);
      });

      test('the first progression is warned about first', () {
        final bridged = bridgeCoreDance(
          dance([
            figure('circle'),
            figure('swing', {'who': 'nextNeighbors'}),
            figure('long_lines'),
            figure('do_si_do', {'who': 'thirdNeighbors'}),
          ]),
          useNextNeighborsFallback: true,
        );
        expect(bridged.warnings.map((w) => w.opIndex), [0, 2]);
      });

      group('clauses that are not a mention of the whole hands four', () {
        for (final note in const [
          'M1 with N3, W1 with N2',
          'Heads with N3',
          'with N3 phantoms',
          'face N3 M2',
          'with partner, to N3',
          'face N2',
          'with N4',
        ]) {
          test('"$note"', () {
            expect(
              laterNeighborsProgressionIndex(
                dance([
                  figure('circle'),
                  figure('swing'),
                  noted('balance', note),
                ]),
                n: 3,
                after: 0,
              ),
              isNull,
            );
          });
        }
      });
    });

    test('a flagged source is never second-guessed', () {
      final dance = _shapedLike(
        shape: core.FormationShape.dupleImproper,
        figures: [
          core.Figure(move: 'circle', progression: true),
          figure('swing', {'who': 'nextNeighbors'}),
        ],
      );
      final bridged = bridgeCoreDance(dance, useNextNeighborsFallback: true);
      expect(bridged.assumedProgressionAt, isNull);
      expect(bridged.warnings, isEmpty);
    });

    test('the retry still warns, and says why it was needed', () {
      final dance = _shapedLike(
        shape: core.FormationShape.dupleImproper,
        figures: [
          figure('circle'),
          figure('swing'),
          figure('do_si_do', {'who': 'nextNeighbors'}),
        ],
      );
      final bridged = bridgeCoreDance(dance, useNextNeighborsFallback: true);
      expect(bridged.assumedProgressionAt, 1);
      expect(bridged.warnings.single.kind, WarningKind.assumedProgression);
      expect(bridged.warnings.single.detail, contains('nextNeighbors'));
    });
  });

  group('Hudson\'s 2026-11-25 sheet notes: the start and the turn alone', () {
    /// A Caller's Box payload from its figure lines.
    String payload(
      String id,
      String formation,
      String progression,
      List<List<String>> phrases,
    ) => jsonEncode({
      'ID': id,
      'Name': 'Caller\'s Box #$id',
      'Authors': ['Test'],
      'Permission': 'full',
      'FormationBase': formation,
      'FormationDetail': '',
      'Progression': progression,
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

    /// Portland Reel (Caller's Box #11179, permission `full`), verbatim.
    String portlandReel({String rltWith = 'neighbor N2'}) =>
        payload('11179', 'Duple Minor - Improper', 'Double', [
          ['(8) In long lines, go forward and back', '(8) Neighbor swing'],
          [
            '(6) In a line of four, go down the hall (M1-W2-M2-W1)',
            '(2) Neighbor turn as couples',
            '(6) In a line of four, go up the hall (W2-M1-W1-M2)',
            '(2) Bend the line',
          ],
          ['(8) Star right 1', '(8) Star left 1'],
          [
            '(4) Pass through across (PR)',
            '(4) Turn alone',
            '(8) Right and left through with $rltWith',
          ],
        ]);

    test('the turn alone before a right and left through with N2 '
        'progresses: Portland Reel compiles', () async {
      // Note on 11179: "turn alone is the progression, hinted by the N2 on
      // the following right and left through". The import keeps the N2 as
      // the figure's note, and the next-neighbours reading places the
      // progression on the figure before it.
      final runs = await runCallersBoxPayload(portlandReel(), label: '11179');
      expect(runs.single.outcome, DanceOutcome.compiled, reason: '$runs');
      expect(runs.single.assumedProgressionAt, 7);
    });

    test('without the N2 the same dance does not compile', () async {
      final runs = await runCallersBoxPayload(
        portlandReel(rltWith: 'neighbor'),
        label: '11179',
      );
      expect(runs.single.outcome, isNot(DanceOutcome.compiled));
    });

    /// Circular Logic (Caller's Box #10349, permission `full`), verbatim.
    String circularLogic({String start = 'Duple Minor - Indecent'}) =>
        payload('10349', start, 'Single', [
          ['(12) Neighbor swing'],
          [
            '(4) Circle left 1/2',
            '(2) Shift left with neighbor',
            '(4) Circle left 1/2 [with shadow]',
            '(2) Shift left with neighbor',
          ],
          ['(3) Men cross by right', '(9) Partner swing'],
          ['(6) In long lines, go forward and back', '(6) Star left 3/4'],
        ]);

    test('an Indecent dance starts with the 2s improper: Circular Logic '
        'compiles, unwarned about its formation', () async {
      final runs = await runCallersBoxPayload(circularLogic(), label: '10349');
      expect(runs.single.outcome, DanceOutcome.compiled, reason: '$runs');
      expect(
        runs.single.warnings.map((w) => w.kind),
        isNot(contains(WarningKind.unrecognizedFormation)),
      );
    });

    test('started Duple Improper, the same dance does not compile', () async {
      final runs = await runCallersBoxPayload(
        circularLogic(start: 'Duple Minor - Improper'),
        label: '10349',
      );
      expect(runs.single.outcome, isNot(DanceOutcome.compiled));
    });
  });

  group('one role\'s slide is that role passing in the centre (Hudson\'s '
      'note on Renewal, chosen 2026-12-03)', () {
    /// A Caller's Box payload from its figure lines.
    String payload(String id, String formation, List<List<String>> phrases) =>
        jsonEncode({
          'ID': id,
          'Name': 'Caller\'s Box #$id',
          'Authors': ['Test'],
          'Permission': 'full',
          'FormationBase': formation,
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

    /// Renewal (Caller's Box #10679, permission `full`), verbatim.
    String renewal() => payload('10679', 'Duple Minor - Improper', [
      [
        '(8) In long lines, go forward and back',
        '(8) Neighbor allemande left 1 & 3/4',
      ],
      [
        '(4) Balance wave of four (NL,WR)',
        '(4) Women slide right (past W)',
        '(8) Partner swing',
      ],
      ['(6) Hey 1/2 (WR;NL;MR)', '(10) Partner allemande left 2'],
      [
        '(4) Balance wave of four (PL,MR)',
        '(4) Men slide right (past M)',
        '(8) Neighbor swing',
      ],
    ]);

    test('Renewal compiles: the women pass in A2, the men in B2', () async {
      // B2's wave puts the men in the centre after the partner allemande
      // left 2: the Gravitational Wave Detector trades both sides' rows
      // (Hudson's note on Summer of '94, 2026-12-04). Before it, the wave
      // was reached by reading the hey before the allemande as leaving
      // short waves, a retry no figure now needs.
      final runs = await runCallersBoxPayload(renewal(), label: '10679');
      expect(runs.single.outcome, DanceOutcome.compiled, reason: '$runs');
      expect(
        runs.single.warnings.map((w) => w.kind),
        isNot(contains(WarningKind.allemandeWaveRetry)),
      );
    });

    /// Playground (Caller's Box #7996, permission `full`), verbatim. Its wave
    /// is formed at the end of A1 and balanced at the start of A2.
    String playground() => payload('7996', 'Duple Minor - Improper', [
      ['(8) Circle right 3/4', '(8) Partner seesaw 1 & 1/4; form wave of four'],
      [
        '(4) Balance wave of four (PL,WR)',
        '(4) Women slide right (past W)',
        '(8) Neighbor swing',
      ],
      [
        '(4) Balance ring',
        '(4) Men give-and-take partner',
        '(8) Partner swing',
      ],
      [
        '(8) In long lines, go forward and back',
        '(6) Circle left 3/4',
        '(2) Weave the line with partner (L;R to N2)',
      ],
    ]);

    test('a wave formed in the phrase before its balance takes the '
        'balance\'s hands: Playground compiles', () async {
      final runs = await runCallersBoxPayload(playground(), label: '7996');
      expect(runs.single.outcome, DanceOutcome.compiled, reason: '$runs');
    });

    /// Angle of Incidence (Caller's Box #15067, permission `full`), verbatim.
    test('a role\'s slide from the side lines forms its wave: Angle of '
        'Incidence compiles', () async {
      final runs = await runCallersBoxPayload(
        payload('15067', 'Duple Minor - Becket', [
          [
            '(8) Right and left through with partner; face partner '
                '("courtesy fling")',
            '(4) Balance wave of four (PL,WR)',
            '(4) Women slide right (past W)',
          ],
          ['(4) Neighbor balance', '(12) Neighbor swing'],
          ['(6) Circle left 3/4', '(10) Partner swing'],
          ['(8) Slice right', '(8) Partner promenade across'],
        ]),
        label: '15067',
      );
      expect(runs.single.outcome, DanceOutcome.compiled, reason: '$runs');
    });
  });

  group('Hudson\'s 2026-12-03 positioning-sheet answers: multiple '
      'progressions', () {
    core.Figure figure(String move, [Map<String, Object?> params = const {}]) =>
        core_test.testFigure(move: move, params: params);
    core.Figure noted(String move, String note) =>
        core_test.testFigure(move: move, note: note);
    core.Dance dance(
      List<core.Figure> figures, {
      core.Progression progression = core.Progression.double,
      core.FormationShape shape = core.FormationShape.dupleImproper,
    }) => _shapedLike(
      shape: shape,
      figures: figures,
    ).copyWith(progression: progression);
    List<int> flagged(BridgedDance bridged) => [
      for (final (i, f) in (bridged.record['figures']! as List).indexed)
        if ((f as Map)['progression'] == true) i,
    ];

    /// A Caller's Box payload from its figure lines.
    String payload(
      String id,
      String formation,
      String detail,
      String progression,
      List<List<String>> phrases, {
      String? direction,
    }) => jsonEncode({
      'ID': id,
      'Name': 'Caller\'s Box #$id',
      'Authors': ['Test'],
      'Permission': 'full',
      'FormationBase': formation,
      'FormationDetail': detail,
      'Progression': progression,
      'Direction': direction ?? (formation.contains('Becket') ? 'CCW' : ''),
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

    group('the last progression no farther neighbour marks', () {
      test('is the hey marked "~" after the previous one', () {
        final source = dance([
          figure('circle'),
          figure('swing', {'who': 'nextNeighbors'}),
          noted('hey', 'last pass partial'),
          figure('swing', {'who': 'partners'}),
        ]);
        expect(lastProgressionIndex(source, after: 0)?.at, 2);
        final bridged = bridgeCoreDance(source, useNextNeighborsFallback: true);
        expect(flagged(bridged), [0, 2]);
        expect(placesEveryProgression(source, bridged), isTrue);
      });

      test('is otherwise the last figure', () {
        final source = dance([
          figure('circle'),
          figure('swing', {'who': 'nextNeighbors'}),
          figure('long_lines'),
          figure('star'),
        ]);
        final bridged = bridgeCoreDance(source, useNextNeighborsFallback: true);
        expect(flagged(bridged), [0, 3]);
        expect(bridged.warnings.last.detail, contains('last figure'));
      });

      test('is never on or before the previous progression', () {
        final source = dance([figure('circle'), noted('swing', 'face N2')]);
        expect(lastProgressionIndex(source, after: 1), isNull);
        final bridged = bridgeCoreDance(source, useNextNeighborsFallback: true);
        expect(flagged(bridged), [1]);
        expect(placesEveryProgression(source, bridged), isFalse);
      });

      test('a single progression gets none', () {
        final source = dance([
          figure('circle'),
          figure('swing', {'who': 'nextNeighbors'}),
          figure('star'),
        ], progression: core.Progression.single);
        final bridged = bridgeCoreDance(source, useNextNeighborsFallback: true);
        expect(flagged(bridged), [0]);
        expect(placesEveryProgression(source, bridged), isFalse);
      });

      test('N3 still places the second when it is named', () {
        final source = dance([
          figure('circle'),
          figure('swing', {'who': 'nextNeighbors'}),
          figure('long_lines'),
          figure('do_si_do', {'who': 'thirdNeighbors'}),
          figure('star'),
        ]);
        final bridged = bridgeCoreDance(source, useNextNeighborsFallback: true);
        expect(flagged(bridged), [0, 2]);
      });
    });

    group('"face next" figures', () {
      test('are its progressions when there is one per progression', () {
        expect(
          faceNextProgressionIndexes(
            dance([
              figure('swing'),
              noted('petronella', 'face next; with N2, shadow'),
              noted('petronella', 'face next; with N3, shadow'),
              figure('swing', {'who': 'partners'}),
            ]),
          ),
          [1, 2],
        );
      });

      test("are a single progression's one progression (Spare Parts)", () {
        expect(
          faceNextProgressionIndexes(
            dance([
              figure('chain'),
              noted('petronella', 'with N2, shadow'),
              noted('petronella', 'face next'),
              figure('swing', {'who': 'partners'}),
            ], progression: core.Progression.single),
          ),
          [2],
        );
      });

      for (final (label, figures, progression) in [
        (
          'a single progression with two',
          [noted('petronella', 'face next'), noted('petronella', 'face next')],
          core.Progression.single,
        ),
        (
          'fewer than its progressions',
          [noted('petronella', 'face next'), figure('swing')],
          core.Progression.double,
        ),
        (
          'a "face next" of only some dancers',
          [
            noted('petronella', 'ones face next'),
            noted('petronella', 'face next'),
          ],
          core.Progression.double,
        ),
      ]) {
        test('are not read for $label', () {
          expect(
            faceNextProgressionIndexes(
              dance(figures, progression: progression),
            ),
            isNull,
          );
        });
      }
    });

    /// A Dance for Rose 2 (Caller's Box #12615, permission `full`).
    String danceForRose() => payload(
      '12615',
      'Duple Minor - Improper',
      '',
      'Double',
      [
        ['(8) Circle left 3/4', '(8) Ladies chain to neighbor'],
        [
          '(4) Balance ring',
          '(4) Neighbor roll away (W roll L, M side-step R)',
          '(8) Hey 1/2 (ML;PR;WL) [with N2]',
        ],
        ['(4) N2 neighbor balance', '(12) N2 neighbor swing'],
        ['(8) In long lines, go forward and back', '(8) Star left 1 [with N2]'],
      ],
    );

    test(
      'A Dance for Rose 2 progresses on the roll away and the star',
      () async {
        // "The next figure is annotated as [With N2], indicating that this
        // figure was the progression", and the star: "The dance is marked as a
        // double progression, so these are the correct end positions". It
        // compiles positionally too, with one flag on the star, so the reading
        // that places both is tried first.
        final runs = await runCallersBoxPayload(danceForRose(), label: '12615');
        expect(runs.single.outcome, DanceOutcome.compiled, reason: '$runs');
        expect(runs.single.assumedProgressionAt, 3);
        expect(
          runs.single.warnings
              .where((w) => w.kind == WarningKind.assumedProgression)
              .map((w) => w.opIndex),
          [3, 7],
        );
      },
    );

    /// Rory O'Most (Caller's Box #17848, permission `full`).
    String roryOMost() => payload(
      '17848',
      'Duple Minor - Improper',
      'Long wave (NR, women face in)',
      'Double',
      [
        [
          '(4) Balance long wave (NR, women face in)',
          '(4) Slide right (past N)',
          '(4) Balance long wave (NL, women face in)',
          '(4) Slide left (past N)',
        ],
        [
          '(4) Balance long wave (NR, women face in)',
          '(4) Slide right (past N)',
          '(8) N2 neighbor swing',
        ],
        ['(8) Men allemande left 1 & 1/2', '(8) Partner swing'],
        [
          '(8) Ladies chain to neighbor N2',
          '(8) Hey 1/2 (WR;PL;MR;N2L~); form long wave',
        ],
      ],
    );

    test('Rory O\'Most progresses on the last slide and the "~" hey', () async {
      // "The half hey is the second progression"; the first is the slide
      // before the N2 swing.
      final runs = await runCallersBoxPayload(roryOMost(), label: '17848');
      expect(runs.single.outcome, DanceOutcome.compiled, reason: '$runs');
      expect(
        runs.single.warnings
            .where((w) => w.kind == WarningKind.assumedProgression)
            .map((w) => w.opIndex),
        [5, 10],
      );
    });

    /// Pigtown Petronella (Caller's Box #10654, permission `full`).
    String pigtown({String faceNext = '; face next'}) =>
        payload('10654', 'Duple Minor - Becket', '', 'Double', [
          ['(8) Men allemande left 1 & 1/2', '(8) Neighbor swing'],
          [
            '(8) Right and left through with neighbor',
            '(8) On left diagonal, ladies chain to shadow',
          ],
          [
            '(4) Balance ring [with N2, shadow]',
            '(4) Petronella turn$faceNext',
            '(4) Balance ring [with N3, shadow]',
            '(4) Petronella turn$faceNext',
          ],
          ['(4) Partner balance', '(12) Partner swing'],
        ]);

    test(
      'Pigtown Petronella progresses on both "face next" petronellas',
      () async {
        // "After this petronella is the first progression. Dancers turn away
        // from the first ring and face the next", and after the second.
        final runs = await runCallersBoxPayload(pigtown(), label: '10654');
        expect(runs.single.outcome, DanceOutcome.compiled, reason: '$runs');
        expect(
          runs.single.warnings
              .where((w) => w.kind == WarningKind.assumedProgression)
              .map((w) => w.opIndex),
          [4, 5],
        );
      },
    );

    test('without its "face next" notes it does not compile', () async {
      final runs = await runCallersBoxPayload(
        pigtown(faceNext: ''),
        label: '10654',
      );
      expect(runs.single.outcome, isNot(DanceOutcome.compiled));
    });

    /// Spare Parts (Caller's Box #12030, permission `full`), Single.
    String spareParts({String faceNext = '; face next'}) =>
        payload('12030', 'Duple Minor - Becket', '', 'Single', [
          ['(6) Circle left 3/4', '(10) Neighbor swing'],
          [
            '(8) On right diagonal, ladies chain to shadow',
            '(8) Modified right and left through with shadow:',
            '     (4) Pass through across (N2R)',
            '     (4) Shadow California twirl',
          ],
          [
            '(4) Balance ring [with N2, shadow]',
            '(4) Petronella turn',
            '(4) Balance ring [with N2, shadow]',
            '(4) Petronella turn$faceNext',
          ],
          ['(4) Partner balance', '(12) Partner swing'],
        ], direction: 'CW');

    test('Spare Parts, a single progression, progresses on its "face next" '
        'petronella', () async {
      // Hudson's failure-sheet note (2026-12-04): "The progression is
      // after figure 7 - the petronella turn with the 'face next'
      // annotation."
      final runs = await runCallersBoxPayload(spareParts(), label: '12030');
      expect(runs.single.outcome, DanceOutcome.compiled, reason: '$runs');
      expect(
        runs.single.warnings
            .where((w) => w.kind == WarningKind.assumedProgression)
            .map((w) => w.opIndex),
        [6],
      );
    });

    test('without its "face next" note Spare Parts compiles only as a near '
        'miss from the shadows\' grouping, progressing on the chain', () async {
      // Before the shadows' grouping last resort (fundamentals §10.15) it did
      // not compile at all. It now does, only as a near miss
      // (endCoupleChangedOver), from the shadow California twirl's grouping,
      // with its progression on the diagonal chain, which is not where
      // Hudson's note puts it: the note is what puts it on the petronella,
      // with no retry.
      final runs = await runCallersBoxPayload(
        spareParts(faceNext: ''),
        label: '12030',
      );
      final run = runs.single;
      expect(run.outcome, DanceOutcome.compiled, reason: '${run.detail}');
      expect(
        [for (final w in run.warnings) '${w.kind.key}@${w.opIndex}'],
        [
          'assumedProgression@2',
          'shadowPhaseRetry@5',
          'endCoupleChangedOver@null',
        ],
      );
    });
  });

  group("Hudson's 2026-12-03 ruling: same-role swings in the centre", () {
    /// A Duple Improper, Single Caller's Box payload from its figure lines.
    String payload(String id, List<List<String>> phrases) => jsonEncode({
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

    List<WarningKind> kinds(DanceRun run) => [
      for (final warning in run.warnings) warning.kind,
    ];

    test('Fool Around for Lori (#10442, permission `full`): the women swing '
        'from opposite sides, each ending on her own side', () async {
      final runs = await runCallersBoxPayload(
        payload('10442', [
          ['(8) Neighbor right shoulder round', '(8) Neighbor swing'],
          [
            '(8) Ricochet hey 1/2 (ML;PR;W ricochet;PR~)',
            '(8) Circle left 7/8',
          ],
          ['(8) Women swing', '(8) Partner swing'],
          ['(8) Ladies chain to neighbor', '(8) Hey 1/2 (WR;PL;MR;NL~)'],
        ]),
        label: '10442',
      );
      expect(runs.single.outcome, DanceOutcome.compiled, reason: '$runs');
      expect(kinds(runs.single), isNot(contains(WarningKind.spinOrbitRetry)));
    });

    test(
      'The Day Before (#378, permission `full`): the partner swing refuses '
      'until the Spin Orbit Decoupler ends the women on the other sides',
      () async {
        final runs = await runCallersBoxPayload(
          payload('378', [
            ['(8) Neighbor seesaw', '(8) Neighbor allemande left 1 & 1/2'],
            ['(8) Women swing', '(8) Partner swing'],
            [
              '(8) Men allemande left 1 & 1/2',
              '(8) Right and left through with neighbor',
            ],
            ['(8) Star left 1', '(8) Star right 1'],
          ]),
          label: '378',
        );
        expect(runs.single.outcome, DanceOutcome.compiled, reason: '$runs');
        final retries = [
          for (final warning in runs.single.warnings)
            if (warning.kind == WarningKind.spinOrbitRetry) warning.opIndex,
        ];
        // The partner swing, figure 3, is danced from the flipped women swing.
        expect(retries, [3]);
      },
    );

    test('Galway Swing (#12107, permission `full`): a flip after a mismatch '
        'and another after a refusal', () async {
      final runs = await runCallersBoxPayload(
        payload('12107', [
          ['(8) Men swing; face partner', '(8) Partner right shoulder round 1'],
          [
            '(4) Balance wave of four (PR,ML)',
            '(4) Slide right (past P)',
            '(8) Women swing; face neighbor',
          ],
          ['(8) Neighbor right shoulder round', '(8) Neighbor swing'],
          [
            '(8) In long lines, go forward and back',
            '(8) Hey 1/2 (WR;PL;MR;NL~)',
          ],
        ]),
        label: '12107',
      );
      expect(runs.single.outcome, DanceOutcome.compiled, reason: '$runs');
      expect(
        kinds(runs.single).where((kind) => kind == WarningKind.spinOrbitRetry),
        hasLength(2),
      );
    });
  });

  group('local corpus sweep', () {
    final corpus = Platform.environment['RUBRIC_TCB_CORPUS'];

    test(
      'every dance in RUBRIC_TCB_CORPUS is read without unwinding',
      () async {
        final directory = Directory(corpus!);
        expect(
          directory.existsSync(),
          isTrue,
          reason: 'RUBRIC_TCB_CORPUS is not a directory: $corpus',
        );

        final files = directory
            .listSync()
            .whereType<File>()
            .where((file) => file.path.toLowerCase().endsWith('.json'))
            .toList();
        final runs = <DanceRun>[];
        for (final file in files) {
          runs.addAll(
            await runCallersBoxPayload(
              file.readAsStringSync().replaceFirst('\uFEFF', ''),
              label: file.path,
            ),
          );
        }

        final report = CorpusReport(runs);
        printOnFailure('${report.total} dances, ${report.attempted} attempted');
        // The sweep asserts robustness, not a pass rate: a corpus of real
        // choreography is expected to contain dances this compiler cannot yet
        // read, and pinning a number here would turn every new import into a
        // failing test.
        expect(runs, hasLength(greaterThan(0)));
        expect(report.count(DanceOutcome.adapterFailed), lessThan(runs.length));
      },
      skip: corpus == null
          ? 'set RUBRIC_TCB_CORPUS to sweep a local mirror'
          : null,
    );
  });

  group('Hudson\'s 2026-12-04 short-wave notes', () {
    /// A Caller's Box payload from its figure lines.
    String payload(
      String id,
      String formation,
      String direction,
      List<List<String>> phrases,
    ) => jsonEncode({
      'ID': id,
      'Name': 'Caller\'s Box #$id',
      'Authors': ['Test'],
      'Permission': 'full',
      'FormationBase': formation,
      'FormationDetail': '',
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

    Iterable<WarningKind> kinds(DanceRun run) =>
        run.warnings.map((w) => w.kind);

    /// Serendipity (Caller's Box #10725, permission `full`), verbatim.
    test('Serendipity: walking forward out of the wave lands in short waves '
        'with N2, so the allemande 1/4 forms the long wave', () async {
      final runs = await runCallersBoxPayload(
        payload('10725', 'Duple Minor - Becket', 'CCW', [
          ['(8) Women allemande right 1 & 1/2', '(8) Neighbor swing'],
          ['(8) Circle left 3/4', '(8) Partner allemande right 1 & 1/2'],
          [
            '(4) Balance long wave (PR, men face in)',
            '(3) Circulate: Men cross, women loop right',
            '(1) Neighbor allemande right 1/4; form wave of four',
            '(4) Balance wave of four (NR,WL)',
            '(3) Walk forward to N2',
            '(1) N2 neighbor allemande right 1/4; form long wave',
          ],
          [
            '(4) Balance long wave (N2R, men face in)',
            '(4) Circulate: Men cross, women loop right [with N2]',
            '(8) Partner swing',
          ],
        ]),
        label: '10725',
      );
      expect(runs.single.outcome, DanceOutcome.compiled, reason: '$runs');
      expect(
        kinds(runs.single),
        isNot(contains(WarningKind.passThroughSettledRetry)),
      );
    });

    /// Singing Fishes (Caller's Box #14333, permission `full`), verbatim.
    test('Singing Fishes: the same walk read on the side lines sends the men '
        'into the centre for their allemande', () async {
      final runs = await runCallersBoxPayload(
        payload('14333', 'Duple Minor - Becket', 'CCW', [
          ['(4) Partner balance', '(12) Partner swing'],
          ['(16) Hey (WR;NL;MR;PL;WR;NL;MR;PL)'],
          ['(2) Hey 1/8 (WR)', '(14) Neighbor swing'],
          [
            '(4) Pass the ocean',
            '(4) Balance wave of four (NR,WL)',
            '(2) Walk forward to N2',
            '(4) N2 neighbor allemande right 3/4',
            '(2) Men allemande left 1/2',
          ],
        ]),
        label: '14333',
      );
      expect(runs.single.outcome, DanceOutcome.compiled, reason: '$runs');
      expect(
        kinds(
          runs.single,
        ).where((kind) => kind == WarningKind.passThroughSettledRetry),
        hasLength(1),
      );
    });

    /// Summer of '94 (Caller's Box #10781, permission `full`), verbatim.
    test('Summer of \'94: the robins keep right hands in the centre and the '
        'larks shift a row to the ends', () async {
      final runs = await runCallersBoxPayload(
        payload('10781', 'Duple Minor - Improper', '', [
          [
            '(8) In long lines, go forward and back',
            '(8) Women allemande right 1 & 1/2',
          ],
          [
            '(4) Balance wave of four (PL,WR)',
            '(4) Walk forward; form wave of four with shadow',
            '(4) Balance wave of four (SL,WR)',
            '(4) Shadow allemande left 3/4',
          ],
          ['(4) Partner balance', '(12) Partner swing'],
          ['(6) Circle left 3/4', '(10) Neighbor swing'],
        ]),
        label: '10781',
      );
      expect(runs.single.outcome, DanceOutcome.compiled, reason: '$runs');
    });
  });

  group('alternating dances progress each time through (2026-12-04)', () {
    /// A Caller's Box record from its phrases, each a name and its lines.
    String record(
      String id,
      String progression,
      List<(String, List<String>)> phrases, {
      String formation = 'Duple Minor - Improper',
      String direction = '',
    }) => jsonEncode({
      'ID': id,
      'Name': 'Caller\'s Box #$id',
      'Authors': ['Test'],
      'Permission': 'full',
      'FormationBase': formation,
      'FormationDetail': '',
      'Progression': progression,
      'PhraseStructure': '8*8*2',
      'Direction': direction,
      'Mixer?': '',
      'phrases': [
        for (final (name, lines) in phrases) {'name': name, 'figures': lines},
      ],
      'CallingNotes': <Object?>[],
    });

    /// Alternating Corners (Caller's Box #10261, permission `full`),
    /// verbatim but for Authors and the fields the import ignores.
    const alternatingCorners = [
      ('A1', ['(8) Circle left 1', '(8) Neighbor swing']),
      (
        'A2',
        [
          '(8) In long lines, go forward and back',
          '(8) Ones figure eight 1/2 up',
        ],
      ),
      ('B1', ['(16) Ones turn contra corners']),
      ('B2', ['(4) Ones balance', '(12) Ones swing']),
      ('2A1', ['(8) Circle left 1 [with N2]', '(8) N2 neighbor swing']),
      (
        '2A2',
        [
          '(8) In long lines, go forward and back',
          '(8) Twos figure eight 1/2 down',
        ],
      ),
      ('2B1', ['(16) Twos turn contra corners']),
      ('2B2', ['(4) Twos balance', '(12) Twos swing']),
    ];

    Future<core.StructuredDraft> draftOf(String payload) async {
      final adapter = core.CallersBoxAdapter();
      final found = await adapter.discover(
        core.ImportRequest(payload: payload),
      );
      return adapter.parse(await adapter.fetch(found.single));
    }

    test('Alternating Corners compiles, progressing at the ones swing and '
        'again at the twos swing', () async {
      final runs = await runCallersBoxPayload(
        record('10261', 'Single', alternatingCorners),
        label: '10261',
      );
      expect(runs.single.outcome, DanceOutcome.compiled, reason: '$runs');
      // Figures 6 and 12 (from 1): the B2 and 2B2 swings, the same figure
      // each time through (Hudson, 2026-12-04).
      expect(
        [
          for (final w in runs.single.warnings)
            if (w.kind == WarningKind.assumedProgression) w.opIndex,
        ],
        [5, 11],
      );
    });

    /// Hey Man {alternating version} (Caller's Box #12333, permission
    /// `full`), verbatim but for Authors. Its first N2 mention is in the
    /// second time through, so only the same-figure reading finds its first
    /// progression: the B2 slice.
    test('Hey Man {alternating version} compiles, progressing on both '
        'slices', () async {
      final runs = await runCallersBoxPayload(
        record(
          '12333',
          'Single',
          [
            (
              'A1',
              [
                '(8) Men do-si-do',
                '(4) Men balance (RH)',
                '(4) Men allemande right 1',
              ],
            ),
            ('A2', ['(16) Hey (PL;WR;NL;MR;PL;WR;NL;MR)']),
            ('B1', ['(4) Partner balance', '(12) Partner swing']),
            ('B2', ['(8) Circle left 1', '(8) Slice left']),
            (
              '2A1',
              [
                '(8) Women do-si-do',
                '(4) Women balance (RH)',
                '(4) Women allemande right 1',
              ],
            ),
            ('2A2', ['(16) Hey (PL;MR;N2L;WR;PL;MR;N2L;WR)']),
            ('2B1', ['(4) Partner balance', '(12) Partner swing']),
            ('2B2', ['(8) Circle left 1 [with N2]', '(8) Slice left']),
          ],
          formation: 'Duple Minor - Becket',
          direction: 'CW',
        ),
        label: '12333',
      );
      expect(runs.single.outcome, DanceOutcome.compiled, reason: '$runs');
      // Figures 7 and 14 (from 1): the two slices, seven figures apart.
      expect(
        [
          for (final w in runs.single.warnings)
            if (w.kind == WarningKind.assumedProgression) w.opIndex,
        ],
        [6, 13],
      );
    });

    test(
      'the same-figure reading places Alternating Corners on figures 6 and 12',
      () async {
        final draft = await draftOf(
          record('10261', 'Single', alternatingCorners),
        );
        expect(alternatingProgressionIndexes(danceAsDanced(draft)), [5, 11]);
      },
    );

    test(
      'halves that dance different moves give no same-figure reading',
      () async {
        // The second time through dances its first two figures the other way
        // round, so figure 7 is no longer the first figure's twin.
        final draft = await draftOf(
          record('10261', 'Single', [
            ...alternatingCorners.take(4),
            ('2A1', ['(8) N2 neighbor swing', '(8) Circle left 1 [with N2]']),
            ...alternatingCorners.skip(5),
          ]),
        );
        final dance = danceAsDanced(draft);
        expect(dancedFigures(dance), hasLength(12));
        expect(alternatingProgressionIndexes(dance), isNull);
      },
    );

    test(
      'a dance going through the tune three times is not alternating',
      () async {
        final draft = await draftOf(
          record('3585', 'Single', [
            ...alternatingCorners,
            for (final (name, lines) in alternatingCorners.take(4))
              ('3$name', lines),
          ]),
        );
        expect(isAlternating(draft), isFalse);
        expect(danceAsDanced(draft).progression, core.Progression.single);
      },
    );

    test(
      'a failure is diagnosed as the run read it, progressing twice',
      () async {
        // Nothing here progresses, so it lands elsewhere either way; what the
        // diagnosis expects depends on how many progressions it reads.
        const still = [
          ('A1', ['(8) Circle left 1', '(8) Circle right 1']),
          ('A2', ['(8) Circle left 1', '(8) Circle right 1']),
          ('B1', ['(8) Circle left 1', '(8) Circle right 1']),
          ('B2', ['(8) Circle left 1', '(8) Circle right 1']),
          ('2A1', ['(8) Circle left 1', '(8) Circle right 1']),
          ('2A2', ['(8) Circle left 1', '(8) Circle right 1']),
          ('2B1', ['(8) Circle left 1', '(8) Circle right 1']),
          ('2B2', ['(8) Circle left 1', '(8) Circle right 1']),
        ];
        Future<FailureDiagnosis?> diagnose(String progression) async =>
            (await diagnoseCallersBoxPayload(
              record('1', progression, still),
            )).single.$2;
        final single = await diagnose('Single');
        final double = await diagnose('Double');
        expect(single?.expected, isNotNull, reason: '${single?.run}');
        expect(single?.expected, double?.expected);
      },
    );

    test(
      'a Single record with a second time through is read as Double',
      () async {
        final draft = await draftOf(
          record('10261', 'Single', alternatingCorners),
        );
        expect(draft.dance.progression, core.Progression.single);
        expect(danceAsDanced(draft).progression, core.Progression.double);
      },
    );

    test(
      'a record without a second time through keeps its progression',
      () async {
        final draft = await draftOf(
          record('1', 'Single', alternatingCorners.take(4).toList()),
        );
        expect(danceAsDanced(draft).progression, core.Progression.single);
      },
    );

    test('a Double record with a second time through stays Double, since '
        'Caller\'s Box counts it over both', () async {
      final draft = await draftOf(record('2299', 'Double', alternatingCorners));
      expect(danceAsDanced(draft).progression, core.Progression.double);
    });
  });

  group('Hudson\'s queued failure notes (2026-12-04)', () {
    /// Roadkill {alternate} (Caller's Box #10002, permission `full`),
    /// verbatim. Hudson's note: after the shadow roll away the dancers stand
    /// with their shadows, rows 1 and 2 are a hands four with row 0 out, and
    /// the right and left through is danced there.
    test('Roadkill {alternate}: the right and left through after a shadow '
        'roll away is danced with the couples the roll away made', () async {
      final runs = await runCallersBoxPayload(
        jsonEncode({
          'ID': '10002',
          'Name': 'Roadkill {alternate}',
          'Authors': ['Test'],
          'Permission': 'full',
          'FormationBase': 'Duple Minor - Becket',
          'FormationDetail': '',
          'Progression': 'Single',
          'Direction': 'CW',
          'Mixer?': '',
          'phrases': [
            {
              'name': 'A1',
              'figures': [
                '(8) In long lines, go forward and back while shadow roll '
                    'away (M roll L, W side-step R)',
                '(8) Right and left through with shadow',
              ],
            },
            {
              'name': 'A2',
              'figures': [
                '(4) Balance ring [with shadow]',
                '(4) Petronella turn; face next',
                '(8) N2 neighbor swing',
              ],
            },
            {
              'name': 'B1',
              'figures': [
                '(8) Right and left through with neighbor N2',
                '(4) Balance ring [with N2, shadow]',
                '(4) Petronella turn; face next',
              ],
            },
            {
              'name': 'B2',
              'figures': ['(16) Partner swing'],
            },
          ],
          'CallingNotes': <Object?>[],
        }),
        label: '10002',
      );
      expect(runs.single.outcome, DanceOutcome.compiled, reason: '$runs');
    });
  });

  group('a weave into a two-faced line (user-ruled 2026-12-04)', () {
    /// Boys from Brooklyn (Caller's Box #13694, permission `full`), Becket CW.
    String brooklyn({bool twoFaced = true}) => jsonEncode({
      'ID': '13694',
      'Name': 'Boys from Brooklyn',
      'Authors': ['Donna Hunt'],
      'Permission': 'full',
      'FormationBase': 'Duple Minor - Becket',
      'FormationDetail': '',
      'Progression': 'Single',
      'Direction': 'CW',
      'Mixer?': '',
      'phrases': [
        {
          'name': 'A1',
          'figures': [
            '(8) Circle left 3/4',
            '(6) Weave the line with partner (L;R to N2; R)'
                '${twoFaced ? '; form two-faced line' : ''}',
            '(2) N2 men allemande left 1/2',
          ],
        },
        {
          'name': 'A2',
          'figures': ['(4) N2 neighbor balance', '(12) N2 neighbor swing'],
        },
        {
          'name': 'B1',
          'figures': [
            '(4) Balance ring [with N2]',
            '(4) Petronella turn',
            '(4) Partner allemande left 3/4',
            '(4) Women allemande right 1',
          ],
        },
        {
          'name': 'B2',
          'figures': ['(4) Partner balance', '(12) Partner swing'],
        },
      ],
      'CallingNotes': <Object?>[],
    });

    test('Boys from Brooklyn compiles, progressing on the weave', () async {
      final runs = await runCallersBoxPayload(brooklyn(), label: '13694');
      expect(runs.single.outcome, DanceOutcome.compiled, reason: '$runs');
      expect(runs.single.assumedProgressionAt, 1);
    });

    /// The weave's params as the bridge hands them to the parser.
    Future<Map<String, Object?>> weaveParams(String payload) async {
      final adapter = core.CallersBoxAdapter();
      final found = await adapter.discover(
        core.ImportRequest(payload: payload),
      );
      final draft = adapter.parse(await adapter.fetch(found.single));
      final figures =
          bridgeCoreDance(draft.dance).record['figures']! as List<Object?>;
      final weave = figures.cast<Map<String, Object?>>().singleWhere(
        (figure) => figure['move'] == 'zig_zag',
      );
      return weave['params']! as Map<String, Object?>;
    }

    test('a weave imported before the import wrote the ender has it only in '
        'its note, which the bridge reads', () {
      final dance = _shapedLike(
        shape: core.FormationShape.becketCw,
        figures: [
          core_test.testFigure(
            move: 'zig_zag',
            note: 'L;R to N2; R; form two-faced line',
          ),
        ],
      );
      final record =
          (bridgeCoreDance(dance).record['figures']! as List<Object?>).single!
              as Map<String, Object?>;
      expect((record['params']! as Map<String, Object?>)['ender'], 'allemande');
    });

    test('"form two-faced line" is an allemande ender, and nothing else is '
        'one', () async {
      expect((await weaveParams(brooklyn()))['ender'], 'allemande');
      expect(
        (await weaveParams(brooklyn(twoFaced: false))).containsKey('ender'),
        isFalse,
      );
    });
  });

  group('a circle from centre long waves (user-ruled 2026-12-05)', () {
    /// A Gift to the Grange (Caller's Box #14529, permission `full`).
    String grange() => jsonEncode({
      'ID': '14529',
      'Name': 'A Gift to the Grange',
      'Authors': ['Steve Zakon-Anderson'],
      'Permission': 'full',
      'FormationBase': 'Duple Minor - Improper',
      'FormationDetail': '',
      'Progression': 'Single',
      'Direction': '',
      'Mixer?': '',
      'phrases': [
        {
          'name': 'A1',
          'figures': [
            '(4) Balance ring',
            '(4) Circle left 1/2',
            '(8) Neighbor swing',
          ],
        },
        {
          'name': 'A2',
          'figures': [
            '(8) In long lines, go forward and back',
            '(4) Women allemande right 3/4',
            '(4) Women balance long wave in center',
          ],
        },
        {
          'name': 'B1',
          'figures': [
            '(4) Single file promenade clockwise 3/8',
            '(12) Partner swing',
          ],
        },
        {
          'name': 'B2',
          'figures': [
            '(12) Circle left 1 & 1/4',
            '(4) Partner California twirl',
          ],
        },
      ],
      'CallingNotes': <Object?>[],
    });

    test('A Gift to the Grange compiles', () async {
      final runs = await runCallersBoxPayload(grange(), label: '14529');
      expect(runs.single.outcome, DanceOutcome.compiled, reason: '$runs');
    });
  });

  group('couples sent out mid-round change over at the progression '
      '(user-ruled 2026-12-05)', () {
    /// Indifferential Equations (Caller's Box #14176, permission `full`): the
    /// slice sends the end couples out before the progressing chain.
    String indifferential() => jsonEncode({
      'ID': '14176',
      'Name': 'Indifferential Equations',
      'Authors': ['Nicholas Rockstroh'],
      'Permission': 'full',
      'FormationBase': 'Duple Minor - Progressed improper',
      'FormationDetail': '',
      'Progression': 'Single',
      'Direction': '',
      'Mixer?': '',
      'phrases': [
        {
          'name': 'A1',
          'figures': ['(8) Hey 1/2 (WR;PL;MR;NL)', '(8) Women do-si-do'],
        },
        {
          'name': 'A2',
          'figures': ['(4) Neighbor balance', '(12) Neighbor swing'],
        },
        {
          'name': 'B1',
          'figures': ['(8) Men allemande left 1 & 1/2', '(8) Partner swing'],
        },
        {
          'name': 'B2',
          'figures': ['(8) Slice left', '(8) Ladies chain to neighbor N2'],
        },
      ],
      'CallingNotes': <Object?>[],
    });

    /// Valparaiso (Caller's Box #15975, permission `full`), Double: couples
    /// re-marked at one change-over come back in at the next.
    String valparaiso() => jsonEncode({
      'ID': '15975',
      'Name': 'Valparaiso',
      'Authors': ['Michael Fuerst'],
      'Permission': 'full',
      'FormationBase': 'Duple Minor - Becket',
      'FormationDetail': '',
      'Progression': 'Double',
      'Direction': 'CW',
      'Mixer?': '',
      'phrases': [
        {
          'name': 'A1',
          'figures': [
            '(6) Partner promenade across',
            '(2) Shift right',
            '(6) Circle left 3/4 [with N2]',
            '(2) Pass through along (N2R)',
          ],
        },
        {
          'name': 'A2',
          'figures': ['(4) N1 neighbor balance', '(12) N1 neighbor swing'],
        },
        {
          'name': 'B1',
          'figures': [
            '(8) Hey 1/2 (WR;PL;MR;N1L~) [with N1]',
            '(8) Hey 1/2 (WL;PR;ML;N2R~) [with N2]',
          ],
        },
        {
          'name': 'B2',
          'figures': [
            '(8) Star left 3/4 [with N3]; men turn around',
            '(8) Partner swing',
          ],
        },
      ],
      'CallingNotes': <Object?>[],
    });

    /// Wandering Soul (Caller's Box #13764, permission `full`), with the
    /// first progression flagged on the N2 swing after the shift.
    String wanderingSoul() => jsonEncode({
      'ID': '13764',
      'Name': 'Wandering Soul',
      'Authors': ['Test'],
      'Permission': 'full',
      'FormationBase': 'Duple Minor - Improper',
      'FormationDetail': '',
      'Progression': 'Double',
      'Direction': '',
      'Mixer?': '',
      'phrases': [
        {
          'name': 'A1',
          'figures': [
            '(4) Balance long wave (NR, women face in)',
            '(4) Circulate: Women cross, men loop right',
            '(8) Partner swing',
          ],
        },
        {
          'name': 'A2',
          'figures': [
            '(2) Shift left',
            '(6) Circle left 3/4 [with N2]',
            '(8) N2 neighbor swing',
          ],
        },
        {
          'name': 'B1',
          'figures': ['(16) Hey (WR;PL;MR;N2L;WR;PL;MR;N2L)'],
        },
        {
          'name': 'B2',
          'figures': [
            '(7) Women allemande right 1',
            '(9) N2 neighbor allemande left 1 & 3/4',
          ],
        },
      ],
      'CallingNotes': <Object?>[],
    });

    test('a flagged figure that reaches along the set keeps the couples a '
        'slide sent out standing out', () async {
      // Flagged on the N2 swing, the change-over re-bands the set once more;
      // the couples the shift sent out stay out through it rather than being
      // brought back in (agent's call; the 2026-12-05 review's Wandering Soul
      // trace).
      final adapter = core.CallersBoxAdapter();
      final found = await adapter.discover(
        core.ImportRequest(payload: wanderingSoul()),
      );
      final draft = adapter.parse(await adapter.fetch(found.single));
      final record = Map<String, Object?>.of(
        bridgeCoreDance(danceAsDanced(draft)).record,
      );
      final figures = record['figures']! as List;
      expect((figures[4] as Map)['move'], 'swing');
      record['figures'] = [
        for (final (i, f) in figures.indexed)
          {...(f as Map<String, Object?>), 'progression': i == 4},
      ];
      final dance = (parseDance(record) as Ok<Dance, Object>).value;
      expect(compile(dance), isA<Compiled>());
    });

    test('Indifferential Equations compiles', () async {
      final runs = await runCallersBoxPayload(indifferential(), label: '14176');
      expect(runs.single.outcome, DanceOutcome.compiled, reason: '$runs');
    });

    test('Valparaiso compiles', () async {
      final runs = await runCallersBoxPayload(valparaiso(), label: '15975');
      expect(runs.single.outcome, DanceOutcome.compiled, reason: '$runs');
    });
  });

  group('a couples trade on the diagonal carries both progressions of a '
      'Double dance (user-ruled 2026-12-05)', () {
    String record(
      String id,
      String name,
      String formation,
      String direction,
      List<(String, List<String>)> phrases,
    ) => jsonEncode({
      'ID': id,
      'Name': name,
      'Authors': ['Test'],
      'Permission': 'full',
      'FormationBase': formation,
      'FormationDetail': '',
      'Progression': 'Double',
      'Direction': direction,
      'Mixer?': '',
      'phrases': [
        for (final (name, lines) in phrases) {'name': name, 'figures': lines},
      ],
      'CallingNotes': <Object?>[],
    });

    /// Creme Fraiche (Caller's Box #16401, permission `full`), verbatim but
    /// for Authors.
    const cremeFraiche = [
      (
        'A1',
        [
          '(4) Balance ring',
          '(4) Petronella turn',
          '(4) Balance ring',
          '(4) Partner roll away (W roll R, M side-step L)',
        ],
      ),
      ('A2', ['(16) Hey (ML;NR;WL;PR;ML;NR;WL)']),
      ('B1', ['(4) Partner balance', '(12) Partner swing']),
      (
        'B2',
        [
          '(8) On left diagonal, right and left through with partner',
          '(6) Circle right 3/4 [with N3]',
          '(2) N3 neighbor roll away (M roll L, W side-step R)',
        ],
      ),
    ];

    /// Warren's Roadhouse Reel (Caller's Box #14561, permission `full`) with
    /// every neighbour after the slice renumbered N3, as Hudson suggested
    /// (2026-12-05): the record names them N2.
    const warrensRenumbered = [
      (
        'A1',
        [
          '(8) Double slice left:',
          '     (4) On left diagonal, go forward to N1',
          '     (4) On other diagonal, fall back to N2',
          '(8) Ladies chain to neighbor N3',
        ],
      ),
      ('A2', ['(16) Hey (WR;PL;MR;N3L;WR;PL;MR)']),
      ('B1', ['(4) N3 neighbor balance', '(12) N3 neighbor swing']),
      ('B2', ['(6) Circle left 3/4 [with N3]', '(10) Partner swing']),
    ];

    List<int?> assumedAt(DanceRun run) => [
      for (final w in run.warnings)
        if (w.kind == WarningKind.assumedProgression) w.opIndex,
    ];

    test('Creme Fraiche compiles, progressing on the diagonal right and '
        'left through', () async {
      final runs = await runCallersBoxPayload(
        record(
          '16401',
          'Creme Fraiche',
          'Duple Minor - Progressed improper',
          '',
          cremeFraiche,
        ),
        label: '16401',
      );
      expect(runs.single.outcome, DanceOutcome.compiled, reason: '$runs');
      expect(assumedAt(runs.single), [5]);
    });

    test('Warren\'s Roadhouse Reel, renumbered, compiles progressing on the '
        'slice alone', () async {
      final runs = await runCallersBoxPayload(
        record(
          '14561',
          'Warren\'s Roadhouse Reel',
          'Duple Minor - Becket',
          'CW',
          warrensRenumbered,
        ),
        label: '14561',
      );
      expect(runs.single.outcome, DanceOutcome.compiled, reason: '$runs');
      expect(assumedAt(runs.single), [0]);
    });

    Future<core.Dance> danceOf(String payload) async {
      final adapter = core.CallersBoxAdapter();
      final found = await adapter.discover(
        core.ImportRequest(payload: payload),
      );
      return danceAsDanced(adapter.parse(await adapter.fetch(found.single)));
    }

    test('Warren\'s Roadhouse Reel as recorded compiles only with its '
        'neighbours counted after the opening slice', () async {
      // Its neighbours after the slice are written N2, so counted from the
      // starting places every reading fails. The diagonal reading opens
      // with its progression, and compiles with each numbered neighbour one
      // grouping further on (fundamentals §10.18).
      final runs = await runCallersBoxPayload(
        record(
          '14561',
          'Warren\'s Roadhouse Reel',
          'Duple Minor - Becket',
          'CW',
          [
            (
              'A1',
              [
                '(8) Double slice left:',
                '     (4) On left diagonal, go forward to N1',
                '     (4) On other diagonal, fall back to N2',
                '(8) Ladies chain to neighbor N2',
              ],
            ),
            ('A2', ['(16) Hey (WR;PL;MR;N2L;WR;PL;MR)']),
            ('B1', ['(4) N2 neighbor balance', '(12) N2 neighbor swing']),
            ('B2', ['(6) Circle left 3/4 [with N2]', '(10) Partner swing']),
          ],
        ),
        label: '14561',
      );
      expect(runs.single.outcome, DanceOutcome.compiled, reason: '$runs');
      expect(assumedAt(runs.single), [0]);
      expect(
        runs.single.warnings.map((w) => w.kind),
        contains(WarningKind.neighboursCountedAfterOpening),
      );
    });

    test('a slice falling back straight is no diagonal trade', () async {
      final adapter = core.CallersBoxAdapter();
      final payload = record(
        '1',
        'Straight slice',
        'Duple Minor - Becket',
        'CW',
        [
          ('A1', ['(8) Slice left', '(8) Ladies chain to neighbor N2']),
          ('A2', ['(16) Hey (WR;PL;MR;N2L;WR;PL;MR)']),
          ('B1', ['(4) N2 neighbor balance', '(12) N2 neighbor swing']),
          ('B2', ['(6) Circle left 3/4 [with N2]', '(10) Partner swing']),
        ],
      );
      final found = await adapter.discover(
        core.ImportRequest(payload: payload),
      );
      final dance = danceAsDanced(
        adapter.parse(await adapter.fetch(found.single)),
      );
      expect(dancedFigures(dance)!.first.move, 'slice');
      expect(diagonalTradeProgressionIndex(dance), isNull);
    });

    test('needs a Double or Triple dance and exactly one trade', () async {
      final double = await danceOf(
        record(
          '16401',
          'Creme Fraiche',
          'Duple Minor - Improper',
          '',
          cremeFraiche,
        ),
      );
      expect(diagonalTradeProgressionIndex(double), 5);
      final single = await danceOf(
        jsonEncode({
          ...jsonDecode(
                record(
                  '16401',
                  'Creme Fraiche',
                  'Duple Minor - Improper',
                  '',
                  cremeFraiche,
                ),
              )
              as Map<String, Object?>,
          'Progression': 'Single',
        }),
      );
      expect(diagonalTradeProgressionIndex(single), isNull);
      Future<core.Dance> asProgression(String progression) => danceOf(
        jsonEncode({
          ...jsonDecode(
                record(
                  '16401',
                  'Creme Fraiche',
                  'Duple Minor - Improper',
                  '',
                  cremeFraiche,
                ),
              )
              as Map<String, Object?>,
          'Progression': progression,
        }),
      );
      // A Triple's trade is two of its three (fundamentals §10.16).
      expect(diagonalTradeProgressionIndex(await asProgression('Triple')), 5);
      expect(
        diagonalTradeProgressionIndex(await asProgression('Quadruple')),
        isNull,
      );
      // A second diagonal trade later in the dance.
      final twoTrades = await danceOf(
        record('16401', 'Creme Fraiche', 'Duple Minor - Improper', '', [
          ...cremeFraiche,
          (
            '2A1',
            ['(8) On right diagonal, right and left through with partner'],
          ),
        ]),
      );
      expect(diagonalTradeProgressionIndex(twoTrades), isNull);
    });

    test('a diagonal pass through is a couples trade on the diagonal: '
        'Going Out to Denver', () async {
      // Hudson (2026-12-09): "Couples B and C are next neighbors in this
      // case (since it's a CCW becket) and are on each others left
      // diagonal, so this diagonal pass through is valid."
      final payload = record(
        '4985',
        'Going Out to Denver',
        'Duple Minor - Becket',
        'CCW',
        [
          (
            'A1',
            [
              '(4) Partner roll away (W roll L, M side-step R)',
              '(4) Pass through across (NR); turn alone',
              '(4) Partner roll away (W roll L, M side-step R)',
              '(4) Pass through across (NR); turn alone',
            ],
          ),
          ('A2', ['(6) Circle left 3/4', '(10) Neighbor swing']),
          ('B1', ['(8) Men allemande left 1 & 1/2', '(8) Partner swing']),
          (
            'B2',
            [
              '(8) Circle left 1',
              '(8) On left diagonal, modified right and left through '
                  'with partner:',
              '     (4) On left diagonal, pass through (N2R)',
              '     (4) Partner California twirl',
            ],
          ),
        ],
      );
      final dance = await danceOf(payload);
      final at = diagonalTradeProgressionIndex(dance);
      expect(at, isNotNull);
      expect(dancedFigures(dance)![at!].move, 'pass_through');
      final runs = await runCallersBoxPayload(payload, label: '4985');
      expect(runs.single.outcome, DanceOutcome.compiled);
    });
  });

  group('the end robin joins the centre wave at a change-over', () {
    /// A Becket CW Caller's Box payload from its figure lines.
    String payload(String id, String progression, List<List<String>> phrases) =>
        jsonEncode({
          'ID': id,
          'Name': 'Caller\'s Box #$id',
          'Authors': ['Test'],
          'Permission': 'full',
          'FormationBase': 'Duple Minor - Becket',
          'FormationDetail': '',
          'Progression': progression,
          'Direction': 'CW',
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

    /// One Fish, Two Fish, Right and Left Through Fish (Caller's Box #14938,
    /// permission `full`), verbatim.
    String oneFish() => payload('14938', 'Double', [
      ['(8) Circle left 3/4', '(4) Balance ring', '(4) Pass the ocean'],
      [
        '(4) Balance wave of four (NR,ML)',
        '(2) Walk forward to N2',
        '(10) N2 neighbor swing',
      ],
      [
        '(8) Right and left through with neighbor N2',
        '(4) N2 women allemande right 3/4 || Men shift left',
        '(4) N3 women allemande left 3/4',
      ],
      ['(4) Partner balance', '(12) Partner swing'],
    ]);

    test(
      'One Fish, Two Fish, Right and Left Through Fish compiles, '
      'progressing on the walk forward and the women\'s N2 allemande',
      () async {
        // Caller's Box #14938, permission `full`, verbatim. Hudson's
        // positioning-sheet answers (2026-12-05): the robin of the couple out
        // at each end joins the robins' wave in "N2 women allemande right 3/4
        // || Men shift left" and dances the N3 allemande with the robin who
        // stood at that end of it (§10.2.4).
        final runs = await runCallersBoxPayload(oneFish(), label: '14938');
        expect(runs.single.outcome, DanceOutcome.compiled, reason: '$runs');
        expect(runs.single.assumedProgressionAt, 4);
        expect(
          runs.single.warnings.map((w) => w.detail),
          contains(
            contains('figure 8 (meanwhile) was assumed to be progression 2'),
          ),
        );
      },
    );

    test('the larks shift beside the wave, never into the end rows', () async {
      // Hudson's positions after "N2 women allemande right 3/4 || Men shift
      // left" (2026-12-05): the end robins join the robins' wave, and the
      // larks beside the couples waiting out (L-D at the top, L-E at the
      // bottom) stay in their rows rather than taking the cells they left.
      final adapter = core.CallersBoxAdapter();
      final found = await adapter.discover(
        core.ImportRequest(payload: oneFish()),
      );
      final draft = adapter.parse(await adapter.fetch(found.single));
      final bridged = bridgeCoreDance(
        danceAsDanced(draft),
        useNextNeighborsFallback: true,
      );
      final dance = (parseDance(bridged.record) as Ok<Dance, Object>).value;
      expect(dance.figures[7].operation, isA<Meanwhile>());
      var state = dance.instantiate();
      final fold = FigureFold();
      for (var i = 0; i <= 7; i++) {
        state = fold.step(dance.figures[i], state, index: i).valueOrNull!;
      }
      Position at(Role role, int couple) =>
          state.stateOf(DancerId(couple, role)).position;
      // Couples: A=0, B=1, D=3, E=4, G=6.
      expect(at(Role.robin, 1), const Position(0, 2), reason: 'R-B joined');
      expect(at(Role.robin, 6), const Position(7, 2), reason: 'R-G joined');
      expect(at(Role.lark, 3), const Position(1, 0), reason: 'L-D stayed');
      expect(at(Role.lark, 4), const Position(6, 4), reason: 'L-E stayed');
    });

    test('an unflagged role allemande leaves the end dancer out: Cut to the '
        'Jack (for Annie) still compiles', () async {
      // Caller's Box #19839, permission `full`, verbatim. The larks' 1¼ in
      // the meanwhile is no change-over, so the lark out at the top stays
      // out of their wave; joining it, he never left the centre.
      final runs = await runCallersBoxPayload(
        payload('19839', 'Single', [
          [
            '(8) Slice left',
            '(8) Men allemande left 1 & 1/4 || Women orbit clockwise 1/2',
          ],
          [
            '(4) Men balance long wave in center',
            '(4) Partner pass left',
            '(8) Women allemande right 1 & 1/2',
          ],
          ['(4) Neighbor balance', '(12) Neighbor swing'],
          ['(2) Circle left 1/4', '(14) Partner swing'],
        ]),
        label: '19839',
      );
      expect(runs.single.outcome, DanceOutcome.compiled, reason: '$runs');
    });
  });

  group('a refusal further on is retried from an earlier short wave '
      '(Hudson\'s note, 2026-12-05)', () {
    /// Missing Duck (Caller's Box #2754, permission `full`).
    String missingDuck() => jsonEncode({
      'ID': '2754',
      'Name': 'Missing Duck',
      'Permission': 'full',
      'FormationBase': 'Duple Minor - Becket',
      'FormationDetail': '',
      'Progression': 'Single',
      'Direction': '',
      'Mixer?': '',
      'phrases': [
        {
          'name': 'A1',
          'figures': [
            '(6) Circle left 3/4',
            '(3) Pass through along (NR)',
            '(3) Women allemande left 1/2',
            '(4) Partner allemande right 3/4',
          ],
        },
        {
          'name': 'A2',
          'figures': [
            '(4) Balance long wave (PR, women face in)',
            '(4) Slide right (past P)',
            '(4) Balance long wave (PL, women face in)',
            '(4) Slide left (past P)',
          ],
        },
        {
          'name': 'B1',
          'figures': ['(16) Hey (WL;N2R;ML;PR;WL;N2R;ML)'],
        },
        {
          'name': 'B2',
          'figures': ['(4) Partner balance', '(12) Partner swing'],
        },
      ],
      'CallingNotes': <Object?>[],
    });

    test(
      'Missing Duck compiles from the women\'s allemande 1/2 short wave',
      () async {
        // The women's allemande 1/2 must leave them as the centre of a short
        // wave; settled to the side lines, the slide two figures later puts
        // two dancers in one cell.
        final runs = await runCallersBoxPayload(missingDuck(), label: '2754');
        expect(runs.single.outcome, DanceOutcome.compiled, reason: '$runs');
        // Read from the women's allemande 1/2 (index 2), so warned at
        // index 3.
        expect(
          [
            for (final w in runs.single.warnings)
              if (w.kind == WarningKind.allemandeWaveRetry) w.opIndex,
          ],
          [3],
        );
      },
    );
  });

  group('a courtesy turn ends facing in, the lark on the left '
      '(user-ruled 2026-12-05)', () {
    /// The Quilting Frolic (Caller's Box #1546, permission `full`).
    String quiltingFrolic() => jsonEncode({
      'ID': '1546',
      'Name': 'The Quilting Frolic',
      'Permission': 'full',
      'FormationBase': 'Duple Minor - Improper',
      'FormationDetail': '',
      'Progression': 'Single',
      'Direction': '',
      'Mixer?': '',
      'phrases': [
        {
          'name': 'A1',
          'figures': ['(8) Neighbor do-si-do', '(8) Neighbor swing'],
        },
        {
          'name': 'A2',
          'figures': ['(4) Women pass right', '(12) Partner swing'],
        },
        {
          'name': 'B1',
          'figures': [
            '(8) Modified ladies chain to partner:',
            '     (4) Women allemande right 1',
            '     (4) Partner courtesy turn',
            '(8) Partner promenade across',
          ],
        },
        {
          'name': 'B2',
          'figures': ['(6) Circle right 3/4', '(10) Neighbor seesaw 1 & 1/2'],
        },
      ],
      'CallingNotes': <Object?>[],
    });

    test('The Quilting Frolic compiles', () async {
      final runs = await runCallersBoxPayload(quiltingFrolic(), label: '1546');
      expect(runs.single.outcome, DanceOutcome.compiled, reason: '$runs');
    });
  });

  group('an end pair trades before an earlier figure where it stood out '
      '(Hudson\'s note, 2026-12-05)', () {
    /// The Baby Jo (Caller's Box #18736, permission `full`).
    String babyJo() => jsonEncode({
      'ID': '18736',
      'Name': 'The Baby Jo',
      'Permission': 'full',
      'FormationBase': 'Duple Minor - Becket',
      'FormationDetail': '',
      'Progression': 'Single',
      'Direction': 'CCW',
      'Mixer?': '',
      'phrases': [
        {
          'name': 'A1',
          'figures': ['(8) Men allemande left 1 & 1/2', '(8) Neighbor swing'],
        },
        {
          'name': 'A2',
          'figures': [
            '(8) Ladies chain to partner',
            '(8) Shadow allemande right 1 & 1/2',
          ],
        },
        {
          'name': 'B1',
          'figures': [
            '(6) Shadow promenade across',
            '(2) Shift right',
            '(8) Circle right 1 [with N2, shadow]; turn alone',
          ],
        },
        {
          'name': 'B2',
          'figures': ['(8) Partner right shoulder round', '(8) Partner swing'],
        },
      ],
      'CallingNotes': <Object?>[],
    });

    /// Wave Goodby to Winter (Caller's Box #7280, permission `full`).
    String waveGoodby() => jsonEncode({
      'ID': '7280',
      'Name': 'Wave Goodby to Winter',
      'Permission': 'full',
      'FormationBase': 'Duple Minor - Improper',
      'FormationDetail': 'Wave of four (NR,WL)',
      'Progression': 'Single',
      'Direction': '',
      'Mixer?': '',
      'phrases': [
        {
          'name': 'A1',
          'figures': [
            '(4) Balance wave of four (NR,WL)',
            '(4) Walk forward; form wave of four with N2',
            '(4) Balance wave of four (N2R,WL)',
            '(2) N2 neighbor allemande right 1/2',
            '(2) Men allemande left 1/2',
          ],
        },
        {
          'name': 'A2',
          'figures': ['(8) Partner right shoulder round', '(8) Partner swing'],
        },
        {
          'name': 'B1',
          'figures': [
            '(8) Women allemande right 1 & 1/2',
            '(8) N2 neighbor swing',
          ],
        },
        {
          'name': 'B2',
          'figures': [
            '(8) Circle left 1 [with N2]',
            '(4) Balance ring [with N2]',
            '(4) Pass the ocean',
          ],
        },
      ],
      'CallingNotes': <Object?>[],
    });

    test('the trade is the last resort: Wave Goodby to Winter keeps its '
        'N2 placement, with no trade', () async {
      // Made with the other retries, the trade let the last-figure
      // placement compile first, ahead of the walk to the next neighbours.
      final runs = await runCallersBoxPayload(waveGoodby(), label: '7280');
      expect(runs.single.outcome, DanceOutcome.compiled, reason: '$runs');
      final warnings = runs.single.warnings;
      expect(
        [
          for (final w in warnings)
            if (w.kind == WarningKind.assumedProgression) w.opIndex,
        ],
        [1],
      );
      expect(
        warnings.where((w) => w.kind == WarningKind.endEffectSwap),
        isEmpty,
      );
    });

    test('The Baby Jo compiles once the end pairs trade before the '
        'shadow promenade', () async {
      // The end pairs stand out of the shadow allemande 1 & 1/2; a later
      // figure refuses without naming them, so only a trade read in before
      // an earlier figure, where they stood out, gets the dance home.
      final runs = await runCallersBoxPayload(babyJo(), label: '18736');
      expect(runs.single.outcome, DanceOutcome.compiled, reason: '$runs');
      expect(
        [
          for (final w in runs.single.warnings)
            if (w.kind == WarningKind.endEffectSwap) w.opIndex,
        ],
        [4, 4],
      );
    });
  });

  group('a diagonal half hey dances as the diagonal right and left through '
      '(user-ruled 2026-12-05)', () {
    /// Spring Romance (Caller's Box #2386, permission `full`).
    String springRomance() => jsonEncode({
      'ID': '2386',
      'Name': 'Spring Romance',
      'Permission': 'full',
      'FormationBase': 'Duple Minor - Becket',
      'FormationDetail': '',
      'Progression': 'Double',
      'Direction': 'CW',
      'Mixer?': '',
      'phrases': [
        {
          'name': 'A1',
          'figures': ['(6) Circle left 3/4', '(10) Neighbor swing'],
        },
        {
          'name': 'A2',
          'figures': [
            '(8) In long lines, go forward and back',
            '(8) Ladies chain to partner',
          ],
        },
        {
          'name': 'B1',
          'figures': [
            '(8) On left diagonal, hey 1/2 (WR;N2L;MR;PL)',
            '(8) Hey 1/2 (WR;N3L;MR)',
          ],
        },
        {
          'name': 'B2',
          'figures': ['(8) Partner right shoulder round', '(8) Partner swing'],
        },
      ],
      'CallingNotes': <Object?>[],
    });

    test(
      'Spring Romance compiles, both progressions on the diagonal hey',
      () async {
        final runs = await runCallersBoxPayload(springRomance(), label: '2386');
        expect(runs.single.outcome, DanceOutcome.compiled, reason: '$runs');
        expect(
          [
            for (final w in runs.single.warnings)
              if (w.kind == WarningKind.assumedProgression) w.opIndex,
          ],
          [4],
        );
      },
    );
  });

  group('a diagonal chain\'s turners stay where they stand '
      '(Hudson\'s grids for Temporal Insanity, 2026-12-09)', () {
    /// Temporal Insanity (Caller's Box #1101, permission `full`), verbatim.
    String temporalInsanity() => jsonEncode({
      'ID': '1101',
      'Name': 'Temporal Insanity',
      'Authors': ['Ted Hodapp'],
      'Permission': 'full',
      'FormationBase': 'Duple Minor - Becket',
      'FormationDetail': '',
      'Progression': 'Single',
      'Direction': 'CW',
      'Mixer?': '',
      'phrases': [
        {
          'name': 'A1',
          'figures': [
            '(4) Circle left 1/2',
            '(2) Pass through along (PR)',
            '(10) Shadow swing',
          ],
        },
        {
          'name': 'A2',
          'figures': [
            '(8) On right diagonal, ladies chain to neighbor N2',
            '(8) Right and left through with neighbor N2',
          ],
        },
        {
          'name': 'B1',
          'figures': ['(16) Hey (WR;PL;MR;N2L;WR;PL;MR;N2L)'],
        },
        {
          'name': 'B2',
          'figures': ['(2) Hey 1/8 (WR)', '(14) Partner swing'],
        },
      ],
      'CallingNotes': <Object?>[],
    });

    test('Temporal Insanity compiles', () async {
      final runs = await runCallersBoxPayload(
        temporalInsanity(),
        label: '1101',
      );
      expect(runs.single.outcome, DanceOutcome.compiled, reason: '$runs');
    });

    test(
      'after the chain the larks have not moved, each robin stands '
      'beside the lark who turned her, and the end robins cross over',
      () async {
        // Hudson's grid after "On right diagonal, ladies chain to neighbor N2":
        // the robins pull by on the diagonal and end beside the lark who
        // turns them, a row outside the hands four they chained in; the robin
        // at each end with nobody on her diagonal crosses to the cell left
        // free on the other line, so B and G stand at the ends as couples.
        final adapter = core.CallersBoxAdapter();
        final found = await adapter.discover(
          core.ImportRequest(payload: temporalInsanity()),
        );
        final draft = adapter.parse(await adapter.fetch(found.single));
        final bridged = bridgeCoreDance(danceAsDanced(draft));
        final dance = (parseDance(bridged.record) as Ok<Dance, Object>).value;
        expect(dance.figures[3].operation, isA<Chain>());
        var state = dance.instantiate();
        final fold = FigureFold();
        for (var i = 0; i < 3; i++) {
          state = fold.step(dance.figures[i], state, index: i).valueOrNull!;
        }
        final larkBefore = state.stateOf(const DancerId(0, Role.lark)).position;
        state = fold.step(dance.figures[3], state, index: 3).valueOrNull!;
        Position at(Role role, int couple) =>
            state.stateOf(DancerId(couple, role)).position;
        // Couples: A=0, B=1, D=3, G=6, H=7.
        expect(at(Role.lark, 0), larkBefore, reason: 'L-A turned in place');
        expect(at(Role.lark, 0), const Position(1, 0));
        expect(at(Role.robin, 0), const Position(1, 4), reason: 'R-A by L-D');
        expect(at(Role.lark, 3), const Position(2, 4));
        expect(at(Role.robin, 3), const Position(2, 0), reason: 'R-D by L-A');
        expect(at(Role.robin, 1), const Position(0, 0), reason: 'R-B crossed');
        expect(at(Role.lark, 1), const Position(0, 4));
        expect(at(Role.robin, 6), const Position(7, 4), reason: 'R-G crossed');
        expect(at(Role.lark, 6), const Position(7, 0));
        expect(at(Role.robin, 7), const Position(6, 0), reason: 'R-H by L-E');
        for (final couple in [1, 6]) {
          for (final role in Role.values) {
            expect(
              state.stateOf(DancerId(couple, role)).waitingOut,
              isTrue,
              reason: 'couple $couple waits out at its end',
            );
          }
        }
      },
    );
  });
}
