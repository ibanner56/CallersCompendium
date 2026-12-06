// End crossing (docs/fundamentals.md §10.8, user-ruled 2026-12-01): the
// dancers at the ends with nobody at an N2, N3 or N4 figure's distance dance
// it with each other, tried once over the whole dance after it fails.
import 'package:compendium_rubric/compendium_rubric.dart';
import 'package:compendium_rubric/src/engine/end_effects.dart';
import 'package:test/test.dart';

Map<String, Object?> _fig(String move, Map<String, Object?> params) => {
  'schemaVersion': 1,
  'move': move,
  'params': params,
};

/// Vote With Your Feet (The Caller's Box 10859), as the importer reads it:
/// a grand right and left out to the fourth neighbours and back, an N2
/// swing, and the partner swing as the progression.
List<Map<String, Object?>> _voteWithYourFeet() => [
  _fig('petronella', {'balance': true}),
  _fig('pull_by', {'who': 'neighbors', 'hand': 'left'}),
  _fig('pull_by', {'who': 'nextNeighbors', 'hand': 'right'}),
  _fig('pull_by', {'who': 'thirdNeighbors', 'hand': 'left'}),
  _fig('allemande', {'who': 'fourthNeighbors', 'hand': 'right', 'travel': 1.0}),
  _fig('allemande', {'who': 'fourthNeighbors', 'hand': 'right', 'travel': 1.0}),
  _fig('pull_by', {'who': 'thirdNeighbors', 'hand': 'left'}),
  _fig('swing', {'who': 'nextNeighbors'}),
  _fig('allemande', {'who': 'role1s', 'hand': 'left', 'travel': 1.5}),
  _fig('hey', {
    'length': 'half',
    'pass1': 'partners',
    'shoulder': 'right',
    'pass2': 'role2s',
  }),
  {
    ..._fig('swing', {'who': 'partners', 'prefix': 'balance'}),
    'progression': true,
  },
];

Dance _dance(List<Map<String, Object?>> figures, {String shape = 'becketCw'}) {
  final parsed = parseDance({
    'title': 'end crossing',
    'formation': {'shape': shape},
    'progression': 'single',
    'figures': figures,
  });
  return (parsed as Ok<Dance, DanceParseError>).value;
}

/// The set after the first [figures] figures of Vote With Your Feet.
Formation _after(int figures) {
  final dance = _dance(_voteWithYourFeet());
  var state = dance.instantiate();
  final fold = FigureFold();
  for (var i = 0; i < figures; i++) {
    state =
        (fold.step(dance.figures[i], state, index: i) as Ok<Formation, OpError>)
            .value;
  }
  return state;
}

/// The set after the first two figures: everyone has pulled by their
/// neighbour.
Formation _afterFirstPass() => _after(2);

DancerId _at(Formation f, int row, int col) => f.dancerAt(Position(row, col))!;

/// Mary Cay's Reel (The Caller's Box 10579), as the importer reads it, with
/// the progression on the robins' allemande with the next neighbours.
List<Map<String, Object?>> _maryCaysReel() => [
  _fig('circle', {'direction': 'left', 'places': 3}),
  _fig('pass_through', {
    'where': 'along',
    'shoulder': 'right',
    'who': 'neighbors',
  }),
  _fig('allemande', {'who': 'nextNeighbors', 'hand': 'left', 'travel': 1.0}),
  _fig('swing', {'who': 'neighbors', 'prefix': 'balance'}),
  _fig('long_lines', {}),
  _fig('meanwhile', {
    'figures': [
      {
        'move': 'allemande',
        'params': {'who': 'role2s', 'hand': 'right', 'travel': 0.75},
      },
      {
        'move': 'shift',
        'params': {'who': 'role1s', 'direction': 'left'},
      },
    ],
  }),
  {
    ..._fig('allemande', {'who': 'nextRole2s', 'hand': 'left', 'travel': 0.75}),
    'progression': true,
  },
  _fig('swing', {'who': 'partners', 'prefix': 'balance'}),
];

