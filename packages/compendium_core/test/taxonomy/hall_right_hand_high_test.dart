import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:test/test.dart';

/// The hall ender for right hand high, left hand low, once for each role
/// (contra taxonomy v42, #3191).
///
/// The maintainer (2026-12-22) made plain `rightHandHigh` the middle role1's,
/// so stored dances need no migration, and asked for a second value for the
/// role2, which they named `rightHandHighRole2` (2026-12-23). Both name who raises
/// the hand (2026-12-24).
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

  final role1SameInPlural = Dialect(
    name: 'Sheep/Goats',
    roles: const {
      'role1': RoleTerm('sheep', plural: 'sheep'),
      'role2': RoleTerm('goat'),
    },
  );

  group('display', () {
    for (final (dialect, role1, role2) in [
      (sameInPlural, 'goat', 'sheep'),
      (role1SameInPlural, 'sheep', 'goat'),
      (Dialect.canonical, 'role1', 'role2'),
      (Dialect.larksRobins, 'lark', 'robin'),
      (Dialect.leadsFollows, 'lead', 'follow'),
    ]) {
      for (final (ender, term) in [
        ('rightHandHigh', role1),
        ('rightHandHighRole2', role2),
      ]) {
        test('$ender names the raiser in ${dialect.name}', () {
          expect(
            renderer.renderSummary(hall('down_the_hall', ender), dialect),
            'down the hall and $term right hand high, left hand low',
          );
          expect(
            FigureRenderer.choiceWords(ender, dialect),
            '$term right hand high',
          );
        });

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

    test('a wording condition offers both enders in the dialect\'s '
        'words, and still reads the tokens\' own', () {
      final ender = renderer
          .moveWordingVocabulary('down_the_hall', Dialect.larksRobins)
          .names
          .firstWhere((n) => n.name == 'ender');
      for (final (token, word, own) in [
        ('rightHandHigh', 'lark right hand high', 'right hand high'),
        (
          'rightHandHighRole2',
          'robin right hand high',
          'right hand high role2',
        ),
      ]) {
        final value = ender.values.firstWhere((v) => v.value == token);
        expect(value.word, word);
        expect(value.alsoWords, contains(own));
      }
    });

    test('the canonical render does not change', () {
      // Like every hall ender, display-only: no FTS or dedupe change.
      for (final ender in ['rightHandHigh', 'rightHandHighRole2']) {
        expect(
          renderer.renderCanonical(hall('up_the_hall', ender)),
          renderer.renderCanonical(hall('up_the_hall', 'none')),
        );
      }
    });
  });
}
