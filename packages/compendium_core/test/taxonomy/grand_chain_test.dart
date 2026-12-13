import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:test/test.dart';

/// `grand_chain` (contra taxonomy v41, #2950): The Caller's Box's grand chain,
/// CALLERLAB Mainstream's Four [role2s] Chain (21.b). More than two couples
/// face into a ring; one role stars in the middle and is courtesy turned by
/// someone new. It shares its name with ECD's `ecd_grand_chain`, a different movement
/// counted in changes.
///
/// Lines are verbatim from The Caller's Box (the corpus at
/// `test/imports/fixtures/figure_text_corpus.txt`, or its glossary's samples)
/// unless marked otherwise.
void main() {
  final tax = contraTaxonomy;

  List<Figure> parse(String line) =>
      parseFigureLines(line, beats: 8, frontEnd: tcbFigureFrontEnd);

  group('the move', () {
    test('names who and how many places', () {
      final def = tax.moves['grand_chain']!;
      expect(def.displayName, 'grand chain');
      expect(
        {
          for (final MapEntry(:key, :value) in def.params.entries)
            key: (value.kind, value.defaultValue),
        },
        {
          'who': (ParamKind.dancerSet, 'role2s'),
          'places': (ParamKind.places, 2),
          'beats': (ParamKind.beats, 8),
        },
      );
      expect(def.params['who']!.choices, ['role1s', 'role2s']);
      expect(def.params['places']!.placesMax, 3);
      expect(def.goodBeats, [8, 10]);
    });

    // invalid-fixture: probes who's and places' domains on purpose
    test('takes a role, and up to three places', () {
      bool valid(Map<String, Object?> params) => !tax
          .validateFigure(Figure(move: 'grand_chain', params: params))
          .any((i) => i.severity == ValidationSeverity.error);
      expect(valid({'who': 'role1s'}), isTrue);
      expect(valid({'who': 'partners'}), isFalse);
      expect(valid({'places': 3}), isTrue);
      expect(valid({'places': 4}), isFalse);
    });

    test('is in the glossary, with a definition', () {
      expect(contraFigureDefinitions['grand_chain'], isNotNull);
      expect(
        figureGlossaryEntries(tax).map((e) => e.id),
        contains('grand_chain'),
      );
    });

    test('renders who, the move and its places', () {
      final figure = testFigure(
        move: 'grand_chain',
        params: {'who': 'role1s', 'places': 3},
      );
      expect(
        FigureRenderer(tax).renderCanonical(figure),
        'role1s grand chain 3 places',
      );
    });
  });

  group('The Caller\'s Box', () {
    for (final (line, note) in const [
      ('Robins grand chain to Partner', 'to partner'),
      ('Robins grand chain (to opposite/Corner 2)', 'to opposite/Corner 2'),
      (
        'Robins grand chain (leave current Lark, skip one Lark, courtesy turn '
            'next Lark)',
        'leave current role1, skip one role1, courtesy turn next role1',
      ),
      ('Robins grand chain (with Opposite)', 'with Opposite'),
    ]) {
      test('"$line" is the role2s\' grand chain', () {
        final figure = parse(line).single;
        expect(figure.move, 'grand_chain');
        expect(figure.params, {'who': 'role2s', 'beats': 8});
        expect(figure.note, note);
      });
    }

    test('the glossary\'s wording, with a role between the words', () {
      // Mutation caught: dropping `grand <role> chain` leaves these custom.
      final plain = parse('Grand ladies chain to corner C2').single;
      expect(plain.move, 'grand_chain');
      expect(plain.params, {'who': 'role2s', 'beats': 8});
      expect(plain.note, 'to corner C2');

      final onePlace = parse('Grand ladies chain one place to corner C2');
      expect(onePlace.single.move, 'grand_chain');
      expect(onePlace.single.params, {
        'who': 'role2s',
        'places': 1,
        'beats': 8,
      });
      expect(onePlace.single.note, 'to corner C2');
    });

    test('the role1s\' grand chain, from the glossary', () {
      // The glossary's "Grand gents chain": the mirror image, by the left.
      final figure = parse('Grand gents chain to partner').single;
      expect(figure.move, 'grand_chain');
      expect(figure.params, {'who': 'role1s', 'beats': 8});
      expect(figure.note, 'to partner');
    });

    test('a numbered neighbour after the target is kept in the note', () {
      // Invented line. Mutation caught: dropping the number leaves it over.
      final figure = parse('Robins grand chain to neighbor N2').single;
      expect(figure.move, 'grand_chain');
      expect(figure.note, 'to neighbor n2');
    });

    test('a count of places is read', () {
      // Invented lines.
      for (final (line, who, places) in const [
        ('Larks grand chain three places', 'role1s', 3),
        ('Robins grand chain 2 places', 'role2s', 2),
      ]) {
        final figure = parse(line).single;
        expect(figure.move, 'grand_chain', reason: line);
        expect(figure.params, {
          'who': who,
          'places': places,
          'beats': 8,
        }, reason: line);
      }
    });

    test('no role leaves who to the taxonomy default', () {
      final figure = parse('Grand chain').single;
      expect(figure.move, 'grand_chain');
      expect(figure.params, {'beats': 8});
    });

    test('a bare opposite or corner target is kept in the note', () {
      // Invented lines: the glossary's default goes to the opposite.
      // Mutation caught: dropping the corner and opposite words leaves them
      // over.
      for (final (line, note) in const [
        ('Robins grand chain to opposite', 'to opposite'),
        ('Grand ladies chain one place to corner', 'to corner'),
      ]) {
        final figure = parse(line).single;
        expect(figure.move, 'grand_chain', reason: line);
        expect(figure.note, note, reason: line);
      }
    });

    for (final (line, note) in const [
      ('Robins grand chain, form ring of 8', 'form ring of 8'),
      (
        'Robins grand chain (leave current Lark, skip one Lark, courtesy turn '
            'next Lark), with New Partner',
        'leave current role1, skip one role1, courtesy turn next role1; '
            'with New Partner',
      ),
    ]) {
      test('"$line" keeps its comma tail as the note', () {
        // Mutation caught: without `_tcbGrandChainTail` these stay custom.
        final figure = parse(line).single;
        expect(figure.move, 'grand_chain');
        expect(figure.params, {'who': 'role2s', 'beats': 8});
        expect(figure.note, note);
      });
    }

    test('a comma tail after a target or a count is kept too', () {
      // Invented lines.
      for (final (line, note) in const [
        (
          'Robins grand chain to Partner, form ring of 8',
          'to partner; form ring of 8',
        ),
        ('Robins grand chain two places, form ring of 8', 'form ring of 8'),
        // A closing full stop is left out of the note.
        ('Robins grand chain, with new partner.', 'with new partner'),
        (
          'Robins grand chain to corner C2, form ring of 8',
          'to corner C2; form ring of 8',
        ),
      ]) {
        final figure = parse(line).single;
        expect(figure.move, 'grand_chain', reason: line);
        expect(figure.note, note, reason: line);
      }
    });

    for (final line in const [
      // Invented: not a role, too many places, a count that disagrees with
      // its noun, another figure after it, with and without a comma, and a
      // tail with a bracket.
      'Partners grand chain',
      'Robins grand chain four places',
      'Robins grand chain one places',
      'Robins grand chain and swing',
      'Robins grand chain, swing partner',
      'Robins grand chain, form ring (of 8)',
      // Invented tails that name a figure without reading as one, or open
      // with an amount: kept as a note, they would hide it.
      'Robins grand chain, and swing',
      'Robins grand chain, then partner swing',
      'Robins grand chain, promenade home',
      'Robins grand chain, all promenade',
      'Robins grand chain, Robins chain back',
      'Robins grand chain, give and take',
      'Robins grand chain, 4 places',
      'Robins grand chain, 3/4',
      // Comma tails from elsewhere in the corpus, each a figure the grammar
      // reads, and other figure or amount words no move name covers. Only
      // a ring or a with-whom tail is a note.
      'Robins grand chain, slide Right',
      'Robins grand chain, Right and left through',
      'Robins grand chain, Larks alle L 1/2',
      'Robins grand chain, make wave of 4',
      'Robins grand chain, Robins pass Left',
      'Robins grand chain, pass thru',
      'Robins grand chain, figure eight',
      'Robins grand chain, turn around',
      'Robins grand chain, circles left',
      'Robins grand chain, twice',
      'Robins grand chain, halfway',
      'Robins grand chain, with partner swing',
    ]) {
      test('"$line" stays custom', () {
        expect(parse(line).single.isCustom, isTrue);
      });
    }
  });

  group('free-text entry', () {
    test('reads back its own canonical text', () {
      final figure = parseFreeTextFigureEntry(
        'role1s grand chain 3 places',
      ).single;
      expect(figure.move, 'grand_chain');
      expect(figure.params, {'who': 'role1s', 'places': 3});
    });
  });

  test('as a modifier side it reads as doing a grand chain', () {
    // Mutation caught: without its explicit gerund it reads "grand chaining".
    final figure = Figure.modifier(
      figures: [
        Figure(move: 'swing'),
        Figure(move: 'grand_chain', params: {'who': 'role2s'}),
      ],
      beats: 16,
    );
    expect(
      FigureRenderer(tax).renderSummary(figure, Dialect.canonical),
      contains('doing a grand chain'),
    );
  });

  group('Re-check unrecognized figures', () {
    test('reads a Caller\'s Box line imported before v41', () {
      final stored = Figure(
        move: 'custom',
        params: {'text': 'role2s grand chain to Partner', 'beats': 8},
        customOrigin: CustomOrigin.importGap,
      );
      final outcome = reparseImportGapFigures(
        [stored],
        taxonomy: tax,
        source: ProvenanceSource.callersbox,
      );
      expect(outcome.upgradedCount, 1);
      final figure = outcome.figures.single;
      expect(figure.move, 'grand_chain');
      expect(figure.params, {'who': 'role2s', 'beats': 8});
      expect(figure.note, 'to partner');
    });

    test('reads a comma tail as the note', () {
      final stored = Figure(
        move: 'custom',
        params: {'text': 'role2s grand chain, form ring of 8', 'beats': 8},
        customOrigin: CustomOrigin.importGap,
      );
      final outcome = reparseImportGapFigures(
        [stored],
        taxonomy: tax,
        source: ProvenanceSource.callersbox,
      );
      expect(outcome.upgradedCount, 1);
      expect(outcome.figures.single.move, 'grand_chain');
      expect(outcome.figures.single.note, 'form ring of 8');
    });
  });

  group('ECD\'s grand chain (ADR-010)', () {
    final counterparts = shippedCounterparts;

    test('the two are namesakes, so each shadows the other', () {
      // ECD's grand chain is a different movement, counted in changes. A
      // contra namesake stops ADR-010's fallback reading a contra dance's
      // "grand chain" line as ECD's.
      expect(
        counterparts.counterpartsOf('ecd_grand_chain', DanceForm.contra),
        contains('grand_chain'),
      );
      expect(
        counterparts.counterpartsOf('grand_chain', DanceForm.ecd),
        contains('ecd_grand_chain'),
      );
    });

    test('no twin maps one onto the other', () {
      final figure = Figure(move: 'grand_chain', params: {'who': 'role2s'});
      expect(counterparts.fullTwin(figure, DanceForm.ecd), isNull);
    });
  });
}
