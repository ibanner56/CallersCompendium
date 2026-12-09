// A weave into a two-faced line (`docs/fundamentals.md` §8.5.12; user-ruled
// 2026-12-04 from Hudson's positions for Boys from Brooklyn).
import 'package:compendium_rubric/compendium_rubric.dart';
import 'package:compendium_rubric/src/ops/transforms.dart'
    show normalizeWaveOffsets, twoFacedHalves;
import 'package:test/test.dart';

Formation di(List<String> rows) =>
    parseRolesNotation(rows, type: FormationType.dupleImproper);

Formation applyOk(Operation op, Formation input) {
  final result = op.apply(input);
  expect(result, isA<Ok<Formation, OpError>>(), reason: '$op failed: $result');
  return (result as Ok<Formation, OpError>).value;
}

/// Two hands fours whose couples stand along the set, ready to weave.
Formation alongTheSet() => di([
  'R1-A . . . L1-A',
  'L2-B . . . R2-B',
  'R1-C . . . L1-C',
  'L2-D . . . R2-D',
]);

/// The set straight after a weave to the left into a two-faced line.
Formation twoFaced() => applyOk(
  const ZigZag(turn: Hand.left, ender: ZigZagEnder.allemande),
  alongTheSet(),
);

void main() {
  group('a weave with an allemande ender stops in a two-faced line', () {
    test('to the left: the bottom row west, the top row east', () {
      expect(twoFaced().toRolesNotation(), [
        '. . . L2-B R2-B',
        'R1-A L1-A . . .',
        '. . . L2-D R2-D',
        'R1-C L1-C . . .',
      ]);
    });

    test('to the right: the top row west, the bottom row east', () {
      final after = applyOk(
        const ZigZag(turn: Hand.right, ender: ZigZagEnder.allemande),
        alongTheSet(),
      );
      expect(after.toRolesNotation(), [
        'L2-B R2-B . . .',
        '. . . R1-A L1-A',
        'L2-D R2-D . . .',
        '. . . R1-C L1-C',
      ]);
    });

    test('without the ender it is a plain pass along the set', () {
      final after = applyOk(const ZigZag(), alongTheSet());
      expect(after.toRolesNotation(), [
        'L2-B . . . R2-B',
        'R1-A . . . L1-A',
        'L2-D . . . R2-D',
        'R1-C . . . L1-C',
      ]);
    });
  });

  group('the centres of a two-faced line turn a half where they stand', () {
    const centres = Allemande(who: WhoSet.role1s, hand: Hand.left, turn: 0.5);

    test('they trade places and the line keeps its shape', () {
      expect(centres.keepsWaveOffsetsIn(twoFaced()), isTrue);
      expect(applyOk(centres, twoFaced()).toRolesNotation(), [
        '. . . L1-A R2-B',
        'R1-A L2-B . . .',
        '. . . L1-C R2-D',
        'R1-C L2-D . . .',
      ]);
    });

    test('the ends turning a half do not keep it', () {
      const ends = Allemande(who: WhoSet.role2s, turn: 0.5);
      expect(ends.keepsWaveOffsetsIn(twoFaced()), isFalse);
    });
  });

  group('a two-faced line is told from a wave by facing', () {
    const band = (topRow: 0, bottomRow: 1);

    Formation facing(Formation f, Facing top, Facing bottom) => f.withUpdates({
      for (final MapEntry(key: id, value: state) in f.dancers.entries)
        id: state.copyWith(facing: state.row.isEven ? top : bottom),
    });

    test('couples facing along the set, or not yet faced, are a line', () {
      expect(twoFacedHalves(twoFaced(), band), isNotNull);
      expect(
        twoFacedHalves(facing(twoFaced(), Facing.down, Facing.up), band),
        isNotNull,
      );
    });

    test('a row whose two face opposite ways is a wave pair, as a shift '
        'beside a wave leaves it', () {
      final shifted = twoFaced().withUpdates({
        for (final MapEntry(key: id, value: state)
            in twoFaced().dancers.entries)
          id: state.copyWith(
            facing: state.col.isEven == state.row.isEven
                ? Facing.up
                : Facing.down,
          ),
      });
      expect(twoFacedHalves(shifted, band), isNull);
    });
  });

  test('any other figure settles a two-faced line into a couple on each '
      'side', () {
    final turned = applyOk(
      const Allemande(who: WhoSet.role1s, hand: Hand.left, turn: 0.5),
      twoFaced(),
    );
    expect(normalizeWaveOffsets(turned).toRolesNotation(), [
      'L2-B . . . R2-B',
      'R1-A . . . L1-A',
      'L2-D . . . R2-D',
      'R1-C . . . L1-C',
    ]);
  });
}
