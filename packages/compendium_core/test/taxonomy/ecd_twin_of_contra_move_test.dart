import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:test/test.dart';

/// [ecdTwinOfContraMove]: a contra move as its ECD twin by the contra-to-ECD
/// twin table (ADR-010 §4.6), with no bar length.

Figure _f(String move, [Map<String, Object?> params = const {}]) =>
    testFigure(move: move, params: params);

Figure? _twin(String move, [Map<String, Object?> params = const {}]) =>
    ecdTwinOfContraMove(_f(move, params));

void main() {
  group('a contra move with a clear ECD twin becomes it', () {
    final cases =
        <(String, Map<String, Object?>), (String, Map<String, Object?>)>{
          ('circle', {'direction': 'left', 'places': 3, 'beats': 8}): (
            'ecd_circle',
            {'direction': 'left', 'places': 3, 'beats': 8},
          ),
          ('star', {'hand': 'right', 'grip': 'none'}): (
            'ecd_star',
            {'hand': 'right'},
          ),
          ('allemande', {'who': 'partners', 'hand': 'left', 'travel': 1.5}): (
            'ecd_hand_turn',
            {
              'who': ['partners'],
              'hand': 'left',
              'travel': 1.5,
            },
          ),
          ('do_si_do', {'who': 'neighbors'}): (
            'ecd_back_to_back',
            {
              'who': ['neighbors'],
            },
          ),
          ('see_saw', {'who': 'partners'}): (
            'ecd_back_to_back',
            {
              'who': ['partners'],
              'shoulder': 'left',
            },
          ),
          ('swing', {'who': 'partners', 'prefix': 'none'}): (
            'ecd_swing',
            {
              'who': ['partners'],
            },
          ),
          ('chain', {'who': 'role2s', 'where': 'across'}): (
            'ecd_chain',
            {
              'who': ['role2s'],
              'where': 'across',
            },
          ),
          // `where` carries since contra v41 (survey batch F).
          (
            'hey_for_three',
            {'who': 'onesRole1', 'whom': 'twosRole2', 'where': 'along'},
          ): (
            'ecd_hey_for_three',
            {
              'who': ['onesRole1'],
              'whom': 'twosRole2',
              'where': 'along',
            },
          ),
          ('long_lines', {'beats': 8}): (
            'ecd_forward_and_back',
            {'beats': 8, 'goBack': true, 'distance': 'double'},
          ),
          (
            'forward_and_back',
            {'formation': 'linesOfThree', 'goBack': false},
          ): (
            'ecd_forward_and_back',
            {
              'formation': 'linesOfThree',
              'goBack': false,
              'distance': 'double',
              // A forward with no back is 4 beats in contra.
              'beats': 4,
            },
          ),
          ('balance_the_ring', {}): ('ecd_balance_ring', {}),
        };
    for (final c in cases.entries) {
      test('${c.key.$1} ${c.key.$2}', () {
        final twin = _twin(c.key.$1, c.key.$2);
        expect(twin, isNotNull);
        expect(twin!.move, c.value.$1);
        expect(twin.params, c.value.$2);
      });
    }
  });

  test('a contra default is never stored on the twin (R2)', () {
    // Contra's allemande defaults to neighbors, right, 1½; none is stated.
    final twin = _twin('allemande')!;
    expect(twin.params, isEmpty);
    expect(ecdTaxonomy.effectiveParams(twin)['who'], ['unspecified']);
  });

  test('an assumed subject is not carried (R2)', () {
    final assumed = Figure(
      move: 'swing',
      params: const {'who': 'partners'},
      assumedSubject: true,
    );
    final twin = ecdTwinOfContraMove(assumed)!;
    expect(twin.params.containsKey('who'), isFalse);
    expect(twin.assumedSubject, isFalse);
  });

  test(
    'a move with no twin, or a value the twin cannot hold, stays contra',
    () {
      expect(_twin('hey', {'pass1': 'role2s'}), isNull);
      expect(_twin('poussette'), isNull);
      expect(_twin('petronella'), isNull);
      expect(_twin('star_through'), isNull);
      // `who` names the pair in front, passing first or facing in, which is
      // not ECD's subject.
      expect(_twin('mad_robin', {'who': 'role2s'}), isNull);
      expect(_twin('circular_hey', {'who': 'neighbors'}), isNull);
      expect(_twin('form_long_waves', {'who': 'role1s'}), isNull);
      // Short-wave parts the ECD short wave does not show.
      expect(_twin('form_short_waves', {'axis': 'across'}), isNull);
      // A wrist-grip star: the ECD star has no grip.
      expect(_twin('star', {'hand': 'right', 'grip': 'wristGrip'}), isNull);
      // A balance-and-swing: the ECD swing has no balance before it.
      expect(_twin('swing', {'prefix': 'balance'}), isNull);
      // A hey for three on a diagonal: ECD's hey path names none (v41).
      expect(_twin('hey_for_three', {'where': 'leftDiagonal'}), isNull);
      // A swing ending facing along: not an ECD ending.
      expect(_twin('swing', {'endFacing': 'along'}), isNull);
      // Forward and back in squares: not an ECD formation.
      expect(_twin('forward_and_back', {'formation': 'inSquares'}), isNull);
      // ECD moves and customs are not contra moves.
      expect(_twin('ecd_circle'), isNull);
      expect(ecdTwinOfContraMove(customFigure('circle left')), isNull);
    },
  );

  test('a value the move name states is not in the way', () {
    // The editor stores a see saw's left shoulder and a turn alone's empty
    // text; neither stops the conversion.
    expect(
      _twin('see_saw', {'who': 'partners', 'shoulder': 'left'}),
      _f('ecd_back_to_back', {
        'who': ['partners'],
        'shoulder': 'left',
      }),
    );
    expect(
      _twin('contra_corners', {'who': 'ones', 'custom': ''}),
      _f('ecd_contra_corners', {
        'who': ['ones'],
      }),
    );
    expect(
      _twin('turn_alone', {'custom': 'to the right', 'beats': 4}),
      _f('ecd_turn_alone', {'custom': 'to the right', 'beats': 4}),
    );
  });

  test('a figure with no count keeps its contra length', () {
    // A pass through is 2 beats in contra and 4 in ECD.
    expect(
      contraTaxonomy.resolve('pass_through')!.params['beats']!.defaultValue,
      isNot(
        ecdTaxonomy.resolve('ecd_pass_through')!.params['beats']!.defaultValue,
      ),
    );
    expect(
      _twin('pass_through')!.params['beats'],
      contraTaxonomy.resolve('pass_through')!.params['beats']!.defaultValue,
    );
    // A count that follows what the figure states: a forward and back that
    // does not go back is 4 beats in contra.
    expect(_twin('long_lines', {'goBack': false})!.params['beats'], 4);
    expect(_twin('long_lines')!.params.containsKey('beats'), isFalse);
    // A stated count is kept as stated.
    expect(_twin('pass_through', {'beats': 4})!.params['beats'], 4);
  });

  group('a balance keeps its shape (taxonomy v41, ECD v2, #2809)', () {
    test('a shape ECD names carries', () {
      final diamond = _twin('balance', {
        'who': 'everyone',
        'formation': 'diamond',
      })!;
      expect(diamond.move, 'ecd_balance');
      expect(diamond.params['formation'], 'diamond');
      final custom = _twin('balance', {
        'who': 'everyone',
        'formation': 'custom',
        'formationText': 'wave of six',
      })!;
      expect(custom.params['formation'], 'custom');
      expect(custom.params['formationText'], 'wave of six');
    });

    test('a shape ECD cannot hold is never dropped', () {
      for (final shape in ['star', 'facingStar', 'cloverleaf', 'longLines']) {
        final figure = _f('balance', {'who': 'everyone', 'formation': shape});
        expect(ecdTwinOfContraMove(figure), isNull, reason: shape);
      }
    });
  });

  test('note, progression and overrides are kept', () {
    final f = Figure(
      move: 'circle',
      params: const {'direction': 'left'},
      note: 'slowly',
      progression: true,
      walkthroughOverride: 'w',
      wordingOverride: 'o',
    );
    final twin = ecdTwinOfContraMove(f)!;
    expect(twin.note, 'slowly');
    expect(twin.progression, isTrue);
    expect(twin.walkthroughOverride, 'w');
    expect(twin.wordingOverride, 'o');
  });

  test('every twin converts the figure the contra editor seeds', () {
    // A guard that every twin-table entry can convert something: each move
    // as picked in the contra editor (its entry params, as stored) must
    // become a valid ECD figure. ecdTwinOfContraMove returns null for an
    // invalid twin, so a non-null twin is a valid one.
    final c = contraTaxonomy;
    for (final id in ecdMigratableContraMoves) {
      final seeded = c.entryParams(id);
      final move = c.resolvedMoveId(testFigure(move: id, params: seeded));
      final params = c.withoutListedAliasPins(move, seeded);
      final twin = ecdTwinOfContraMove(
        testFigure(move: move, params: params),
      );
      expect(twin, isNotNull, reason: '$id stored as $move $params');
      expect(
        ecdTaxonomy
            .validateFigure(twin!)
            .where((i) => i.severity == ValidationSeverity.error),
        isEmpty,
        reason: id,
      );
    }
  });
}
