import 'package:compendium_rubric/compendium_rubric.dart';
import 'package:test/test.dart';

/// Taxonomy v40 merged pass by into pass through (`passType`, with `pass_by`
/// an alias that means `who: neighbors`, `where: unspecified` by an omitted
/// param), gave a pass through a `who`, and let a bare "form long wave" state
/// `who: unspecified`. How this compiler reads each.

Operation? _figure(String move, Map<String, Object?> params) => parseDance({
  'title': 'v40 probe',
  'formation': {'shape': 'dupleImproper'},
  'progression': 'single',
  'figures': [
    {'move': move, 'params': params},
  ],
}).valueOrNull?.figures.single.operation;

DanceParseError _error(String move, Map<String, Object?> params) =>
    (parseDance({
              'title': 'v40 probe',
              'formation': {'shape': 'dupleImproper'},
              'progression': 'single',
              'figures': [
                {'move': move, 'params': params},
              ],
            })
            as Err<Dance, DanceParseError>)
        .error;

void main() {
  group('pass by, now an alias of pass through', () {
    test('a bare pass by is still the neighbours swapping', () {
      expect(_figure('pass_by', const {}), const PassBy());
    });

    test('a pass through stating passType by is a pass by', () {
      expect(
        _figure('pass_through', const {
          'passType': 'by',
          'who': 'partners',
          'where': 'unspecified',
        }),
        const PassBy(who: WhoSet.partners),
      );
    });

    test('a pass by that leaves who unstated is deferred', () {
      // Core writes `who: unspecified` when it re-routes a pass through that
      // left `who` out to a pass by.
      expect(_error('pass_by', const {'who': 'unspecified'}).deferred, isTrue);
      // Filed under pass through, an omitted who is unstated, and an omitted
      // where is along.
      expect(_error('pass_through', const {'passType': 'by'}).deferred, isTrue);
      expect(
        _error('pass_through', const {
          'passType': 'by',
          'who': 'neighbors',
          'dir': 'across',
        }).path,
        endsWith('.dir'),
      );
    });

    test('a pass by stating passType through keeps its unstated where', () {
      // Routed to pass through, with the alias's where: unspecified.
      expect(_error('pass_by', const {'passType': 'through'}).deferred, isTrue);
    });

    test('a pass by stating a direction is deferred, not ignored', () {
      final error = _error('pass_by', const {'where': 'across'});
      expect(error.deferred, isTrue);
      expect(error.path, endsWith('.where'));
    });
  });

  group('who passes through', () {
    test('a pairing is kept as a description and danced as before', () {
      expect(
        _figure('pass_through', const {'who': 'neighbors'}),
        const PassThrough(who: WhoSet.neighbors),
      );
      // Not checked against the pairs: the pass trades every pair facing
      // along, as a pass through always did.
      final set = startingFormation(FormationType.dupleImproper, handsFour: 2);
      const named = PassThrough(who: WhoSet.neighbors);
      expect(named.dancerSets.whereType<WhoSet>(), isEmpty);
      expect(
        (named.apply(set) as Ok<Formation, OpError>).value,
        (const PassThrough().apply(set) as Ok<Formation, OpError>).value,
      );
    });

    test('a distance set reaches, like any figure naming one', () {
      // User-ruled 2026-12-02 ("always reach"): Caller's Box numbers the
      // neighbour each pass meets.
      for (final who in [
        WhoSet.prevNeighbors,
        WhoSet.nextNeighbors,
        WhoSet.thirdNeighbors,
        WhoSet.fourthNeighbors,
      ]) {
        expect(PassThrough(who: who).dancerSets, [who], reason: '$who');
      }
    });

    // One couple passing across is built
    // (`test/ops/in_place_and_ring_values_test.dart`).
    for (final role in ['role1s', 'role2s']) {
      test('$role passing on their own is deferred', () {
        final error = _error('pass_through', {'who': role});
        expect(error.deferred, isTrue);
        expect(error.path, endsWith('.who'));
      });
    }
  });

  test('a bare "form long wave" reads as role1s facing in, as before', () {
    expect(
      _figure('form_long_waves', const {'who': 'unspecified'}),
      _figure('form_long_waves', const {}),
    );
  });
}
