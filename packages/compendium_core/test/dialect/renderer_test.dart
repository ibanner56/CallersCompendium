import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';
import 'package:compendium_core/testing.dart';

void main() {
  group('dancerTerms', () {
    final r = FigureRenderer(contraTaxonomy);

    test('the dialect\'s role terms in both numbers, and the dancer forms', () {
      final terms = r.dancerTerms(Dialect.larksRobins);
      expect(
        terms,
        containsAll([
          'lark',
          'larks',
          'robin',
          'robins',
          'neighbor',
          'neighbors',
          'partner',
          'partners',
          'shadows',
          'first lark',
          // ECD v2: the fifth couple's dancers.
          'fifth lark',
          'fifth robin',
        ]),
      );
      expect(terms, isNot(contains('role1s')));
      expect(terms.every((t) => t == t.toLowerCase() && t.trim() == t), isTrue);
    });

    test('a dialect\'s dancer substitution replaces the plain form', () {
      final dialect = Dialect(
        name: 'Test',
        dancers: const {'neighbors': 'Neighbours'},
      );
      final terms = r.dancerTerms(dialect);
      expect(terms, contains('neighbours'));
    });
  });

  final renderer = FigureRenderer(contraTaxonomy);
  final larks = Dialect.larksRobins;

  group('canonical rendering (golden)', () {
    final cases = <String, Figure>{
      'partners swing': Figure(move: 'swing', params: {'who': 'partners'}),
      'neighbors allemande right 1½': Figure(move: 'allemande'),
      'neighbors allemande left 1½': Figure(
        move: 'allemande',
        params: {'hand': 'left', 'travel': 1.5},
      ),
      'partners dosido once': Figure(
        move: 'do_si_do',
        params: {'who': 'partners'},
      ),
      'balance the ring': Figure(move: 'balance_the_ring'),
      'pass through across': Figure(
        move: 'pass_through',
        params: {'where': 'across'},
      ),
      'role2s chain across': Figure(move: 'chain'),
      // Role tokens stay canonical (no dialect) in canonical rendering.
      'role1s swing': Figure(move: 'swing', params: {'who': 'role1s'}),
    };

    cases.forEach((expected, figure) {
      test('"$expected"', () {
        expect(renderer.renderCanonical(figure), expected);
      });
    });

    test('quarter-turn rotation words', () {
      String r(num t) => renderer.renderCanonical(
        testFigure(move: 'allemande', params: {'travel': t}),
      );
      expect(r(0.5), contains('½'));
      expect(r(0.75), contains('¾'));
      expect(r(2), contains('twice'));
      expect(r(2.5), endsWith('2½'));
    });
  });

  group('aliases render under their own name', () {
    test('seesaw, not dosido', () {
      expect(
        renderer.renderCanonical(Figure(move: 'see_saw')),
        'neighbors seesaw once',
      );
    });

    test('meltdown swing', () {
      expect(
        renderer.renderCanonical(Figure(move: 'meltdown_swing')),
        'partners meltdown swing',
      );
    });
  });

  group('swing prefix modifier', () {
    Figure swing(String prefix) => testFigure(
      move: 'swing',
      params: {'who': 'neighbors', 'prefix': prefix},
    );

    test('none renders no prefix word', () {
      expect(
        renderer.render(swing('none'), Dialect.canonical),
        'neighbor swing',
      );
      expect(
        renderer.renderVerbose(swing('none'), Dialect.canonical),
        'neighbor swing',
      );
    });

    test('balance renders "balance & swing" / verbose "balance and swing"', () {
      expect(
        renderer.render(swing('balance'), Dialect.canonical),
        'neighbor balance & swing',
      );
      expect(
        renderer.renderVerbose(swing('balance'), Dialect.canonical),
        'neighbor balance and swing',
      );
    });

    test('meltdown renders "meltdown swing" (visual and verbose)', () {
      expect(
        renderer.render(swing('meltdown'), Dialect.canonical),
        'neighbor meltdown swing',
      );
      expect(
        renderer.renderVerbose(swing('meltdown'), Dialect.canonical),
        'neighbor meltdown swing',
      );
    });

    test('default swing (prefix omitted → none) is unchanged', () {
      expect(
        renderer.render(
          Figure(move: 'swing', params: {'who': 'partners'}),
          Dialect.canonical,
        ),
        'partner swing',
      );
    });

    test('meltdown_swing alias does not double the prefix word', () {
      // The alias display name already conveys the prefix; the pinned param
      // must not render a second time.
      expect(
        renderer.render(Figure(move: 'meltdown_swing'), Dialect.canonical),
        'partner meltdown swing',
      );
      expect(
        renderer.renderVerbose(
          Figure(move: 'meltdown_swing'),
          Dialect.canonical,
        ),
        'partner meltdown swing',
      );
    });

    test('prefix coexists with dialect role substitution', () {
      expect(
        renderer.render(
          Figure(move: 'swing', params: {'who': 'role1s', 'prefix': 'balance'}),
          larks,
        ),
        'larks balance & swing',
      );
    });
  });

  group('custom figures', () {
    test('render their (dialect-processed) free text', () {
      expect(
        renderer.renderCanonical(
          testFigure(move: customMove, params: {'text': 'weave the ring'}),
        ),
        'weave the ring',
      );
    });

    test('blank custom text falls back to the move name', () {
      expect(renderer.renderCanonical(testFigure(move: customMove)), 'custom');
    });
  });

  group('display rendering applies dialect', () {
    test('role tokens map to dialect terms', () {
      expect(
        renderer.render(
          Figure(move: 'swing', params: {'who': 'role1s'}),
          larks,
        ),
        'larks swing',
      );
      expect(renderer.render(Figure(move: 'chain'), larks), 'robins chain');
    });

    test('non-role dancers are untouched by role dialect', () {
      expect(
        renderer.render(
          Figure(move: 'swing', params: {'who': 'partners'}),
          larks,
        ),
        'partner swing',
      );
    });

    test('move-name substitution with %S injects the shoulder side', () {
      final dialect = larks.copyWith(
        moves: {'shoulder_round': '%S shoulder round'},
      );
      expect(
        renderer.render(
          Figure(
            move: 'shoulder_round',
            params: {'who': 'partners', 'shoulder': 'left'},
          ),
          dialect,
        ),
        'partner left shoulder round once',
      );
    });

    test('canonical dialect renders role tokens as themselves', () {
      expect(
        renderer.render(
          Figure(move: 'swing', params: {'who': 'role2s'}),
          Dialect.canonical,
        ),
        'role2s swing',
      );
    });

    test('a dancer token renders its substitution', () {
      final dialect = larks.copyWith(dancers: {'partners': 'sweethearts'});
      expect(
        renderer.render(
          Figure(move: 'swing', params: {'who': 'partners'}),
          dialect,
        ),
        'sweethearts swing',
      );
    });

    test('dancer substitution does not touch role tokens', () {
      // role1s flows through role-term substitution, not dancer substitution,
      // even when a dancers entry for it is (incorrectly) present.
      final dialect = larks.copyWith(dancers: {'role1s': 'SHOULD_NOT_SHOW'});
      expect(
        renderer.render(
          Figure(move: 'swing', params: {'who': 'role1s'}),
          dialect,
        ),
        'larks swing',
      );
    });

    test('dancer substitution and role substitution coexist', () {
      final dialect = larks.copyWith(dancers: {'neighbors': 'the others'});
      // neighbors -> dancer substitution; chain's role2s -> role term.
      expect(renderer.render(Figure(move: 'chain'), dialect), 'robins chain');
      expect(
        renderer.render(
          Figure(move: 'swing', params: {'who': 'neighbors'}),
          dialect,
        ),
        'the others swing',
      );
    });

    test('an unmapped dancer token falls back to humanized text', () {
      final dialect = larks.copyWith(dancers: {'neighbors': 'the others'});
      expect(
        renderer.render(
          Figure(move: 'swing', params: {'who': 'nextNeighbors'}),
          dialect,
        ),
        'second neighbor swing',
      );
    });
  });

  group('free-text rendering', () {
    // An equal-but-not-identical copy of [larks]: callers build a fresh
    // FigureRenderer/Dialect per call, so the cache must key on value.
    Dialect larksCopy() => Dialect(
      name: larks.name,
      roles: Map.of(larks.roles),
      moves: Map.of(larks.moves),
      dancers: Map.of(larks.dancers),
      moveWordings: Map.of(larks.moveWordings),
      moveWordingBranches: Map.of(larks.moveWordingBranches),
      discouragedTerms: List.of(larks.discouragedTerms),
    );

    test('a second render with the same dialect constructs no Substitutor', () {
      final copy = larksCopy();
      expect(copy, larks);
      expect(identical(copy, larks), isFalse);
      renderer.renderFreeText('role1s lead', larks); // warm
      final before = Substitutor.debugConstructed;
      expect(
        renderer.renderFreeText('the role1s lead', copy),
        'the larks lead',
      );
      expect(Substitutor.debugConstructed, before);
    });

    test('discouraged-term renders construct nothing on a second call', () {
      final copy = larksCopy();
      renderer.renderDiscouragedTerms('gents allemande', larks);
      renderer.renderFreeTextWithCanonicalDiscouragedTerms('gents', larks);
      final before = Substitutor.debugConstructed;
      renderer.renderDiscouragedTerms('gents allemande', copy);
      renderer.renderFreeTextWithCanonicalDiscouragedTerms('gents', copy);
      expect(Substitutor.debugConstructed, before);
    });

    test('substitutes role terms with case preservation', () {
      // Mid-sentence lowercase source token stays lowercase (the shipped
      // default term is lowercase, and case is carried from the source token).
      expect(
        renderer.renderFreeText('the role1s lead', larks),
        'the larks lead',
      );
      // An UPPER-case source token still uppercases the substitution, and a
      // Title-case source token still Title-cases it — the case comes from the
      // matched context, not the stored (lowercase) term. This is what keeps a
      // sentence-initial role term capitalized when the source carries a capital.
      expect(renderer.renderFreeText('ROLE1S first', larks), 'LARKS first');
      expect(renderer.renderFreeText('Role1s lead', larks), 'Larks lead');
    });

    test('leaves unrelated prose untouched', () {
      expect(
        renderer.renderFreeText('swing your neighbor', larks),
        'swing your neighbor',
      );
    });

    test('converts supported discouraged terms only when opted in', () {
      const note = 'Gypsy with the gents and Ravens; gyre next.';
      expect(renderer.renderFreeText(note, larks), note);
      expect(
        renderer.renderFreeTextWithCanonicalDiscouragedTerms(note, larks),
        'Shoulder round with the larks and Robins; shoulder round next.',
      );
      expect(
        renderer.renderFreeTextWithCanonicalDiscouragedTerms(
          'Ladies and women, men and gent.',
          Dialect.canonical,
        ),
        'Role2s and role2s, role1s and role1.',
      );
    });

    test('preserves boundaries, names, and punctuation', () {
      expect(
        renderer.renderFreeTextWithCanonicalDiscouragedTerms(
          'Mad Robin and gypsyism are not replacements; gypsy!',
          larks,
        ),
        'Mad Robin and gypsyism are not replacements; shoulder round!',
      );
    });

    test('does not rewrite underscore-delimited identifiers', () {
      expect(
        renderer.renderFreeTextWithCanonicalDiscouragedTerms(
          'men_name and women_name',
          larks,
        ),
        'men_name and women_name',
      );
    });

    test('does not rewrite a discouraged prefix in a Unicode name', () {
      expect(
        renderer.renderFreeTextWithCanonicalDiscouragedTerms(
          'Menéndez called the dance; Gypsy、next.',
          larks,
        ),
        'Menéndez called the dance; Shoulder round、next.',
      );
      expect(
        renderer.renderFreeTextWithCanonicalDiscouragedTerms(
          'Gypsy𐄀next and Gypsy𠀀next',
          larks,
        ),
        'Shoulder round𐄀next and Gypsy𠀀next',
      );
    });

    test('preserves possessive plural grammar', () {
      expect(
        renderer.renderFreeTextWithCanonicalDiscouragedTerms(
          "men's and women's figures, gents' and ladies' caller notes",
          larks,
        ),
        "larks' and robins' figures, larks' and robins' caller notes",
      );
    });

    test('keeps a dialect\'s own role words that the table lists as '
        'discouraged', () {
      // "Ravens" is this dialect's role1; the table reads "ravens" as role2s,
      // which would turn the author's own word into the other role.
      final ravenDialect = Dialect(
        name: 'Ravens/Robins',
        roles: const {'role1': RoleTerm('raven'), 'role2': RoleTerm('robin')},
      );
      expect(
        renderer.renderFreeTextWithCanonicalDiscouragedTerms(
          "Ravens cross; the ravens' turn, then the raven's.",
          ravenDialect,
        ),
        "Ravens cross; the ravens' turn, then the raven's.",
      );
      expect(
        renderer.renderDiscouragedTerms('Ravens cross', ravenDialect),
        'Ravens cross',
      );
      // Terms the dialect doesn't claim still read by the table.
      expect(
        renderer.renderFreeTextWithCanonicalDiscouragedTerms(
          'gents cross',
          ravenDialect,
        ),
        'ravens cross',
      );
    });

    test('keeps a multi-word claimed role word exactly as typed', () {
      // "lady" is in the table, so "lady birds" is a claimed word here; a
      // mixed-case span such as "Lady Birds" must not come back lowercased.
      final ladyBird = Dialect(
        name: 'Lady Birds/Beetles',
        roles: const {
          'role1': RoleTerm('Lady Bird'),
          'role2': RoleTerm('Beetle'),
        },
      );
      expect(
        renderer.renderFreeTextWithCanonicalDiscouragedTerms(
          'Lady Birds cross; LADY BIRDS wait; lady birds turn.',
          ladyBird,
        ),
        'Lady Birds cross; LADY BIRDS wait; lady birds turn.',
      );
    });

    test('converts custom text before role substitution exactly once', () {
      final ravenDialect = Dialect(
        name: 'Ravens/Robins',
        roles: const {'role1': RoleTerm('raven'), 'role2': RoleTerm('robin')},
      );
      final figure = testFigure(
        move: customMove,
        params: const {'text': 'role1s cross'},
      );

      expect(
        renderer.renderSummaryWithCanonicalDiscouragedTerms(
          figure,
          ravenDialect,
        ),
        'ravens cross',
      );
    });

    test('converts wording overrides through the display summary path', () {
      final figure = testFigure(
        move: 'swing',
      ).copyWith(wordingOverride: 'Gypsy with the gents');

      expect(
        renderer.renderSummaryWithCanonicalDiscouragedTerms(figure, larks),
        'Shoulder round with the larks',
      );

      final ladyDialect = Dialect(
        name: 'Ladies/Robins',
        roles: const {'role1': RoleTerm('lady'), 'role2': RoleTerm('robin')},
      );
      expect(
        renderer.renderSummaryWithCanonicalDiscouragedTerms(
          testFigure(move: 'swing').copyWith(wordingOverride: 'role1s cross'),
          ladyDialect,
        ),
        'ladies cross',
      );
    });
  });

  group('unknown moves', () {
    test('fall back to the raw move id rather than losing data', () {
      expect(
        // invalid-fixture: move is deliberately outside the taxonomy — fall back to the raw move id rather than losing data
        renderer.renderCanonical(Figure(move: 'mystery_move')),
        'mystery_move',
      );
    });

    test('render/renderSummary degrade to raw id, params intact (#358)', () {
      // invalid-fixture: move is deliberately outside the taxonomy — render/renderSummary degrade to raw id, params intact (#358)
      final figure = Figure(
        move: 'future_move',
        params: {'beats': 12, 'flavor': 'spicy'},
      );
      expect(renderer.render(figure, larks), 'future_move');
      expect(renderer.renderSummary(figure, larks), 'future_move');
      expect(renderer.renderVerbose(figure, larks), 'future_move');
      // The best-effort render must not throw or mutate the stored params.
      expect(figure.params, {'beats': 12, 'flavor': 'spicy'});
    });
  });

  group('per-dance wording override (#822)', () {
    test('replaces every display line and still applies dialect terms', () {
      final figure = Figure(
        move: 'long_lines',
        params: {'goBack': true},
        wordingOverride: 'ROLE2S call the line',
      );
      expect(renderer.render(figure, larks), 'ROBINS call the line');
      expect(renderer.renderVerbose(figure, larks), 'ROBINS call the line');
      // Decision C: the override replaces the whole summary, including the
      // balance prefix and long-lines suffix.
      expect(renderer.renderSummary(figure, larks), 'ROBINS call the line');
    });

    test('does not affect canonical rendering', () {
      final figure = Figure(
        move: 'swing',
        params: {'who': 'partners'},
        wordingOverride: 'ROLE2S pass right to start a full hey',
      );
      expect(renderer.renderCanonical(figure), 'partners swing');
    });

    test('does not replace custom figure text', () {
      final figure = testFigure(
        move: customMove,
        params: {'text': 'say this instead'},
      ).copyWith(wordingOverride: 'ignored structured wording');
      expect(renderer.render(figure, larks), 'say this instead');
      expect(renderer.renderSummary(figure, larks), 'say this instead');
    });

    test('applies to meanwhile sides and can replace the container line', () {
      final sideOverride = Figure(
        move: 'swing',
        wordingOverride: 'ROLE2S pass right',
      );
      final container = Figure.meanwhile(
        figures: [
          sideOverride,
          Figure(move: 'allemande', params: {'who': 'neighbors'}),
        ],
        beats: 16,
      );
      expect(
        renderer.render(container, larks),
        'ROBINS pass right while neighbor allemande right 1½',
      );
      final wholeLine = container.copyWith(
        wordingOverride: 'ROLE1S call together',
      );
      expect(renderer.render(wholeLine, larks), 'LARKS call together');
      expect(
        renderer.renderCanonical(wholeLine),
        'partners swing meanwhile neighbors allemande right 1½',
      );
    });
  });

  group('issue #1160 display corrections', () {
    test('swing end facing uses a comma-prefixed clause', () {
      final figure = Figure(
        move: 'swing',
        params: {'who': 'partners', 'endFacing': 'down'},
      );
      expect(
        renderer.render(figure, Dialect.canonical),
        'partner swing, end facing down the hall',
      );
      expect(renderer.renderCanonical(figure), 'partners swing');
    });

    test('take-only give-and-take omits the give wording in display', () {
      final figure = Figure(move: 'give_and_take', params: {'give': false});
      expect(renderer.render(figure, Dialect.canonical), 'role1s take partner');
      expect(renderer.renderCanonical(figure), 'role1s give & take partners');
    });

    test('give-and-take honors a custom move substitution', () {
      final dialect = Dialect(
        name: 'Custom give-and-take',
        moves: {'give_and_take': 'hand off and receive'},
      );
      expect(
        renderer.render(Figure(move: 'give_and_take'), dialect),
        'role1s hand off and receive partner',
      );
      expect(
        renderer.render(
          Figure(move: 'give_and_take', params: {'give': false}),
          dialect,
        ),
        'role1s take partner',
      );
    });

    group('display word order differs from the canonical text', () {
      test('pull by names the hand before the direction', () {
        final figure = Figure(
          move: 'pull_by',
          params: {'where': 'across', 'hand': 'left'},
        );
        expect(renderer.render(figure, larks), 'pull by left across');
        // Search/dedupe text keeps its order: no index rebuild is owed.
        expect(renderer.renderCanonical(figure), 'pull by across left');
      });

      test('pull by keeps its subject and balance ahead of the move', () {
        final figure = Figure(
          move: 'pull_by',
          params: {
            'who': 'neighbors',
            'balance': true,
            'where': 'rightDiagonal',
          },
        );
        expect(
          renderer.renderSummary(figure, larks),
          'neighbor balance & pull by right on right diagonal',
        );
      });

      test('a set direction reads as a call on every move', () {
        String line(String move, Map<String, Object?> params) =>
            renderer.render(testFigure(move: move, params: params), larks);
        expect(
          line('pull_by', {'where': 'leftDiagonal'}),
          'pull by right on left diagonal',
        );
        expect(line('pull_by', {'where': 'in'}), 'pull by right facing in');
        expect(line('chain', {'where': 'up'}), 'robins chain facing up');
        expect(
          line('right_left_through', {'where': 'rightDiagonal'}),
          'right left through on right diagonal',
        );
        expect(
          line('pass_through', {'where': 'out'}),
          'pass through facing out',
        );
        expect(
          line('circular_hey', {'where': 'leftDiagonal'}),
          'circular hey, neighbors pass right on left diagonal',
        );
        expect(
          line('cross_trails', {'where': 'rightDiagonal'}),
          'cross trails - partner on right diagonal passing right shoulders, '
          'neighbor passing left shoulders',
        );
        // `across` and `along` read as themselves.
        expect(line('pull_by', {'where': 'across'}), 'pull by right across');
        expect(line('chain', {'where': 'along'}), 'robins chain along');
        expect(
          line('promenade', {'singleFile': true, 'where': 'leftDiagonal'}),
          'single file promenade on left diagonal',
        );
        // The canonical text keeps the humanized token.
        expect(
          renderer.renderCanonical(
            testFigure(move: 'chain', params: {'where': 'leftDiagonal'}),
          ),
          'role2s chain left diagonal',
        );
      });

      test('a wording condition reads a direction in either form', () {
        final chain = renderer.moveWordingVocabulary('chain', larks);
        String? stored(String condition) =>
            checkWording('[if $condition then x]', chain).stored;
        expect(
          stored('where is on right diagonal'),
          stored('where is right diagonal'),
        );
        expect(stored('where is right diagonal'), isNotNull);
        expect(stored('where is facing in'), stored('where is in'));
        expect(stored('where is in'), isNotNull);
      });

      test('a saved hey wording keeps an article that agrees with it', () {
        // The starting wording before the direction moved after the move.
        final old = larks.copyWith(
          moveWordings: {
            'hey': '{who} start {article} {where} {length} {move}',
          },
        );
        expect(
          renderer.render(
            testFigure(move: 'hey', params: {'where': 'along'}),
            old,
          ),
          'robins start an along half hey',
        );
        expect(
          renderer.render(
            testFigure(move: 'hey', params: {'where': 'up'}),
            old,
          ),
          'robins start a facing up half hey',
        );
        expect(
          renderer.render(testFigure(move: 'hey'), old),
          'robins start a half hey',
        );
      });

      test('a hey and an ocean wave name the direction after the figure', () {
        String line(String move, Map<String, Object?> params) =>
            renderer.render(testFigure(move: move, params: params), larks);
        expect(
          line('hey', {'where': 'along'}),
          startsWith('robins start a half hey along - '),
        );
        expect(
          line('hey', {'where': 'in'}),
          startsWith('robins start a half hey facing in - '),
        );
        expect(
          line('pass_the_ocean', {'where': 'leftDiagonal'}),
          startsWith('pass through to an ocean wave on left diagonal - '),
        );
      });

      test("Rory O'More's balance follows its subject", () {
        expect(
          renderer.renderSummary(
            testFigure(
              move: 'rory_o_more',
              params: {'who': 'role1s', 'balance': true},
            ),
            larks,
          ),
          "larks balance & Rory O'More right",
        );
        expect(
          renderer.renderSummary(
            testFigure(move: 'rory_o_more', params: {'balance': true}),
            larks,
          ),
          "balance & Rory O'More right",
        );
      });

      test('pull by seeds its wording editor in display order', () {
        expect(
          renderer.moveWordingTemplate('pull_by'),
          '{who} {move} {hand} {where}',
        );
        // Plus a mirror's optional split (`{center}`, taxonomy v41), which
        // the default line appends after a comma rather than templating.
        expect(renderer.moveWordingSlots('pull_by'), {
          'who',
          'move',
          'hand',
          'where',
          'center',
        });
      });

      test('slide along set names the side after the verb', () {
        final figure = Figure(move: 'slide_along_set');
        expect(renderer.render(figure, larks), 'slide left along set');
        expect(
          renderer.render(
            Figure(move: 'slide_along_set', params: {'slide': 'right'}),
            larks,
          ),
          'slide right along set',
        );
        expect(renderer.renderCanonical(figure), 'slide along set left');
      });

      test('slide along set keeps a dialect name whole', () {
        final dialect = Dialect(
          name: 'Sashay',
          moves: {'slide_along_set': 'sashay'},
        );
        expect(
          renderer.render(Figure(move: 'slide_along_set'), dialect),
          'sashay left',
        );
      });

      test('slide along set starts a custom wording from {move}', () {
        // The default line spells the name around the side, which a
        // template cannot do with `{move}` whole; the editor and a copied
        // figure start from `{move} {slide}` so a dialect's or a copy's own
        // name still reaches the line.
        expect(
          renderer.moveWordingTemplate('slide_along_set'),
          '{move} {slide}',
        );
        expect(renderer.moveWordingSlots('slide_along_set'), {'move', 'slide'});
        expect(
          renderer.moveWordingMissingSlots('slide_along_set', '{move} {slide}'),
          isEmpty,
        );
        final renamed = Dialect(
          name: 'Sashay',
          moves: {'slide_along_set': 'sashay'},
          moveWordings: {'slide_along_set': '{move} {slide}'},
        );
        expect(
          renderer.render(Figure(move: 'slide_along_set'), renamed),
          'sashay left',
        );
        // A caller who wants the default order writes it out.
        final spelled = larks.copyWith(
          moveWordings: {'slide_along_set': 'slide {slide} along set'},
        );
        expect(
          renderer.render(Figure(move: 'slide_along_set'), spelled),
          'slide left along set',
        );
        expect(
          userFigureSeedFromMove(contraTaxonomy, 'slide_along_set')!.template,
          contains('{move}'),
        );
      });

      test('slide along set reads as a gerund in a modifier', () {
        final figure = Figure.modifier(
          figures: [
            Figure(move: 'swing'),
            Figure(move: 'slide_along_set'),
          ],
          beats: 8,
        );
        expect(
          renderer.renderSummary(figure, larks),
          contains('sliding left along set'),
        );
        // A wording that keeps the name whole keeps its own gerund.
        expect(
          renderer.renderSummary(
            figure,
            larks.copyWith(
              moveWordings: {'slide_along_set': '{move} to the {slide}'},
            ),
          ),
          contains('sliding along the set to the left'),
        );
        // The text the editor starts from is no wording of the caller's.
        expect(
          renderer.renderSummary(
            figure,
            larks.copyWith(moveWordings: {'slide_along_set': '{move} {slide}'}),
          ),
          contains('sliding left along set'),
        );
      });
    });

    test('a subject a plural verb agrees with stays plural', () {
      String line(String move, Map<String, Object?> params) =>
          renderer.render(testFigure(move: move, params: params), larks);
      expect(
        line('revolving_door', {'who': 'neighbors'}),
        contains('- neighbors take right hands'),
      );
      expect(
        line('box_circulate', {'who': 'neighbors'}),
        contains('- neighbors cross while'),
      );
      expect(
        line('poussette', {'who': 'neighbors'}),
        contains('- neighbors pull neighbor back'),
      );
      expect(
        line('hey', {'pass1': 'neighbors'}),
        startsWith('neighbors start a half hey'),
      );
      expect(
        line('form_a_long_wave', {'who': 'neighbors'}),
        startsWith('neighbors dance in to a long wave'),
      );
      expect(
        line('pass_the_ocean', {}),
        contains('neighbors take right hands on the sides'),
      );
      expect(
        line('pass_the_ocean', {'center': 'partners'}),
        contains('partners catch left hands in the center'),
      );
      // A subject that only prefixes the move keeps the caller's singular.
      expect(line('swing', {'who': 'neighbors'}), 'neighbor swing');
      expect(
        line('form_short_waves', {}),
        contains('neighbor by the right on the sides'),
      );
    });

    test('a sequence says a subject once whichever number each step uses', () {
      String sequence(List<Figure> figures) =>
          renderer.render(Figure.sequence(figures: figures, beats: 16), larks);
      final wave = Figure(
        move: 'form_a_long_wave',
        params: {'who': 'neighbors'},
      );
      final balance = Figure(move: 'balance', params: {'who': 'neighbors'});
      expect(
        sequence([wave, balance]),
        'neighbors dance in to a long wave in the center - balance the wave '
        'and balance',
      );
      expect(
        sequence([balance, wave]),
        'neighbor balance and dance in to a long wave in the center - '
        'balance the wave',
      );
      // A line the subject does not lead keeps the next step's subject.
      expect(
        sequence([
          Figure(move: 'revolving_door', params: {'who': 'neighbors'}),
          balance,
        ]),
        endsWith('on other side and neighbor balance'),
      );
    });

    test('figure eight puts fraction first and describes its direction', () {
      final figure = Figure(
        move: 'figure_8',
        params: {'who': 'ones', 'fraction': 'half', 'where': 'below'},
      );
      expect(
        renderer.render(figure, Dialect.canonical),
        'ones half figure 8 down between twos',
      );
      expect(renderer.renderCanonical(figure), 'ones half figure 8');
    });

    test('figure eight with no stated direction defaults to above', () {
      expect(
        renderer.render(Figure(move: 'figure_8'), Dialect.canonical),
        'ones half figure 8 up between twos',
      );
      // `none` stays a valid stored value: no direction clause.
      expect(
        renderer.render(
          Figure(move: 'figure_8', params: {'where': 'none'}),
          Dialect.canonical,
        ),
        'ones half figure 8',
      );
    });

    group('double figure eight', () {
      String show(Map<String, Object?> params, {Dialect? dialect}) =>
          renderer.render(
            testFigure(move: 'figure_8', params: {'double': true, ...params}),
            dialect ?? Dialect.canonical,
          );

      test('leads up and the other pair casts the mirror way', () {
        expect(
          show({}),
          'ones lead a double half figure 8 up between twos, '
          'twos cast down the outside',
        );
        expect(
          show({'where': 'below', 'who': 'twos'}),
          'twos lead a double half figure 8 down between ones, '
          'ones cast up the outside',
        );
      });

      test('across casts to follow', () {
        expect(
          show({'where': 'across'}),
          'ones lead a double half figure 8 across, twos cast to follow',
        );
      });

      test('a pair with no inverse reads others in both clauses', () {
        expect(
          show({'who': 'partners'}),
          'partner lead a double half figure 8 up between others, '
          'others cast down the outside',
        );
      });

      test('no direction states nothing to mirror, so no cast', () {
        expect(show({'where': 'none'}), 'ones lead a double half figure 8');
      });

      test('the lead clause stays last, and false changes nothing', () {
        expect(
          show({'lead': 'twosRole1'}),
          'ones lead a double half figure 8 up between twos, '
          'twos cast down the outside, second role1 leading',
        );
        expect(show({'double': false}), 'ones half figure 8 up between twos');
      });

      test('canonical text is not affected by the toggle', () {
        expect(
          renderer.renderCanonical(
            Figure(move: 'figure_8', params: {'double': true}),
          ),
          renderer.renderCanonical(Figure(move: 'figure_8')),
        );
      });
    });

    test('figure eight direction uses the effective default subject', () {
      expect(
        renderer.render(
          Figure(move: 'figure_8', params: {'where': 'below'}),
          Dialect.canonical,
        ),
        'ones half figure 8 down between twos',
      );
    });
  });

  group('verbose (spoken-friendly) rendering', () {
    test('spells out mixed-turn rotations, no glyphs', () {
      expect(
        renderer.renderVerbose(
          Figure(move: 'allemande', params: {'hand': 'left', 'travel': 1.5}),
          larks,
        ),
        'neighbor allemande left one and a half times',
      );
      expect(
        renderer.renderVerbose(
          Figure(move: 'allemande', params: {'travel': 1.25}),
          larks,
        ),
        'neighbor allemande right one and a quarter times',
      );
      expect(
        renderer.renderVerbose(
          Figure(move: 'allemande', params: {'travel': 1.75}),
          larks,
        ),
        'neighbor allemande right one and three quarters times',
      );
      expect(
        renderer.renderVerbose(
          Figure(move: 'allemande', params: {'travel': 2.5}),
          larks,
        ),
        'neighbor allemande right two and a half times',
      );
    });

    test('keeps caller words for whole turns', () {
      expect(
        renderer.renderVerbose(
          Figure(move: 'do_si_do', params: {'who': 'partners'}),
          larks,
        ),
        'partner dosido once',
      );
      expect(
        renderer.renderVerbose(
          Figure(move: 'allemande', params: {'travel': 2}),
          larks,
        ),
        'neighbor allemande right twice',
      );
    });

    test('describes partial single turns as travel around the ring', () {
      String r(num t) => renderer.renderVerbose(
        testFigure(move: 'allemande', params: {'travel': t}),
        larks,
      );
      expect(r(0.25), endsWith('a quarter of the way'));
      expect(r(0.5), endsWith('halfway'));
      expect(r(0.75), endsWith('three quarters of the way'));
    });

    test('output carries no notation glyphs', () {
      for (final t in [0.25, 0.5, 0.75, 1, 1.5, 2, 2.5]) {
        final out = renderer.renderVerbose(
          testFigure(move: 'allemande', params: {'travel': t}),
          larks,
        );
        expect(
          RegExp('[¼½¾]').hasMatch(out),
          isFalse,
          reason: 'verbose "$out" must not contain a fraction glyph',
        );
      }
    });

    test('is dialect-aware: role and dancer terms map like display', () {
      expect(
        renderer.renderVerbose(
          Figure(move: 'swing', params: {'who': 'role1s'}),
          larks,
        ),
        'larks swing',
      );
      expect(
        renderer.renderVerbose(Figure(move: 'chain'), larks),
        'robins chain',
      );
    });

    test('spells out fraction params without camelCase', () {
      expect(
        renderer.renderVerbose(
          Figure(
            move: 'figure_8',
            params: {'fraction': 'threeQuarter', 'where': 'none'},
          ),
          larks,
        ),
        'ones three quarters figure 8',
      );
      expect(
        renderer.renderVerbose(
          Figure(
            move: 'figure_8',
            params: {'fraction': 'full', 'where': 'none'},
          ),
          larks,
        ),
        'ones the whole way figure 8',
      );
    });

    test('custom free text and unknown moves match render', () {
      expect(
        renderer.renderVerbose(
          testFigure(move: customMove, params: {'text': 'weave the ring'}),
          larks,
        ),
        'weave the ring',
      );
      expect(
        // invalid-fixture: move is deliberately outside the taxonomy — custom free text and unknown moves match render
        renderer.renderVerbose(Figure(move: 'mystery_move'), larks),
        'mystery_move',
      );
    });
  });

  group('displayToken (editor single-token display)', () {
    final custom = Dialect(
      name: 'Custom',
      roles: const {
        'role1': RoleTerm('Jet'),
        'role2': RoleTerm('Ruby', plural: 'Rubies'),
      },
      dancers: const {'neighbors': 'countras'},
    );
    const dancerSpec = ParamSpec(ParamKind.dancerSet, defaultValue: 'role1s');
    const pairSpec = ParamSpec(ParamKind.dancerPair, defaultValue: 'role1s');
    const shoulderSpec = ParamSpec(ParamKind.shoulder, defaultValue: 'right');

    test('role tokens stay canonical under the canonical dialect', () {
      for (final token in ['role1', 'role2', 'role1s', 'role2s']) {
        expect(
          FigureRenderer.displayToken(token, dancerSpec, Dialect.canonical),
          token,
        );
      }
    });

    test('role tokens use role terms under Larks/Robins', () {
      expect(FigureRenderer.displayToken('role1', dancerSpec, larks), 'lark');
      expect(FigureRenderer.displayToken('role2', dancerSpec, larks), 'robin');
      expect(FigureRenderer.displayToken('role1s', dancerSpec, larks), 'larks');
      expect(
        FigureRenderer.displayToken('role2s', dancerSpec, larks),
        'robins',
      );
    });

    test('role tokens use custom role terms (incl. explicit plural)', () {
      expect(FigureRenderer.displayToken('role1s', dancerSpec, custom), 'Jets');
      expect(FigureRenderer.displayToken('role2s', pairSpec, custom), 'Rubies');
    });

    test('dancer tokens use dialect.dancers, else humanized', () {
      // Substituted under a dialect that maps the token.
      expect(
        FigureRenderer.displayToken('neighbors', dancerSpec, custom),
        'countras',
      );
      // Humanized when unmapped or under canonical.
      expect(
        FigureRenderer.displayToken('neighbors', dancerSpec, Dialect.canonical),
        'neighbors',
      );
      expect(
        FigureRenderer.displayToken('nextNeighbors', dancerSpec, custom),
        'second neighbors',
      );
    });

    test('structural / non-dialect tokens stay humanized', () {
      expect(
        FigureRenderer.displayToken('rightDiagonal', shoulderSpec, larks),
        'right diagonal',
      );
      // No spec at all -> humanized (canonical behavior preserved).
      expect(
        FigureRenderer.displayToken('threeQuarter', null, larks),
        'three quarter',
      );
      // A dancer-set token is NOT role/dancer-substituted through a non-dancer
      // spec, so it humanizes.
      expect(
        FigureRenderer.displayToken('neighbors', shoulderSpec, custom),
        'neighbors',
      );
    });
  });

  // Issue #832. The single-dancer identities are COMPOUND tokens, so the
  // whole-token `roleTokens` membership test never matched them and their
  // embedded role was never substituted: every display path fell through to
  // `_humanize` and read "twos role2". The right construction already existed
  // (`_singleDancerLabel`) but was wired to one caller, and it matched its
  // regex before consulting `Dialect.dancers`, so a substitution was ignored.
  group('single-dancer identities (#832)', () {
    const singleDancers = ParamVocab.singleDancers;
    final leads = Dialect.leadsFollows;
    // A dialect that rewords ONE identity, to prove a substitution beats the
    // `<ordinal> <role term>` default rather than being ignored — the exact
    // preference the reporter asked for ("robin two", not "second robin").
    final reworded = Dialect(
      name: 'Reworded',
      roles: const {'role1': RoleTerm('lark'), 'role2': RoleTerm('robin')},
      dancers: const {'twosRole2': 'robin two'},
    );
    const dancerSpec = ParamSpec(ParamKind.dancerSet, defaultValue: 'role1s');

    group('displayToken — the people picker / facet label path', () {
      // The whole vocabulary under every shipped dialect: a test pinning only
      // the reported `twosRole2` would pass while the general bug survived.
      const expected = {
        'onesRole1': ['first role1', 'first lark', 'first lead'],
        'onesRole2': ['first role2', 'first robin', 'first follow'],
        'twosRole1': ['second role1', 'second lark', 'second lead'],
        'twosRole2': ['second role2', 'second robin', 'second follow'],
        // v39: the third and fourth couples' dancers.
        'threesRole1': ['third role1', 'third lark', 'third lead'],
        'threesRole2': ['third role2', 'third robin', 'third follow'],
        'foursRole1': ['fourth role1', 'fourth lark', 'fourth lead'],
        'foursRole2': ['fourth role2', 'fourth robin', 'fourth follow'],
      };
      for (final token in singleDancers) {
        test('$token under every shipped dialect', () {
          final want = expected[token]!;
          expect(
            FigureRenderer.displayToken(token, dancerSpec, Dialect.canonical),
            want[0],
          );
          expect(
            FigureRenderer.displayToken(token, dancerSpec, larks),
            want[1],
          );
          expect(
            FigureRenderer.displayToken(token, dancerSpec, leads),
            want[2],
          );
        });
      }

      test('a dialect substitution wins over the default', () {
        expect(
          FigureRenderer.displayToken('twosRole2', dancerSpec, reworded),
          'robin two',
        );
        // …and only for the token it names.
        expect(
          FigureRenderer.displayToken('twosRole1', dancerSpec, reworded),
          'second lark',
        );
      });

      test('not spec-gated: the label is right with no spec to hand', () {
        // Unlike the `dialect.dancers` lookup, which needs a dancer-kind spec,
        // these are a closed structural vocabulary — like the role tokens
        // above, they read correctly whatever the caller has.
        expect(
          FigureRenderer.displayToken('twosRole2', null, larks),
          'second robin',
        );
        const shoulderSpec = ParamSpec(
          ParamKind.shoulder,
          defaultValue: 'right',
        );
        expect(
          FigureRenderer.displayToken('twosRole2', shoulderSpec, larks),
          'second robin',
        );
      });

      test('near-miss tokens still humanize rather than blanking', () {
        // OWASP / tolerant decode: unknown or malformed input must stay
        // VISIBLE. The helper returns null for a non-match so the caller's
        // `_humanize` fallback survives.
        expect(
          FigureRenderer.displayToken('twosRole3', dancerSpec, larks),
          'twos role3',
        );
        expect(
          FigureRenderer.displayToken('onesRole', dancerSpec, larks),
          'ones role',
        );
        // v39 added the threes and fours, and ECD v2 the fifth couple's
        // dancers, but there is no sixth couple.
        expect(
          FigureRenderer.displayToken('fivesRole1', dancerSpec, larks),
          'fifth lark',
        );
        expect(
          FigureRenderer.displayToken('sixesRole1', dancerSpec, larks),
          'sixes role1',
        );
        // Case-sensitive: the canonical token is camelCase.
        expect(
          FigureRenderer.displayToken('twosrole2', dancerSpec, larks),
          'twosrole2',
        );
      });

      test('non-compound dancer vocabulary is unaffected', () {
        expect(
          FigureRenderer.displayToken('role1s', dancerSpec, larks),
          'larks',
        );
        expect(
          FigureRenderer.displayToken('partners', dancerSpec, larks),
          'partners',
        );
        expect(
          FigureRenderer.displayToken('centers', dancerSpec, larks),
          'centers',
        );
      });
    });

    group('singleDancerDefaultTerm — the dialect editor row label', () {
      test('is the default, DELIBERATELY ignoring dialect.dancers', () {
        // The editor labels the row for the token being overridden, so it must
        // show the default wording rather than echoing the substitution the
        // user is typing into the adjacent field.
        expect(
          FigureRenderer.singleDancerDefaultTerm('twosRole2', reworded),
          'second robin',
        );
        expect(
          FigureRenderer.singleDancerDefaultTerm('twosRole2', larks),
          'second robin',
        );
      });

      test('is null for every non-identity token, so callers can chain it', () {
        for (final token in [
          'role1s',
          'partners',
          'centers',
          'twosRole3',
          'rightDiagonal',
          '',
        ]) {
          expect(
            FigureRenderer.singleDancerDefaultTerm(token, larks),
            isNull,
            reason: '$token is not a single-dancer identity',
          );
        }
      });
    });

    group('rendered figures', () {
      // `_renderValue` (template path): figure_8 renders
      // `{who} {fraction} {move}`.
      final templateFigure = Figure(
        move: 'figure_8',
        params: {'who': 'twosRole2', 'where': 'none'},
      );
      // `_displayDancer` (display base-line path): swing has a base renderer.
      final baseLineFigure = Figure(
        move: 'swing',
        params: {'who': 'twosRole2'},
      );
      // `_singleDancerLabel`: the one site that was already correct, but which
      // ignored `dialect.dancers`.
      final dolphinFigure = Figure(
        move: 'dolphin_hey',
        params: {'whom': 'twosRole2'},
      );

      test('template path reads the dialect term', () {
        expect(
          renderer.render(templateFigure, larks),
          'second robin half figure 8',
        );
        expect(
          renderer.render(templateFigure, leads),
          'second follow half figure 8',
        );
      });

      test('base-line path reads the dialect term', () {
        expect(renderer.render(baseLineFigure, larks), 'second robin swing');
        expect(renderer.render(baseLineFigure, leads), 'second follow swing');
      });

      test('dolphin_hey now honours a substitution too', () {
        expect(
          renderer.render(dolphinFigure, larks),
          'dolphin hey - start with ones passing second robin by right '
          'shoulders',
        );
        expect(
          renderer.render(dolphinFigure, reworded),
          'dolphin hey - start with ones passing robin two by right shoulders',
        );
      });

      test('a substitution wins on the template and base-line paths', () {
        expect(
          renderer.render(templateFigure, reworded),
          'robin two half figure 8',
        );
        expect(renderer.render(baseLineFigure, reworded), 'robin two swing');
      });

      test('verbose and summary agree with the terse render', () {
        for (final f in [templateFigure, baseLineFigure, dolphinFigure]) {
          expect(renderer.renderVerbose(f, larks), contains('second robin'));
          expect(renderer.renderSummary(f, larks), contains('second robin'));
        }
      });

      test(
        'canonical render uses the intentional v33 figure-eight template',
        () {
          expect(
            renderer.renderCanonical(templateFigure),
            'twos role2 half figure 8',
          );
          expect(renderer.renderCanonical(baseLineFigure), 'twos role2 swing');
          expect(
            renderer.renderCanonical(dolphinFigure),
            'ones dolphin hey right',
          );
        },
      );

      test('canonical render ignores a dialect substitution as well', () {
        // renderCanonical always passes Dialect.canonical, but assert the
        // property directly: no dialect wording may reach the stored text.
        for (final f in [templateFigure, baseLineFigure]) {
          expect(renderer.renderCanonical(f), isNot(contains('robin')));
          expect(renderer.renderCanonical(f), isNot(contains('second')));
        }
      });

      test('the display path under the canonical dialect uses the default', () {
        // `render(figure, Dialect.canonical)` legitimately diverges from
        // `renderCanonical(figure)` — documented on renderCanonical — and here
        // it reads the canonical-vocabulary default rather than the raw token.
        expect(
          renderer.render(baseLineFigure, Dialect.canonical),
          'second role2 swing',
        );
      });
    });

    // `_displayGroup` is guarded by an allow-list: `hey.meetTarget` declares
    // `choices` that exclude the identities, so this path is LATENT today, not
    // live. It is one taxonomy edit from live — the guard falls back to the
    // full `ParamVocab.dancerSets` for any MoveDef that omits `choices` — and
    // leaving it inconsistent with its sibling `_displayDancer` is exactly how
    // this bug class propagated in the first place. Exercised through the
    // documented fallback rather than left unproven.
    group('_displayGroup (latent: guarded by an allow-list today)', () {
      final heyDef = contraTaxonomy.resolve('hey')!;
      final unnarrowedHey = MoveDef(
        id: heyDef.id,
        displayName: heyDef.displayName,
        params: {
          for (final e in heyDef.params.entries)
            e.key: e.key == 'meetTarget'
                // Drop ONLY the `choices` narrowing, so the renderer takes its
                // `?? ParamVocab.dancerSets` fallback — which admits the single
                // dancers.
                ? ParamSpec(e.value.kind, defaultValue: e.value.defaultValue)
                : e.value,
        },
        renderTemplate: heyDef.renderTemplate,
        searchKeywords: heyDef.searchKeywords,
        goodBeats: heyDef.goodBeats,
        paramBeats: heyDef.paramBeats,
      );
      final unnarrowed = FigureRenderer(
        Taxonomy(
          version: contraTaxonomy.version,
          form: contraTaxonomy.form,
          moves: [
            for (final m in contraTaxonomy.moves.values)
              m.id == heyDef.id ? unnarrowedHey : m,
          ],
          aliases: contraTaxonomy.aliases.values.toList(),
        ),
      );
      final figure = invalidTestFigure(
        move: 'hey',
        params: {'meetTarget': 'twosRole2', 'length': 'lessThanHalf'},
        reason:
            'hey.meetTarget narrows its choices to the group dancer sets under '
            'the live taxonomy, so a single-dancer identity is out of domain '
            'there; this exercises the renderer against a MoveDef that omits '
            'the narrowing, which is the shape its allow-list fallback exists '
            'to handle.',
      );

      test('reads the dialect term, not the humanized token', () {
        expect(unnarrowed.render(figure, larks), contains('second robin meet'));
        expect(unnarrowed.render(figure, larks), isNot(contains('twos role2')));
      });

      test('honours a substitution', () {
        expect(unnarrowed.render(figure, reworded), contains('robin two meet'));
      });

      test('the live taxonomy still degrades an out-of-domain target', () {
        // The allow-list is why this is latent: under the shipped taxonomy the
        // same figure never reaches the branch at all.
        expect(renderer.render(figure, larks), contains('until someone meets'));
      });
    });
  });

  group('displayMoveName (editor move display)', () {
    test('plain taxonomy display name under canonical', () {
      expect(renderer.displayMoveName('do_si_do', Dialect.canonical), 'dosido');
      expect(renderer.displayMoveName('swing', Dialect.canonical), 'swing');
    });

    test('applies dialect move substitutions', () {
      final custom = Dialect(name: 'Custom', moves: const {'swing': 'buzz'});
      expect(renderer.displayMoveName('swing', custom), 'buzz');
      // Unmapped moves fall back to the taxonomy display name.
      expect(renderer.displayMoveName('do_si_do', custom), 'dosido');
    });

    test('injects %S from the figure shoulder/hand param', () {
      final custom = Dialect(
        name: 'Custom',
        moves: const {'allemande': '%S hand turn'},
      );
      expect(
        renderer.displayMoveName('allemande', custom, params: {'hand': 'left'}),
        'left hand turn',
      );
      // No side present -> %S collapses to empty and the result is trimmed, so
      // the editor's move field never shows a stray leading space.
      expect(renderer.displayMoveName('allemande', custom), 'hand turn');
    });

    test('unknown move id falls back to the raw id', () {
      expect(
        renderer.displayMoveName('mystery_move', Dialect.canonical),
        'mystery_move',
      );
    });
  });

  group('renderSummary surfaces ContraDB secondary params', () {
    final d = Dialect.canonical;

    group('renderCanonical is unchanged (byte-identical)', () {
      // renderSummary must never leak into the search/dedupe canonical text.
      final cases = <String, Figure>{
        'everyone down the hall forward': Figure(move: 'down_the_hall'),
        'everyone up the hall forward': Figure(move: 'up_the_hall'),
        'role2s hey right': Figure(move: 'hey'),
        'partners zig zag left': Figure(move: 'zig_zag'),
        'petronella': Figure(move: 'petronella'),
        'everyone Rory O\'More right': Figure(move: 'rory_o_more'),
        'pull by along right': Figure(
          move: 'pull_by',
          params: {'where': 'along', 'balance': true},
        ),
        'role2s box circulate': Figure(
          move: 'box_circulate',
          params: {'balance': true},
        ),
        'neighbors box the gnat': Figure(
          move: 'box_the_gnat',
          params: {'balance': true},
        ),
        'neighbors swat the flea': Figure(
          move: 'swat_the_flea',
          params: {'balance': true},
        ),
        'neighbors pull by right': Figure(
          move: 'pull_by',
          params: {'who': 'neighbors', 'balance': true},
        ),
        'long lines': Figure(move: 'long_lines'),
      };
      cases.forEach((expected, figure) {
        test('"$expected"', () {
          expect(renderer.renderCanonical(figure), expected);
          // Exercising the display summary (both flavors) must not disturb the
          // canonical text that feeds search/dedupe.
          renderer.renderSummary(figure, d);
          renderer.renderSummary(figure, d, verbose: true);
          expect(renderer.renderCanonical(figure), expected);
        });
      });

      test('summary never mutates the canonical render', () {
        final figures = [
          Figure(move: 'down_the_hall', params: {'ender': 'circle'}),
          Figure(move: 'hey', params: {'length': 'full'}),
          Figure(move: 'zig_zag', params: {'ender': 'allemande'}),
        ];
        for (final f in figures) {
          final before = renderer.renderCanonical(f);
          renderer.renderSummary(f, d);
          expect(renderer.renderCanonical(f), before);
        }
      });
    });

    // invalid-fixture: these figures deliberately use pre-v35 move identifiers
    test('legacy pull-by aliases use canonical balance placement', () {
      for (final move in ['pull_by_dancers', 'pull_by_direction']) {
        final raw = Figure(move: move, params: {'balance': true});
        final summary = renderer.renderSummary(raw, d);
        // The balance clause sits directly before the move name, after any
        // subject (`neighbor balance & pull by right`), exactly as it does for
        // the normalised figure.
        expect(summary, contains('balance & pull by right'), reason: move);
        expect(
          summary,
          renderer.renderSummary(contraTaxonomy.normalizeFigureV35(raw), d),
          reason: move,
        );
      }
    });

    // invalid-fixture: these figures deliberately use pre-v35 move identifiers
    test(
      'legacy pull-by aliases DISPLAY alike before and after normalisation',
      () {
        // The alias pins (`who: neighbors` / `where: along`) exist so a v34 id
        // stays VALID until normalised; they are not baked into the alias display
        // name ("pull by"), so blanking the pinned slot made the un-normalised
        // form render differently from the normalised one. This equivalence is
        // DISPLAY-ONLY: the byte-stable canonical text is covered separately
        // below and deliberately does NOT track the normalised form.
        for (final move in ['pull_by_dancers', 'pull_by_direction']) {
          final raw = Figure(move: move, params: {'beats': 2});
          final normalised = contraTaxonomy.normalizeFigureV35(raw);
          expect(normalised.move, 'pull_by', reason: move);
          expect(
            renderer.render(raw, d),
            renderer.render(normalised, d),
            reason: '$move display',
          );
        }
      },
    );

    // invalid-fixture: these figures deliberately use pre-v35 move identifiers
    test('legacy pull-by aliases keep their byte-stable canonical text', () {
      // `renderCanonical` (search/dedupe identity) must not move for a row
      // written before this PR: the alias pin-skip exception above is
      // display-only, so canonical rendering keeps blanking the pinned
      // `who`/`where` exactly as it did on origin/main, regardless of
      // whether the figure has been normalised yet.
      for (final move in ['pull_by_dancers', 'pull_by_direction']) {
        final raw = Figure(move: move, params: {'beats': 2});
        expect(renderer.renderCanonical(raw), 'pull by right', reason: move);
      }
    });

    group('down/up-the-hall ender', () {
      test('default turn-couple ender is surfaced', () {
        expect(
          renderer.renderSummary(Figure(move: 'down_the_hall'), d),
          'down the hall and turn as a couple',
        );
      });

      test('none ender adds no clause', () {
        final f = Figure(move: 'down_the_hall', params: {'ender': 'none'});
        expect(renderer.renderSummary(f, d), renderer.render(f, d));
      });

      test('circle ender reads "bend into a ring" (not "circle")', () {
        final f = Figure(move: 'down_the_hall', params: {'ender': 'circle'});
        expect(
          renderer.renderSummary(f, d),
          'down the hall and bend into a ring',
        );
      });

      test('bendTheLine (CallersBox-origin) reads "bend the line"', () {
        final f = Figure(
          move: 'down_the_hall',
          params: {'ender': 'bendTheLine'},
        );
        expect(renderer.renderSummary(f, d), endsWith('and bend the line'));
      });

      test('every hall ender maps to its ContraDB string, the '
          'right-hand-high one after who raises the hand', () {
        String s(String ender) => renderer.renderSummary(
          testFigure(move: 'down_the_hall', params: {'ender': ender}),
          d,
        );
        expect(s('turnAlone'), endsWith('and turn alone'));
        expect(s('cozy'), endsWith('and form a cozy line'));
        expect(s('cloverleaf'), endsWith('and bend into a cloverleaf'));
        expect(s('threadNeedle'), endsWith('and thread the needle'));
        expect(
          s('rightHandHigh'),
          endsWith('and role1 right hand high, left hand low'),
        );
        expect(s('slidingDoors'), endsWith('and slide doors'));
      });

      test('up the hall default circle ender is surfaced', () {
        expect(
          renderer.renderSummary(Figure(move: 'up_the_hall'), d),
          'up the hall and bend into a ring',
        );
      });
    });

    group('modifier children', () {
      test('summary includes secondary choreography on a modifier child', () {
        final figure = Figure.modifier(
          figures: [
            Figure(move: 'swing'),
            Figure(move: 'down_the_hall', params: {'ender': 'circle'}),
          ],
          beats: 16,
        );
        expect(renderer.renderSummary(figure, d), contains('bend into a ring'));
        expect(
          renderer.renderSummary(figure, d, verbose: true),
          contains('bend into a ring'),
        );
      });

      test('canonical discouraged terms reach a modifier child', () {
        final figure = Figure.modifier(
          figures: [
            Figure(move: 'swing'),
            testFigure(
              move: customMove,
              params: {'text': 'Gypsy with the gents'},
            ),
          ],
          beats: 16,
        );
        expect(
          renderer.renderSummaryWithCanonicalDiscouragedTerms(figure, larks),
          contains('Shoulder round with the larks'),
        );
      });

      test('a meanwhile modifier core retains nested summary details', () {
        final figure = Figure.modifier(
          figures: [
            Figure.meanwhile(
              figures: [
                Figure(move: 'down_the_hall', params: {'ender': 'circle'}),
                Figure(move: 'swing'),
              ],
              beats: 16,
            ),
            Figure(move: 'roll_away'),
          ],
          beats: 16,
        );
        expect(renderer.renderSummary(figure, d), contains('bend into a ring'));
      });

      test('modifier wording overrides replace every display render', () {
        final figure = Figure.modifier(
          figures: [
            Figure(move: 'swing'),
            Figure(move: 'roll_away'),
          ],
          beats: 16,
          wordingOverride: 'ROLE1S call together',
        );

        expect(renderer.render(figure, larks), 'LARKS call together');
        expect(renderer.renderVerbose(figure, larks), 'LARKS call together');
        expect(renderer.renderSummary(figure, larks), 'LARKS call together');
        expect(
          renderer.renderCanonical(figure),
          'partners swing modifier role1s roll away partners',
        );
      });

      test('modifier gerunds preserve dialect move substitutions', () {
        final figure = Figure.modifier(
          figures: [
            Figure(move: 'swing'),
            Figure(move: 'roll_away'),
          ],
          beats: 16,
        );
        final dialect = Dialect(
          name: 'Custom',
          moves: const {'roll_away': 'turn away'},
        );

        final rendered = renderer.renderSummary(figure, dialect);
        expect(rendered, contains('turning away'));
        expect(rendered, isNot(contains('rolling away')));
      });

      test(
        'take-only give-and-take stays gerundized under a custom dialect',
        () {
          final figure = Figure.modifier(
            figures: [
              Figure(move: 'swing'),
              Figure(move: 'give_and_take', params: {'give': false}),
            ],
            beats: 16,
          );
          final dialect = Dialect(
            name: 'Custom give-and-take',
            moves: const {'give_and_take': 'hand off and receive'},
          );

          expect(
            renderer.renderSummary(figure, dialect),
            contains('taking partner'),
          );
        },
      );

      test('nested meanwhile modifier child honors its wording override', () {
        final nested = Figure.meanwhile(
          figures: [
            Figure(move: 'swing'),
            Figure(move: 'roll_away'),
          ],
          beats: 16,
          wordingOverride: 'ROLE2S call this together',
        );
        final figure = Figure.modifier(
          figures: [
            Figure(move: 'swing'),
            nested,
          ],
          beats: 16,
        );

        expect(
          renderer.renderSummary(figure, larks),
          'partner swing, ROBINS call this together',
        );
      });

      test(
        'custom modifier children keep authored text over wording overrides',
        () {
          final figure = Figure.modifier(
            figures: [
              Figure(move: 'swing'),
              testFigure(
                move: customMove,
                params: {'text': 'authored custom text'},
              ).copyWith(wordingOverride: 'replacement wording'),
            ],
            beats: 16,
          );

          final rendered = renderer.renderSummary(figure, larks);
          expect(rendered, 'partner swing, authored custom text');
          expect(rendered, isNot(contains('replacement wording')));
        },
      );

      test('modifier gerundives use verb-aware multiword forms', () {
        final figure = Figure.modifier(
          figures: [
            Figure(move: 'swing'),
            Figure(move: 'box_the_gnat'),
            Figure(move: 'balance_the_ring'),
            Figure(move: 'arch_and_dive'),
          ],
          beats: 16,
        );

        expect(
          renderer.renderSummary(figure, Dialect.canonical),
          'partner swing, neighbor boxing the gnat, balancing the ring, and '
          'twos arching and diving',
        );
      });

      test('modifier gerundives preserve noun phrases and destinations', () {
        final figure = Figure.modifier(
          figures: [
            Figure(move: 'swing'),
            Figure(move: 'down_the_hall'),
            Figure(move: 'right_left_through'),
            Figure(move: 'long_lines'),
            Figure(move: 'figure_8'),
          ],
          beats: 16,
        );

        final rendered = renderer.renderSummary(figure, Dialect.canonical);
        expect(rendered, contains('going down the hall'));
        expect(rendered, contains('passing right left through'));
        expect(rendered, contains('forming long lines'));
        expect(rendered, contains('doing a figure 8'));
      });

      test('modifier gerundive inflects take-only give and take', () {
        final figure = Figure.modifier(
          figures: [
            Figure(move: 'swing'),
            Figure(move: 'give_and_take', params: {'give': false}),
          ],
          beats: 16,
        );

        expect(
          renderer.renderSummary(figure, Dialect.canonical),
          contains('taking'),
        );
      });

      test('modifier gerundives preserve authored alias wording', () {
        final figure = Figure.modifier(
          figures: [
            Figure(move: 'swing'),
            Figure(move: 'see_saw'),
            Figure(move: 'swat_the_flea'),
          ],
          beats: 16,
        );

        final rendered = renderer.renderSummary(figure, Dialect.canonical);
        expect(rendered, contains('seesawing'));
        expect(rendered, contains('swatting the flea'));
        expect(rendered, isNot(contains('doing-si-do')));
        expect(rendered, isNot(contains('boxing the gnat')));
      });

      test('modifier gerundives cover remaining verb phrases', () {
        final figure = Figure.modifier(
          figures: [
            Figure(move: 'swing'),
            Figure(move: 'turn_as_couples'),
            Figure(move: 'turn_alone'),
            Figure(move: 'star', params: const {'hand': 'right'}),
            Figure(move: 'zig_zag'),
          ],
          beats: 16,
        );

        final rendered = renderer.renderSummary(figure, Dialect.canonical);
        expect(rendered, contains('turning as couples'));
        expect(rendered, contains('turning alone'));
        expect(rendered, contains('starring'));
        expect(rendered, contains('zigging'));
        expect(rendered, contains('zagging'));

        final nounFigure = Figure.modifier(
          figures: [
            Figure(move: 'swing'),
            Figure(move: 'hey'),
            Figure(move: 'poussette'),
          ],
          beats: 16,
        );
        final nounRendered = renderer.renderSummary(
          nounFigure,
          Dialect.canonical,
        );
        expect(nounRendered, contains('doing a hey'));
        expect(nounRendered, contains('doing a poussette'));
      });

      test('modifier gerundives use the canonical pull-by phrasal verb', () {
        final figure = Figure.modifier(
          figures: [
            Figure(move: 'swing'),
            Figure(move: 'pull_by'),
          ],
          beats: 16,
        );

        expect(
          renderer.renderSummary(figure, Dialect.canonical),
          contains('pulling by'),
        );
      });

      test('modifier gerundives inflect pass_by at its default shoulder', () {
        // The move-name needle must be built from the EFFECTIVE params: with
        // the shoulder left to its default, the raw-params needle expands `%S`
        // to nothing ("pass by  shoulders") and never matches the rendered
        // line, so the child was left un-gerundised.
        final figure = Figure.modifier(
          figures: [
            Figure(move: 'swing'),
            Figure(move: 'pass_by', params: {'who': 'neighbors'}),
          ],
          beats: 16,
        );

        final rendered = renderer.renderSummary(figure, Dialect.canonical);
        expect(rendered, contains('neighbor passing by'));
        expect(rendered, isNot(contains('neighbor pass by')));
      });
    });

    group('hey length', () {
      // PR3 moved the hey length into the display base line (see the PR3 group
      // + `_displayBaseRenderers['hey']`); `_summarySuffix` no longer appends a
      // parenthetical, so the summary now equals the full base line.
      String s(String length) => renderer.renderSummary(
        testFigure(move: 'hey', params: {'length': length}),
        d,
      );
      test('half (default) names the length inline', () {
        expect(
          renderer.renderSummary(Figure(move: 'hey'), d),
          'role2s start a half hey - rights in center, lefts on ends',
        );
      });
      test('full names the length inline', () {
        expect(
          s('full'),
          'role2s start a full hey - rights in center, lefts on ends',
        );
      });
      test('lessThanHalf reads "until someone meets"', () {
        expect(
          s('lessThanHalf'),
          'role2s start a hey - rights in center, lefts on ends - until someone meets',
        );
      });
      test('betweenHalfAndFull reads the second-half clause', () {
        expect(
          s('betweenHalfAndFull'),
          'role2s start a hey - rights in center, lefts on ends - until someone meets in the second half',
        );
      });
      // issue #576: a set `meetTarget` names WHICH pair you run until you meet.
      String sTarget(
        String length,
        String meetTarget,
      ) => renderer.renderSummary(
        invalidTestFigure(
          move: 'hey',
          params: {'length': length, 'meetTarget': meetTarget},
          reason:
              'callers pass an out-of-domain meetTarget to prove the renderer surfaces it rather than blanking it',
        ),
        d,
      );
      test('lessThanHalf names the meetTarget pair (bare "meet")', () {
        expect(
          sTarget('lessThanHalf', 'partners'),
          'role2s start a hey - rights in center, lefts on ends - until partners meet',
        );
      });
      test('betweenHalfAndFull names the meetTarget pair + second half', () {
        expect(
          sTarget('betweenHalfAndFull', 'partners'),
          'role2s start a hey - rights in center, lefts on ends - until partners meet in the second half',
        );
      });
      test('meetTarget unspecified keeps the generic "someone" clause', () {
        expect(
          sTarget('lessThanHalf', 'unspecified'),
          'role2s start a hey - rights in center, lefts on ends - until someone meets',
        );
      });
      test('a half or full hey ends facing its meetTarget (v42)', () {
        expect(
          sTarget('half', 'partners'),
          'role2s start a half hey - rights in center, lefts on ends - end facing partners',
        );
        expect(
          sTarget('full', 'neighbors'),
          'role2s start a full hey - rights in center, lefts on ends - end facing neighbors',
        );
        // No target, or one out of the domain, says nothing.
        for (final target in ['unspecified', 'bogusToken']) {
          expect(
            sTarget('full', target),
            'role2s start a full hey - rights in center, lefts on ends',
          );
        }
      });
      test(
        'an out-of-domain meetTarget falls back to "someone" (allow-list)',
        () {
          expect(
            sTarget('lessThanHalf', 'bogusToken'),
            'role2s start a hey - rights in center, lefts on ends - until someone meets',
          );
        },
      );
      test('summary equals the base line (no appended clause)', () {
        for (final length in [
          'half',
          'full',
          'lessThanHalf',
          'betweenHalfAndFull',
        ]) {
          final f = testFigure(move: 'hey', params: {'length': length});
          expect(renderer.renderSummary(f, d), renderer.render(f, d));
          expect(
            renderer.renderSummary(f, d, verbose: true),
            renderer.render(f, d),
          );
        }
      });
    });

    group('zig-zag ender', () {
      test('none (default) adds no clause', () {
        final f = Figure(move: 'zig_zag');
        expect(renderer.renderSummary(f, d), renderer.render(f, d));
      });
      test('ring reads "into a ring"', () {
        expect(
          renderer.renderSummary(
            Figure(move: 'zig_zag', params: {'ender': 'ring'}),
            d,
          ),
          'zig left zag right with partner into a ring',
        );
      });
      test('allemande reads the comma-prefixed catching-hands clause', () {
        expect(
          renderer.renderSummary(
            Figure(move: 'zig_zag', params: {'ender': 'allemande'}),
            d,
          ),
          'zig left zag right with partner, trailing two catching hands',
        );
      });
    });

    // Taxonomy v41 (#2705): `places` and `destination`.
    group('zig-zag places and destination', () {
      test('one place with no destination reads as before v41', () {
        for (final params in <Map<String, Object?>>[
          {},
          {'places': 1},
          {'destination': 'unspecified'},
        ]) {
          final f = testFigure(move: 'zig_zag', params: params);
          expect(
            renderer.render(f, d),
            'zig left zag right with partner',
            reason: '$params',
          );
          expect(
            renderer.renderVerbose(f, d),
            'zig left zag right with partner',
            reason: '$params',
          );
        }
      });

      test("the issue's example: two places to third neighbors", () {
        expect(
          renderer.render(
            Figure(
              move: 'zig_zag',
              params: {
                'who': 'partners',
                'places': 2,
                'destination': 'thirdNeighbors',
              },
            ),
            d,
          ),
          'zig left zag right zig left with partner to third neighbors',
        );
      });

      test('each place alternates from the slide', () {
        expect(
          renderer.render(
            Figure(move: 'zig_zag', params: {'places': 5, 'slide': 'right'}),
            d,
          ),
          'zig right zag left zig right zag left zig right zag left '
          'with partner',
        );
      });

      test('the ender follows the destination (decision 3)', () {
        expect(
          renderer.renderSummary(
            Figure(
              move: 'zig_zag',
              params: {
                'places': 2,
                'destination': 'thirdNeighbors',
                'ender': 'ring',
              },
            ),
            d,
          ),
          'zig left zag right zig left with partner to third neighbors '
          'into a ring',
        );
      });

      test('neither param reaches canonical text (decision 4)', () {
        final plain = renderer.renderCanonical(Figure(move: 'zig_zag'));
        expect(
          renderer.renderCanonical(
            Figure(
              move: 'zig_zag',
              params: {'places': 3, 'destination': 'thirdNeighbors'},
            ),
          ),
          plain,
        );
      });

      test('the gerund form gives every word its verb', () {
        final two = Figure.modifier(
          figures: [
            Figure(move: 'swing'),
            Figure(move: 'zig_zag'),
          ],
          beats: 8,
        );
        expect(
          renderer.renderSummary(two, Dialect.canonical),
          contains('zigging left and zagging right'),
        );
        final three = Figure.modifier(
          figures: [
            Figure(move: 'swing'),
            Figure(move: 'zig_zag', params: {'places': 2}),
          ],
          beats: 8,
        );
        expect(
          renderer.renderSummary(three, Dialect.canonical),
          contains('zigging left, zagging right and zigging left'),
        );
      });

      test('places is 1 to 5', () {
        final spec = contraTaxonomy.moves['zig_zag']!.params['places']!;
        expect(spec.validate(1), isTrue);
        expect(spec.validate(5), isTrue);
        expect(spec.validate(6), isFalse);
        expect(spec.validate(0), isFalse);
        expect(spec.validate('unspecified'), isFalse);
      });

      test('the wording slots offer the new words', () {
        expect(
          renderer.moveWordingSlots('zig_zag'),
          containsAll(['turn', 'zag', 'more', 'with', 'destination']),
        );
      });
    });

    group('balance flag prefix (ContraDB "balance &")', () {
      test(
        'petronella (leading, default balance) → "balance & petronella"',
        () {
          expect(
            renderer.renderSummary(Figure(move: 'petronella'), d),
            'balance & petronella',
          );
        },
      );
      test('petronella balance:false drops the prefix', () {
        final f = Figure(move: 'petronella', params: {'balance': false});
        expect(renderer.renderSummary(f, d), 'petronella');
        expect(renderer.renderSummary(f, d), renderer.render(f, d));
      });
      test('pull_by (leading) surfaces balance when set', () {
        final f = Figure(move: 'pull_by', params: {'balance': true});
        expect(renderer.renderSummary(f, d), 'balance & pull by right');
        // default (balance:false) is untouched.
        final g = Figure(move: 'pull_by');
        expect(renderer.renderSummary(g, d), renderer.render(g, d));
      });
      test('rory_o_more (leading, balance before subject)', () {
        expect(
          renderer.renderSummary(Figure(move: 'rory_o_more'), d),
          'balance & Rory O\'More right',
        );
        final f = Figure(move: 'rory_o_more', params: {'balance': false});
        expect(renderer.renderSummary(f, d), renderer.render(f, d));
      });
      test('rory_o_more twoPlaces names who slides across (v40)', () {
        final f = Figure(
          move: 'rory_o_more',
          params: {'slide': 'left', 'twoPlaces': 'role2s'},
        );
        expect(
          renderer.renderSummary(f, d),
          "balance & Rory O'More left, role2s 2 places",
        );
        expect(
          renderer.renderSummary(f, Dialect.larksRobins),
          "balance & Rory O'More left, robins 2 places",
        );
        expect(
          renderer.renderSummary(
            Figure(move: 'rory_o_more', params: {'twoPlaces': 'ends'}),
            d,
          ),
          "balance & Rory O'More right, ends 2 places",
        );
        // Display-only: the canonical (search/dedupe) text is the line a
        // figure without it has, so no stored canonical text changes.
        expect(
          renderer.renderCanonical(f),
          renderer.renderCanonical(
            Figure(move: 'rory_o_more', params: {'slide': 'left'}),
          ),
        );
        // The unstated default adds nothing.
        expect(
          renderer.renderSummary(
            Figure(move: 'rory_o_more', params: {'twoPlaces': 'unspecified'}),
            d,
          ),
          "balance & Rory O'More right",
        );
      });
      test('box_circulate (leading) surfaces balance when set', () {
        final f = Figure(move: 'box_circulate', params: {'balance': true});
        expect(
          renderer.renderSummary(f, d),
          'balance & box circulate - role2s cross while role1s loop right',
        );
        expect(
          renderer.renderSummary(f, d, verbose: true),
          'balance and box circulate - role2s cross while role1s loop right',
        );
      });
      test('box_circulate shows balance BY DEFAULT (unset balance)', () {
        // Ratified decision: ContraDB models box circulate with a default-true
        // balance, so an unset balance surfaces the prefix in display. The
        // taxonomy default stays false so renderCanonical is byte-stable.
        final f = Figure(move: 'box_circulate');
        expect(
          renderer.renderSummary(f, d),
          'balance & box circulate - role2s cross while role1s loop right',
        );
        expect(
          renderer.renderSummary(f, d, verbose: true),
          'balance and box circulate - role2s cross while role1s loop right',
        );
        // canonical is untouched by the display default.
        expect(renderer.renderCanonical(f), 'role2s box circulate');
      });
      test('box_circulate explicit balance:false suppresses the prefix', () {
        final f = Figure(move: 'box_circulate', params: {'balance': false});
        expect(
          renderer.renderSummary(f, d),
          'box circulate - role2s cross while role1s loop right',
        );
        expect(renderer.renderSummary(f, d), renderer.render(f, d));
      });
      test('pull_by (after-who) inserts balance before the move', () {
        final f = Figure(
          move: 'pull_by',
          params: {'who': 'neighbors', 'balance': true},
        );
        expect(
          renderer.renderSummary(f, d),
          'neighbor balance & pull by right',
        );
        expect(
          renderer.renderSummary(f, d, verbose: true),
          'neighbor balance and pull by right',
        );
        final g = Figure(move: 'pull_by');
        expect(renderer.renderSummary(g, d), renderer.render(g, d));
      });
      test('verbose expands the connective to "balance and"', () {
        expect(
          renderer.renderSummary(Figure(move: 'petronella'), d, verbose: true),
          'balance and petronella',
        );
      });
      test(
        'star_through carries no balance summary (not ContraDB-sourced)',
        () {
          // star_through is a CallersBox extension not modeled by ContraDB and,
          // as of taxonomy v12, its MoveDef declares no `balance` param (it
          // mirrors california_twirl). A plain star_through therefore never
          // surfaces a balance prefix — renderSummary matches render exactly.
          final f = Figure(move: 'star_through', params: {'who': 'partners'});
          expect(renderer.renderSummary(f, d), 'partner star through');
          expect(renderer.renderSummary(f, d), renderer.render(f, d));
        },
      );
      test('box_the_gnat (after-who) surfaces balance when set', () {
        // Our terse '{who} {move}' template omits the hand regardless of
        // balance, so adding "balance &" is a strict improvement, not a new
        // divergence (the hand omission is pre-existing base behavior).
        final f = Figure(move: 'box_the_gnat', params: {'balance': true});
        expect(renderer.renderSummary(f, d), 'neighbor balance & box the gnat');
        expect(
          renderer.renderSummary(f, d, verbose: true),
          'neighbor balance and box the gnat',
        );
        final g = Figure(move: 'box_the_gnat', params: {'balance': false});
        expect(renderer.renderSummary(g, d), renderer.render(g, d));
      });
      test('swat_the_flea (alias, after-who) surfaces balance', () {
        // The alias renders under its own name, so the connective must splice
        // before the RENDERED alias name ("swat the flea"), not the target's.
        final f = Figure(move: 'swat_the_flea', params: {'balance': true});
        expect(
          renderer.renderSummary(f, d),
          'neighbor balance & swat the flea',
        );
        expect(
          renderer.renderSummary(f, d, verbose: true),
          'neighbor balance and swat the flea',
        );
        final g = Figure(move: 'swat_the_flea', params: {'balance': false});
        expect(renderer.renderSummary(g, d), renderer.render(g, d));
      });
      test('square_through (excluded) carries NO balance prefix', () {
        final f = Figure(move: 'square_through');
        expect(renderer.renderSummary(f, d), renderer.render(f, d));
      });
    });

    group('long_lines goBack direction', () {
      test('default (goBack:true) reads "forward & back"', () {
        expect(
          renderer.renderSummary(Figure(move: 'long_lines'), d),
          'long lines forward & back',
        );
      });
      test('goBack:false reads "forward"', () {
        final f = Figure(move: 'long_lines', params: {'goBack': false});
        expect(renderer.renderSummary(f, d), 'long lines forward');
      });
      test('verbose swaps "&" for the spoken "and"', () {
        expect(
          renderer.renderSummary(Figure(move: 'long_lines'), d, verbose: true),
          'long lines forward and back',
        );
        // "forward" has no connective, so both paths match.
        final f = Figure(move: 'long_lines', params: {'goBack': false});
        expect(
          renderer.renderSummary(f, d, verbose: true),
          renderer.renderSummary(f, d),
        );
      });
    });

    test('moves without surfaced secondary params are unchanged', () {
      // swing already carries its prefix via the render template.
      final f = Figure(move: 'swing', params: {'prefix': 'balance'});
      expect(renderer.renderSummary(f, d), renderer.render(f, d));
      expect(renderer.renderSummary(f, d), 'partner balance & swing');
    });

    test('summary is dialect-aware via its base render', () {
      // The move/role tokens still honor the dialect. PR3 moved the hey length
      // into the base line, so the summary now equals the (dialect-aware) base
      // render with no appended clause.
      final f = Figure(move: 'hey', params: {'length': 'full'});
      final larksSummary = renderer.renderSummary(f, Dialect.larksRobins);
      expect(larksSummary, renderer.render(f, Dialect.larksRobins));
      expect(larksSummary, startsWith('robins '));
    });
  });

  // PR1: DISPLAY parity with ContraDB `libfigure` (silenced default
  // direction/facing, omitted default subject, singularized positional dancer
  // sets, shoulder_round shoulder injection). The display path may diverge from
  // renderCanonical; renderCanonical (search/dedupe text) must stay unchanged.
  group('PR1 display parity (ContraDB libfigure)', () {
    final d = Dialect.canonical;

    group('renderCanonical is unchanged (the invariant)', () {
      // Every touched move: canonical keeps the plural subjects and the
      // silenced default tokens (dir/facing) that the display path drops.
      final cases = <String, Figure>{
        'pass through along': Figure(move: 'pass_through'),
        'right left through across': Figure(move: 'right_left_through'),
        'role2s chain across': Figure(move: 'chain'),
        // v30 (#989): canonical now always includes `turn` too (unless it's
        // the `unspecified` sentinel), matching the pre-existing rule for
        // `dir` — a concrete default is never silenced in canonical.
        'partners promenade counterclockwise across': Figure(move: 'promenade'),
        'pull by along right': Figure(
          move: 'pull_by',
          params: {'where': 'along'},
        ),
        'everyone down the hall forward': Figure(move: 'down_the_hall'),
        'everyone up the hall forward': Figure(move: 'up_the_hall'),
        'everyone turn alone': Figure(move: 'turn_alone'),
        'everyone Rory O\'More right': Figure(move: 'rory_o_more'),
        // v26 (#843): `hand` was removed from star_promenade, so the canonical
        // render no longer carries it.
        'role1s star promenade ½': Figure(move: 'star_promenade'),
        'neighbors shoulder round once': Figure(move: 'shoulder_round'),
      };
      cases.forEach((expected, figure) {
        test('"$expected"', () {
          expect(renderer.renderCanonical(figure), expected);
        });
      });
    });

    group('silence default set-direction / facing', () {
      // ContraDB stringParamSetDirectionSilencingDefault / march_forward.
      test('pass_through drops the default "along"', () {
        expect(
          renderer.render(Figure(move: 'pass_through'), d),
          'pass through',
        );
      });
      test('pass_through keeps a non-default direction', () {
        expect(
          renderer.render(
            Figure(move: 'pass_through', params: {'where': 'across'}),
            d,
          ),
          'pass through across',
        );
      });
      test('right_left_through drops the default "across"', () {
        expect(
          renderer.render(Figure(move: 'right_left_through'), d),
          'right left through',
        );
      });
      test(
        'chain drops the default "across" (subject role term kept plural)',
        () {
          expect(renderer.render(Figure(move: 'chain'), d), 'role2s chain');
          expect(
            renderer.render(Figure(move: 'chain'), Dialect.larksRobins),
            'robins chain',
          );
        },
      );
      test('chain keeps a non-default direction', () {
        expect(
          renderer.render(Figure(move: 'chain', params: {'where': 'along'}), d),
          'role2s chain along',
        );
      });
      group('chain hand (#976)', () {
        // The role1s/role2s -> left/right table, cited to ContraDB
        // figure.js:256-263 chainChange. Silencing hides the hand exactly
        // when it agrees with the role word already in the text; a hand
        // that contradicts the role word must still render, hyphenated,
        // and before the move name (figure.js:266-278, live-curled
        // wording confirmed against contradb.com/dances/2107).
        test(
          'a pre-existing chain with no stored hand renders byte-identically '
          '(canonical too)',
          () {
            // Guards the "absent key" branch of the silencing check
            // (`rawHand is! String`, `renderer.dart`): a chain stored before
            // this release has no `hand` key at all (not even the
            // `unspecified` sentinel), and that absence must silence
            // identically to an explicit sentinel, on BOTH paths — this is
            // what keeps import-date irrelevant to a bare `role2s chain`'s
            // FTS/dedupe text. A direct assertion on the spec itself (the
            // sentinel is a real choice, and IS the default) lives in the
            // taxonomy test below, since rendering does not consult
            // `ParamSpec.choices` at all.
            expect(renderer.render(Figure(move: 'chain'), d), 'role2s chain');
            expect(
              renderer.renderCanonical(Figure(move: 'chain')),
              'role2s chain across',
            );
          },
        );
        test("chain.hand's spec genuinely declares the unspecified sentinel "
            'both as a choice and as the default', () {
          // Falsifies the claim the test above can only describe, not
          // enforce: rendering never reads `ParamSpec.choices`, so a
          // regression that dropped `ParamVocab.unspecified` from
          // chain.hand's `choices` (or changed its `defaultValue`) would
          // leave every render-level assertion above green. This test
          // reads the spec directly instead.
          final handSpec = contraTaxonomy.resolve('chain')!.params['hand']!;
          expect(handSpec.choices, contains(ParamVocab.unspecified));
          expect(handSpec.defaultValue, ParamVocab.unspecified);
        });
        test('a role-implied hand renders identically to an unstated hand '
            '(canonical too) — the newly-imported byte-identity guard', () {
          // Guards against making the silencing display-only: a bare
          // "ladies chain" imported today must produce the same
          // canonical/FTS text as an identical dance imported before
          // this release, or dedupe/search would diverge by import date.
          final withHand = Figure(
            move: 'chain',
            params: {'who': 'role2s', 'hand': 'right'},
          );
          final withoutHand = Figure(move: 'chain', params: {'who': 'role2s'});
          expect(renderer.render(withHand, d), renderer.render(withoutHand, d));
          expect(
            renderer.renderCanonical(withHand),
            renderer.renderCanonical(withoutHand),
          );
          expect(renderer.render(withHand, d), 'role2s chain');
          expect(renderer.renderCanonical(withHand), 'role2s chain across');

          final role1Hand = Figure(
            move: 'chain',
            params: {'who': 'role1s', 'hand': 'left'},
          );
          final role1NoHand = Figure(move: 'chain', params: {'who': 'role1s'});
          expect(
            renderer.render(role1Hand, d),
            renderer.render(role1NoHand, d),
          );
          expect(renderer.render(role1Hand, d), 'role1s chain');
        });
        test('silencing is role-relative, not spec-default-relative: a '
            'deliberate right-hand gents chain still renders', () {
          // Guards against reusing the _silencedDefaultParams shape, which
          // compares a stored value against the param's fixed SPEC default
          // (`unspecified` for chain.hand) rather than a sibling param:
          // role1s's implied side is "left", so a stated "right" contradicts
          // it and must survive — together with the role2s/"right" case
          // above (which DOES silence), this pins down that the comparison
          // is against the per-figure role-implied side, not any fixed
          // value.
          final deliberateRightForRole1 = Figure(
            move: 'chain',
            params: {'who': 'role1s', 'hand': 'right'},
          );
          expect(
            renderer.render(deliberateRightForRole1, d),
            'role1s right-hand chain',
          );
          expect(
            renderer.renderCanonical(deliberateRightForRole1),
            'role1s right-hand chain across',
          );
        });
        test('a contradicting hand is hyphenated and sits before the move, '
            'not after it and not bare', () {
          // Guards template order/wording: ContraDB's chainWords is
          // words(sdiag, swho, thand, smove) — hand before move — and
          // emits shand + "-hand", not a bare side.
          final leftForRole2 = Figure(
            move: 'chain',
            params: {'who': 'role2s', 'hand': 'left'},
          );
          expect(renderer.render(leftForRole2, d), 'role2s left-hand chain');
          expect(
            renderer.renderCanonical(leftForRole2),
            'role2s left-hand chain across',
          );
        });
      });
      test('promenade drops the default "across"', () {
        expect(
          renderer.render(Figure(move: 'promenade'), d),
          'partner promenade',
        );
      });
      test('promenade keeps a non-default direction and gains '
          'the default turn "counterclockwise"', () {
        expect(
          renderer.render(
            Figure(move: 'promenade', params: {'where': 'along'}),
            d,
          ),
          'partner promenade counterclockwise along',
        );
      });
      test('promenade keeps a non-default direction and drops '
          'turn for directions without turns', () {
        expect(
          renderer.render(
            Figure(move: 'promenade', params: {'where': 'up'}),
            d,
          ),
          'partner promenade facing up',
        );
      });
      test('promenade gains target when set', () {
        expect(
          renderer.render(
            Figure(
              move: 'promenade',
              params: {
                'where': 'along',
                'destination': 'nextNeighbors',
                'direction': 'clockwise',
              },
            ),
            d,
          ),
          'partner promenade clockwise along to second neighbors',
        );
      });
      test('pull_by with no direction renders none', () {
        // `where` defaults to the `unspecified` sentinel since v35, so a bare
        // pull-by has nothing to silence; this pins the shape, not silencing.
        expect(renderer.render(Figure(move: 'pull_by'), d), 'pull by right');
      });
      test('pull_by silences an explicit "along" on display only', () {
        // ContraDB `set_direction_along`: "along" is the implied direction of
        // a pull-by and is not spoken. The v35 sweep synthesised
        // `where: along` onto every migrated `pull_by_direction`, so this is
        // the shape every pre-0.4.0 import carries. Display drops the word;
        // canonical text (search/dedupe identity) is deliberately unchanged.
        final f = Figure(move: 'pull_by', params: {'where': 'along'});
        expect(renderer.render(f, d), 'pull by right');
        expect(renderer.renderSummary(f, d), 'pull by right');
        expect(renderer.renderCanonical(f), 'pull by along right');
      });
      test(
        'a normalised legacy pull_by_direction renders like a fresh one',
        () {
          // invalid-fixture: pre-v35 move id, normalised before rendering
          final legacy = Figure(
            move: 'pull_by_direction',
            params: {'beats': 2},
          );
          final normalised = contraTaxonomy.normalizeFigureV35(legacy);
          expect(normalised.move, 'pull_by');
          expect(normalised.params['where'], 'along');
          expect(renderer.render(normalised, d), 'pull by right');
          expect(
            renderer.render(normalised, d),
            renderer.render(Figure(move: 'pull_by', params: {'beats': 2}), d),
          );
        },
      );
      test('pull_by keeps a non-default direction', () {
        expect(
          renderer.render(
            Figure(move: 'pull_by', params: {'where': 'across'}),
            d,
          ),
          'pull by right across',
        );
      });
      test('down_the_hall drops the default "forward" facing', () {
        // Base render (no ender clause) omits the silenced facing.
        expect(
          renderer.render(
            Figure(move: 'down_the_hall', params: {'ender': 'none'}),
            d,
          ),
          'down the hall',
        );
      });
      test('down_the_hall keeps a non-default facing', () {
        expect(
          renderer.render(
            Figure(
              move: 'down_the_hall',
              params: {'ender': 'none', 'facing': 'backward'},
            ),
            d,
          ),
          'down the hall backward',
        );
      });
    });

    group('omit default subject', () {
      // ContraDB upOrDownTheHallWords (who === "everyone" ? "" : swho) and the
      // per-move subject omission; star_promenade omits its role subject.
      test('down_the_hall summary omits everyone + forward', () {
        expect(
          renderer.renderSummary(Figure(move: 'down_the_hall'), d),
          'down the hall and turn as a couple',
        );
      });
      test('up_the_hall summary omits everyone + forward', () {
        expect(
          renderer.renderSummary(Figure(move: 'up_the_hall'), d),
          'up the hall and bend into a ring',
        );
      });
      test('turn_alone omits the default everyone', () {
        expect(renderer.render(Figure(move: 'turn_alone'), d), 'turn alone');
      });
      test('rory_o_more summary omits everyone (balance leads)', () {
        expect(
          renderer.renderSummary(Figure(move: 'rory_o_more'), d),
          'balance & Rory O\'More right',
        );
      });
      test('star_promenade omits the default role1s subject', () {
        expect(
          renderer.render(Figure(move: 'star_promenade'), d),
          'star promenade ½',
        );
      });
      test('a non-default subject still renders (down_the_hall)', () {
        expect(
          renderer.render(
            Figure(
              move: 'down_the_hall',
              params: {'who': 'ones', 'ender': 'none'},
            ),
            d,
          ),
          'ones down the hall',
        );
      });
      test('a non-default subject still renders (star_promenade)', () {
        expect(
          renderer.render(
            Figure(move: 'star_promenade', params: {'who': 'role2s'}),
            d,
          ),
          'role2s star promenade ½',
        );
      });
    });

    group('singularize positional dancer sets (role tokens untouched)', () {
      test('partners → partner', () {
        expect(
          renderer.render(
            Figure(move: 'swing', params: {'who': 'partners'}),
            d,
          ),
          'partner swing',
        );
      });
      test('neighbors → neighbor', () {
        expect(
          renderer.render(
            Figure(move: 'swing', params: {'who': 'neighbors'}),
            d,
          ),
          'neighbor swing',
        );
      });
      test('shadows → shadow', () {
        expect(
          renderer.render(Figure(move: 'swing', params: {'who': 'shadows'}), d),
          'shadow swing',
        );
      });
      test('nextNeighbors → second neighbor', () {
        expect(
          renderer.render(
            Figure(move: 'swing', params: {'who': 'nextNeighbors'}),
            d,
          ),
          'second neighbor swing',
        );
      });
      test('the stored token keeps its words: only the display says second', () {
        final f = Figure(move: 'swing', params: {'who': 'nextNeighbors'});
        // Canonical text is persisted (canonicalText, FTS, the dedupe key), so
        // the rename must not reach it.
        expect(renderer.renderCanonical(f), 'next neighbors swing');
        expect(renderer.render(f, Dialect.canonical), 'second neighbor swing');
        // The set the display names before the third and fourth neighbors,
        // while the previous neighbors keep their word.
        for (final (token, words) in [
          ('prevNeighbors', 'prev neighbors'),
          ('nextNeighbors', 'second neighbors'),
          ('thirdNeighbors', 'third neighbors'),
          ('fourthNeighbors', 'fourth neighbors'),
        ]) {
          expect(
            FigureRenderer.displayToken(token, null, Dialect.canonical),
            words,
            reason: token,
          );
        }
        // The words a calling card sets apart follow the display.
        final terms = renderer.dancerTerms(Dialect.larksRobins);
        expect(terms, containsAll(['second neighbor', 'second neighbors']));
        expect(terms, isNot(contains('next neighbor')));
        expect(terms, isNot(contains('next neighbors')));
        // A dialect's own word for the set still wins.
        final custom = Dialect.larksRobins.copyWith(
          dancers: {'nextNeighbors': 'the next couple'},
        );
        expect(renderer.render(f, custom), 'the next couple swing');
      });
      // Mixer partner-series tokens (issue #732, v24).
      // Falsification target: removing one entry from `_singularDancerSets`
      // (e.g. `'nextPartners': 'next partner'`) causes that test to fail
      // because `_humanize('nextPartners')` returns 'next partners' (plural),
      // not 'next partner' — the `_singularDancerSets` map is the only route
      // to the correct singular form.
      test('prevPartners → prev partner', () {
        expect(
          renderer.render(
            Figure(move: 'swing', params: {'who': 'prevPartners'}),
            d,
          ),
          'prev partner swing',
        );
      });
      test('nextPartners → next partner', () {
        expect(
          renderer.render(
            Figure(move: 'swing', params: {'who': 'nextPartners'}),
            d,
          ),
          'next partner swing',
        );
      });
      test('thirdPartners → third partner', () {
        expect(
          renderer.render(
            Figure(move: 'swing', params: {'who': 'thirdPartners'}),
            d,
          ),
          'third partner swing',
        );
      });
      test('fourthPartners → fourth partner', () {
        expect(
          renderer.render(
            Figure(move: 'swing', params: {'who': 'fourthPartners'}),
            d,
          ),
          'fourth partner swing',
        );
      });
      test('fifthPartners → fifth partner', () {
        expect(
          renderer.render(
            Figure(move: 'swing', params: {'who': 'fifthPartners'}),
            d,
          ),
          'fifth partner swing',
        );
      });
      test('role tokens are NOT singularized (stay plural role terms)', () {
        expect(
          renderer.render(Figure(move: 'swing', params: {'who': 'role1s'}), d),
          'role1s swing',
        );
        expect(
          renderer.render(
            Figure(move: 'swing', params: {'who': 'role1s'}),
            Dialect.larksRobins,
          ),
          'larks swing',
        );
      });
      test('ones/everyone are NOT singularized', () {
        expect(
          renderer.render(Figure(move: 'swing', params: {'who': 'ones'}), d),
          'ones swing',
        );
      });
    });

    group('shoulder_round renders the shoulder in display', () {
      // ContraDB gyreWords expands %S to the shoulder side.
      test('default: neighbor right shoulder round once', () {
        expect(
          renderer.render(Figure(move: 'shoulder_round'), d),
          'neighbor right shoulder round once',
        );
      });
      test('non-default shoulder still renders', () {
        expect(
          renderer.render(
            Figure(move: 'shoulder_round', params: {'shoulder': 'left'}),
            d,
          ),
          'neighbor left shoulder round once',
        );
      });
      test('verbose keeps the injected shoulder', () {
        expect(
          renderer.renderVerbose(Figure(move: 'shoulder_round'), d),
          'neighbor right shoulder round once',
        );
      });
    });

    // Issue #873: pass_by and pass_through shoulder rendering.
    group(
      'pass_by renders the shoulder at every value (ContraDB figureGenericWords)',
      () {
        // ContraDB always emits the shoulder for pass by (figureGenericWords).
        // Word forms from ContraDB `stringParamShoulders`: "right shoulders" /
        // "left shoulders" / "* shoulders".
        test('default right: neighbor pass by right shoulders', () {
          expect(
            renderer.render(Figure(move: 'pass_by'), d),
            'neighbor pass by right shoulders',
          );
        });
        test('left: neighbor pass by left shoulders', () {
          expect(
            renderer.render(
              Figure(move: 'pass_by', params: {'shoulder': 'left'}),
              d,
            ),
            'neighbor pass by left shoulders',
          );
        });
        // invalid-fixture: value is deliberately out of domain — pass_by surfaces an unknown shoulder value via the %S expansion rather than blanking it
        test('wildcard: neighbor pass by * shoulders', () {
          expect(
            renderer.render(
              Figure(move: 'pass_by', params: {'shoulder': '*'}),
              d,
            ),
            'neighbor pass by * shoulders',
          );
        });
        test('verbose output matches terse', () {
          expect(
            renderer.renderVerbose(Figure(move: 'pass_by'), d),
            'neighbor pass by right shoulders',
          );
        });
      },
    );

    group('pass_by canonical is byte-identical regardless of shoulder', () {
      // The canonical render uses the bare renderTemplate ({who} {move}) —
      // the shoulder override is display-only.
      test('default right shoulder: canonical unchanged', () {
        expect(
          renderer.renderCanonical(Figure(move: 'pass_by')),
          'neighbors pass by',
        );
      });
      test('left shoulder: canonical unchanged', () {
        expect(
          renderer.renderCanonical(
            Figure(move: 'pass_by', params: {'shoulder': 'left'}),
          ),
          'neighbors pass by',
        );
      });
      // invalid-fixture: value is deliberately out of domain — pass_by canonical keeps bare display name regardless of shoulder
      test('wildcard shoulder: canonical unchanged', () {
        expect(
          renderer.renderCanonical(
            Figure(move: 'pass_by', params: {'shoulder': '*'}),
          ),
          'neighbors pass by',
        );
      });
    });

    group(
      'pass_through renders shoulder only for non-right values (ContraDB passThroughWords)',
      () {
        // ContraDB: right shoulder is implicit (suppressed); left and * are
        // rendered explicitly. The default "along" direction continues to be
        // silenced on all paths.
        test('default (right shoulder + along dir): pass through', () {
          expect(
            renderer.render(Figure(move: 'pass_through'), d),
            'pass through',
          );
        });
        test(
          'left shoulder suppresses dir default: pass through left shoulders',
          () {
            expect(
              renderer.render(
                Figure(move: 'pass_through', params: {'shoulder': 'left'}),
                d,
              ),
              'pass through left shoulders',
            );
          },
        );
        // invalid-fixture: value is deliberately out of domain — pass_through surfaces an unknown shoulder value rather than blanking it
        test('wildcard shoulder: pass through * shoulders', () {
          expect(
            renderer.render(
              Figure(move: 'pass_through', params: {'shoulder': '*'}),
              d,
            ),
            'pass through * shoulders',
          );
        });
        test('non-default dir still renders (right shoulder suppressed)', () {
          expect(
            renderer.render(
              Figure(move: 'pass_through', params: {'where': 'across'}),
              d,
            ),
            'pass through across',
          );
        });
        test('left shoulder + non-default dir: both render', () {
          expect(
            renderer.render(
              Figure(
                move: 'pass_through',
                params: {'shoulder': 'left', 'where': 'across'},
              ),
              d,
            ),
            'pass through left shoulders across',
          );
        });
        test('verbose output matches terse', () {
          expect(
            renderer.renderVerbose(
              Figure(move: 'pass_through', params: {'shoulder': 'left'}),
              d,
            ),
            'pass through left shoulders',
          );
        });
      },
    );

    group('pass_through canonical is byte-identical regardless of shoulder', () {
      // The canonical render keeps expanding {move} {where} — the base renderer
      // is display-only.
      test('default: canonical unchanged', () {
        expect(
          renderer.renderCanonical(Figure(move: 'pass_through')),
          'pass through along',
        );
      });
      test('left shoulder: canonical unchanged', () {
        expect(
          renderer.renderCanonical(
            Figure(move: 'pass_through', params: {'shoulder': 'left'}),
          ),
          'pass through along',
        );
      });
      // invalid-fixture: value is deliberately out of domain — pass_through canonical keeps bare {move} {where} expansion regardless of shoulder
      test('wildcard shoulder: canonical unchanged', () {
        expect(
          renderer.renderCanonical(
            Figure(move: 'pass_through', params: {'shoulder': '*'}),
          ),
          'pass through along',
        );
      });
      test('non-default dir: canonical unchanged', () {
        expect(
          renderer.renderCanonical(
            Figure(move: 'pass_through', params: {'where': 'across'}),
          ),
          'pass through across',
        );
      });
    });
  });

  group('PR2 display parity — idioms & adopted ContraDB wording', () {
    final d = Dialect.canonical;

    group('renderCanonical is unchanged (the invariant)', () {
      // Every touched move: canonical keeps its OLD template expansion (plural
      // subjects, template word order) that the PR2 display reword replaces.
      final cases = <String, Figure>{
        'partners zig zag left': Figure(move: 'zig_zag'),
        'slice left couple straight': Figure(move: 'slice'),
        'role2s mad robin once': Figure(move: 'mad_robin'),
        'role2s revolving door right partners': Figure(move: 'revolving_door'),
        'role2s box circulate': Figure(move: 'box_circulate'),
        // Explicit-param variants prove the display reword never leaks into
        // the search/dedupe text.
        'partners zig zag right': Figure(
          move: 'zig_zag',
          params: {'slide': 'right'},
        ),
        'neighbors zig zag left': Figure(
          move: 'zig_zag',
          params: {'who': 'neighbors'},
        ),
        'slice left dancer none': Figure(
          move: 'slice',
          params: {'by': 'dancer', 'return': 'none'},
        ),
        'slice right couple diagonal': Figure(
          move: 'slice',
          params: {'slice': 'right', 'return': 'diagonal'},
        ),
        'role2s mad robin 1½': Figure(
          move: 'mad_robin',
          params: {'travel': 1.5},
        ),
        'role2s revolving door left partners': Figure(
          move: 'revolving_door',
          params: {'hand': 'left'},
        ),
      };
      cases.forEach((expected, figure) {
        test('"$expected"', () {
          expect(renderer.renderCanonical(figure), expected);
          // Exercising display + summary must never disturb canonical.
          renderer.render(figure, d);
          renderer.renderSummary(figure, d);
          renderer.renderSummary(figure, d, verbose: true);
          expect(renderer.renderCanonical(figure), expected);
        });
      });
    });

    group('zig_zag ("with <subject>" suffix)', () {
      test('default reads "zig left zag right with partner"', () {
        expect(
          renderer.render(Figure(move: 'zig_zag'), d),
          'zig left zag right with partner',
        );
      });
      test('turn=right mirrors the direction words', () {
        expect(
          renderer.render(
            Figure(move: 'zig_zag', params: {'slide': 'right'}),
            d,
          ),
          'zig right zag left with partner',
        );
      });
      test('non-default subject is singularized in the suffix', () {
        expect(
          renderer.render(
            Figure(move: 'zig_zag', params: {'who': 'neighbors'}),
            d,
          ),
          'zig left zag right with neighbor',
        );
      });
      test('subject role term is dialect-aware', () {
        expect(
          renderer.render(Figure(move: 'zig_zag'), Dialect.larksRobins),
          'zig left zag right with partner',
        );
      });
    });

    group('slice (ContraDB generic-words label reword)', () {
      test('default reads "slice left and straight back"', () {
        expect(
          renderer.render(Figure(move: 'slice'), d),
          'slice left and straight back',
        );
      });
      test('by dancer reads "one dancer"', () {
        expect(
          renderer.render(Figure(move: 'slice', params: {'by': 'dancer'}), d),
          'slice left one dancer and straight back',
        );
      });
      test('return none drops the "…back" clause', () {
        expect(
          renderer.render(Figure(move: 'slice', params: {'return': 'none'}), d),
          'slice left',
        );
      });
      test('return diagonal reads "and diagonal back"', () {
        expect(
          renderer.render(
            Figure(move: 'slice', params: {'return': 'diagonal'}),
            d,
          ),
          'slice left and diagonal back',
        );
      });
      test('slide right renders the direction', () {
        expect(
          renderer.render(Figure(move: 'slice', params: {'slice': 'right'}), d),
          'slice right and straight back',
        );
      });
    });

    group('mad_robin (base-line reorder)', () {
      test('default reads "mad robin, role2s in front"', () {
        expect(
          renderer.render(Figure(move: 'mad_robin'), d),
          'mad robin, role2s in front',
        );
      });
      test('non-default turn adds the "<turn> around" clause', () {
        expect(
          renderer.render(
            Figure(move: 'mad_robin', params: {'travel': 1.5}),
            d,
          ),
          'mad robin 1½ around, role2s in front',
        );
      });
      test('non-default subject is singularized', () {
        expect(
          renderer.render(
            Figure(move: 'mad_robin', params: {'who': 'neighbors'}),
            d,
          ),
          'mad robin, neighbor in front',
        );
      });
    });

    group('revolving_door (ContraDB wording verbatim)', () {
      test('default base line under canonical', () {
        expect(
          renderer.render(Figure(move: 'revolving_door'), d),
          'revolving door - role2s take right hands and drop off partner on other side',
        );
      });
      test('roles map under a dialect; whom singularized', () {
        expect(
          renderer.render(Figure(move: 'revolving_door'), Dialect.larksRobins),
          'revolving door - robins take right hands and drop off partner on other side',
        );
      });
      test('explicit hand renders in the "take <hand> hands" slot', () {
        expect(
          renderer.render(
            Figure(move: 'revolving_door', params: {'hand': 'left'}),
            d,
          ),
          'revolving door - role2s take left hands and drop off partner on other side',
        );
      });
      test('summary does not append a duplicate drop-off clause', () {
        final f = Figure(move: 'revolving_door');
        expect(renderer.renderSummary(f, d), renderer.render(f, d));
      });
    });

    group('robust to unexpected / uncoerced param values (no silent drops)', () {
      // Taxonomy.effectiveParams passes raw values through without coercion, so
      // the display base renderers must surface unexpected non-null values via
      // best-effort humanize rather than blank them out (OWASP: never silently
      // hide untrusted/imported input) — and never emit a dangling connective.
      test('zig_zag surfaces an unknown subject in the "with" suffix', () {
        expect(
          renderer.render(
            // invalid-fixture: value is deliberately out of domain — zig_zag surfaces an unknown subject in the "with" suffix
            Figure(move: 'zig_zag', params: {'who': 'someImportedGroup'}),
            d,
          ),
          'zig left zag right with some imported group',
        );
      });
      test('zig_zag drops the "with" suffix for an empty subject', () {
        expect(
          // invalid-fixture: value is deliberately out of domain — zig_zag drops the "with" suffix for an empty subject
          renderer.render(Figure(move: 'zig_zag', params: {'who': ''}), d),
          'zig left zag right',
        );
      });
      test('slice surfaces unknown by/return values instead of blanking', () {
        expect(
          renderer.render(
            // invalid-fixture: value is deliberately out of domain — slice surfaces unknown by/return values instead of blanking
            Figure(
              move: 'slice',
              params: {'by': 'wholeSet', 'return': 'loopBack'},
            ),
            d,
          ),
          'slice left whole set loop back',
        );
      });
      test('mad_robin surfaces an unknown subject, no dangling comma', () {
        expect(
          renderer.render(
            // invalid-fixture: value is deliberately out of domain — mad_robin surfaces an unknown subject, no dangling comma
            Figure(move: 'mad_robin', params: {'who': 'oddDancers'}),
            d,
          ),
          'mad robin, odd dancers in front',
        );
        // An empty subject omits the comma clause entirely.
        expect(
          // invalid-fixture: value is deliberately out of domain — mad_robin surfaces an unknown subject, no dangling comma
          renderer.render(Figure(move: 'mad_robin', params: {'who': ''}), d),
          'mad robin',
        );
      });
      test('mad_robin omits an explicit unspecified subject', () {
        expect(
          renderer.render(
            Figure(move: 'mad_robin', params: {'who': 'unspecified'}),
            d,
          ),
          'mad robin',
        );
      });
      test('revolving_door surfaces unknown who/whom/hand values', () {
        expect(
          renderer.render(
            // invalid-fixture: value is deliberately out of domain — revolving_door surfaces unknown who/whom/hand values
            Figure(
              move: 'revolving_door',
              params: {
                'who': 'oddLeaders',
                'hand': 'either',
                'whom': 'someFolks',
              },
            ),
            d,
          ),
          'revolving door - odd leaders take either hands and drop off some folks on other side',
        );
      });
    });
  });

  group('PR3 display parity — terse-by-design clauses (adopt ContraDB)', () {
    final d = Dialect.canonical;
    final larks = Dialect.larksRobins;

    group('renderCanonical is unchanged (the invariant)', () {
      // Every touched move keeps its OLD canonical template expansion — the
      // byte-stable dedupe/FTS key — that the PR3 display reword replaces.
      final cases = <String, Figure>{
        'role2s box circulate': Figure(move: 'box_circulate'),
        'partners cross trails across neighbors': Figure(move: 'cross_trails'),
        'role1s poussette neighbors half clockwise': Figure(move: 'poussette'),
        'ones facing star clockwise 3 places': Figure(move: 'facing_star'),
        'partners square through 2 places': Figure(move: 'square_through'),
        'role2s hey right': Figure(move: 'hey'),
        'ones dolphin hey right': Figure(move: 'dolphin_hey'),
        'role1s form long waves': Figure(move: 'form_long_waves'),
        'role2s form a long wave': Figure(move: 'form_a_long_wave'),
        // Explicit-param variants prove the display reword never leaks into the
        // search/dedupe text.
        'partners cross trails along neighbors': Figure(
          move: 'cross_trails',
          params: {'where': 'along'},
        ),
        'role1s poussette neighbors full counterclockwise': Figure(
          move: 'poussette',
          params: {'fraction': 'full', 'direction': 'counterclockwise'},
        ),
        'ones facing star counterclockwise 3 places': Figure(
          move: 'facing_star',
          params: {'direction': 'counterclockwise'},
        ),
        'partners square through 4 places': Figure(
          move: 'square_through',
          params: {'places': 4},
        ),
      };
      cases.forEach((expected, figure) {
        test('"$expected"', () {
          expect(renderer.renderCanonical(figure), expected);
          // Exercising display + summary must never disturb canonical.
          renderer.render(figure, d);
          renderer.render(figure, larks);
          renderer.renderSummary(figure, d);
          renderer.renderSummary(figure, d, verbose: true);
          expect(renderer.renderCanonical(figure), expected);
        });
      });
    });

    group(
      'box_circulate (ContraDB boxCirculateWords; PR2 balance preserved)',
      () {
        test('default base line carries the cross/loop clause, no balance', () {
          expect(
            renderer.render(Figure(move: 'box_circulate'), d),
            'box circulate - role2s cross while role1s loop right',
          );
        });
        test('summary still prepends the (default-shown) balance', () {
          expect(
            renderer.renderSummary(Figure(move: 'box_circulate'), d),
            'balance & box circulate - role2s cross while role1s loop right',
          );
        });
        test('explicit balance:false suppresses the summary prefix', () {
          expect(
            renderer.renderSummary(
              Figure(move: 'box_circulate', params: {'balance': false}),
              d,
            ),
            'box circulate - role2s cross while role1s loop right',
          );
        });
      },
    );

    group('orbit (issue #295 first-class move)', () {
      test('default renders who + direction + amount', () {
        expect(
          renderer.render(Figure(move: 'orbit'), d),
          'role1s orbit clockwise ½',
        );
      });
      test('counterclockwise direction', () {
        expect(
          renderer.render(
            Figure(move: 'orbit', params: {'direction': 'counterclockwise'}),
            d,
          ),
          'role1s orbit counterclockwise ½',
        );
      });
      test('verbose spells the amount out', () {
        expect(
          renderer.renderVerbose(Figure(move: 'orbit'), d),
          'role1s orbit clockwise halfway',
        );
      });
    });

    group('cross_trails (ContraDB crossTrailsWords)', () {
      test('default: second dir/shoulder are the structural inverse', () {
        expect(
          renderer.render(Figure(move: 'cross_trails'), d),
          'cross trails - partner across the set passing right shoulders, neighbor along the set passing left shoulders',
        );
      });
      test('dir=along mirrors to "across the set" for the second pair', () {
        expect(
          renderer.render(
            Figure(move: 'cross_trails', params: {'where': 'along'}),
            d,
          ),
          'cross trails - partner along the set passing right shoulders, neighbor across the set passing left shoulders',
        );
      });
    });

    group('poussette (ContraDB poussetteWords)', () {
      test('default: half + clockwise -> "back then left"', () {
        expect(
          renderer.render(Figure(move: 'poussette'), d),
          'half poussette - role1s pull neighbor back then left',
        );
      });
      test('full + counterclockwise -> "back then right"', () {
        expect(
          renderer.render(
            Figure(
              move: 'poussette',
              params: {'fraction': 'full', 'direction': 'counterclockwise'},
            ),
            d,
          ),
          'full poussette - role1s pull neighbor back then right',
        );
      });
    });

    group('facing_star (ContraDB facingStarWords)', () {
      test('default: hand derived from the turn (clockwise -> left)', () {
        expect(
          renderer.render(Figure(move: 'facing_star'), d),
          'facing star clockwise 3 places with ones putting their left hands in and backing up',
        );
      });
      test('counterclockwise derives the right hand', () {
        expect(
          renderer.render(
            Figure(
              move: 'facing_star',
              params: {'direction': 'counterclockwise'},
            ),
            d,
          ),
          'facing star counterclockwise 3 places with ones putting their right hands in and backing up',
        );
      });
    });

    group('square_through (ContraDB squareThroughWords)', () {
      test('default (2 places): embedded balance, no tail', () {
        expect(
          renderer.render(Figure(move: 'square_through'), d),
          'square through two - partner balance & pull by right, then neighbor pull by left',
        );
      });
      test('4 places: embedded balance + "then repeat" tail', () {
        expect(
          renderer.render(
            Figure(move: 'square_through', params: {'places': 4}),
            d,
          ),
          'square through four - partner balance & pull by right, then neighbor pull by left, then repeat',
        );
      });
      test('2 places stated: no tail', () {
        expect(
          renderer.render(
            Figure(move: 'square_through', params: {'places': 2}),
            d,
          ),
          'square through two - partner balance & pull by right, then neighbor pull by left',
        );
      });
      test('3 places: repeats the first (balance &) pull', () {
        expect(
          renderer.render(
            Figure(move: 'square_through', params: {'places': 3}),
            d,
          ),
          'square through three - partner balance & pull by right, then neighbor pull by left, then partner balance & pull by right',
        );
      });
      test('balance:false drops the embedded balance', () {
        expect(
          renderer.render(
            Figure(
              move: 'square_through',
              params: {'balance': false, 'places': 4},
            ),
            d,
          ),
          'square through four - partner pull by right, then neighbor pull by left, then repeat',
        );
      });
      test('verbose spells the embedded balance as "balance and"', () {
        expect(
          renderer.renderVerbose(
            Figure(move: 'square_through', params: {'places': 4}),
            d,
          ),
          'square through four - partner balance and pull by right, then neighbor pull by left, then repeat',
        );
      });
    });

    group('hey (ContraDB heyWords; summary length no longer duplicated)', () {
      test(
        'default: half hey with terse shoulders + center/ends placement',
        () {
          expect(
            renderer.render(Figure(move: 'hey'), d),
            'role2s start a half hey - rights in center, lefts on ends',
          );
        },
      );
      test('full hey', () {
        expect(
          renderer.render(Figure(move: 'hey', params: {'length': 'full'}), d),
          'role2s start a full hey - rights in center, lefts on ends',
        );
      });
      test('lessThanHalf appends "until someone meets"', () {
        expect(
          renderer.render(
            Figure(move: 'hey', params: {'length': 'lessThanHalf'}),
            d,
          ),
          'role2s start a hey - rights in center, lefts on ends - until someone meets',
        );
      });
      test('betweenHalfAndFull appends "…in the second half"', () {
        expect(
          renderer.render(
            Figure(move: 'hey', params: {'length': 'betweenHalfAndFull'}),
            d,
          ),
          'role2s start a hey - rights in center, lefts on ends - until someone meets in the second half',
        );
      });
      test('partial hey with a meetTarget names the pair (issue #576)', () {
        expect(
          renderer.render(
            Figure(
              move: 'hey',
              params: {'length': 'lessThanHalf', 'meetTarget': 'neighbors'},
            ),
            d,
          ),
          'role2s start a hey - rights in center, lefts on ends - until neighbors meet',
        );
      });
      test('a ricochet flag adds the ricochet clause', () {
        expect(
          renderer.render(Figure(move: 'hey', params: {'rico1': true}), d),
          'role2s start a half hey - rights in center, lefts on ends - role2s ricochet',
        );
      });
      test('odd ricochet flag references the inverted pair, with timing', () {
        // rico2 (index 1, odd) -> the other pair; a non-half length adds
        // "first time" (i & 2 == 0).
        expect(
          renderer.render(
            Figure(move: 'hey', params: {'rico2': true, 'length': 'full'}),
            larks,
          ),
          'robins start a full hey - rights in center, lefts on ends - larks ricochet first time',
        );
      });
      test('summary no longer appends a duplicate length clause', () {
        final f = Figure(move: 'hey');
        expect(renderer.renderSummary(f, d), renderer.render(f, d));
      });
    });

    group('dolphin_hey (ContraDB dolphinHeyWords; single-dancer whom)', () {
      test('default: "whom" renders as a single dancer under a dialect', () {
        expect(
          renderer.render(Figure(move: 'dolphin_hey'), larks),
          'dolphin hey - start with ones passing first lark by right shoulders',
        );
      });
      test('canonical dialect uses the plain role token', () {
        expect(
          renderer.render(Figure(move: 'dolphin_hey'), d),
          'dolphin hey - start with ones passing first role1 by right shoulders',
        );
      });
    });

    group('form_long_waves (ContraDB formLongWavesWords)', () {
      test('default: who faces in, the other pair faces out', () {
        expect(
          renderer.render(Figure(move: 'form_long_waves'), larks),
          'form long waves - larks facing in, robins facing out',
        );
      });

      test(
        'both hands: whom2 is held by the hand opposite whomHand (#2331)',
        () {
          expect(
            renderer.render(
              Figure(
                move: 'form_long_waves',
                params: {
                  'who': 'role2s',
                  'whom': 'nextNeighbors',
                  'whomHand': 'right',
                  'whom2': 'neighbors',
                  'balance': true,
                },
              ),
              larks,
            ),
            'form long waves - second neighbor by the right, neighbor by the '
            'left, robins facing in, larks facing out - and balance',
          );
        },
      );

      test('whom2 is not shown without a stated whomHand', () {
        expect(
          renderer.render(
            Figure(
              move: 'form_long_waves',
              params: {'who': 'role2s', 'whom2': 'neighbors'},
            ),
            larks,
          ),
          'form long waves - robins facing in, larks facing out',
        );
      });

      test('an unstated who states no facing, and leaves no dangling dash', () {
        Figure lw(Map<String, Object?> params) => testFigure(
          move: 'form_long_waves',
          params: {'who': ParamVocab.unspecified, ...params},
        );
        expect(renderer.render(lw({}), larks), 'form long waves');
        expect(
          renderer.render(lw({'balance': true}), larks),
          'form long waves - and balance',
        );
        expect(
          renderer.render(lw({'whom': 'neighbors', 'whomHand': 'left'}), larks),
          'form long waves - neighbor by the left',
        );
        expect(renderer.renderCanonical(lw({})), 'form long waves');
      });
    });

    group('form_a_long_wave (ContraDB formALongWaveWords)', () {
      test('default (in + balance)', () {
        expect(
          renderer.render(Figure(move: 'form_a_long_wave'), larks),
          'robins dance in to a long wave in the center - balance the wave',
        );
      });
      test('out only (+ balance) -> "dance out & balance"', () {
        expect(
          renderer.render(
            Figure(
              move: 'form_a_long_wave',
              params: {'in': false, 'out': true},
            ),
            larks,
          ),
          'larks dance out & balance',
        );
      });
      test('out + in -> "<other> dance out while <who> dance in…"', () {
        expect(
          renderer.render(
            Figure(move: 'form_a_long_wave', params: {'in': true, 'out': true}),
            larks,
          ),
          'larks dance out while robins dance in to a long wave in the center - balance the wave',
        );
      });
      test('neither in nor out -> the move-name form', () {
        expect(
          renderer.render(
            Figure(
              move: 'form_a_long_wave',
              params: {'in': false, 'out': false, 'balance': false},
            ),
            larks,
          ),
          'robins form a long wave in the center',
        );
      });
    });

    group('robust to unexpected / uncoerced param values (no silent drops)', () {
      // The display base renderers must surface unexpected non-null values via
      // best-effort humanize rather than blank them out (OWASP: never silently
      // hide untrusted/imported input) — and never emit a dangling connective.
      test('square_through places outside {2,3,4} degrade, never throw', () {
        expect(
          renderer.render(
            Figure(move: 'square_through', params: {'places': 6}),
            d,
          ),
          'square through 6 - partner balance & pull by right, then neighbor pull by left',
        );
      });
      test('cross_trails surfaces an unknown subject (structural clause kept)', () {
        // ContraDB always emits both dir/shoulder clauses; an empty second
        // subject leaves the (still meaningful) structural clause, and the
        // unknown first subject is humanized rather than dropped.
        expect(
          renderer.render(
            // invalid-fixture: value is deliberately out of domain — cross_trails surfaces an unknown subject (structural clause kept)
            Figure(
              move: 'cross_trails',
              params: {'who': 'someImportedGroup', 'who2': ''},
            ),
            d,
          ),
          'cross trails - some imported group across the set passing right shoulders, along the set passing left shoulders',
        );
      });
      test('poussette drops the direction clause for an unknown turn', () {
        expect(
          renderer.render(
            // invalid-fixture: value is deliberately out of domain — poussette drops the direction clause for an unknown turn
            Figure(move: 'poussette', params: {'direction': 'sideways'}),
            d,
          ),
          'half poussette - role1s pull neighbor',
        );
      });
      test('hey surfaces an unknown shoulder rather than blanking', () {
        expect(
          renderer.render(
            // invalid-fixture: value is deliberately out of domain — hey surfaces an unknown shoulder rather than blanking
            Figure(move: 'hey', params: {'shoulder': 'eitherSide'}),
            d,
          ),
          'role2s start a half hey - either side in center, either side on ends',
        );
      });
      test('form_a_long_wave surfaces an unknown subject', () {
        expect(
          renderer.render(
            // invalid-fixture: value is deliberately out of domain — form_a_long_wave surfaces an unknown subject
            Figure(
              move: 'form_a_long_wave',
              params: {'who': 'oddDancers', 'balance': false},
            ),
            d,
          ),
          'odd dancers dance in to a long wave in the center',
        );
      });
      test('form_a_long_wave out-only surfaces a wildcard balance', () {
        // The out-only branch must surface '*' (like the sibling branches'
        // maybeBalance) instead of collapsing it into a concrete "& balance".
        expect(
          renderer.render(
            // invalid-fixture: value is deliberately out of domain — form_a_long_wave out-only surfaces a wildcard balance
            Figure(
              move: 'form_a_long_wave',
              params: {'in': false, 'out': true, 'balance': '*'},
            ),
            d,
          ),
          'role1s dance out & *',
        );
      });
      test('form_a_long_wave out-only omits balance for false/unexpected', () {
        expect(
          renderer.render(
            // invalid-fixture: value is deliberately out of domain — form_a_long_wave out-only omits balance for false/unexpected
            Figure(
              move: 'form_a_long_wave',
              params: {'in': false, 'out': true, 'balance': 'maybe'},
            ),
            d,
          ),
          'role1s dance out',
        );
      });
    });
  });

  group('decimals display flag (#368)', () {
    Figure allemande(num turn) => invalidTestFigure(
      move: 'allemande',
      params: {'travel': turn},
      reason:
          'the decimals-display sweep uses turn values beyond the taxonomy domain',
    );

    test('renders turn amounts as leading-zero decimals when opted in', () {
      String d(num t) => renderer.render(allemande(t), larks, decimals: true);
      expect(d(0.25), endsWith('0.25'));
      expect(d(0.5), endsWith('0.5'));
      expect(d(0.75), endsWith('0.75'));
      expect(d(1.5), endsWith('1.5'));
      expect(d(1.75), endsWith('1.75'));
    });

    test('whole turns render as plain numbers (no once/twice) in decimals', () {
      expect(
        renderer.render(allemande(1), larks, decimals: true),
        endsWith('1'),
      );
      expect(
        renderer.render(allemande(2), larks, decimals: true),
        endsWith('2'),
      );
      expect(
        renderer.render(allemande(3), larks, decimals: true),
        endsWith('3'),
      );
    });

    test('default (flag off) keeps fraction glyphs / caller words', () {
      expect(renderer.render(allemande(0.75), larks), endsWith('¾'));
      expect(renderer.render(allemande(1), larks), endsWith('once'));
      expect(renderer.render(allemande(2), larks), endsWith('twice'));
      expect(renderer.render(allemande(1.5), larks), endsWith('1½'));
    });

    test('renderSummary honors the decimals flag', () {
      expect(
        renderer.renderSummary(allemande(0.75), larks, decimals: true),
        endsWith('0.75'),
      );
    });

    test('canonical text stays byte-stable (glyphs), never decimal', () {
      // The dedupe/FTS invariant: renderCanonical must not expose decimals.
      expect(renderer.renderCanonical(allemande(0.75)), contains('¾'));
      expect(
        renderer.renderCanonical(allemande(0.75)),
        isNot(contains('0.75')),
      );
      expect(renderer.renderCanonical(allemande(1.5)), contains('1½'));
    });

    test('verbose (spoken) path is unaffected by decimals — Option A', () {
      // decimals is visual-only; the spoken form keeps word fractions even
      // when the flag rides through the same render call.
      final verbose = renderer.renderSummary(
        allemande(0.75),
        larks,
        verbose: true,
        decimals: true,
      );
      expect(verbose, contains('three quarters'));
      expect(verbose, isNot(contains('0.75')));
    });

    test('composes with the merged gate turn fraction (#294)', () {
      final f = Figure(
        move: 'gate',
        params: {
          'pair': 'partners',
          'direction': 'counterclockwise',
          'travel': 0.75,
          'beats': 6,
        },
      );
      expect(
        renderer.render(f, Dialect.canonical, decimals: true),
        'partner gate counterclockwise 0.75',
      );
      // Untouched default keeps the glyph.
      expect(renderer.render(f, Dialect.canonical), endsWith('¾'));
    });

    test('composes with orbit amount', () {
      expect(
        renderer.render(
          Figure(move: 'orbit'),
          Dialect.canonical,
          decimals: true,
        ),
        'role1s orbit clockwise 0.5',
      );
    });

    test('composes with mad_robin turn', () {
      expect(
        renderer.render(
          Figure(move: 'mad_robin', params: {'travel': 1.5}),
          Dialect.canonical,
          decimals: true,
        ),
        'mad robin 1.5 around, role2s in front',
      );
    });
  });

  // Issue #460 — a parser-assumed subject renders a non-authoritative
  // "(assumed)" marker in every DISPLAY path, while the canonical (search/
  // dedupe) render and every explicit-subject figure stay byte-for-byte stable.
  group('assumed-subject marker (#460)', () {
    // Template path (allemande) + base-renderer path (the merged gate).
    Figure allemande({required bool assumed}) => Figure(
      move: 'allemande',
      params: {'who': 'neighbors', 'hand': 'left', 'travel': 1.5},
      assumedSubject: assumed,
    );
    Figure gate({required bool assumed}) => Figure(
      move: 'gate',
      params: {
        'pair': 'partners',
        'direction': 'counterclockwise',
        'travel': 0.75,
      },
      assumedSubject: assumed,
    );

    test('template move: marker follows the subject in every display path', () {
      final f = allemande(assumed: true);
      expect(
        renderer.render(f, Dialect.canonical),
        'neighbor (assumed) allemande left 1½',
      );
      expect(
        renderer.renderSummary(f, Dialect.canonical),
        'neighbor (assumed) allemande left 1½',
      );
      expect(
        renderer.renderVerbose(f, Dialect.canonical),
        'neighbor (assumed) allemande left one and a half times',
      );
    });

    test('base-renderer move (gate): marker follows the subject', () {
      final f = gate(assumed: true);
      expect(
        renderer.render(f, Dialect.canonical),
        'partner (assumed) gate counterclockwise ¾',
      );
      expect(
        renderer.renderSummary(f, Dialect.canonical),
        'partner (assumed) gate counterclockwise ¾',
      );
    });

    test('the marker is dialect-aware — it trails the substituted subject', () {
      // role subject → dialect role term, marker still immediately after it.
      final f = Figure(
        move: 'swing',
        params: {'who': 'role1s'},
        assumedSubject: true,
      );
      expect(renderer.render(f, larks), 'larks (assumed) swing');
      // dancer substitution likewise.
      final dialect = larks.copyWith(dancers: {'neighbors': 'the others'});
      final n = Figure(
        move: 'swing',
        params: {'who': 'neighbors'},
        assumedSubject: true,
      );
      expect(renderer.render(n, dialect), 'the others (assumed) swing');
    });

    test('canonical render NEVER carries the marker (byte-stable index)', () {
      // The dedupe/FTS text must stay identical whether or not the subject was
      // assumed, so an assumed import never forks the search index.
      expect(
        renderer.renderCanonical(allemande(assumed: true)),
        renderer.renderCanonical(allemande(assumed: false)),
      );
      expect(
        renderer.renderCanonical(allemande(assumed: true)),
        'neighbors allemande left 1½',
      );
      expect(
        renderer.renderCanonical(gate(assumed: true)),
        renderer.renderCanonical(gate(assumed: false)),
      );
    });

    test('explicit subject is byte-identical to a marker-free render', () {
      // assumedSubject:false must produce EXACTLY today's output in every path
      // (no regression) — the marker is strictly additive to the assumed case.
      for (final dialect in [Dialect.canonical, larks]) {
        expect(
          renderer.render(allemande(assumed: false), dialect),
          renderer.render(
            Figure(
              move: 'allemande',
              params: {'who': 'neighbors', 'hand': 'left', 'travel': 1.5},
            ),
            dialect,
          ),
        );
        expect(
          renderer.renderVerbose(gate(assumed: false), dialect),
          renderer.renderVerbose(
            Figure(
              move: 'gate',
              params: {
                'pair': 'partners',
                'direction': 'counterclockwise',
                'travel': 0.75,
              },
            ),
            dialect,
          ),
        );
        expect(
          renderer.render(allemande(assumed: false), dialect),
          isNot(contains('(assumed)')),
        );
      }
    });

    test('renderSummary balance splice keeps the marker (box_the_gnat)', () {
      // box_the_gnat places its balance prefix afterWho; the summary splice must
      // not drop the marker the base render already inserted.
      final f = Figure(
        move: 'box_the_gnat',
        params: {'who': 'partners', 'balance': true},
        assumedSubject: true,
      );
      final summary = renderer.renderSummary(f, Dialect.canonical);
      expect(summary, contains('(assumed)'));
      expect(summary, contains('balance'));
    });

    test('marker splices at the true subject even when a custom dialect repeats '
        'the subject word in the move name (indexOf regression #460)', () {
      // A custom move substitution that opens with the subject word would fool
      // a naive line-search into marking the MOVE NAME and leaving the real
      // subject authoritative. box_circulate renders its move name BEFORE the
      // subject, so it is the canonical trap: `moves: {box_circulate:
      // 'partners circulate'}` yields "partners circulate - partners cross …"
      // (the subject is plural: it agrees with "cross"), where a
      // `line.indexOf('partners')` finds the move-name "partners" first.
      final dialect = Dialect(
        name: 'Trap',
        moves: const {'box_circulate': 'partners circulate'},
      );
      final assumed = Figure(
        move: 'box_circulate',
        params: {'who': 'partners', 'hand': 'right'},
        assumedSubject: true,
      );
      final out = renderer.render(assumed, dialect);
      // The move name is intact — the marker did NOT land inside it …
      expect(out, contains('partners circulate -'));
      expect(out, isNot(startsWith('partners (assumed) circulate')));
      // … and the marker trails the ACTUAL subject token instead.
      expect(out, contains('partners (assumed) cross'));
      // Exactly one marker (no residue, no double-marking).
      expect('(assumed)'.allMatches(out).length, 1);

      // The explicit-subject counterpart is unchanged and marker-free.
      final statedOut = renderer.render(
        Figure(
          move: 'box_circulate',
          params: {'who': 'partners', 'hand': 'right'},
        ),
        dialect,
      );
      expect(statedOut, isNot(contains('(assumed)')));
      expect(statedOut, startsWith('partners circulate -'));
    });
  });

  group('global move wording templates', () {
    group('forced slots ({!name})', () {
      Dialect wording(String template) =>
          Dialect.larksRobins.copyWith(moveWordings: {'chain': template});
      Figure chain(String hand) =>
          testFigure(move: 'chain', params: {'who': 'role2s', 'hand': hand});

      test('plain {hand} hides the role-implied hand', () {
        expect(
          renderer.render(chain('right'), wording('{who} {hand} {move}')),
          'robins chain',
        );
      });

      test('{!hand} shows the role-implied hand', () {
        expect(
          renderer.render(chain('right'), wording('{who} {!hand} {move}')),
          'robins right-hand chain',
        );
        expect(
          renderer.render(chain('right'), wording('{who} [{!hand} ]{move}')),
          'robins right-hand chain',
        );
      });

      test(
        '{!hand} still shows a contradicting hand and skips unspecified',
        () {
          expect(
            renderer.render(chain('left'), wording('{who} {!hand} {move}')),
            'robins left-hand chain',
          );
          expect(
            renderer.render(
              testFigure(move: 'chain', params: {'who': 'role2s'}),
              wording('{who} {!hand} {move}'),
            ),
            'robins chain',
          );
        },
      );

      test('{!prefix} shows an alias-pinned param', () {
        // The alias bakes `prefix: meltdown` into its name, so the generic
        // slot pass blanks it; only the forced pass may surface it.
        final dialect = Dialect.canonical.copyWith(
          moveWordings: const {'swing': '{!prefix}'},
        );
        expect(
          renderer.render(Figure(move: 'meltdown_swing'), dialect),
          'meltdown',
        );
      });

      test('canonical text is unchanged', () {
        expect(
          renderer.renderCanonical(chain('right')),
          renderer.renderCanonical(
            testFigure(move: 'chain', params: {'who': 'role2s'}),
          ),
        );
      });

      test('validator and slot analysis accept the bang form', () {
        expect(
          FigureRenderer.isValidMoveWordingTemplate('{who} {!hand} {move}'),
          isTrue,
        );
        for (final bad in ['{!}', '{!!hand}', '{! hand}']) {
          expect(FigureRenderer.isValidMoveWordingTemplate(bad), isFalse);
        }
        expect(
          renderer.moveWordingMissingSlots('chain', '{who} {!hand} {move}'),
          isNot(contains('hand')),
        );
      });
    });

    test('persisted branch registry matches renderer contracts', () {
      for (final entry in kMoveWordingBranchKeys.entries) {
        expect(
          renderer.moveWordingBranchIds(entry.key).toSet(),
          entry.value,
          reason:
              '${entry.key} branch IDs drifted between Dialect and renderer',
        );
        for (final branch in entry.value) {
          expect(
            renderer.moveWordingBranchSlots(entry.key, branch),
            isNotEmpty,
            reason: '${entry.key}/$branch has no renderer slot contract',
          );
        }
      }
    });

    test('legacy wording does not cross parameter branches', () {
      final dialect = Dialect.larksRobins.copyWith(
        moveWordings: const {
          'form_a_long_wave':
              '{subject} dance in to a long wave in the center{balance}',
          'promenade': '{who} {move} {direction} {destination}',
        },
      );

      expect(
        renderer.render(
          Figure(move: 'form_a_long_wave', params: {'in': false, 'out': true}),
          dialect,
        ),
        'larks dance out & balance',
      );
      expect(
        renderer.render(
          Figure(move: 'promenade', params: {'singleFile': true}),
          dialect,
        ),
        'single file promenade across',
      );
    });

    test('circle global wording retains its automatic single-file prefix', () {
      final dialect = Dialect.larksRobins.copyWith(
        moveWordings: const {'circle': '{move} around {direction} {places}'},
      );

      expect(
        renderer.render(
          Figure(
            move: 'circle',
            params: {'singleFile': true, 'direction': 'left', 'places': 4},
          ),
          dialect,
        ),
        'single file circle around left 4 places',
      );
    });

    test('specialized display slots override generic parameter slots', () {
      final dialect = Dialect.larksRobins.copyWith(
        moveWordings: const {'promenade': '{who} {move} {direction} {where}'},
      );

      expect(
        renderer.render(Figure(move: 'promenade'), dialect),
        'partner promenade',
      );
    });

    test('branch templates preserve every conditional wording shape', () {
      final dialect = Dialect.larksRobins.copyWith(
        moveWordingBranches: const {
          'form_a_long_wave': {
            'inOnly': '{subject} IN {balance}',
            'outOnly': '{other} OUT {balance}',
            'inAndOut': '{other} OUT {subject} IN {balance}',
            'neither': '{subject} {move} {balance}',
          },
          'promenade': {
            'ordinary': 'CUSTOM {who} {move} {direction} {where} {destination}',
            'singleFile':
                'CUSTOM {prefix} {move} {direction} {where} {destination}',
          },
        },
      );

      expect(
        renderer.render(Figure(move: 'form_a_long_wave'), dialect),
        'robins IN - balance the wave',
      );
      expect(
        renderer.render(
          Figure(move: 'form_a_long_wave', params: {'in': false, 'out': true}),
          dialect,
        ),
        'larks OUT & balance',
      );
      expect(
        renderer.render(
          Figure(move: 'form_a_long_wave', params: {'in': true, 'out': true}),
          dialect,
        ),
        'larks OUT robins IN - balance the wave',
      );
      expect(
        renderer.render(
          Figure(
            move: 'form_a_long_wave',
            params: {'in': false, 'out': false, 'balance': false},
          ),
          dialect,
        ),
        'robins form a long wave',
      );
      expect(
        renderer.render(
          Figure(move: 'promenade', params: {'singleFile': true}),
          dialect,
        ),
        'CUSTOM single file promenade across',
      );
    });

    test('incomplete guarded branches fail closed at render time', () {
      final incomplete = Dialect.larksRobins.copyWith(
        moveWordingBranches: const {
          'form_a_long_wave': {'outOnly': '{subject} IN'},
          'promenade': {'singleFile': '{move} {direction} {destination}'},
        },
      );

      expect(
        renderer.render(
          Figure(move: 'form_a_long_wave', params: {'in': false, 'out': true}),
          incomplete,
        ),
        'larks dance out & balance',
      );
      expect(
        renderer.render(
          Figure(move: 'promenade', params: {'singleFile': true}),
          incomplete,
        ),
        'single file promenade across',
      );
    });

    test('incomplete guarded branches from JSON fail closed', () {
      final dialect = Dialect.fromJson({
        'name': 'Imported',
        'roles': {
          'role1': {'singular': 'lark'},
          'role2': {'singular': 'robin'},
        },
        'moveWordingBranches': {
          'promenade': {'singleFile': '{move} {direction} {destination}'},
        },
      });

      expect(
        renderer.render(
          Figure(move: 'promenade', params: {'singleFile': true}),
          dialect,
        ),
        'single file promenade across',
      );
    });

    test(
      'branch templates take precedence and summaries use the same gate',
      () {
        final dialect = Dialect.larksRobins.copyWith(
          moveWordings: const {'form_a_long_wave': '{move} legacy'},
          moveWordingBranches: const {
            'form_a_long_wave': {'outOnly': '{other} branch {balance}'},
          },
        );
        final figure = Figure(
          move: 'form_a_long_wave',
          params: {'in': false, 'out': true},
        );

        expect(renderer.render(figure, dialect), 'larks branch & balance');
        expect(
          renderer.renderSummary(figure, dialect),
          'larks branch & balance',
        );
        expect(renderer.renderCanonical(figure), 'role2s form a long wave');
      },
    );

    test('replace display wording with one-pass slot substitution', () {
      final dialect = Dialect(
        name: 'Wording',
        moveWordings: const {'swing': '[{who} ]{move} {unknown}'},
      );
      final figure = Figure(move: 'swing', params: const {'who': 'partners'});
      expect(renderer.render(figure, dialect), 'partner swing');
      expect(renderer.renderVerbose(figure, dialect), 'partner swing');
      expect(renderer.renderSummary(figure, dialect), 'partner swing');
    });

    test('per-dance wording override takes precedence over global wording', () {
      final dialect = Dialect(
        name: 'Wording',
        moveWordings: const {'swing': '{move} globally'},
      );
      final figure = Figure(
        move: 'swing',
        wordingOverride: 'custom local wording',
      );
      expect(renderer.renderSummary(figure, dialect), 'custom local wording');
    });

    test('canonical wording applies to aliases in renderSummary', () {
      final dialect = Dialect(
        name: 'Wording',
        moveWordings: const {'box_the_gnat': '{move} globally'},
      );
      final figure = Figure(
        move: 'swat_the_flea',
        params: const {'balance': true},
      );

      expect(renderer.renderSummary(figure, dialect), 'swat the flea globally');
    });

    test('editor wording slots use canonical alias display templates', () {
      expect(
        renderer.moveWordingTemplate('meltdown_swing'),
        renderer.moveWordingTemplate('swing'),
      );
      expect(
        renderer.moveWordingSlots('meltdown_swing'),
        containsAll({'who', 'prefix', 'move', 'end_facing'}),
      );
    });

    test('hey wording accepts either shoulder slot', () {
      const withShoulder =
          '{who} {article} {where} {length} {move} {shoulder} {until} {ricochets}';
      const withShoulderClause =
          '{who} {article} {where} {length} {move} {shoulder_clause} {until} {ricochets}';
      const withoutEither =
          '{who} {article} {where} {length} {move} {until} {ricochets}';

      expect(renderer.moveWordingSlots('hey'), contains('shoulder'));
      expect(
        renderer.moveWordingSlotLabels('hey', renderer.moveWordingSlots('hey')),
        containsAllInOrder([
          '{length}',
          '{move}',
          '{shoulder}/{shoulder_clause}',
          '{until}',
        ]),
      );
      expect(
        renderer.moveWordingMissingSlots('hey', withShoulder),
        isNot(contains('shoulder_clause')),
      );
      expect(
        renderer.moveWordingMissingSlots('hey', withShoulderClause),
        isNot(contains('shoulder')),
      );
      final missingBoth = renderer.moveWordingMissingSlots(
        'hey',
        withoutEither,
      );
      expect(missingBoth, containsAll({'shoulder', 'shoulder_clause'}));
      expect(
        renderer.moveWordingSlotLabels('hey', missingBoth),
        contains('{shoulder}/{shoulder_clause}'),
      );
    });

    test('legacy hey wording uses the canonical where slot after decoding', () {
      final dialect = Dialect.fromJson({
        'moveWordings': {'hey': '{move} {dir}'},
      });

      expect(
        renderer.render(
          Figure(move: 'hey', params: const {'where': 'along'}),
          dialect,
        ),
        contains('along'),
      );
    });

    test('invalid global wording falls back to existing display output', () {
      final dialect = Dialect(
        name: 'Wording',
        moveWordings: const {'swing': '{who'},
      );
      final figure = Figure(move: 'swing', params: const {'who': 'partners'});
      expect(renderer.render(figure, dialect), 'partner swing');
    });

    test('rejects malformed placeholder names', () {
      expect(FigureRenderer.isValidMoveWordingTemplate('{foo bar}'), isFalse);
    });

    test('nested optional groups render depth-aware', () {
      final dialect = Dialect(
        name: 'Wording',
        moveWordings: const {'swing': '[[{who} ]]{move}'},
      );
      final figure = Figure(move: 'swing', params: const {'who': 'partners'});

      expect(
        FigureRenderer.isValidMoveWordingTemplate('[[{who} ]]{move}'),
        isTrue,
      );
      expect(renderer.render(figure, dialect), 'partner swing');
    });

    test('global wording never changes canonical output', () {
      final figure = Figure(move: 'swing', params: const {'who': 'partners'});
      final dialect = Dialect(
        name: 'Wording',
        moveWordings: const {'swing': 'completely different {move}'},
      );
      expect(renderer.renderCanonical(figure), 'partners swing');
      expect(renderer.render(figure, dialect), 'completely different swing');
    });
  });
}
