// The mirror figures (taxonomy v41): two pairs turning opposite ways, with one
// couple going through the middle of the other.
import 'package:compendium_core/compendium_core.dart' as core;
import 'package:compendium_rubric/compendium_rubric.dart';
import 'package:test/test.dart';

Result<Dance, DanceParseError> _parse(
  String move,
  Map<String, Object?> params,
) => parseDance({
  'title': 'probe',
  'formation': {'shape': 'dupleImproper'},
  'progression': 'single',
  'figures': [
    {'move': move, 'params': params},
  ],
});

Operation _build(String move, Map<String, Object?> params) =>
    switch (_parse(move, params)) {
      Ok(:final value) => value.figures.single.operation,
      Err(:final error) => fail('$move $params: ${error.message}'),
    };

Formation _applyOk(Operation op, Formation input) => switch (op.apply(input)) {
  Ok(:final value) => value,
  Err(:final error) => fail('$op refused: ${error.message}'),
};

Map<DancerId, Position> _cells(Formation f) => {
  for (final MapEntry(:key, :value) in f.dancers.entries) key: value.position,
};

/// The four turns that take a mirror, as [travel] around danced with the
/// neighbours, [center] going through the middle.
Map<String, Operation> _turns(double travel, String? center) => {
  for (final (move, side, extra) in [
    ('allemande', 'hand', {'who': 'neighbors'}),
    ('do_si_do', 'shoulder', {'who': 'neighbors'}),
    ('shoulder_round', 'shoulder', {'who': 'neighbors'}),
    ('mad_robin', 'direction', {'who': 'unspecified', 'whom': 'neighbors'}),
  ])
    move: _build(move, {
      ...extra,
      side: core.mirrorSide,
      'travel': travel,
      'center': ?center,
    }),
};