void main() {
  group('Pass Thru Two', _passThruTwoTests);

  test('Vote With Your Feet compiles, as a plain pass', () {
    // The couples at the ends dancing with each other is expected, so it
    // raises no warning (user-ruled 2026-12-02).
    final dance = _dance(_voteWithYourFeet());
    final result = compile(dance);
    expect(result, isA<Compiled>(), reason: '$result');
    expect(
      triesAnotherReading(DanceOutcome.compiled, result.warnings),
      isFalse,
    );
    // And it is end crossing that gets it through.
    expect(
      withoutWholeDanceRetries(() => compile(dance)),
      isNot(isA<Compiled>()),
    );
  });

  group('on the N2 pass', () {
    const pass = PullByDancers(who: WhoSet.nextNeighbors, hand: Hand.right);

    test('the end couple pulls by each other across the set', () {
      final before = _afterFirstPass();
      final top = (_at(before, 0, 0), _at(before, 0, 4));
      expect(top.$1.coupleIndex, top.$2.coupleIndex, reason: 'a couple');
      final after =
          (withEndCrossing(() => pass.apply(before, progressions: 0))
                  as Ok<Formation, OpError>)
              .value;
      expect(after.dancerAt(const Position(0, 0)), top.$2);
      expect(after.dancerAt(const Position(0, 4)), top.$1);
    });

    test('without end crossing they stand, as before', () {
      final before = _afterFirstPass();
      final after =
          (pass.apply(before, progressions: 0) as Ok<Formation, OpError>).value;
      expect(after.dancerAt(const Position(0, 0)), _at(before, 0, 0));
      expect(after.dancerAt(const Position(0, 4)), _at(before, 0, 4));
    });
  });

  test('an across N2 pass through leaves the end couple as it leaves the '
      'others, not facing back in', () {
    // Facing back into the set ends a pass along it (Pass Thru Two); a pass
    // across ends as everyone else's does (review, 2026-12-02).
    const pass = PassThrough(dir: Direction.across, who: WhoSet.nextNeighbors);
    final before = _afterFirstPass();
    final top = (_at(before, 0, 0), _at(before, 0, 4));
    final result = withEndCrossing(() => pass.apply(before, progressions: 0));
    expect(result, isA<Ok<Formation, OpError>>(), reason: '$result');
    final after = (result as Ok<Formation, OpError>).value;
    expect(after.dancerAt(const Position(0, 0)), top.$2);
    expect(after.stateOf(top.$1).facing, Facing.flexible);
    expect(after.stateOf(top.$2).facing, Facing.flexible);
  });

  test('an N0 figure leaves the end dancers standing', () {
    // Waylaid in Tulsa (The Caller's Box 4960) turns the N0 neighbours 1½ at
    // the ends and compiles only if the end couples stand through it. Run
    // with end crossing on throughout, it must still compile.
    final waylaid = _dance([
      _fig('box_the_gnat', {'who': 'neighbors', 'balance': true}),
      _fig('pull_by', {'who': 'neighbors', 'hand': 'right'}),
      _fig('allemande', {
        'who': 'prevNeighbors',
        'hand': 'left',
        'travel': 1.5,
      }),
      _fig('chain', {'who': 'role1s', 'hand': 'right'}),
      _fig('hey', {
        'length': 'half',
        'pass1': 'role1s',
        'shoulder': 'right',
        'pass2': 'prevNeighbors',
      }),
      _fig('swing', {'who': 'partners', 'prefix': 'balance'}),
      _fig('modifier', {
        'figures': [
          {
            'move': 'slice',
            'params': {'slice': 'left'},
          },
          {
            'move': 'roll_away',
            'params': {'whom': 'partners', 'who': 'role1s'},
          },
        ],
      }),
      {
        ..._fig('star', {'hand': 'left', 'places': 3}),
        'progression': true,
      },
    ], shape: 'dupleImproper');
    expect(compile(waylaid), isA<Compiled>());
    final crossing = withEndCrossing(() => compile(waylaid));
    expect(crossing, isA<Compiled>(), reason: '$crossing');
  });

  test('an allemande once around leaves the end couple in place', () {
    final before = _afterFirstPass();
    const once = Allemande(who: WhoSet.nextNeighbors, turn: 1.0);
    final after =
        (withEndCrossing(() => once.apply(before, progressions: 0))
                as Ok<Formation, OpError>)
            .value;
    expect(after.dancerAt(const Position(0, 0)), _at(before, 0, 0));
    expect(after.dancerAt(const Position(0, 4)), _at(before, 0, 4));
  });

  test('an allemande 1½ trades the end couple\'s places', () {
    final before = _afterFirstPass();
    const half = Allemande(who: WhoSet.nextNeighbors, turn: 1.5);
    final after =
        (withEndCrossing(() => half.apply(before, progressions: 0))
                as Ok<Formation, OpError>)
            .value;
    expect(after.dancerAt(const Position(0, 0)), _at(before, 0, 4));
    expect(after.dancerAt(const Position(0, 4)), _at(before, 0, 0));
  });

  test('on the N3 pass the couples at the top pull by along each side', () {
    // Hudson's positions for Vote With Your Feet: after the N2 pass couple B
    // stands across the top row with couple D below it, and on the N3 pass
    // "Couples B and D then pull by at the top".
    final before = withEndCrossing(() => _after(3));
    final b = (_at(before, 0, 0), _at(before, 0, 4));
    final d = (_at(before, 1, 0), _at(before, 1, 4));
    expect(b.$1.coupleIndex, b.$2.coupleIndex, reason: 'couple B on top');
    const pass = PullByDancers(who: WhoSet.thirdNeighbors, hand: Hand.left);
    final after =
        (withEndCrossing(() => pass.apply(before, progressions: 0))
                as Ok<Formation, OpError>)
            .value;
    expect(after.dancerAt(const Position(0, 0)), d.$1);
    expect(after.dancerAt(const Position(1, 0)), b.$1);
    expect(after.dancerAt(const Position(0, 4)), d.$2);
    expect(after.dancerAt(const Position(1, 4)), b.$2);
  });

  group("in Mary Cay's Reel", () {
    test('it compiles, as a plain pass', () {
      final dance = _dance(_maryCaysReel());
      final result = compile(dance);
      expect(result, isA<Compiled>(), reason: '$result');
      expect(
        triesAnotherReading(DanceOutcome.compiled, result.warnings),
        isFalse,
      );
      // Since its N2 women's allemande is danced one grouping over
      // (fundamentals §10.14) it no longer needs end crossing to compile.
      expect(withoutWholeDanceRetries(() => compile(dance)), isA<Compiled>());
    });

    /// The set after the long lines, and the shift's figure.
    (Formation, Dance) beforeTheShift() {
      final dance = _dance(_maryCaysReel());
      var state = dance.instantiate();
      final fold = FigureFold();
      for (var i = 0; i < 5; i++) {
        state = withEndCrossing(
          () =>
              (fold.step(dance.figures[i], state, index: i)
                      as Ok<Formation, OpError>)
                  .value,
        );
      }
      return (state, dance);
    }

    test('the larks at the ends cross sides in the shift', () {
      final (before, dance) = beforeTheShift();
      final ends = [
        for (final id in before.dancers.keys)
          if (id.role == Role.lark &&
              (before.stateOf(id).row == 0 ||
                  before.stateOf(id).row == before.lastRow))
            id,
      ];
      expect(ends, hasLength(2));
      final after = withEndCrossing(
        () =>
            (FigureFold().step(dance.figures[5], before, index: 5)
                    as Ok<Formation, OpError>)
                .value,
      );
      for (final id in ends) {
        final from = before.stateOf(id).position;
        expect(after.stateOf(id).position.row, from.row, reason: '$id');
        expect(
          after.stateOf(id).position.col,
          isNot(from.col),
          reason: '$id crosses',
        );
        expect(after.stateOf(id).position.isSideColumn, isTrue);
        expect(
          after.stateOf(id).facing,
          before.stateOf(id).facing.reversed,
          reason: '$id faces back into the set',
        );
      }
    });

    test('without end crossing they stand, as before', () {
      final (before, dance) = beforeTheShift();
      final after =
          (FigureFold().step(dance.figures[5], before, index: 5)
                  as Ok<Formation, OpError>)
              .value;
      for (final id in before.dancers.keys) {
        final row = before.stateOf(id).row;
        if (id.role == Role.lark && (row == 0 || row == before.lastRow)) {
          expect(after.stateOf(id).position, before.stateOf(id).position);
        }
      }
    });
  });

  test('a couple swapped by the N2 swing does not trade in a circle ½', () {
    // End crossing's swing with the couples a distance on changes the end
    // couples over and sends them out, as a progression would, so they come
    // back in on the side the change-over gives them and a circle ½ after it
    // leaves them be (§10.7.1; review, 2026-12-02).
    final dance = _dance([
      ..._voteWithYourFeet().take(8),
      _fig('circle', {'direction': 'left', 'places': 2}),
    ]);
    final states = withEndCrossing(() {
      var state = dance.instantiate();
      final fold = FigureFold();
      final out = <Formation>[];
      for (var i = 0; i < dance.figures.length; i++) {
        final step = fold.step(dance.figures[i], state, index: i);
        expect(step, isA<Ok<Formation, OpError>>(), reason: 'figure $i');
        state = (step as Ok<Formation, OpError>).value;
        out.add(state);
      }
      return out;
    });
    final swung = states[7];
    final circled = states[8];
    expect(waitingOutRows(swung), [0, swung.lastRow]);
    for (final row in waitingOutRows(swung)) {
      for (final id in swung.dancersInRow(row)) {
        expect(circled.stateOf(id).position, swung.stateOf(id).position);
      }
    }
    // Everyone in the set did cross, so the trade itself would apply.
    expect(
      mirrorWaitingOut(
        swung,
        circled,
        sentOut: {
          for (final row in waitingOutRows(swung)) ...swung.dancersInRow(row),
        },
      ),
      isNotNull,
    );
  });
}

