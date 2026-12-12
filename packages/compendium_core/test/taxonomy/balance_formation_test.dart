import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:test/test.dart';

/// A balance's shape (#2809): `balance.formation` with `balance_the_ring` as
/// its alias (contra taxonomy v41), and the same on ECD's balance with
/// `ecd_balance_ring` (ECD taxonomy v2).
void main() {
  final tax = contraTaxonomy;
  final renderer = FigureRenderer(tax);
  final canonical = Dialect.canonical;

  Figure balance([Map<String, Object?> params = const {}]) =>
      testFigure(move: 'balance', params: params);
  Figure ring([Map<String, Object?> params = const {}]) =>
      testFigure(move: 'balance_the_ring', params: params);

  /// [applyParamChange] for a change of [key] to [value] on [move] with
  /// [params]: the move it ends as and the params it leaves.
  (String, Map<String, Object?>) change(
    String move,
    Map<String, Object?> params,
    String key,
    Object? value, {
    Taxonomy? taxonomy,
  }) {
    final p = Map<String, Object?>.of(params);
    final moved = applyParamChange(
      taxonomy ?? tax,
      move: move,
      params: p,
      key: key,
      value: value,
      beatsTouched: false,
      aggressiveBeats: false,
    );
    return (moved, p);
  }

  group('the contra param', () {
    test('formation offers the shapes the maintainer chose, then custom', () {
      final spec = tax.moves['balance']!.params[balanceFormationParam]!;
      expect(spec.kind, ParamKind.choice);
      expect(spec.defaultValue, ParamVocab.unspecified);
      expect(spec.choices, [
        'ring',
        'star',
        'diamond',
        'facingStar',
        'cloverleaf',
        'longLines',
        'custom',
        ParamVocab.unspecified,
      ]);
    });

    test('no wave is a balance formation: the wave figures hold them', () {
      final choices =
          tax.moves['balance']!.params[balanceFormationParam]!.choices!;
      for (final token in choices) {
        expect(token.toLowerCase(), isNot(contains('wave')), reason: token);
      }
    });

    test('the custom words are free text, empty by default', () {
      final spec = tax.moves['balance']!.params[balanceFormationTextParam]!;
      expect(spec.kind, ParamKind.text);
      expect(spec.defaultValue, '');
    });

    test('a balance that names no shape has none', () {
      expect(
        tax.effectiveParams(
          balance({'who': 'partners'}),
        )[balanceFormationParam],
        ParamVocab.unspecified,
      );
    });
  });

  group('balance the ring is an alias', () {
    test(
      'pinning everyone in a ring, listed as a move, paired with balance',
      () {
        final alias = tax.aliases['balance_the_ring']!;
        expect(tax.moves.containsKey('balance_the_ring'), isFalse);
        expect(alias.targetMove, 'balance');
        expect(alias.pinnedParams, {
          'who': 'everyone',
          'formation': 'ring',
          'hand': ParamVocab.unspecified,
        });
        expect(alias.inversePairId, 'balance');
        expect(alias.listedAsMove, isTrue);
      },
    );

    test(
      'a stored balance the ring loads, validates and renders as before',
      () {
        final stored = ring({'beats': 4});
        expect(tax.validateFigure(stored), isEmpty);
        expect(tax.resolvedMoveId(stored), 'balance_the_ring');
        expect(renderer.renderCanonical(stored), 'balance the ring');
        expect(renderer.render(stored, canonical), 'balance the ring');
        expect(tax.effectiveParams(stored), {
          'who': 'everyone',
          'hand': ParamVocab.unspecified,
          'formation': 'ring',
          'formationText': '',
          'beats': 4,
        });
      },
    );

    test('a balance by everyone in a ring is a balance the ring', () {
      final f = balance({'who': 'everyone', 'formation': 'ring'});
      expect(tax.resolvedMoveId(f), 'balance_the_ring');
    });

    test('a balance in a ring by fewer than everyone stays a balance', () {
      expect(
        tax.resolvedMoveId(balance({'who': 'partners', 'formation': 'ring'})),
        'balance',
      );
    });

    // Mutation caught: pinning only who and formation, which routes a
    // stated hand to `balance_the_ring`, whose text hides it and which a v40
    // build rejects as an unknown param.
    test('a balance in a ring that states a hand stays a balance', () {
      final f = balance({
        'who': 'everyone',
        'formation': 'ring',
        'hand': 'right',
      });
      expect(tax.resolvedMoveId(f), 'balance');
      expect(
        renderer.render(f, canonical),
        'everyone balance right hand in a ring',
      );
      expect(tax.resolvedMoveId(ring({'hand': 'left'})), 'balance');
    });

    test('a balance the ring in another shape is a balance', () {
      expect(tax.resolvedMoveId(ring({'formation': 'diamond'})), 'balance');
      expect(tax.resolvedMoveId(ring({'who': 'partners'})), 'balance');
    });

    test('stored as a balance the ring, it keeps only its beats', () {
      expect(
        tax.withoutListedAliasPins('balance_the_ring', {
          'who': 'everyone',
          'formation': 'ring',
          'hand': ParamVocab.unspecified,
          'formationText': '',
          'beats': 4,
        }),
        {'beats': 4},
      );
    });

    test('picking it seeds what a stored one carries', () {
      final entry = tax.entryParams('balance_the_ring');
      expect(tax.withoutListedAliasPins('balance_the_ring', entry), {
        'beats': 4,
      });
    });
  });

  group('the editor shows one of formation and hand', () {
    bool hides(String move, String key, Map<String, Object?> params) =>
        hidesBalanceField(tax, move, key, params);

    test('formation only for everyone, hand otherwise', () {
      expect(hides('balance', 'formation', {'who': 'partners'}), isTrue);
      expect(hides('balance', 'hand', {'who': 'partners'}), isFalse);
      expect(hides('balance', 'formation', {'who': 'everyone'}), isFalse);
      expect(hides('balance', 'hand', {'who': 'everyone'}), isTrue);
    });

    test('a star keeps its hand', () {
      final star = {'who': 'everyone', 'formation': 'star'};
      expect(hides('balance', 'hand', star), isFalse);
      expect(hides('balance', 'formation', star), isFalse);
    });

    test('a facing star does not: the ruling names the star only', () {
      expect(
        hides('balance', 'hand', {
          'who': 'everyone',
          'formation': 'facingStar',
        }),
        isTrue,
      );
    });

    test('the custom words only for custom', () {
      expect(
        hides('balance', 'formationText', {
          'who': 'everyone',
          'formation': 'custom',
        }),
        isFalse,
      );
      expect(
        hides('balance', 'formationText', {
          'who': 'everyone',
          'formation': 'diamond',
        }),
        isTrue,
      );
    });

    test('a balance the ring shows its formation and hides its hand', () {
      expect(hides('balance_the_ring', 'formation', const {}), isFalse);
      expect(hides('balance_the_ring', 'hand', const {}), isTrue);
    });

    test('no other move is touched', () {
      expect(hides('allemande', 'hand', {'who': 'everyone'}), isFalse);
    });

    // Mutation caught: hiding by the rule alone, which leaves a stored hand
    // (a v40 `everyone balance right hand`, an import's `Balance diamond
    // (RH)`) or a subset's shape with no field to see or clear it.
    test('a field that holds a stated value is always shown', () {
      expect(
        hides('balance', 'hand', {'who': 'everyone', 'hand': 'right'}),
        isFalse,
      );
      expect(
        hides('balance', 'hand', {
          'who': 'everyone',
          'formation': 'diamond',
          'hand': 'right',
        }),
        isFalse,
      );
      expect(
        hides('balance', 'formation', {'who': 'partners', 'formation': 'star'}),
        isFalse,
      );
      expect(
        hides('balance', 'formationText', {
          'who': 'everyone',
          'formation': 'diamond',
          'formationText': 'wave of six',
        }),
        isFalse,
      );
      // Unstated, the rule hides it as before.
      expect(
        hides('balance', 'hand', {
          'who': 'everyone',
          'hand': ParamVocab.unspecified,
        }),
        isTrue,
      );
    });
  });

  group('a field that is hidden is cleared', () {
    test('who leaving everyone clears the formation and its words', () {
      final (move, params) = change(
        'balance',
        {
          'who': 'everyone',
          'formation': 'custom',
          'formationText': 'wave of two',
          'beats': 4,
        },
        'who',
        'partners',
      );
      expect(move, 'balance');
      expect(params, {'who': 'partners', 'beats': 4});
    });

    test('a balance the ring by partners is a balance with no shape', () {
      final (move, params) = change(
        'balance_the_ring',
        {'beats': 4},
        'who',
        'partners',
      );
      expect(move, 'balance');
      expect(params, {'who': 'partners', 'beats': 4});
      expect(
        tax.effectiveParams(
          testFigure(move: move, params: params),
        )['formation'],
        ParamVocab.unspecified,
      );
    });

    test('who becoming everyone clears the hand', () {
      final (move, params) = change(
        'balance',
        {'who': 'neighbors', 'hand': 'right', 'beats': 4},
        'who',
        'everyone',
      );
      expect(move, 'balance');
      expect(params, {'who': 'everyone', 'beats': 4});
    });

    test('but not in a star', () {
      final (move, params) = change(
        'balance',
        {'who': 'partners', 'formation': 'star', 'hand': 'right', 'beats': 4},
        'who',
        'everyone',
      );
      expect(move, 'balance');
      expect(params['hand'], 'right');
    });

    test('a star left for another shape clears the hand', () {
      final (_, params) = change(
        'balance',
        {'who': 'everyone', 'formation': 'star', 'hand': 'left', 'beats': 4},
        'formation',
        'diamond',
      );
      expect(params, {'who': 'everyone', 'formation': 'diamond', 'beats': 4});
    });

    test('a named shape clears the custom words', () {
      final (_, params) = change(
        'balance',
        {
          'who': 'everyone',
          'formation': 'custom',
          'formationText': 'wave of two',
          'beats': 4,
        },
        'formation',
        'diamond',
      );
      expect(params, {'who': 'everyone', 'formation': 'diamond', 'beats': 4});
    });

    test('a balance the ring put in a diamond is a balance by everyone', () {
      final (move, params) = change(
        'balance_the_ring',
        {'beats': 4},
        'formation',
        'diamond',
      );
      expect(move, 'balance');
      expect(params, {'who': 'everyone', 'formation': 'diamond', 'beats': 4});
    });

    test('a balance by everyone put in a ring is a balance the ring', () {
      final (move, params) = change(
        'balance',
        {'who': 'everyone', 'formation': 'diamond', 'beats': 4},
        'formation',
        'ring',
      );
      expect(move, 'balance_the_ring');
      expect(tax.withoutListedAliasPins(move, params), {'beats': 4});
    });
  });

  group('rendering', () {
    test('a balance that names no shape keeps its canonical text', () {
      expect(
        renderer.renderCanonical(balance({'who': 'neighbors'})),
        'neighbors balance',
      );
      expect(
        renderer.renderCanonical(
          balance({'who': 'neighbors', 'formation': ParamVocab.unspecified}),
        ),
        'neighbors balance',
      );
    });

    test('each named shape reads as a phrase', () {
      const words = {
        'star': 'in a star',
        'diamond': 'in a diamond',
        'facingStar': 'in a facing star',
        'cloverleaf': 'in a cloverleaf',
        'longLines': 'in long lines',
      };
      for (final MapEntry(key: token, value: phrase) in words.entries) {
        expect(
          renderer.renderCanonical(
            balance({'who': 'everyone', 'formation': token}),
          ),
          'everyone balance $phrase',
          reason: token,
        );
      }
    });

    test('a custom shape reads as its own words', () {
      final f = balance({
        'who': 'everyone',
        'formation': 'custom',
        'formationText': '  wave of  two ',
      });
      expect(renderer.renderCanonical(f), 'everyone balance wave of two');
      expect(renderer.render(f, canonical), 'everyone balance wave of two');
    });

    test('a custom shape shows its role words in the dialect, as a forward '
        'and back does (#2808)', () {
      final f = balance({
        'who': 'everyone',
        'formation': 'custom',
        'formationText': 'role2s',
      });
      expect(
        renderer.render(f, Dialect.larksRobins),
        'everyone balance robins',
      );
      expect(
        renderer.render(
          testFigure(
            move: 'forward_and_back',
            params: {'formation': 'custom', 'formationText': 'role2s'},
          ),
          Dialect.larksRobins,
        ),
        startsWith('robins '),
      );
    });

    test('a custom shape with no words holds back the save, as a forward '
        'and back does (#2808)', () {
      expect(
        tax.unstatedRequiredParams(
          balance({'who': 'everyone', 'formation': 'custom'}),
        ),
        contains(balanceFormationTextParam),
      );
      expect(
        tax.unstatedRequiredParams(
          balance({
            'who': 'everyone',
            'formation': 'custom',
            'formationText': 'a triangle',
          }),
        ),
        isNot(contains(balanceFormationTextParam)),
      );
      expect(
        ecdTaxonomy.unstatedRequiredParams(
          testFigure(move: 'ecd_balance', params: {'formation': 'custom'}),
        ),
        contains(balanceFormationTextParam),
      );
    });

    test('a custom shape with no words reads as none', () {
      expect(
        renderer.renderCanonical(
          balance({'who': 'everyone', 'formation': 'custom'}),
        ),
        'everyone balance',
      );
    });

    test('a star with its hand displays both', () {
      expect(
        renderer.render(
          balance({'who': 'everyone', 'formation': 'star', 'hand': 'right'}),
          canonical,
        ),
        'everyone balance right hand in a star',
      );
    });

    test('a balance the ring a dialect names keeps that name', () {
      final dialect = Dialect(
        name: 'd',
        moves: {'balance_the_ring': 'ring balance', 'balance': 'set'},
      );
      expect(renderer.render(ring({'beats': 4}), dialect), 'ring balance');
    });
  });

  group('taxonomy wiring', () {
    test('an inverse pair must pin something', () {
      expect(
        () => Taxonomy(
          version: 1,
          form: DanceForm.contra,
          moves: [
            const MoveDef(
              id: 'm',
              displayName: 'm',
              params: {},
              renderTemplate: '{move}',
            ),
          ],
          aliases: [
            const MoveAlias(
              id: 'a',
              displayName: 'a',
              targetMove: 'm',
              inversePairId: 'm',
            ),
          ],
        ),
        throwsArgumentError,
      );
    });
  });

  // Mutation caught: matching a column by resolved id alone, which takes
  // every balance the ring into a column on `balance` (the multi-pin pair
  // has no one default to add, as a pass through's has).
  group('program matrix columns', () {
    MatrixColumnConfig on(String move, Map<String, Object?> params) =>
        MatrixColumnConfig(
          parameterized: [
            ParameterizedColumn(id: 'param:x', baseMove: move, params: params),
          ],
        );

    test('a column on balance counts balances, not balance the ring', () {
      for (final params in const <Map<String, Object?>>[
        {},
        {'who': 'everyone'},
        {'hand': 'unspecified'},
      ]) {
        final config = on('balance', params);
        expect(
          columnKeyForFigure(ring({'beats': 4}), tax, config),
          'balance_the_ring',
          reason: '$params',
        );
      }
      expect(
        columnKeyForFigure(
          balance({'who': 'everyone', 'formation': 'diamond'}),
          tax,
          on('balance', {'who': 'everyone'}),
        ),
        'param:x',
      );
    });

    // Mutation caught: requiring every pin stated, which leaves a column on
    // balance by everyone in a ring (the matrix editor offers moves only, so
    // that is how one is built) counting no balance the ring, as the hand
    // pin is never stated.
    test('a column on everyone in a ring is a balance the ring column', () {
      final params = {'who': 'everyone', 'formation': 'ring'};
      expect(
        columnKeyForFigure(ring({'beats': 4}), tax, on('balance', params)),
        'param:x',
      );
      final saved = savedMatrixConstraint('balance', params, tax);
      expect(saved.move, 'balance_the_ring');
      expect(saved.params, isEmpty);
      // Stating a hand is not one.
      expect(
        columnKeyForFigure(
          ring({'beats': 4}),
          tax,
          on('balance', {...params, 'hand': 'right'}),
        ),
        'balance_the_ring',
      );
      // A forward and back that leaves its formation unstated is not long
      // lines, though long lines is its default.
      expect(
        savedMatrixConstraint('forward_and_back', const {}, tax).move,
        'forward_and_back',
      );
    });

    test('ECD: a column stating the ring alias\'s list pin counts it', () {
      final ecd = ecdTaxonomy;
      final config = MatrixColumnConfig(
        parameterized: [
          ParameterizedColumn(
            id: 'param:x',
            baseMove: 'ecd_balance',
            params: {
              'who': ['everyone'],
              'formation': 'ring',
            },
          ),
        ],
      );
      final stored = testFigure(move: 'ecd_balance_ring', params: {'beats': 4});
      expect(columnKeyForFigure(stored, ecd, config), 'param:x');
      expect(
        savedMatrixConstraint('ecd_balance', {
          'who': ['everyone'],
          'formation': 'ring',
        }, ecd).move,
        'ecd_balance_ring',
      );
    });

    test('a column on balance the ring, or stating its pins, counts it', () {
      expect(
        columnKeyForFigure(
          ring({'beats': 4}),
          tax,
          on('balance_the_ring', const {}),
        ),
        'param:x',
      );
      expect(
        columnKeyForFigure(
          ring({'beats': 4}),
          tax,
          on('balance', {
            'who': 'everyone',
            'formation': 'ring',
            'hand': 'unspecified',
          }),
        ),
        'param:x',
      );
    });
  });

  group('ECD', () {
    final ecd = ecdTaxonomy;
    final ecdRenderer = FigureRenderer(shippedTaxonomies.anyForm);

    test('ECD taxonomy version is 2', () {
      expect(ecdTaxonomyVersion, 2);
      expect(ecd.version, 2);
    });

    test('formation offers ring and the set shapes, then custom', () {
      final spec = ecd.moves['ecd_balance']!.params[balanceFormationParam]!;
      expect(spec.defaultValue, ParamVocab.unspecified);
      expect(spec.choices, [
        'ring',
        'lineOfFour',
        'square',
        'diamond',
        'becket',
        'custom',
        ParamVocab.unspecified,
      ]);
    });

    test('balance the ring is an alias pinning a ring', () {
      final alias = ecd.aliases['ecd_balance_ring']!;
      expect(ecd.moves.containsKey('ecd_balance_ring'), isFalse);
      expect(alias.targetMove, 'ecd_balance');
      expect(alias.pinnedParams, {
        'who': ['everyone'],
        'formation': 'ring',
        'hand': ParamVocab.unspecified,
        'where': ParamVocab.unspecified,
      });
      expect(alias.inversePairId, 'ecd_balance');
      expect(alias.listedAsMove, isTrue);
    });

    // Mutation caught: pinning the ring alone, which routes a subset, a hand
    // or a direction to `ecd_balance_ring`, which a v1 build rejects; and
    // comparing the `who` list by identity, which never routes back.
    group('only a v1-shaped ring is a balance the ring', () {
      Figure ecdBalance(Map<String, Object?> params) =>
          testFigure(move: 'ecd_balance', params: params);

      test('everyone in a ring, with nothing else stated', () {
        expect(
          ecd.resolvedMoveId(
            ecdBalance({
              'who': ['everyone'],
              'formation': 'ring',
            }),
          ),
          'ecd_balance_ring',
        );
        final entry = ecd.entryParams('ecd_balance_ring');
        expect(
          ecd.resolvedMoveId(
            testFigure(move: 'ecd_balance_ring', params: entry),
          ),
          'ecd_balance_ring',
        );
        expect(ecd.withoutListedAliasPins('ecd_balance_ring', entry), {
          'beats': 4,
        });
      });

      for (final (name, params) in [
        (
          'a subset',
          {
            'who': ['partners'],
          },
        ),
        ('a hand', {'hand': 'right'}),
        ('a direction', {'where': 'forward'}),
      ]) {
        test('not with $name', () {
          final f = ecdBalance({
            'who': ['everyone'],
            'formation': 'ring',
            ...params,
          });
          expect(ecd.resolvedMoveId(f), 'ecd_balance');
          final aliased = testFigure(move: 'ecd_balance_ring', params: params);
          expect(ecd.resolvedMoveId(aliased), 'ecd_balance');
        });
      }
    });

    test('a stored balance the ring loads and renders as before', () {
      final stored = testFigure(move: 'ecd_balance_ring', params: {'beats': 4});
      expect(ecd.validateFigure(stored), isEmpty);
      expect(ecdRenderer.renderCanonical(stored), 'balance the ring');
      expect(ecdRenderer.render(stored, canonical), 'balance the ring');
    });

    test('a balance in a ring is a balance the ring, and back', () {
      expect(
        ecd.resolvedMoveId(
          testFigure(
            move: 'ecd_balance',
            params: {
              'who': ['everyone'],
              'formation': 'ring',
            },
          ),
        ),
        'ecd_balance_ring',
      );
      expect(
        ecd.resolvedMoveId(
          testFigure(move: 'ecd_balance_ring', params: {'formation': 'square'}),
        ),
        'ecd_balance',
      );
    });

    test('where and formation can both be stated', () {
      expect(
        ecdRenderer.renderCanonical(
          testFigure(
            move: 'ecd_balance',
            params: {'where': 'forward', 'formation': 'diamond'},
          ),
        ),
        'balance forward in a diamond',
      );
    });

    test('a custom shape reads as its words, cleared on another', () {
      final f = testFigure(
        move: 'ecd_balance',
        params: {'formation': 'custom', 'formationText': 'a triangle'},
      );
      expect(ecdRenderer.renderCanonical(f), 'balance a triangle');
      final (_, params) = change(
        'ecd_balance',
        {'formation': 'custom', 'formationText': 'a triangle', 'beats': 4},
        'formation',
        'square',
        taxonomy: ecd,
      );
      expect(params, {'formation': 'square', 'beats': 4});
    });

    group('the ECD parser reads the shape', () {
      for (final (line, formation) in const [
        ('Neighbors balance in a diamond', 'diamond'),
        ('Neighbors balance in a square', 'square'),
        ('Neighbors balance in a line of four', 'lineOfFour'),
        ('Neighbors balance in Becket formation', 'becket'),
      ]) {
        test(line, () {
          final f = parseEcdFigureLine(line, beats: 4)!;
          expect(f.move, 'ecd_balance', reason: line);
          expect(f.params['formation'], formation, reason: line);
          expect(f.params['who'], ['neighbors'], reason: line);
        });
      }

      test('a balance forward in a diamond keeps both', () {
        final f = parseEcdFigureLine(
          'Neighbors balance forward in a diamond',
          beats: 4,
        )!;
        expect(f.params['where'], 'forward');
        expect(f.params['formation'], 'diamond');
      });

      test('a balance in a ring is a balance the ring', () {
        final f = parseEcdFigureLine('Balance in a ring', beats: 4)!;
        expect(f.move, 'ecd_balance_ring');
      });

      // Mutation caught: the ring phrase reading as `ecd_balance_ring` with
      // nothing else, which leaves a subset's ring, as the app writes it,
      // unread.
      test('a subset in a ring reads back as the app writes it', () {
        for (final line in const [
          'Partners balance in a ring',
          'Partners balance the ring',
        ]) {
          final f = parseEcdFigureLine(line, beats: 4)!;
          expect(f.move, 'ecd_balance', reason: line);
          expect(f.params['formation'], 'ring', reason: line);
          expect(f.params['who'], ['partners'], reason: line);
        }
        final written = testFigure(
          move: 'ecd_balance',
          params: {
            'who': ['partners'],
            'formation': 'ring',
            'beats': 4,
          },
        );
        final text = ecdRenderer.render(written, Dialect.canonical);
        final read = parseEcdFigureLine(text, beats: 4)!;
        expect(read.move, 'ecd_balance', reason: text);
        expect(read.params['formation'], 'ring', reason: text);
        expect(read.params['who'], ['partners'], reason: text);
      });

      test('another movement in a diamond is not read', () {
        expect(
          parseEcdFigureLine('Neighbors set in a diamond', beats: 4)!.isCustom,
          isTrue,
        );
      });
    });

    test('ECD shows the hand whatever the shape', () {
      expect(
        hidesBalanceField(ecd, 'ecd_balance', 'hand', {'formation': 'square'}),
        isFalse,
      );
      expect(
        hidesBalanceField(ecd, 'ecd_balance', 'formationText', {
          'formation': 'square',
        }),
        isTrue,
      );
    });
  });
}