void main() {
  final start = startingFormation(FormationType.dupleImproper, handsFour: 2);
  // The top hands four: ones above twos, larks of the ones on the east line.
  const oneLark = DancerId(0, Role.lark);
  const oneRobin = DancerId(0, Role.robin);
  const twoLark = DancerId(1, Role.lark);
  const twoRobin = DancerId(1, Role.robin);

  test('every move core gives a mirror to is read as one', () {
    for (final MapEntry(key: move, value: side)
        in core.mirrorSideParams.entries) {
      final built = _build(move, {
        'who': 'neighbors',
        side: core.mirrorSide,
        'center': 'ones',
      });
      expect(built.toString(), contains('mirror'), reason: move);
      final plain = _build(move, {'who': 'neighbors'});
      expect(built, isNot(plain), reason: move);
    }
  });

  group('a whole or half turn', () {
    test('ends where the plain turn does, whoever goes through the middle', () {
      for (final travel in [1.0, 1.5]) {
        final plain = _applyOk(Allemande(turn: travel), start);
        for (final center in ['ones', 'twos', null]) {
          final turns = _turns(travel, center);
          expect(turns, hasLength(4));
          for (final MapEntry(key: move, value: op) in turns.entries) {
            expect(
              _cells(_applyOk(op, start)),
              _cells(plain),
              reason: '$move $travel $center',
            );
          }
        }
      }
    });

    test('faces each pair the way its own side turned it', () {
      final ones = _applyOk(_turns(1.5, 'ones')['allemande']!, start);
      // The twos went round the outside first, so they finish coming into the
      // set, and the ones finish going out of it.
      expect(ones.stateOf(twoLark).facing, Facing.acrossEast);
      expect(ones.stateOf(twoRobin).facing, Facing.acrossWest);
      expect(ones.stateOf(oneRobin).facing, Facing.acrossWest);
      expect(ones.stateOf(oneLark).facing, Facing.acrossEast);
    });

    test('leaves the facing open when nobody is named for the middle', () {
      final unknown = _applyOk(_turns(1.5, null)['allemande']!, start);
      for (final id in [oneLark, oneRobin, twoLark, twoRobin]) {
        expect(unknown.stateOf(id).facing, Facing.flexible, reason: '$id');
      }
    });
  });

  group('a quarter', () {
    /// Who of the top hands four stands in the inner columns.
    Set<DancerId> inside(Formation f) => {
      for (final id in [oneLark, oneRobin, twoLark, twoRobin])
        if (const [1, 3].contains(f.stateOf(id).col)) id,
    };

    test('brings the couple going through the middle into the middle', () {
      for (final MapEntry(key: move, value: op) in _turns(
        1.25,
        'ones',
      ).entries) {
        expect(inside(_applyOk(op, start)), {oneLark, oneRobin}, reason: move);
      }
      for (final MapEntry(key: move, value: op) in _turns(
        1.25,
        'twos',
      ).entries) {
        expect(inside(_applyOk(op, start)), {twoLark, twoRobin}, reason: move);
      }
    });

    test('and three quarters the other couple', () {
      for (final MapEntry(key: move, value: op) in _turns(
        0.75,
        'ones',
      ).entries) {
        expect(inside(_applyOk(op, start)), {twoLark, twoRobin}, reason: move);
      }
    });

    test(
      'faces the couple inside one way and the couple outside the other',
      () {
        final line = _applyOk(_turns(1.25, 'ones')['allemande']!, start);
        expect(line.stateOf(oneLark).facing, Facing.down);
        expect(line.stateOf(oneRobin).facing, Facing.down);
        expect(line.stateOf(twoLark).facing, Facing.up);
        expect(line.stateOf(twoRobin).facing, Facing.up);
      },
    );

    test('is deferred when the source names nobody for the middle, or a role '
        'that would turn both pairs the same way', () {
      for (final center in [null, 'role1s']) {
        for (final op in _turns(1.25, center).values) {
          final refused = op.apply(start).errorOrNull;
          expect(refused?.kind, ErrorKind.unsupportedParam, reason: '$op');
        }
      }
    });

    test('is deferred from a short wave', () {
      final waved = _applyOk(
        const FormShortWaves(centerHand: Hand.left, center: WhoSet.role2s),
        start,
      );
      for (final op in _turns(1.25, 'ones').values) {
        final refused = op.apply(waved).errorOrNull;
        expect(refused?.kind, ErrorKind.unsupportedParam, reason: '$op');
      }
    });
  });

  test('a quarter turn after a mirror quarter starts from the side lines, not '
      'from the hold of one of its pairs', () {
    final line = _applyOk(_turns(1.25, 'ones')['allemande']!, start);
    for (final hand in Hand.values) {
      for (final turn in [0.25, 0.75]) {
        for (final next in [
          Allemande(hand: hand, turn: turn),
          ShoulderRound(shoulder: hand, turn: turn),
        ]) {
          expect(
            _cells(_applyOk(next, line)),
            _cells(_applyOk(next, start)),
            reason: '$next',
          );
        }
      }
    }
  });

  test(
    'a whole or half turn from a short wave goes back to the side lines',
    () {
      final waved = _applyOk(
        const FormShortWaves(centerHand: Hand.left, center: WhoSet.role2s),
        start,
      );
      for (final travel in [1.0, 1.5]) {
        for (final op in _turns(travel, 'ones').values) {
          expect(
            _cells(_applyOk(op, waved)),
            _cells(_applyOk(op, start)),
            reason: '$op',
          );
        }
      }
    },
  );

  test('a mirror turn with the next neighbors reaches them, and trades a '
      'couple at the end as the plain turn does', () {
    // Everything the engine asks the operation about besides its own move.
    const plain = Allemande(who: WhoSet.nextNeighbors, turn: 1.5);
    const mirror = MirrorTurn(plain, center: WhoSet.ones);
    expect(mirror.dancerSets, plain.dancerSets);
    expect(mirror.progressionEligible, isTrue);
    // The ones below the twos, so that the next neighbors stand together.
    final longer = _applyOk(
      const Allemande(turn: 1.5),
      startingFormation(FormationType.dupleImproper, handsFour: 3),
    );
    expect(_cells(_applyOk(mirror, longer)), _cells(_applyOk(plain, longer)));
    expect(_cells(_applyOk(mirror, longer)), isNot(_cells(longer)));
    final uncrossed = _cells(_applyOk(mirror, longer));
    withEndCrossing(() {
      final crossed = _cells(_applyOk(mirror, longer));
      expect(crossed, _cells(_applyOk(plain, longer)));
      expect(crossed, isNot(uncrossed), reason: 'the end couples trade');
    });
  });

  test('from a proper start the ones still go in first', () {
    final proper = startingFormation(FormationType.dupleProper, handsFour: 2);
    final after = _applyOk(_turns(1.25, 'ones')['mad_robin']!, proper);
    for (final state in after.dancers.values) {
      final inside = const [1, 3].contains(state.col);
      expect(inside, state.number == CoupleNumber.one);
    }
  });

  test('a mirror pass and a mirror pull by end where the plain ones do', () {
    for (final (move, side, params) in [
      ('pass_through', 'shoulder', {'who': 'neighbors', 'where': 'along'}),
      ('pass_by', 'shoulder', {'who': 'neighbors'}),
      ('pull_by', 'hand', {'who': 'neighbors'}),
      ('pull_by', 'hand', {'where': 'along'}),
    ]) {
      final mirror = _build(move, {
        ...params,
        side: core.mirrorSide,
        'center': 'ones',
      });
      final plain = _build(move, params);
      expect(mirror, isNot(plain), reason: '$move $params');
      expect(
        _applyOk(mirror, start),
        _applyOk(plain, start),
        reason: '$mirror',
      );
      expect(_applyOk(plain, start), isNot(start), reason: '$plain');
    }
  });

  test('corners through the middle, and a turn one hands four over, stay '
      'deferred', () {
    for (final (params, key) in [
      ({'who': 'neighbors', 'center': 'firstCorners'}, 'center'),
      ({'who': 'nextRole1s', 'center': 'ones'}, 'who'),
    ]) {
      final error = _parse('allemande', {
        ...params,
        'hand': core.mirrorSide,
      }).errorOrNull;
      expect(error?.deferred, isTrue, reason: '$params');
      expect(error!.path, endsWith('.$key'));
    }
  });
}
