import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/src/dialect/ecd_display.dart'
    show ecdArticledFigures;
import 'package:compendium_core/src/taxonomy/dance_vocabulary.dart'
    show dancerWords;
import 'package:compendium_core/testing.dart';
import 'package:test/test.dart';

import '../figures_support.dart';

/// ADR-006 workstream W6: an English Country Dance's typed and imported lines
/// are read by the ECD grammar into ECD moves, never into contra moves.

final Taxonomy _ecd = shippedTaxonomies.forForm(DanceForm.ecd);

List<Figure> _typed(
  String line, {
  FormationShape? shape = FormationShape.dupleMinor,
  Dialect? dialect,
  ShorthandMappings? shorthands,
}) => parseFreeTextFigureEntry(
  line,
  taxonomy: _ecd,
  formationShape: shape,
  dialect: dialect,
  shorthands: shorthands,
);

Figure _one(String line, {FormationShape? shape = FormationShape.dupleMinor}) {
  final figures = _typed(line, shape: shape);
  expect(figures, hasLength(1), reason: line);
  return figures.single;
}

/// Every leaf of [figures], containers opened.
Iterable<Figure> _leaves(Iterable<Figure> figures) sync* {
  for (final f in figures) {
    if (f.isContainer) {
      yield* _leaves(f.subFigures);
    } else {
      yield f;
    }
  }
}

