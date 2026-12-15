import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:test/test.dart';

Figure _f(String move, [Map<String, Object?> params = const {}]) =>
    testFigure(move: move, params: params);

/// A stand-in for ECD's own taxonomy: a circle, which contra's circle
/// stands for, and a siding, which contra has nothing like (ADR-010 §1.2),
/// each with an alias whose own name matches no contra figure. Every
/// shipped contra and ECD alias's target has a counterpart, so the
/// unshadowed case needs one of its own.
final _ecdWithAliases = Taxonomy(
  version: 1,
  form: DanceForm.ecd,
  moves: const [
    MoveDef(id: 'ecd_circle', displayName: 'circle', renderTemplate: '{move}'),
    MoveDef(id: 'ecd_siding', displayName: 'siding', renderTemplate: '{move}'),
  ],
  aliases: const [
    MoveAlias(
      id: 'ecd_go_round_hands',
      displayName: 'go round hands',
      targetMove: 'ecd_circle',
    ),
    MoveAlias(
      id: 'ecd_side_by_side',
      displayName: 'side by side',
      targetMove: 'ecd_siding',
    ),
  ],
);

void main() {
  final counterparts = shippedCounterparts;

  group('the shipped tables', () {
    test('every source and twin is a figure of its table\'s form', () {
      // The constructor checks this; a shipped table that broke it would
      // throw when [shippedCounterparts] is first read.
      expect(FigureCounterparts.new, returnsNormally);
      for (final table in counterparts.twinTables) {
        for (final MapEntry(key: source, value: twin) in table.twins.entries) {
          expect(shippedTaxonomies.formOfMoveId(source), table.from);
          expect(shippedTaxonomies.formOfMoveId(twin.id), table.to);
        }
      }
    });

    test('a source has at most one twin in each other form', () {
      // One table per pair of forms, keyed by source, so a second table for
      // the same pair is the only way to give a source two twins.
      expect(
        () => FigureCounterparts(
          twinTables: [
            contraToEcdTwins,
            const FigureTwinTable(
              from: DanceForm.contra,
              to: DanceForm.ecd,
              twins: {'circle': FigureTwin('ecd_star', {})},
            ),
          ],
        ),
        throwsArgumentError,
      );
    });

    test('a table must map one form to another, and name real figures', () {
      expect(
        () => FigureCounterparts(
          twinTables: const [
            FigureTwinTable(from: DanceForm.ecd, to: DanceForm.ecd, twins: {}),
          ],
        ),
        throwsArgumentError,
      );
      expect(
        () => FigureCounterparts(
          twinTables: const [
            FigureTwinTable(
              from: DanceForm.contra,
              to: DanceForm.ecd,
              twins: {'circle': FigureTwin('ecd_no_such_figure', {})},
            ),
          ],
        ),
        throwsArgumentError,
      );
      expect(
        () => FigureCounterparts(
          twinTables: const [
            FigureTwinTable(
              from: DanceForm.contra,
              to: DanceForm.ecd,
              // A source of the wrong form.
              twins: {'ecd_circle': FigureTwin('ecd_star', {})},
            ),
          ],
        ),
        throwsArgumentError,
      );
    });

    test('the listed pairs are exactly these', () {
      // An addition or removal is a deliberate change to this list (ADR-010
      // §4.6; the square pairs, ADR-010 §9 "Squares joining borrowing").
      expect(listedFigurePairs.toSet(), {
        ('figure_8', 'ecd_figure_eight'),
        ('hey', 'ecd_hey_for_four'),
        ('allemande', 'sq_hand_turn'),
        ('balance_the_ring', 'sq_balance'),
        ('sq_do_si_do', 'ecd_back_to_back'),
        ('sq_hey', 'ecd_hey_for_four'),
        ('sq_pass_by', 'ecd_pass_through'),
      });
      expect(listedFigurePairs, hasLength(7));
    });

    test("square's pass by is shadowed in an English dance, which has a pass "
        'through of its own (the maintainer, 14 December 2026, #2903)', () {
      final c = shippedCounterparts;
      // Control: contra's pass by, an alias of its pass through, already
      // stands for both square calls, and English's pass through is
      // square's pass through's namesake.
      expect(c.counterpartsOf('pass_by', DanceForm.square), {
        'sq_pass_by',
        'sq_pass_through',
      });
      expect(c.isShadowed('ecd_pass_through', DanceForm.square), isTrue);
      expect(c.counterpartsOf('sq_pass_by', DanceForm.ecd), {
        'ecd_pass_through',
      });
      expect(c.isShadowed('sq_pass_by', DanceForm.ecd), isTrue);
      // A contra dance is unaffected: contra's pass by stood for it already.
      expect(c.isShadowed('sq_pass_by', DanceForm.contra), isTrue);
    });

    test('the listed pairs do not change the twin tables\' fingerprint', () {
      // A changed fingerprint reruns a persisted upgrade over the collection
      // (ADR-010 §9 step 5); a listed pair maps no values, so it must not
      // feed it.
      expect(
        twinTablesFingerprint(
          FigureCounterparts(listedPairs: const []).twinTables,
        ),
        shippedTwinTablesFingerprint,
      );
    });

    test('a listed pair holds figures of two forms that exist', () {
      expect(
        () => FigureCounterparts(listedPairs: const [('circle', 'star')]),
        throwsArgumentError,
      );
      expect(
        () => FigureCounterparts(listedPairs: const [('hey', 'ecd_no_hey')]),
        throwsArgumentError,
      );
    });
  });

  group('isBorrowed', () {
    test('a shipped figure of another form is borrowed', () {
      expect(counterparts.isBorrowed('ecd_siding', DanceForm.contra), isTrue);
      expect(counterparts.isBorrowed('mad_robin', DanceForm.ecd), isTrue);
    });

    test('a figure of the dance\'s own form is not', () {
      expect(counterparts.isBorrowed('mad_robin', DanceForm.contra), isFalse);
      expect(counterparts.isBorrowed('ecd_siding', DanceForm.ecd), isFalse);
      // A square dance takes contra's stand still as its placeholder.
      expect(
        counterparts.isBorrowed(standStillMove, DanceForm.square),
        isFalse,
      );
      // Every form's new dance starts with stand still rows.
      expect(counterparts.isBorrowed(standStillMove, DanceForm.ecd), isFalse);
      expect(
        counterparts.isLabelledBorrowing(standStillMove, DanceForm.ecd),
        isFalse,
      );
    });

    test('a custom line, a container or an unknown ID is never borrowed', () {
      expect(counterparts.isBorrowed(customMove, DanceForm.ecd), isFalse);
      expect(
        counterparts.isBorrowed('ecd_not_a_figure', DanceForm.contra),
        isFalse,
      );
      expect(counterparts.isBorrowed('meanwhile', DanceForm.ecd), isFalse);
    });
  });

  group('counterpartsOf', () {
    test(
      'a namesake and a twin shadow a contra circle in an English dance',
      () {
        expect(
          counterparts.counterpartsOf('circle', DanceForm.ecd),
          contains('ecd_circle'),
        );
      },
    );

    test('a twin of another name shadows only in its own form\'s dances', () {
      // ECD's hand turn stands for contra's allemande in English dances...
      expect(
        counterparts.counterpartsOf('allemande', DanceForm.ecd),
        contains('ecd_hand_turn'),
      );
      // ...but the contra-to-ECD table does not make contra's allemande
      // stand for ECD's hand turn in contra dances.
      expect(
        counterparts.counterpartsOf('ecd_hand_turn', DanceForm.contra),
        isNot(contains('allemande')),
      );
    });

    test('a listed pair shadows both ways', () {
      expect(
        counterparts.counterpartsOf('figure_8', DanceForm.ecd),
        contains('ecd_figure_eight'),
      );
      expect(
        counterparts.counterpartsOf('ecd_figure_eight', DanceForm.contra),
        contains('figure_8'),
      );
      expect(counterparts.isShadowed('hey', DanceForm.ecd), isTrue);
      expect(
        counterparts.isShadowed('ecd_hey_for_four', DanceForm.contra),
        isTrue,
      );
    });

    test('the square listed pairs shadow both ways', () {
      // Contra's allemande and square's hand turn.
      expect(
        counterparts.counterpartsOf('sq_hand_turn', DanceForm.contra),
        contains('allemande'),
      );
      expect(
        counterparts.counterpartsOf('allemande', DanceForm.square),
        contains('sq_hand_turn'),
      );
      // Contra's balance the ring (an alias of its balance) and square's
      // balance.
      expect(
        counterparts.counterpartsOf('sq_balance', DanceForm.contra),
        contains('balance_the_ring'),
      );
      expect(
        counterparts.counterpartsOf('balance_the_ring', DanceForm.square),
        contains('sq_balance'),
      );
      // Square's dosido and hey, and ECD's back to back and hey for four.
      expect(
        counterparts.counterpartsOf('sq_do_si_do', DanceForm.ecd),
        contains('ecd_back_to_back'),
      );
      expect(
        counterparts.counterpartsOf('ecd_back_to_back', DanceForm.square),
        contains('sq_do_si_do'),
      );
      expect(
        counterparts.counterpartsOf('sq_hey', DanceForm.ecd),
        contains('ecd_hey_for_four'),
      );
      expect(
        counterparts.counterpartsOf('ecd_hey_for_four', DanceForm.square),
        contains('sq_hey'),
      );
    });

    test('an alias follows its target (#2903, decision 3)', () {
      // Contra's pass by is an alias of its pass through, which ECD's pass
      // through stands for in English dances: so it stands for the pass by.
      expect(
        shippedTaxonomies
            .ownTaxonomy(DanceForm.contra)!
            .aliases['pass_by']
            ?.targetMove,
        'pass_through',
      );
      expect(
        counterparts.counterpartsOf('pass_by', DanceForm.ecd),
        contains('ecd_pass_through'),
      );
      expect(counterparts.isShadowed('pass_by', DanceForm.ecd), isTrue);
      // With no tables or pairs, still by its target's namesake.
      final byName = FigureCounterparts(
        twinTables: const [],
        listedPairs: const [],
      );
      expect(byName.isShadowed('pass_by', DanceForm.ecd), isTrue);
    });

    test('an alias whose target has no counterpart is not shadowed', () {
      final aliased = FigureCounterparts(
        registry: TaxonomyRegistry(
          base: contraTaxonomy,
          forms: [_ecdWithAliases],
        ),
        twinTables: const [],
        listedPairs: const [],
      );
      // Nothing stands for the one alias, nor its target...
      expect(aliased.isShadowed('ecd_siding', DanceForm.contra), isFalse);
      expect(aliased.isShadowed('ecd_side_by_side', DanceForm.contra), isFalse);
      expect(
        aliased.isLabelledBorrowing('ecd_side_by_side', DanceForm.contra),
        isTrue,
      );
      // ...while (the control) its target's namesake stands for the other.
      expect(aliased.counterpartsOf('ecd_go_round_hands', DanceForm.contra), {
        'circle',
      });
    });

    test('a figure with no counterpart is not shadowed', () {
      // Contra has no siding (ADR-010 §1.2).
      expect(counterparts.isShadowed('ecd_siding', DanceForm.contra), isFalse);
    });

    test('a figure of the dance\'s own form has no counterpart', () {
      expect(counterparts.counterpartsOf('circle', DanceForm.contra), isEmpty);
    });

    test('names compare as glossary names do, keywords do not count', () {
      // Contra's roll away and ECD's rollaway share only a display name (the
      // ID stems differ), so with no tables only the name links them.
      final byName = FigureCounterparts(
        twinTables: const [],
        listedPairs: const [],
      );
      expect(
        byName.counterpartsOf('roll_away', DanceForm.ecd),
        contains('ecd_rollaway'),
      );
      expect(byName.isShadowed('allemande', DanceForm.ecd), isFalse);
    });
  });

  group('fullTwin', () {
    test('a contra figure a twin maps fully, in an English dance', () {
      final twin = counterparts.fullTwin(
        _f('allemande', {'who': 'neighbors', 'hand': 'right', 'beats': 8}),
        DanceForm.ecd,
      );
      expect(twin?.move, 'ecd_hand_turn');
      expect(twin?.params['who'], ['neighbors']);
      expect(twin?.params['hand'], 'right');
    });

    // Contra v41 (#3022): a circle or star that names who does it keeps that
    // in an English dance, instead of mapping to a figure that cannot say so.
    for (final move in ['circle', 'star']) {
      test('a $move by some dancers maps to the ECD $move with them', () {
        final twin = counterparts.fullTwin(
          _f(move, {'who': 'role1s', 'beats': 8}),
          DanceForm.ecd,
        );
        expect(twin?.move, 'ecd_$move');
        expect(twin?.params['who'], ['role1s']);
      });
    }

    test('never in a dance of the figure\'s own form', () {
      expect(
        counterparts.fullTwin(
          _f('allemande', {'hand': 'right'}),
          DanceForm.contra,
        ),
        isNull,
      );
    });

    test('not when the twin cannot hold a stored value', () {
      expect(
        counterparts.fullTwin(
          _f('roll_away', {'halfSashay': false}),
          DanceForm.ecd,
        ),
        isNull,
      );
    });

    test('not for a figure with no twin', () {
      expect(counterparts.fullTwin(_f('mad_robin'), DanceForm.ecd), isNull);
      expect(counterparts.fullTwin(_f('ecd_siding'), DanceForm.contra), isNull);
    });

    test('an ECD-to-contra twin carries a one-dancer list as that dancer', () {
      final withCopy = FigureCounterparts(
        twinTables: const [
          FigureTwinTable(
            from: DanceForm.ecd,
            to: DanceForm.contra,
            twins: {
              'ecd_swing': FigureTwin('swing', {'who', 'beats'}),
            },
          ),
        ],
      );
      final twin = withCopy.fullTwin(
        _f('ecd_swing', {
          'who': ['partners'],
          'beats': 8,
        }),
        DanceForm.contra,
      );
      expect(twin?.move, 'swing');
      expect(twin?.params['who'], 'partners');
      expect(withCopy.isShadowed('ecd_swing', DanceForm.contra), isTrue);
    });
  });

  group('figureTaxonomy', () {
    test(
      'a contra dance\'s rows resolve English figures by their home form',
      () {
        final taxonomy = counterparts.figureTaxonomy(DanceForm.contra);
        expect(taxonomy.form, DanceForm.contra);
        expect(taxonomy.resolve('ecd_siding'), isNotNull);
        expect(taxonomy.resolve('swing'), isNotNull);
        // Its own figures come first: a lookup by name finds contra's circle.
        expect(taxonomy.moves.keys.first, contraTaxonomy.moves.keys.first);
      },
    );

    test('an English dance\'s taxonomy resolves contra figures and square '
        'calls, its own first', () {
      final taxonomy = counterparts.figureTaxonomy(DanceForm.ecd);
      expect(taxonomy.form, DanceForm.ecd);
      expect(taxonomy.resolve('swing'), isNotNull);
      expect(taxonomy.resolve('sq_promenade'), isNotNull);
      expect(
        taxonomy.moves.keys.first,
        shippedTaxonomies.forForm(DanceForm.ecd).moves.keys.first,
      );
    });

    test('square calls resolve in contra and English dances, and contra and '
        'English figures in square dances (ADR-010 §9, the flip)', () {
      for (final form in [DanceForm.contra, DanceForm.ecd]) {
        expect(
          counterparts.figureTaxonomy(form).resolve('sq_promenade'),
          isNotNull,
          reason: form.name,
        );
      }
      final square = counterparts.figureTaxonomy(DanceForm.square);
      expect(square.form, DanceForm.square);
      expect(square.resolve('ecd_siding'), isNotNull);
      expect(square.resolve('mad_robin'), isNotNull);
      // Its own figures come first.
      expect(
        square.moves.keys.first,
        shippedTaxonomies.ownTaxonomy(DanceForm.square)!.moves.keys.first,
      );
      // Before the flip a square dance's was its own form's alone.
      expect(
        FigureCounterparts(
          borrowingForms: {DanceForm.contra, DanceForm.ecd},
        ).figureTaxonomy(DanceForm.square),
        same(shippedTaxonomies.forForm(DanceForm.square)),
      );
    });
  });

  group('isLabelledBorrowing', () {
    test('a borrowed figure of any form with no counterpart in the dance\'s '
        'form, squares included (ADR-010 §4.5, §9)', () {
      expect(
        counterparts.isLabelledBorrowing('ecd_siding', DanceForm.contra),
        isTrue,
      );
      // Shadowed by contra's namesake: it stands on its own.
      expect(
        counterparts.isLabelledBorrowing('ecd_circle', DanceForm.contra),
        isFalse,
      );
      expect(
        counterparts.isLabelledBorrowing('swing', DanceForm.contra),
        isFalse,
      );
      // A square call contra has a counterpart for stands on its own; one
      // with none, and an English figure in a square dance, is labelled.
      expect(counterparts.isShadowed('sq_promenade', DanceForm.contra), isTrue);
      expect(
        counterparts.isLabelledBorrowing('sq_promenade', DanceForm.contra),
        isFalse,
      );
      expect(
        counterparts.isShadowed('sq_grand_square', DanceForm.contra),
        isFalse,
      );
      expect(
        counterparts.isLabelledBorrowing('sq_grand_square', DanceForm.contra),
        isTrue,
      );
      expect(
        counterparts.isLabelledBorrowing('ecd_siding', DanceForm.square),
        isTrue,
      );
      // Contra's stand still, the placeholder of every form, is no borrowing.
      expect(
        counterparts.isLabelledBorrowing('stand_still', DanceForm.square),
        isFalse,
      );
      // Before the flip neither was labelled.
      final contraAndEnglish = FigureCounterparts(
        borrowingForms: {DanceForm.contra, DanceForm.ecd},
      );
      expect(
        contraAndEnglish.isLabelledBorrowing(
          'sq_grand_square',
          DanceForm.contra,
        ),
        isFalse,
      );
      expect(
        contraAndEnglish.isLabelledBorrowing('ecd_siding', DanceForm.square),
        isFalse,
      );
      // Both ways: a contra figure English has nothing like, in an English
      // dance, is labelled too.
      expect(
        counterparts.isLabelledBorrowing('give_and_take', DanceForm.ecd),
        isTrue,
      );
    });
  });

  // One rule for a contra count in an English dance's bars, which twinOf
  // and the editor's change of Type (#2903) both count by.
  group('contraCountInBars', () {
    test('keeps a contra count\'s bars in the dance\'s beats per bar', () {
      expect(contraBeatsPerBar, 2);
      expect(contraCountInBars(2, 3), 3);
      expect(contraCountInBars(8, 3), 12);
      expect(contraCountInBars(2, 2), 2);
      expect(contraCountInBars(8, 4), 16);
      expect(contraCountInBars(4, 1), 2);
    });

    test('is null where the bars are no whole number of beats', () {
      expect(contraCountInBars(1, 3), isNull);
      expect(contraCountInBars(3, 3), isNull);
      expect(contraCountInBars(3, 1), isNull);
    });

    test('is the count twinOf gives an unstated count', () {
      for (final perBar in [1, 2, 3, 4, 6, 9]) {
        final twin = shippedCounterparts.fullTwin(
          Figure(move: 'circle'),
          DanceForm.ecd,
          beatsPerBar: perBar,
        );
        final usual = shippedTaxonomies
            .forForm(DanceForm.ecd)
            .effectiveParams(Figure(move: 'ecd_circle'))['beats'];
        final expected = contraCountInBars(8, perBar);
        expect(
          twin?.params['beats'] ?? usual,
          expected,
          reason: 'a contra circle, 8 beats, in a bar of $perBar',
        );
      }
    });
  });
}
