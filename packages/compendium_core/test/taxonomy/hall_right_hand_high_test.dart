import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:test/test.dart';

/// The hall ender for right hand high, left hand low, once for each role
/// (contra taxonomy v42, #3191).
///
/// The maintainer (2026-12-22) made plain `rightHandHigh` the middle role1's,
/// so stored dances need no migration, and asked for a second value for the
/// role2, which they named `rightHandHighRole2` (2026-12-23).
void main() {
  final tax = contraTaxonomy;
  final renderer = FigureRenderer(tax);

  Figure hall(String move, String ender) =>
      testFigure(move: move, params: {'ender': ender, 'beats': 8});

  for (final move in hallMoveIds) {
    test('$move offers both enders and validates with each', () {
      final choices = tax.resolve(move)!.params['ender']!.choices;
      for (final ender in ['rightHandHigh', 'rightHandHighRole2']) {
        expect(choices, contains(ender));
        expect(tax.validateFigure(hall(move, ender)), isEmpty);
      }
    });
  }

  // A role term may be the same in singular and plural (`Dialect.validate`).
  final sameInPlural = Dialect(
    name: 'Goats/Sheep',
    roles: const {
      'role1': RoleTerm('goat'),
      'role2': RoleTerm('sheep', plural: 'sheep'),
    },
  );

  group('display', () {
    for (final (dialect, term) in [
      (sameInPlural, 'sheep'),
      (Dialect.canonical, 'role2'),
      (Dialect.larksRobins, 'robin'),
      (Dialect.leadsFollows, 'follow'),
    ]) {
      test('the role2 ender names the raiser in ${dialect.name}', () {
        expect(
          renderer.renderSummary(
            hall('down_the_hall', 'rightHandHighRole2'),
            dialect,
          ),
          'down the hall and middle $term right hand high, left hand low',
        );
        expect(
          FigureRenderer.choiceWords('rightHandHighRole2', dialect),
          'middle $term right hand high',
        );
      });

      for (final ender in ['rightHandHigh', 'rightHandHighRole2']) {
        test('$ender reads back in ${dialect.name}', () {
          final text = renderer.renderSummary(
            hall('up_the_hall', ender),
            dialect,
          );
          final read = parseFreeTextFigureEntry(text, dialect: dialect).single;
          expect(read.move, 'up_the_hall', reason: text);
          expect(read.params['ender'], ender, reason: text);
          expect(read.note, isNull, reason: text);
        });
      }
    }

    test('the plain ender keeps ContraDB\'s wording', () {
      expect(
        renderer.renderSummary(
          hall('down_the_hall', 'rightHandHigh'),
          Dialect.larksRobins,
        ),
        'down the hall and right hand high, left hand low',
      );
    });

    test('a wording condition offers the role2 ender in the dialect\'s '
        'words, and still reads the token\'s own', () {
      final ender = renderer
          .moveWordingVocabulary('down_the_hall', Dialect.larksRobins)
          .names
          .firstWhere((n) => n.name == 'ender');
      final value = ender.values.firstWhere(
        (v) => v.value == 'rightHandHighRole2',
      );
      expect(value.word, 'middle robin right hand high');
      expect(value.alsoWords, contains('right hand high role2'));
    });

    test('the canonical render does not change', () {
      // Like every hall ender, display-only: no FTS or dedupe change.
      expect(
        renderer.renderCanonical(hall('up_the_hall', 'rightHandHighRole2')),
        renderer.renderCanonical(hall('up_the_hall', 'none')),
      );
    });
  });
}