void main() {
  // The display names the next neighbors `second neighbors`, so a typed line
  // reads that back as well as `next neighbors`.
  test(
    'the next neighbors read as `second neighbors` and `next neighbors`',
    () {
      for (final word in [
        'second neighbors',
        'second neighbor',
        'next neighbors',
        'next neighbor',
      ]) {
        final f = _one('$word circle left');
        expect(f.params['who'], ['nextNeighbors'], reason: word);
      }
    },
  );

  group('ECD typed entry reads ECD moves', () {
    final cases = <String, (String, Map<String, Object?>)>{
      'Circle left': ('ecd_circle', {'direction': 'left'}),
      'Circle L halfway': ('ecd_circle', {'direction': 'left', 'places': 2}),
      'star left': ('ecd_star', {'hand': 'left'}),
      'R hand star once': ('ecd_star', {'hand': 'right', 'places': 4}),
      'Partners back-to-back': (
        'ecd_back_to_back',
        {
          'who': ['partners'],
        },
      ),
      'Partner R shoulder round': (
        'ecd_shoulder_round',
        {
          'who': ['partners'],
          'shoulder': 'right',
        },
      ),
      'Neighbors arm right once around': (
        'ecd_arm_turn',
        {
          'who': ['neighbors'],
          'hand': 'right',
          'travel': 1.0,
        },
      ),
      '1st corners turn by the right hand halfway': (
        'ecd_hand_turn',
        {
          'who': ['firstCorners'],
          'hand': 'right',
          'travel': 0.5,
        },
      ),
      'Partners 2 hand turn 1½': (
        'ecd_two_hand_turn',
        {
          'who': ['partners'],
          'travel': 1.5,
        },
      ),
      '1s ½ figure 8 down through 2s': (
        'ecd_figure_eight',
        {
          'who': ['ones'],
          'whom': 'twos',
          'where': 'down',
          'fraction': 'half',
        },
      ),
      '1s and 2s set to partner': (
        'ecd_set',
        {
          'who': ['ones', 'twos'],
          'whom': 'partners',
        },
      ),
      'Robins chain': (
        'ecd_chain',
        {
          'who': ['role2s'],
        },
      ),
      'Cloverleaf turn single': ('ecd_turn_single', {'shoulder': 'cloverleaf'}),
      'turn single back to place': (
        'ecd_turn_single',
        {'destination': 'place'},
      ),
      '1s cast down to 2nd place': (
        'ecd_cast',
        {
          'who': ['ones'],
          'direction': 'down',
          'destination': 'secondPlace',
        },
      ),
      'All up a double and back': (
        'ecd_forward_and_back',
        {
          'who': ['everyone'],
          'where': 'up',
          'distance': 'double',
          'goBack': true,
        },
      ),
      'Larks change by the L': (
        'ecd_change_places',
        {
          'who': ['role1s'],
          'hand': 'left',
        },
      ),
      'Partner R hand pull by': (
        'ecd_pull_by',
        {
          'who': ['partners'],
          'hand': 'right',
        },
      ),
      'swat the flea': ('ecd_swat_the_flea', {}),
      'set and link': ('ecd_set_and_link', {}),
      'Single file circle ¾ clockwise to progressed places': (
        'ecd_circle',
        {
          'direction': 'clockwise',
          'places': 3,
          'singleFile': true,
          'destination': 'progressedPlace',
        },
      ),
      'With neighbor, half poussette, robins push': (
        'ecd_poussette',
        {
          'who': ['role2s'],
          'whom': 'neighbors',
          'fraction': 'half',
          'style': 'push',
        },
      ),
      'hey for 6 halfway': ('ecd_hey_for_six', {'fraction': 'half'}),
      'contra corners': ('ecd_contra_corners', {}),
    };
    for (final MapEntry(key: line, value: (move, params)) in cases.entries) {
      test(line, () {
        final figure = _one(line);
        expect(figure.move, move);
        expect(figure.params, params);
        expect(figure.note, isNull);
        expect(_ecd.validateFigure(figure), isEmpty);
      });
    }
  });

  test('no line in an ECD dance becomes a contra move', () {
    // Each of these is a contra move when typed in a contra dance.
    const lines = [
      'Circle left',
      'star left',
      'Neighbors swing',
      'Robins chain',
      'poussette',
      'gypsy partner',
      'balance and swing',
      'Partners right shoulder round',
      'Right and left through',
      'Mad robin',
      'Box the gnat',
      'pass through',
      'Hey for four',
    ];
    for (final line in lines) {
      expect(
        parseFreeTextFigureEntry(
          line,
          taxonomy: shippedTaxonomies.forForm(DanceForm.contra),
        ).any((f) => !f.isCustom),
        isTrue,
        reason: 'contra reads "$line"',
      );
      final figures = _typed(line);
      for (final leaf in _leaves(figures)) {
        expect(
          leaf.isCustom || leaf.move.startsWith('ecd_'),
          isTrue,
          reason: '"$line" became ${leaf.move}',
        );
      }
      expect(_leaves(figures).any((f) => f.isCustom), isFalse, reason: line);
    }
  });

  test('states nothing the line leaves out (R2)', () {
    // The contra grammar reads this as a swing with `who = partners` and a
    // balance prefix. ECD's swing has no prefix (§7.2): it is a sequence.
    final balanceAndSwing = _one('balance and swing');
    expect(balanceAndSwing.isSequence, isTrue);
    expect(balanceAndSwing.subFigures.map((f) => f.move), [
      'ecd_balance',
      'ecd_swing',
    ]);
    expect(balanceAndSwing.subFigures.map((f) => f.params), [
      <String, Object?>{},
      <String, Object?>{},
    ]);
    // Contra fills in the chain's right hand; ECD leaves it unstated.
    expect(_one('Robins chain').params.containsKey('hand'), isFalse);
    // An unstated subject is not stored, so it reads as unspecified.
    final circle = _one('circle left');
    expect(_ecd.effectiveParams(circle)['who'], ['unspecified']);
  });

  test('a forward and back with no distance is a double (§9.1)', () {
    expect(_one('forward and back').params, {
      'distance': 'double',
      'goBack': true,
    });
    expect(_one('lines forward and back').params, {
      'distance': 'double',
      'goBack': true,
    });
  });

  group('a forward and back on a diagonal (ECD taxonomy v2, #2968)', () {
    final renderer = FigureRenderer(_ecd);

    test('reads the sided phrasings, in every wording the verbs take', () {
      for (final side in ['right', 'left']) {
        for (final line in [
          'forward and back on the $side diagonal',
          'forward and back on $side diagonal',
          'go forward and back on the $side diagonal',
          'advance and retire on the $side diagonal',
        ]) {
          expect(_one(line).params, {
            'where': '${side}Diagonal',
            'distance': 'double',
            'goBack': true,
          }, reason: line);
          expect(_one(line).move, 'ecd_forward_and_back', reason: line);
        }
      }
    });

    test('keeps who, a formation and a stated distance', () {
      expect(_one('Partners forward and back on the right diagonal').params, {
        'who': ['partners'],
        'where': 'rightDiagonal',
        'distance': 'double',
        'goBack': true,
      });
      expect(
        _one('Lines of three forward and back on the left diagonal').params,
        {
          'formation': 'linesOfThree',
          'where': 'leftDiagonal',
          'distance': 'double',
          'goBack': true,
        },
      );
      expect(_one('forward on the right diagonal a single').params, {
        'where': 'rightDiagonal',
        'distance': 'single',
      });
    });

    test('a diagonal that names no side stays text: no side is guessed', () {
      for (final line in [
        'forward and back on the diagonal',
        'forward and back diagonally',
        'advance and retire on the diagonal',
        'go forward and back diagonally',
      ]) {
        expect(_one(line).isCustom, isTrue, reason: line);
      }
    });

    test('advance and retire is a forward and back in any phrasing', () {
      expect(_one('advance and retire').move, 'ecd_forward_and_back');
      expect(_one('advance and retire').params, {
        'distance': 'double',
        'goBack': true,
      });
    });

    test('the displayed line reads back as the same figure', () {
      for (final side in ['rightDiagonal', 'leftDiagonal']) {
        for (final goBack in [true, false]) {
          final figure = testFigure(
            move: 'ecd_forward_and_back',
            params: {
              'who': const ['partners'],
              'where': side,
              'distance': 'double',
              if (goBack) 'goBack': true,
            },
          );
          expect(_ecd.validateFigure(figure), isEmpty);
          final words = renderer.render(figure, Dialect.larksRobins);
          expect(
            words,
            contains(
              'forward on the ${side.replaceAll('Diagonal', '')} '
              'diagonal a double${goBack ? ' and back' : ''}',
            ),
          );
          expect(_one(words).params, figure.params, reason: words);
        }
      }
    });

    test('the sided diagonals are words of canonical text', () {
      final figure = Figure(
        move: 'ecd_forward_and_back',
        params: const {
          'who': ['partners'],
          'where': 'rightDiagonal',
          'distance': 'double',
          'goBack': true,
        },
      );
      expect(
        renderer.renderCanonical(figure),
        'partners forward on the right diagonal a double and back',
      );
    });

    test('the wording of a forward and back that is not on a diagonal '
        'is unchanged', () {
      Figure fb(String where) => testFigure(
        move: 'ecd_forward_and_back',
        params: {
          'who': const ['partners'],
          'where': where,
          'distance': 'double',
          'goBack': true,
        },
      );
      expect(
        renderer.renderCanonical(fb('forward')),
        'partners forward a double and back',
      );
      expect(
        renderer.renderCanonical(fb('up')),
        'partners up a double and back',
      );
      expect(
        renderer.renderCanonical(fb('unspecified')),
        'partners forward and back, a double',
      );
    });

    test('the where choices are the old three and the two diagonals', () {
      final where = _ecd.moves['ecd_forward_and_back']!.params['where']!;
      expect(where.choices, [
        'up',
        'down',
        'forward',
        'rightDiagonal',
        'leftDiagonal',
        'unspecified',
      ]);
      // `diagonally` is not a value: the unsided diagonal stays text.
      expect(
        _ecd.validateFigure(
          // invalid-fixture: `diagonally` is refused on purpose, so an unsided diagonal is never stored
          Figure(
            move: 'ecd_forward_and_back',
            params: const {'where': 'diagonally'},
          ),
        ),
        isNotEmpty,
      );
    });
  });

  test('`up` alone is a direction of travel, not a forward and back', () {
    expect(_one('robin up').isCustom, isTrue);
    expect(_one('up a double').move, 'ecd_forward_and_back');
  });

  group('turn around (user-ruled 2026-11-27)', () {
    test('is turn alone, as in the contra grammar', () {
      expect(_one('Turn around').move, 'ecd_turn_alone');
      final men = _one('Men turn around');
      expect(men.move, 'ecd_turn_alone');
      expect(men.params['who'], ['role1s']);
    });

    test('a dancer after it is who is turned around, so it stays text', () {
      expect(_one('Turn around partner').isCustom, isTrue);
    });
  });

  group('couple turns (ECD taxonomy v2, #2964, #2965, #2966)', () {
    test('turn as a couple reads under each of its names', () {
      for (final line in [
        'turn as a couple',
        'turn as couples',
        'wheel as a couple',
        'wheel as couples',
        'couples wheel',
        // The maintainer, 13 December 2026 (#2964).
        'wheel around',
        'wheel round',
        'couples wheel around',
      ]) {
        final f = _one(line);
        expect(f.move, 'ecd_turn_as_couples', reason: line);
        // The words name no dancers: `couples` in `couples wheel` is the
        // movement's name, not its subject.
        expect(f.params.containsKey('who'), isFalse, reason: line);
      }
      final ones = _one('1s turn as a couple and face up');
      expect(ones.move, 'ecd_turn_as_couples');
      expect(ones.params['who'], ['ones']);
      expect(ones.params['endFacing'], 'up');
    });

    test('`as` inside turn as a couple does not split the line', () {
      final f = _one('1s lead down, turn as a couple');
      expect(f.move, sequenceMove);
      expect(f.subFigures.map((s) => s.move), [
        'ecd_lead',
        'ecd_turn_as_couples',
      ]);
      final both = _one('turn as a couple as 2s cast');
      expect(both.move, meanwhileMove);
      expect(both.subFigures.map((s) => s.move), [
        'ecd_turn_as_couples',
        'ecd_cast',
      ]);
    });

    test('dancers after it are not who turns, so the line stays text', () {
      for (final line in [
        '1s lead down, wheel around the 2s',
        'wheel round partner',
        'turn as a couple 2s',
      ]) {
        expect(
          _leaves(_typed(line)).any((f) => f.move == 'ecd_turn_as_couples'),
          isFalse,
          reason: line,
        );
      }
    });

    test('a subject from an earlier step leaves the dancers after a courtesy '
        'turn its pair', () {
      final f = _one('1s lead down, courtesy turn 2s');
      expect(f.subFigures.last.params['who'], ['twos']);
      expect(f.subFigures.last.params.containsKey('whom'), isFalse);
    });

    test('ADR-006 §8.1\'s `1s lead down, wheel around` reads', () {
      final f = _one('1s lead down, wheel around');
      expect(f.subFigures.map((s) => s.move), [
        'ecd_lead',
        'ecd_turn_as_couples',
      ]);
      expect(f.subFigures.last.params['who'], ['ones']);
    });

    test('California twirl reads under each of its names', () {
      for (final line in ['California twirl', 'Cal twirl', 'California turn']) {
        final f = _one('partners $line');
        expect(f.move, 'ecd_california_twirl', reason: line);
        expect(f.params['who'], ['partners'], reason: line);
      }
      final back = _one('neighbors California twirl, back to place');
      expect(back.params['destination'], 'place');
    });

    test('a courtesy turn reads its pairing, rotation and end facing', () {
      expect(_one('courtesy turn').move, 'ecd_courtesy_turn');
      expect(_one('courtesy turn').params, isEmpty);
      for (final line in [
        'partners courtesy turn',
        'courtesy turn partner',
        'courtesy turn with partner',
      ]) {
        final f = _one(line);
        expect(f.move, 'ecd_courtesy_turn', reason: line);
        expect(f.params['who'], ['partners'], reason: line);
        expect(f.params.containsKey('direction'), isFalse, reason: line);
      }
      final cw = _one('partners courtesy turn clockwise');
      expect(cw.params['direction'], 'clockwise');
      final facing = _one('partners courtesy turn, face next neighbors');
      expect(facing.params['endFacing'], ecdEndFacingDancer);
      expect(facing.params[ecdEndFacingWhomParam], 'nextNeighbors');
    });

    test('dancers on both sides of a courtesy turn are who and whom', () {
      final f = _one('1s courtesy turn 2s');
      expect(f.move, 'ecd_courtesy_turn');
      expect(f.params['who'], ['ones']);
      expect(f.params['whom'], 'twos');
      // `whom` is one selector.
      expect(_one('1s courtesy turn 2s and 3s').isCustom, isTrue);
    });

    test('the courtesy turn that ends a chain or a right and left through is '
        'never a step of its own', () {
      for (final line in [
        'right and left through, courtesy turn',
        'right and left through and courtesy turn',
        'right and left through, then partners courtesy turn',
        'right and left through, courtesy turning partner',
        'ladies chain, courtesy turn',
        'Ladies chain. Courtesy turn.',
      ]) {
        final figures = _typed(line);
        expect(
          _leaves(figures).any((f) => f.move.endsWith('courtesy_turn')),
          isFalse,
          reason: line,
        );
        expect(figures.single.isCustom, isTrue, reason: line);
      }
      // Rows typed as `;` clauses are danced one after another too.
      for (final line in [
        'right and left through; courtesy turn',
        'ladies chain; partners courtesy turn clockwise',
      ]) {
        expect(_typed(line).single.isCustom, isTrue, reason: line);
        expect(parseEcdFigureLine(line)!.isCustom, isTrue, reason: line);
      }
      // A chain that ends a run of steps, then a courtesy turn.
      expect(
        parseEcdFigureLine('cross and ladies chain; courtesy turn')!.isCustom,
        isTrue,
      );
      // The sides of a meanwhile are danced at once: nothing is danced twice.
      final meanwhile = _one('1s right and left through as 2s courtesy turn');
      expect(meanwhile.move, meanwhileMove);
      expect(meanwhile.subFigures.map((s) => s.move), [
        'ecd_right_left_through',
        'ecd_courtesy_turn',
      ]);
      // A `;` row after a through that is not a courtesy turn is its own.
      expect(
        _typed('right and left through; partners set').map((f) => f.move),
        ['ecd_right_left_through', 'ecd_set'],
      );
      // A courtesy turn before a chain is a step of its own.
      final before = _one('partners courtesy turn, then ladies chain');
      expect(before.subFigures.map((s) => s.move), [
        'ecd_courtesy_turn',
        'ecd_chain',
      ]);
    });

    test("contra's figures of these names are no longer borrowed", () {
      // Each is shadowed by ECD's own now, so a line contra's grammar reads
      // is ECD's figure, never contra's.
      for (final line in [
        'partners turn as couples',
        'partners California twirl',
        'partners courtesy turn',
      ]) {
        expect(_one(line).move, startsWith('ecd_'), reason: line);
      }
    });
  });

  group('sequences (§5.4)', () {
    test('a subject is shared by the steps of its line (§8.1)', () {
      final f = _one('1st corners set forward and turn single back to place');
      expect(f.isSequence, isTrue);
      expect(f.subFigures.map((s) => s.params), [
        {
          'who': ['firstCorners'],
          'where': 'forward',
        },
        {
          'who': ['firstCorners'],
          'destination': 'place',
        },
      ]);
      // One span for the line; the steps state no timing (§5.5).
      expect(f.beats, 8);
      expect(f.subFigures.every((s) => !s.params.containsKey('beats')), isTrue);
    });

    test('a line count is the sequence span', () {
      final f = _one('1st corners set and turn right halfway (12)');
      expect(f.isSequence, isTrue);
      expect(f.beats, 12);
    });

    test('`and back` after a star is a star back to place (§8.1)', () {
      final f = _one('Right hands across and back by the left');
      expect(f.subFigures.map((s) => [s.move, s.params]), [
        [
          'ecd_star',
          {'hand': 'right'},
        ],
        [
          'ecd_star',
          {'hand': 'left', 'destination': 'place'},
        ],
      ]);
    });

    test('a step naming other dancers stops the subject being shared', () {
      final f = _one('1s cast and 2s lead up, double figure 8');
      expect(f.subFigures.last.move, 'ecd_figure_eight');
      expect(f.subFigures.last.params, {'double': true});
    });

    // #2863: a cross and a cast before a double figure eight on one line,
    // with no clear divider, are who starts it (maintainer, 12 December).
    test('a cross and a cast before a double figure eight start it', () {
      final f = _one('1s cast and 2s cross up, double figure 8');
      expect(f.move, 'ecd_figure_eight');
      expect(f.params, {'double': true, 'casts': 'ones', 'crosses': 'twos'});
      expect(f.note, 'twos cross up');
      expect(_one('1s cross and 2s cast, double figure eight').params, {
        'double': true,
        'crosses': 'ones',
        'casts': 'twos',
      });
      // Every numbered couple, 5s included, in either form.
      for (final line in [
        '4s cross and 5s cast, double figure 8',
        'double figure eight, 4s cross and 5s cast to start',
      ]) {
        expect(_one(line).params, {
          'double': true,
          'crosses': 'fours',
          'casts': 'fives',
        }, reason: line);
      }
      // The figure eight does not take a lone crosser as its dancers.
      expect(_one('2s cross, double figure 8').params, {
        'double': true,
        'crosses': 'twos',
      });
    });

    test('a start is read whole or not at all', () {
      // A cross or cast that says more keeps the other one its own too.
      for (final line in [
        '1s cross by the right and 2s cast, double figure 8',
        '1s cast to second place and 2s cross, double figure 8',
        // Only a numbered couple crosses or casts to start.
        'everyone cross, double figure 8',
        'double figure eight, 1st corners cross to start',
        // A cast whose couple the line only shares from an earlier step.
        '1s set and cast, double figure 8',
        '1s cross and cast, double figure 8',
      ]) {
        final f = _one(line);
        expect(
          f.isSequence ? f.subFigures.last.params.keys : f.params.keys,
          isNot(anyOf(contains('crosses'), contains('casts'))),
          reason: line,
        );
      }
      // The other side of `while` or `as` may hold the rest of the start,
      // so half a start there is left, on either side.
      for (final line in [
        '1s cast while 2s cross up, double figure 8',
        '2s cross up, double figure 8 while 1s cast',
        '2s cross up and double figure 8 as 1s cast',
      ]) {
        final both = _one(line);
        expect(both.isMeanwhile, isTrue, reason: line);
        expect(
          _leaves([both]).map((f) => f.params.keys),
          everyElement(isNot(anyOf(contains('crosses'), contains('casts')))),
          reason: line,
        );
      }
      // A whole start there is read.
      final whole = _one(
        '1s cast and 2s cross up, double figure 8 while 3s set',
      );
      expect(whole.isMeanwhile, isTrue);
      expect(whole.subFigures.first.params, {
        'double': true,
        'casts': 'ones',
        'crosses': 'twos',
      });
    });

    test('only the two steps just before the figure eight start it', () {
      final f = _one('2s cross, 1s cast and 2s cross up, double figure 8');
      expect(f.subFigures.map((s) => [s.move, s.params]), [
        [
          'ecd_cross',
          {
            'who': ['twos'],
          },
        ],
        [
          'ecd_figure_eight',
          {'double': true, 'casts': 'ones', 'crosses': 'twos'},
        ],
      ]);
    });

    test('steps after the start keep the line\'s subject', () {
      final f = _one('1s cross, double figure 8, then lead up the middle');
      expect(f.subFigures.map((s) => [s.move, s.params]), [
        [
          'ecd_figure_eight',
          {'double': true, 'crosses': 'ones'},
        ],
        [
          'ecd_lead',
          {
            'who': ['ones'],
            'where': 'up',
          },
        ],
      ]);
      // A `who` the line states of the figure eight itself is kept.
      expect(
        _one(
          '1s cast and 2s cross up, 1s and 2s double figure 8',
        ).params['who'],
        ['ones', 'twos'],
      );
    });

    test('only a divider between them and the figure eight matters', () {
      // A divider elsewhere on the line leaves the start read, and the
      // figure eight takes no earlier step's dancers.
      for (final line in [
        'Partners set. 1s cast and 2s cross up, double figure 8',
        'partners set, then 1s cast and 2s cross up, double figure 8',
      ]) {
        final f = _one(line);
        expect(f.isSequence, isTrue, reason: line);
        expect(f.subFigures.map((s) => s.move), [
          'ecd_set',
          'ecd_figure_eight',
        ], reason: line);
        final eight = f.subFigures.last;
        expect(eight.params, {
          'double': true,
          'crosses': 'twos',
          'casts': 'ones',
        }, reason: line);
        expect(eight.note, 'twos cross up', reason: line);
      }
      // A stop dropped to read the line still divides: `And` opens no
      // sentence that reads alone, so the line is read with its stops
      // ignored.
      final stopped = _one('1s cast. And 2s cross up, double figure 8');
      expect(stopped.subFigures.map((s) => [s.move, s.params]), [
        [
          'ecd_cast',
          {
            'who': ['ones'],
          },
        ],
        [
          'ecd_figure_eight',
          {'double': true, 'crosses': 'twos'},
        ],
      ]);
      // So does one in a clause kept with the clause before it (`; while`),
      // where the line is read whole (a reparse), not split at its `;`.
      final merged = recognizeEcdLine(
        '3s set; while 1s cast. And 2s cross and double figure 8',
      );
      expect(merged?.isMeanwhile, isTrue);
      expect(
        _leaves([merged!]).map((f) => f.move),
        containsAllInOrder(['ecd_cast', 'ecd_cross', 'ecd_figure_eight']),
      );
      // A `then` between the cast and the cross leaves the cast its own.
      final split = _one('1s cast, then 2s cross and double figure 8');
      expect(split.subFigures.map((s) => [s.move, s.params]), [
        [
          'ecd_cast',
          {
            'who': ['ones'],
          },
        ],
        [
          'ecd_figure_eight',
          {'double': true, 'crosses': 'twos'},
        ],
      ]);
    });

    test('a divider, or a step that says more, keeps the steps apart', () {
      for (final line in [
        '1s cast and 2s cross up. Double figure 8',
        '1s cast and 2s cross up, then double figure 8',
        '1s cast and 1s cross, double figure 8',
        '1s cast and 2s cross up, figure 8',
        '1s cast to second place, double figure 8',
      ]) {
        final f = _one(line);
        expect(f.isSequence, isTrue, reason: line);
        expect(
          f.subFigures.last.params.keys,
          isNot(contains('crosses')),
          reason: line,
        );
      }
    });

    // #2863: the double figure eight's own line reads back.
    test('a double figure eight reads who crosses and who casts to start', () {
      expect(
        _one('double figure eight, 1s cross and 2s cast to start').params,
        {'double': true, 'crosses': 'ones', 'casts': 'twos'},
      );
      expect(
        _one(
          'ones and twos double figure eight, ones cross and twos cast to start',
        ).params,
        {
          'who': ['ones', 'twos'],
          'double': true,
          'crosses': 'ones',
          'casts': 'twos',
        },
      );
      expect(_one('double figure 8, 2s cast and 1s cross to start').params, {
        'double': true,
        'casts': 'twos',
        'crosses': 'ones',
      });
      expect(_one('half double figure 8, 2s cast to start').params, {
        'fraction': 'half',
        'double': true,
        'casts': 'twos',
      });
      final ended = _one(
        'double figure eight, 1s cross and 2s cast to start, back to place',
      );
      expect(ended.move, 'ecd_figure_eight');
      expect(ended.params['destination'], 'place');
      expect(ended.params['casts'], 'twos');
      final aside = _one('double figure 8, 1s cross to start (slowly)');
      expect(aside.params, {'double': true, 'crosses': 'ones'});
      expect(aside.note, 'slowly');
    });

    test(
      'a cross or cast that is not a figure eight\'s start stays its own',
      () {
        // Not double, a cross with more to say, a second cross, or no `to
        // start`: none is a figure eight's start.
        for (final line in [
          'figure 8, 1s cross to start',
          'double figure 8, 1s cross up to start',
          'double figure 8, 1s cross and 2s cross to start',
          'double figure 8, 1s cross to start, then partners set',
          'double figure eight, 1s cross and 1s cast to start',
        ]) {
          expect(_one(line).isCustom, isTrue, reason: line);
        }
        final seq = _one('double figure 8, 1s cross and 2s cast');
        expect(seq.isSequence, isTrue);
        expect(seq.subFigures.first.params.keys, isNot(contains('crosses')));
      },
    );

    test('`as` makes a meanwhile of its two sides', () {
      final f = _one('1s cast down as 2s lead up');
      expect(f.isMeanwhile, isTrue);
      expect(f.subFigures.map((s) => [s.move, s.params]), [
        [
          'ecd_cast',
          {
            'who': ['ones'],
            'direction': 'down',
          },
        ],
        [
          'ecd_lead',
          {
            'who': ['twos'],
            'where': 'up',
          },
        ],
      ]);
    });

    test('`, bending the line` makes a modifier', () {
      final f = _one('up a double and back, bending the line');
      expect(f.isModifier, isTrue);
      expect(f.subFigures.map((s) => s.move), [
        'ecd_forward_and_back',
        'ecd_bend_line',
      ]);
      // It reads as written, not "bending the lining", and back the same.
      final line = FigureRenderer(
        shippedTaxonomies.forForm(DanceForm.ecd),
      ).render(f, Dialect.canonical);
      expect(line, 'up a double and back, bending the line');
      expect(parseEcdFigureLine(line), f);
    });

    test('a modifier child named as a gerund, or doubling its consonant, '
        'reads right', () {
      final renderer = FigureRenderer(shippedTaxonomies.forForm(DanceForm.ecd));
      final lead = Figure(
        move: 'ecd_lead',
        params: const {
          'who': ['ones'],
          'where': 'up',
        },
      );
      for (final (move, words) in [
        ('ecd_bend_line', 'bending the line'),
        ('ecd_siding', 'siding'),
        ('ecd_set', 'setting'),
        ('ecd_clap', 'clapping'),
      ]) {
        final modifier = Figure.modifier(
          figures: [
            lead,
            testFigure(move: move),
          ],
          beats: 8,
        );
        expect(
          renderer.render(modifier, Dialect.canonical),
          'ones lead up, $words',
          reason: move,
        );
      }
    });

    test('`balance and box the gnat` is the gnat\'s balance flag', () {
      expect(_one('balance and box the gnat').params, {'balance': true});
    });
  });

  group('a ring\'s fraction (§7.3)', () {
    test('is two places in a duple minor, three in a triple minor', () {
      expect(_one('circle left half way').params['places'], 2);
      expect(
        _one(
          'circle left half way',
          shape: FormationShape.tripleMinor,
        ).params['places'],
        3,
      );
    });

    test('is the named couples\' ring when the subject names some', () {
      expect(
        _one(
          '1s and 2s circle left half way',
          shape: FormationShape.tripleMinor,
        ).params['places'],
        2,
      );
    });

    test('stays a note when the ring is unknown', () {
      final f = _one('circle left half way', shape: null);
      expect(f.params, {'direction': 'left'});
      expect(f.note, 'half way');
    });
  });

  group('lines it does not read', () {
    test('stay custom with their text, and are import gaps', () {
      final f = _one('1s lead down the middle and back, 2s move up (8)');
      expect(f.isCustom, isTrue);
      expect(f.customOrigin, CustomOrigin.importGap);
      expect(
        f.params['text'],
        '1s lead down the middle and back, 2s move up (8)',
      );
      expect(f.beats, 8);
    });

    test('a bare `hey` names no number of dancers, so it is not guessed', () {
      expect(_one('hey').isCustom, isTrue);
    });

    test('Heywood\'s back to back for four is unsupported (§9.1)', () {
      expect(_one('back to back for four').isCustom, isTrue);
    });

    test('a turn that names no hand is not a guess between turns', () {
      expect(_one('partners turn').isCustom, isTrue);
    });
  });

  // Sharp siding as the swirly style is the maintainer's ruling of
  // 22 December 2026; Playford siding as the straight one is the
  // implementer's call (ADR-006 §9.7). `sharp siding` is read as a phrase, and
  // `sharp` apart from it as a style word: the two must agree.
  test('Sharp siding is swirly and Playford siding is straight', () {
    for (final (line, style) in [
      ('partners sharp siding', 'swirly'),
      ('partners swirly siding', 'swirly'),
      ('partners playford siding', 'straight'),
      ('partners straight siding', 'straight'),
      ('partners mirror sharp siding', 'swirly'),
      ('partners mirror playford siding', 'straight'),
      ('partners sharp side', 'swirly'),
      ('partners playford side', 'straight'),
      ('partners sharp mirror siding', 'swirly'),
      ('partners playford mirror siding', 'straight'),
    ]) {
      final f = _one(line);
      expect(f.move, 'ecd_siding', reason: line);
      expect(f.params['style'], style, reason: line);
    }
  });

  test('a bracketed aside is kept as a note', () {
    final f = _one('Neighbor (on the side) back-to-back');
    expect(f.move, 'ecd_back_to_back');
    expect(f.note, 'on the side');
  });

  test('a leading number that is part of the figure is not a count', () {
    expect(_one('2 changes of rights and lefts').params, {'changes': 2});
    expect(_one('2 hand turn').move, 'ecd_two_hand_turn');
    expect(_one('8 circle left').params, {'direction': 'left', 'beats': 8});
  });

  test('the dialect\'s role words are read', () {
    final f = _typed('Follows chain', dialect: Dialect.leadsFollows).single;
    expect(f.move, 'ecd_chain');
    expect(f.params['who'], ['role2s']);
  });

  test('a `;` line reads clause by clause, all or nothing', () {
    expect(_typed('circle left; turn single').map((f) => f.move), [
      'ecd_circle',
      'ecd_turn_single',
    ]);
    final missed = _typed('circle left; wiggle about');
    expect(missed.single.isCustom, isTrue);
  });

  test('a contra dance still reads contra moves', () {
    final f = parseFreeTextFigureEntry(
      'circle left',
      taxonomy: shippedTaxonomies.forForm(DanceForm.contra),
    ).single;
    expect(f.move, 'circle');
  });

  test('parseEcdFigureLine never throws and only structures valid figures', () {
    final words = [
      '1s',
      'and',
      'circle',
      'left',
      ',',
      'back',
      'half',
      'by',
      'the',
      'right',
      'turn',
      'single',
      '(x',
      ')',
      'as',
      'with',
      'partner',
      'to',
      'place',
      'up',
      'a',
      'double',
      'hey',
      'for',
      'three',
      '½',
      'then',
      'star',
      'robins',
      'push',
      'poussette',
      'bending the line',
    ];
    var seed = 7;
    int next(int n) => (seed = (seed * 1103515245 + 12345) & 0x7fffffff) % n;
    for (var i = 0; i < 3000; i++) {
      final line = [
        for (var k = 0; k < 1 + next(9); k++) words[next(words.length)],
      ].join(' ');
      final f = parseEcdFigureLine(line, ringDancers: 4);
      if (f == null || f.isCustom) continue;
      for (final leaf in _leaves([f])) {
        expect(
          ecdTaxonomy
              .validateFigure(leaf)
              .where((issue) => issue.severity == ValidationSeverity.error),
          isEmpty,
          reason: line,
        );
      }
    }
  });

  group('ecdFormationFromContra', () {
    test('maps the contra shapes an English dance was given', () {
      expect(
        ecdFormationFromContra(const Formation(FormationShape.dupleProper)),
        const Formation(FormationShape.dupleMinor),
      );
      expect(
        ecdFormationFromContra(const Formation(FormationShape.dupleImproper)),
        const Formation(FormationShape.dupleMinor, improper: true),
      );
      expect(
        ecdFormationFromContra(const Formation(FormationShape.triplet)),
        const Formation(FormationShape.threeCoupleLongways),
      );
    });

    test('a Becket is a longways set with Becket as its detail', () {
      expect(
        ecdFormationFromContra(
          const Formation(FormationShape.becketCw, detail: 'x'),
        ),
        const Formation(FormationShape.longways, detail: 'Becket; x'),
      );
      expect(
        ecdFormationFromContra(const Formation(FormationShape.becketCcw)),
        const Formation(FormationShape.longways, detail: 'Becket CCW'),
      );
      expect(ecdFormationShapes, contains(FormationShape.longways));
      // Its ring is a Becket's: four dancers. A plain longways set does not
      // settle the ring.
      expect(ecdRingDancers(FormationShape.longways, detail: 'Becket'), 4);
      expect(
        ecdRingDancers(FormationShape.longways, detail: 'Becket CCW; x'),
        4,
      );
      expect(ecdRingDancers(FormationShape.longways), isNull);
      expect(
        parseFreeTextFigureEntry(
          'circle left half way',
          formationShape: FormationShape.longways,
          formationDetail: 'Becket',
          taxonomy: shippedTaxonomies.forForm(DanceForm.ecd),
        ).single.params['places'],
        2,
      );
    });

    test('keeps a shape with no clear ECD counterpart', () {
      const grid = Formation(FormationShape.grid, detail: 'x');
      expect(ecdFormationFromContra(grid), grid);
    });
  });

  group('Caller\'s Companion English dances', () {
    CcDanceRecord record(String type) => CcDanceRecord(
      name: 'D',
      type: type,
      formation: 'Duple Improper',
      body: [
        CcBodySection(label: 'A1', lines: ['(8) Circle left', '(8) Star left']),
      ],
    );

    test('read their lines with the ECD grammar and take an ECD shape', () {
      final dance = mapCallersCompanionDance(record('English')).dance;
      expect(dance.form, DanceForm.ecd);
      expect(dance.formation.shape, FormationShape.dupleMinor);
      expect(dance.formation.improper, isTrue);
      expect(figuresOf(dance).map((f) => [f.move, f.params]), [
        [
          'ecd_circle',
          {'direction': 'left', 'beats': 8},
        ],
        [
          'ecd_star',
          {'hand': 'left', 'beats': 8},
        ],
      ]);
    });

    test('keep English and contra lines apart in the line cache', () {
      final cache = CcFigureLineCache();
      final english = mapCallersCompanionDance(
        record('English'),
        lineCache: cache,
      ).dance;
      final contra = mapCallersCompanionDance(
        record('Contra'),
        lineCache: cache,
      ).dance;
      final again = mapCallersCompanionDance(
        record('English'),
        lineCache: cache,
      ).dance;
      expect(figuresOf(english).first.move, 'ecd_circle');
      expect(figuresOf(contra).first.move, 'circle');
      expect(contra.formation.shape, FormationShape.dupleImproper);
      expect(figuresOf(again).first.move, 'ecd_circle');
    });

    test('a compound prefix keeps each part on its step', () {
      final dance = mapCallersCompanionDance(
        CcDanceRecord(
          name: 'D',
          type: 'English',
          body: [
            CcBodySection(lines: ['(4,4) Set and turn single']),
          ],
        ),
      ).dance;
      final f = figuresOf(dance).single;
      expect(f.isSequence, isTrue);
      expect(f.beats, 8);
      expect(f.subFigures.map((s) => s.beats), [4, 4]);
    });
  });

  group('re-parsing custom figures', () {
    Figure gap(String text) =>
        customFigure(text, origin: CustomOrigin.importGap);

    test('an English dance\'s custom is re-read as ECD', () {
      final outcome = reparseImportGapFigures([
        gap('star left'),
      ], taxonomy: _ecd);
      expect(outcome.upgradedCount, 1);
      expect(outcome.figures.single.move, 'ecd_star');
    });

    test('a contra dance\'s custom is still re-read as contra', () {
      final outcome = reparseImportGapFigures([
        gap('star left'),
      ], taxonomy: shippedTaxonomies.forForm(DanceForm.contra));
      expect(outcome.figures.single.move, 'star');
    });
  });

  group('states only what the line says (review guards)', () {
    test('a count over the beats range leaves the line custom, as typed', () {
      for (final line in [
        'circle left 65 beats',
        'circle left (100)',
        'set and turn single (100)',
        '1s cast down as 2s lead up (100)',
      ]) {
        final f = _one(line);
        expect(f.isCustom, isTrue, reason: line);
        expect(f.params['text'], line, reason: line);
      }
      expect(parseEcdFigureLine('circle left', beats: 100)!.isCustom, isTrue);
      final imported = mapCallersCompanionDance(
        CcDanceRecord(
          name: 'D',
          type: 'English',
          body: [
            CcBodySection(lines: ['(100) Circle left']),
          ],
        ),
      ).dance;
      expect(figuresOf(imported).single.isCustom, isTrue);
      // Control: 64 is the last count read.
      expect(_one('circle left (64)').params['beats'], 64);
    });

    test('a step naming dancers before and after a movement is not read', () {
      for (final line in [
        '1s turn 2s by the right',
        'partners turn neighbors by the right',
        '1s swing 2s',
        'partners back to back neighbors',
      ]) {
        expect(_one(line).isCustom, isTrue, reason: line);
      }
      // Controls: one group of dancers, on either side, still reads.
      expect(_one('partners turn by the right').move, 'ecd_hand_turn');
      expect(_one('turn partner by the right').params['who'], ['partners']);
    });

    test('a preposition the movement does not show is not read as `whom`', () {
      for (final line in [
        '1s cast to 2s',
        '1s lead with 2s',
        '1s cast through 2s',
        '1s mad robin with 2s',
        'fall back to partner',
        'hey for three with 2s',
      ]) {
        expect(_one(line).isCustom, isTrue, reason: line);
      }
      // Controls: each movement's own word.
      expect(_one('1s cast around 2s').params['whom'], 'twos');
      expect(_one('1s lead through 2s').params['whom'], 'twos');
      expect(_one('fall back with partner').params['whom'], 'partners');
    });

    test('a cast reads contra cast\'s shape (ADR-006 §9.4)', () {
      Map<String, Object?> cast(String line) {
        final f = _one(line);
        expect(f.move, 'ecd_cast', reason: line);
        return f.params;
      }

      // "Cast off" is down one place unless a count is stated.
      expect(cast('1s cast off'), {
        'who': ['ones'],
        'direction': 'down',
        'places': 1,
      });
      expect(cast('1s cast off two places'), {
        'who': ['ones'],
        'direction': 'down',
        'places': 2,
      });
      expect(cast('1s cast up one place'), {
        'who': ['ones'],
        'direction': 'up',
        'places': 1,
      });
      // A bare side is the shoulder turned over.
      expect(cast('1s cast left'), {
        'who': ['ones'],
        'direction': 'left',
      });
      expect(cast('1s cast down to the bottom'), {
        'who': ['ones'],
        'direction': 'down',
        'destination': 'bottom',
      });
      expect(cast('cast to top'), {'destination': 'top'});
      // A way round is the shoulder: clockwise over the right.
      expect(cast('1s cast clockwise'), {
        'who': ['ones'],
        'direction': 'right',
      });
      expect(cast('1s cast counterclockwise around 2s'), {
        'who': ['ones'],
        'direction': 'left',
        'whom': 'twos',
      });
      // A role never implies a shoulder (§9.4).
      expect(cast('robins cast back'), {
        'who': ['role2s'],
      });
      expect(cast('1s cast to the top'), {
        'who': ['ones'],
        'destination': 'top',
      });
      // A cast off that says where it ends states no count.
      expect(cast('1s cast off to the bottom'), {
        'who': ['ones'],
        'direction': 'down',
        'destination': 'bottom',
      });
      expect(cast('1s cast off to 3rd place'), {
        'who': ['ones'],
        'direction': 'down',
        'destination': 'thirdPlace',
      });
      // What a cast displays reads back in: `back` states nothing.
      expect(cast('ones cast back'), {
        'who': ['ones'],
      });
      expect(cast('ones cast back left'), {
        'who': ['ones'],
        'direction': 'left',
      });
      expect(cast('ones cast back around twos'), {
        'who': ['ones'],
        'whom': 'twos',
      });
      // Other movements still read `to top` as dancers.
      expect(_one('1s set to top').params['whom'], 'top');
      expect(_one('2s honour to bottom couple').move, 'ecd_honor');
      // `the top` is no dancer phrase, so only a cast or a lead reads it.
      expect(_one('1s set to the top').isCustom, isTrue);
      expect(cast('1s cast'), {
        'who': ['ones'],
      });
      // A way to travel is not a shoulder; a shoulder and a way up or down
      // can't both be held.
      for (final line in [
        '1s cast to the left',
        '1s cast down right',
        '1s cast back down',
        '1s cast left clockwise',
        '1s cast around',
        '1s cast to the bottom to 2nd place',
      ]) {
        expect(_one(line).isCustom, isTrue, reason: line);
      }
    });

    // The maintainer, 25 December 2026: "ECD lead has a destination". The ends of
    // the set are values of a cast's destination alone, so a lead's are words. The
    // Caller's Box dances that write each line are named.
    test('a lead to an end of the set holds where it ends', () {
      for (final (line, who, where, end) in [
        ('Ones lead down to bottom', 'ones', 'down', 'bottom'), // 11878
        ('Ones lead up to top', 'ones', 'up', 'top'), // 11879
        ('Top couple lead down to bottom', 'top', 'down', 'bottom'), // 14975
        // As the figure's own summary writes it.
        ('ones lead down, to bottom', 'ones', 'down', 'bottom'),
        ('1s lead down to the bottom', 'ones', 'down', 'the bottom'),
      ]) {
        final f = _one(line);
        expect(f.move, 'ecd_lead', reason: line);
        expect(f.params, {
          'who': [who],
          'where': where,
          'destination': 'custom',
          'destinationText': end,
        }, reason: line);
      }
      // The lead back of a lead down the middle and back ends there too.
      for (final (line, end) in [
        ('Ones lead down the middle and back to the top', 'the top'),
        ('Ones lead down the middle and back to top', 'top'),
      ]) {
        final back = _leaves(_typed(line)).last;
        expect(back.move, 'ecd_lead', reason: line);
        expect(back.params['where'], 'back', reason: line);
        expect(back.params['destination'], 'custom', reason: line);
        expect(back.params['destinationText'], end, reason: line);
      }
      // Words that go on to name a place are that place, not the end of the set;
      // the first is how a lead's summary writes a custom `top place`.
      expect(_one('ones lead up, to top place').params, {
        'who': ['ones'],
        'where': 'up',
        'destination': 'custom',
        'destinationText': 'top place',
      });
      expect(_one("ones lead up, to top couple's place").params, {
        'who': ['ones'],
        'where': 'up',
        'destination': 'placeOf',
        'destinationOf': 'top',
      });
      // Titles over steps of their own (dances 19171 and 18311), not a lead to a
      // place, and a lead to a dancer (dance 10904).
      for (final line in [
        'Lead out sides',
        'Ones lead out at sides',
        'Ones lead down to N2',
      ]) {
        expect(_one(line).isCustom, isTrue, reason: line);
      }
    });

    test('a hand cast is a gate by its own name (ADR-006 §9.4)', () {
      final f = _one('1s hand cast 2s');
      expect(f.move, 'ecd_hand_cast');
      expect(f.params, {
        'who': ['ones'],
        'whom': 'twos',
      });
      expect(_one('hand cast').move, 'ecd_hand_cast');
    });

    test('a stated ring size with no fraction to hold it is not read', () {
      for (final line in ['circle six', 'circle left 8', 'star right 6']) {
        expect(_one(line).isCustom, isTrue, reason: line);
      }
      expect(_one('4 hands across').isCustom, isTrue);
      // Control: with a fraction, the size gives the places.
      expect(_one('circle six left half way').params['places'], 3);
    });

    test('a leading number of dancers is not read as beats', () {
      for (final line in [
        '3 couples circle left',
        '2 couples right hands across',
        '2 men turn single',
        '3 men hey for three',
        '1 man cast',
        '2 ladies set',
        '4 hands across',
      ]) {
        final f = _one(line);
        expect(f.isCustom, isTrue, reason: line);
        // The number counts dancers, so the line states no beats.
        expect(f.beats, 0, reason: line);
      }
      // After a bar range, the bars count and the line is kept as typed.
      final ranged = parseFreeTextFigureEntry(
        '1-4 3 couples circle left',
        taxonomy: _ecd,
        meter: '3/2',
      ).single;
      expect(ranged.isCustom, isTrue);
      expect(ranged.params['text'], '1-4 3 couples circle left');
      expect(ranged.params['beats'], 12);
      // A count stated elsewhere on the line is still its beats.
      for (final (line, beats) in [
        ('4 hands across (8)', 8),
        ('2 men turn single (4)', 4),
        ('3 couples circle left 8 beats', 8),
      ]) {
        final f = _one(line);
        expect(f.isCustom, isTrue, reason: line);
        expect(f.beats, beats, reason: line);
      }
      // In a `;` line too, the number of dancers is not a count.
      for (final line in [
        '3 couples circle left; turn single',
        '2 men turn single; 2 women turn single',
        'turn single; 1 man cast',
      ]) {
        final f = _one(line);
        expect(f.isCustom, isTrue, reason: line);
        expect(f.beats, 0, reason: line);
      }
      // Control: a bare count before a figure is still its beats, also before
      // corners, and before a role when the number is too many of one role
      // to be dancers.
      expect(_one('8 circle left').params['beats'], 8);
      for (final line in ['8 corners cross', '4 gentlemen cross']) {
        final f = _one(line);
        expect(f.isCustom, isFalse, reason: line);
        expect(f.beats, line.startsWith('8') ? 8 : 4, reason: line);
      }
      expect(_typed('8 circle left; turn single').first.params['beats'], 8);
    });

    test('`to the right` is a way to travel, never a hand', () {
      expect(_one('turn to the right').isCustom, isTrue);
      expect(_one('star to the left').isCustom, isTrue);
      expect(_one('circle to the left').params['direction'], 'left');
      // A turn single's side is the side turned to.
      expect(_one('turn single to the right').params['shoulder'], 'right');
    });

    test('a ring movement does not take an earlier step\'s subject', () {
      final f = _one('1s set and circle left');
      expect(f.isSequence, isTrue);
      expect(f.subFigures.first.params['who'], ['ones']);
      expect(f.subFigures.last.params.containsKey('who'), isFalse);
      final star = _one(
        '1s set and right hands across half way',
        shape: FormationShape.tripleMinor,
      ).subFigures.last;
      expect(star.params.containsKey('who'), isFalse);
      expect(star.params['places'], 3);
    });

    test('a poussette\'s subject is not stored as the dancers who push', () {
      expect(_one('1s and 2s half poussette').isCustom, isTrue);
      expect(_one('all once poussette').params.containsKey('who'), isFalse);
      expect(_one('half poussette, 2s push').params['who'], ['twos']);
    });

    test('a bare `improper` is not read as everyone ending improper', () {
      expect(_one('1s cross, improper').isCustom, isTrue);
      expect(
        _one('1s cross, ending improper').params['destination'],
        'allImproper',
      );
    });

    test('a double mad robin is read only from the word "double" (#2862)', () {
      final doubled = _one('1s double mad robin around 2s');
      expect(doubled.move, 'ecd_mad_robin');
      expect(doubled.params['double'], isTrue);
      expect(doubled.params['who'], ['ones']);
      expect(doubled.params['whom'], 'twos');
      expect(_one('1s and 2s double mad robin').params['double'], isTrue);
      // A plain Mad Robin is the ECD standard, one couple moving, even when
      // the line names both couples: no `double` key is stored.
      for (final line in ['1s mad robin around 2s', '1s and 2s mad robin']) {
        final plain = _one(line);
        expect(plain.move, 'ecd_mad_robin', reason: line);
        expect(plain.params.containsKey('double'), isFalse, reason: line);
      }
      // "double" before another movement is not this flag.
      final eight = _one('1s double figure eight');
      expect(eight.move, 'ecd_figure_eight');
      expect(eight.params['double'], isTrue);
    });

    test('gentleman and gentlemen are read as role words, never shown', () {
      final f = _one('gentlemen cross');
      expect(f.move, 'ecd_cross');
      expect(f.params['who'], ['role1s']);
      final kept = _one('1st gentleman cast a double figure eight');
      expect(kept.toString().toLowerCase(), isNot(contains('gentlem')));
    });

    test(
      'an English dance\'s start is improper only when the source says so',
      () {
        CcDanceRecord rec({String? formation, bool usr = false}) =>
            CcDanceRecord(
              name: 'D',
              type: 'English',
              formation: formation,
              formationFamily: usr ? 'Duple Minor' : null,
              contraForm: usr ? '' : null,
              fromUsrColumns: usr,
              body: const [],
            );
        final empty = mapCallersCompanionDance(rec(formation: '')).dance;
        expect(empty.formation.improper, isFalse);
        final usr = mapCallersCompanionDance(rec(usr: true)).dance;
        expect(usr.formation.shape, FormationShape.dupleMinor);
        expect(usr.formation.improper, isFalse);
        final text = mapCallersCompanionDance(rec(formation: 'Duple Minor'));
        expect(text.dance.formation.shape, FormationShape.dupleMinor);
        // Control: a stated improper start is kept.
        final stated = mapCallersCompanionDance(
          rec(formation: 'Duple Improper'),
        ).dance;
        expect(stated.formation.improper, isTrue);
        final other = mapCallersCompanionDance(
          CcDanceRecord(
            name: 'D',
            type: 'English',
            formationOther: 'Duple Improper',
            fromUsrColumns: true,
            body: const [],
          ),
        ).dance;
        expect(other.formation.improper, isTrue);
      },
    );

    test('the line cache keeps a line apart per ring size', () {
      final cache = CcFigureLineCache();
      Dance dance(String formation) => mapCallersCompanionDance(
        CcDanceRecord(
          name: 'D',
          type: 'English',
          formation: formation,
          body: [
            CcBodySection(lines: ['(8) circle left half way']),
          ],
        ),
        lineCache: cache,
      ).dance;
      expect(figuresOf(dance('Duple Proper')).single.params['places'], 2);
      expect(figuresOf(dance('Triple Minor')).single.params['places'], 3);
    });
  });

  group('a caller\'s library wordings (Caller\'s Companion, English)', () {
    // Single-figure lines a real caller's library writes, which fell back to
    // custom text before the grammar read them. Each case is the move, its
    // params and the figure's note.
    final cases = <String, (String, Map<String, Object?>, String?)>{
      // `trade` is `change`: `by right` reads as `change by the L` does.
      'First corners trade by right': (
        'ecd_change_places',
        {
          'who': ['firstCorners'],
          'hand': 'right',
        },
        null,
      ),
      'Second corners trade by right': (
        'ecd_change_places',
        {
          'who': ['secondCorners'],
          'hand': 'right',
        },
        null,
      ),
      'Second corners trade by LEFT': (
        'ecd_change_places',
        {
          'who': ['secondCorners'],
          'hand': 'left',
        },
        null,
      ),
      'Second diagonals trade by right': (
        'ecd_change_places',
        {
          'who': ['secondDiagonals'],
          'hand': 'right',
        },
        null,
      ),
      // Change places' `hand` is the side passed, so a shoulder is that
      // side (the maintainer, 26 November 2026).
      'trade by right shoulder': ('ecd_change_places', {'hand': 'right'}, null),
      'role1s change by R shoulder': (
        'ecd_change_places',
        {
          'who': ['role1s'],
          'hand': 'right',
        },
        null,
      ),
      'role1s change by the left shoulder': (
        'ecd_change_places',
        {
          'who': ['role1s'],
          'hand': 'left',
        },
        null,
      ),
      // `pass ... by` a side is the shoulder passed.
      'Pass P by L': (
        'ecd_pass_through',
        {
          'who': ['partners'],
          'shoulder': 'left',
        },
        null,
      ),
      'Pass P by R': (
        'ecd_pass_through',
        {
          'who': ['partners'],
          'shoulder': 'right',
        },
        null,
      ),
      'Pass Partner by Right': (
        'ecd_pass_through',
        {
          'who': ['partners'],
          'shoulder': 'right',
        },
        null,
      ),
      'Pass Partner by Left': (
        'ecd_pass_through',
        {
          'who': ['partners'],
          'shoulder': 'left',
        },
        null,
      ),
      'Pass N by R': (
        'ecd_pass_through',
        {
          'who': ['neighbors'],
          'shoulder': 'right',
        },
        null,
      ),
      // `all`/`everyone` adds no dancers to a pair named after it.
      'Everyone Partner two-hand turn': (
        'ecd_two_hand_turn',
        {
          'who': ['partners'],
        },
        null,
      ),
      'All Partner Set': (
        'ecd_set',
        {
          'who': ['partners'],
        },
        null,
      ),
      'All Turn single left': (
        'ecd_turn_single',
        {
          'who': ['everyone'],
          'shoulder': 'left',
        },
        null,
      ),
      'Partners all 2-hand turn': (
        'ecd_two_hand_turn',
        {
          'who': ['partners'],
        },
        null,
      ),
      'Partner Set Right and Left advancing': (
        'ecd_set',
        {
          'who': ['partners'],
          'direction': 'right',
          'where': 'forward',
          'bothSides': true,
        },
        null,
      ),
      'First Corner Set R & L': (
        'ecd_set',
        {
          'who': ['firstCorners'],
          'direction': 'right',
          'bothSides': true,
        },
        null,
      ),
      'Second Corner Set L & R': (
        'ecd_set',
        {
          'who': ['secondCorners'],
          'direction': 'left',
          'bothSides': true,
        },
        null,
      ),
      // A turn single holds no direction of travel: `forward` is the note.
      'Turn single right forward': (
        'ecd_turn_single',
        {'shoulder': 'right'},
        'forward',
      ),
      'Lines of three go forward and back': (
        'ecd_forward_and_back',
        {'formation': 'linesOfThree', 'distance': 'double', 'goBack': true},
        null,
      ),
      // A couple's partner is the couple's own two dancers.
      'Ones Partner Set': (
        'ecd_set',
        {
          'who': ['ones'],
        },
        null,
      ),
      'Ones Partner right-hand turn 1.5': (
        'ecd_hand_turn',
        {
          'who': ['ones'],
          'hand': 'right',
          'travel': 1.5,
        },
        null,
      ),
      // Who follows a cast has no parameter: the words are the note.
      'Second corners cast partner follow': (
        'ecd_cast',
        {
          'who': ['secondCorners'],
        },
        'partner follow',
      ),
    };
    for (final MapEntry(key: line, value: (move, params, note))
        in cases.entries) {
      test(line, () {
        for (final figure in [
          _one(line),
          parseEcdFigureLine(line, ringDancers: 4)!,
        ]) {
          expect(figure.move, move, reason: line);
          expect(figure.params, params, reason: line);
          expect(figure.note, note, reason: line);
          expect(_ecd.validateFigure(figure), isEmpty, reason: line);
        }
      });
    }

    test('`cross and go below` is a trade by the right, then a cast down one '
        'place', () {
      for (final line in const [
        'Ones cross and go below',
        '1s cross & go below',
        'Ones cross over and go below',
        'Ones cross and go outside below',
        'Ones cross and go outside below the twos who move up',
        'Ones cross by Right and go outside below the twos who move up',
        'Ones cross over and go below the Twos 2 moving up',
      ]) {
        final f = _one(line);
        expect(f.isSequence, isTrue, reason: line);
        expect(f.subFigures.map((s) => [s.move, s.params]), [
          [
            'ecd_change_places',
            {
              'who': ['ones'],
              'hand': 'right',
            },
          ],
          [
            'ecd_cast',
            {
              'who': ['ones'],
              'direction': 'down',
              'places': 1,
            },
          ],
        ], reason: line);
      }
    });

    test('the twos moving up after `go below` is the note', () {
      expect(
        _one('Ones cross and go outside below the twos who move up').note,
        'outside below the twos who move up',
      );
      expect(
        _one('Ones cross over and go below the Twos 2 moving up').note,
        'below the Twos 2 moving up',
      );
      expect(
        _one('Ones cross by left and go below').subFigures.first.params['hand'],
        'left',
      );
    });

    test('a side an aside names is the trade\'s side; a cross stating more '
        'stays a cross', () {
      for (final (line, hand) in const [
        ('Ones (take left hands) cross and go below', 'left'),
        ('Ones cross (passing left) and go below', 'left'),
        ('Ones (take right hands) cross and go below', 'right'),
      ]) {
        final first = _one(line).subFigures.first;
        expect(first.move, 'ecd_change_places', reason: line);
        expect(first.params['hand'], hand, reason: line);
      }
      for (final line in const [
        'Ones cross diagonally and go below',
        'Ones cross facing up and go below',
        'Ones cross by right (passing left) and go below',
        'Ones (take left hands, then right) cross and go below',
      ]) {
        expect(_one(line).subFigures.first.move, 'ecd_cross', reason: line);
      }
    });

    test('`go below` words already in an aside are left as they are', () {
      for (final line in const [
        'Ones cross and cast (go outside below)',
        'Ones cross and cast (go below the twos who move up)',
      ]) {
        final f = parseEcdFigureLine(line, beats: 8);
        expect(f?.isCustom, isFalse, reason: line);
      }
    });

    test('a couple passing its own partner by a side trades places', () {
      for (final (line, who, hand) in const [
        ('Ones pass P by R', 'ones', 'right'),
        ('Twos pass partner by left', 'twos', 'left'),
      ]) {
        final f = _one(line);
        expect(f.move, 'ecd_change_places', reason: line);
        expect(f.params, {
          'who': [who],
          'hand': hand,
        }, reason: line);
      }
      // With no couple, a pass of partners is still a pass through.
      expect(_one('Pass P by R').move, 'ecd_pass_through');
    });

    // Until ECD v2 the dancers faced were the turn single's note; since
    // #2861 (the maintainer, 13 December 2026) they are its end facing.
    test('`turn single … face P` ends facing them, as its end facing', () {
      for (final (line, shoulder, whom, note) in const [
        ('Turn single right face P', 'right', 'partners', null),
        ('Turn single left face N', 'left', 'neighbors', null),
        ('Turn single right forward face P', 'right', 'partners', 'forward'),
      ]) {
        final f = _one(line);
        expect(f.move, 'ecd_turn_single', reason: line);
        expect(f.params['shoulder'], shoulder, reason: line);
        expect(f.params['endFacing'], ecdEndFacingDancer, reason: line);
        expect(f.params[ecdEndFacingWhomParam], whom, reason: line);
        expect(f.note, note, reason: line);
      }
      // A move with its own end facing still reads a direction.
      expect(_one('Partners cross face up').params['endFacing'], 'up');
    });

    test('`(PR, NL, …)` names who a rights and lefts or a circular hey starts '
        'with and its first side', () {
      for (final (line, move, side, whom, value) in const [
        (
          '4 changes of Rights & Lefts (PR, NL, PR, NL)',
          'ecd_rights_and_lefts',
          'hand',
          'partners',
          'right',
        ),
        (
          '2 changes of Lefts & Rights (PL, NR)',
          'ecd_rights_and_lefts',
          'hand',
          'partners',
          'left',
        ),
        (
          '3 changes of a Circular Hey (PR,NL,PR)',
          'ecd_circular_hey',
          'shoulder',
          'partners',
          'right',
        ),
        (
          '2 changes of rights and lefts (NL, PR)',
          'ecd_rights_and_lefts',
          'hand',
          'neighbors',
          'left',
        ),
      ]) {
        final f = _one(line);
        expect(f.move, move, reason: line);
        expect(f.params['whom'], whom, reason: line);
        expect(f.params[side], value, reason: line);
        expect(f.note, isNull, reason: line);
      }
      // Beside another aside, or written with semicolons, they still read,
      // and the other aside stays the note.
      final beside = _one('2 changes of Lefts & Rights (PL, NR) (quickly)');
      expect(beside.params['whom'], 'partners');
      expect(beside.params['hand'], 'left');
      expect(beside.note, 'quickly');
      expect(
        _one('2 changes of rights and lefts (PR;NL)').params['whom'],
        'partners',
      );
      final spaced = _one('4 changes of rights and lefts (PR; NL; PR; NL)');
      expect(spaced.params['whom'], 'partners');
      expect(spaced.params['hand'], 'right');
      expect(spaced.note, isNull);
      // Passes that do not alternate, number other than the changes, or are
      // only one pass, stay as written.
      for (final line in const [
        '2 changes of Rights & Lefts (PR, NL,NR hold on)',
        '4 changes of Rights & Lefts (PR, NL)',
        '2 changes of Rights & Lefts (PR, PL)',
        'Rights and lefts (PR)',
      ]) {
        final f = _one(line);
        expect(f.params.containsKey('whom'), isFalse, reason: line);
        expect(f.note, isNotNull, reason: line);
      }
    });

    for (final (name, move, side) in const [
      ('Circular hey', 'ecd_circular_hey', 'shoulder'),
      ('Rights and lefts', 'ecd_rights_and_lefts', 'hand'),
    ]) {
      for (final passes in const ['PR, NL', 'PR, NL, PR']) {
        for (final changes in [null, 4, passes.split(',').length]) {
          final prefix = changes == null ? '' : '$changes changes of ';
          final line = '$prefix$name ($passes)';
          test('pass-list count preservation: $line', () {
            final matched = changes == passes.split(',').length;
            final expectedParams = <String, Object?>{
              'changes': ?changes,
              if (matched) 'whom': 'partners',
              if (matched) side: 'right',
            };
            for (final figure in [parseEcdFigureLine(line)!, _one(line)]) {
              expect(figure.move, move);
              expect(figure.params, expectedParams);
              expect(figure.note, matched ? isNull : passes);
              expect(_ecd.validateFigure(figure), isEmpty);
              if (!matched) {
                expect(
                  FigureRenderer(
                    _ecd,
                  ).renderFreeText(figure.note!, Dialect.canonical),
                  passes,
                );
              }
            }
          });
        }
      }
    }

    test('`pass <side> shoulder` before other words and a movement is still '
        'its shoulder', () {
      final hey = _one('1s pass right shoulder half hey for three');
      expect(hey.move, 'ecd_hey_for_three');
      expect(hey.params, {
        'who': ['ones'],
        'shoulder': 'right',
        'fraction': 'half',
      });
      final circular = _one('pass left shoulder 3 changes circular hey');
      expect(circular.move, 'ecd_circular_hey');
      expect(circular.params, {'changes': 3, 'shoulder': 'left'});
    });

    test('`go below` is a cast only after a cross', () {
      for (final line in const [
        '1s cast and go below',
        '1s lead down and go below',
        'half figure eight and go below',
        'go below',
      ]) {
        final f = parseEcdFigureLine(line, beats: 8);
        expect(f?.isCustom, isTrue, reason: line);
      }
    });

    test('a hand and a shoulder that disagree in a change of places are not '
        'read', () {
      final f = parseEcdFigureLine(
        'change places right hand passing left shoulder',
        beats: 8,
      );
      expect(f?.isCustom, isTrue);
    });

    test('a shoulder after other movements reads as their shoulder', () {
      for (final (line, move) in const [
        ('partners cross by the right shoulder', 'ecd_cross'),
        ('1st corners pass by the right shoulder', 'ecd_pass_through'),
      ]) {
        final f = _one(line);
        expect(f.move, move, reason: line);
        expect(f.params['shoulder'], 'right', reason: line);
      }
    });

    test('a couple\'s partner joined to other dancers is not absorbed', () {
      final f = parseEcdFigureLine('Ones partner and twos set', beats: 8);
      expect(f?.isCustom, isTrue);
    });

    test('an imported bar range is the count of a trade', () {
      final f = parseEcdFigureLine(
        '(7-8) Second corners trade by right',
        meter: '2/2',
      )!;
      expect(f.move, 'ecd_change_places');
      expect(f.params, {
        'who': ['secondCorners'],
        'hand': 'right',
        'beats': 4,
      });
    });

    test('`pass right shoulder` before a movement is still its shoulder', () {
      final f = _one('1s pass right shoulder cross');
      expect(f.move, 'ecd_cross');
      expect(f.params, {
        'who': ['ones'],
        'shoulder': 'right',
      });
    });

    test('words these readings could guess at stay custom', () {
      for (final line in const [
        // A pass by a hand is a pull by, not a pass through.
        'Pass P by the right hand',
        // Ones and their neighbors: only a couple's own partner is a trade.
        'Ones pass N by R',
        // A couple's neighbour is other dancers: not the couple's own.
        'Ones Neighbor Set',
        // Who follows a movement other than a cast has nowhere to go.
        'Ones lead down partner follow',
        // What the twos do that is not moving up: two figures.
        'Ones cross and go outside below the twos while the twos WAIT',
        // The passes after a colon rather than in brackets.
        '3 changes of a circular hey: pass PR, NL, PR',
      ]) {
        expect(_typed(line).single.isCustom, isTrue, reason: line);
      }
    });
  });

  // Wordings callers write for figures the taxonomy already holds, which the
  // grammar did not read (the maintainer's go-ahead of 10 December 2026 to fix
  // the parser before revising the taxonomy). Every phrase here is our own.
  group('wordings the grammar reads (parser gaps)', () {
    Figure read(String line, {int beats = 8, int? ring = 4}) {
      final f = parseEcdFigureLine(line, beats: beats, ringDancers: ring);
      expect(f, isNotNull, reason: line);
      return f!;
    }

    /// [line] read as one figure of [move] with exactly [params] (the line's
    /// count included).
    void reads(
      String line,
      String move,
      Map<String, Object?> params, {
      int beats = 8,
      int? ring = 4,
    }) {
      final f = read(line, beats: beats, ring: ring);
      expect(f.isCustom, isFalse, reason: line);
      expect(f.move, move, reason: line);
      expect(f.params, {...params, 'beats': beats}, reason: line);
    }

    /// [line] read as a sequence of [steps] (move, params), under its count.
    void readsSteps(
      String line,
      List<(String, Map<String, Object?>)> steps, {
      int beats = 8,
      int? ring = 4,
    }) {
      final f = read(line, beats: beats, ring: ring);
      expect(f.move, sequenceMove, reason: line);
      expect(f.beats, beats, reason: line);
      expect(
        [
          for (final c in f.subFigures) {'move': c.move, ...c.params},
        ],
        [
          for (final (move, params) in steps) {'move': move, ...params},
        ],
        reason: line,
      );
    }

    void staysCustom(String line, {int? ring = 4}) {
      expect(read(line, ring: ring).isCustom, isTrue, reason: line);
    }

    group('sentences and `;` clauses are steps of one sequence', () {
      test('each sentence is read on its own, under the line\'s count', () {
        readsSteps('Partners set. Turn single to the left.', [
          (
            'ecd_set',
            {
              'who': ['partners'],
            },
          ),
          ('ecd_turn_single', {'shoulder': 'left'}),
        ]);
        readsSteps('star right; circle left', [
          ('ecd_star', {'hand': 'right'}),
          ('ecd_circle', {'direction': 'left'}),
        ], beats: 16);
      });

      test('a sentence\'s own sequence is opened into the line\'s', () {
        readsSteps('Neighbors set and turn single! Star left.', [
          (
            'ecd_set',
            {
              'who': ['neighbors'],
            },
          ),
          (
            'ecd_turn_single',
            {
              'who': ['neighbors'],
            },
          ),
          ('ecd_star', {'hand': 'left'}),
        ], beats: 16);
      });

      test('a meanwhile is one step of the sequence', () {
        final f = read('1s cast as 2s lead up. All circle left.', beats: 16);
        expect(f.move, sequenceMove);
        expect(f.subFigures.map((c) => c.move), [meanwhileMove, 'ecd_circle']);
      });

      test('a sentence that opens with `while` is the other side', () {
        final f = read('1s cast down. While 2s lead up.');
        expect(f.move, meanwhileMove);
        expect(f.subFigures.map((c) => c.move), ['ecd_cast', 'ecd_lead']);
      });

      test('a line of more steps than a sequence holds stays custom', () {
        staysCustom('Set. Turn single. Circle left. Star right. Cross over.');
      });

      test('a line that reads with its stops ignored still does', () {
        // A sentence that opens with a connector, or a capital after an
        // abbreviation's stop, does not read alone: the line reads as it did
        // before stops ended sentences.
        readsSteps('Neighbors set. Then turn single', [
          (
            'ecd_set',
            {
              'who': ['neighbors'],
            },
          ),
          (
            'ecd_turn_single',
            {
              'who': ['neighbors'],
            },
          ),
        ]);
        readsSteps('star left. And back', [
          ('ecd_star', {'hand': 'left'}),
          ('ecd_star', {'destination': 'place'}),
        ]);
        reads('2s turn L. Hand', 'ecd_hand_turn', {
          'who': ['twos'],
          'hand': 'left',
        });
        reads('half Fig. Eight', 'ecd_figure_eight', {'fraction': 'half'});
        expect(
          read('2s cast. As 1s lead up and set, 3s cast.').move,
          meanwhileMove,
        );
      });

      test('any sentence that does not read keeps the line custom', () {
        staysCustom('Circle left. Wander about the hall.');
      });

      test('a stop after an abbreviation the grammar reads ends a sentence '
          'only before a capital', () {
        reads('1s half fig. 8 through 2s', 'ecd_figure_eight', {
          'who': ['ones'],
          'whom': 'twos',
          'fraction': 'half',
        });
        readsSteps('R. hand turn ptr. Set.', [
          (
            'ecd_hand_turn',
            {
              'who': ['partners'],
              'hand': 'right',
            },
          ),
          ('ecd_set', {}),
        ]);
      });

      test('a `:` names what follows, so the line is not read', () {
        staysCustom('Siding: partners shoulder round right');
        staysCustom('Neighbors set: turn single');
      });

      test('an import reads a `;` line whole when a clause does not read '
          'alone', () {
        final read = readEcdLineFigures(
          '2s cast up; while 1s lead down',
          beats: 8,
          ringDancers: 4,
        );
        expect(read.single.move, meanwhileMove);
        expect(read.single.subFigures.map((f) => f.move), [
          'ecd_cast',
          'ecd_lead',
        ]);
      });

      test('an import still reads a `;` line as one figure per clause', () {
        expect(
          readEcdLineFigures(
            'star right; circle left',
            beats: 8,
            ringDancers: 4,
          ).map((f) => f.move),
          ['ecd_star', 'ecd_circle'],
        );
      });
    });

    test('a stop or `;` at either end states nothing', () {
      reads('2s circle right;', 'ecd_circle', {
        'who': ['twos'],
        'direction': 'right',
      });
      reads('; star right.', 'ecd_star', {'hand': 'right'});
    });

    test('`the` before dancers adds nothing', () {
      reads('3s gate the 2s', 'ecd_gate', {
        'who': ['threes'],
        'whom': 'twos',
      });
      reads('The first corners set', 'ecd_set', {
        'who': ['firstCorners'],
      });
      // `the top` is still where a cast ends, not dancers.
      reads('1s cast to the top', 'ecd_cast', {
        'who': ['ones'],
        'destination': 'top',
      });
    });

    group('abbreviations', () {
      test('M and W, alone or with a couple\'s number', () {
        reads('W cross', 'ecd_cross', {
          'who': ['role2s'],
        });
        reads('M1 set to W2', 'ecd_set', {
          'who': ['onesRole1'],
          'whom': 'twosRole2',
        });
        reads('2M fall back', 'ecd_fall_back', {
          'who': ['twosRole1'],
        });
      });

      test('RHT, LHT, RHA, LHA', () {
        reads('RHT ptr', 'ecd_hand_turn', {
          'who': ['partners'],
          'hand': 'right',
        });
        reads('nbr LHT', 'ecd_hand_turn', {
          'who': ['neighbors'],
          'hand': 'left',
        });
        reads('LHA once round', 'ecd_star', {'hand': 'left', 'places': 4});
        reads('RHA', 'ecd_star', {'hand': 'right'});
      });

      test('Rsh, Lsh, R-sh', () {
        reads('Partners siding Lsh', 'ecd_siding', {
          'who': ['partners'],
          'shoulder': 'left',
        });
        reads('Neighbors R-sh shoulder round', 'ecd_shoulder_round', {
          'who': ['neighbors'],
          'shoulder': 'right',
        });
      });

      test('ptr, nbr, CW, ACW', () {
        reads('1s orbit ACW', 'ecd_orbit', {
          'who': ['ones'],
          'direction': 'counterclockwise',
        });
        reads('Ptr arm right', 'ecd_arm_turn', {
          'who': ['partners'],
          'hand': 'right',
        });
      });

      test('R-file and L-file', () {
        reads('L-file cast down', 'ecd_cast', {
          'who': ['leftFile'],
          'direction': 'down',
        });
        reads('R-file set to L-file', 'ecd_set', {
          'who': ['rightFile'],
          'whom': 'leftFile',
        });
      });

      test('#1L names a dancer by position, which no selector holds', () {
        staysCustom('#1L cast');
      });
    });

    group('a set to one side or to both (#2850)', () {
      test('one side named alone is that side only', () {
        for (final line in [
          'set left',
          'set to the left',
          'set left only',
          'set to the left only',
        ]) {
          reads(line, 'ecd_set', {'direction': 'left', 'bothSides': false});
        }
        reads('set right', 'ecd_set', {
          'direction': 'right',
          'bothSides': false,
        });
      });

      test('two sides named start on the first', () {
        for (final line in ['set left and right', 'set L & R']) {
          reads(line, 'ecd_set', {'direction': 'left', 'bothSides': true});
        }
        reads('set right and left', 'ecd_set', {
          'direction': 'right',
          'bothSides': true,
        });
      });

      test('a set to one side that names none reads back', () {
        reads('set to one side', 'ecd_set', {'bothSides': false});
        staysCustom('set to one side and right');
      });

      test('a set that names no side keeps the default, both sides', () {
        reads('set', 'ecd_set', {});
      });

      test('`only` with no side, or after both sides, is not read', () {
        staysCustom('set only');
        staysCustom('set right and left only');
      });

      test('one-sided and two-sided sets of a side read differently', () {
        expect(
          read('set left').params,
          isNot(read('set left and right').params),
        );
      });
    });

    group('`and back`', () {
      test('a lead down the middle and back is two leads', () {
        readsSteps('1s lead down the middle and back', [
          (
            'ecd_lead',
            {
              'who': ['ones'],
              'where': 'down',
            },
          ),
          (
            'ecd_lead',
            {
              'who': ['ones'],
              'where': 'back',
            },
          ),
        ]);
      });

      test('a lead up or down a double is not a forward and back', () {
        // A lead is not always a forward and back, and holds no distance
        // (the maintainer, 10 December 2026).
        staysCustom('2s lead down a double and back');
        staysCustom('Partners lead up a single');
      });

      test('a chain and back is a chain, then one back to place', () {
        readsSteps('Role2s chain and back', [
          (
            'ecd_chain',
            {
              'who': ['role2s'],
            },
          ),
          ('ecd_chain', {'destination': 'place'}),
        ], beats: 16);
      });

      test('a balance forward and back is one balance forward', () {
        // The maintainer, 10 December 2026.
        reads('Neighbors balance forward and back', 'ecd_balance', {
          'who': ['neighbors'],
          'where': 'forward',
        });
        staysCustom('Neighbors balance across and back');
      });
    });

    test('`lines` before a fall back states no dancers', () {
      reads('Lines fall back a single', 'ecd_fall_back', {
        'distance': 'single',
      });
    });

    group('a ring\'s size as `hands`', () {
      test('`circle 6-hands to right once round`', () {
        reads('Circle 6-hands to right once round', 'ecd_circle', {
          'direction': 'right',
          'places': 6,
        }, ring: null);
      });

      test('`hands six` names a circle of six', () {
        reads('Hands six to the right halfway', 'ecd_circle', {
          'direction': 'right',
          'places': 3,
        }, ring: null);
      });

      test('a size with no fraction has nowhere to go', () {
        staysCustom('Hands four, star right');
        staysCustom('Circle six hands to the left', ring: 6);
      });
    });

    group('the dancers or side after the movement', () {
      test('`with` names who dance a pair movement, beside `all`', () {
        reads(
          'Everyone back to back with neighbor by the right shoulder',
          'ecd_back_to_back',
          {
            'who': ['neighbors'],
            'shoulder': 'right',
          },
        );
        reads('Swing with neighbor', 'ecd_swing', {
          'who': ['neighbors'],
        });
      });

      test('`with` two sets of dancers, or beside other dancers, is not '
          'read', () {
        staysCustom('All siding with partners and neighbors');
        staysCustom('1s swing with 2s');
      });

      test('a comma before the side passed', () {
        reads(
          'Neighbors change places, passing by the left shoulder',
          'ecd_change_places',
          {
            'who': ['neighbors'],
            'hand': 'left',
          },
        );
        reads('Corners turn once around, by the right', 'ecd_hand_turn', {
          'who': ['corners'],
          'hand': 'right',
          'travel': 1.0,
        });
      });
    });

    group('slipping', () {
      test('`slip up`/`slip down` is a galop', () {
        reads('1s slip down the middle and back', 'ecd_galop', {
          'who': ['ones'],
          'where': 'down',
          'goBack': true,
        });
      });

      test('`slipping circle` is a circle\'s slipping step', () {
        reads('Slipping circle to the right', 'ecd_circle', {
          'direction': 'right',
          'step': 'slipping',
        });
      });
    });

    // #2873: a hey for five, a movement of its own (the maintainer's choice
    // of 13 December 2026), and every hey under each of its names.
    group('hey for five', () {
      test('each spelling #2873 names, and `hey of five`', () {
        for (final line in const [
          'hey for five',
          'hey for 5',
          'reel of five',
          'reel of 5',
          // Hyphens read as spaces, so this is `reel for 5`.
          'reel-for-5',
          'reel for five',
          'hey of five',
        ]) {
          reads(line, 'ecd_hey_for_five', const {});
        }
      });

      test('a fraction and a path, as the other heys take', () {
        reads('half hey for five along', 'ecd_hey_for_five', {
          'where': 'along',
          'fraction': 'half',
        });
        reads('hey for 5 halfway', 'ecd_hey_for_five', {'fraction': 'half'});
      });

      test('every hey reads under `hey of`, `reel of` and `reel for`', () {
        const heys = {
          'three': ('3', 'ecd_hey_for_three'),
          'four': ('4', 'ecd_hey_for_four'),
          'five': ('5', 'ecd_hey_for_five'),
          'six': ('6', 'ecd_hey_for_six'),
        };
        for (final MapEntry(key: word, value: (numeral, move))
            in heys.entries) {
          for (final name in const [
            'hey for',
            'hey of',
            'reel of',
            'reel for',
          ]) {
            reads('$name $word', move, const {});
            reads('$name $numeral', move, const {});
          }
        }
      });

      // #2861: every movement that takes a destination takes an end facing,
      // the hey for five included.
      test('an end facing, as the other heys take', () {
        reads('hey for five and face up', 'ecd_hey_for_five', {
          'endFacing': 'up',
        });
      });

      // `reel for` is new: a line naming a reel of couples is still not a
      // hey for that many dancers.
      test('a reel for three couples is not a hey for three', () {
        staysCustom('reel for three couples');
        staysCustom('tandem reel for three couples');
      });

      // Danced by the set, as the other heys are (R2).
      test('it never takes an earlier step\'s subject', () {
        readsSteps('1s set and hey for five', [
          (
            'ecd_set',
            {
              'who': ['ones'],
            },
          ),
          ('ecd_hey_for_five', const {}),
        ]);
      });
    });

    // #2874: the set winding in towards the centre of a ring, or out of it.
    group('spiral', () {
      test('in or out, a direction and how far round', () {
        reads('1s spiral in clockwise once and a half', 'ecd_spiral', {
          'who': ['ones'],
          'inOut': 'in',
          'direction': 'clockwise',
          'travel': 1.5,
        });
        reads('All spiralling out ACW', 'ecd_spiral', {
          'who': ['everyone'],
          'inOut': 'out',
          'direction': 'counterclockwise',
        });
        reads('spiraling in twice', 'ecd_spiral', {
          'inOut': 'in',
          'travel': 2.0,
        });
        reads('Spiral, to original places', 'ecd_spiral', {
          'destination': 'originalPlaces',
        });
      });

      test('its display reads back', () {
        reads('ones spiral in clockwise 1½, to original places', 'ecd_spiral', {
          'who': ['ones'],
          'inOut': 'in',
          'direction': 'clockwise',
          'travel': 1.5,
          'destination': 'originalPlaces',
        });
        reads('spiral out once', 'ecd_spiral', {'inOut': 'out', 'travel': 1.0});
      });

      // A spiral is danced by the set, as a circle is: `1s set and spiral
      // in` does not say the 1s spiral alone (R2).
      test('it never takes an earlier step\'s subject', () {
        readsSteps('1s set and spiral in', [
          (
            'ecd_set',
            {
              'who': ['ones'],
            },
          ),
          ('ecd_spiral', {'inOut': 'in'}),
        ]);
      });

      test('a fall back after it is its own figure, in order', () {
        readsSteps('spiral in, fall back', [
          ('ecd_spiral', {'inOut': 'in'}),
          ('ecd_fall_back', const {}),
        ]);
      });
    });

    group('the head and side couples (ECD taxonomy v2, #2864)', () {
      test('heads and sides, as couples', () {
        reads('Heads forward and back', 'ecd_forward_and_back', {
          'who': ['headCouples'],
          'distance': 'double',
          'goBack': true,
        });
        reads('Head couples forward and back', 'ecd_forward_and_back', {
          'who': ['headCouples'],
          'distance': 'double',
          'goBack': true,
        });
        readsSteps('Heads cross and go below', [
          (
            'ecd_change_places',
            {
              'who': ['headCouples'],
              'hand': 'right',
            },
          ),
          (
            'ecd_cast',
            {
              'who': ['headCouples'],
              'direction': 'down',
              'places': 1,
            },
          ),
        ]);
      });

      test('the head and side dancers by role, in the role words it reads', () {
        // The scrub makes each role word `role1s` or `role2s` first.
        reads('Head men cross', 'ecd_cross', {
          'who': ['headRole1s'],
        });
        reads('Head ladies cross', 'ecd_cross', {
          'who': ['headRole2s'],
        });
        reads('Head larks cast down', 'ecd_cast', {
          'who': ['headRole1s'],
          'direction': 'down',
        });
        reads('Side gents cross', 'ecd_cross', {
          'who': ['sideRole1s'],
        });
        reads('Side women lead out', 'ecd_lead', {
          'who': ['sideRole2s'],
          'where': 'out',
        });
      });

      test('the display reads back', () {
        // Canonical text keeps the role token (`head role1s cross`).
        reads('head role1s cross', 'ecd_cross', {
          'who': ['headRole1s'],
        });
        reads('head couples cross', 'ecd_cross', {
          'who': ['headCouples'],
        });
      });

      test('a bare `sides` is not read as the side couples', () {
        // In a longways set "the sides" may be the side lines. A bare
        // `heads` is read wherever dancers go, in any formation.
        staysCustom('Set to the sides');
        staysCustom('Sides forward and back');
        reads('Set to the heads', 'ecd_set', {'whom': 'headCouples'});
      });

      test('a singular head or side dancer names them all', () {
        // As a bare `Man cross` names every role1 dancer.
        reads('Head man cross', 'ecd_cross', {
          'who': ['headRole1s'],
        });
        reads('Side lady cross', 'ecd_cross', {
          'who': ['sideRole2s'],
        });
        reads('Head lady and side gent cross', 'ecd_cross', {
          'who': ['headRole2s', 'sideRole1s'],
        });
      });

      test('a head or side carries over `and` to a bare role word', () {
        // `Head man and lady` is the head man and the head lady, not the
        // head men and every lady.
        reads('Head man and lady set', 'ecd_set', {
          'who': ['headRole1s', 'headRole2s'],
        });
        reads('Head men and ladies cross', 'ecd_cross', {
          'who': ['headRole1s', 'headRole2s'],
        });
        reads('Side lady and man cross', 'ecd_cross', {
          'who': ['sideRole2s', 'sideRole1s'],
        });
        reads('Head leads and follows set', 'ecd_set', {
          'who': ['headRole1s', 'headRole2s'],
        });
        // Anything else after `and` is its own group.
        reads('Head man and partner cross', 'ecd_cross', {
          'who': ['headRole1s', 'partners'],
        });
        reads('Head man and the ladies set', 'ecd_set', {
          'who': ['headRole1s', 'role2s'],
        });
        reads('Ladies and head men set', 'ecd_set', {
          'who': ['role2s', 'headRole1s'],
        });
        // A comma joins as `and` does.
        reads('Head men, ladies cross', 'ecd_cross', {
          'who': ['headRole1s', 'headRole2s'],
        });
        // A role already named is not named twice: the later one is all of
        // them, as it read before the carry.
        reads('Head men and men set', 'ecd_set', {
          'who': ['headRole1s', 'role1s'],
        });
        reads('Head men and ladies and men set', 'ecd_set', {
          'who': ['headRole1s', 'headRole2s', 'role1s'],
        });
      });

      test('a singular `side` with nothing after it is still siding', () {
        // `Side lady` is the role2s siding, as it was before the singular
        // named the side dancers.
        reads('Side lady', 'ecd_siding', {
          'who': ['role2s'],
        });
        readsSteps('Side man, turn single', [
          (
            'ecd_siding',
            {
              'who': ['role1s'],
            },
          ),
          ('ecd_turn_single', <String, Object?>{}),
        ]);
        readsSteps('Side man and turn single', [
          (
            'ecd_siding',
            {
              'who': ['role1s'],
            },
          ),
          ('ecd_turn_single', <String, Object?>{}),
        ]);
        reads('Side man and lady', 'ecd_siding', {
          'who': ['role1s', 'role2s'],
        });
        // A dancer joined on before the movement still names the side men.
        reads('Side man and head lady cross', 'ecd_cross', {
          'who': ['sideRole1s', 'headRole2s'],
        });
        readsSteps('Set and side lady', [
          ('ecd_set', <String, Object?>{}),
          (
            'ecd_siding',
            {
              'who': ['role2s'],
            },
          ),
        ]);
      });
    });

    group('the end and middle dancers by role (ECD v3)', () {
      test('in the role words it reads', () {
        reads('End men cross', 'ecd_cross', {
          'who': ['endRole1s'],
        });
        reads('Middle ladies cross', 'ecd_cross', {
          'who': ['middleRole2s'],
        });
        reads('End leads cross', 'ecd_cross', {
          'who': ['endRole1s'],
        });
        reads('Middle man cross', 'ecd_cross', {
          'who': ['middleRole1s'],
        });
        reads('Set to the end ladies', 'ecd_set', {'whom': 'endRole2s'});
        reads('Set to the middle men', 'ecd_set', {'whom': 'middleRole1s'});
      });

      test('an end or middle carries over `and` to a bare role word', () {
        reads('End men and ladies cross', 'ecd_cross', {
          'who': ['endRole1s', 'endRole2s'],
        });
        reads('Middle man and end ladies set', 'ecd_set', {
          'who': ['middleRole1s', 'endRole2s'],
        });
        reads('End ladies, middle men and ladies cross', 'ecd_cross', {
          'who': ['endRole2s', 'middleRole1s', 'middleRole2s'],
        });
        reads('Middle men and the ladies set', 'ecd_set', {
          'who': ['middleRole1s', 'role2s'],
        });
      });

      test('the ends and the middles are read as before', () {
        reads('Ends lead out', 'ecd_lead', {
          'who': ['ends'],
          'where': 'out',
        });
        reads('Middle couples cross', 'ecd_cross', {
          'who': ['middles'],
        });
      });

      test('after another step, `end` before a role may be the verb', () {
        // "End men" may be how the turn finishes, so the men are not read as
        // whom it is danced with. "Middle" is no verb.
        staysCustom('Two hand turn, end men');
        staysCustom('Two hand turn 1 1/4 end men');
        for (final line in [
          'Two hand turn, end men facing out',
          'Two hand turn. End men facing out',
          'Two hand turn end men',
          'Right hand turn end ladies facing out',
          'Two hand turn 1 1/2 end men face partner',
          'Partners two hand turn, end ladies back to back',
          'Two hand turn, end men, circle left',
          'Two hand turn once around end ladies facing in',
          'Two hand turn halfway round end men',
          'Pass through end men facing out',
          'Partners gate. End men',
          'Gate end men face out',
          'Partners roll away. End men',
          'Ones lead through. End men',
        ]) {
          staysCustom(line);
        }
        // "To end" is the verb, and the turn is read as it was before.
        for (final where in [
          'in second place',
          'second place',
          'middle place',
        ]) {
          final turn = read('Two hand turn to end ladies $where');
          expect(turn.move, 'ecd_two_hand_turn', reason: where);
          expect('${turn.params}', isNot(contains('endRole2s')));
        }
        // After "with" it can only be dancers.
        reads('Two hand turn with end men', 'ecd_two_hand_turn', {
          'who': ['endRole1s'],
        });
        reads('Set to end men', 'ecd_set', {'whom': 'endRole1s'});
        expect(
          read('Partners set and end men right hand turn').move,
          sequenceMove,
        );
      });

      test(
        '"middle leads" is the dancers only where it cannot be the verb',
        () {
          for (final (line, param, who) in [
            ('Middle leads cross', 'who', ['middleRole1s']),
            ('End follows cross', 'who', ['endRole2s']),
            (
              'The middle leads and follows cross',
              'who',
              ['middleRole1s', 'middleRole2s'],
            ),
            ('Set to the middle leads', 'whom', 'middleRole1s'),
          ]) {
            expect(parseEcdFigureLine(line)?.params[param], who, reason: line);
          }
          // Read as dancers, the lead itself would be lost.
          for (final line in [
            'Middle leads, cast off',
            'The middle leads, cast off',
            'Middle leads, turn single',
            'End follows, turn single',
            'Ones cross and middle leads, cast off',
          ]) {
            expect(parseEcdFigureLine(line)?.isCustom, isTrue, reason: line);
          }
        },
      );

      test('they read back wherever the head dancers do', () {
        // The display of every movement that names dancers, with the head
        // dancers and then with the end or middle ones in their place.
        final renderer = FigureRenderer(ecdTaxonomy);
        final circle = Figure(move: 'ecd_circle');
        // Alone, and as the second of two steps, one after another or at once.
        final settings = <Figure Function(Figure)>[
          (f) => f,
          (f) => Figure.sequence(figures: [circle, f], beats: 16),
          (f) => Figure.meanwhile(figures: [circle, f], beats: 16),
        ];
        String? readBack(
          String move,
          String param,
          String token,
          Figure Function(Figure) setting, [
          Map<String, Object?> extra = const {},
        ]) {
          final list =
              ecdTaxonomy.moves[move]!.params[param]!.kind ==
              ParamKind.dancerList;
          final text = renderer.render(
            setting(
              testFigure(
                move: move,
                params: {
                  ...extra,
                  param: list ? [token] : token,
                },
              ),
            ),
            Dialect.larksRobins,
          );
          final back = read(text);
          if (back.isCustom) return null;
          return encodeFigures([back]);
        }

        const dancerKinds = {
          ParamKind.dancerSet,
          ParamKind.dancerPair,
          ParamKind.dancerList,
        };
        final compared = [0, 0, 0];
        var varied = 0;
        for (final MapEntry(key: move, value: def)
            in ecdTaxonomy.moves.entries) {
          for (final param in def.params.keys) {
            final spec = def.params[param]!;
            if (!(spec.choices?.contains('headRole1s') ?? false)) continue;
            // And with each choice of every other parameter, such as a way
            // (`lead up through end larks`).
            for (final MapEntry(key: other, value: otherSpec)
                in def.params.entries) {
              if (other == param || dancerKinds.contains(otherSpec.kind)) {
                continue;
              }
              for (final choice in otherSpec.choices ?? const <String>[]) {
                final extra = {other: choice};
                expect(
                  readBack(move, param, 'endRole1s', settings.first, extra),
                  readBack(
                    move,
                    param,
                    'headRole1s',
                    settings.first,
                    extra,
                  )?.replaceAll('headRole1s', 'endRole1s'),
                  reason: '$move.$param $extra',
                );
                varied++;
              }
            }
            for (final (n, setting) in settings.indexed) {
              final head = readBack(move, param, 'headRole1s', setting);
              for (final place in const ['end', 'middle']) {
                expect(
                  readBack(move, param, '${place}Role1s', setting),
                  head?.replaceAll('headRole1s', '${place}Role1s'),
                  reason: '$move.$param $place, setting $n',
                );
              }
              if (head != null && head.contains('headRole1s')) compared[n]++;
            }
          }
        }
        expect(compared, everyElement(greaterThan(40)));
        expect(varied, greaterThan(500));
      });
    });

    group('leads and follows, where a dancer is', () {
      // The scrub leaves "leads" and "follows" as written, since they are
      // also the verbs; the dancer table reads the plural role words.
      test('the plural role words', () {
        reads('Leads cross', 'ecd_cross', {
          'who': ['role1s'],
        });
        reads('Follows lead out', 'ecd_lead', {
          'who': ['role2s'],
          'where': 'out',
        });
        reads('Leads and follows set', 'ecd_set', {
          'who': ['role1s', 'role2s'],
        });
        reads('Set to the leads', 'ecd_set', {'whom': 'role1s'});
      });

      test('the head and side dancers by role', () {
        reads('Head leads cross', 'ecd_cross', {
          'who': ['headRole1s'],
        });
        reads('Side follows lead out', 'ecd_lead', {
          'who': ['sideRole2s'],
          'where': 'out',
        });
      });

      test('a singular `lead` or `follow` is still the verb', () {
        // Where a dancer could start the line, `lead` is the movement.
        reads('Lead down the middle', 'ecd_lead', {'where': 'down'});
      });
    });

    test('a bare `1` or `2` after a turn is how many times round', () {
      // Lines of the Caller's Box: dances 2267, 19325, 10384 and 90.
      for (final (line, move, times) in [
        ('Partner arm right 1', 'ecd_arm_turn', 1.0),
        ('Women arm right 2', 'ecd_arm_turn', 2.0),
        ('Partner two-hand turn 1', 'ecd_two_hand_turn', 1.0),
        ('Partner right shoulder round 1', 'ecd_shoulder_round', 1.0),
      ]) {
        final turn = readEcdLineFigures(line, beats: 8).single;
        expect((turn.move, turn.params['travel']), (move, times));
      }
    });

    group('An amount of a turn written with `&`', () {
      // The Caller's Box writes how far a turn goes as `1 & 1/2`: `Ones arm
      // right 1 & 1/2` (dance 11218), `Ones arm right 1 & 1/4` (dance
      // 11850).
      test('`1 & 1/2`, `1 & 1/4` and `1 & 3/4` read as `1 1/2` does', () {
        // Control: the words the grammar read before.
        reads('Ones arm right 1 1/2', 'ecd_arm_turn', {
          'who': ['ones'],
          'hand': 'right',
          'travel': 1.5,
        });
        // `&`, `+` and `and` are one word to the reader, spaced or not.
        for (final (words, amount) in [
          ('1 & 1/2', 1.5),
          ('1 and 1/2', 1.5),
          ('1&1/2', 1.5),
          ('1 + 1/2', 1.5),
          ('1 & 1/4', 1.25),
          ('1 and 1/4', 1.25),
          ('1 & 3/4', 1.75),
          ('1 and 3/4', 1.75),
        ]) {
          reads('Ones arm right $words', 'ecd_arm_turn', {
            'who': ['ones'],
            'hand': 'right',
            'travel': amount,
          });
        }
        // Every movement that takes an amount reads it as it reads `1 1/2`.
        for (final movement in [
          'Partners two-hand turn',
          'Partners back to back',
          'Ones gypsy',
          'Ones right hand turn',
        ]) {
          final amp = read('$movement 1 & 1/2');
          expect(amp.isCustom, isFalse, reason: movement);
          expect(amp.params['travel'], 1.5, reason: movement);
          expect(amp.params, read('$movement 1 1/2').params, reason: movement);
        }
        // With no ring known a circle keeps the amount as its note, as it
        // keeps `1 1/2`.
        final ringless = read('circle left 1 & 1/2', ring: null);
        expect(ringless.move, 'ecd_circle');
        expect(ringless.note, '1 and 1/2');
        expect(read('circle left 1 1/2', ring: null).note, '1 1/2');
      });

      test('the `and` after such an amount still starts another step', () {
        readsSteps('Ones arm right 1 & 1/2 and twos arm left 1 & 1/4', [
          (
            'ecd_arm_turn',
            {
              'who': ['ones'],
              'hand': 'right',
              'travel': 1.5,
            },
          ),
          (
            'ecd_arm_turn',
            {
              'who': ['twos'],
              'hand': 'left',
              'travel': 1.25,
            },
          ),
        ]);
      });

      test('an amount the reader has no words for stays unread, and no word '
          'is dropped', () {
        // Control: the worded amounts with `&` read before and still do.
        reads('Ones arm right once & a half', 'ecd_arm_turn', {
          'who': ['ones'],
          'hand': 'right',
          'travel': 1.5,
        });
        for (final line in [
          'Ones arm right 2 & 1/2',
          'Ones arm right 1 & 1/3',
          'Ones arm right 1 & 1',
          'Ones arm right 1 &',
          // The amount before the movement.
          'Men 1 & 1/2 arm right',
          // A movement that takes no amount.
          'Ones cast down 1 & 1/2',
        ]) {
          staysCustom(line);
        }
      });

      test('a `1 and 1/2` that is the end of one step and the start of the '
          'next reads as it did', () {
        // The 1 is the couple led through or faced, and `1/2 figure eight`
        // the next step: no amount is taken across the `and`.
        readsSteps('Twos lead up through couple 1 and 1/2 figure eight down', [
          (
            'ecd_lead',
            {
              'who': ['twos'],
              'where': 'up',
              'whom': 'ones',
            },
          ),
          (
            'ecd_figure_eight',
            {
              'who': ['twos'],
              'where': 'down',
              'fraction': 'half',
            },
          ),
        ]);
        readsSteps('Ones face couple 1 and 1/2 figure eight up', [
          (
            'ecd_face',
            {
              'who': ['ones'],
              'endFacing': 'facingDancer',
              'endFacingWhom': 'ones',
            },
          ),
          (
            'ecd_figure_eight',
            {
              'who': ['ones'],
              'where': 'up',
              'fraction': 'half',
            },
          ),
        ]);
      });
    });

    group('The Caller\'s Box\'s numbered dancers (#2981)', () {
      // The fourteen codes ECD did not read before, to the selector each
      // names (a fifteenth, `n5`, is declined below). Written out here, not
      // taken from `dancerWords`, so a change to the table's meaning shows as
      // a failing line rather than moving the test with it. `s-1` arrives as
      // the words `s 1` ([_innerHyphen]).
      const codes = <String, String>{
        'n0': 'prevNeighbors',
        'n1': 'neighbors',
        'n2': 'nextNeighbors',
        'n3': 'thirdNeighbors',
        'n4': 'fourthNeighbors',
        'p0': 'prevPartners',
        'p1': 'partners',
        'p2': 'nextPartners',
        'p3': 'thirdPartners',
        'p4': 'fourthPartners',
        'p5': 'fifthPartners',
        's1': 'shadows',
        's-1': 'shadows',
        's2': 'secondShadows',
      };

      test('as who, as whom and as the dancer faced', () {
        for (final MapEntry(key: code, value: selector) in codes.entries) {
          final c = code.toUpperCase();
          reads('$c courtesy turn', 'ecd_courtesy_turn', {
            'who': [selector],
          }, beats: 4);
          reads('ones courtesy turn $c', 'ecd_courtesy_turn', {
            'who': ['ones'],
            'whom': selector,
          }, beats: 4);
          reads('partners courtesy turn, face $c', 'ecd_courtesy_turn', {
            'who': ['partners'],
            'endFacing': 'facingDancer',
            'endFacingWhom': selector,
          }, beats: 4);
        }
      });

      test('the issue\'s line reads, and as an English dance\'s typed line', () {
        final f = read('partners courtesy turn, face N2', beats: 4);
        expect(f.move, 'ecd_courtesy_turn');
        // Typed into an English dance, it is ECD's own reading rather than
        // custom text, which is what shadowing contra's courtesy turn left it.
        final typed = parseFreeTextFigureEntry(
          'partners courtesy turn, face N2',
          taxonomy: _ecd,
          danceForm: DanceForm.ecd,
          formationShape: FormationShape.dupleMinor,
        );
        expect(typed, hasLength(1));
        expect(typed.single.move, 'ecd_courtesy_turn');
        expect(typed.single.params['endFacingWhom'], 'nextNeighbors');
      });

      test('a code reads as the words for the same dancers do', () {
        final byCode = read('partners courtesy turn, face N2', beats: 4);
        final byWords = read(
          'partners courtesy turn, face second neighbor',
          beats: 4,
        );
        expect(byCode.params, byWords.params);
        // It reads back in ECD's words, never as the code.
        final shown = FigureRenderer(_ecd).render(byCode, Dialect.canonical);
        expect(shown, contains('face second neighbor'));
        expect(shown.toLowerCase(), isNot(contains('n2')));
      });

      test('every key of dancerWords reads, bar the ones ECD has no selector '
          'for', () {
        // The guard against the two readers drifting: contra and ECD read the
        // same words. A key ECD does not read has to be named here, with its
        // reason, so adding one to `dancerWords` is a decision.
        const declined = {
          // `fifthNeighbors` is not an ECD selector (the maintainer, 13
          // December 2026: `N5` stays custom in an English dance).
          'n5',
        };
        for (final MapEntry(key: word, value: selector)
            in dancerWords.entries) {
          final spelled = RegExp(r'\d|^[a-z]$').hasMatch(word)
              ? word.toUpperCase()
              : word;
          final f = read('$spelled courtesy turn', beats: 4);
          if (declined.contains(word)) {
            expect(f.isCustom, isTrue, reason: word);
          } else {
            expect(f.isCustom, isFalse, reason: word);
            expect(f.params['who'], [selector], reason: word);
          }
        }
        expect(
          dancerWords.keys.where(declined.contains).length,
          declined.length,
          reason: 'a declined key that is no longer a dancerWords key',
        );
      });

      test('N5 and the codes with no token stay custom', () {
        for (final code in ['N5', 'N6', 'P6', 'S3', 'P-1', 'N-1', 'S-2']) {
          staysCustom('$code courtesy turn');
          staysCustom('ones courtesy turn $code');
          staysCustom('partners courtesy turn, face $code');
        }
      });

      test('a code is one word', () {
        // `N 2` and `P 2` are a neighbor or a partner and a stray number; the
        // codes are read written together, as contra's reader reads them.
        staysCustom('N 2 courtesy turn');
        staysCustom('P 2 courtesy turn');
        // The lexer makes `S-1`'s hyphen a space, so `S 1` reads too.
        reads('S 1 courtesy turn', 'ecd_courtesy_turn', {
          'who': ['shadows'],
        }, beats: 4);
      });

      test('the word a code repeats: `N2 neighbor`, `P2 partner`, '
          '`S2 shadow`', () {
        // As a subject, as The Caller's Box writes them and contra's reader
        // takes them (`_takeDancer`).
        for (final (line, selector) in [
          ('N2 neighbor courtesy turn', 'nextNeighbors'),
          ('N2 neighbors courtesy turn', 'nextNeighbors'),
          ('P2 partner courtesy turn', 'nextPartners'),
          ('P2 partners courtesy turn', 'nextPartners'),
          ('S2 shadow courtesy turn', 'secondShadows'),
          ('S1 shadow courtesy turn', 'shadows'),
          ('S-1 shadow courtesy turn', 'shadows'),
        ]) {
          reads(line, 'ecd_courtesy_turn', {
            'who': [selector],
          }, beats: 4);
        }
        reads('N2 neighbor California twirl', 'ecd_california_twirl', {
          'who': ['nextNeighbors'],
        }, beats: 4);
        reads('ones courtesy turn N2 neighbor', 'ecd_courtesy_turn', {
          'who': ['ones'],
          'whom': 'nextNeighbors',
        }, beats: 4);
        // The bare `P` and `N` do not take it (the agent's call: contra's
        // reader lets the bare `P` take it), so these read as they did.
        staysCustom('N neighbor courtesy turn');
        staysCustom('P partner courtesy turn');
        staysCustom('P partners swing');
        // A code's letter alone is no dancer: `S` has no reading of its own.
        staysCustom('S courtesy turn');
      });

      test('as the dancer faced, only the neighbors\' code takes its noun', () {
        reads('partners courtesy turn, face N2 neighbor', 'ecd_courtesy_turn', {
          'who': ['partners'],
          'endFacing': 'facingDancer',
          'endFacingWhom': 'nextNeighbors',
        }, beats: 4);
        // Read as `P2` alone, the left-over `partner` would be taken as the
        // dancer turned (`whom`): a reading the line does not give. Contra's
        // reader leaves this line as text too.
        staysCustom('partners courtesy turn, face P2 partner');
        staysCustom('partners courtesy turn, face S2 shadow');
      });

      test('every movement that names dancers reads them', () {
        reads('N2 turn as couples', 'ecd_turn_as_couples', {
          'who': ['nextNeighbors'],
        }, beats: 4);
        reads('N2 California twirl', 'ecd_california_twirl', {
          'who': ['nextNeighbors'],
        }, beats: 4);
        reads('ones set to N2', 'ecd_set', {
          'who': ['ones'],
          'whom': 'nextNeighbors',
        }, beats: 8);
        // The place a code's dancers were in (`placeOf`, ECD v2, #2860).
        reads('ones cross to N2\'s place', 'ecd_cross', {
          'who': ['ones'],
          'destination': 'placeOf',
          'destinationOf': 'nextNeighbors',
        }, beats: 8);
        reads('ones cross into P2\'s place', 'ecd_cross', {
          'who': ['ones'],
          'destination': 'placeOf',
          'destinationOf': 'nextPartners',
        }, beats: 8);
      });

      test('a code that owns a place is the place\'s owner, not `whom`', () {
        // `to N2` would be the dancers turned or set to, leaving the rest of
        // the words with no reading.
        for (final (line, selector) in [
          ('ones cross to N2 neighbor\'s place', 'nextNeighbors'),
          ('ones cross to N2 neighbors\' place', 'nextNeighbors'),
          ('ones cross to P2 partner\'s place', 'nextPartners'),
          ('ones cross to N2\'s place', 'nextNeighbors'),
        ]) {
          reads(line, 'ecd_cross', {
            'who': ['ones'],
            'destination': 'placeOf',
            'destinationOf': selector,
          }, beats: 8);
        }
        // Words no selector owns stay the custom destination they were.
        reads('ones cross to N2 place', 'ecd_cross', {
          'who': ['ones'],
          'destination': 'custom',
          'destinationText': 'n2 place',
        }, beats: 8);
        // `N5` names no ECD selector, so it owns no place either.
        reads('ones cross to N5\'s place', 'ecd_cross', {
          'who': ['ones'],
          'destination': 'custom',
          'destinationText': 'n5\'s place',
        }, beats: 8);
      });

      test(
        'what read before still reads: `p`, `n` and the couples\' codes',
        () {
          reads('P courtesy turn', 'ecd_courtesy_turn', {
            'who': ['partners'],
          }, beats: 4);
          reads('N courtesy turn', 'ecd_courtesy_turn', {
            'who': ['neighbors'],
          }, beats: 4);
          reads('M1 courtesy turn', 'ecd_courtesy_turn', {
            'who': ['onesRole1'],
          }, beats: 4);
          reads(
            'partners courtesy turn, face second neighbor',
            'ecd_courtesy_turn',
            {
              'who': ['partners'],
              'endFacing': 'facingDancer',
              'endFacingWhom': 'nextNeighbors',
            },
            beats: 4,
          );
        },
      );
    });

    test('where a movement finishes, after a comma or `and`', () {
      reads('2s turn by the left, ending in own places', 'ecd_hand_turn', {
        'who': ['twos'],
        'hand': 'left',
        'destination': 'place',
      });
      reads('Neighbors cross and end in original places', 'ecd_cross', {
        'who': ['neighbors'],
        'destination': 'originalPlaces',
      });
      // A place no value names is kept as a `custom` destination's words
      // (ECD v2, #2860), not left unread.
      reads('Star right to new places', 'ecd_star', {
        'hand': 'right',
        'destination': 'custom',
        'destinationText': 'new places',
      });
    });

    group('simultaneous groups', () {
      test('a third side with `as`', () {
        final f = read('2s cast up as 1s lead down as 3s set');
        expect(f.move, meanwhileMove);
        expect(
          [
            for (final c in f.subFigures) {'move': c.move, ...c.params},
          ],
          [
            {
              'move': 'ecd_cast',
              'who': ['twos'],
              'direction': 'up',
            },
            {
              'move': 'ecd_lead',
              'who': ['ones'],
              'where': 'down',
            },
            {
              'move': 'ecd_set',
              'who': ['threes'],
            },
          ],
        );
      });

      test('a line that opens with `as`', () {
        final f = read('As 1s cast down, 2s lead up');
        expect(f.move, meanwhileMove);
        expect(f.subFigures.map((c) => c.move), ['ecd_cast', 'ecd_lead']);
        staysCustom('As 1s cast down');
      });
    });
  });

  group('the article and "dance" the display writes (#2995)', () {
    final renderer = FigureRenderer(_ecd);

    /// How [line] reads, whatever the entry: the import's line reader and the
    /// editor's free-text entry must agree.
    Figure read(String line) {
      final whole = parseEcdFigureLine(line)!;
      final typed = _typed(line);
      expect(typed, hasLength(1), reason: line);
      expect(typed.single.move, whole.move, reason: line);
      expect(typed.single.params, whole.params, reason: line);
      return whole;
    }

    void reads(String line, String move, Map<String, Object?> params) {
      final f = read(line);
      expect(f.move, move, reason: line);
      expect(f.params, params, reason: line);
    }

    void staysCustom(String line) {
      expect(read(line).move, 'custom', reason: line);
    }

    test('the issue\'s lines, each as the figure it was rendered from', () {
      reads('a circular hey', 'ecd_circular_hey', {});
      reads('a slow circular hey', 'ecd_circular_hey', {'slow': true});
      reads('ones dance a circular hey', 'ecd_circular_hey', {
        'who': ['ones'],
      });
      reads('ones dance a slow circular hey', 'ecd_circular_hey', {
        'who': ['ones'],
        'slow': true,
      });
      reads('ones dance a right and left through', 'ecd_right_left_through', {
        'who': ['ones'],
      });
      reads('ones dance slow rights and lefts', 'ecd_rights_and_lefts', {
        'who': ['ones'],
        'slow': true,
      });
      // Typed, not written by the app: the display says `mad robin`.
      reads('a mad robin', 'ecd_mad_robin', {});
      reads('a double mad robin', 'ecd_mad_robin', {'double': true});
      // What read before still does.
      reads('circular hey', 'ecd_circular_hey', {});
      reads('slow circular hey', 'ecd_circular_hey', {'slow': true});
    });

    test('every line the display and canonical text write with an article or '
        '"dance" reads back as the figure it was rendered from', () {
      // From the taxonomy, not a list: a move added later with such a
      // template, or with an "a" before its name, is covered.
      final danced = {
        for (final move in _ecd.moves.values)
          if (move.id.startsWith('ecd_') &&
              move.renderTemplate.startsWith('[{who} dance'))
            move.id,
      };
      final covered = <String>{};
      final articled = RegExp(r'^an? ');
      for (final move in _ecd.moves.values) {
        if (!move.id.startsWith('ecd_')) continue;
        for (final extra in <Map<String, Object?>>[
          {},
          {'slow': true},
          {'changes': 3},
          {'changes': 3, 'slow': true},
        ]) {
          for (final who in [
            null,
            ['ones'],
          ]) {
            final params = <String, Object?>{
              if (move.params.containsKey('who')) 'who': ?who,
              for (final MapEntry(:key, :value) in extra.entries)
                if (move.params.containsKey(key)) key: value,
            };
            // Only parameters the move has, so the figure is valid.
            final figure = testFigure(move: move.id, params: params);
            for (final line in {
              renderer.render(figure, Dialect.canonical),
              renderer.renderCanonical(figure),
            }) {
              if (!articled.hasMatch(line) && !line.contains(' dance ')) {
                continue;
              }
              covered.add(move.id);
              final back = read(line);
              expect(
                [back.move, back.params],
                [move.id, params],
                reason: '$line (${move.id} $params)',
              );
            }
          }
        }
      }
      // Not vacuous: every move whose template opens `[{who} dance` was
      // rendered with that wording, and the ones the issue names are there.
      expect(covered, containsAll(danced));
      expect(
        covered,
        containsAll([
          'ecd_circular_hey',
          'ecd_rights_and_lefts',
          'ecd_grand_chain',
          'ecd_right_left_through',
        ]),
      );
    });

    // Mutation caught: dropping the pass-tail guard in `readStep`, which reads
    // the display's `, partner pass left shoulder` as a second step, a pass
    // through, in a sequence the line never stated (beats 12 for the hey's 8).
    test('a circular hey that names whom stays text rather than becoming a '
        'sequence with a pass through', () {
      for (final line in [
        'ones dance a circular hey, partner pass left shoulder',
        'a circular hey, partners pass',
        'a slow circular hey, neighbors pass across',
        'ones dance 3 changes of a circular hey, partners pass left shoulder',
      ]) {
        staysCustom(line);
      }
    });

    test('no line the display writes with an article or "dance" reads as a '
        'different figure, or as a sequence the figure is not', () {
      final renderer = FigureRenderer(_ecd);
      // Parameters the display writes. A stored value it leaves out (a
      // facing's dancers, a destination's) cannot be read back, so it is
      // not varied.
      const unwritten = {
        'beats',
        'endFacing',
        'destination',
        ecdEndFacingWhomParam,
        ecdEndFacingTextParam,
        ecdDestinationOfParam,
        ecdDestinationTextParam,
      };
      var lines = 0;
      var withWhom = 0;
      for (final move in _ecd.moves.values) {
        if (!move.id.startsWith('ecd_')) continue;
        final singles = <Map<String, Object?>>[
          {},
          for (final MapEntry(:key, :value) in move.params.entries)
            if (!unwritten.contains(key) && key != 'who')
              if (key == 'changes')
                {key: 3}
              else if (key == 'whom')
                for (final whom in ['partners', 'neighbors']) {key: whom}
              else if (value.kind == ParamKind.flag)
                {key: true}
              else
                for (final choice in value.choices ?? const <String>[])
                  if (choice != ParamVocab.unspecified) {key: choice},
        ];
        for (final single in singles) {
          for (final who in [
            null,
            ['ones'],
          ]) {
            final params = <String, Object?>{
              if (who != null && move.params.containsKey('who')) 'who': who,
              ...single,
            };
            final Figure figure;
            try {
              figure = testFigure(move: move.id, params: params);
            } on StateError {
              continue; // a value the move does not take with another.
            }
            for (final line in {
              renderer.render(figure, Dialect.canonical),
              renderer.renderCanonical(figure),
            }) {
              if (!RegExp(r'^an? ').hasMatch(line) &&
                  !line.contains(' dance ')) {
                continue;
              }
              lines++;
              if (line.contains(', ') && line.contains(' pass')) withWhom++;
              final back = parseEcdFigureLine(line, beats: 8)!;
              expect(
                back.isCustom || (back.move == move.id && !back.isContainer),
                isTrue,
                reason: '$line (${move.id} $params) read as $back',
              );
            }
          }
        }
      }
      // Not vacuous: the lines that once read as a pass through are among
      // them.
      expect(lines, greaterThan(40));
      expect(withWhom, greaterThan(0));
    });

    test('an article before every figure that takes one, whatever its alias '
        'and whoever dances it', () {
      for (final id in ecdArticledFigures) {
        final bare = testFigure(move: 'ecd_$id');
        // The chevron's own line carries an explanation after a colon, and
        // a circular hey's, with no one named, opens with its article.
        final name = renderer
            .render(bare, Dialect.canonical)
            .split(':')
            .first
            .toLowerCase()
            .replaceFirst(RegExp(r'^an? '), '');
        expect(read(name).move, 'ecd_$id', reason: name);
        for (final line in ['a $name', 'ones dance a $name']) {
          final f = read(line);
          expect(f.move, 'ecd_$id', reason: line);
          expect(f.params, <String, Object?>{
            if (line.startsWith('ones')) 'who': ['ones'],
          }, reason: line);
        }
      }
      reads('a square hey', 'ecd_circular_hey', {});
      reads('a reel of three', 'ecd_hey_for_three', {});
      reads('a straight hey', 'ecd_hey_for_four', {});
    });

    test('"dance" after a subject reads with or without an article', () {
      reads('ones dance circular hey', 'ecd_circular_hey', {
        'who': ['ones'],
      });
      reads('ones dance rights and lefts', 'ecd_rights_and_lefts', {
        'who': ['ones'],
      });
      reads('ones dance 3 slow changes of a circular hey', 'ecd_circular_hey', {
        'who': ['ones'],
        'slow': true,
        'changes': 3,
      });
    });

    test('the article and "dance" start any step of a sequence', () {
      final set = testFigure(
        move: 'ecd_set',
        params: const {
          'who': ['partners'],
        },
      );
      for (final hey in [
        testFigure(move: 'ecd_circular_hey'),
        testFigure(
          move: 'ecd_circular_hey',
          params: const {
            'who': ['ones'],
          },
        ),
      ]) {
        for (final steps in [
          [set, hey],
          [hey, set],
        ]) {
          final sequence = Figure.sequence(figures: steps, beats: 8);
          final line = renderer.render(sequence, Dialect.canonical);
          expect(parseEcdFigureLine(line, beats: 8), sequence, reason: line);
        }
      }
    });

    // Mutation caught: skipping an article before any verb, or `dance`
    // with no subject, reads lines the grammar leaves to the person.
    test('the figures that take no article, and a subject without "dance", '
        'stay as they were', () {
      for (final line in [
        'a set',
        'a cross',
        'a circle',
        'a star',
        'a rights and lefts',
        'a forward and back',
        'an orbit',
        'ones a circular hey',
        'ones dance a set',
        'ones dance a rights and lefts',
        'dance a circular hey',
        'dance circular hey',
        'ones dance',
        'ones dance a',
        'a',
        'a slow',
      ]) {
        staysCustom(line);
      }
    });
  });
}
