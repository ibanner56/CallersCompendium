import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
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
      '**Part 2**',
      'Part  1.',
      'Part 8',
      '2nd Figure:',
      'Second progression',
      'III',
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
      'IIII',
      'C',
      '2',
      'Part hands',
      'Part ones',
      'Part from partner and fall back',
      'Partner swing',
      'Figure eight through the second couple',
      'First couple',
      'Second time, ones cast',
      'Chorus: all circle left',
      'Repeat the chorus',
      'Ending in lines',
      'Third man lead',
      'Introduce your partner',
      'All home',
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

  group('Re-check offers a line', () {
    Figure gap(String text, {int beats = 0}) =>
        customFigure(text, beats: beats, origin: CustomOrigin.importGap);

    test("an import couldn't read, when it names a part", () {
      expect(readsAsHeading(gap('Part 2')), isTrue);
      expect(readsAsHeading(gap('Part hands')), isFalse);
    });

    test('that has the count the editor fills in, but no other', () {
      expect(readsAsHeading(gap('Part 2', beats: filledInCustomBeats)), isTrue);
      expect(readsAsHeading(gap('Part 2', beats: 16)), isFalse);
      for (final form in DanceForm.values) {
        expect(
          shippedTaxonomies
              .forForm(form)
              .resolve(customMove)!
              .params['beats']!
              .defaultValue,
          filledInCustomBeats,
        );
      }
    });

    test('but not one with the progression mark or a mark of a step', () {
      final line = gap('Part 2');
      for (final marked in [
        line.copyWith(progression: true),
        line.copyWith(params: {...line.params, phraseLabelParam: 'A3'}),
        line.copyWith(params: {...line.params, uncountedParam: true}),
      ]) {
        expect(readsAsHeading(marked), isFalse);
      }
      // The control.
      expect(readsAsHeading(line), isTrue);
    });

    test('nor one that the user typed, or that is a line already', () {
      expect(readsAsHeading(customFigure('Part 2')), isFalse);
      for (final kind in FigureLineKind.values) {
        expect(readsAsHeading(figureLineOf(kind, text: 'Part 2')), isFalse);
      }
      expect(readsAsHeading(testFigure(move: 'swing')), isFalse);
    });

    test("nor a use of one of the user's own figures", () {
      final line = gap('Chorus');
      Figure use(String check) => line.copyWith(
        params: {
          ...line.params,
          userFigureRefKey: 'mine',
          userFigureArgsKey: const <String, Object?>{},
          userFigureCheckKey: check,
        },
      );
      expect(readsAsHeading(use(userFigureTextCheck('Chorus'))), isFalse);
      // One whose words were changed since is free text again.
      expect(readsAsHeading(use(userFigureTextCheck('Other'))), isTrue);
    });
  });
}
