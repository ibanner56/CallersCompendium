// A circle of an odd number of eighths from centre long waves
// (`docs/fundamentals.md` §8.5.13; user-ruled 2026-12-05 from Hudson's
// positions for A Gift to the Grange).
import 'package:compendium_rubric/compendium_rubric.dart';
import 'package:test/test.dart';

Formation di(List<String> rows) =>
    parseRolesNotation(rows, type: FormationType.dupleImproper);

Formation applyOk(Operation op, Formation input) {
  final result = op.apply(input);
  expect(result, isA<Ok<Formation, OpError>>(), reason: '$op failed: $result');
  return (result as Ok<Formation, OpError>).value;
}

/// Robins in centre long waves, as "Women allemande right 3/4" leaves them.
Formation robinsInTheCentre() => di([
  'L1-A . R1-A . .',
  '. . R2-B . L2-B',
  'L1-C . R1-C . .',
  '. . R2-D . L2-D',
]);

/// Larks in centre long waves, as "Men allemande left 3/4" leaves them.
Formation larksInTheCentre() => di([
  '. . L1-A . R1-A',
  'R2-B . L2-B . .',
  '. . L1-C . R1-C',
  'R2-D . L2-D . .',
]);

const left3of8 = Circle(turn: CircleDirection.left, places: 2, eighths: 3);
const right3of8 = Circle(turn: CircleDirection.right, places: 2, eighths: 3);

void main() {
  group('3/8 from centre long waves lands everyone on a corner', () {
    test('robins in the centre, left: one place from where they settle '
        '(Hudson)', () {
      expect(left3of8.keepsWaveOffsetsIn(robinsInTheCentre()), isTrue);
      expect(applyOk(left3of8, robinsInTheCentre()).toRolesNotation(), [
        'R2-B . . . L1-A',
        'L2-B . . . R1-A',
        'R2-D . . . L1-C',
        'L2-D . . . R1-C',
      ]);
    });

    test('robins in the centre, right: two places from where they settle', () {
      expect(applyOk(right3of8, robinsInTheCentre()).toRolesNotation(), [
        'L2-B . . . R2-B',
        'R1-A . . . L1-A',
        'L2-D . . . R2-D',
        'R1-C . . . L1-C',
      ]);
    });

    test('larks in the centre, left: two places from where they settle', () {
      expect(applyOk(left3of8, larksInTheCentre()).toRolesNotation(), [
        'L2-B . . . R2-B',
        'R1-A . . . L1-A',
        'L2-D . . . R2-D',
        'R1-C . . . L1-C',
      ]);
    });

    test('larks in the centre, right: one place from where they settle', () {
      expect(applyOk(right3of8, larksInTheCentre()).toRolesNotation(), [
        'R1-A . . . L2-B',
        'L1-A . . . R2-B',
        'R1-C . . . L2-D',
        'L1-C . . . R2-D',
      ]);
    });
  });

  group('everywhere else the ring turns its places', () {
    test('a whole number of places from centre long waves', () {
      const circle = Circle(turn: CircleDirection.left, places: 2);
      expect(circle.keepsWaveOffsetsIn(robinsInTheCentre()), isFalse);
      expect(applyOk(circle, robinsInTheCentre()).toRolesNotation(), [
        'L2-B . . . R2-B',
        'R1-A . . . L1-A',
        'L2-D . . . R2-D',
        'R1-C . . . L1-C',
      ]);
    });

    test('3/8 from the side lines', () {
      final lines = di([
        'L1-A . . . R1-A',
        'R2-B . . . L2-B',
        'L1-C . . . R1-C',
        'R2-D . . . L2-D',
      ]);
      expect(left3of8.keepsWaveOffsetsIn(lines), isFalse);
      expect(
        applyOk(left3of8, lines).toRolesNotation(),
        applyOk(
          const Circle(turn: CircleDirection.left, places: 2),
          lines,
        ).toRolesNotation(),
      );
    });

    test('a set where only some hands fours stand in centre waves', () {
      final mixed = di([
        'L1-A . R1-A . .',
        '. . R2-B . L2-B',
        'L1-C . . . R1-C',
        'R2-D . . . L2-D',
      ]);
      expect(standsInCentreWaves(mixed), isFalse);
      expect(left3of8.keepsWaveOffsetsIn(mixed), isFalse);
    });

    test('three dancers in a row is not a centre wave', () {
      final three = di([
        'L1-A . R1-A . R2-B',
        '. . L2-B . .',
        'L1-C . R1-C . R2-D',
        '. . L2-D . .',
      ]);
      expect(standsInCentreWaves(three), isFalse);
    });
  });
}
