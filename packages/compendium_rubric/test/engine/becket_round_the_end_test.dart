// A Becket couple that goes round an end in the lines, without ever standing
// across the end row, takes the number of the line it has joined
// (`docs/fundamentals.md` §10.2.5). Hudson, 2026-12-22, on the dances that
// passed only because 1/2 numbers are not compared, chose to fix each route
// by which a number goes wrong where it happens. Reading the turn off the
// hands fours, only while a progression is held, leaving the hold alone, and
// compiling a dance that then fails once more with the numbers as danced,
// are the agent's calls.
import 'package:compendium_rubric/compendium_rubric.dart';
import 'package:test/test.dart';

/// A Becket set from role notation, one string per row (`L2-B . . . R1-A`), a
/// trailing `*` marking a dancer waiting out.
Formation _set(FormationType type, List<String> rows) {
  final start = startingFormation(type, handsFour: rows.length ~/ 2);
  final updates = <DancerId, DancerState>{};
  for (var row = 0; row < rows.length; row++) {
    final cells = rows[row].split(' ');
    expect(cells, hasLength(kColumnCount), reason: rows[row]);
    for (var col = 0; col < cells.length; col++) {
      final match = RegExp(
        r'^([LR])([12])-([A-Z])(\*?)$',
      ).firstMatch(cells[col]);
      if (match == null) {
        expect(cells[col], '.', reason: rows[row]);
        continue;
      }
      final id = DancerId(
        match.group(3)!.codeUnitAt(0) - 0x41,
        match.group(1) == 'L' ? Role.lark : Role.robin,
      );
      updates[id] = start
          .stateOf(id)
          .copyWith(
            position: Position(row, col),
            number: match.group(2) == '1' ? CoupleNumber.one : CoupleNumber.two,
            waitingOut: match.group(4) == '*',
          );
    }
  }
  expect(
    updates,
    hasLength(start.dancers.length),
    reason: 'every dancer placed',
  );
  return start.withUpdates(updates);
}

/// Composition 95 (Caller's Box #14639), Becket CW, Double: each role chains
/// on the left diagonal in turn, and the couple at the end of each line has
/// nobody on its diagonal either time.
Map<String, Object?> _composition95({
  List<int> flagged = const [2, 7],
  List<Map<String, Object?>> last = const [
    {
      'move': 'right_left_through',
      'params': {'beats': 8},
    },
  ],
}) {
  final figures = <Map<String, Object?>>[
    {
      'move': 'long_lines',
      'params': {'beats': 8},
    },
    {
      'move': 'allemande',
      'params': {'who': 'partners', 'hand': 'left', 'travel': 1.5},
    },
    {
      'move': 'chain',
      'params': {'who': 'role1s', 'hand': 'right', 'where': 'leftDiagonal'},
    },
    {
      'move': 'star',
      'params': {'hand': 'left', 'places': 4, 'grip': 'handsAcross'},
    },
    {
      'move': 'allemande',
      'params': {'who': 'role2s', 'hand': 'left', 'travel': 1.0},
    },
    {
      'move': 'swing',
      'params': {'who': 'nextNeighbors'},
    },
    {
      'move': 'chain',
      'params': {'who': 'role2s', 'hand': 'right', 'where': 'leftDiagonal'},
    },
    ...last,
  ];
  return {
    'title': 'Composition 95',
    'form': 'contra',
    'formation': {'shape': 'becketCw'},
    'progression': 'double',
    'figures': [
      for (var i = 0; i < figures.length; i++)
        {...figures[i], if (flagged.contains(i)) 'progression': true},
    ],
  };
}

/// The index of Composition 95's second diagonal chain, the robins', after
/// which every couple stands whole in the lines again.
const _robinsChain = 6;

