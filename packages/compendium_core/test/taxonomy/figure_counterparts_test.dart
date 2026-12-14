import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:test/test.dart';

Figure _f(String move, [Map<String, Object?> params = const {}]) =>
    testFigure(move: move, params: params);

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

    test('an English dance\'s taxonomy already resolves contra figures', () {
      expect(
        counterparts.figureTaxonomy(DanceForm.ecd),
        same(shippedTaxonomies.forForm(DanceForm.ecd)),
      );
    });

    test('square calls stay out of contra and English dances (§4.8)', () {
      expect(
        counterparts.figureTaxonomy(DanceForm.contra).resolve('sq_promenade'),
        isNull,
      );
      expect(
        counterparts.figureTaxonomy(DanceForm.square),
        same(shippedTaxonomies.forForm(DanceForm.square)),
      );
    });
  });

  group('isLabelledBorrowing', () {
    test('only a borrowed contra or English figure with no counterpart', () {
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
      expect(
        counterparts.isLabelledBorrowing('sq_promenade', DanceForm.contra),
        isFalse,
      );
      expect(
        counterparts.isLabelledBorrowing('ecd_siding', DanceForm.square),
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
