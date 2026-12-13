import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/src/dialect/ecd_display.dart'
    show ecdArticledFigures;
import 'package:compendium_core/testing.dart';
import 'package:test/test.dart';

/// How an English movement reads as a modifier's child (#2945): the
/// maintainer's rulings of 13 December 2026, one wording for each movement,
/// rather than "-ing" on the last word of its name ("turn singling").
void main() {
  final ecd = shippedTaxonomies.forForm(DanceForm.ecd);
  final renderer = FigureRenderer(ecd);
  final lead = Figure(
    move: 'ecd_lead',
    params: const {
      'who': ['ones'],
      'where': 'up',
    },
  );

  String asChild(String move, [Map<String, Object?> params = const {}]) =>
      renderer.render(
        Figure.modifier(
          figures: [
            lead,
            testFigure(move: move, params: params),
          ],
          beats: 8,
        ),
        Dialect.larksRobins,
      );

  // Every English movement and alias, as the child of "ones lead up".
  const expected = <String, String>{
    'ecd_set': 'setting',
    'ecd_honor': 'stepping and honoring',
    'ecd_clap': 'clapping',
    'ecd_set_and_link': 'setting and linking',
    'ecd_turn_single': 'turning single',
    'ecd_turn_alone': 'turning alone',
    'ecd_hand_turn': 'turning by the hand',
    'ecd_two_hand_turn': 'two-hand turning',
    'ecd_arm_turn': 'arming',
    'ecd_shoulder_round': 'turning shoulder round',
    'ecd_swing': 'swinging',
    'ecd_box_the_gnat': 'boxing the gnat',
    'ecd_swat_the_flea': 'swatting the flea',
    'ecd_gate': 'gating',
    'ecd_hand_cast': 'hand casting',
    'ecd_orbit': 'orbiting',
    'ecd_mad_robin': 'with a mad robin',
    'ecd_balance': 'balancing',
    'ecd_balance_ring': 'balancing the ring',
    'ecd_petronella': 'with a petronella',
    'ecd_circle': 'circling',
    'ecd_star': 'turning hands across',
    'ecd_form_short_wave': 'forming short waves',
    'ecd_form_long_wave': 'forming long waves',
    'ecd_circular_hey': 'with a circular hey',
    'ecd_rights_and_lefts': 'with rights and lefts',
    'ecd_chain': 'chaining',
    'ecd_figure_eight': 'with a figure eight',
    'ecd_dolphin_hey': 'with a dolphin hey',
    'ecd_hey_for_three': 'with a hey for three',
    'ecd_hey_for_four': 'with a hey for four',
    'ecd_hey_for_five': 'with a hey for five',
    'ecd_hey_for_six': 'with a hey for six',
    'ecd_tandem_reel': 'tandem reeling',
    'ecd_mirror_hey': 'with a mirror hey',
    'ecd_grand_chain': 'with a grand chain',
    'ecd_cross': 'crossing',
    'ecd_right_left_through': 'with a right and left through',
    'ecd_fall_back': 'falling back',
    'ecd_forward_and_back': 'going forward and back, a double',
    'ecd_back_to_back': 'with a back-to-back',
    'ecd_siding': 'siding',
    'ecd_pass_through': 'passing through',
    'ecd_promenade': 'promenading',
    'ecd_poussette': 'poussetting',
    'ecd_arch': 'arching',
    'ecd_rollaway': 'rolling away',
    'ecd_change_places': 'changing places',
    'ecd_pull_by': 'pulling by',
    'ecd_contra_corners': 'turning contra corners',
    'ecd_lead': 'leading',
    // The cast's unstated direction reads "back", as it does alone.
    'ecd_cast': 'casting back',
    'ecd_galop': 'galoping',
    'ecd_spiral': 'spiraling',
    'ecd_chevron': 'with a chevron',
    'ecd_face': 'facing',
    'ecd_bend_line': 'bending the line',
    'ecd_turn_as_couples': 'turning as a couple',
    'ecd_california_twirl': 'with a California twirl',
    'ecd_courtesy_turn': 'with a courtesy turn',
  };

  final englishIds = {
    ...ecd.moves.keys,
    ...ecd.aliases.keys,
  }.where((id) => id.startsWith('ecd_')).toSet();

  test('every English movement and alias has a wording here', () {
    expect(expected.keys.toSet(), englishIds);
  });

  // The line reader skips an article before exactly the figures a modifier
  // words "with a" (#2995), and both read one list.
  test(
    '"with a" is the wording of exactly the figures that take an article',
    () {
      expect({
        for (final MapEntry(key: move, value: words) in expected.entries)
          if (words.startsWith('with a ')) move.substring('ecd_'.length),
      }, ecdArticledFigures);
    },
  );

  test('every English movement and alias has a wording of its own, so none '
      'is left to "-ing" on its last word', () {
    expect(FigureRenderer.ecdModifierWordingIds, englishIds);
  });

  for (final MapEntry(key: move, value: words) in expected.entries) {
    test('$move reads "$words"', () {
      expect(asChild(move), 'ones lead up, $words');
    });
  }

  group('with what the figure states', () {
    for (final (move, params, words)
        in <(String, Map<String, Object?>, String)>[
          ('ecd_arm_turn', {'hand': 'right'}, 'arming right'),
          ('ecd_hand_turn', {'hand': 'right'}, 'turning by the right hand'),
          (
            'ecd_hand_turn',
            {
              'who': ['partners'],
              'hand': 'left',
            },
            'partner turning by the left hand',
          ),
          (
            'ecd_shoulder_round',
            {'shoulder': 'right'},
            'turning right shoulder round',
          ),
          ('ecd_star', {'hand': 'right'}, 'turning right hands across'),
          (
            'ecd_star',
            {
              'who': ['twos'],
              'hand': 'left',
              'places': 4,
            },
            'twos turning left hands across 4 places',
          ),
          (
            'ecd_back_to_back',
            {'shoulder': 'right'},
            'with a right-shoulder back-to-back',
          ),
          ('ecd_mad_robin', {'double': true}, 'with a double mad robin'),
          (
            'ecd_mad_robin',
            {
              'who': ['twos'],
              'double': true,
            },
            'twos with a double mad robin',
          ),
          (
            'ecd_hey_for_four',
            {'fraction': 'half'},
            'with a half hey for four',
          ),
          (
            'ecd_circular_hey',
            {'changes': 3},
            'with 3 changes of a circular hey',
          ),
          (
            'ecd_rights_and_lefts',
            {'changes': 3},
            'with 3 changes of rights and lefts',
          ),
          (
            'ecd_forward_and_back',
            {'where': 'up', 'goBack': true},
            'going up a double and back',
          ),
          (
            'ecd_turn_single',
            {
              'who': ['twos'],
              'shoulder': 'right',
            },
            'twos turning single right',
          ),
          // Dancers whose words bring their own verb ("everyone dance a
          // right and left through") keep only the dancers.
          (
            'ecd_right_left_through',
            {
              'who': ['everyone'],
            },
            'everyone with a right and left through',
          ),
          (
            'ecd_circular_hey',
            {
              'who': ['ones'],
              'changes': 3,
            },
            'ones with 3 changes of a circular hey',
          ),
          (
            'ecd_rights_and_lefts',
            {
              'who': ['ones'],
            },
            'ones with rights and lefts',
          ),
          (
            'ecd_circular_hey',
            {'changes': 3, 'slow': true},
            'with 3 slow changes of a circular hey',
          ),
          // "of" in a destination is not a count of changes.
          (
            'ecd_mad_robin',
            {'destination': 'lineOfFour'},
            'with a mad robin, into a line of four',
          ),
          (
            'ecd_box_the_gnat',
            {'balance': true},
            'balancing and boxing the gnat',
          ),
          (
            'ecd_form_short_wave',
            {'balance': true},
            'forming short waves and balancing',
          ),
          (
            'ecd_forward_and_back',
            {'formation': 'linesOfThree', 'where': 'up', 'goBack': true},
            'lines of three going up a double and back',
          ),
          // A slow run of changes that states no count (#2945 follow-up).
          ('ecd_circular_hey', {'slow': true}, 'with a slow circular hey'),
          (
            'ecd_circular_hey',
            {
              'who': ['ones'],
              'slow': true,
            },
            'ones with a slow circular hey',
          ),
          (
            'ecd_rights_and_lefts',
            {'slow': true},
            'with slow rights and lefts',
          ),
          // A stated step names the circle (§7.3): its -ing form.
          ('ecd_circle', {'step': 'slipping'}, 'slipping'),
          (
            'ecd_circle',
            {'step': 'skipping', 'direction': 'left', 'places': 4},
            'skipping left 4 places',
          ),
          (
            'ecd_circle',
            {
              'who': ['twos'],
              'step': 'slipping',
              'singleFile': true,
              'direction': 'clockwise',
            },
            'twos single file slipping clockwise',
          ),
          // A mirror figure reads as the movement does, not contra's "doing
          // a" (the maintainer's ruling of 13 December 2026).
          (
            'ecd_shoulder_round',
            {'shoulder': 'mirror'},
            'turning mirror shoulder round',
          ),
          (
            'ecd_back_to_back',
            {'shoulder': 'mirror'},
            'with a mirror back-to-back',
          ),
          ('ecd_hand_turn', {'hand': 'mirror'}, 'turning by mirror hands'),
          (
            'ecd_hand_turn',
            {
              'who': ['neighbors'],
              'hand': 'mirror',
              'travel': 1.5,
            },
            'neighbor turning by mirror hands 1½',
          ),
          ('ecd_arm_turn', {'hand': 'mirror'}, 'turning by mirror arms'),
          ('ecd_siding', {'shoulder': 'mirror'}, 'siding by mirror shoulders'),
          // A destination's own words are left alone.
          (
            'ecd_siding',
            {
              'shoulder': 'right',
              'destination': 'custom',
              'destinationText': 'mirror siding spot',
            },
            'right-shoulder siding, to mirror siding spot',
          ),
          (
            'ecd_siding',
            {
              'who': ['partners'],
              'shoulder': 'mirror',
              'style': 'straight',
              'where': 'across',
            },
            'partner straight siding by mirror shoulders across',
          ),
        ]) {
      test('$move $params reads "$words"', () {
        expect(asChild(move, params), 'ones lead up, $words');
      });
    }
  });

  test("a dialect's own wording for the move is left to the general rule", () {
    final dialect = Dialect.larksRobins.copyWith(
      moveWordings: {'ecd_mad_robin': '{who} dance a mad robin'},
    );
    final line = renderer.render(
      Figure.modifier(
        figures: [
          lead,
          testFigure(
            move: 'ecd_mad_robin',
            params: {
              'who': ['twos'],
            },
          ),
        ],
        beats: 8,
      ),
      dialect,
    );
    expect(line, startsWith('ones lead up, twos dance a mad robin'));
    expect(line, isNot(contains('with a')));
  });

  test('a figure that is not a modifier child reads as it did', () {
    final turn = testFigure(move: 'ecd_turn_single');
    expect(renderer.render(turn, Dialect.larksRobins), 'turn single');
  });

  test('a slow circular hey with no count says "a" first, in display and '
      'canonical text', () {
    for (final (params, words) in <(Map<String, Object?>, String)>[
      ({'slow': true}, 'a slow circular hey'),
      (
        {
          'who': ['ones'],
          'slow': true,
        },
        'ones dance a slow circular hey',
      ),
      ({'slow': true, 'changes': 3}, '3 slow changes of a circular hey'),
    ]) {
      final figure = testFigure(move: 'ecd_circular_hey', params: params);
      expect(renderer.render(figure, Dialect.larksRobins), words);
      expect(renderer.renderCanonical(figure), words);
    }
  });

  group('a shoulder round names its shoulder once (#2945)', () {
    final figure = Figure(
      move: 'ecd_shoulder_round',
      params: const {
        'who': ['partners'],
        'shoulder': 'right',
      },
    );

    test('in display and canonical text', () {
      expect(
        renderer.render(figure, Dialect.larksRobins),
        'partner right shoulder round',
      );
      expect(renderer.renderCanonical(figure), 'partners right shoulder round');
    });

    test('and the line reader reads it back', () {
      expect(parseEcdFigureLine(renderer.renderCanonical(figure)), figure);
    });
  });
}
