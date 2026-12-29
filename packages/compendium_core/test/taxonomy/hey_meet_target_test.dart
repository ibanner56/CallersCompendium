import 'dart:convert';

import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';
import 'package:compendium_core/testing.dart';

/// Issue #576 — the first-class `meetTarget` hey param.
///
/// A partial hey (`lessThanHalf`/`betweenHalfAndFull`) can now name WHICH pair
/// you run until you meet, encoding ContraDB's deferred `dancer%%N` meeting
/// target. The param is additive: it rides the existing `figures_json` figure
/// codec (no schema bump), the default `unspecified` renders exactly as before
/// (the generic "until someone meets…" clause on a partial length, nothing on a
/// half or full one), a named pair ends a partial hey at that meeting and says
/// whom a half or full one ends facing (v42), and the hey canonical `renderTemplate`
/// (`{pass1} {move} {shoulder}`) is unchanged, so canonical/FTS/dedupe text and
/// beat math stay byte-stable regardless of the target.
void main() {
  final tax = contraTaxonomy;
  final renderer = FigureRenderer(tax);

  /// Builds a `hey` fixture.
  ///
  /// Validates at construction by default. A caller passing a deliberately
  /// out-of-domain or hostile value supplies [invalidReason] to opt that ONE
  /// call out — routing the whole helper through `invalidTestFigure` would
  /// disable validation for every caller, most of which are valid, and turn
  /// the opt-out into a general bypass.
  Figure hey({
    String? length,
    String? meetTarget,
    String? pass1,
    int? beats,
    String? invalidReason,
  }) {
    final params = <String, Object?>{
      'pass1': ?pass1,
      'length': ?length,
      'meetTarget': ?meetTarget,
      'beats': ?beats,
    };
    return invalidReason == null
        ? testFigure(move: 'hey', params: params)
        : invalidTestFigure(move: 'hey', params: params, reason: invalidReason);
  }

  group('taxonomy', () {
    final spec = tax.resolve('hey')!.params['meetTarget'];

    test('hey carries an additive meetTarget dancerSet param', () {
      expect(spec, isNotNull);
      expect(spec!.kind, ParamKind.dancerSet);
      expect(spec.defaultValue, 'unspecified');
      expect(spec.choices, isNotNull);
    });

    test(
      'meetTarget draws from ContraDB chooser_pairz + the v24 mixer partner series + the v38 square corners + the v40 threes and fours + the v41 four-face-four relationships, fifth neighbors and fives + unspecified',
      () {
        // The 28 pair tokens our meetTarget allows, plus the unspecified sentinel
        // default. Order is not asserted, only membership.
        expect(spec!.choices!.toSet(), {
          'role1s',
          'role2s',
          'ones',
          'twos',
          'threes',
          'fours',
          'fives',
          'partners',
          'neighbors',
          'sameRoles',
          'firstCorners',
          'secondCorners',
          'thirdCorners',
          'opposites',
          'shadows',
          'secondShadows',
          'prevNeighbors',
          'nextNeighbors',
          'thirdNeighbors',
          'fourthNeighbors',
          'fifthNeighbors',
          'oppositeNeighbors',
          'trailBuddies',
          'prevPartners',
          'nextPartners',
          'thirdPartners',
          'fourthPartners',
          'fifthPartners',
          'unspecified',
        });
      },
    );

    test('meetTarget excludes everyone, centers and single dancers', () {
      final choices = spec!.choices!.toSet();
      // everyone/centers are valid pairDancerSets but nonsensical as a hey
      // meeting target — ContraDB's chooser_pairz omits them.
      expect(choices.contains('everyone'), isFalse);
      expect(choices.contains('centers'), isFalse);
      // Single-dancer identities are never a hey target (pairs only).
      for (final single in ParamVocab.singleDancers) {
        expect(choices.contains(single), isFalse, reason: single);
      }
    });

    test(
      'meetTarget has no beat cost — hey goodBeats/paramBeats unchanged',
      () {
        final def = tax.resolve('hey')!;
        expect(def.goodBeats, [8, 16]);
        // A named target must not perturb the derived beats for any length.
        for (final length in [
          'lessThanHalf',
          'half',
          'betweenHalfAndFull',
          'full',
        ]) {
          expect(
            tax.effectiveParams(
              hey(length: length, meetTarget: 'partners'),
            )['beats'],
            tax.effectiveParams(hey(length: length))['beats'],
            reason: 'meetTarget must not change beats for length=$length',
          );
        }
      },
    );

    test('effectiveParams defaults an omitted meetTarget to unspecified', () {
      expect(tax.effectiveParams(hey())['meetTarget'], 'unspecified');
    });
  });

  group('canonical render stays byte-stable (meetTarget never serializes)', () {
    final canonicalDefault = renderer.renderCanonical(
      Figure(move: 'hey', params: {'length': 'lessThanHalf'}),
    );

    for (final target in ['partners', 'neighbors', 'role2s', 'unspecified']) {
      test('meetTarget=$target does not change the canonical line', () {
        expect(
          renderer.renderCanonical(
            hey(length: 'lessThanHalf', meetTarget: target),
          ),
          canonicalDefault,
        );
      });
    }

    test('an unknown/malicious meetTarget token cannot alter canonical', () {
      expect(
        renderer.renderCanonical(
          hey(
            length: 'lessThanHalf',
            meetTarget: '<script>',
            invalidReason:
                'hostile token, to prove it is escaped rather than executed or blanked',
          ),
        ),
        canonicalDefault,
      );
    });
  });

  group('display render — named target', () {
    test('unspecified keeps the generic "until someone meets" clause', () {
      expect(
        renderer.render(hey(length: 'lessThanHalf'), Dialect.canonical),
        'role2s start a hey - rights in center, lefts on ends - until someone meets',
      );
      expect(
        renderer.render(hey(length: 'betweenHalfAndFull'), Dialect.canonical),
        'role2s start a hey - rights in center, lefts on ends - until someone meets in the second half',
      );
    });

    test('lessThanHalf names the target with a bare "meet"', () {
      expect(
        renderer.render(
          hey(length: 'lessThanHalf', meetTarget: 'neighbors'),
          Dialect.canonical,
        ),
        'role2s start a hey - rights in center, lefts on ends - until neighbors meet',
      );
    });

    test('betweenHalfAndFull names the target + "in the second half"', () {
      expect(
        renderer.render(
          hey(length: 'betweenHalfAndFull', meetTarget: 'partners'),
          Dialect.canonical,
        ),
        'role2s start a hey - rights in center, lefts on ends - until partners meet in the second half',
      );
    });

    test('the named clause shows on verbose and summary surfaces too', () {
      final f = hey(length: 'lessThanHalf', meetTarget: 'neighbors');
      const expected =
          'role2s start a hey - rights in center, lefts on ends - until neighbors meet';
      expect(renderer.renderVerbose(f, Dialect.canonical), expected);
      expect(renderer.renderSummary(f, Dialect.canonical), expected);
    });

    test('the named target honours a role dialect', () {
      expect(
        renderer.render(
          hey(length: 'lessThanHalf', meetTarget: 'role1s'),
          Dialect.larksRobins,
        ),
        'robins start a hey - rights in center, lefts on ends - until larks meet',
      );
    });

    test('a half or full hey ends facing the target (v42)', () {
      expect(
        renderer.render(
          hey(length: 'half', meetTarget: 'partners'),
          Dialect.canonical,
        ),
        'role2s start a half hey - rights in center, lefts on ends - end facing partners',
      );
      expect(
        renderer.render(
          hey(length: 'full', meetTarget: 'partners'),
          Dialect.canonical,
        ),
        'role2s start a full hey - rights in center, lefts on ends - end facing partners',
      );
      expect(
        renderer.render(hey(length: 'full'), Dialect.canonical),
        'role2s start a full hey - rights in center, lefts on ends',
      );
    });

    test('an unknown or non-string meetTarget falls back to "someone"', () {
      expect(
        renderer.render(
          hey(
            length: 'lessThanHalf',
            meetTarget: 'everyone',
            invalidReason: 'out-of-domain: a hey meets a PAIR, never everyone',
          ),
          Dialect.canonical,
        ),
        'role2s start a hey - rights in center, lefts on ends - until someone meets',
      );
      expect(
        renderer.render(
          // invalid-fixture: value is deliberately out of domain — an unknown or non-string meetTarget falls back to "someone"
          Figure(
            move: 'hey',
            params: {'length': 'lessThanHalf', 'meetTarget': 42},
          ),
          Dialect.canonical,
        ),
        'role2s start a hey - rights in center, lefts on ends - until someone meets',
      );
    });
  });

  group('persistence — rides figures_json params', () {
    test('a set meetTarget round-trips through the figure codec', () {
      final f = hey(length: 'lessThanHalf', meetTarget: 'neighbors');
      final decoded = figureFromJson(
        jsonDecode(jsonEncode(figureToJson(f))) as Map<String, Object?>,
      );
      expect(decoded.params['meetTarget'], 'neighbors');
    });

    test('a hey that never set meetTarget writes no meetTarget key', () {
      final json = figureToJson(
        Figure(move: 'hey', params: {'length': 'half'}),
      );
      final params = json['params'] as Map?;
      expect(params == null || !params.containsKey('meetTarget'), isTrue);
    });

    test('decoding tolerates an unknown meetTarget value without throwing', () {
      final decoded = figureFromJson({
        'move': 'hey',
        'params': {'length': 'lessThanHalf', 'meetTarget': 'bogus'},
      });
      // The value is preserved (validation flags it) but never crashes decode…
      expect(decoded.params['meetTarget'], 'bogus');
      // …and it renders silently rather than injecting the unknown token.
      expect(
        renderer.render(decoded, Dialect.canonical),
        'role2s start a hey - rights in center, lefts on ends - until someone meets',
      );
    });
  });

  group('validation (OWASP allow-list)', () {
    test('an out-of-domain meetTarget is a hard validation error', () {
      final issues = tax.validateFigure(
        hey(
          length: 'lessThanHalf',
          meetTarget: 'sideways',
          invalidReason:
              'out-of-domain token, to prove it degrades rather than rendering raw',
        ),
      );
      expect(
        issues.any(
          (i) =>
              i.code == 'invalid_param_value' &&
              i.severity == ValidationSeverity.error,
        ),
        isTrue,
      );
    });

    test('an excluded pair (everyone) is rejected by the allow-list', () {
      final issues = tax.validateFigure(
        hey(
          length: 'lessThanHalf',
          meetTarget: 'everyone',
          invalidReason: 'out-of-domain: a hey meets a PAIR, never everyone',
        ),
      );
      expect(issues.any((i) => i.code == 'invalid_param_value'), isTrue);
    });

    test('every allowed meetTarget token validates clean', () {
      final spec = tax.resolve('hey')!.params['meetTarget']!;
      for (final target in spec.choices!) {
        expect(
          tax.validateFigure(hey(length: 'lessThanHalf', meetTarget: target)),
          isEmpty,
          reason: 'meetTarget=$target should be valid',
        );
      }
    });
  });

  group('renderer allow-list falls back to the dancer vocab (null choices)', () {
    // Guards the defensive branch flagged in review: if a MoveDef ever declared
    // `meetTarget` WITHOUT explicit `choices`, the renderer must fall back to the
    // shared dancer vocabulary rather than accept ANY string — so an unknown /
    // tolerantly-decoded token still degrades to the generic "someone" wording.
    // The shipped hey MoveDef always sets choices, so we build a minimal hey
    // whose `meetTarget` spec omits them to exercise the fallback path.
    final nullChoicesTax = Taxonomy(
      version: 1,
      form: DanceForm.contra,
      moves: const [
        MoveDef(
          id: 'hey',
          displayName: 'hey',
          params: {
            'pass1': ParamSpec(ParamKind.dancerSet, defaultValue: 'role2s'),
            'length': ParamSpec(
              ParamKind.choice,
              defaultValue: 'half',
              choices: ['lessThanHalf', 'half', 'betweenHalfAndFull', 'full'],
            ),
            // Deliberately NO `choices` here — the branch under test.
            'meetTarget': ParamSpec(
              ParamKind.dancerSet,
              defaultValue: 'unspecified',
            ),
            'shoulder': ParamSpec(ParamKind.shoulder, defaultValue: 'right'),
            'beats': ParamSpec(ParamKind.beats, defaultValue: 8),
          },
          renderTemplate: '{pass1} {move} {shoulder}',
        ),
      ],
    );
    final nullChoicesRenderer = FigureRenderer(nullChoicesTax);

    test('a recognized dancer token is still named via the vocab fallback', () {
      expect(
        nullChoicesRenderer.render(
          Figure(
            move: 'hey',
            params: {'length': 'lessThanHalf', 'meetTarget': 'partners'},
          ),
          Dialect.canonical,
        ),
        'role2s start a hey - rights in center, lefts on ends - until partners meet',
      );
    });

    test(
      'an UNrecognized token degrades to "someone meets", not the raw token',
      () {
        final line = nullChoicesRenderer.render(
          // invalid-fixture: value is deliberately out of domain — an UNrecognized token degrades to "someone meets", not the raw token
          Figure(
            move: 'hey',
            params: {'length': 'lessThanHalf', 'meetTarget': 'bogusToken'},
          ),
          Dialect.canonical,
        );
        expect(
          line,
          'role2s start a hey - rights in center, lefts on ends - until someone meets',
        );
        expect(line.contains('bogusToken'), isFalse);
      },
    );
  });
}
