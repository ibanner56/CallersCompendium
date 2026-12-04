// The Ring of Power (docs/fundamentals.md §10.9, user-ruled 2026-12-02): a
// reach leaves the dancers in the ring it reached, until a pass through
// along the set walks them into the other one; tried once over the whole
// dance after it fails.
import 'dart:io';

import 'package:compendium_rubric/compendium_rubric.dart';
import 'package:compendium_rubric/src/engine/end_effects.dart';
import 'package:test/test.dart';

Map<String, Object?> _fig(String move, Map<String, Object?> params) => {
  'schemaVersion': 1,
  'move': move,
  'params': params,
};

/// The Hobbit (The Caller's Box 1197), as the importer reads it.
Dance _hobbit() {
  final parsed = parseDance({
    'title': 'The Hobbit',
    'form': 'contra',
    'formation': {'shape': 'dupleImproper'},
    'progression': 'single',
    'figures': [
      _fig('box_the_gnat', {'who': 'neighbors', 'balance': true}),
      _fig('pull_by', {'who': 'neighbors', 'hand': 'right'}),
      _fig('allemande', {
        'who': 'prevNeighbors',
        'hand': 'left',
        'travel': 1.25,
      }),
      _fig('allemande', {'who': 'role2s', 'hand': 'right', 'travel': 1.5}),
      _fig('swing', {'who': 'partners'}),
      _fig('circle', {'direction': 'left', 'places': 3}),
      _fig('pass_through', {'where': 'along', 'who': 'prevNeighbors'}),
      _fig('swing', {'who': 'neighbors'}),
      _fig('long_lines', const {}),
      {
        ..._fig('star', {'hand': 'left', 'places': 4}),
        'progression': true,
      },
    ],
  });
  if (parsed is! Ok<Dance, DanceParseError>) throw StateError('$parsed');
  return parsed.value;
}

/// Elevenses (The Caller's Box 6939), as the importer reads it.
Dance _elevenses() {
  Map<String, Object?> pass(String who) =>
      _fig('pass_through', {'where': 'along', 'who': who});
  final parsed = parseDance({
    'title': 'Elevenses',
    'form': 'contra',
    'formation': {'shape': 'dupleImproper'},
    'progression': 'single',
    'figures': [
      _fig('do_si_do', {'who': 'neighbors'}),
      _fig('swing', {'who': 'neighbors'}),
      _fig('circle', {'direction': 'left', 'places': 2}),
      pass('neighbors'),
      _fig('circle', {'direction': 'left', 'places': 2}),
      pass('nextNeighbors'),
      _fig('star', {'hand': 'right', 'places': 3}),
      _fig('turn_alone', {'who': 'role1s'}),
      _fig('swing', {'who': 'partners'}),
      _fig('chain', {'who': 'role2s', 'hand': 'right'}),
      {
        ..._fig('star', {'hand': 'left', 'places': 4}),
        'progression': true,
      },
    ],
  });
  if (parsed is! Ok<Dance, DanceParseError>) throw StateError('$parsed');
  return parsed.value;
}

/// A made-up dance with [figures], read as the importer reads one.
Dance _dance(List<Map<String, Object?>> figures) {
  final parsed = parseDance({
    'title': 'made up',
    'form': 'contra',
    'formation': {'shape': 'dupleImproper'},
    'progression': 'single',
    'figures': figures,
  });
  if (parsed is! Ok<Dance, DanceParseError>) throw StateError('$parsed');
  return parsed.value;
}

/// [dance] folded under the Ring of Power: the set after each figure, up to
/// and including the first refusal.
List<Result<Formation, OpError>> _foldInRing(Dance dance) =>
    withRingOfPower(() {
      var state = dance.instantiate();
      final fold = FigureFold();
      final out = <Result<Formation, OpError>>[];
      for (var i = 0; i < dance.figures.length; i++) {
        final step = fold.step(dance.figures[i], state, index: i);
        out.add(step);
        if (step is! Ok<Formation, OpError>) break;
        state = step.value;
      }
      return out;
    });

/// [formation]'s rows, each as the dancers in it from west to east.
List<String> _rows(Formation formation) => [
  for (var row = 0; row < formation.rowCount; row++)
    [
      for (var col = 0; col < kColumnCount; col++)
        if (formation.dancerAt(Position(row, col)) case final id?)
          '${id.role == Role.lark ? 'L' : 'R'}'
              '${formation.stateOf(id).number == CoupleNumber.one ? 1 : 2}'
              '-${String.fromCharCode(0x41 + id.coupleIndex)}',
    ].join(' '),
];

