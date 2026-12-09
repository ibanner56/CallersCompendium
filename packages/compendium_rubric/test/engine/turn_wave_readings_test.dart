import 'package:compendium_rubric/compendium_rubric.dart';
import 'package:compendium_rubric/src/engine/allemande_waves.dart';
import 'package:compendium_rubric/src/ops/transforms.dart';
import 'package:test/test.dart';

/// The short-wave readings of a `shoulder_round` and a `hey`, and the
/// shoulder round's quarter turn from a wave (`docs/fundamentals.md` §8.5.7,
/// §8.5.8), from Hudson's 2026-11-25 notes on New Suspect Reel (109), Cha Cha
/// Chatham (11012) and The Two Gypsies (10846).

Formation _set(List<String> rows) =>
    parseRolesNotation(rows, type: FormationType.dupleImproper);

Formation _ok(Operation op, Formation input) {
  final result = op.apply(input);
  expect(result, isA<Ok<Formation, OpError>>(), reason: '$op: $result');
  return (result as Ok<Formation, OpError>).value;
}

Dance _parse(Map<String, Object?> record) =>
    (parseDance(record) as Ok<Dance, DanceParseError>).value;

Map<String, Object?> _figure(
  String move,
  Map<String, Object?> params, {
  bool progression = false,
}) => {
  'move': move,
  'params': params,
  'progression': ?(progression ? true : null),
};

Map<String, Object?> _dance(
  String title,
  List<Map<String, Object?>> figures, {
  String shape = 'dupleImproper',
}) => {
  'title': title,
  'form': 'contra',
  'formation': {'shape': shape},
  'progression': 'single',
  'figures': figures,
};

/// Cha Cha Chatham {web version} (Caller's Box 11012) as the bridge reads it,
/// with its last figure flagged as the progression, where the bridge assumes
/// it.
final _chaChaChatham = _dance('Cha Cha Chatham', [
  _figure('long_lines', {'beats': 8}),
  _figure('swing', {'who': 'neighbors', 'beats': 8}),
  _figure('promenade', {'who': 'neighbors', 'where': 'across', 'beats': 8}),
  _figure('allemande', {
    'who': 'role2s',
    'hand': 'right',
    'travel': 1.5,
    'beats': 8,
  }),
  _figure('swing', {'who': 'partners', 'beats': 16}),
  _figure('star', {
    'hand': 'left',
    'places': 4,
    'grip': 'handsAcross',
    'beats': 8,
  }),
  _figure('allemande', {
    'who': 'role1s',
    'hand': 'left',
    'travel': 0.5,
    'beats': 2,
  }),
  _figure('shoulder_round', {
    'who': 'neighbors',
    'shoulder': 'right',
    'travel': 0.75,
    'beats': 6,
  }, progression: true),
]);

/// New Suspect Reel (Caller's Box 109) as the bridge reads it, the last
/// figure flagged as the bridge assumes.
final _newSuspectReel = _dance('New Suspect Reel', [
  _figure('swing', {'who': 'neighbors', 'beats': 16, 'prefix': 'meltdown'}),
  _figure('chain', {'who': 'role1s', 'hand': 'left', 'beats': 8}),
  _figure('hey', {
    'length': 'half',
    'pass1': 'role1s',
    'shoulder': 'left',
    'pass2': 'neighbors',
    'beats': 8,
  }),
  _figure('swing', {'who': 'partners', 'beats': 16, 'prefix': 'meltdown'}),
  _figure('chain', {'who': 'role2s', 'hand': 'right', 'beats': 6}),
  _figure('shoulder_round', {
    'who': 'role2s',
    'shoulder': 'right',
    'travel': 1.0,
    'beats': 6,
  }),
  _figure('shoulder_round', {
    'who': 'neighbors',
    'shoulder': 'left',
    'travel': 0.75,
    'beats': 4,
  }, progression: true),
]);

/// The Two Gypsies (Caller's Box 10846, Becket CW) as the bridge reads it, flagged on
/// the N1 shoulder round, where the bridge's next-neighbour placement puts
/// it.
final _twoGypsies = _dance('The Two Gypsies', [
  _figure('circle', {'direction': 'left', 'places': 3, 'beats': 6}),
  _figure('swing', {'who': 'neighbors', 'beats': 10}),
  _figure('right_left_through', {'beats': 8}),
  _figure('hey', {
    'length': 'half',
    'pass1': 'role2s',
    'shoulder': 'right',
    'pass2': 'partners',
    'beats': 8,
  }),
  _figure('shoulder_round', {
    'who': 'neighbors',
    'shoulder': 'right',
    'travel': 0.5,
    'beats': 8,
  }, progression: true),
  _figure('shoulder_round', {
    'who': 'nextNeighbors',
    'shoulder': 'left',
    'travel': 0.5,
    'beats': 8,
  }),
  _figure('pass_by', {'who': 'nextRole2s', 'shoulder': 'left', 'beats': 2}),
  _figure('swing', {'who': 'partners', 'beats': 14}),
], shape: 'becketCw');

