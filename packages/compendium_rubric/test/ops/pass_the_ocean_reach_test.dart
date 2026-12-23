// Guard for `pass_the_ocean` naming a numbered neighbour (docs/taxonomy.md,
// "The distance sets are absolute", and the `pass_the_ocean` entry). The
// figure covers the distance to its neighbours once; the wave step it hands
// the set to must not take that distance again. Each oracle is the plain
// `neighbors` figure danced in the hands fours the distance rule names, so
// none of them goes through the reaching code under test.
import 'package:compendium_rubric/compendium_rubric.dart';
import 'package:test/test.dart';

Formation _ok(Result<Formation, OpError> result) {
  expect(result, isA<Ok<Formation, OpError>>(), reason: '$result');
  return (result as Ok<Formation, OpError>).value;
}

Formation _facingAcross(Formation formation) => formation.mapDancers(
  (id, state) => state.copyWith(
    facing: state.col == 0 ? Facing.acrossEast : Facing.acrossWest,
  ),
);

/// Three hands four of Duple Improper after a pass through along the set,
/// which swaps the rows in each, with the hands fours still where they
/// started: B with A, D with C, F with E. Everyone faces across the set, the
/// way a pass the ocean is entered.
Formation _passedThrough() => _facingAcross(
  parseRolesNotation(const [
    'L2-B . . . R2-B',
    'R1-A . . . L1-A',
    'L2-D . . . R2-D',
    'R1-C . . . L1-C',
    'L2-F . . . R2-F',
    'R1-E . . . L1-E',
  ], type: FormationType.dupleImproper),
);

/// [_passedThrough] once the progression has moved the hands fours on: A
/// with D and C with F, their next neighbours, and a couple out at each end.
Formation _progressed() => toggleBandPhase(_passedThrough());

PassTheOcean _ocean(WhoSet sides, Hand centerHand) =>
    PassTheOcean(sides: sides, center: WhoSet.role2s, centerHand: centerHand);

void main() {
  group('pass_the_ocean with a numbered neighbour', () {
    test('after the progression that brought the next neighbours, is danced '
        'in place: the same wave as with the neighbours standing there', () {
      // One progression has closed the distance, so nothing is left to
      // travel and the figure is danced in the hands fours as they stand.
      final inPlace = _ok(
        _ocean(WhoSet.neighbors, Hand.right).apply(_progressed()),
      );
      expect(inPlace, isNot(_progressed()));

      final withNext = _ocean(
        WhoSet.nextNeighbors,
        Hand.right,
      ).apply(_progressed(), progressions: 1);

      expect(_ok(withNext), inPlace);
    });

    test('before any progression, reaches one grouping on once: the wave '
        'is formed there and the set handed back', () {
      // Reaching is transient: step out to the other grouping, dance, step
      // back. The oracle is that definition spelt out with the plain figure.
      final dancedThere = _ok(
        _ocean(WhoSet.neighbors, Hand.right).apply(_progressed()),
      );
      // The middle hands fours changed, so the oracle is not vacuous.
      expect(dancedThere, isNot(_progressed()));

      final withNext = _ocean(
        WhoSet.nextNeighbors,
        Hand.right,
      ).apply(_passedThrough());

      expect(_ok(withNext), toggleBandPhase(dancedThere));
    });

    test('with the previous neighbours, from the start of the dance, '
        'reaches one grouping back once', () {
      // A distance of one the other way: the same step out and back.
      final start = _facingAcross(
        startingFormation(FormationType.dupleImproper, handsFour: 3),
      );
      final oneGroupingBack = toggleBandPhase(start);
      final dancedThere = _ok(
        _ocean(WhoSet.neighbors, Hand.left).apply(oneGroupingBack),
      );
      expect(dancedThere, isNot(oneGroupingBack));

      final withPrevious = _ocean(WhoSet.prevNeighbors, Hand.left).apply(start);

      expect(_ok(withPrevious), toggleBandPhase(dancedThere));
    });

    test('with the third neighbours after two progressions, is danced in '
        'place: the whole distance is covered, not one grouping of it', () {
      // A distance of two. A wave step that counted one grouping as covered
      // whatever the set would still have one to travel here.
      final inPlace = _ok(
        _ocean(WhoSet.neighbors, Hand.left).apply(_passedThrough()),
      );
      expect(inPlace, isNot(_passedThrough()));

      final withThird = _ocean(
        WhoSet.thirdNeighbors,
        Hand.left,
      ).apply(_passedThrough(), progressions: 2);

      expect(_ok(withThird), inPlace);
    });
  });
}
