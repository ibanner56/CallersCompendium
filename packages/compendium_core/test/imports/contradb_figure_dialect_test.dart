import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

/// Tests for the ContraDB-HTML figure front-end
/// (`contradb_figure_dialect.dart`, [contraDbHtmlFigureFrontEnd]): the
/// reverse-parsers that map ContraDB's rendered figure prose back to structured
/// taxonomy figures and split off a verbatim note tail.
///
/// Inputs are the actual strings ContraDB renders (default dialect →
/// `gentlespoons`/`ladles`, unicode fractions, `&`); the default
/// [scrubFigureText] runs first (roles → `role1s`/`role2s`), exactly as the live
/// adapter drives it.
Figure _parse(String text) {
  final f = parseFigureLine(text, frontEnd: contraDbHtmlFigureFrontEnd);
  expect(f, isNotNull, reason: 'parse of "$text" returned null');
  return f!;
}

void main() {
  group('contraDbHtmlFigureFrontEnd — structured recognition', () {
    test('plain swing', () {
      final f = _parse('neighbors swing');
      expect(f.isCustom, isFalse);
      expect(f.move, 'swing');
      expect(f.params['who'], 'neighbors');
      expect(f.note, isNull);
    });

    test('balance & swing → swing with balance prefix', () {
      final f = _parse('partners balance & swing');
      expect(f.move, 'swing');
      expect(f.params['who'], 'partners');
      expect(f.params['prefix'], 'balance');
    });

    test('balance and meltdown are mutually exclusive prefixes', () {
      final f = _parse('partners balance & meltdown swing');
      expect(f.isCustom, isTrue);
    });

    test('meltdown swing → swing with meltdown prefix', () {
      final f = _parse('next neighbors meltdown swing');
      expect(f.isCustom, isFalse);
      expect(f.move, 'swing');
      expect(f.params['who'], 'nextNeighbors');
      expect(f.params['prefix'], 'meltdown');
    });

    test('long swing → 16 beats', () {
      final f = _parse('partners long swing');
      expect(f.move, 'swing');
      expect(f.params['who'], 'partners');
      expect(f.params['beats'], 16);
    });

    test('long lines forward & back → goBack true', () {
      final f = _parse('long lines forward & back');
      expect(f.move, 'long_lines');
      expect(f.params['goBack'], isTrue);
    });

    test('long lines forward → goBack false', () {
      final f = _parse('long lines forward');
      expect(f.move, 'long_lines');
      expect(f.params['goBack'], isFalse);
    });

    test('ladles chain → chain role2s', () {
      final f = _parse('ladles chain');
      expect(f.move, 'chain');
      expect(f.params['who'], 'role2s');
    });

    group('chain hand (#976)', () {
      test('ladles left-hand chain → chain{who:role2s, hand:left}', () {
        // Guards the <side>-hand consumption: reverting it leaves "left-hand"
        // as an unconsumed token and s.eat('chain') fails, so the whole line
        // falls through to custom.
        final f = _parse('ladles left-hand chain');
        expect(f.isCustom, isFalse);
        expect(f.move, 'chain');
        expect(f.params['who'], 'role2s');
        expect(f.params['hand'], 'left');
      });

      test('gentlespoons right-hand chain → chain{who:role1s, hand:right}', () {
        final f = _parse('gentlespoons right-hand chain');
        expect(f.isCustom, isFalse);
        expect(f.move, 'chain');
        expect(f.params['who'], 'role1s');
        expect(f.params['hand'], 'right');
      });

      test('a bare ladles chain populates the role-implied side: right', () {
        // Guards the role-implied population: dropping it would leave
        // `hand` unset (reading as ParamVocab.unspecified at render time)
        // instead of the side the role word already states.
        final f = _parse('ladles chain');
        expect(f.params['hand'], 'right');
      });

      test(
        'a bare gentlespoons chain populates the role-implied side: left',
        () {
          final f = _parse('gentlespoons chain');
          expect(f.params['hand'], 'left');
        },
      );

      test('*-hand chain stays custom (ContraDB wildcard, no precedent '
          'recognizer accepts it)', () {
        // Guards against accepting "*" as a side: no ContraDB recognizer in
        // this dialect handles the wildcard hand today (_leftRight already
        // declines bare "*"), so chain must not be the first exception.
        final f = _parse('ladles *-hand chain');
        expect(f.isCustom, isTrue);
      });
    });

    test('circle left 3 places', () {
      final f = _parse('circle left 3 places');
      expect(f.move, 'circle');
      expect(f.params['direction'], 'left');
      expect(f.params['places'], 3);
      expect(f.params.containsKey('singleFile'), isFalse);
    });

    // Issue #634 — real render: Travels with Rick and Kim #455, A2 (8 beats).
    // ContraDB's own free text (auto-linked keywords on the live page: the
    // dance's "hook" field literally reads "promenade single file around the
    // circle") — a single-file circulation, not the `promenade` move. No
    // direction is stated, so `turn` takes the taxonomy default (`left`).
    test(
      'promenade single file around the circle N places → circle singleFile',
      () {
        final f = _parse('promenade single file around the circle 3 places');
        expect(f.isCustom, isFalse);
        expect(f.move, 'circle');
        expect(f.params['direction'], 'left');
        expect(f.params['places'], 3);
        expect(f.params['singleFile'], isTrue);
        expect(f.note, isNull);
      },
    );

    test('promenade single file around the ring (synonym, no places)', () {
      final f = _parse('promenade single file around the ring');
      expect(f.move, 'circle');
      expect(f.params['direction'], 'left');
      expect(f.params['singleFile'], isTrue);
      expect(f.params.containsKey('places'), isFalse);
    });

    test('slide left along set (the canonical-core gap)', () {
      final f = _parse('slide left along set');
      expect(f.isCustom, isFalse);
      expect(f.move, 'slide_along_set');
      expect(f.params['slide'], 'left');
    });

    test('bare balance → everyone', () {
      final f = _parse('balance');
      expect(f.move, 'balance');
      expect(f.params['who'], 'everyone');
    });

    test('subject balance → that subject', () {
      final f = _parse('neighbors balance');
      expect(f.move, 'balance');
      expect(f.params['who'], 'neighbors');
    });

    test('balance the ring is its own move', () {
      final f = _parse('balance the ring');
      expect(f.move, 'balance_the_ring');
    });

    test('do si do (shoulder not rendered)', () {
      final f = _parse('neighbors do si do');
      expect(f.move, 'do_si_do');
      expect(f.params['who'], 'neighbors');
    });

    test('do si do with rotation', () {
      final f = _parse('neighbors do si do 1½');
      expect(f.move, 'do_si_do');
      expect(f.params['travel'], 1.5);
    });

    test('compact seesaw resolves to the alias', () {
      final f = _parse('neighbors seesaw');
      expect(f.isCustom, isFalse);
      expect(f.move, 'see_saw');
      expect(f.params['who'], 'neighbors');
    });

    group('allemande (generic renderer: who allemande hand rotation)', () {
      test('gentlespoons allemande left once', () {
        final f = _parse('gentlespoons allemande left once');
        expect(f.move, 'allemande');
        expect(f.params['who'], 'role1s');
        expect(f.params['hand'], 'left');
        expect(f.params['travel'], 1.0);
      });

      test('next neighbors allemande right ¾', () {
        final f = _parse('next neighbors allemande right ¾');
        expect(f.move, 'allemande');
        expect(f.params['who'], 'nextNeighbors');
        expect(f.params['hand'], 'right');
        expect(f.params['travel'], 0.75);
      });
    });
  });

  group('contraDbHtmlFigureFrontEnd — batch 2 moves', () {
    test('form long waves keeps the face-in subject', () {
      final f = _parse(
        'form long waves - ladles face in, gentlespoons face out',
      );
      expect(f.move, 'form_long_waves');
      expect(f.params['who'], 'role2s');
    });

    test('balance petronella → balance true', () {
      final f = _parse('balance petronella');
      expect(f.move, 'petronella');
      expect(f.params['balance'], isTrue);
    });

    test('bare petronella → balance false', () {
      final f = _parse('petronella');
      expect(f.move, 'petronella');
      expect(f.params['balance'], isFalse);
    });

    test('right left through', () {
      final f = _parse('right left through');
      expect(f.move, 'right_left_through');
    });

    test('star right 4 places', () {
      final f = _parse('star right 4 places');
      expect(f.move, 'star');
      expect(f.params['hand'], 'right');
      expect(f.params['places'], 4);
    });

    test('promenade across', () {
      final f = _parse('partners promenade across');
      expect(f.move, 'promenade');
      expect(f.params['who'], 'partners');
      expect(f.params['where'], 'across');
      expect(f.params.containsKey('singleFile'), isFalse);
    });

    group('promenade rotation wording', () {
      // ContraDB's upstream `promenadeWords` (app/javascript/libfigure/
      // figure.js @ 13f38a5) renders the rotation qualifier as a trailing
      // `on the left` (spin) or `on the right` (only when `dir === "along"`),
      // and SILENCES the default `across` set-direction — so `across` is never
      // emitted as a word. The rotation forms ContraDB actually renders are
      // therefore `promenade on the left`, `promenade along on the left`, and
      // `promenade along on the right`. Left → clockwise, right →
      // counterclockwise is the maintainer's cross-vocabulary mapping.
      test('on the left maps to clockwise (default across silenced)', () {
        final f = _parse('partners promenade on the left');
        expect(f.params.containsKey('where'), isFalse);
        expect(f.params['direction'], 'clockwise');
        expect(f.note, isNull);
      });

      test('along on the left maps to clockwise', () {
        final f = _parse('partners promenade along on the left');
        expect(f.params['where'], 'along');
        expect(f.params['direction'], 'clockwise');
        expect(f.note, isNull);
      });

      test('along on the right maps to counterclockwise', () {
        final f = _parse('partners promenade along on the right');
        expect(f.params['where'], 'along');
        expect(f.params['direction'], 'counterclockwise');
        expect(f.note, isNull);
      });

      test('bare promenade leaves turn unset (renders the default)', () {
        final f = _parse('partners promenade');
        expect(f.move, 'promenade');
        expect(f.params.containsKey('direction'), isFalse);
        expect(f.note, isNull);
      });
    });

    // Issue #634 / #749 — real render: Strange New Worlds #3107, A2 (8 beats).
    // No dancer subject precedes "single file" — a true single-file promenade
    // travels the whole major set. Since taxonomy v27 (#749 Part A), a bare
    // `along` direction token immediately after `promenade` is consumed into
    // `dir:'along'`. Since taxonomy v29 (#921), the destination tail is
    // structured: "major set to new neightbors" → destination:nextNeighbors.
    test(
      'single file promenade along → promenade singleFile, dir:along, destination:nextNeighbors',
      () {
        final f = _parse(
          'single file promenade along major set to new neightbors',
        );
        expect(f.isCustom, isFalse);
        expect(f.move, 'promenade');
        expect(f.params['who'], 'everyone');
        expect(f.params['singleFile'], isTrue);
        // `along` is captured as `dir` (v27 Part A change).
        expect(f.params['where'], 'along');
        // Destination tail now structured (v29 #921).
        expect(f.params['destination'], 'nextNeighbors');
        expect(f.note, isNull);
      },
    );

    test(
      'single file promenade along to new neighbors — destination:nextNeighbors',
      () {
        final f = _parse('single file promenade along to new neighbors');
        expect(f.params['singleFile'], isTrue);
        expect(f.params['where'], 'along');
        expect(f.params['destination'], 'nextNeighbors');
        expect(f.note, isNull);
      },
    );

    test(
      'single file promenade along to new neighbors at home — destination:nextNeighbors, at home consumed',
      () {
        final f = _parse(
          'single file promenade along to new neighbors at home',
        );
        expect(f.params['destination'], 'nextNeighbors');
        expect(f.note, isNull);
      },
    );

    test(
      'single file promenade along to the same neighbors — destination:neighbors',
      () {
        final f = _parse('single file promenade along to the same neighbors');
        expect(f.params['destination'], 'neighbors');
        expect(f.note, isNull);
      },
    );

    test(
      'single file promenade along to neighbors — destination:neighbors',
      () {
        final f = _parse('single file promenade along to neighbors');
        expect(f.params['destination'], 'neighbors');
        expect(f.note, isNull);
      },
    );

    test('single file promenade — no destination param when no tail', () {
      final f = _parse('single file promenade along');
      expect(f.params.containsKey('destination'), isFalse);
      expect(f.note, isNull);
    });

    test('single file promenade — unrecognised tail stays as note', () {
      final f = _parse('single file promenade along some other text');
      expect(f.params.containsKey('destination'), isFalse);
      expect(f.note, 'some other text');
    });

    test('single file promenade (no dir token) — no dir param stored', () {
      final f = _parse('single file promenade');
      expect(f.isCustom, isFalse);
      expect(f.move, 'promenade');
      expect(f.params['singleFile'], isTrue);
      expect(f.params.containsKey('where'), isFalse);
      expect(f.note, isNull);
    });

    test('single file promenade across — dir:across captured', () {
      final f = _parse('single file promenade across');
      expect(f.params['singleFile'], isTrue);
      expect(f.params['where'], 'across');
    });

    test('box the gnat', () {
      final f = _parse('partners box the gnat');
      expect(f.move, 'box_the_gnat');
      expect(f.params['who'], 'partners');
    });

    test('California twirl', () {
      final f = _parse('partners California twirl');
      expect(f.move, 'california_twirl');
      expect(f.params['who'], 'partners');
    });

    test('butterfly whirl (no subject)', () {
      final f = _parse('butterfly whirl');
      expect(f.move, 'butterfly_whirl');
    });

    test('stand still', () {
      final f = _parse('stand still');
      expect(f.move, 'stand_still');
    });

    test('gyre → shoulder_round (ContraDB term the scrub leaves intact)', () {
      final f = _parse('neighbors gyre once');
      expect(f.isCustom, isFalse);
      expect(f.move, 'shoulder_round');
      expect(f.params['who'], 'neighbors');
      expect(f.params['travel'], 1.0);
    });

    test('gyre left shoulders', () {
      final f = _parse('neighbors gyre left shoulders 1½');
      expect(f.move, 'shoulder_round');
      expect(f.params['shoulder'], 'left');
      expect(f.params['travel'], 1.5);
    });

    test('arch & dive', () {
      final f = _parse('ones arch twos dive');
      expect(f.move, 'arch_and_dive');
      expect(f.params['who'], 'ones');
    });

    test('give & take', () {
      final f = _parse('gentlespoons give & take ladles');
      expect(f.move, 'give_and_take');
      expect(f.params['who'], 'role1s');
      expect(f.params['give'], isTrue);
      expect(f.params['whom'], 'role2s');
    });

    // Issue #634 — real renders: The Erik Effect #570 (2 beats) and Green
    // Lake Twirl #548 (4 beats), both "<who> take neighbors" with no "give &"
    // prefix at all. The take-only form requires `whom` to resolve to a known
    // subject (unlike the looser `give=true` branch above).
    test('take-only (ladles take neighbors) → give_and_take give=false', () {
      final f = _parse('ladles take neighbors');
      expect(f.isCustom, isFalse);
      expect(f.move, 'give_and_take');
      expect(f.params['who'], 'role2s');
      expect(f.params['give'], isFalse);
      expect(f.params['whom'], 'neighbors');
      expect(f.note, isNull);
    });

    test('take-only (gentlespoons take neighbors)', () {
      final f = _parse('gentlespoons take neighbors');
      expect(f.move, 'give_and_take');
      expect(f.params['who'], 'role1s');
      expect(f.params['give'], isFalse);
      expect(f.params['whom'], 'neighbors');
    });

    test('bare "<who> take" with no resolvable whom → falls to custom', () {
      final f = _parse('ladles take hands');
      expect(f.isCustom, isTrue);
    });

    test('roll away', () {
      final f = _parse('gentlespoons roll away ladles');
      expect(f.move, 'roll_away');
      expect(f.params['who'], 'role1s');
      expect(f.params['whom'], 'role2s');
    });

    test('turn alone → everyone', () {
      final f = _parse('turn alone');
      expect(f.move, 'turn_alone');
      expect(f.params['who'], 'everyone');
    });

    test('pass by right shoulders', () {
      final f = _parse('neighbors pass by right shoulders');
      expect(f.move, 'pass_by');
      expect(f.params['who'], 'neighbors');
      expect(f.params['shoulder'], 'right');
    });

    test('mad robin (move name protected from robin→role2 scrub)', () {
      final f = _parse('mad robin, gentlespoons in front');
      expect(f.isCustom, isFalse);
      expect(f.move, 'mad_robin');
      expect(f.params['who'], 'role1s');
    });

    test('pass through across', () {
      final f = _parse('pass through across');
      expect(f.move, 'pass_through');
      expect(f.params['where'], 'across');
    });

    test('pull by dancers', () {
      final f = _parse('neighbors pull by right');
      expect(f.move, 'pull_by');
      expect(f.params['who'], 'neighbors');
      expect(f.params['hand'], 'right');
    });

    test('pull by direction', () {
      final f = _parse('pull by right along');
      expect(f.move, 'pull_by');
      expect(f.params['hand'], 'right');
      expect(f.params['where'], 'along');
    });

    test('gate', () {
      final f = _parse('ones gate neighbors to face up the set');
      expect(f.move, 'gate');
      expect(f.params['who'], 'ones');
      expect(f.params['whom'], 'neighbors');
      expect(f.params['endFacing'], 'up');
    });

    test('contra corners', () {
      final f = _parse('ones contra corners');
      expect(f.move, 'contra_corners');
      expect(f.params['who'], 'ones');
    });

    test("Rory O'More", () {
      final f = _parse("balance rory o'more right");
      expect(f.move, 'rory_o_more');
      expect(f.params['balance'], isTrue);
      expect(f.params['slide'], 'right');
    });

    // Taxonomy v26 (#843): ContraDB star promenades DELIBERATELY fall to the
    // custom fallback. ContraDB's `who`+`hand` name, as a pair, the dancers
    // with a hand in the CENTER, while our `who` now names the dancer you PICK
    // UP on the side (owner ruling, 2026-08-06). The pick-up relationship is
    // not recoverable from the center role, so structuring the line would
    // assert the wrong dancers. Owner-accepted structure regression.
    //
    // Falsification target: re-register `_starPromenade` in
    // `contraDbHtmlFigureFrontEnd` and this test goes red.
    test('star promenade falls to custom (v26 — the hand names the center)', () {
      final f = _parse('star promenade left ½');
      expect(f.isCustom, isTrue);
      // Nothing is LOST by declining: the custom fallback keeps ContraDB's own
      // wording verbatim, hand included.
      expect(f.params['text'], contains('star promenade left'));
    });

    test('allemande orbit combined line -> meanwhile[allemande, orbit] '
        '(issue #295: fused allemande_orbit retired)', () {
      final f = parseContraDbFigureLine(
        'gentlespoons allemande left 1½ around while the ladles orbit clockwise ½ around',
        beats: 8,
      );
      expect(f, isNotNull);
      expect(f!.isMeanwhile, isTrue);
      final sides = f.subFigures;
      expect(sides.map((s) => s.move), ['allemande', 'orbit']);
      expect(sides[0].params['who'], 'role1s');
      expect(sides[0].params['hand'], 'left');
      expect(sides[0].params['travel'], 1.5);
      expect(sides[1].params['who'], 'role2s');
      expect(sides[1].params['direction'], 'clockwise');
      expect(sides[1].params['travel'], 0.5);
    });

    test('zig zag', () {
      final f = _parse('partners zig left zag right');
      expect(f.move, 'zig_zag');
      expect(f.params['slide'], 'left');
      expect(f.params.containsKey('places'), isFalse);
      expect(f.params.containsKey('destination'), isFalse);
    });

    // Taxonomy v41 (#2705).
    test('zig zag: further alternating words are more places', () {
      final f = _parse('partners zig left zag right zig left');
      expect(f.params['slide'], 'left');
      expect(f.params['places'], 2);
      expect(f.note, isNull);
      // Caller's Companion's bare sides (#1975).
      final cc = _parse('Zig L, Zag R, Zig L');
      expect(cc.params['places'], 2);
      expect(cc.note, isNull);
    });

    test('zig zag: a trailing "to <dancers>" is the destination', () {
      final f = _parse('Zig Left, Zag R to new Neighbors');
      expect(f.params['slide'], 'left');
      expect(f.params['destination'], 'nextNeighbors');
      expect(f.note, isNull);
    });

    test('zig zag: a word that breaks the alternation stays in the note', () {
      final f = _parse('partners zig left zag right zig right');
      expect(f.params.containsKey('places'), isFalse);
      expect(f.note, 'zig right');
    });

    test('zig zag: a run longer than five places is one place and a note', () {
      final f = _parse(
        'partners zig left zag right zig left zag right zig left zag right '
        'zig left',
      );
      expect(f.params.containsKey('places'), isFalse);
      expect(f.note, 'zig left zag right zig left zag right zig left');
    });

    test('box circulate', () {
      final f = _parse(
        'box circulate - gentlespoons cross while ladles loop right',
      );
      expect(f.move, 'box_circulate');
      expect(f.params['who'], 'role1s');
      expect(f.params['hand'], 'right');
    });

    // issue #752 — bare ContraDB form: <subject> cross while <subject> loop
    test('bare box circulate — larks cross while robins loop (#752)', () {
      final f = _parse('larks cross while robins loop');
      expect(f.move, 'box_circulate');
      expect(f.params['who'], 'role1s');
      expect(f.params.containsKey('hand'), isFalse);
    });

    test(
      'bare box circulate — gentlespoons cross while ladles loop (#752)',
      () {
        final f = _parse('gentlespoons cross while ladles loop');
        expect(f.move, 'box_circulate');
        expect(f.params['who'], 'role1s');
        expect(f.params.containsKey('hand'), isFalse);
      },
    );

    test('bare box circulate — ladles cross while gentlespoons loop right '
        '(#752)', () {
      final f = _parse('ladles cross while gentlespoons loop right');
      expect(f.move, 'box_circulate');
      expect(f.params['who'], 'role2s');
      expect(f.params['hand'], 'right');
    });

    // Equivalence: headed and bare forms must produce identical params. Both
    // forms now support `balance &` via `_eatBalanceAmp`, but the two test
    // inputs here do NOT include that prefix — so the two
    // `containsKey('balance')` assertions below are asserting about the test
    // inputs, not a property of the code. They confirm this test is measuring
    // what it claims (neither form has an unexpected balance on these inputs);
    // the balance path itself is tested by the existing headed-form balance
    // test. The shared-grammar invariant is pinned by the move/who/hand
    // assertions: if _crossWhileLoopParams is ever split back into two sites
    // and one drifts, those will catch it.
    test(
      'headed and bare forms yield identical who/hand (#752 equivalence)',
      () {
        final headed = _parse(
          'box circulate - larks cross while robins loop right',
        );
        final bare = _parse('larks cross while robins loop right');
        expect(bare.move, headed.move);
        expect(bare.params['who'], headed.params['who']);
        expect(bare.params['hand'], headed.params['hand']);
        expect(bare.params.containsKey('balance'), isFalse);
        expect(headed.params.containsKey('balance'), isFalse);
      },
    );

    test('slice', () {
      final f = _parse('slice left');
      expect(f.move, 'slice');
      expect(f.params['slice'], 'left');
    });
  });

  group('contraDbHtmlFigureFrontEnd — complex detail-clause moves', () {
    test('revolving door', () {
      final f = _parse(
        'revolving door - ladles take left hands and drop off partners on other side',
      );
      expect(f.move, 'revolving_door');
      expect(f.params['who'], 'role2s');
      expect(f.params['hand'], 'left');
      expect(f.params['whom'], 'partners');
    });

    test('facing star', () {
      final f = _parse(
        'facing star clockwise 3 places with ones putting their right hands in and backing up',
      );
      expect(f.move, 'facing_star');
      expect(f.params['direction'], 'clockwise');
      expect(f.params['places'], 3);
      expect(f.params['who'], 'ones');
    });

    test('poussette', () {
      final f = _parse('half poussette - ones pull neighbors back then right');
      expect(f.move, 'poussette');
      expect(f.params['fraction'], 'half');
      expect(f.params['who'], 'ones');
      expect(f.params['whom'], 'neighbors');
      // ContraDB writes clockwise as "back then left" (libfigure
      // `poussetteWords`); this test asserted the reverse before #2121.
      expect(f.params['direction'], 'counterclockwise');
      expect(
        _parse(
          'half poussette - ones pull neighbors back then left',
        ).params['direction'],
        'clockwise',
      );
      // A tail keeps the line from the app's display reader, so this reaches
      // ContraDB's own poussette reader.
      final tail = _parse(
        'half poussette - ones pull neighbors back then left (gently)',
      );
      expect(tail.params['direction'], 'clockwise');
      expect(tail.note, '(gently)');
    });

    test('cross trails', () {
      final f = _parse(
        'cross trails - partners across the set right shoulders, neighbors along the set left shoulders',
      );
      expect(f.move, 'cross_trails');
      expect(f.params['who'], 'partners');
      expect(f.params['where'], 'across');
      expect(f.params['shoulder'], 'right');
      expect(f.params['who2'], 'neighbors');
    });

    test('down the hall', () {
      final f = _parse('down the hall forward');
      expect(f.move, 'down_the_hall');
      expect(f.params['moving'], 'all');
      expect(f.params['facing'], 'forward');
      expect(f.params['ender'], 'none');
    });

    test('up the hall', () {
      final f = _parse('up the hall forward');
      expect(f.move, 'up_the_hall');
      expect(f.params['moving'], 'all');
      expect(f.params['ender'], 'none');
    });

    test('issue examples consume same-line hall enders', () {
      final down = _parse('down the hall and turn alone');
      expect(down.params['ender'], 'turnAlone');
      expect(down.note, isNull);

      final up = _parse('up the hall and bend into a ring');
      expect(up.params['ender'], 'circle');
      expect(up.note, isNull);
    });

    test('all supported ContraDB hall enders are structured', () {
      const cases = <String, String>{
        'turn as a couple': 'turnCouple',
        'turn alone': 'turnAlone',
        'bend into a ring': 'circle',
        'form a cozy line': 'cozy',
        'bend into a cloverleaf': 'cloverleaf',
        'thread the needle': 'threadNeedle',
        'right hand high, left hand low': 'rightHandHigh',
        'slide doors': 'slidingDoors',
      };
      for (final entry in cases.entries) {
        final f = _parse('down the hall and ${entry.key}');
        expect(f.params['ender'], entry.value, reason: entry.key);
        expect(f.note, isNull, reason: entry.key);
      }
    });

    test('hall ender leaves a real trailing note intact', () {
      final f = _parse('down the hall and turn alone - do not let go');
      expect(f.params['ender'], 'turnAlone');
      expect(f.note, '- do not let go');
    });

    test('half a right-hand-high ender keeps its words', () {
      for (final raiser in ['', 'role1 ', 'role2 ']) {
        for (final next in ['turn alone', 'bend into a ring']) {
          final words = 'and ${raiser}right hand high, $next';
          final f = _parse('down the hall $words');
          expect(f.params['ender'], 'none', reason: words);
          expect(f.note, words, reason: words);
        }
      }
    });

    test('bend the line remains a ContraDB note', () {
      final f = _parse('down the hall and bend the line');
      expect(f.params['ender'], 'none');
      expect(f.note, 'and bend the line');
    });

    test('figure 8', () {
      final f = _parse('ones figure 8 above');
      expect(f.move, 'figure_8');
      expect(f.params['who'], 'ones');
      expect(f.params['where'], 'above');
    });

    test('square through', () {
      final f = _parse(
        'square through four - partners balance pull by right, then neighbors pull by left',
      );
      expect(f.move, 'square_through');
      expect(f.params['places'], 4);
      expect(f.params['who'], 'partners');
      expect(f.params['balance'], isTrue);
      expect(f.params['hand'], 'right');
      expect(f.params['who2'], 'neighbors');
    });

    test('form a long wave', () {
      final f = _parse(
        'ladles dance in to a long wave in the center - balance the wave',
      );
      expect(f.move, 'form_a_long_wave');
      expect(f.params['who'], 'role2s');
      expect(f.params['in'], isTrue);
      expect(f.params['balance'], isTrue);
    });

    test('dolphin hey (single-dancer whom)', () {
      final f = _parse(
        'dolphin hey - start with ones passing the first ladle by right shoulders',
      );
      expect(f.move, 'dolphin_hey');
      expect(f.params['who'], 'ones');
      expect(f.params['whom'], 'onesRole2');
      expect(f.params['shoulder'], 'right');
    });
  });

  group('contraDbHtmlFigureFrontEnd — ocean wave family', () {
    test(
      'form an ocean wave → form_short_waves (across, center/sides/hands)',
      () {
        final f = _parse(
          'form an ocean wave - ladles by right hands and neighbors by left hands',
        );
        expect(f.move, 'form_short_waves');
        expect(f.params['axis'], 'across');
        expect(f.params['center'], 'role2s');
        expect(f.params['centerHand'], 'right');
        expect(f.params['sides'], 'neighbors');
      },
    );

    test('form an ocean wave & balance → short wave with NO balance param', () {
      // The balance is split into a separate figure by the ADAPTER; the
      // recognizer just consumes `& balance` and never sets the balance param.
      final f = _parse(
        'form an ocean wave & balance - ladles by right hands and neighbors by left hands',
      );
      expect(f.move, 'form_short_waves');
      expect(f.params.containsKey('balance'), isFalse);
    });

    test('pass through to an ocean wave → pass_the_ocean', () {
      final f = _parse(
        'pass through to an ocean wave - ladles by right in the center, neighbors by left on the sides',
      );
      expect(f.move, 'pass_the_ocean');
      expect(f.params['center'], 'role2s');
      expect(f.params['centerHand'], 'right');
      expect(f.params['sides'], 'neighbors');
      expect(f.params.containsKey('balance'), isFalse);
    });

    test('pass through to an ocean wave & balance → balance kept inline', () {
      final f = _parse(
        'pass through to an ocean wave & balance - ladles by right in the center, neighbors by left on the sides',
      );
      expect(f.move, 'pass_the_ocean');
      expect(f.params['balance'], isTrue);
    });
  });

  group('contraDbHtmlFigureFrontEnd — hey', () {
    test('full hey with shoulder/place clause (dances/94 shape)', () {
      final f = _parse(
        'ladles start a full hey - rights in center, lefts on ends',
      );
      expect(f.isCustom, isFalse);
      expect(f.move, 'hey');
      expect(f.params['pass1'], 'role2s');
      expect(f.params['length'], 'full');
      expect(f.params['shoulder'], 'right');
      expect(f.note, isNull);
    });

    test('half hey, left shoulders', () {
      final f = _parse(
        'gentlespoons start a half hey - lefts in center, rights on ends',
      );
      expect(f.move, 'hey');
      expect(f.params['pass1'], 'role1s');
      expect(f.params['length'], 'half');
      expect(f.params['shoulder'], 'left');
    });

    test('full hey maps all four ricochet positions', () {
      final f = _parse(
        'role2s start a full hey - rights in center, lefts on ends - '
        'role2s ricochet first time, role1s ricochet first time, '
        'role2s ricochet second time, role1s ricochet second time',
      );
      expect(f.params['rico1'], isTrue);
      expect(f.params['rico2'], isTrue);
      expect(f.params['rico3'], isTrue);
      expect(f.params['rico4'], isTrue);
      expect(f.note, isNull);
    });

    test('ricochet followed by a comma-prefixed note keeps both', () {
      final f = _parse(
        'role2s start a full hey - rights in center, lefts on ends - '
        'role2s ricochet first time, face across',
      );
      expect(f.params['rico1'], isTrue);
      expect(f.note, ', face across');
    });

    test('malformed ricochet suffix remains verbatim in the note', () {
      const suffix = '- role2s maybe ricochet first time';
      final f = _parse(
        'role2s start a full hey - rights in center, lefts on ends $suffix',
      );
      expect(f.params['rico1'], isNot(true));
      expect(f.note, suffix);
    });

    test('timed half hey ricochet remains verbatim in the note', () {
      const suffix = '- role2s ricochet first time';
      final f = _parse(
        'role2s start a half hey - rights in center, lefts on ends $suffix',
      );
      expect(f.params['rico1'], isNot(true));
      expect(f.note, suffix);
    });

    test('untimed half hey ricochets map both reachable positions', () {
      final f = _parse(
        'role2s start a half hey - rights in center, lefts on ends - '
        'role2s ricochet, role1s ricochet',
      );
      expect(f.params['rico1'], isTrue);
      expect(f.params['rico2'], isTrue);
      expect(f.note, isNull);
    });

    test('out-of-order ricochets remain verbatim in the note', () {
      const suffix = '- role1s ricochet first time, role2s ricochet first time';
      final f = _parse(
        'role2s start a full hey - rights in center, lefts on ends $suffix',
      );
      expect(f.params['rico1'], isNot(true));
      expect(f.note, suffix);
    });

    test(
      'ricochet after an implicit hey length remains verbatim in the note',
      () {
        const suffix = '- role2s ricochet second time';
        final f = _parse(
          'role2s start a hey - rights in center, lefts on ends $suffix',
        );
        expect(f.params['rico3'], isNot(true));
        expect(f.note, suffix);
      },
    );

    test('a hey no pair inverts calls the other dancers others', () {
      // The renderer's own wording for a non-pair hey: no pair inverts
      // `partners`, so the dancers who are not partners are "others".
      final f = _parse(
        'partners start a full hey - rights on ends, lefts in center - '
        'partners ricochet first time, others ricochet second time',
      );
      expect(f.params['pass1'], 'partners');
      expect(f.params['rico1'], isTrue);
      expect(f.params['rico4'], isTrue);
      expect(f.note, isNull);
    });

    test('a ricochet subject that is neither pass remains in the note', () {
      // `pass2` is never displayed, so a pair named only by its ricochet
      // cannot be placed.
      const suffix = '- role1s ricochet first time';
      final f = _parse(
        'partners start a full hey - rights on ends, lefts in center $suffix',
      );
      expect(f.params['rico1'], isNot(true));
      expect(f.params['rico2'], isNot(true));
      expect(f.note, suffix);
    });
  });

  group('contraDbHtmlFigureFrontEnd — note splitting (verbatim tail)', () {
    test('allemande with a trailing note keeps the figure and the note', () {
      final f = _parse('ladles allemande right 1½ - don\'t let go');
      expect(f.move, 'allemande');
      expect(f.params['who'], 'role2s');
      expect(f.params['hand'], 'right');
      expect(f.params['travel'], 1.5);
      expect(f.note, "- don't let go");
    });

    test('allemande note without a dash separator', () {
      final f = _parse('neighbors allemande left ¾ to long wavy lines');
      expect(f.move, 'allemande');
      expect(f.params['travel'], 0.75);
      expect(f.note, 'to long wavy lines');
    });

    test('a fully-consumed template has no note', () {
      final f = _parse('neighbors swing');
      expect(f.note, isNull);
    });
  });

  // Regression coverage for #578. ContraDB's `bal` param renders `balance & `
  // before the move (libfigure `stringParamBalance`), so every balance-prefixed
  // figure arrives with an `&` the recognizer must consume; leaving it behind
  // used to demote an otherwise-matchable figure to custom. Strings here are the
  // ACTUAL renders (the two Rory O'More rows are captured verbatim from the repro
  // dance https://contradb.com/dances/2254).
  group('contraDbHtmlFigureFrontEnd — #578 balance & compounds', () {
    test("balance & Rory O'More right (in long waves) → recognized + note", () {
      final f = _parse("balance &  Rory O'More right (in long waves)");
      expect(f.isCustom, isFalse);
      expect(f.move, 'rory_o_more');
      expect(f.params['balance'], isTrue);
      expect(f.params['slide'], 'right');
      expect(f.note, '(in long waves)');
    });

    test("balance & Rory O'More left (in long waves) → recognized + note", () {
      final f = _parse("balance &  Rory O'More left (in long waves)");
      expect(f.move, 'rory_o_more');
      expect(f.params['balance'], isTrue);
      expect(f.params['slide'], 'left');
      expect(f.note, '(in long waves)');
    });

    test('balance & petronella → petronella with balance', () {
      final f = _parse('balance & petronella');
      expect(f.move, 'petronella');
      expect(f.params['balance'], isTrue);
    });

    test('<who> balance & pull by → pull_by with balance', () {
      final f = _parse('gentlespoons balance & pull by right');
      expect(f.move, 'pull_by');
      expect(f.params['who'], 'role1s');
      expect(f.params['balance'], isTrue);
      expect(f.params['hand'], 'right');
    });

    test('balance & pull by <hand> <dir> → pull_by with balance', () {
      final f = _parse('balance & pull by right across');
      expect(f.move, 'pull_by');
      expect(f.params['balance'], isTrue);
      expect(f.params['hand'], 'right');
      expect(f.params['where'], 'across');
    });

    test('balance & box circulate → box_circulate with balance', () {
      final f = _parse(
        'balance & box circulate - gentlespoons cross while ladles loop right',
      );
      expect(f.move, 'box_circulate');
      expect(f.params['balance'], isTrue);
      expect(f.params['who'], 'role1s');
      expect(f.params['hand'], 'right');
    });

    test('square through with rendered "balance & " on the odd clause', () {
      final f = _parse(
        'square through four - partners balance & pull by right, then neighbors pull by left',
      );
      expect(f.move, 'square_through');
      expect(f.params['balance'], isTrue);
      expect(f.params['who'], 'partners');
      expect(f.params['hand'], 'right');
      expect(f.params['who2'], 'neighbors');
    });

    test('plain balance is unaffected (no trailing &)', () {
      final f = _parse('partners balance');
      expect(f.move, 'balance');
      expect(f.params['who'], 'partners');
      expect(f.note, isNull);
    });
  });

  // #578 parenthetical-note handling. A trailing parenthetical rides through as a
  // verbatim note on the recognized figure; a paren interrupting the template
  // stays custom; malformed/unbalanced parens are handled safely (no crash,
  // bounded parsing — the tokenizer never backtracks).
  group('contraDbHtmlFigureFrontEnd — #578 parenthetical notes', () {
    test('paren note on a matched figure → recognized + note attached', () {
      final f = _parse('neighbors swing (on the left diagonal)');
      expect(f.isCustom, isFalse);
      expect(f.move, 'swing');
      expect(f.params['who'], 'neighbors');
      expect(f.note, '(on the left diagonal)');
    });

    test('mid-phrase paren (not a clean trailing note) stays custom', () {
      final f = _parse('circle (left 3 places) around');
      expect(f.isCustom, isTrue);
    });

    test('unbalanced trailing paren is handled safely (no crash)', () {
      final f = _parse('neighbors swing (unbalanced');
      expect(f.move, 'swing');
      expect(f.params['who'], 'neighbors');
      expect(f.note, '(unbalanced');
    });

    test('nested / unbalanced parens do not crash the recognizer', () {
      final f = _parse('neighbors swing (a (nested note');
      expect(f.move, 'swing');
      expect(f.note, '(a (nested note');
    });
  });

  // #585 recognizer-coverage fix. Strings here are the ACTUAL ContraDB renders
  // captured live from the cited source dances (default dialect → role scrub,
  // `&`, unicode fractions), so the recognizers match the real libfigure output
  // rather than the issue's paraphrases.
  group('contraDbHtmlFigureFrontEnd — #585 recognizer coverage', () {
    test('star with wrist grip → grip param + places (dances/528)', () {
      final f = _parse('star left - wrist grip - 4 places');
      expect(f.isCustom, isFalse);
      expect(f.move, 'star');
      expect(f.params['hand'], 'left');
      expect(f.params['grip'], 'wristGrip');
      expect(f.params['places'], 4);
      expect(f.note, isNull);
    });

    test('star with hands-across grip → grip param + places (dances/2632)', () {
      final f = _parse('star right - hands across - 3 places');
      expect(f.move, 'star');
      expect(f.params['hand'], 'right');
      expect(f.params['grip'], 'handsAcross');
      expect(f.params['places'], 3);
    });

    test(
      'star grip with a trailing qualifier keeps it as a note (dances/1822)',
      () {
        final f = _parse(
          'star right - hands across - 4 places and walk along the set to find the next couple (ladles behind partner)',
        );
        expect(f.move, 'star');
        expect(f.params['grip'], 'handsAcross');
        expect(f.params['places'], 4);
        expect(
          f.note,
          'and walk along the set to find the next couple (role2s behind partner)',
        );
      },
    );

    test('plain star (no grip) still recognises (dances/777)', () {
      final f = _parse('star left 4 places');
      expect(f.move, 'star');
      expect(f.params['hand'], 'left');
      expect(f.params.containsKey('grip'), isFalse);
      expect(f.params['places'], 4);
    });

    test('box the gnat with balance prefix → hand + balance (dances/2950)', () {
      final f = _parse('partners right hand balance &  box the gnat');
      expect(f.isCustom, isFalse);
      expect(f.move, 'box_the_gnat');
      expect(f.params['who'], 'partners');
      expect(f.params['hand'], 'right');
      expect(f.params['balance'], isTrue);
      expect(f.note, isNull);
    });

    test('box the gnat balance prefix, neighbors subject (dances/777)', () {
      final f = _parse('neighbors right hand balance &  box the gnat');
      expect(f.move, 'box_the_gnat');
      expect(f.params['who'], 'neighbors');
      expect(f.params['hand'], 'right');
      expect(f.params['balance'], isTrue);
    });

    test('plain box the gnat is unaffected (no balance prefix)', () {
      final f = _parse('partners box the gnat');
      expect(f.move, 'box_the_gnat');
      expect(f.params['who'], 'partners');
      expect(f.params.containsKey('balance'), isFalse);
      expect(f.params.containsKey('hand'), isFalse);
    });

    test('bare pass through recognises (dances/777, 2632)', () {
      final f = _parse('pass through');
      expect(f.isCustom, isFalse);
      expect(f.move, 'pass_through');
      expect(f.note, isNull);
    });

    test('pass through by the left → note (dances/480)', () {
      final f = _parse('pass through by the left');
      expect(f.move, 'pass_through');
      expect(f.note, 'by the left');
    });

    test('pass through to next neighbors → note (dances/950)', () {
      final f = _parse('pass through to next neighbors');
      expect(f.move, 'pass_through');
      expect(f.note, 'to next neighbors');
    });

    test(
      'pass through to form an ocean wave with shadows → note (dances/2012)',
      () {
        final f = _parse('pass through to form an ocean wave with shadows');
        expect(f.move, 'pass_through');
        expect(f.note, 'to form an ocean wave with shadows');
      },
    );

    test('pass through past partners → note (The Young Adult Rose)', () {
      final f = _parse('pass through past partners');
      expect(f.move, 'pass_through');
      expect(f.note, 'past partners');
    });

    test('pass through across still consumes the direction (regression)', () {
      final f = _parse('pass through across');
      expect(f.move, 'pass_through');
      expect(f.params['where'], 'across');
      expect(f.note, isNull);
    });

    test('left diagonal chain to shadow → dir + note (dances/2238)', () {
      final f = _parse('left diagonal ladles chain to shadow');
      expect(f.isCustom, isFalse);
      expect(f.move, 'chain');
      expect(f.params['who'], 'role2s');
      expect(f.params['where'], 'leftDiagonal');
      expect(f.note, 'to shadow');
    });

    test('plain chain is unaffected (no diagonal)', () {
      final f = _parse('ladles chain');
      expect(f.move, 'chain');
      expect(f.params['who'], 'role2s');
      expect(f.params.containsKey('where'), isFalse);
      expect(f.note, isNull);
    });

    test('prev neighbors subject recognises (dances/777)', () {
      final f = _parse('prev neighbors allemande left once');
      expect(f.isCustom, isFalse);
      expect(f.move, 'allemande');
      expect(f.params['who'], 'prevNeighbors');
      expect(f.params['hand'], 'left');
      expect(f.params['travel'], 1.0);
    });
  });

  group('parseContraDbFigureLine — `while`/`whiles` fan-out into `meanwhile` '
      '(#591/#572)', () {
    test('allemande orbit (dances/1717) resolves to meanwhile[allemande, '
        'orbit] via its dedicated combined handler (issue #295)', () {
      // Exact rendered text from ContraDB dance #1717 "Another Orbit for
      // Liz" (A1, 8 beats). This is the literal allemandeOrbitWords
      // template. The fused `allemande_orbit` move was RETIRED (#295); the
      // combined line is now resolved by `_allemandeOrbitMeanwhile` into a
      // `meanwhile[allemande, orbit]` container — preferred over the generic
      // parse, so it keeps the same first-crack precedence the fused
      // recognizer had, but emits a container instead of one fused figure.
      // The source states both the direction and the orbiting pair, so both
      // sides are built with full fidelity (no derivation).
      final f = parseContraDbFigureLine(
        'ladles allemande left 1½ around while the gentlespoons orbit '
        'clockwise ½ around',
        beats: 8,
      );
      expect(f, isNotNull);
      expect(f!.isMeanwhile, isTrue);
      expect(f.beats, 8);
      final sides = f.subFigures;
      expect(sides.map((s) => s.move), ['allemande', 'orbit']);
      expect(sides[0].params['who'], 'role2s');
      expect(sides[0].params['hand'], 'left');
      expect(sides[0].params['travel'], 1.5);
      expect(sides[1].params['who'], 'role1s');
      expect(sides[1].params['direction'], 'clockwise');
      expect(sides[1].params['travel'], 0.5);
    });

    test('box circulate dual-clause (issue #585, Folklife Frolic A2/B1) '
        'resolves via its dedicated recognizer, NOT a meanwhile fan-out '
        '(precedence regression)', () {
      final f = parseContraDbFigureLine(
        'balance & box circulate - larks cross while robins loop right',
        beats: 8,
      );
      expect(f, isNotNull);
      expect(f!.isMeanwhile, isFalse);
      expect(f.move, 'box_circulate');
      expect(f.params['balance'], isTrue);
      expect(f.params['who'], 'role1s');
      expect(f.params['hand'], 'right');
    });

    // issue #752 — bare form resolves to box_circulate, NOT a meanwhile container
    test('issue #752 — bare "larks cross while robins loop" resolves to '
        'box_circulate, not meanwhile', () {
      final f = parseContraDbFigureLine(
        'larks cross while robins loop',
        beats: 8,
      );
      expect(f, isNotNull);
      expect(f!.isMeanwhile, isFalse);
      expect(f.move, 'box_circulate');
      expect(f.params['who'], 'role1s');
      expect(f.params.containsKey('hand'), isFalse);
      expect(f.beats, 8);
    });

    test('issue #752 — bare "gentlespoons cross while ladles loop" resolves '
        'to box_circulate', () {
      final f = parseContraDbFigureLine(
        'gentlespoons cross while ladles loop',
        beats: 8,
      );
      expect(f, isNotNull);
      expect(f!.isMeanwhile, isFalse);
      expect(f.move, 'box_circulate');
      expect(f.params['who'], 'role1s');
      expect(f.params.containsKey('hand'), isFalse);
    });

    test('issue #752 — bare "ladles cross while gentlespoons loop right" '
        'resolves to box_circulate with hand', () {
      final f = parseContraDbFigureLine(
        'ladles cross while gentlespoons loop right',
        beats: 8,
      );
      expect(f, isNotNull);
      expect(f!.isMeanwhile, isFalse);
      expect(f.move, 'box_circulate');
      expect(f.params['who'], 'role2s');
      expect(f.params['hand'], 'right');
    });

    // Guard test: without a `loop` token the recognizer must decline, so the
    // line falls through to the fan-out. This falsifies the loop guard: if
    // `s.eat('loop')` were removed from _boxCirculateBare, this line would
    // match as box_circulate(who: role1s, note: "- all balance") instead of
    // fanning into meanwhile.
    test('issue #752 guard — "larks cross while robins - all balance" (no '
        '"loop") does NOT resolve to box_circulate (loop guard)', () {
      final f = parseContraDbFigureLine(
        'larks cross while robins - all balance',
        beats: 8,
      );
      expect(f, isNotNull);
      // Must NOT be a structured box_circulate — the `loop` word is absent.
      // The line fans into a meanwhile container (two custom sides) instead.
      expect(f!.isMeanwhile, isTrue);
    });

    // Second-subject null-check: when the token between `cross while` and
    // `loop` is not a dancer set, _crossWhileLoopParams returns null and the
    // line falls through. This tests the guard in isolation; it is untested
    // by the #326 control (which fails before reaching this check because
    // `eatPhrase('cross while')` rejects it).
    test('issue #752 guard — unknown second subject declines (second-subject '
        'null-check)', () {
      // `something` is not in _subjectPhrases → _crossWhileLoopParams
      // returns null → _boxCirculateBare returns null → fan-out fires.
      final f = parseContraDbFigureLine(
        'role1s cross while something loop',
        beats: 8,
      );
      expect(f, isNotNull);
      expect(f!.isMeanwhile, isTrue);
    });

    test('dances/1603 "Eye Of The Tiger" A1 — "whiles" spelling fans into '
        'a meanwhile container (neither side is a ContraDB template)', () {
      // Exact rendered text from ContraDB dance #1603 (A1 cont'd, 8 beats).
      // Confirms the word-boundary splitter recognises "whiles" (a
      // substring of which is "while") as its own connective, not a
      // literal-substring cut mid-word. The first side happens to
      // structure via the generic `_balance` recognizer; the second stays
      // custom (prefer-custom) — the container is still built either way.
      final f = parseContraDbFigureLine(
        'balance Wave-gentlespoons move straight to next wave -- whiles '
        'ladles slide left in center other to meet new neighbor',
        beats: 8,
      );
      expect(f, isNotNull);
      expect(f!.isMeanwhile, isTrue);
      expect(f.params['beats'], 8);
      final sides = f.subFigures;
      expect(sides, hasLength(2));
      expect(sides[0].move, 'balance');
      expect(sides[0].isCustom, isFalse);
      expect(sides[1].isCustom, isTrue);
      expect(
        sides[1].params['text'],
        'role2s slide left in center other to meet new neighbor',
      );
      // Shared beats ride on the container only.
      expect(sides.every((s) => !s.params.containsKey('beats')), isTrue);
    });

    test('dances/326 "Snake in the Garden" A2 — issue #945 defect B: the '
        '"out && in" form of form_a_long_wave now resolves as ONE figure '
        'instead of fanning into a meanwhile container', () {
      // Exact rendered text from ContraDB dance #326 (A2, 8 beats).
      // Post-scrub: gentlespoons → role1s, ladles → role2s. `who` (the role
      // dancing IN, named second, after "while") is role2s; role1s is its
      // invertPair partner, satisfying the role-swap guard.
      final f = parseContraDbFigureLine(
        'gentlespoons dance out while ladles dance in to a long wave in '
        'the center - balance the wave',
        beats: 8,
      );
      expect(f, isNotNull);
      expect(f!.isMeanwhile, isFalse);
      expect(f.move, 'form_a_long_wave');
      expect(f.params['who'], 'role2s');
      expect(f.params['in'], isTrue);
      expect(f.params['out'], isTrue);
      expect(f.params['balance'], isTrue);
      expect(f.params['beats'], 8);
    });

    test('issue #585 (Rock Creek Reel A1) — issue #945 defect B supersedes '
        '#585\'s meanwhile treatment: the "out && in" form now resolves as '
        'ONE structured figure', () {
      // Post-scrub: larks → role1s, robins → role2s. `who` (the role dancing
      // IN, named after "while") is role2s — critically NOT role1s, which
      // would silently swap the roles (the role-swap hazard flagged in the
      // issue #945 handoff).
      final f = parseContraDbFigureLine(
        'larks dance out while robins dance in to a long wave in the '
        'center - balance the wave',
        beats: 8,
      );
      expect(f, isNotNull);
      expect(f!.isMeanwhile, isFalse);
      expect(f.move, 'form_a_long_wave');
      expect(f.params['who'], 'role2s');
      expect(f.params['in'], isTrue);
      expect(f.params['out'], isTrue);
      expect(f.params['balance'], isTrue);
      expect(f.params['beats'], 8);
    });

    test('issue #945 defect B guard — "gentlespoons dance out while '
        'gentlespoons dance in ..." is not an invertPair, so the recognizer '
        'declines and the line still fans into a meanwhile container', () {
      // Falsification (§9, B2): removing the invertPair consistency check
      // would let this over-claim and structure with swapped/wrong roles.
      final f = parseContraDbFigureLine(
        'gentlespoons dance out while gentlespoons dance in to a long wave '
        'in the center - balance the wave',
        beats: 8,
      );
      expect(f, isNotNull);
      expect(f!.isMeanwhile, isTrue);
    });

    test('issue #945 defect B — "out && !in" form: "<X> dance out & '
        'balance" resolves to form_a_long_wave with who = invertPair(X)', () {
      final f = parseContraDbFigureLine('role1s dance out & balance', beats: 4);
      expect(f, isNotNull);
      expect(f!.isMeanwhile, isFalse);
      expect(f.move, 'form_a_long_wave');
      expect(f.params['who'], 'role2s');
      expect(f.params['in'], isFalse);
      expect(f.params['out'], isTrue);
      expect(f.params['balance'], isTrue);
    });

    test('a note that swallowed the connective is treated like custom: the '
        'fan-out still runs (mirrors `_noteSwallowedCompound`)', () {
      // "balance" alone (no stated subject, no "the") greedily captures
      // everything after it as a verbatim note — including a top-level
      // "whiles" the recognizer has no business absorbing. Reusing
      // dances/1603's exact text: without the note-swallow guard this
      // would incorrectly return a structured `balance` figure whose note
      // silently contains the whole second clause.
      final f = parseContraDbFigureLine(
        'balance Wave-gentlespoons move straight to next wave -- whiles '
        'ladles slide left in center other to meet new neighbor',
      );
      expect(f!.isMeanwhile, isTrue);
    });

    test('no top-level `while`/`whiles` → unchanged (today\'s behaviour)', () {
      final f = parseContraDbFigureLine('neighbors swing');
      expect(f, isNotNull);
      expect(f!.isMeanwhile, isFalse);
      expect(f.move, 'swing');
    });

    test('"whilex" is not a whole-word match (word-boundary correctness)', () {
      final f = parseContraDbFigureLine(
        'this word has whilex in it not a connective',
      );
      expect(f, isNotNull);
      expect(f!.isMeanwhile, isFalse);
      expect(f.isCustom, isTrue);
    });

    test('a degenerate leading connective (`while B`, empty first side) '
        'declines to fan out and stays custom', () {
      final f = parseContraDbFigureLine('while robins loop');
      expect(f, isNotNull);
      expect(f!.isMeanwhile, isFalse);
      expect(f.isCustom, isTrue);
    });

    test('a degenerate trailing connective (`A while`, empty second side) '
        'declines to fan out and stays custom', () {
      final f = parseContraDbFigureLine('larks cross while');
      expect(f, isNotNull);
      expect(f!.isMeanwhile, isFalse);
      expect(f.isCustom, isTrue);
    });

    test('a security bound: only the FIRST top-level connective splits, so a '
        'line with many `while`s never produces more than 2 sides', () {
      final f = parseContraDbFigureLine(
        'a while b while c while d while e while f while g',
      );
      expect(f, isNotNull);
      expect(f!.isMeanwhile, isTrue);
      expect(f.subFigures, hasLength(2));
      expect(f.subFigures[0].params['text'], 'a');
      expect(
        f.subFigures[1].params['text'],
        'b while c while d while e while f while g',
      );
    });

    test('empty after scrubbing yields null (front-end-independent)', () {
      expect(parseContraDbFigureLine('   '), isNull);
    });

    group('core + modifier → `modifier`, not `meanwhile` (#1415)', () {
      void expectModifier(String line, List<String> moves) {
        final f = parseContraDbFigureLine(line, beats: 8);
        expect(f, isNotNull, reason: line);
        expect(f!.isModifier, isTrue, reason: line);
        expect(f.isMeanwhile, isFalse, reason: line);
        expect(f.params['beats'], 8, reason: line);
        expect(f.subFigures.map((s) => s.move), moves, reason: line);
        expect(
          f.subFigures.every((s) => !s.params.containsKey('beats')),
          isTrue,
          reason: line,
        );
      }

      // `long lines forward` alone recognizes as a non-custom `long_lines`
      // whose NOTE swallows the tail, so only the note-swallow guard lets these
      // lines reach the fan-out at all.
      test('long lines forward while <who> take <whom> (take-only)', () {
        expectModifier('long lines forward while ladles take neighbors', [
          'long_lines',
          'give_and_take',
        ]);
      });

      test('long lines forward while <who> give & take <whom>', () {
        expectModifier(
          'long lines forward while ladles give & take neighbors',
          ['long_lines', 'give_and_take'],
        );
      });

      test('long lines forward while a roll away', () {
        expectModifier('long lines forward while larks roll away neighbors', [
          'long_lines',
          'roll_away',
        ]);
      });

      test('long lines forward & back while a roll away', () {
        expectModifier(
          'long lines forward & back while larks roll away neighbors',
          ['long_lines', 'roll_away'],
        );
      });

      test('slice while a roll away', () {
        expectModifier('slice left while ladles roll away neighbors', [
          'slice',
          'roll_away',
        ]);
      });

      test('a genuine two-group line still builds a meanwhile', () {
        final f = parseContraDbFigureLine(
          'larks swing while robins circle left',
          beats: 8,
        );
        expect(f!.isMeanwhile, isTrue);
        expect(f.isModifier, isFalse);
      });

      test('the reversed order is not classified', () {
        final f = parseContraDbFigureLine(
          'larks roll away neighbors while long lines forward',
          beats: 8,
        );
        expect(f!.isModifier, isFalse);
      });
    });
  });

  group('issue #945 defect A — ordinal dancer-set tokens (ContraDB\'s '
      'content-conditional `dialectForFigures` remap, verified against the '
      'deployed bundle)', () {
    test('unremapped "neighbors swing" is unaffected', () {
      expect(_parse('neighbors swing').params['who'], 'neighbors');
    });

    test('"1st neighbors swing" (the remap sibling nobody reported) → '
        'who=neighbors', () {
      final f = _parse('1st neighbors swing');
      expect(f.move, 'swing');
      expect(f.params['who'], 'neighbors');
    });

    test('"2nd neighbors swing" → who=nextNeighbors', () {
      expect(_parse('2nd neighbors swing').params['who'], 'nextNeighbors');
    });

    test('"3rd neighbors swing" → who=thirdNeighbors', () {
      expect(_parse('3rd neighbors swing').params['who'], 'thirdNeighbors');
    });

    test('"4th neighbors swing" → who=fourthNeighbors', () {
      expect(_parse('4th neighbors swing').params['who'], 'fourthNeighbors');
    });

    test('"1st shadows swing" → who=shadows', () {
      expect(_parse('1st shadows swing').params['who'], 'shadows');
    });

    test('"2nd shadows swing" → who=secondShadows', () {
      expect(_parse('2nd shadows swing').params['who'], 'secondShadows');
    });

    test('dance 3403 ("334") A1/A2 — real rendered lines that cascade to '
        'custom today all structure once the ordinal tokens are known', () {
      // Verbatim rendered text from contradb.com/dances/3403.
      var f = _parse('1st neighbors balance & pull by right');
      expect(f.isCustom, isFalse);
      expect(f.move, 'pull_by');
      expect(f.params['who'], 'neighbors');

      f = _parse('2nd neighbors pull by left');
      expect(f.isCustom, isFalse);
      expect(f.params['who'], 'nextNeighbors');

      f = _parse('3rd neighbors right hand balance & box the gnat');
      expect(f.isCustom, isFalse);
      expect(f.move, 'box_the_gnat');
      expect(f.params['who'], 'thirdNeighbors');

      f = _parse('1st neighbors swing');
      expect(f.isCustom, isFalse);
      expect(f.params['who'], 'neighbors');
    });
  });

  group('issue #945 defect C — "trade by" structures as pass_by '
      '(ContraDB-dialect note-tail preservation)', () {
    test('"ladles trade by the left shoulder" (no tail) → pass_by', () {
      final f = _parse('ladles trade by the left shoulder');
      expect(f.isCustom, isFalse);
      expect(f.move, 'pass_by');
      expect(f.params['who'], 'role2s');
      expect(f.params['shoulder'], 'left');
      expect(f.note, isNull);
    });

    test('Kettle Drum (dances/3364) B2 — the real line has a trailing tail '
        'after the shoulder phrase; the ContraDB-dialect recognizer '
        'preserves it as a note instead of declining the whole line', () {
      // Verbatim rendered text from contradb.com/dances/3364 (the `<u>`
      // progression marker around "ladles" is stripped before this stage).
      final f = _parse('ladles trade by the left shoulder, catch left hands');
      expect(f.isCustom, isFalse);
      expect(f.move, 'pass_by');
      expect(f.params['who'], 'role2s');
      expect(f.params['shoulder'], 'left');
      expect(f.note, 'catch left hands');
    });

    test('truncating the tail (§9, C3) still passes — demonstrating the '
        'tail hazard is real: a test written against the truncated line '
        'would not have caught it', () {
      expect(_parse('ladles trade by the left shoulder').isCustom, isFalse);
    });
  });
}
