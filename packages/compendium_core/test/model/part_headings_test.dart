import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:test/test.dart';

import '../figure_lines_support.dart';

/// The headings of a dance's parts, shown one way (ADR-014 §3.2).
void main() {
  final step = testFigure(move: 'circle', params: const {'beats': 8});

  List<String> shown(List<Figure> figures) => [
    for (final figure in withNumberedPartHeadings(figures))
      if (!figure.isStep) figure.lineText,
  ];

  /// What headings of [words] read as, each with a step under it.
  List<String> parts(List<String> words) => shown([
    for (final text in words) ...[headingLine(text), step],
  ]);

  group('a numbered heading', () {
    test('is read however it is written', () {
      const written = {
        1: ['Part 1', 'Figure One', 'First Figure', 'the 1st part', 'I', '1.'],
        // As a Markdown file has it bold.
        5: ['**Fifth Figure**', '__Part 5__', '***V***', '**Part 5**:', '5)'],
        2: [
          'PART II',
          'Fig. 2',
          'Fig.2',
          'fig 2:',
          'Second figure:',
          '2nd Part',
          'II.',
        ],
        3: ['Part iii', 'The third part', '3rd Section', 'Section Three', '3'],
        4: ['Part IV', '*Part 4*', 'Fourth  Part', '4th fig.', '_IV_'],
        8: ['Figure 8', 'Eighth figure', 'VIII'],
        11: ['11th figure', 'Part eleven', 'XI'],
        12: ['Twelfth part', '12th figure', 'Part XII'],
        21: ['21st figure', 'Part 21'],
      };
      for (final MapEntry(key: number, value: headings) in written.entries) {
        for (final heading in headings) {
          expect(partHeadingNumber(heading), number, reason: heading);
        }
      }
    });

    test('is one that says nothing else', () {
      for (final text in [
        '',
        'Chorus',
        'Introduction',
        'Part',
        'Part 0',
        'Part 2: slower',
        'Part 2 and 3',
        'Parts 1 and 2',
        'Part 1a',
        'Part 2\nslower',
        'Second time',
        'A2',
        '2x',
        'i',
        'v.',
        'IIII',
        'Partie 2',
        '2st Part',
        '11st Part',
        '0th part',
        'Figure 123',
        'Halfway to Part 2',
        // A star with no other is the author's, for a footnote.
        'First Figure*',
        'First Figure**',
        'First',
        'First:',
        'Part A',
        'II slower',
        '1*2',
        'Part 2: ${'slower ' * 20}',
        'Part 2${' ' * 80}slower',
      ]) {
        expect(partHeadingNumber(text), isNull, reason: text);
      }
    });
  });

  group('a dance', () {
    test('has them one way, however they were mixed', () {
      expect(parts(['First Figure', 'II', 'Part three']), [
        'Part 1',
        'Part 2',
        'Part 3',
      ]);
    });

    test('keeps its other headings, comments and captions', () {
      expect(
        shown([
          headingLine('Introduction'),
          step,
          headingLine('First Figure'),
          commentLine('Second Figure'),
          step,
          headingLine('Chorus'),
          step,
          headingLine('Second Figure'),
          diagramLine('x o', caption: 'II'),
          step,
          headingLine('Chorus'),
        ]),
        [
          'Introduction',
          'Part 1',
          'Second Figure',
          'Chorus',
          'Part 2',
          'II',
          'Chorus',
        ],
      );
    });

    test('is left alone where they do not count 1, 2, 3', () {
      for (final misnumbered in [
        ['First Figure', 'Third Figure'],
        ['Second Figure', 'Third Figure'], // with no steps above the first
        ['Second Figure', 'First Figure'],
        ['First Figure', 'First Figure'],
        ['First Part', 'Figure 1', 'Figure 2', 'Second Part'],
        // The same where the parts' headings say more.
        for (final (one, two) in [
          ('Part 1: slow', 'Part 2: fast'),
          ('First Part (slow)', 'Second Part, fast'),
          ('*Part One* slow', '_Part Two_ fast'),
          ('I. Slow', 'II. Fast'),
          ('1) Slow', '2) Fast'),
          ('I – slow', 'II – fast'),
          ('I (slow)', 'II (fast)'),
          ('1 (slow)', '2 (fast)'),
          ('I—slow', 'II–fast'),
          ('I, slow', 'II, fast'),
          ('First: slow', 'Second: fast'),
          ('**Part 1**', '**Part 2**'),
          ('**Part 1:** slow', '**Part 2:** fast'),
          // A letter is no number in a run.
          ('Part A', 'Part B'),
          ('Section A: slow', 'Section B: fast'),
          ('Fig. A', 'Fig. B'),
          // `II` is a number with no mark after it, though `I` may be a word.
          ('I Slow', 'II Fast'),
          ('Part 1: ${'slow ' * 20}', 'Part 2: ${'fast ' * 20}'),
        ])
          [one, 'Figure 1', 'Figure 2', two, 'Figure 3', 'Figure 4'],
      ]) {
        expect(parts(misnumbered), misnumbered);
      }
    });

    test('counts a heading that says more, which keeps its words', () {
      expect(parts(['First Figure', 'Second Figure: slower', 'III']), [
        'Part 1',
        'Second Figure: slower',
        'Part 3',
      ]);
      expect(parts(['Part One, slowly', 'Second Figure']), [
        'Part One, slowly',
        'Part 2',
      ]);
    });

    test('takes no number from a name', () {
      for (final name in ['2 couples', '2-hand turn', 'Part 1a', 'I lead']) {
        expect(parts(['First Figure', name, 'Second Figure']), [
          'Part 1',
          name,
          'Part 2',
        ]);
      }
    });

    test('may have its first part under no heading', () {
      expect(shown([step, headingLine('Second Figure'), headingLine('III')]), [
        'Part 2',
        'Part 3',
      ]);
      // A comment is no part.
      expect(shown([commentLine('Slowly'), headingLine('Second Figure')]), [
        'Slowly',
        'Second Figure',
      ]);
      expect(shown([step, headingLine('Third Figure')]), ['Third Figure']);
    });

    test('is otherwise as it was: every place, note and step', () {
      final before = [
        step,
        headingLine('II').copyWith(note: 'slower'),
        step,
        commentLine('All home'),
      ];
      final after = withNumberedPartHeadings(before);
      expect(after, [
        before[0],
        headingLine('Part 2').copyWith(note: 'slower'),
        before[2],
        before[3],
      ]);
      expect(before[1].lineText, 'II');
    });

    test('with nothing to change is the same one', () {
      final stamp = DateTime.utc(2026);
      Dance dance(List<Figure> figures) => Dance(
        id: 'd1',
        title: 'The Paper Lantern',
        form: DanceForm.ecd,
        figures: figures,
        createdAt: stamp,
        updatedAt: stamp,
      );
      for (final figures in [
        <Figure>[],
        [step],
        [headingLine('Chorus'), step],
        [headingLine('Part 2'), step],
        [headingLine('Part 1'), step, headingLine('Part 2: slower'), step],
      ]) {
        expect(withNumberedPartHeadings(figures), same(figures));
        final unchanged = dance(figures);
        expect(danceWithNumberedPartHeadings(unchanged), same(unchanged));
      }
      final changed = danceWithNumberedPartHeadings(
        dance([headingLine('First Figure'), step]),
      );
      expect((changed.figuresSource as DecodedFigures).figures, [
        headingLine('Part 1'),
        step,
      ]);
    });
  });
}