void main() {
  final dance = _hobbit();

  /// The set after each figure, folded with the Ring of Power on.
  List<Formation> steps() => withRingOfPower(() {
    var state = dance.instantiate();
    final fold = FigureFold();
    final out = [state];
    for (var i = 0; i < dance.figures.length; i++) {
      final step = fold.step(dance.figures[i], state, index: i);
      expect(step, isA<Ok<Formation, OpError>>(), reason: 'figure $i: $step');
      state = (step as Ok<Formation, OpError>).value;
      out.add(state);
    }
    return out;
  });

  test('The Hobbit compiles', () {
    final result = compile(dance);
    expect(result, isA<Compiled>(), reason: '$result');
  });

  test('without it the dance does not get through', () {
    var state = dance.instantiate();
    final fold = FigureFold();
    Result<Formation, OpError>? refused;
    for (var i = 0; i < dance.figures.length; i++) {
      final step = fold.step(dance.figures[i], state, index: i);
      if (step is Err<Formation, OpError>) {
        refused = step;
        break;
      }
      state = (step as Ok<Formation, OpError>).value;
    }
    expect(refused, isNotNull);
  });

  // Hudson's positions for The Hobbit (2026-12-02), figure by figure.
  test("the women's allemande is danced in the N0 ring", () {
    expect(_rows(steps()[4]), [
      'R1-A L1-A',
      'L2-B R1-C',
      'R2-B L1-C',
      'L2-D R1-E',
      'R2-D L1-E',
      'L2-F R2-F',
    ]);
  });

  test('the circle is too, and the N0 pass through walks them back', () {
    final all = steps();
    expect(_rows(all[6]), [
      'R1-A L1-A',
      'R1-C L1-C',
      'L2-B R2-B',
      'R1-E L1-E',
      'L2-D R2-D',
      'L2-F R2-F',
    ]);
    expect(_rows(all[7]), [
      'R1-A L1-A',
      'L2-B R2-B',
      'R1-C L1-C',
      'L2-D R2-D',
      'R1-E L1-E',
      'L2-F R2-F',
    ]);
    // The N1 swing is then with the original neighbours.
    expect(_rows(all[8]), [
      'L2-B R2-B',
      'R1-A L1-A',
      'L2-D R2-D',
      'R1-C L1-C',
      'L2-F R2-F',
      'R1-E L1-E',
    ]);
  });

  test('a hands four never holds two couples of the same number', () {
    // A progression danced while the set stands in the N0 ring leaves it
    // marked in the wrong one: the top hands four would hold the 1s of A and
    // of C (review of the Ring of Power, 2026-12-02; Paper Lantern compiled
    // that way).
    final folded = _foldInRing(
      _dance([
        _fig('allemande', {
          'who': 'prevNeighbors',
          'hand': 'left',
          'travel': 1.0,
        }),
        {
          ..._fig('pass_through', {'where': 'along'}),
          'progression': true,
        },
        _fig('allemande', {'who': 'neighbors', 'hand': 'left', 'travel': 0.5}),
      ]),
    );
    expect(folded, hasLength(2));
    final refused = folded.last;
    expect(refused, isA<Err<Formation, OpError>>());
    expect(
      (refused as Err<Formation, OpError>).error.kind,
      ErrorKind.unresolvableDancerSet,
    );
    // The check itself is silent on a set whose hands fours are whole.
    final first = (folded.first as Ok<Formation, OpError>).value;
    expect(sameNumberHandsFour(first), isNull);
  });

  test('couples piled up at an end mid-dance are not refused', () {
    // Sleepless at Pinewoods reaches out to the fourth neighbours and back,
    // so for a few figures two couples of one number stand at an end, as
    // they do in a plain compile. Only a progression's change-over is
    // checked (review of the Ring of Power, 2026-12-02), so under the ring
    // every figure before its progression is danced.
    final parsed = parseDanceJson(
      File('test/golden/sleepless_at_pinewoods.json').readAsStringSync(),
    );
    final dance = (parsed as Ok<Dance, DanceParseError>).value;
    final progression = dance.figures.indexWhere((f) => f.progression);
    final folded = _foldInRing(dance);
    expect(folded.length, greaterThan(progression));
    expect(
      folded.take(progression),
      everyElement(isA<Ok<Formation, OpError>>()),
    );
  });

  test('a chain after a reach danced where the set stood stays there', () {
    // The N0 do-si-do, with the set still in the N0 ring the allemande
    // found, is danced where it stands. The chain after it is danced in that
    // ring too, not one phase over as a chain after a reach is without the
    // ring (§10.3.0).
    final dance = _dance([
      _fig('allemande', {
        'who': 'prevNeighbors',
        'hand': 'left',
        'travel': 1.0,
      }),
      _fig('do_si_do', {'who': 'prevNeighbors'}),
      _fig('chain', {'who': 'role2s', 'hand': 'right'}),
    ]);
    final folded = _foldInRing(dance);
    expect(folded, hasLength(3));
    final chained = folded.last;
    expect(chained, isA<Ok<Formation, OpError>>(), reason: '$chained');
    expect(_rows((chained as Ok<Formation, OpError>).value), [
      'R1-A L1-A',
      'L2-B R1-C',
      'R2-B L1-C',
      'L2-D R1-E',
      'R2-D L1-E',
      'L2-F R2-F',
    ]);
  });

  group('Elevenses', () {
    final elevenses = _elevenses();

    test('compiles', () {
      final result = compile(elevenses);
      expect(result, isA<Compiled>(), reason: '$result');
    });

    test('a pass through with the neighbours walks into the N2 ring', () {
      // Hudson's positions (2026-12-02): after "Pass through along" with the
      // neighbours the couples at the ends are out, and the circle after it
      // is with N2.
      final state = withRingOfPower(() {
        var state = elevenses.instantiate();
        final fold = FigureFold();
        for (var i = 0; i < 4; i++) {
          state =
              (fold.step(elevenses.figures[i], state, index: i)
                      as Ok<Formation, OpError>)
                  .value;
        }
        return state;
      });
      expect(waitingOutRows(state), [0, state.lastRow]);
      expect(_rows(state).first, 'R2-B L2-B');
    });

    test('the couples sent out trade sides in the circle ½', () {
      // Hudson's positions (2026-12-02), figures 5 to 10: the couples out at
      // the ends trade sides as everyone in the set crosses in the circle
      // left ½, and come back in on those sides (§10.7.1).
      final folded = _foldInRing(elevenses);
      List<String> rowsAfter(int figure) =>
          _rows((folded[figure - 1] as Ok<Formation, OpError>).value);
      expect(rowsAfter(4), [
        'R2-B L2-B',
        'L1-A R1-A',
        'R2-D L2-D',
        'L1-C R1-C',
        'R2-F L2-F',
        'L1-E R1-E',
      ]);
      expect(rowsAfter(5), [
        'L2-B R2-B',
        'L2-D R2-D',
        'R1-A L1-A',
        'L2-F R2-F',
        'R1-C L1-C',
        'R1-E L1-E',
      ]);
      expect(rowsAfter(6), [
        'L2-B R2-B',
        'R1-A L1-A',
        'L2-D R2-D',
        'R1-C L1-C',
        'L2-F R2-F',
        'R1-E L1-E',
      ]);
      expect(rowsAfter(7), [
        'R2-B L1-A',
        'L2-B R1-A',
        'R2-D L1-C',
        'L2-D R1-C',
        'R2-F L1-E',
        'L2-F R1-E',
      ]);
      // The turn alone moves nobody.
      expect(rowsAfter(8), rowsAfter(7));
      expect(rowsAfter(9), [
        'L2-B R1-A',
        'R2-B L1-A',
        'L2-D R1-C',
        'R2-D L1-C',
        'L2-F R1-E',
        'R2-F L1-E',
      ]);
      expect(rowsAfter(10), [
        'L2-B R2-B',
        'R1-A L1-A',
        'L2-D R2-D',
        'R1-C L1-C',
        'L2-F R2-F',
        'R1-E L1-E',
      ]);
    });
  });

  group('the circle ½ trade is all or nothing', () {
    // Elevenses after its N1 pass through, both end couples out, and the set
    // its circle left ½ leaves before any trade.
    final dance = _elevenses();
    final (before, after) = withRingOfPower(() {
      var state = dance.instantiate();
      final fold = FigureFold();
      for (var i = 0; i < 4; i++) {
        state =
            (fold.step(dance.figures[i], state, index: i)
                    as Ok<Formation, OpError>)
                .value;
      }
      final circled =
          (dance.figures[4].operation.apply(state, progressions: 0)
                  as Ok<Formation, OpError>)
              .value;
      return (state, circled);
    });
    Set<DancerId> outIn(Formation formation, List<int> rows) => {
      for (final row in rows) ...formation.dancersInRow(row),
    };

    test('both ends sent out: both trade', () {
      final mirrored = mirrorWaitingOut(
        before,
        after,
        sentOut: outIn(before, [0, before.lastRow]),
      );
      expect(mirrored, isNotNull);
      expect(_rows(mirrored!).first, 'L2-B R2-B');
      expect(_rows(mirrored).last, 'R1-E L1-E');
    });

    test('one end changed over instead: neither trades', () {
      expect(
        mirrorWaitingOut(before, after, sentOut: outIn(before, [0])),
        isNull,
      );
    });

    test('a waiting row of one dancer: neither trades', () {
      // The top row's robin taken off the floor, so it holds one dancer.
      final robin = before
          .dancersInRow(0)
          .firstWhere((id) => id.role == Role.robin);
      Formation without(Formation formation) => Formation(
        type: formation.type,
        rowCount: formation.rowCount,
        dancers: {
          for (final id in formation.dancers.keys)
            if (id != robin) id: formation.stateOf(id),
        },
      );
      final lone = without(before);
      expect(waitingOutRows(lone), [0, lone.lastRow]);
      expect(
        mirrorWaitingOut(
          lone,
          without(after),
          sentOut: outIn(lone, [0, lone.lastRow]),
        ),
        isNull,
      );
    });
  });

  group('the couples sent out stand still', () {
    // Elevenses up to its N1 pass through, which sends the end couples out,
    // then [figure] in place of its circle left ½.
    List<Formation> sentOutThen(Map<String, Object?> figure) {
      final dance = _dance([
        _fig('do_si_do', {'who': 'neighbors'}),
        _fig('swing', {'who': 'neighbors'}),
        _fig('circle', {'direction': 'left', 'places': 2}),
        _fig('pass_through', {'where': 'along', 'who': 'neighbors'}),
        figure,
      ]);
      final folded = _foldInRing(dance);
      expect(folded, hasLength(5));
      expect(folded, everyElement(isA<Ok<Formation, OpError>>()));
      return [
        for (final step in folded.skip(3))
          (step as Ok<Formation, OpError>).value,
      ];
    }

    test('in a circle that does not take everyone across', () {
      final [before, after] = sentOutThen(
        _fig('circle', {'direction': 'left', 'places': 3}),
      );
      expect(waitingOutRows(before), [0, before.lastRow]);
      for (final row in waitingOutRows(before)) {
        expect(_rows(after)[row], _rows(before)[row]);
      }
    });

    test('in a figure other than a circle that takes everyone across', () {
      final [before, after] = sentOutThen(
        _fig('right_left_through', {'who': 'neighbors'}),
      );
      expect(waitingOutRows(before), [0, before.lastRow]);
      for (final row in waitingOutRows(before)) {
        expect(_rows(after)[row], _rows(before)[row]);
      }
      // Everyone in the set did cross, so a circle's trade would apply.
      expect(
        mirrorWaitingOut(
          before,
          after,
          sentOut: {
            for (final row in waitingOutRows(before))
              ...before.dancersInRow(row),
          },
        ),
        isNotNull,
      );
    });
  });

  test('a couple out after a change-over does not trade in a circle ½', () {
    // The change-over decides which side a couple coming back in stands on
    // (§10.3.2), so only couples a figure other than a progression sent out
    // mirror the circle (agent's call, 2026-12-02: mirroring these too lost
    // 29 dances).
    final dance = _dance([
      {
        ..._fig('pass_through', {'where': 'along'}),
        'progression': true,
      },
      _fig('circle', {'direction': 'left', 'places': 2}),
    ]);
    final state = dance.instantiate();
    final fold = FigureFold();
    final progressed =
        (fold.step(dance.figures[0], state, index: 0) as Ok<Formation, OpError>)
            .value;
    expect(waitingOutRows(progressed), isNotEmpty);
    final circled =
        (fold.step(dance.figures[1], progressed, index: 1)
                as Ok<Formation, OpError>)
            .value;
    for (final row in waitingOutRows(progressed)) {
      expect(_rows(circled)[row], _rows(progressed)[row]);
    }
    // The in-set dancers did all cross, so the trade itself would apply.
    expect(
      mirrorWaitingOut(
        progressed,
        circled,
        sentOut: {
          for (final row in waitingOutRows(progressed))
            ...progressed.dancersInRow(row),
        },
      ),
      isNotNull,
    );
  });

  test('a pass through out of short waves settles the end rows it leaves '
      '(fundamentals §8.5.11)', () {
    final wave = const FormShortWaves(centerHand: Hand.left)
        .apply(
          parseRolesNotation(const [
            'R1-A . . . L1-A',
            'L2-B . . . R2-B',
            'R1-C . . . L1-C',
            'L2-D . . . R2-D',
          ], type: FormationType.dupleImproper),
        )
        .valueOrNull!;
    final walked = withRingOfPower(
      () => const PassThrough().apply(wave).valueOrNull!,
    );
    // Rows 0 and 3 are outside every hands four in the phase the pass walked
    // into, so they stand on the side lines; rows 1 and 2 keep the wave.
    final rows = walked.toRolesNotation();
    expect(rows.first, matches(RegExp(r'^\S+ \. \. \. \S+$')));
    expect(rows.last, matches(RegExp(r'^\S+ \. \. \. \S+$')));
    expect(rows[1], isNot(matches(RegExp(r'^\S+ \. \. \. \S+$'))));
  });
}
