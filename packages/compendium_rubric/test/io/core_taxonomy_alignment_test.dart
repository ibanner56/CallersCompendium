// Cross-checks this package's figure vocabulary and parameter defaults against
// the taxonomy that owns them, `compendium_core`'s [contraTaxonomy] (and its
// [ecdTaxonomy] for the few English country dance figures built here).
//
// This package does not define the dance representation — it verifies
// choreography expressed in compendium_core's schema. That makes the taxonomy
// an *upstream contract* rather than a reference: every move id this compiler
// claims to build must exist there, and every default it silently supplies for
// an omitted parameter must be the value the taxonomy says to assume. A
// disagreement in either direction is not a cosmetic drift — it means this
// compiler answers a question about a *different dance* than the record
// describes, confidently and without warning.
//
// The defaults check is deliberately mapping-free. Rather than maintain a
// table pairing this package's constructor arguments to upstream parameter
// names — which would itself need auditing — it builds each figure twice:
// once from an empty parameter map (so every default this package applies is
// exercised) and once from the map `Taxonomy.effectiveParams` produces for a
// bare figure (every default the taxonomy applies). If the two Operations are
// equal, the defaults agree; if they differ, they do not. Operation value
// semantics do the comparison.
import 'package:compendium_core/compendium_core.dart' as core;
import 'package:compendium_core/testing.dart' as core_test;
import 'package:compendium_rubric/compendium_rubric.dart';
import 'package:test/test.dart';

/// Builds a single figure through the real parser and returns the operation,
/// or `null` when the record does not parse.
Operation? buildFigure(String move, Map<String, Object?> params) {
  final record = <String, Object?>{
    'title': 'taxonomy alignment probe',
    'formation': <String, Object?>{'shape': 'dupleImproper'},
    'progression': 'single',
    'figures': <Object?>[
      <String, Object?>{'move': move, 'params': params},
    ],
  };
  return parseDance(record).valueOrNull?.figures.single.operation;
}

/// Parameters that, when a record omits them, stay unstated instead of taking
/// the taxonomy's default, because they only verify the pairing and an
/// unstated one warns rather than refuses *(user-ruled 2026-11-23)*.
const _unverifiedWhenUnstated = {
  'form_short_waves': {'center', 'sides'},
  'pass_the_ocean': {'center', 'sides'},
};

/// The taxonomy that owns [move]: the English country dance one for an `ecd_`
/// id, which contra's does not hold, and contra's otherwise.
core.Taxonomy _taxonomyOf(String move) =>
    move.startsWith('ecd_') ? core.ecdTaxonomy : core.contraTaxonomy;

