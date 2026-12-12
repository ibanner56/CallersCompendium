import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';
import '../figures_support.dart';

/// Coverage for the CallersBox/TCB figure-recognition enrichment (issue #553):
/// the additive Gap-1 recognizers (roll away, cross trails, figure eight, form
/// long wave, trade→pass_by), the resolved-to-existing mappings (lead down/up →
/// down/up the hall `moving`, circulate → box_circulate), and the Gap-2 dialect
/// fixes (weave-the-line `with <dancer>`, relationship N-suffix, `(A-B)` beat
/// ranges). Every case runs through the real `tcbFigureFrontEnd` and asserts the
/// exact structured move + params, plus the conservative custom fallbacks that
/// guard against over-claiming.
Figure? _parse(String rawText, {int beats = 0}) =>
    parseFigureLine(rawText, beats: beats, frontEnd: tcbFigureFrontEnd);

List<Figure> _parseAll(String rawText, {int beats = 0}) =>
    parseFigureLines(rawText, beats: beats, frontEnd: tcbFigureFrontEnd);

void main() {
  group('roll away', () {
    test('TCB "Neighbor roll away" assigns role and relationship', () {
      final f = _parse('Neighbor roll away (W roll R, M side-step L)');
      expect(f!.move, 'roll_away');
      expect(f.params['who'], 'role1s');
      expect(f.params['whom'], 'neighbors');
      expect(f.note, 'role2s roll right, role1s side-step left');
      // The annotation states the roller, so it is not assumed.
      expect(f.assumedSubject, isFalse);
    });

    test('"Partner roll away (across)" → whom=partners, dir dropped', () {
      // A relationship before "roll away" is whom the roll away is with
      // (#1975); the roller is the taxonomy default, assumed.
      final f = _parse('Partner roll away (across)');
      expect(f!.move, 'roll_away');
      expect(f.params['whom'], 'partners');
      expect(f.params.containsKey('who'), isFalse);
      expect(f.assumedSubject, isTrue);
    });

    test('ambiguous per-role annotations keep generic roll-away params', () {
      final noRoll = _parse('Neighbor roll away (W side-step R, M walk L)');
      final twoRolls = _parse('Neighbor roll away (W roll R, M roll L)');
      final unsupported = _parse(
        'Neighbor roll away (W spin R, M side-step L)',
      );

      for (final f in [noRoll, twoRolls, unsupported]) {
        expect(f!.move, 'roll_away');
        expect(f.params['whom'], 'neighbors');
        expect(f.params.containsKey('who'), isFalse);
        expect(f.assumedSubject, isTrue);
      }
    });

    test('canonical "role1s roll away neighbors with a half sashay along"', () {
      final f = _parse('role1s roll away neighbors with a half sashay along');
      expect(f!.move, 'roll_away');
      expect(f.params['who'], 'role1s');
      expect(f.params['whom'], 'neighbors');
      expect(f.params['halfSashay'], true);
    });

    test('bare "roll away" defaults who and flags assumedSubject', () {
      final f = _parse('roll away');
      expect(f!.move, 'roll_away');
      expect(f.assumedSubject, isTrue);
    });
  });

  group('trade → pass_by', () {
    test('"Men trade" → pass_by who=role1s (default right shoulder)', () {
      final f = _parse('Men trade');
      expect(f!.move, 'pass_by');
      expect(f.params['who'], 'role1s');
    });

    test('"Women trade" → pass_by who=role2s', () {
      expect(_parse('Women trade')!.params['who'], 'role2s');
    });

    test('"Neighbor trade left shoulder" → shoulder=left', () {
      final f = _parse('Neighbor trade left shoulder');
      expect(f!.move, 'pass_by');
      expect(f.params['who'], 'neighbors');
      expect(f.params['shoulder'], 'left');
    });

    test('"trade by" → pass_by (issue #945: the owner ruled this is the '
        'MWSD "Trade By" call and should structure; the string "trade by '
        'the" does not occur anywhere in the ~24k-file TCB corpus, so this '
        'exact case was invented rather than sampled — the real corpus '
        'evidence is "Men trade by right" / "Partners trade by left")', () {
      final f = _parse('Partners trade by the left');
      expect(f!.move, 'pass_by');
      expect(f.isCustom, isFalse);
      expect(f.params['who'], 'partners');
      expect(f.params['shoulder'], 'left');
    });

    test(
      '"Men trade by right" → pass_by who=role1s shoulder=right (issue '
      '#945, the high-value corpus case: 674+ occurrences of this shape)',
      () {
        final f = _parse('Men trade by right');
        expect(f!.move, 'pass_by');
        expect(f.params['who'], 'role1s');
        expect(f.params['shoulder'], 'right');
      },
    );

    test('"trade the wave" stays custom', () {
      expect(_parse('Trade the wave')!.isCustom, isTrue);
    });
  });

  group('cross trails', () {
    test(
      '"Cross trail through (PR;NL)" → cross_trails (annotation dropped)',
      () {
        final f = _parse('Cross trail through (PR;NL)');
        expect(f!.move, 'cross_trails');
      },
    );

    test('plural "Cross trails" recognised', () {
      expect(_parse('Cross trails')!.move, 'cross_trails');
    });
  });

  group('figure eight', () {
    test('"Ones figure eight 1/2 up" → who=ones, fraction, where=above', () {
      final f = _parse('Ones figure eight 1/2 up');
      expect(f!.move, 'figure_8');
      expect(f.params['who'], 'ones');
      expect(f.params['fraction'], 'half');
      expect(f.params['where'], 'above');
    });

    test('"Twos figure eight down" → where=below, default fraction', () {
      final f = _parse('Twos figure eight down');
      expect(f!.move, 'figure_8');
      expect(f.params['who'], 'twos');
      expect(f.params['where'], 'below');
    });

    test('"Ones figure 8 1 up" (full) → fraction=full', () {
      expect(_parse('Ones figure 8 1 up')!.params['fraction'], 'full');
    });
  });

  group('form long wave', () {
    test('"Form long waves" → form_long_waves', () {
      expect(_parse('Form long waves')!.move, 'form_long_waves');
    });

    test('"Form a long wave" → form_a_long_wave', () {
      expect(_parse('Form a long wave')!.move, 'form_a_long_wave');
    });

    test('"Form long wave in center" → form_a_long_wave (locator dropped)', () {
      expect(_parse('Form long wave in center')!.move, 'form_a_long_wave');
    });

    test('compound "Star left 1; form long wave" → star + long waves', () {
      // A bare `form long wave` is the side-of-set long waves; only `… in
      // center` is the single wave in the centre (#2331).
      final figs = _parseAll('Star left 1; form long wave');
      expect(figs.map((f) => f.move), ['star', 'form_long_waves']);
      expect(figs.last.params['who'], ParamVocab.unspecified);
    });
  });

  group('lead down/up → hall moving param', () {
    test('"Ones lead down" → down_the_hall who=ones moving=center', () {
      final f = _parse('Ones lead down');
      expect(f!.move, 'down_the_hall');
      expect(f.params['who'], 'ones');
      expect(f.params['moving'], 'center');
    });

    test('"Ones lead up" → up_the_hall moving=center', () {
      final f = _parse('Ones lead up');
      expect(f!.move, 'up_the_hall');
      expect(f.params['moving'], 'center');
    });

    test('"Ones go down outside" → down_the_hall moving=outsides', () {
      final f = _parse('Ones go down outside');
      expect(f!.move, 'down_the_hall');
      expect(f.params['moving'], 'outsides');
    });

    test('plain "Go down the hall" keeps default moving (unset)', () {
      final f = _parse('Go down the hall');
      expect(f!.move, 'down_the_hall');
      expect(f.params.containsKey('moving'), isFalse);
    });
  });

  group('circulate → box_circulate', () {
    test(
      '"Circulate: women cross, men loop right" → box_circulate + params + note',
      () {
        final f = _parse('Circulate: women cross, men loop right');
        expect(f!.move, 'box_circulate');
        expect(f.params['who'], 'role2s');
        expect(f.params['hand'], 'right');
        expect(f.note, 'role2s cross, role1s loop right');
      },
    );

    test(
      '"Circulate: men cross, women loop left" decodes the crossing subject',
      () {
        final f = _parse('Circulate: men cross, women loop left');
        expect(f!.move, 'box_circulate');
        expect(f.params['who'], 'role1s');
        expect(f.params['hand'], 'left');
        expect(f.note, 'role1s cross, role2s loop left');
      },
    );

    test(
      'circulate without a direction leaves hand at the taxonomy default',
      () {
        final f = _parse('Circulate: men cross, women loop');
        expect(f!.move, 'box_circulate');
        expect(f.params['who'], 'role1s');
        expect(f.params.containsKey('hand'), isFalse);
        expect(f.note, 'role1s cross, role2s loop');
      },
    );

    test('circulate with an unknown looping subject stays custom', () {
      final f = _parse('Circulate: women cross, unknown loop right');
      expect(f!.isCustom, isTrue);
      expect(f.params['text'], 'Circulate: role2s cross, unknown loop right');
    });

    test(
      'circulate with an unknown looping subject and no inverse stays custom',
      () {
        final f = _parse('Circulate: partners cross, unknown loop right');
        expect(f!.isCustom, isTrue);
        expect(
          f.params['text'],
          'Circulate: partners cross, unknown loop right',
        );
      },
    );

    test('circulate without the loop action stays custom', () {
      final f = _parse('Circulate: women cross, men right');
      expect(f!.isCustom, isTrue);
      expect(f.params['text'], 'Circulate: role2s cross, role1s right');
    });

    test('circulate with non-inverse subjects stays custom', () {
      final f = _parse('Circulate: women cross, women loop right');
      expect(f!.isCustom, isTrue);
      expect(f.params['text'], 'Circulate: role2s cross, role2s loop right');
    });

    // #2160: a clause-final `[with <dancer>]` / `[around <dancer>]` bracket
    // after the loop clause. The figure keeps who/hand; the note is the
    // bracket's canonical text only. That differs from #2160's suggestion (the
    // raw bracket kept in the note, as before #1218) and from a bracketless
    // line, whose note is the definition; it was chosen while implementing
    // #2160, not decided on the issue.
    const bracketAccepted = <String, String>{
      'Circulate: women cross, men loop right [with N2]': 'with N2',
      'Circulate: women cross, men loop right [with shadow]': 'with shadow',
      'Circulate: women cross, men loop right [around N2]': 'around N2',
    };
    bracketAccepted.forEach((line, note) {
      test('"$line" → box_circulate, note "$note"', () {
        final f = _parse(line);
        expect(f!.move, 'box_circulate');
        expect(f.isCustom, isFalse);
        expect(f.params['who'], 'role2s');
        expect(f.params['hand'], 'right');
        expect(f.note, note);
      });
    });

    test('a bracketed circulate without a loop side leaves hand unset', () {
      final f = _parse('Circulate: men cross, women loop [with N2]');
      expect(f!.move, 'box_circulate');
      expect(f.params['who'], 'role1s');
      expect(f.params.containsKey('hand'), isFalse);
      expect(f.note, 'with N2');
    });

    // The note `with N2` must not read as a leftover or a balance
    // after the circulate, or the fan-out would demote the figure and a
    // re-parse of a stored custom would leave it custom (#2160).
    group('a bracketed circulate through the fan-out', () {
      const line = '(8) Circulate: women cross, men loop right [with N2]';
      void expectBracketedCirculate(Figure f) {
        expect(f.move, 'box_circulate');
        expect(f.params['who'], 'role2s');
        expect(f.params['hand'], 'right');
        expect(f.note, 'with N2');
      }

      test('free-text entry reads it', () {
        expectBracketedCirculate(parseFreeTextFigureEntry(line).single);
      });

      test('a stored import-gap custom of it upgrades, then is stable', () {
        final original = customFigure(
          'Circulate: women cross, men loop right [with N2]',
          beats: 8,
          origin: CustomOrigin.importGap,
        );
        final once = reparseImportGapFigures([original]);
        expect(once.upgradedCount, 1);
        expectBracketedCirculate(once.figures.single);
        expect(reparseImportGapFigures(once.figures).upgradedCount, 0);
      });
    });

    for (final line in const [
      // Unresolvable dancer, or a head other than with/around.
      'Circulate: women cross, men loop right [with phantom]',
      'Circulate: women cross, men loop right [around phantom]',
      'Circulate: women cross, men loop right [beside N2]',
      'Circulate: women cross, men loop right [optional]',
      'Circulate: women cross, men loop right []',
      // More than one bracket, nested/unbalanced, or text after the bracket.
      'Circulate: women cross, men loop right [with N2] trailing',
      'Circulate: women cross, men loop right [with N2] [with N3]',
      'Circulate: women cross, men loop right [[with N2]',
      'Circulate: women cross, men loop right [with N2]]',
      'Circulate: women cross, men loop right [with N2',
      'Circulate: women [with N2] cross, men loop right',
      // The #1218 guards still apply with a bracket present.
      'Circulate: women cross, women loop right [with N2]',
      'Circulate: women cross, men right [with N2]',
      'Circulate: women cross, unknown loop right [with N2]',
      'Circulate: partners cross, unknown loop right [with N2]',
      'Circulate: women cross, men loop right garbage [with N2]',
    ]) {
      test('"$line" stays custom', () {
        expect(_parse(line)!.isCustom, isTrue);
      });
    }

    test('balance ring + circulate folds balance into box_circulate', () {
      // The adapter cross-line merge folds a preceding balance line; here we
      // assert the circulate clause itself structures so the fold has a target.
      expect(
        _parse('Circulate: role2s cross, role1s loop right')!.move,
        'box_circulate',
      );
    });

    test('"box circulate" is NOT claimed by the circulate pre-recognizer', () {
      // Bare "box circulate" (no colon) routes through the normal recognizer.
      expect(_parse('Box circulate')!.move, 'box_circulate');
    });

    test('"Diagonal circulate: ..." declines (head not exactly circulate)', () {
      expect(_parse('Diagonal circulate: men cross')!.isCustom, isTrue);
    });
  });

  group('weave the line "with <dancer>"', () {
    test(
      '"Weave the line with partner (L;R to N2)" → zig_zag who=partners',
      () {
        final f = _parse('Weave the line with partner (L;R to N2)');
        expect(f!.move, 'zig_zag');
        expect(f.params['who'], 'partners');
      },
    );

    test('bare "Weave the line" → zig_zag (default who)', () {
      expect(_parse('Weave the line')!.move, 'zig_zag');
    });
  });

  group('weave the line slide direction (#1415)', () {
    // Taxonomy v41 (#2705): `to N2` is the destination, so the bracket is no
    // longer kept as the note.
    test('"(R;L to N2)" → slide right, destination the next neighbors', () {
      final f = _parse('Weave the line with partner (R;L to N2)');
      expect(f!.move, 'zig_zag');
      expect(f.params['who'], 'partners');
      expect(f.params['slide'], 'right');
      expect(f.params['destination'], 'nextNeighbors');
      expect(f.params.containsKey('places'), isFalse);
      expect(f.note, isNull);
    });

    test('"(L;R to N2)" → slide left (the two spellings differ)', () {
      final f = _parse('Weave the line with partner (L;R to N2)');
      expect(f!.move, 'zig_zag');
      expect(f.params['slide'], 'left');
      expect(f.params['destination'], 'nextNeighbors');
      expect(f.note, isNull);
    });

    test('lowercase and spaced bracket reads the same', () {
      final f = _parse('Weave the line with partner ( r ; l to n2)');
      expect(f!.params['slide'], 'right');
      expect(f.params['destination'], 'nextNeighbors');
    });

    test('a destination that is not a code keeps the bracket as the note', () {
      final f = _parse('Weave the line with partner (R;L to new neighbors)');
      expect(f!.params['slide'], 'right');
      expect(f.params.containsKey('destination'), isFalse);
      expect(f.note, 'R;L to new neighbors');
    });

    test('a bare "(R;L)" sets the slide; all-uppercase shorthand gets no '
        'note', () {
      final f = _parse('Weave the line with partner (R;L)');
      expect(f!.move, 'zig_zag');
      expect(f.params['slide'], 'right');
      expect(f.note, isNull);
    });

    test('a bare lowercase "(r;l)" reads like "(R;L)": slide, no note', () {
      final f = _parse('Weave the line with partner (r;l)');
      expect(f!.params['slide'], 'right');
      expect(f.note, isNull);
    });

    test('the pair is read through the plural entry point too', () {
      final figures = _parseAll(
        'Weave the line with partner (R;L to N2)',
        beats: 6,
      );
      expect(figures, hasLength(1));
      expect(figures.single.params['slide'], 'right');
      expect(figures.single.params['beats'], 6);
    });

    test('a non-mirrored pair "(R;R …)" keeps the default slide', () {
      final f = _parse('Weave the line with partner (R;R to N2)');
      expect(f!.move, 'zig_zag');
      expect(f.params.containsKey('slide'), isFalse);
      expect(f.note, 'R;R to N2');
    });

    // Taxonomy v41 (#2705): a longer mirrored pass list is more places.
    test('a longer mirrored pass list is more places', () {
      final f = _parse('Weave the line with partner (R;L;R)');
      expect(f!.move, 'zig_zag');
      expect(f.params['slide'], 'right');
      expect(f.params['places'], 2);
      expect(f.params.containsKey('destination'), isFalse);
      expect(f.note, isNull);
    });

    test('a glued suffix or a lone side is not a slide', () {
      for (final line in [
        'Weave the line with partner (R;L2)',
        'Weave the line with partner (R)',
      ]) {
        final f = _parse(line);
        expect(f!.move, 'zig_zag', reason: line);
        expect(f.params.containsKey('slide'), isFalse, reason: line);
      }
    });

    test('a pass list longer than five places is not read', () {
      // `zig_zag.places` holds at most 5 (decision 5 on #2705).
      final f = _parse('Weave the line with partner (R;L;R;L;R;L;R)');
      expect(f!.move, 'zig_zag');
      expect(f.params.containsKey('slide'), isFalse);
      expect(f.params.containsKey('places'), isFalse);
      final five = _parse('Weave the line with partner (R;L;R;L;R;L)');
      expect(five!.params['places'], 5);
    });

    // Decision 6 on #2705: a repeated side between legs is one continuous
    // slide. Both lines are verbatim from The Caller's Box (fetched
    // 2026-12-04); a midpoint (`to S1`) is dropped.
    test('Ahead of the Curve (#11624) A2: two places to second shadows', () {
      final f = _parse('Weave the line with neighbor (L;R to S1; R;L to S2)');
      expect(f!.move, 'zig_zag');
      expect(f.params['who'], 'neighbors');
      expect(f.params['places'], 2);
      expect(f.params['slide'], 'left');
      expect(f.params['destination'], 'secondShadows');
      expect(f.note, isNull);
    });

    test("Valerie's Trip to Portland (#517) B2: two places to third "
        'neighbors', () {
      final f = _parse('Weave the line with partner (L;R to N2; R;L to N3)');
      expect(f!.move, 'zig_zag');
      expect(f.params['who'], 'partners');
      expect(f.params['places'], 2);
      expect(f.params['slide'], 'left');
      expect(f.params['destination'], 'thirdNeighbors');
      expect(f.note, isNull);
    });

    test('legs that do not chain decline, as "(R;R …)" does', () {
      final f = _parse('Weave the line with partner (L;R to N2; L;R to N3)');
      expect(f!.move, 'zig_zag');
      expect(f.params.containsKey('slide'), isFalse);
      expect(f.params.containsKey('places'), isFalse);
      expect(f.params.containsKey('destination'), isFalse);
      expect(f.note, 'L;R to N2; L;R to N3');
    });

    test('a leg begun and not finished keeps the first pair, as before', () {
      final f = _parse('Weave the line with partner (R;L to N2; L)');
      expect(f!.params['slide'], 'right');
      expect(f.params.containsKey('places'), isFalse);
      expect(f.params.containsKey('destination'), isFalse);
      expect(f.note, 'R;L to N2; L');
    });

    test('two slide-shaped brackets are ambiguous → default slide', () {
      final f = _parse('Weave the line with partner (R;L) (L;R)');
      expect(f!.params.containsKey('slide'), isFalse);
    });

    test('a bare "Weave the line" keeps the default slide', () {
      expect(_parse('Weave the line')!.params.containsKey('slide'), isFalse);
    });

    test('a bracket on a line that is not a weave is left alone', () {
      final f = _parse('Neighbor swing (R;L to N2)');
      expect(f!.move, 'swing');
      expect(f.params.containsKey('slide'), isFalse);
    });
  });

  group('while → modifier (#1415)', () {
    const b2 =
        'In long lines, go forward and back while N2 neighbor roll away '
        '(W roll L, M side-step R)';

    void expectLongLinesRollAway(Figure f) {
      expect(f.isModifier, isTrue);
      expect(f.params['beats'], 8);
      final sides = f.subFigures;
      expect(sides.map((s) => s.move), ['long_lines', 'roll_away']);
      expect(sides[1].params['whom'], 'nextNeighbors');
      // Beats ride on the container only.
      expect(sides.every((s) => !s.params.containsKey('beats')), isTrue);
    }

    test(
      'dance 6026 B2 → modifier[long_lines, roll_away], container beats',
      () {
        final figures = _parseAll(b2, beats: 8);
        expect(figures, hasLength(1));
        expectLongLinesRollAway(figures.single);
      },
    );

    test('the singular (reparse) fan-out reads the same line', () {
      final f = parseFigureLineFanOut(b2, beats: 8);
      expectLongLinesRollAway(f!);
    });

    test('a stored import-gap custom of the line upgrades, then is stable', () {
      final original = customFigure(
        b2,
        beats: 8,
        origin: CustomOrigin.importGap,
      );
      final once = reparseImportGapFigures([original]);
      expect(once.upgradedCount, 1);
      expectLongLinesRollAway(once.figures.single);
      final twice = reparseImportGapFigures(once.figures);
      expect(twice.upgradedCount, 0);
    });

    test('the plural free-text fan-out reads the same line', () {
      // ContraDB ranks first and reads this line as
      // `meanwhile[long_lines, custom]`; a container with a custom child must
      // not count as a clean parse or it shadows TCB's modifier.
      final figures = parseFigureLinesFanOut(b2, beats: 8);
      expect(figures, hasLength(1));
      expectLongLinesRollAway(figures.single);
    });

    test('slice is also a core', () {
      final f = _parseAll(
        'Slice left while N2 neighbor roll away',
        beats: 8,
      ).single;
      expect(f.isModifier, isTrue);
      expect(f.subFigures.map((s) => s.move), ['slice', 'roll_away']);
    });

    test('a `while` inside a bracket never splits the line', () {
      final f = _parse(
        'In long lines, go forward and back (W go forward while M go back)',
        beats: 8,
      );
      expect(f!.isContainer, isFalse);
    });

    test('a bracketed `while` before the real one is not the boundary', () {
      // A naive split on the first `while` would cut inside the bracket and
      // leave both halves custom; the depth-aware split finds the top-level one.
      final f = _parseAll(
        'In long lines, go forward and back (W forward while M back) while '
        'N2 neighbor roll away',
        beats: 8,
      ).single;
      expect(f.isModifier, isTrue);
      expect(f.subFigures.map((s) => s.move), ['long_lines', 'roll_away']);
    });

    test('a non-modifier pairing stays custom, not a meanwhile', () {
      final figures = _parseAll(
        'Larks swing while robins circle left',
        beats: 8,
      );
      expect(figures, hasLength(1));
      expect(figures.single.isCustom, isTrue);
    });

    test('the reversed order is not classified', () {
      final figures = _parseAll(
        'N2 neighbor roll away while in long lines, go forward and back',
        beats: 8,
      );
      expect(figures.single.isContainer, isFalse);
      expect(figures.single.isCustom, isTrue);
    });

    test('a degenerate `while` (empty side) stays custom', () {
      for (final line in [
        'while N2 neighbor roll away',
        'In long lines, go forward and back while',
      ]) {
        final figures = _parseAll(line, beats: 8);
        expect(figures.single.isCustom, isTrue, reason: line);
      }
    });

    test('a `||` line is still a meanwhile', () {
      final f = _parseAll(
        'In long lines, go forward and back || N2 neighbor roll away',
        beats: 8,
      ).single;
      expect(f.isMeanwhile, isTrue);
    });
  });

  group('relationship N-suffix', () {
    test('"Right and left through with neighbor N2" structures', () {
      final f = _parse('Right and left through with neighbor N2');
      expect(f!.move, 'right_left_through');
    });

    test('a right and left through keeps its neighbour number as a note', () {
      // The N-tag is the only place the line says which neighbours it meets.
      for (final (line, note) in const [
        ('Right and left through with neighbor N2', 'with N2'),
        ('Right and left through with N3', 'with N3'),
        (
          'Same-role right and left through with neighbor N2',
          'same-role; with N2',
        ),
        ('Right and left through with neighbor', null),
        ('Right and left through with partner', null),
        ('Right and left through with partner N2', null),
      ]) {
        expect(_parse(line)!.note, note, reason: line);
      }
    });

    test('a neighbour number before another dancer stays custom', () {
      // "with N2 partner" names no reading this knows; keeping the text beats
      // importing the through and dropping the number.
      for (final line in const [
        'Right and left through with N2 partner',
        'Right and left through with N2 shadow',
      ]) {
        expect(_parse(line)!.move, 'custom', reason: line);
      }
    });

    test('"Ladies chain to neighbor N2" → chain with N-tagged note', () {
      final f = _parse('Ladies chain to neighbor N2');
      expect(f!.move, 'chain');
      expect(f.params['who'], 'role2s');
      expect(f.note, contains('n2'));
    });
  });

  group('diagonal figures → where', () {
    test('"On left diagonal, right and left through with partner"', () {
      final f = _parse('On left diagonal, right and left through with partner');
      expect(f!.move, 'right_left_through');
      expect(f.params['where'], 'leftDiagonal');
    });

    test('"On right diagonal, ladies chain to neighbor N2"', () {
      final f = _parse('On right diagonal, ladies chain to neighbor N2');
      expect(f!.move, 'chain');
      expect(f.params['who'], 'role2s');
      expect(f.params['where'], 'rightDiagonal');
      expect(f.note, contains('n2'));
    });

    test('diagonal hey: "On left diagonal, hey 1/2 (WR;PL)"', () {
      final f = _parse('On left diagonal, hey 1/2 (WR;PL)');
      expect(f!.move, 'hey');
      expect(f.params['where'], 'leftDiagonal');
      expect(f.params['pass1'], 'role2s');
    });

    test('non-diagonal chain keeps default where (no diagonal)', () {
      final f = _parse('Ladies chain to partner');
      expect(f!.move, 'chain');
      expect(f.params.containsKey('where'), isFalse);
    });
  });

  group('same-role right and left through', () {
    test('preserves the same-role variant as a note', () {
      final f = _parse('Same-role right and left through with neighbor');
      expect(f!.move, 'right_left_through');
      expect(f.note, 'same-role');
    });
  });

  group('pass / cross by → pass_by', () {
    test('"Men pass left" → pass_by who=role1s shoulder=left', () {
      final f = _parse('Men pass left');
      expect(f!.move, 'pass_by');
      expect(f.params['who'], 'role1s');
      expect(f.params['shoulder'], 'left');
    });

    test('"Women cross by right" → pass_by who=role2s shoulder=right', () {
      final f = _parse('Women cross by right');
      expect(f!.move, 'pass_by');
      expect(f.params['who'], 'role2s');
      expect(f.params['shoulder'], 'right');
    });

    test('"Partner pass right" → pass_by who=partners', () {
      expect(_parse('Partner pass right')!.params['who'], 'partners');
    });

    test('"pass through across" is NOT claimed as pass_by (no side)', () {
      expect(_parse('Pass through across')!.move, 'pass_through');
    });

    test('"pass the ocean" is NOT claimed as pass_by', () {
      expect(_parse('Pass the ocean')!.move, 'pass_the_ocean');
    });
  });

  group('explicit dancer codes', () {
    test('M1/W2 map to the ones/twos single-dancer identities', () {
      // figure_8 accepts a single-dancer `who`, so "M1 figure eight" exercises
      // the M1 → onesRole1 mapping end to end.
      final f = _parse('M1 figure eight up');
      expect(f!.move, 'figure_8');
      expect(f.params['who'], 'onesRole1');
    });
  });

  group('(A-B) beat range', () {
    test('range prefix parses to inclusive duration and structures', () {
      // "(9-16) Threes swing" → 8 beats; "threes" is not a taxonomy dancer set
      // so this particular line stays custom, but a range-prefixed swing that
      // names a known set structures with the right beats.
      final figs = CallersBoxAdapter().parse(
        RawRecord(
          source: ProvenanceSource.callersbox,
          externalId: 't',
          permission: 'full',
          payload:
              '{"ID":"t","Name":"t","Permission":"full","phrases":'
              '[{"name":"A1","figures":["(1-8) Neighbor swing","(9-16) Partner swing"]}]}',
        ),
      );
      final swings = figuresOf(
        figs.dance,
      ).where((f) => f.move == 'swing').toList();
      expect(swings, hasLength(2));
      expect(swings[0].params['beats'], 8);
      expect(swings[1].params['beats'], 8);
    });
  });

  group('hall + turn as couples fold', () {
    Dance importA2(List<String> figures) => CallersBoxAdapter()
        .parse(
          RawRecord(
            source: ProvenanceSource.callersbox,
            externalId: 't',
            permission: 'full',
            payload:
                '{"ID":"t","Name":"t","Permission":"full","phrases":'
                '[{"name":"A2","figures":${_json(figures)}}]}',
          ),
        )
        .dance;

    test('down hall / turn as couples / up hall / bend folds enders', () {
      final d = importA2([
        '(6) In a line of four, go down the hall',
        '(2) Neighbor turn as couples',
        '(6) Go up the hall',
        '(2) Bend the line',
      ]);
      expect(figuresOf(d).map((f) => f.move), ['down_the_hall', 'up_the_hall']);
      expect(figuresOf(d)[0].params['ender'], 'turnCouple');
      expect(figuresOf(d)[0].params['beats'], 8); // 6 + 2 summed
      expect(figuresOf(d)[1].params['ender'], 'bendTheLine');
    });

    test('standalone turn as couples structures without a hall', () {
      final d = importA2(['(8) Neighbor turn as couples']);
      expect(figuresOf(d).single.move, 'turn_as_couples');
      expect(figuresOf(d).single.params['who'], 'neighbors');
    });
  });
}

String _json(List<String> lines) =>
    '[${lines.map((l) => '"${l.replaceAll(r'\', r'\\').replaceAll('"', r'\"')}"').join(',')}]';
