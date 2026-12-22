// The numbered neighbours counted after the opening progression
// (`docs/fundamentals.md` §10.18; Hudson's ruling of 2026-12-22: read a
// record's neighbour numbers one higher "only for dances that open with
// their progression"). Under the reading every neighbour set that
// names a distance, and every allemande of one role with the next or
// previous neighbours', is one grouping further on.
import 'package:compendium_rubric/compendium_rubric.dart';
import 'package:test/test.dart';

/// A Becket dance that opens with its progression, a slide left, and comes
/// home but for it. The chain and the allemande once and a half carry each
/// dancer along their line to the neighbours they started beside, in the
/// other grouping, where [withThem] is danced; the neighbour swing turns
/// them back to the neighbours the slide brought. (Oil Cake, Caller's Box
/// #6905, less its circle.)
Map<String, Object?> _opensProgressed(Map<String, Object?> withThem) => {
  'title': 'Opens with its progression',
  'form': 'contra',
  'formation': {'shape': 'becketCw'},
  'progression': 'single',
  'figures': [
    {
      'move': 'slide_along_set',
      'params': {'slide': 'left'},
      'progression': true,
    },
    {
      'move': 'chain',
      'params': {'who': 'role2s', 'hand': 'right'},
    },
    {
      'move': 'allemande',
      'params': {'who': 'neighbors', 'hand': 'left', 'travel': 1.5},
    },
    withThem,
    {
      'move': 'swing',
      'params': {'who': 'neighbors'},
    },
    {
      'move': 'allemande',
      'params': {'who': 'role2s', 'hand': 'right', 'travel': 1.5},
    },
    {
      'move': 'swing',
      'params': {'who': 'partners'},
    },
  ],
};

CompileResult _compile(Map<String, Object?> record) =>
    compile((parseDance(record) as Ok<Dance, DanceParseError>).value);

void main() {
  group('a neighbour set\'s distance', () {
    const fromTheStart = {
      WhoSet.prevNeighbors: -1,
      WhoSet.nextNeighbors: 1,
      WhoSet.thirdNeighbors: 2,
      WhoSet.fourthNeighbors: 3,
    };

    test('is counted from the starting places as written', () {
      expect(neighbourCountShift, 0);
      for (final MapEntry(key: who, value: distance) in fromTheStart.entries) {
        expect(who.distance, distance, reason: who.key);
      }
    });

    test('is one grouping further on under the reading, so the previous '
        'neighbours are the ones the dancers started beside', () {
      withNeighboursCountedAfterOpening(() {
        expect(neighbourCountShift, 1);
        for (final MapEntry(key: who, value: distance)
            in fromTheStart.entries) {
          expect(who.distance, distance + 1, reason: who.key);
          expect(who.isCrossHandsFour, isTrue, reason: who.key);
        }
      });
    });

    test('a set with no distance has none under the reading either', () {
      withNeighboursCountedAfterOpening(() {
        for (final who in WhoSet.values) {
          if (fromTheStart.containsKey(who)) continue;
          expect(who.distance, isNull, reason: who.key);
        }
      });
    });
  });

  group('a figure with the neighbours the dance started beside, after the '
      'opening progression', () {
    final dance = _opensProgressed({
      'move': 'do_si_do',
      'params': {'who': 'prevNeighbors'},
    });

    test('is refused as written: counted from the start, the previous '
        'neighbours are a grouping further back', () {
      final result = _compile(dance);

      expect(result, isA<CompileError>());
      final refused = result as CompileError;
      expect(refused.opIndex, 3);
      expect(refused.error.kind, ErrorKind.whoMismatch);
    });

    test('compiles under the reading, with no warning of the engine\'s', () {
      final result = withNeighboursCountedAfterOpening(() => _compile(dance));

      expect(result, isA<Compiled>(), reason: '$result');
      expect(result.warnings, isEmpty);
    });

    test('under the reading the neighbours two groupings from the start '
        'are refused there: they are a grouping the other way', () {
      final next = _opensProgressed({
        'move': 'do_si_do',
        'params': {'who': 'nextNeighbors'},
      });
      // As written the next neighbours are the ones the slide brought, so
      // the figure is danced in place.
      expect(_compile(next), isA<Compiled>());

      final result = withNeighboursCountedAfterOpening(() => _compile(next));

      expect(result, isA<CompileError>(), reason: '$result');
      expect((result as CompileError).opIndex, 3);
      expect(result.error.kind, ErrorKind.whoMismatch);
    });
  });

  group('an allemande of one role with the previous neighbours\'', () {
    final dance = _opensProgressed({
      'move': 'allemande',
      'params': {'who': 'prevRole1s', 'hand': 'left', 'travel': 1.0},
    });

    test('is refused as written after the opening progression', () {
      final result = _compile(dance);

      expect(result, isA<CompileError>());
      expect((result as CompileError).opIndex, 3);
    });

    test('compiles under the reading, with the larks the dance started '
        'beside', () {
      final result = withNeighboursCountedAfterOpening(() => _compile(dance));

      expect(result, isA<Compiled>(), reason: '$result');
    });
  });

  test('an allemande with the next neighbours\' role reaches a grouping '
      'further on under the reading', () {
    const allemande = Allemande(
      who: WhoSet.role1s,
      hand: Hand.left,
      turn: 0.75,
      amongNeighbours: 1,
    );

    // As written, one progression brings the next neighbours: nothing left
    // to reach.
    expect(allemande.reachesOver(1), isFalse);
    expect(allemande.reachAfter(1), 0);
    withNeighboursCountedAfterOpening(() {
      // Under the reading they are a grouping further on, so one is left.
      expect(allemande.reachesOver(1), isTrue);
      expect(allemande.reachAfter(1), 1);
      expect(allemande.reachesOver(2), isFalse);
      expect(allemande.reachAfter(2), 0);
    });
    // The label itself is untouched.
    expect(allemande.amongNeighbours, 1);
  });

  group('whom an allemande of one role with the previous neighbours\' '
      'finds, before any progression', () {
    const allemande = Allemande(
      who: WhoSet.role1s,
      hand: Hand.left,
      amongNeighbours: -1,
    );
    final start = startingFormation(FormationType.becketCw, handsFour: 3);

    test('as written they are a grouping back, so not in the hands four: it '
        'is danced one grouping over', () {
      expect(allemande.standsWithinHandsFour(start), isFalse);
      expect(allemande.dancesOver(start, 0), isTrue);
    });

    test('under the reading they are the larks of the hands four', () {
      withNeighboursCountedAfterOpening(() {
        expect(allemande.standsWithinHandsFour(start), isTrue);
        expect(allemande.dancesOver(start, 0), isFalse);
      });
    });

    test('where no pair can be told apart by number, the progressions '
        'danced decide, against the distance as the dance is read', () {
      // Every dancer a 1: no pair of larks of different numbers to check.
      final unnumbered = start.withUpdates({
        for (final id in start.dancers.keys)
          id: start.stateOf(id).copyWith(number: CoupleNumber.one),
      });
      expect(allemande.standsWithinHandsFour(unnumbered), isNull);

      // As written the previous neighbours are in the hands four only a
      // progression back, which never is.
      expect(allemande.dancesOver(unnumbered, 0), isTrue);
      withNeighboursCountedAfterOpening(() {
        // Under the reading they are the ones the dance starts beside.
        expect(allemande.dancesOver(unnumbered, 0), isFalse);
        expect(allemande.dancesOver(unnumbered, 1), isTrue);
      });
    });
  });
}
