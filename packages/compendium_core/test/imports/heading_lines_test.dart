import 'package:compendium_core/src/imports/heading_lines.dart';
import 'package:test/test.dart';

void main() {
  test("a line that is only a part's name or number names it", () {
    for (final text in [
      'Part 2',
      'part two:',
      'PART II.',
      'Part A',
      'Figure 1',
      'Fig. 3',
      'Fig.3',
      'fig 3',
      'Section 4',
      'First figure',
      'The second part',
      '3rd Chorus',
      'Introduction',
      'Chorus 2',
      'Finale',
      'II',
      '  *Part*  _2_ ',
    ]) {
      expect(namesDancePart(text), isTrue, reason: text);
    }
  });

  test('Figure 8 is a part only as a heading of a file', () {
    for (final text in ['Figure 8', 'Fig. 8', 'figure eight:']) {
      expect(namesDancePart(text), isFalse, reason: text);
      expect(namesDancePart(text, asTitle: true), isTrue, reason: text);
    }
    expect(namesDancePart('Figure 8 in threes', asTitle: true), isFalse);
  });

  test('a line that goes on, or that may be a step, does not', () {
    for (final text in [
      'Part 2: lead up a double',
      'Part',
      'Part of a hey',
      'Part ways',
      'Figure 8',
      'figure eight',
      'Fig. 8',
      'Fig.8',
      'Figure of eight',
      'First couple cast',
      'First corners turn',
      'Chorus Jig',
      'Chorus (16)',
      'ii',
      'v',
      'I turn',
      'XXII',
      '',
      '${'x' * 60000} Part 2',
      'Part ${' ' * 60000}2',
    ]) {
      expect(
        namesDancePart(text),
        isFalse,
        reason: text.substring(0, text.length.clamp(0, 40)),
      );
    }
  });
}
