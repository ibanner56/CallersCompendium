import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';
import 'package:compendium_core/testing.dart';

void main() {
  group('PhraseStructure.parse', () {
    test('empty string is the standard 4x16 structure', () {
      final s = PhraseStructure.parse('');
      expect(s, same(PhraseStructure.standard));
      expect(s.phraseCount, 4);
      expect(s.beatsPerPhrase, 16);
      expect(s.totalBeats, 64);
      expect(s.labels, ['A1', 'A2', 'B1', 'B2']);
    });

    test('standard structure remains a compile-time constant', () {
      const structure = PhraseStructure.standard;
      expect(structure, same(PhraseStructure.standard));
    });

    test('whitespace-only string is standard too', () {
      expect(PhraseStructure.parse('  '), PhraseStructure.standard);
    });

    test('explicit 4*8*2 equals the standard structure', () {
      expect(PhraseStructure.parse('4*8*2'), PhraseStructure.standard);
    });

    test('parses TCB convention for a 48-bar dance', () {
      final s = PhraseStructure.parse('6*8*2');
      expect(s.phraseCount, 6);
      expect(s.beatsPerPhrase, 16);
      expect(s.totalBeats, 96);
      expect(s.labels, ['A1', 'A2', 'B1', 'B2', 'C1', 'C2']);
    });

    test('preserves the existing 4*4*3 representation', () {
      final s = PhraseStructure.parse('4*4*3');
      expect(s.phraseCount, 4);
      expect(s.beatsPerPhrase, 12);
      expect(s.totalBeats, 48);
      expect(s.labels, ['A1', 'A2', 'B1', 'B2']);
    });

    test('parses ordered components with uneven phrase lengths', () {
      final s = PhraseStructure.parse('3*8*2 + 1*4*2');

      expect(s.phraseCount, 4);
      expect(s.beatsPerPhrase, isNull);
      expect(s.totalBeats, 56);
      expect(s.labels, ['A1', 'A2', 'B1', 'B2']);
      expect(s.labelAtBeat(0), 'A1');
      expect(s.labelAtBeat(16), 'A2');
      expect(s.labelAtBeat(32), 'B1');
      expect(s.labelAtBeat(44), 'B1');
      expect(s.labelAtBeat(48), 'B2');
      expect(s.labelAtBeat(55), 'B2');
      expect(s.labelAtBeat(56), 'A1');
    });

    test(
      'odd phrase counts label the trailing phrase with the next letter',
      () {
        expect(PhraseStructure.parse('3*8*2').labels, ['A1', 'A2', 'B1']);
      },
    );

    test('rejects malformed input', () {
      for (final bad in [
        '4*8',
        '4*8*2*1',
        'abc',
        '4*x*2',
        '0*8*2',
        '-4*8*2',
        '3*8*2 +',
        '+ 3*8*2',
        '3*8*2 + + 1*4*2',
        '3*8*2 + 1*4',
        '3*8*2 + 1 *4*2',
      ]) {
        expect(
          () => PhraseStructure.parse(bad),
          throwsFormatException,
          reason: bad,
        );
      }
    });

    test('rejects counts past the structural bounds (audit finding 12)', () {
      for (final bad in [
        // The audit repro: 100M labels were allocated per figure.
        '100000000*1*1',
        '1001*1*1',
        '1*1001*1',
        '1*1*1001',
        // Every component is within its own bound; the totals are not.
        '600*1*1 + 401*1*1',
        '1000*1000*2',
        // 65 components, each valid.
        List.filled(65, '1*1*1').join(' + '),
        // Wraps an int64 product to a non-positive total if unchecked.
        '3037000500*3037000500*1',
        '2*4611686018427387904*1',
      ]) {
        expect(
          () => PhraseStructure.parse(bad),
          throwsFormatException,
          reason: bad,
        );
      }
    });

    test('accepts the largest in-bounds structures', () {
      expect(PhraseStructure.parse('1000*1*1').phraseCount, 1000);
      expect(PhraseStructure.parse('1*1000*1000').totalBeats, 1000000);
      expect(
        PhraseStructure.parse(List.filled(64, '1*1*1').join(' + ')).phraseCount,
        64,
      );
    });

    test('labelAtBeat agrees with labels at every phrase start', () {
      // Equivalence guard for computing a label without building `labels`.
      // (The allocation itself is not observable at the bounded size, so this
      // guards the refactor's result, not its cost.)
      final s = PhraseStructure.parse('3*8*2 + 1*4*2 + 5*2*1');
      final labels = s.labels;
      var beat = 0;
      var index = 0;
      for (final c in s.components) {
        for (var i = 0; i < c.phraseCount; i++) {
          expect(s.labelAtBeat(beat), labels[index], reason: 'beat $beat');
          beat += c.beatsPerPhrase;
          index++;
        }
      }
    });

    test('round-trips its raw representation', () {
      expect(PhraseStructure.parse('6*8*2').raw, '6*8*2');
      expect(PhraseStructure.parse('3*8*2 + 1*4*2').raw, '3*8*2 + 1*4*2');
      expect(PhraseStructure.standard.raw, '');
    });
  });

  group('named phrases (English dances)', () {
    test('A, B and C played once each are labeled A, B, C', () {
      final s = PhraseStructure.parse('A:1*4*2 + B:1*4*2 + C:1*8*2');
      expect(s.isNamed, isTrue);
      expect(s.labels, ['A', 'B', 'C']);
      expect(s.totalBeats, 32);
      expect(s.labelAtBeat(0), 'A');
      expect(s.labelAtBeat(8), 'B');
      expect(s.labelAtBeat(16), 'C');
      expect(s.labelAtBeat(31), 'C');
      expect(s.labelAtBeat(32), 'A');
    });

    test('a phrase played twice is labeled A1 and A2', () {
      final s = PhraseStructure.parse('A:2*4*2 + B:1*8*2');
      expect(s.labels, ['A1', 'A2', 'B']);
      expect(s.labelAtBeat(8), 'A2');
      expect(s.labelAtBeat(16), 'B');
      expect(s.isPhraseBoundary(16), isTrue);
      expect(s.isPhraseBoundary(20), isFalse);
    });

    test('a named phrase keeps its own meter', () {
      final s = PhraseStructure.parse('A:2*8*3 + B:2*8*2');
      expect(s.labels, ['A1', 'A2', 'B1', 'B2']);
      expect(s.labelAtBeat(48), 'B1');
      expect(s.componentAtBeat(48).beatsPerBar, 2);
    });

    test('a caller may name the phrases in any order', () {
      expect(PhraseStructure.parse('B:1*8*2 + A:2*4*2').labels, [
        'B',
        'A1',
        'A2',
      ]);
    });

    test('named and plain phrases differ, and a name is part of equality', () {
      final named = PhraseStructure.parse('A:2*8*2 + B:2*8*2');
      expect(named.labels, ['A1', 'A2', 'B1', 'B2']);
      expect(named, isNot(PhraseStructure.parse('2*8*2 + 2*8*2')));
      expect(named, isNot(PhraseStructure.parse('B:2*8*2 + A:2*8*2')));
      expect(named, PhraseStructure.parse('A:2*8*2 + B:2*8*2'));
      expect(PhraseStructure.standard.isNamed, isFalse);
      expect(PhraseStructure.standard.namedPhrases, isNull);
    });

    test('round-trips through named phrases', () {
      final s = PhraseStructure.named(const [
        NamedPhrase(name: 'A', plays: 2, bars: 4, beatsPerBar: 3),
        NamedPhrase(name: 'B', plays: 1, bars: 8, beatsPerBar: 3),
      ]);
      expect(s.raw, 'A:2*4*3 + B:1*8*3');
      expect(PhraseStructure.parse(s.raw).namedPhrases, s.namedPhrases);
      expect(s.namedPhrases!.first.plays, 2);
    });

    test('a figure is labeled by the named phrase it starts in', () {
      final s = PhraseStructure.parse('A:1*4*2 + B:1*4*2 + C:1*8*2');
      final sections = deriveSections([
        for (var i = 0; i < 4; i++)
          Figure(move: 'ecd_circle', params: const {'beats': 8}),
      ], s);
      expect(sections.map((f) => f.label), ['A', 'B', 'C', 'C']);
    });

    test('refuses names it does not allow', () {
      for (final raw in [
        'A:1*8*2 + 1*8*2', // some named, some not
        'A:1*8*2 + A:1*8*2', // a name used twice
        'A:3*8*2', // played three times
        'D:1*8*2', // only A, B and C
        'a:1*8*2', // upper case only
        'A:0*8*2',
        'A:1*8',
      ]) {
        expect(
          () => PhraseStructure.parse(raw),
          throwsFormatException,
          reason: raw,
        );
        expect(PhraseStructure.parseOrStandard(raw), PhraseStructure.standard);
      }
    });
  });

  group('labelAtBeat', () {
    final std = PhraseStructure.standard;

    test('maps beats to phrases', () {
      expect(std.labelAtBeat(0), 'A1');
      expect(std.labelAtBeat(15), 'A1');
      expect(std.labelAtBeat(16), 'A2');
      expect(std.labelAtBeat(32), 'B1');
      expect(std.labelAtBeat(63), 'B2');
    });

    test('wraps past the end (dance repeats to the tune)', () {
      expect(std.labelAtBeat(64), 'A1');
      expect(std.labelAtBeat(80), 'A2');
    });

    test('rejects negative beats', () {
      expect(() => std.labelAtBeat(-1), throwsArgumentError);
    });
  });

  group('deriveSections', () {
    Figure fig(int beats) =>
        testFigure(move: 'swing', params: {'beats': beats});

    test('assigns start beats and labels cumulatively', () {
      final sections = deriveSections([
        fig(8),
        fig(8),
        fig(16),
        fig(16),
        fig(16),
      ], PhraseStructure.standard);
      expect(sections.map((s) => s.startBeat), [0, 8, 16, 32, 48]);
      expect(sections.map((s) => s.label), ['A1', 'A1', 'A2', 'B1', 'B2']);
      expect(sections.map((s) => s.index), [0, 1, 2, 3, 4]);
    });

    test('figure spanning a boundary is labeled by its start phrase', () {
      final sections = deriveSections([
        fig(12),
        fig(8),
      ], PhraseStructure.standard);
      expect(sections[1].label, 'A1'); // starts at beat 12, spans into A2
    });

    test('uses each composite component boundary for source labels', () {
      final sections = deriveSections([
        fig(16),
        fig(16),
        fig(16),
        fig(8),
      ], PhraseStructure.parse('3*8*2 + 1*4*2'));

      expect(sections.map((s) => s.startBeat), [0, 16, 32, 48]);
      expect(sections.map((s) => s.label), ['A1', 'A2', 'B1', 'B2']);
    });

    group('with checkPhraseFill (ADR-007 §5.3)', () {
      List<ValidationIssue> crossings(List<Figure> figures, [String? raw]) {
        final issues = <ValidationIssue>[];
        deriveSections(
          figures,
          raw == null ? PhraseStructure.standard : PhraseStructure.parse(raw),
          issues: issues,
          checkPhraseFill: true,
        );
        return [
          for (final issue in issues)
            if (issue.code == figureCrossesPhraseCode) issue,
        ];
      }

      test('a figure that ends on a phrase line fills it', () {
        expect(crossings([fig(8), fig(8), fig(16), fig(16), fig(16)]), isEmpty);
      });

      test('a figure from one phrase line to another fills every phrase it '
          'takes', () {
        expect(crossings([fig(32), fig(32)]), isEmpty);
        expect(crossings([fig(16), fig(48)]), isEmpty);
        // Starting off a phrase line, it is flagged where it crosses.
        expect(crossings([fig(8), fig(32), fig(24)]).map((i) => i.data), [
          {'position': 2, 'label': 'A1'},
          {'position': 3, 'label': 'B1'},
        ]);
      });

      test('a figure that runs past a phrase is flagged once, at the first '
          'phrase it crosses', () {
        final issues = crossings([fig(12), fig(8), fig(44)]);
        expect(issues.map((i) => i.data), [
          {'position': 2, 'label': 'A1'},
          {'position': 3, 'label': 'A2'},
        ]);
        expect(issues.first.severity, ValidationSeverity.warning);
      });

      test('a heading, a comment or a diagram takes no number', () {
        final issues = crossings([
          figureLineOf(FigureLineKind.heading, text: 'Part 1'),
          fig(12),
          figureLineOf(FigureLineKind.comment, text: 'All home'),
          figureLineOf(FigureLineKind.diagram, drawing: 'x'),
          fig(8),
          fig(44),
        ]);
        expect(issues.map((i) => i.data), [
          {'position': 2, 'label': 'A1'},
          {'position': 3, 'label': 'A2'},
        ]);
      });

      test('follows a structure of other phrase lengths', () {
        expect(crossings([fig(8), fig(8)], '4*4*2'), isEmpty);
        expect(crossings([fig(4), fig(8)], '4*4*2').single.data, {
          'position': 2,
          'label': 'A1',
        });
      });

      test('is off unless asked for', () {
        final issues = <ValidationIssue>[];
        deriveSections(
          [fig(12), fig(8), fig(44)],
          PhraseStructure.standard,
          issues: issues,
        );
        expect(issues, isEmpty);
      });
    });

    test('exact fit produces no issues', () {
      final issues = <ValidationIssue>[];
      deriveSections(
        [fig(32), fig(32)],
        PhraseStructure.standard,
        issues: issues,
      );
      expect(issues, isEmpty);
    });

    test('overflow is a warning, never an error', () {
      final issues = <ValidationIssue>[];
      deriveSections(
        [fig(32), fig(40)],
        PhraseStructure.standard,
        issues: issues,
      );
      expect(issues, hasLength(1));
      expect(issues.single.severity, ValidationSeverity.warning);
      expect(issues.single.code, 'phrase_overflow');
    });

    test('underflow is a warning', () {
      final issues = <ValidationIssue>[];
      deriveSections([fig(32)], PhraseStructure.standard, issues: issues);
      expect(issues.single.code, 'phrase_underflow');
    });

    test('empty figure list yields no sections and no issues', () {
      final issues = <ValidationIssue>[];
      expect(
        deriveSections([], PhraseStructure.standard, issues: issues),
        isEmpty,
      );
      expect(issues, isEmpty);
    });

    // Zero-beat figure tie-break: a 0-beat figure at a phrase boundary belongs
    // to the phrase that just ended, not the one that follows.

    test('trailing 0-beat figure belongs to B2, not a spurious A1', () {
      // Reported case: dance totals 64 beats, trailing form-waves gets beats=0.
      // Before fix: start=64 wraps to A1 via % totalBeats.
      final sections = deriveSections([
        fig(16),
        fig(16),
        fig(16),
        fig(16),
        fig(0),
      ], PhraseStructure.standard);
      expect(sections.last.label, 'B2');
      expect(sections.map((s) => s.label).toList(), [
        'A1',
        'A2',
        'B1',
        'B2',
        'B2',
      ]);
    });

    test('0-beat figure at interior boundary belongs to the ending phrase', () {
      // Interior case: 0-beat figure at start=16 (A1/A2 boundary).
      // Before fix: start=16 resolves to A2 — belongs with A1.
      final sections = deriveSections([
        fig(16),
        fig(0),
        fig(16),
        fig(16),
        fig(16),
      ], PhraseStructure.standard);
      expect(sections[1].label, 'A1'); // not A2
    });

    test('0-beat figure at beat 0 stays in A1', () {
      // Beat-0 exception: no preceding phrase exists, must not wrap backward.
      final sections = deriveSections([
        fig(0),
        fig(64),
      ], PhraseStructure.standard);
      expect(sections.first.label, 'A1');
    });

    test(
      'non-zero figure spanning a boundary is still labeled by start phrase',
      () {
        // Regression guard: the forward "starts in" rule must hold for beats > 0.
        // This test must pass both before and after the fix.
        final sections = deriveSections([
          fig(12),
          fig(8),
        ], PhraseStructure.standard);
        expect(sections[1].label, 'A1'); // starts at beat 12, still inside A1
      },
    );
  });
}