List<int?> _retriedAt(CompileResult result) => [
  for (final warning in result.warnings)
    if (warning.kind == WarningKind.allemandeWaveRetry) warning.opIndex,
];

void main() {
  group('a shoulder round a quarter from a wave', () {
    // The canonical short wave, neighbours joined right on the sides.
    Formation wave() => _ok(
      const FormShortWaves(centerHand: Hand.left, center: null, sides: null),
      _set(['R1-A . . . L1-A', 'L2-B . . . R2-B']),
    );

    test('turns rigidly from where it stands, as an allemande does', () {
      final start = wave();
      expect(start.toRolesNotation(), ['. R1-A . . L1-A', 'L2-B . . R2-B .']);
      final round = _ok(
        const ShoulderRound(shoulder: Hand.right, turn: 0.75),
        start,
      );
      final allemande = _ok(
        const Allemande(hand: Hand.right, turn: 0.75),
        start,
      );
      expect(round.toRolesNotation(), allemande.toRolesNotation());
      expect(round.toRolesNotation(), ['R1-A . . . L1-A', 'L2-B . . . R2-B']);
    });

    test('the centre pair of the wave turns out of it, as an allemande', () {
      // Refused before (an across-the-set quarter); the Robins in the
      // centre of the wave now turn into the centre column.
      final start = wave();
      const round = ShoulderRound(
        who: WhoSet.role2s,
        shoulder: Hand.left,
        turn: 0.75,
      );
      const allemande = Allemande(
        who: WhoSet.role2s,
        hand: Hand.left,
        turn: 0.75,
      );
      expect(
        _ok(round, start).toRolesNotation(),
        _ok(allemande, start).toRolesNotation(),
      );
    });

    test('with the other shoulder it leaves the wave first, as before', () {
      final start = wave();
      final round = _ok(
        const ShoulderRound(shoulder: Hand.left, turn: 0.75),
        start,
      );
      final fromSettled = _ok(
        const ShoulderRound(shoulder: Hand.left, turn: 0.75),
        normalizeWaveOffsets(start),
      );
      expect(round.toRolesNotation(), fromSettled.toRolesNotation());
    });
  });

  group('the short waves a shoulder round can leave', () {
    test('the Robins across the set step in as the centre', () {
      // New Suspect Reel: the Robins' right shoulder round 1 can end with
      // them joined right in the centre and the neighbours left on the sides.
      const round = ShoulderRound(who: WhoSet.role2s, turn: 1.0);
      final handed = _set(['L2-B . . . R2-B', 'R1-A . . . L1-A']);
      final after = _ok(round, handed);
      final waves = waveReadingAfter(round, handed, after)!;
      expect(waves.toRolesNotation(), ['L2-B . . R2-B .', '. R1-A . . L1-A']);
      for (final id in waves.dancersInRow(0)) {
        expect(waves.stateOf(id).facing, Facing.down);
      }
      for (final id in waves.dancersInRow(1)) {
        expect(waves.stateOf(id).facing, Facing.up);
      }
    });

    test('a quarter shoulder round already lands in a wave', () {
      const round = ShoulderRound(turn: 0.75);
      final handed = _set(['R1-A . . . L1-A', 'L2-B . . . R2-B']);
      expect(waveReadingAfter(round, handed, _ok(round, handed)), isNull);
    });
  });

  group('the short waves a hey can leave', () {
    // After a right and left through, the Robins one on each side.
    Formation handed() => _set(['L1-A . . . R1-A', 'R2-B . . . L2-B']);

    test('a centre-opening half hey is read as three passes', () {
      // Hudson's grid for The Two Gypsies: "WR;PL;MR" ends with the Larks
      // passing in the centre, [[R1-A,0,0,L1-A,0],[0,L2-B,0,0,R2-B]].
      const hey = HeyForFour(pass1: WhoSet.role2s);
      final start = handed();
      final waves = waveReadingAfter(hey, start, _ok(hey, start))!;
      expect(waves.toRolesNotation(), ['R1-A . . L1-A .', '. L2-B . . R2-B']);
    });

    test('a side-opening half hey ends on its centre pass', () {
      // The neighbours pass on the sides first, so the Larks meet in the
      // middle on pass 2 and the Robins on pass 4, and end the hey there.
      const hey = HeyForFour(pass1: WhoSet.neighbors, pass2: WhoSet.role1s);
      final start = _set(['R1-A . . . L1-A', 'L2-B . . . R2-B']);
      final after = _ok(hey, start);
      final waves = waveReadingAfter(hey, start, after)!;
      for (final id in waves.dancers.keys) {
        final from = after.stateOf(id).position;
        expect(
          waves.stateOf(id).position,
          id.role == Role.robin
              ? Position(from.row, from.col == 0 ? 1 : 3)
              : from,
        );
        expect(
          waves.stateOf(id).facing,
          from.row == 0 ? Facing.down : Facing.up,
        );
      }
    });

    test('a ricochet last pass leaves its pair in the centre, uncrossed', () {
      // "Ricochet hey 1/2 (WR;PL;M ricochet)": the Larks meet in the centre
      // on the third pass and go back the way they came, so they stand as
      // the wave's centre on the side they came from (agent's call, at
      // Hudson's asking). Without the ricochet they would have crossed.
      const hey = HeyForFour(pass1: WhoSet.role2s, rico2: true);
      final start = handed();
      final waves = waveReadingAfter(hey, start, _ok(hey, start))!;
      expect(waves.toRolesNotation(), ['R1-A . . L2-B .', '. L1-A . . R2-B']);
    });

    test('nor does a hey the fold moved on from, such as a progression', () {
      // Flagged, the hey's change-over crosses the end couples after it, so
      // the set the fold hands on is not the hey's own (user-ruled 2026-12-02).
      const hey = HeyForFour(pass1: WhoSet.role2s);
      final start = _set([
        'L1-A . . . R1-A',
        'R2-B . . . L2-B',
        'L1-C . . . R1-C',
        'R2-D . . . L2-D',
      ]);
      const flagged = OperationInvocation(hey, progression: true);
      final after = (flagged.apply(start) as Ok<Formation, OpError>).value;
      expect(after, isNot(_ok(hey, start)));
      expect(waveReadingAfter(hey, start, after), isNull);
      // Unflagged, the same hey has its reading.
      expect(waveReadingAfter(hey, start, _ok(hey, start)), isNotNull);
    });

    test('a centre-opening full hey stands its inner pair as the centre', () {
      // Eight passes, the last on the sides: the Robins, who opened in the
      // centre, are back in the inner places and would meet there next, as
      // "Balance wave of four (NL,MR)" after Rick O'Shay's Hay's full
      // ricochet hey has it (agent's call, 2026-12-03).
      const full = HeyForFour(pass1: WhoSet.role2s, length: HeyLength.full);
      final across = handed();
      final waves = waveReadingAfter(full, across, _ok(full, across))!;
      expect(waves.toRolesNotation(), ['L1-A . . R1-A .', '. R2-B . . L2-B']);
    });

    test('a side-opening three-pass hey, ending on the sides, has none', () {
      // Side-opening three passes: side, centre, side.
      const three = HeyForFour(
        pass1: WhoSet.neighbors,
        pass2: WhoSet.role1s,
        length: HeyLength.lessThanHalf,
        meetTarget: WhoSet.nextNeighbors,
      );
      final along = _set(['R1-A . . . L1-A', 'L2-B . . . R2-B']);
      expect(waveReadingAfter(three, along, _ok(three, along)), isNull);
    });

    test('a side-opening full hey ends on its centre pass', () {
      const hey = HeyForFour(
        pass1: WhoSet.neighbors,
        pass2: WhoSet.role1s,
        length: HeyLength.full,
      );
      final start = _set(['R1-A . . . L1-A', 'L2-B . . . R2-B']);
      final after = _ok(hey, start);
      final waves = waveReadingAfter(hey, start, after)!;
      // The Robins, who met second, step in; nobody changes row.
      for (final id in waves.dancers.keys) {
        expect(waves.stateOf(id).row, after.stateOf(id).row);
        final col = waves.stateOf(id).col;
        expect(
          col,
          id.role == Role.robin
              ? (after.stateOf(id).col == 0 ? 1 : 3)
              : after.stateOf(id).col,
        );
      }
    });
  });

  group('the compiler retries from those readings', () {
    test('Cha Cha Chatham: allemande left 1/2, then shoulder round 3/4', () {
      final result = compile(_parse(_chaChaChatham));
      expect(result, isA<Compiled>(), reason: '$result');
      expect(_retriedAt(result), [7]);
    });

    test('New Suspect Reel: shoulder round 1, then shoulder round 3/4', () {
      final result = compile(_parse(_newSuspectReel));
      expect(result, isA<Compiled>(), reason: '$result');
      expect(_retriedAt(result), [6]);
    });

    test('The Two Gypsies: three-pass half hey, then shoulder rounds', () {
      final result = compile(_parse(_twoGypsies));
      expect(result, isA<Compiled>(), reason: '$result');
      expect(_retriedAt(result), [4]);
    });
  });
}