/// Dance of the Honeybee (Caller's Box #6054), Becket CCW, Double: the
/// robins chain on the left diagonal and the larks turn the next larks.
Map<String, Object?> get _honeybee => {
  'title': 'Dance of the Honeybee',
  'form': 'contra',
  'formation': {'shape': 'becketCcw'},
  'progression': 'double',
  'figures': [
    {
      'move': 'right_left_through',
      'params': {'beats': 8},
    },
    {
      'move': 'chain',
      'params': {'who': 'role2s', 'hand': 'right', 'where': 'leftDiagonal'},
    },
    {
      'move': 'shoulder_round',
      'params': {'who': 'role2s', 'shoulder': 'right', 'travel': 1.0},
      'progression': true,
    },
    {
      'move': 'swing',
      'params': {'who': 'nextNeighbors'},
    },
    {
      'move': 'long_lines',
      'params': {'beats': 8},
    },
    {
      'move': 'allemande',
      'params': {'who': 'nextRole1s', 'hand': 'left', 'travel': 1.5},
    },
    {
      'move': 'swing',
      'params': {'who': 'partners', 'prefix': 'meltdown'},
      'progression': true,
    },
  ],
};

Dance _parse(Map<String, Object?> record) =>
    (parseDance(record) as Ok<Dance, DanceParseError>).value;

/// The number each couple holds, by letter. Both partners must hold it.
Map<String, String> _numbers(Formation formation) {
  final held = <String, Set<String>>{};
  for (final MapEntry(:key, :value) in formation.dancers.entries) {
    held.putIfAbsent(key.coupleLetter, () => {}).add(value.number.label);
  }
  return {
    for (final MapEntry(:key, :value) in held.entries)
      key: () {
        expect(value, hasLength(1), reason: 'couple $key holds one number');
        return value.single;
      }(),
  };
}

/// A Becket set with a whole couple across each end row and every other
/// couple across its own row, as a set stands when a held change-over can
/// run.
Formation _acrossTheEnds() => _set(FormationType.becketCw, [
  'R2-B . . . L2-B',
  'L2-D . . . R2-D',
  'R1-A . . . L1-A',
  'L2-F . . . R2-F',
  'R1-C . . . L1-C',
  'L2-H . . . R2-H',
  'R1-E . . . L1-E',
  'L1-G . . . R1-G',
]);

/// One figure that moves nobody, flagged as the progression or not.
OperationInvocation _longLines({required bool flagged}) => _parse({
  'title': 'Long lines',
  'form': 'contra',
  'formation': {'shape': 'becketCw'},
  'progression': 'single',
  'figures': [
    {
      'move': 'long_lines',
      'params': {'beats': 8},
      if (flagged) 'progression': true,
    },
  ],
}).figures.single;

Formation _stepped(
  FigureFold fold,
  OperationInvocation figure,
  Formation on,
  int index,
) {
  final step = fold.step(figure, on, index: index);
  expect(step, isA<Ok<Formation, OpError>>(), reason: '$step');
  return (step as Ok<Formation, OpError>).value;
}

/// Bubba's Dance #2 (Caller's Box #1565), Becket CW, Double, with its
/// progressions marked on the second circle and the partner swing. With the
/// couple round each end renumbered its last pass through, with the third
/// neighbours, is refused: the distance check skips a hands four that is not
/// two 1s and two 2s, so it is made there only once the numbers are right.
Map<String, Object?> get _bubbas2 => {
  'title': "Bubba's Dance #2",
  'form': 'contra',
  'formation': {'shape': 'becketCw'},
  'progression': 'double',
  'figures': [
    {
      'move': 'circle',
      'params': {'direction': 'left', 'places': 3, 'beats': 6},
    },
    {
      'move': 'pass_through',
      'params': {
        'where': 'along',
        'shoulder': 'right',
        'who': 'neighbors',
        'beats': 2,
      },
    },
    {
      'move': 'swing',
      'params': {'who': 'nextNeighbors', 'beats': 8},
    },
    {
      'move': 'hey',
      'params': {
        'length': 'full',
        'pass1': 'role2s',
        'shoulder': 'right',
        'pass2': 'partners',
        'beats': 16,
      },
    },
    {
      'move': 'do_si_do',
      'params': {'who': 'thirdNeighbors', 'beats': 8},
    },
    {
      'move': 'star',
      'params': {'hand': 'left', 'places': 4, 'beats': 8},
    },
    {
      'move': 'circle',
      'params': {'direction': 'left', 'places': 3, 'beats': 6},
      'progression': true,
    },
    {
      'move': 'pass_through',
      'params': {
        'where': 'across',
        'shoulder': 'right',
        'who': 'thirdNeighbors',
        'beats': 2,
      },
    },
    {
      'move': 'swing',
      'params': {'who': 'partners', 'beats': 8},
      'progression': true,
    },
  ],
};

