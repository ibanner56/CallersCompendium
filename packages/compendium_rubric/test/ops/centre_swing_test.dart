import 'package:compendium_rubric/compendium_rubric.dart';
import 'package:compendium_rubric/src/engine/spin_orbit.dart';
import 'package:test/test.dart';

Formation di(List<String> rows) =>
    parseRolesNotation(rows, type: FormationType.dupleImproper);

/// Duple Improper at the start: the two robins of the hands four stand
/// diagonally across the set, R-A at the top west, R-B at the bottom east.
Formation base() => di(const ['R1-A . . . L1-A', 'L2-B . . . R2-B']);

const _ra = DancerId(0, Role.robin);
const _rb = DancerId(1, Role.robin);
const _la = DancerId(0, Role.lark);

Formation applyOk(Operation op, Formation input) {
  final result = op.apply(input);
  expect(result, isA<Ok<Formation, OpError>>(), reason: '$op failed: $result');
  return (result as Ok<Formation, OpError>).value;
}

void main() {
  group("a same-role swing in the centre (Hudson's 2026-12-03 ruling)", () {
    test('robins diagonally across the set swing in the centre, each ending '
        'on her own side, facing whatever comes next', () {
      const swing = Swing(who: WhoSet.role2s);
      expect(swing.centrePairs(base()), [(a: _ra, b: _rb)]);
      final after = applyOk(swing, base());
      expect(after.toRolesNotation(), base().toRolesNotation());
      expect(after.stateOf(_ra).facing, Facing.flexible);
      expect(after.stateOf(_rb).facing, Facing.flexible);
      expect(after.stateOf(_la), base().stateOf(_la));
    });

    test('robins straight across a row swing in the centre too', () {
      final across = di(const ['R1-A . . . R2-B', 'L2-B . . . L1-A']);
      const swing = Swing(who: WhoSet.role2s);
      expect(swing.centrePairs(across), [(a: _ra, b: _rb)]);
      expect(applyOk(swing, across).toRolesNotation(), [
        'R1-A . . . R2-B',
        'L2-B . . . L1-A',
      ]);
    });

    test('robins on the same side swing in the centre too, where the '
        "larks' column once made the swing refuse", () {
      final column = di(const ['R1-A . . . L1-A', 'R2-B . . . L2-B']);
      const swing = Swing(who: WhoSet.role2s);
      expect(swing.centrePairs(column), [(a: _ra, b: _rb)]);
      expect(applyOk(swing, column).toRolesNotation(), [
        'R1-A . . . L1-A',
        'R2-B . . . L2-B',
      ]);
    });

    test('a swing of anyone but one role is never a centre swing', () {
      expect(const Swing(who: WhoSet.neighbors).centrePairs(base()), isNull);
      expect(const Swing(who: WhoSet.partners).centrePairs(base()), isNull);
    });
  });

  group('the Spin Orbit Decoupler reading', () {
    test('trades the places a centre swing left each pair in', () {
      const swing = Swing(who: WhoSet.role2s);
      final after = applyOk(swing, base());
      final flipped = spinOrbitReadingAfter(swing, base(), after)!;
      expect(flipped.toRolesNotation(), ['R2-B . . . L1-A', 'L2-B . . . R1-A']);
      expect(flipped.stateOf(_ra).facing, Facing.flexible);
    });

    test('has a reading when the swing was handed a set in waves', () {
      // The swing is danced from the settled set, so a wave's offsets in
      // what it was handed must not hide the reading.
      final waves = applyOk(const FormShortWaves(), base());
      const swing = Swing(who: WhoSet.role2s);
      expect(swing.centrePairs(waves), [(a: _ra, b: _rb)]);
      final after = applyOk(swing, waves);
      final flipped = spinOrbitReadingAfter(swing, waves, after);
      expect(flipped, isNotNull);
      expect(flipped!.stateOf(_ra).position, after.stateOf(_rb).position);
      expect(flipped.stateOf(_rb).position, after.stateOf(_ra).position);
    });

    test('has no reading for a swing of anyone else', () {
      const neighbours = Swing(who: WhoSet.neighbors);
      expect(
        spinOrbitReadingAfter(neighbours, base(), applyOk(neighbours, base())),
        isNull,
      );
    });

    test('has no reading when the fold moved the set on past the swing', () {
      const swing = Swing(who: WhoSet.role2s);
      // A state the swing alone does not leave (a flagged swing's
      // change-over, say): nothing to flip.
      final moved = di(const ['L2-B . . . R2-B', 'R1-A . . . L1-A']);
      expect(spinOrbitReadingAfter(swing, base(), moved), isNull);
    });
  });
}