void main() {
  group('move vocabulary is owned upstream', () {
    test('every move this compiler builds exists in the core taxonomy', () {
      // A container (`modifier`, `meanwhile`, `sequence`) is not a taxonomy
      // move but a structural id core defines beside it, so it is checked
      // against that list instead.
      final unknown = [
        for (final move in supportedMoves)
          if (_taxonomyOf(move).resolve(move) == null &&
              !core.containerMoves.contains(move))
            move,
      ];
      expect(
        unknown,
        isEmpty,
        reason:
            'these moves are built here but are not in compendium_core\'s '
            'taxonomy, so no record could legitimately name them',
      );
    });

    test('supportedMoves reports exactly what the parser can build', () {
      for (final move in supportedMoves) {
        expect(
          buildFigure(move, switch (move) {
            'pull_by' => const {'where': 'along'},
            // A container is nothing without its figures; core requires two.
            _ when core.containerMoves.contains(move) => const {
              'figures': [
                {'move': 'long_lines'},
                {'move': 'roll_away'},
              ],
            },
            _ => const {},
          }),
          isNotNull,
          reason: '$move is advertised as supported but does not parse',
        );
      }
    });
  });

  group('parameter defaults match the taxonomy', () {
    for (final move in supportedMoves) {
      if (move == 'pull_by') continue;
      // A container has no parameter defaults to agree on: its only param is
      // its figures (`test/ops/containers_test.dart`).
      if (core.containerMoves.contains(move)) continue;
      test('$move assumes the same values the taxonomy does', () {
        final def = _taxonomyOf(move).resolve(move);
        expect(def, isNotNull, reason: '$move is not in the core taxonomy');

        // Every default this package applies.
        final fromOurDefaults = buildFigure(move, const {});
        expect(fromOurDefaults, isNotNull);

        // Every default the taxonomy applies, stated explicitly — less the
        // verify-only pairings an unstated record leaves unchecked, which
        // warn rather than refuse (user-ruled 2026-11-23; see
        // `WarningKind.unstatedPairing`). Every other default is still held
        // to the taxonomy's.
        final effective =
            {
              ..._taxonomyOf(
                move,
              ).effectiveParams(core_test.testFigure(move: move)),
            }..removeWhere(
              (key, _) => _unverifiedWhenUnstated[move]?.contains(key) ?? false,
            );
        final fromTaxonomyDefaults = buildFigure(move, effective);

        expect(
          fromTaxonomyDefaults,
          isNotNull,
          reason:
              '$move fails to parse when the taxonomy states its own defaults '
              'explicitly: $effective',
        );
        expect(
          fromTaxonomyDefaults,
          equals(fromOurDefaults),
          reason:
              'omitting $move\'s parameters produces a different figure than '
              'stating the taxonomy\'s defaults for them. This compiler would '
              'answer for a different dance than the record describes.\n'
              '  taxonomy defaults: $effective',
        );
      });
    }

    test('bare canonical pull_by preserves the taxonomy ambiguity', () {
      expect(buildFigure('pull_by', const {}), isNull);
    });
  });

  group('aliases are resolved, not reinvented', () {
    // An alias is an upstream name for a target move with some parameters
    // pinned. The three groups above already exercise them, because
    // `supportedMoves` lists them -- and the defaults check verifies the pins,
    // since a forgotten pin makes the two build paths disagree. What is left
    // is the direction that silently *shrinks*: an alias added upstream for a
    // move this compiler already builds is a record we would start refusing.
    test('every core alias for a move we build is advertised', () {
      final missing = [
        for (final entry in core.contraTaxonomy.aliases.entries)
          if (buildFigure(entry.value.targetMove, entry.value.pinnedParams) !=
                  null &&
              !supportedMoves.contains(entry.key))
            '${entry.key} -> ${entry.value.targetMove}',
      ];
      expect(
        missing,
        isEmpty,
        reason:
            'compendium_core names these as aliases of moves this compiler '
            'builds, so a record may use them, but the parser would refuse',
      );
    });

    test('an alias builds its target with the pinned parameters applied', () {
      for (final entry in core.contraTaxonomy.aliases.entries) {
        final pins = entry.value.pinnedParams;
        if (pins.isEmpty) continue;
        if (buildFigure(entry.value.targetMove, const {}) == null) continue;

        // Its own meanings for an omitted param (v40's `pass_by`) too.
        final effective = {...entry.value.defaultParams, ...pins};
        expect(
          buildFigure(entry.key, const {}),
          equals(buildFigure(entry.value.targetMove, effective)),
          reason:
              '${entry.key} should build exactly ${entry.value.targetMove} '
              'with $effective applied',
        );
      }
    });

    test('a stated value wins over a pin, as upstream reads it', () {
      // `Taxonomy.effectiveParams` lets a stated param win and uses the pin
      // only when it is absent; `resolvedMoveId` then routes the figure to the
      // target move. So an alias stating a contradicting value must build
      // exactly what the target builds from the same params -- for
      // `long_lines` stating `formation: inARing`, a forward and back in a
      // ring, not long lines.
      // Each contradiction is a real value in the param's domain: a value
      // outside it would refuse for its own reason and prove nothing.
      var checked = 0;
      for (final entry in core.contraTaxonomy.aliases.entries) {
        final target = entry.value.targetMove;
        final def = core.contraTaxonomy.moves[target]!;
        for (final pin in entry.value.pinnedParams.entries) {
          final spec = def.params[pin.key]!;
          final contradiction = switch (pin.value) {
            'left' => 'right',
            'right' => 'left',
            _ => spec.choices?.firstWhere(
              (choice) => choice != pin.value && choice != 'unspecified',
            ),
          };
          if (contradiction == null) continue;
          final stated = {pin.key: contradiction};
          checked++;
          // An alias's own meanings for an omitted param (v40's `pass_by`)
          // still apply once it is routed, as `effectiveParams` reads them,
          // and so do its other pins, which the figure leaves unstated (a
          // `balance_the_ring` in a star is still everyone's, v41).
          expect(
            buildFigure(entry.key, stated),
            equals(
              buildFigure(target, {
                ...entry.value.defaultParams,
                ...entry.value.pinnedParams,
                ...stated,
              }),
            ),
            reason:
                '${entry.key} stating ${pin.key}: $contradiction should read '
                'as $target does',
          );
        }
      }
      // Every pinned alias but none of them skipped silently.
      expect(checked, greaterThanOrEqualTo(6));
    });

    test('an alias with its own operation keeps it while its pins hold', () {
      // Core's taxonomy v41: `balance_the_ring` is `balance` by everyone in a
      // ring, and this compiler has an operation of its own for it.
      final ring = buildFigure('balance_the_ring', const {});
      expect(ring, isNotNull);
      expect(buildFigure('balance_the_ring', const {'beats': 4}), equals(ring));
      expect(
        buildFigure('balance', const {'who': 'everyone', 'formation': 'ring'}),
        equals(ring),
      );
      // A stated hand is not one: the ring pins an unstated hand.
      expect(
        buildFigure('balance', const {
          'who': 'everyone',
          'formation': 'ring',
          'hand': 'right',
        }),
        isNot(equals(ring)),
      );
      // Any other shape or subject is a balance in that shape.
      for (final (move, params, balance) in const [
        ('balance_the_ring', {'formation': 'diamond'}, 'diamond'),
        ('balance', {'who': 'everyone', 'formation': 'diamond'}, 'diamond'),
        ('balance', {'who': 'everyone', 'formation': 'custom'}, 'custom'),
      ]) {
        expect(
          buildFigure(move, params),
          Balance(who: WhoSet.everyone, formation: balance),
          reason: '$move $params',
        );
      }
      expect(
        buildFigure('balance', const {'who': 'partners', 'formation': 'ring'}),
        const Balance(who: WhoSet.partners, formation: 'ring'),
      );
      // A balance with no shape is still a balance.
      expect(
        buildFigure('balance', const {'who': 'everyone', 'hand': 'right'}),
        isA<Balance>(),
      );
    });

    test('a stated `unspecified` is not read as a concrete default', () {
      // `_Params` reads the sentinel as "not stated", which falls back to the
      // default. That is wrong for a param that admits the sentinel yet keeps a
      // concrete default (v39's circle and star `places`): omitting it means
      // the default, stating it means no value was given. Any such param on a
      // move this compiler builds must refuse rather than guess.
      final found = <String>[];
      for (final move in core.contraTaxonomy.moves.entries) {
        if (buildFigure(move.key, const {}) == null) continue;
        for (final param in move.value.params.entries) {
          final spec = param.value;
          final admits = spec.choices?.contains('unspecified') ?? false;
          if (!admits || spec.defaultValue == 'unspecified') continue;
          final id = '${move.key}.${param.key}';
          found.add(id);
          // The in-front pair of a mad robin is descriptive: the figure lands
          // the same whoever steps in front, so its default cannot mislead.
          if (id == 'mad_robin.who') continue;
          // A star promenade's pick-up places no one at a half or whole turn
          // (the default travel), and is deferred at an odd quarter (tested below).
          if (id == 'star_promenade.who') continue;
          // A bare "form long wave" (v40) reads as before v40, when it stated
          // no `who`: the role1s default (agent's call, `dance_json.dart`).
          if (id == 'form_long_waves.who') continue;
          expect(
            buildFigure(move.key, {param.key: 'unspecified'}),
            isNull,
            reason:
                '${move.key}.${param.key} read a stated unspecified as its '
                'default ${spec.defaultValue}',
          );
        }
      }
      expect(
        found,
        containsAll(<String>[
          'circle.places',
          'star.places',
          'mad_robin.who',
          'promenade.direction',
          'star_promenade.who',
        ]),
      );
    });

    // Mutation caught: reading only this package's `centre` spelling, which
    // drops the centre a v41 dance states (#2789).
    test('a star promenade reads the core\'s center params (v41)', () {
      expect(
        buildFigure('star_promenade', const {
          'who': 'neighbors',
          'travel': 0.5,
          'center': 'role2s',
          'centerHand': 'right',
        }),
        const StarPromenade(
          who: WhoSet.neighbors,
          turn: 0.5,
          centre: WhoSet.role2s,
          centreHand: Hand.right,
        ),
      );
    });

    // Mutation caught: reading any core `center`, which refuses a corners
    // centre that compiled before v41, when it was only a note.
    test('a star promenade ignores a core center that is not a role', () {
      expect(
        buildFigure('star_promenade', const {
          'who': 'partners',
          'travel': 0.5,
          'center': 'firstCorners',
          'centerHand': 'right',
        }),
        const StarPromenade(who: WhoSet.partners, turn: 0.5),
      );
    });

    // Mutation caught: deferring every unstated pick-up, which deferred a
    // subjectless half star promenade (#2789 ruling 2c) that compiled before,
    // though the pick-up places no one at a half or whole turn.
    test('a star promenade with no pick-up is deferred only at a quarter', () {
      expect(
        buildFigure('star_promenade', const {
          'who': 'unspecified',
          'travel': 0.5,
        }),
        const StarPromenade(who: WhoSet.role1s, turn: 0.5),
      );
      expect(
        buildFigure('star_promenade', const {
          'who': 'unspecified',
          'travel': 1.5,
        }),
        const StarPromenade(who: WhoSet.role1s, turn: 1.5),
      );
      expect(
        buildFigure('star_promenade', const {
          'who': 'unspecified',
          'travel': 0.75,
        }),
        isNull,
      );
    });

    test('long_lines in another formation is not danced as long lines', () {
      expect(
        buildFigure('long_lines', const {'formation': 'inARing'}),
        const ForwardAndBack(formation: 'inARing'),
      );
    });

    test('the v35 pull-by migration aliases preserve explicit values', () {
      expect(
        buildFigure('pull_by_dancers', const {'who': 'nextNeighbors'}),
        const PullByDancers(who: WhoSet.nextNeighbors),
      );
      expect(
        buildFigure('pull_by_direction', const {'where': 'across'}),
        const PullByDirection(dir: Direction.across),
      );
      expect(
        buildFigure('pull_by_direction', const {'dir': 'across'}),
        const PullByDirection(dir: Direction.across),
      );
    });
  });
}