/// Pass Thru Two (The Caller's Box 1005), as the importer reads it: each pass
/// of A2 names the neighbours it meets, out to N3 and back.
List<Map<String, Object?>> _passThruTwo() {
  Map<String, Object?> pass(String who) =>
      _fig('pass_through', {'where': 'along', 'shoulder': 'right', 'who': who});
  return [
    _fig('circle', {'direction': 'left', 'places': 4}),
    _fig('do_si_do', {'who': 'neighbors'}),
    pass('neighbors'),
    pass('nextNeighbors'),
    _fig('box_the_gnat', {
      'who': 'thirdNeighbors',
      'balance': true,
      'hand': 'right',
    }),
    pass('thirdNeighbors'),
    pass('nextNeighbors'),
    _fig('swing', {'who': 'neighbors'}),
    _fig('chain', {'who': 'role2s', 'hand': 'right'}),
    {
      ..._fig('chain', {'who': 'role2s', 'hand': 'right'}),
      'progression': true,
    },
  ];
}

/// [formation]'s rows, each as the couples' letters and sides from west to
/// east, facing left out: `'R2-B L2-B'`.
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

// Hudson's positions for Pass Thru Two (2026-12-02), figure by figure: at
// the ends the lone couple crosses on the N2 passes, and the two couples at
// each end, with nobody three groupings on, box the gnat and pass through
// each other along the sides.
void _passThruTwoTests() {
  final dance = _dance(_passThruTwo(), shape: 'dupleImproper');

  List<Formation> steps() => withEndCrossing(() {
    var state = dance.instantiate();
    final fold = FigureFold();
    final out = [state];
    for (var i = 0; i < dance.figures.length; i++) {
      state =
          (fold.step(dance.figures[i], state, index: i)
                  as Ok<Formation, OpError>)
              .value;
      out.add(state);
    }
    return out;
  });

  test('Pass Thru Two compiles', () {
    final result = compile(dance);
    expect(result, isA<Compiled>(), reason: '$result');
  });

  test('the N2 pass: the lone end couples cross and face in', () {
    final after = steps()[4];
    expect(_rows(after), [
      'R2-B L2-B',
      'L2-D R2-D',
      'R1-A L1-A',
      'L2-F R2-F',
      'R1-C L1-C',
      'L2-H R2-H',
      'R1-E L1-E',
      'L1-G R1-G',
    ]);
    expect(after.stateOf(const DancerId(1, Role.lark)).facing, Facing.down);
    expect(after.stateOf(const DancerId(6, Role.lark)).facing, Facing.up);
  });

  test('the N3 box the gnat: the end couples trade along the sides', () {
    final after = steps()[5];
    // B and D trade rows at the top and end facing each other.
    expect(after.stateOf(const DancerId(3, Role.lark)).facing, Facing.down);
    expect(after.stateOf(const DancerId(1, Role.robin)).facing, Facing.up);
    expect(_rows(after), [
      'L2-D R2-D',
      'R2-B L2-B',
      'L2-F R2-F',
      'R1-A L1-A',
      'L2-H R2-H',
      'R1-C L1-C',
      'L1-G R1-G',
      'R1-E L1-E',
    ]);
  });

  test('the N3 and N2 passes back leave everyone beside N1', () {
    final all = steps();
    expect(_rows(all[6]), [
      'R2-B L2-B',
      'L2-D R2-D',
      'R1-A L1-A',
      'L2-F R2-F',
      'R1-C L1-C',
      'L2-H R2-H',
      'R1-E L1-E',
      'L1-G R1-G',
    ]);
    expect(_rows(all[7]), [
      'L2-B R2-B',
      'R1-A L1-A',
      'L2-D R2-D',
      'R1-C L1-C',
      'L2-F R2-F',
      'R1-E L1-E',
      'L2-H R2-H',
      'R1-G L1-G',
    ]);
  });
}