/// [dance] folded figure by figure, with the fold and each state it left.
({FigureFold fold, List<Formation> after}) _folded(Dance dance) {
  final fold = FigureFold();
  var state = dance.instantiate();
  final after = <Formation>[];
  for (var i = 0; i < dance.figures.length; i++) {
    final step = fold.step(dance.figures[i], state, index: i);
    expect(step, isA<Ok<Formation, OpError>>(), reason: 'figure $i: $step');
    state = (step as Ok<Formation, OpError>).value;
    after.add(state);
  }
  return (fold: fold, after: after);
}

void main() {
  group('becketCouplesRoundTheEnds', () {
    // Becket CW: the 2s' line travels up and the 1s' line down, so 2s pile
    // up at the top and 1s at the bottom. Here everyone has crossed the set,
    // as after Composition 95's two diagonal chains: 1s stand on the west
    // line. Couple B never left the top of the west line, couple G the
    // bottom of the east.
    final crossed = [
      'R2-B . . . R2-D',
      'L2-B . . . L2-D',
      'L1-A . . . R2-F',
      'R1-A . . . L2-F',
      'L1-C . . . R2-H',
      'R1-C . . . L2-H',
      'L1-E . . . R1-G',
      'R1-E . . . L1-G',
    ];

    test('the couple on the other number\'s line takes it, at each end', () {
      final before = _set(FormationType.becketCw, crossed);
      final after = becketCouplesRoundTheEnds(before)!;
      expect(_numbers(after), {
        'A': '1',
        'B': '1',
        'C': '1',
        'D': '2',
        'E': '1',
        'F': '2',
        'G': '2',
        'H': '2',
      }, reason: 'only B, on the 1s\' line, and G, on the 2s\', change');
      // Only numbers change: nobody moves, turns or is marked waiting out.
      for (final MapEntry(:key, :value) in after.dancers.entries) {
        final was = before.stateOf(key);
        expect(value.copyWith(number: was.number), was, reason: '$key');
      }
    });

    test('an Indecent Becket set is read the same way', () {
      // Couples stand in the lines there too, each crossed.
      final after = becketCouplesRoundTheEnds(
        _set(FormationType.indecentBecketCw, crossed),
      )!;
      expect(_numbers(after)['B'], '1');
      expect(_numbers(after)['G'], '2');
      expect(_numbers(after)['D'], '2');
      expect(_numbers(after)['E'], '1');
    });

    test('the lines are read off the set, not off the formation', () {
      // The same set with nobody crossed over: 2s on the west line, as the
      // formation starts. The couples that went round the ends now stand
      // east at the top and west at the bottom.
      final after = becketCouplesRoundTheEnds(
        _set(FormationType.becketCw, [
          'L2-D . . . R2-B',
          'R2-D . . . L2-B',
          'L2-F . . . R1-A',
          'R2-F . . . L1-A',
          'L2-H . . . R1-C',
          'R2-H . . . L1-C',
          'L1-G . . . R1-E',
          'R1-G . . . L1-E',
        ]),
      )!;
      expect(_numbers(after)['B'], '1');
      expect(_numbers(after)['D'], '2');
      expect(_numbers(after)['G'], '2');
      expect(_numbers(after)['E'], '1');
    });

    test('Becket CCW is the mirror: 1s pile up at the top', () {
      final after = becketCouplesRoundTheEnds(
        _set(FormationType.becketCcw, [
          'L1-A . . . R1-C',
          'R1-A . . . L1-C',
          'L2-B . . . R1-E',
          'R2-B . . . L1-E',
          'L2-D . . . R2-F',
          'R2-D . . . L2-F',
        ]),
      )!;
      expect(_numbers(after), {
        'A': '2',
        'B': '2',
        'C': '1',
        'D': '2',
        'E': '1',
        'F': '1',
      });
    });

    test('each hands four in from the end is read, up to the first '
        'holding one of each', () {
      // A Quadruple's two places: two couples have gone round each end.
      final after = becketCouplesRoundTheEnds(
        _set(FormationType.becketCw, [
          'L2-F . . . R2-D',
          'R2-F . . . L2-D',
          'L2-H . . . R2-B',
          'R2-H . . . L2-B',
          'L2-J . . . R1-A',
          'R2-J . . . L1-A',
          'L1-I . . . R1-C',
          'R1-I . . . L1-C',
          'L1-G . . . R1-E',
          'R1-G . . . L1-E',
        ]),
      )!;
      expect(_numbers(after), {
        'A': '1',
        'B': '1',
        'C': '1',
        'D': '1',
        'E': '1',
        'F': '2',
        'G': '2',
        'H': '2',
        'I': '2',
        'J': '2',
      });
    });

    test('a couple waiting out across the end row is passed over', () {
      // A Triple: one couple still stands out across each end, and the
      // hands four beside it holds a couple that has gone round.
      final after = becketCouplesRoundTheEnds(
        _set(FormationType.becketCw, [
          'R1-D* . . . L1-D*',
          'L2-F . . . R2-B',
          'R2-F . . . L2-B',
          'L2-H . . . R1-A',
          'R2-H . . . L1-A',
          'L1-G . . . R1-C',
          'R1-G . . . L1-C',
          'L2-E* . . . R2-E*',
        ]),
      )!;
      expect(_numbers(after)['B'], '1');
      expect(_numbers(after)['G'], '2');
      expect(_numbers(after)['F'], '2');
      expect(_numbers(after)['C'], '1');
    });

    test('nothing when no hands four holds one couple of each', () {
      // Two hands fours, each of one number: nothing says which line the 1s
      // stand on.
      expect(
        becketCouplesRoundTheEnds(
          _set(FormationType.becketCw, [
            'L2-B . . . R2-D',
            'R2-B . . . L2-D',
            'L1-A . . . R1-C',
            'R1-A . . . L1-C',
          ]),
        ),
        isNull,
      );
    });

    test('nothing when the hands fours disagree about the lines', () {
      expect(
        becketCouplesRoundTheEnds(
          _set(FormationType.becketCw, [
            'L2-B . . . R2-D',
            'R2-B . . . L2-D',
            'L1-A . . . R2-F',
            'R1-A . . . L2-F',
            'L2-H . . . R1-C',
            'R2-H . . . L1-C',
            'L1-E . . . R1-G',
            'R1-E . . . L1-G',
          ]),
        ),
        isNull,
      );
    });

    test('nothing for the number that does not run off that end', () {
      // Two 1s couples at the top of a Becket CW set and two 2s at the
      // bottom: 1s travel down and 2s up, so neither has gone round.
      expect(
        becketCouplesRoundTheEnds(
          _set(FormationType.becketCw, [
            'L1-A . . . R1-C',
            'R1-A . . . L1-C',
            'L2-B . . . R1-E',
            'R2-B . . . L1-E',
            'L2-D . . . R2-F',
            'R2-D . . . L2-F',
          ]),
        ),
        isNull,
      );
    });

    test('nothing while the end hands four holds a split couple', () {
      // As after Composition 95's first diagonal chain: the larks have gone
      // on and their partners have not.
      expect(
        becketCouplesRoundTheEnds(
          _set(FormationType.becketCw, [
            'R2-B . . . L2-D',
            'L2-B . . . R1-A',
            'R2-D . . . L2-F',
            'L1-A . . . R1-C',
            'R2-F . . . L1-E',
            'L1-C . . . R1-E',
          ]),
        ),
        isNull,
      );
    });

    test('the walk in stops at a hands four that is not two couples in '
        'the lines', () {
      // The top hands four holds couples B and C standing across the set,
      // so the two 2s couples below it are not reached from the top. At the
      // bottom couple E, on the 2s' line, has gone round.
      final after = becketCouplesRoundTheEnds(
        _set(FormationType.becketCw, [
          'L2-B . . . R2-B',
          'R1-C . . . L1-C',
          'L2-D . . . R2-F',
          'R2-D . . . L2-F',
          'L2-H . . . R1-A',
          'R2-H . . . L1-A',
          'L1-E . . . R1-G',
          'R1-E . . . L1-G',
        ]),
      )!;
      expect(_numbers(after), {
        'A': '1',
        'B': '2',
        'C': '1',
        'D': '2',
        'E': '2',
        'F': '2',
        'G': '1',
        'H': '2',
      });
    });

    test('a hands four with a dancer off the lines says nothing', () {
      // Couple A stands in the centre column of the top hands four, between
      // two 2s couples in the lines.
      expect(
        becketCouplesRoundTheEnds(
          _set(FormationType.becketCw, [
            'R2-B . L1-A . R2-D',
            'L2-B . R1-A . L2-D',
            'L1-C . . . R2-F',
            'R1-C . . . L2-F',
            'L1-E . . . R2-H',
            'R1-E . . . L2-H',
            'L1-G . . . R1-G',
            '. . . . .',
          ]),
        ),
        isNull,
      );
    });

    test('one dancer more in either row of a hands four and it says '
        'nothing', () {
      // The top hands four holds two 2s couples in the lines, so couple B,
      // on the 1s' line, has gone round the top.
      Formation withA(String row0, String row1, String row6, String row7) =>
          _set(FormationType.becketCw, [
            row0,
            row1,
            'L1-C . . . R2-F',
            'R1-C . . . L2-F',
            'L1-E . . . R2-H',
            'R1-E . . . L2-H',
            row6,
            row7,
          ]);
      final alone = becketCouplesRoundTheEnds(
        withA(
          'R2-B . . . R2-D',
          'L2-B . . . L2-D',
          'L1-G . . . R1-A',
          'R1-G . . . L1-A',
        ),
      )!;
      expect(_numbers(alone)['B'], '1');

      // With one of couple A standing between them, in either row, the
      // hands four is not two couples in the lines. (The other of couple A
      // leaves the bottom hands four a couple short, so nothing is read
      // there either.)
      expect(
        becketCouplesRoundTheEnds(
          withA(
            'R2-B . L1-A . R2-D',
            'L2-B . . . L2-D',
            'L1-G . . . R1-A',
            'R1-G . . . .',
          ),
        ),
        isNull,
      );
      expect(
        becketCouplesRoundTheEnds(
          withA(
            'R2-B . . . R2-D',
            'L2-B . R1-A . L2-D',
            'L1-G . . . L1-A',
            'R1-G . . . .',
          ),
        ),
        isNull,
      );
    });

    test('a hands four of one number beyond one of each is left alone', () {
      // Only the walk in from an end finds a couple that went round it.
      expect(
        becketCouplesRoundTheEnds(
          _set(FormationType.becketCw, [
            'L2-B . . . R1-A',
            'R2-B . . . L1-A',
            'L2-D . . . R2-F',
            'R2-D . . . L2-F',
            'L1-C . . . R1-E',
            'R1-C . . . L1-E',
            'L2-H . . . R1-G',
            'R2-H . . . L1-G',
          ]),
        ),
        isNull,
      );
    });

    test('nothing outside a Becket set', () {
      // The same shape in a Duple Improper set, where couples stand in the
      // lines after any swing on the side and a number says which way a
      // couple travels, not which line it stands on.
      final improper = _set(FormationType.dupleImproper, crossed);
      expect(becketCouplesRoundTheEnds(improper), isNull);
      // The shape is one the rule reads in a Becket set.
      expect(
        becketCouplesRoundTheEnds(_set(FormationType.becketCw, crossed)),
        isNotNull,
      );
    });
  });

  group('while a Becket progression is held, a couple gone round the end '
      'takes its line\'s number', () {
    // A set with a couple standing round each end: B at the top of the east
    // line among the 1s, G at the bottom of the west line among the 2s.
    Formation roundTheEnds() => _set(FormationType.becketCw, [
      'L2-D . . . R2-B',
      'R2-D . . . L2-B',
      'L2-F . . . R1-A',
      'R2-F . . . L1-A',
      'L2-H . . . R1-C',
      'R2-H . . . L1-C',
      'L1-G . . . R1-E',
      'R1-G . . . L1-E',
    ]);

    test('the set above holds couples the rule renumbers', () {
      final after = becketCouplesRoundTheEnds(roundTheEnds())!;
      expect(_numbers(roundTheEnds())['B'], '2');
      expect(_numbers(roundTheEnds())['G'], '1');
      expect(_numbers(after)['B'], '1');
      expect(_numbers(after)['G'], '2');
    });

    test('Composition 95 ends with every number as the oracle has it', () {
      final (:result, :refusedNumbersOnly) = withExactEnds(
        () => compile(_parse(_composition95())),
      );
      expect(result, isA<Compiled>(), reason: '$result');
      expect(refusedNumbersOnly, isFalse);
    });

    test('the couples change number on the figure that reunites them', () {
      final (:fold, :after) = _folded(_parse(_composition95()));
      // Held from the larks' chain, with couple B still a 2 and couple I
      // still a 1 right up to the robins' chain.
      expect(_numbers(after[_robinsChain - 1])['B'], '2');
      expect(_numbers(after[_robinsChain - 1])['I'], '1');
      expect(_numbers(after[_robinsChain])['B'], '1');
      expect(_numbers(after[_robinsChain])['I'], '2');
      // Nobody else changes, and nobody is sent out.
      final before = _numbers(after[_robinsChain - 1]);
      final now = _numbers(after[_robinsChain]);
      expect(
        {
          for (final letter in before.keys)
            if (before[letter] != now[letter]) letter,
        },
        {'B', 'I'},
      );
      expect(
        after[_robinsChain].dancers.values.any((d) => d.waitingOut),
        isFalse,
      );
    });

    test('no held progression is finished by it', () {
      // Only the numbers are written: both of Composition 95's holds stand,
      // as they did before this rule, wherever the second flag sits.
      final asRecorded = _folded(_parse(_composition95())).fold;
      expect(asRecorded.unfinished, [2, 7]);
      expect(asRecorded.progressions, 2);

      final onTheChain = _folded(
        _parse(_composition95(flagged: [2, _robinsChain])),
      );
      expect(_numbers(onTheChain.after[_robinsChain])['B'], '1');
      expect(_numbers(onTheChain.after[_robinsChain])['I'], '2');
      expect(onTheChain.fold.unfinished, [2, _robinsChain]);
      expect(onTheChain.fold.progressions, 2);
    });

    test('the figure whose own progression is held is read too', () {
      final fold = FigureFold();
      final after = _stepped(
        fold,
        _longLines(flagged: true),
        roundTheEnds(),
        0,
      );
      expect(fold.unfinished, [0]);
      expect(_numbers(after)['B'], '1');
      expect(_numbers(after)['G'], '2');
    });

    test('a fold holding nothing leaves the numbers as danced', () {
      // Agent's call: the lines are read only for a progression still
      // waiting for its change-over.
      final fold = FigureFold();
      final after = _stepped(
        fold,
        _longLines(flagged: false),
        roundTheEnds(),
        0,
      );
      expect(fold.unfinished, isEmpty);
      expect(_numbers(after), _numbers(roundTheEnds()));
    });

    test('a progression given up for a later one does not arm it', () {
      final fold = FigureFold();
      // Held: no whole couple stands across an end of a Becket set.
      _stepped(
        fold,
        _longLines(flagged: true),
        startingFormation(FormationType.becketCw, handsFour: 4),
        0,
      );
      expect(fold.unfinished, [0]);
      // A flagged figure with a whole couple across each end changes over
      // itself, and the held progression is given up.
      _stepped(fold, _longLines(flagged: true), _acrossTheEnds(), 1);
      expect(fold.progressions, 2);
      // Still reported, but no longer held: the lines are not read.
      final after = _stepped(
        fold,
        _longLines(flagged: false),
        roundTheEnds(),
        2,
      );
      expect(fold.unfinished, [0]);
      expect(_numbers(after), _numbers(roundTheEnds()));
    });

    test('with the numbers as danced, the lines are not read', () {
      final fold = FigureFold();
      final (after, renumbered) = watchRoundTheEnds(
        () => withEndNumbersAsDanced(
          () => _stepped(fold, _longLines(flagged: true), roundTheEnds(), 0),
        ),
      );
      expect(fold.unfinished, [0]);
      expect(renumbered, isFalse);
      expect(_numbers(after), _numbers(roundTheEnds()));
    });

    test('a fold that renumbers a couple says so to whoever is watching', () {
      final (_, renumbered) = watchRoundTheEnds(
        () => _stepped(
          FigureFold(),
          _longLines(flagged: true),
          roundTheEnds(),
          0,
        ),
      );
      expect(renumbered, isTrue);

      final (_, untouched) = watchRoundTheEnds(
        () => _stepped(
          FigureFold(),
          _longLines(flagged: true),
          startingFormation(FormationType.becketCw, handsFour: 4),
          0,
        ),
      );
      expect(untouched, isFalse);
    });

    test('Dance of the Honeybee, Becket CCW, ends with every number as the '
        'oracle has it', () {
      final (:result, :refusedNumbersOnly) = withExactEnds(
        () => compile(_parse(_honeybee)),
      );
      expect(result, isA<Compiled>(), reason: '$result');
      expect(refusedNumbersOnly, isFalse);
    });
  });

  group('a dance the right numbers cost is compiled once more with the '
      'numbers as danced', () {
    test('Bubba\'s Dance #2 still compiles, on the numbers as danced', () {
      final dance = _parse(_bubbas2);

      final (result, renumbered) = watchRoundTheEnds(() => compile(dance));
      // The rule fired on a reading of it,
      expect(renumbered, isTrue);
      expect(result, isA<Compiled>(), reason: '$result');
      // and the run that compiled is the one that left the numbers alone:
      // couple B, gone round the top into the 1s' line, is still a 2.
      final end = (result as Compiled).finalFormation;
      expect(end.stateOf(const DancerId(1, Role.lark)).col, 4);
      expect(_numbers(end)['B'], '2');
      expect(_numbers(end)['A'], '1');
    });

    test('it is made where the whole-dance retries are off too', () {
      // Composition 95 with its right and left through danced as a pass
      // through across with the third neighbours and a California twirl.
      // In the middle of the set the couples across did start two hands
      // fours apart. At each end the couple that has gone round the corner
      // did not, by a count that cannot follow it round, and once it holds
      // the right number the pass through is refused there.
      final dance = _parse(
        _composition95(
          flagged: [2, 8],
          last: [
            {
              'move': 'pass_through',
              'params': {
                'where': 'across',
                'shoulder': 'right',
                'who': 'thirdNeighbors',
                'beats': 4,
              },
            },
            {
              'move': 'california_twirl',
              'params': {'beats': 4},
            },
          ],
        ),
      );
      final (result, renumbered) = watchRoundTheEnds(
        () => withoutWholeDanceRetries(() => compile(dance)),
      );
      expect(renumbered, isTrue);
      expect(result, isA<Compiled>(), reason: '$result');
      // The run that compiled left the numbers as danced: exact ends refuse
      // the dance on numbers alone.
      final exact = withExactEnds(
        () => withoutWholeDanceRetries(() => compile(dance)),
      );
      expect(exact.result, isNot(isA<Compiled>()), reason: '${exact.result}');
      expect(exact.refusedNumbersOnly, isTrue);
    });

    test('a dance that fails both ways reports the failure with the '
        'couples renumbered', () {
      // Composition 95 cut short of its last figure ends out of place
      // however its couples are numbered.
      final record = _composition95(flagged: [2, _robinsChain]);
      final cut = {
        ...record,
        'figures': (record['figures']! as List).sublist(0, _robinsChain + 1),
      };
      final result = compile(_parse(cut));
      expect(result, isA<Mismatch>(), reason: '$result');
      expect(_numbers((result as Mismatch).actual)['B'], '1');

      final asDanced = withEndNumbersAsDanced(() => compile(_parse(cut)));
      expect(asDanced, isA<Mismatch>(), reason: '$asDanced');
      expect(_numbers((asDanced as Mismatch).actual)['B'], '2');
    });
  });
}
