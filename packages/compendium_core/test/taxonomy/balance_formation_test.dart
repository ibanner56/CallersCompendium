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
        expect(alias.pinnedParams, {'who': 'everyone', 'formation': 'ring'});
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
      expect(alias.pinnedParams, {'formation': 'ring'});
      expect(alias.inversePairId, 'ecd_balance');
      expect(alias.listedAsMove, isTrue);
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
          testFigure(move: 'ecd_balance', params: {'formation': 'ring'}),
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
