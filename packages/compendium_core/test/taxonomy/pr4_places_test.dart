import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';
import 'package:compendium_core/testing.dart';

/// Roadmap 2.4a — PR4 "places family": circle, star, facing_star,
/// square_through, plus the new `ParamKind.places` engine type (int 1..10,
/// rendered "N places").
void main() {
  final tax = contraTaxonomy;
  final renderer = FigureRenderer(tax);

  const newMoves = ['circle', 'star', 'facing_star', 'square_through'];

  group('ParamKind.places domain', () {
    const spec = ParamSpec(ParamKind.places, defaultValue: 4);

    test('accepts ints 1..10', () {
      for (var p = 1; p <= 10; p++) {
        expect(spec.validate(p), isTrue, reason: '$p places should be valid');
      }
    });

    test('rejects out-of-range and non-int values', () {
      expect(spec.validate(0), isFalse);
      expect(spec.validate(11), isFalse);
      expect(spec.validate(-1), isFalse);
      expect(spec.validate(4.0), isFalse, reason: 'must be an int');
      expect(spec.validate('4'), isFalse);
    });
  });

  group('registration & defaults', () {
    for (final id in newMoves) {
      test('$id resolves and validates with all defaults populated', () {
        expect(tax.resolve(id)?.id, id, reason: '$id should be registered');
        final defaults = tax.effectiveParams(testFigure(move: id));
        expect(
          tax.validateFigure(testFigure(move: id, params: defaults)),
          isEmpty,
          reason: '$id default param values must all be in-domain',
        );
      });
    }

    test('box_circulate is registered but carries no places param (v11)', () {
      final def = tax.resolve('box_circulate');
      expect(def, isNotNull, reason: 'box_circulate added in v11');
      expect(
        def!.params.containsKey('places'),
        isFalse,
        reason:
            'ContraDB lists box circulate under places for angle display '
            'only; it takes no places param',
      );
    });
  });

  group('places rendering ("N places", singular "1 place")', () {
    test('circle default renders 3 places', () {
      expect(
        renderer.renderCanonical(Figure(move: 'circle')),
        'circle left 3 places',
      );
    });

    test('singular place', () {
      expect(
        renderer.renderCanonical(Figure(move: 'circle', params: {'places': 1})),
        'circle left 1 place',
      );
    });

    test('plural places (non-default count)', () {
      expect(
        renderer.renderCanonical(
          Figure(move: 'circle', params: {'places': 3, 'direction': 'right'}),
        ),
        'circle right 3 places',
      );
    });
  });

  group('canonical rendering (golden)', () {
    final cases = <String, Figure>{
      'circle left 3 places': Figure(move: 'circle'),
      // star grip 'none' emits no grip clause in any render path.
      'star left 4 places': Figure(move: 'star'),
      'ones facing star clockwise 3 places': Figure(move: 'facing_star'),
      'partners square through 2 places': Figure(move: 'square_through'),
    };
    cases.forEach((expected, figure) {
      test('"$expected"', () {
        expect(renderer.renderCanonical(figure), expected);
      });
    });

    test('contraTaxonomyVersion is 41', () {
      // Guard: fails when the version is bumped without updating this test.
      // Update this assertion (and add a new test group documenting the new
      // version's changes) when bumping contraTaxonomyVersion.
      expect(contraTaxonomyVersion, 41);
    });

    test(
      'star renderCanonical includes grip clause (taxonomy v27, issue #749 Gap B)',
      () {
        // Since v27, grip is a canonical render token — it appears in
        // renderCanonical → dance_fts so "wrist grip" / "hands across" are
        // free-text searchable. Red-run target: reverting the canonical
        // renderer for star returns byte-identical output, these tests fail.
        expect(
          renderer.renderCanonical(
            Figure(move: 'star', params: {'hand': 'left', 'grip': 'wristGrip'}),
          ),
          'star left - wrist grip - 4 places',
        );
        expect(
          renderer.renderCanonical(
            Figure(
              move: 'star',
              params: {'hand': 'right', 'grip': 'handsAcross'},
            ),
          ),
          'star right - hands across - 4 places',
        );
        // 'none' grip (default) still omits the clause in canonical.
        expect(
          renderer.renderCanonical(
            Figure(move: 'star', params: {'hand': 'left', 'grip': 'none'}),
          ),
          'star left 4 places',
        );
      },
    );

    test(
      'circle renderCanonical: "single file promenade {left|right} N places (circle, {spin})" (v27, reworded v30 #989)',
      () {
        // Since v27, singleFile is canonical. The parenthetical "(circle)"
        // retains "circle" in the FTS index. v30 (#989): `direction` renders raw
        // (left/right) instead of a spin-word substitution; the spin word
        // moves into the parenthetical instead, so it stays searchable.
        expect(
          renderer.renderCanonical(
            testFigure(move: 'circle', params: {'singleFile': true}),
          ),
          'single file promenade left 3 places (circle, clockwise)',
        );
        // Default (singleFile=false) is unchanged.
        expect(
          renderer.renderCanonical(
            testFigure(move: 'circle', params: {'singleFile': false}),
          ),
          'circle left 3 places',
        );
      },
    );

    test(
      'promenade renderCanonical: "single file promenade {direction} {where}" (v27, direction added v30 #989), with destination (v29)',
      () {
        // Since v27, singleFile is canonical. `who` is dropped; `where` always
        // present (even the `across` default). v30 (#989): `direction` is added
        // and, like `where`, is never silenced for equalling its own concrete
        // default in canonical (only the `unspecified` sentinel suppresses
        // it) — so an all-default singleFile promenade now also carries
        // "counterclockwise".
        expect(
          renderer.renderCanonical(
            testFigure(move: 'promenade', params: {'singleFile': true}),
          ),
          'single file promenade counterclockwise across',
        );
        // Explicit `where:'along'` (ContraDB import) included in canonical key.
        expect(
          renderer.renderCanonical(
            testFigure(
              move: 'promenade',
              params: {'singleFile': true, 'where': 'along'},
            ),
          ),
          'single file promenade counterclockwise along',
        );
        // v29 (#921): destination appended when stated.
        expect(
          renderer.renderCanonical(
            testFigure(
              move: 'promenade',
              params: {
                'singleFile': true,
                'where': 'along',
                'destination': 'nextNeighbors',
              },
            ),
          ),
          'single file promenade counterclockwise along to next neighbors',
        );
        // destination:neighbors
        expect(
          renderer.renderCanonical(
            testFigure(
              move: 'promenade',
              params: {
                'singleFile': true,
                'where': 'along',
                'destination': 'neighbors',
              },
            ),
          ),
          'single file promenade counterclockwise along to neighbors',
        );
        // unspecified destination — same as no destination
        expect(
          renderer.renderCanonical(
            testFigure(
              move: 'promenade',
              params: {
                'singleFile': true,
                'where': 'along',
                'destination': 'unspecified',
              },
            ),
          ),
          'single file promenade counterclockwise along',
        );
        // Default (singleFile=false) is unchanged.
        expect(
          renderer.renderCanonical(
            testFigure(move: 'promenade', params: {'singleFile': false}),
          ),
          'partners promenade counterclockwise across',
        );
        // v30 (#989): the destination gate is `where != 'across'`, decoupled
        // from `singleFile` — an ORDINARY (non-singleFile) promenade with a
        // non-default `where` and a stated `destination` now renders the
        // clause in canonical too, which the pre-v30 `singleFile==true` gate
        // would have suppressed.
        expect(
          renderer.renderCanonical(
            testFigure(
              move: 'promenade',
              params: {
                'where': 'rightDiagonal',
                'destination': 'prevNeighbors',
              },
            ),
          ),
          'partners promenade counterclockwise right diagonal to prev '
          'neighbors',
        );
        // The inverse: a `where=='across'` (default) promenade with a stored
        // `destination` does NOT render the clause, even though nothing
        // about `singleFile` changed — the F9 case this re-gate must keep
        // suppressing (a stored value that keeps the param but loses the
        // clause, not a migration).
        expect(
          renderer.renderCanonical(
            testFigure(
              move: 'promenade',
              params: {'destination': 'prevNeighbors'},
            ),
          ),
          'partners promenade counterclockwise across',
        );
      },
    );
  });

  // ---------------------------------------------------------------------------
  // Display rendering: grip and singleFile are shown in render / renderVerbose /
  // renderSummary and in renderCanonical (taxonomy v27, issue #749).
  // ---------------------------------------------------------------------------
  group('display rendering surfaces grip and singleFile (issue #749)', () {
    final d = Dialect.canonical;

    group('star.grip — mirrors ContraDB starWords " - <grip> - " clause', () {
      test('grip: none (default) — no grip clause', () {
        expect(renderer.render(Figure(move: 'star'), d), 'star left 4 places');
      });

      test('grip: wristGrip — "star left - wrist grip - 4 places"', () {
        final f = testFigure(move: 'star', params: {'grip': 'wristGrip'});
        expect(renderer.render(f, d), 'star left - wrist grip - 4 places');
      });

      test('grip: handsAcross — "star left - hands across - 4 places"', () {
        final f = testFigure(move: 'star', params: {'grip': 'handsAcross'});
        expect(renderer.render(f, d), 'star left - hands across - 4 places');
      });

      test('grip shows in renderVerbose and renderSummary too', () {
        final f = testFigure(
          move: 'star',
          params: {'hand': 'left', 'grip': 'handsAcross'},
        );
        expect(
          renderer.renderVerbose(f, d),
          'star left - hands across - 4 places',
        );
        expect(
          renderer.renderSummary(f, d),
          'star left - hands across - 4 places',
        );
      });

      test('grip: none with non-default hand still omits the grip clause', () {
        expect(
          renderer.render(
            testFigure(move: 'star', params: {'hand': 'right', 'grip': 'none'}),
            d,
          ),
          'star right 4 places',
        );
      });
    });

    group('promenade.singleFile — display (issue #749 / #634, updated v27)', () {
      test('singleFile: false — renders normally', () {
        expect(
          renderer.render(Figure(move: 'promenade'), d),
          'partner promenade',
        );
      });

      test(
        'singleFile: true — "single file promenade across" (dir always shown)',
        () {
          final f = testFigure(move: 'promenade', params: {'singleFile': true});
          // `who` is dropped (importer artefact); `where` always present even
          // at the `across` default (ruling 7, v27).
          expect(renderer.render(f, d), 'single file promenade across');
        },
      );

      test('singleFile: true with where:along — "single file promenade '
          'counterclockwise along"', () {
        // Along the set, the rotation always shows, even the default
        // (maintainer ruling, 2026-11-23, #2331 follow-up).
        final f = testFigure(
          move: 'promenade',
          params: {'singleFile': true, 'where': 'along'},
        );
        expect(
          renderer.render(f, d),
          'single file promenade counterclockwise along',
        );
      });

      test('singleFile: true shows in renderSummary', () {
        final f = testFigure(move: 'promenade', params: {'singleFile': true});
        expect(renderer.renderSummary(f, d), 'single file promenade across');
      });

      test(
        'singleFile: true, destination:nextNeighbors — "single file promenade counterclockwise along to second neighbors"',
        () {
          final f = testFigure(
            move: 'promenade',
            params: {
              'singleFile': true,
              'where': 'along',
              'destination': 'nextNeighbors',
            },
          );
          // v30 (#989): a stated destination un-silences `direction` even though
          // it's the default — "to second neighbors" alone doesn't say which
          // way they travel.
          expect(
            renderer.render(f, d),
            'single file promenade counterclockwise along to second neighbors',
          );
        },
      );

      test(
        'singleFile: true, destination:neighbors — "single file promenade counterclockwise along to neighbors"',
        () {
          final f = testFigure(
            move: 'promenade',
            params: {
              'singleFile': true,
              'where': 'along',
              'destination': 'neighbors',
            },
          );
          expect(
            renderer.render(f, d),
            'single file promenade counterclockwise along to neighbors',
          );
        },
      );

      test(
        'singleFile: true, destination:unspecified — no destination clause',
        () {
          final f = testFigure(
            move: 'promenade',
            params: {
              'singleFile': true,
              'where': 'along',
              'destination': 'unspecified',
            },
          );
          expect(
            renderer.render(f, d),
            'single file promenade counterclockwise along',
          );
        },
      );
    });

    group('circle.singleFile — prefix form (issue #749 / #840, v27)', () {
      test('singleFile: false — renders normally', () {
        expect(
          renderer.render(Figure(move: 'circle'), d),
          'circle left 3 places',
        );
      });

      test(
        'singleFile: true — "single file circle left 3 places" (prefix form, raw direction v30 #989)',
        () {
          final f = testFigure(move: 'circle', params: {'singleFile': true});
          // Prefix form replaces the v26 suffix ("circle … - single file").
          // v30 (#989): `direction` renders its raw stored value (`left`/`right`)
          // — the clockwise/counterclockwise substitution this test used to
          // assert is REMOVED; the spin word now lives only in canonical's
          // parenthetical.
          expect(renderer.render(f, d), 'single file circle left 3 places');
        },
      );

      test('singleFile: true with non-default places', () {
        final f = testFigure(
          move: 'circle',
          params: {'singleFile': true, 'places': 3},
        );
        expect(renderer.render(f, d), 'single file circle left 3 places');
      });

      test('singleFile: true, direction:right — raw "right" (v30 #989)', () {
        final f = testFigure(
          move: 'circle',
          params: {'singleFile': true, 'direction': 'right'},
        );
        expect(renderer.render(f, d), 'single file circle right 3 places');
      });

      test('singleFile: true shows in renderSummary', () {
        final f = testFigure(move: 'circle', params: {'singleFile': true});
        expect(
          renderer.renderSummary(f, d),
          'single file circle left 3 places',
        );
      });
    });
  });

  group('goodBeats warnings', () {
    test('circle warns on atypical beats', () {
      final issues = tax.validateFigure(
        Figure(move: 'circle', params: {'beats': 6}),
      );
      expect(issues.single.code, 'atypical_beats');
    });

    test('square_through accepts both its 8-beat default and 16 beats', () {
      // The default is 2 places / 8 beats; four-place figures run 16 beats.
      // Neither may raise `atypical_beats`.
      for (final beats in [8, 16]) {
        final issues = tax.validateFigure(
          testFigure(move: 'square_through', params: {'beats': beats}),
        );
        expect(
          issues.where((i) => i.code == 'atypical_beats'),
          isEmpty,
          reason: '$beats beats is typical for square_through',
        );
      }
      expect(
        tax
            .validateFigure(
              Figure(move: 'square_through', params: {'beats': 4}),
            )
            .single
            .code,
        'atypical_beats',
      );
    });

    test('square_through accepts an atypical place count without error', () {
      // square_through's 2-4 restriction is typical-only, not enforced.
      final issues = tax.validateFigure(
        Figure(move: 'square_through', params: {'places': 8}),
      );
      expect(issues.where((i) => i.code == 'invalid_param_value'), isEmpty);
    });
  });

  group('param domains', () {
    test('circle rejects an out-of-range places value', () {
      expect(
        tax
            // invalid-fixture: value is deliberately out of domain — circle rejects an out-of-range places value
            .validateFigure(Figure(move: 'circle', params: {'places': 0}))
            .any((i) => i.code == 'invalid_param_value'),
        isTrue,
      );
    });

    test('star grip is restricted to its choice domain', () {
      expect(
        tax
            // invalid-fixture: value is deliberately out of domain — star grip is restricted to its choice domain
            .validateFigure(Figure(move: 'star', params: {'grip': 'deathgrip'}))
            .any((i) => i.code == 'invalid_param_value'),
        isTrue,
      );
    });
  });

  group('dialect round-trip unaffected by places moves', () {
    test(
      'circle renders identically under a role dialect (no role tokens)',
      () {
        expect(
          renderer.render(Figure(move: 'circle'), Dialect.larksRobins),
          'circle left 3 places',
        );
      },
    );
  });

  group(
    'dialect substitution applies uniformly to singleFile path (issue #749)',
    () {
      // A dialect that renames 'promenade' must apply on BOTH the ordinary and
      // the singleFile branch — if the singleFile branch returns a hardcoded
      // string before reaching _renderMoveName, the substitution is silently
      // dropped. These tests fail against c68bd58e (hardcoded 'single file
      // promenade') and pass once the branch routes through _renderMoveName.
      final d = Dialect(name: 'Test', moves: const {'promenade': 'walkabout'});

      test('singleFile: true applies Dialect.moves override on move name', () {
        final f = testFigure(move: 'promenade', params: {'singleFile': true});
        // `who` is dropped; `where` always present (v27 ruling).
        expect(renderer.render(f, d), 'single file walkabout across');
      });

      test('singleFile: false applies Dialect.moves override on move name', () {
        final f = testFigure(move: 'promenade', params: {'singleFile': false});
        expect(renderer.render(f, d), 'partner walkabout');
      });

      test(
        'singleFile: true with explicit non-default who — who is DROPPED (v27)',
        () {
          // Since v27, `who` is always dropped in the singleFile display path
          // (importer artefact; not surfaced even for non-default values).
          final f = testFigure(
            move: 'promenade',
            params: {'singleFile': true, 'who': 'neighbors'},
          );
          expect(renderer.render(f, d), 'single file walkabout across');
        },
      );

      test('singleFile: true with default who (partners) — who dropped', () {
        final f = testFigure(
          move: 'promenade',
          params: {'singleFile': true, 'who': 'partners'},
        );
        expect(renderer.render(f, d), 'single file walkabout across');
      });
    },
  );
}
