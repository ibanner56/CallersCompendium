import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:test/test.dart';

/// Contra taxonomy v41: a petronella takes the ECD petronella's shape in
/// contra terms: `twoPerson`, `who` (a contra dancer set), `places` and
/// `direction`, each shown and stored only while it differs from a plain
/// petronella.
void main() {
  final renderer = FigureRenderer(contraTaxonomy);
  final d = Dialect.canonical;

  group('taxonomy', () {
    final def = contraTaxonomy.moves['petronella']!;

    test('the new params and their defaults', () {
      expect(def.params[petronellaTwoPersonParam]!.kind, ParamKind.flag);
      expect(def.params[petronellaTwoPersonParam]!.defaultValue, isFalse);
      expect(def.params['who']!.kind, ParamKind.dancerSet);
      expect(def.params['who']!.defaultValue, 'everyone');
      expect(def.params['places']!.kind, ParamKind.places);
      expect(def.params['places']!.defaultValue, 1);
      expect(def.params['direction']!.choices, ['right', 'left']);
      expect(def.params['direction']!.defaultValue, 'right');
    });

    test('the new params come after the balance and beats, which are all '
        'the editor shows of a petronella before "More options"', () {
      final keys = def.params.keys.toList();
      expect(keys.sublist(0, 2), ['balance', 'beats']);
      expect(keys.sublist(2), [
        petronellaTwoPersonParam,
        'who',
        'places',
        'direction',
      ]);
    });

    test('a new petronella seeds none of them', () {
      final seeded = contraTaxonomy.entryParams('petronella');
      for (final key in [
        petronellaTwoPersonParam,
        'who',
        'places',
        'direction',
      ]) {
        expect(seeded.containsKey(key), isFalse, reason: key);
      }
    });

    test('each is stored only while it is not a plain petronella\'s', () {
      final plain = <String, Object?>{
        petronellaTwoPersonParam: false,
        'who': 'everyone',
        'places': 1,
        'direction': 'right',
        'beats': 8,
      };
      contraTaxonomy.dropUnstatedParams('petronella', plain);
      expect(plain, {'beats': 8});

      final stated = <String, Object?>{
        petronellaTwoPersonParam: true,
        'who': 'partners',
        'places': 2,
        'direction': 'left',
      };
      final kept = {...stated};
      contraTaxonomy.dropUnstatedParams('petronella', kept);
      expect(kept, stated);
    });

    test('Settings offers no per-move default for them', () {
      for (final key in [
        petronellaTwoPersonParam,
        'who',
        'places',
        'direction',
      ]) {
        expect(statedByOmission('petronella', key), isTrue, reason: key);
      }
      expect(statedByOmission('petronella', 'balance'), isFalse);
    });

    test('a stated value validates', () {
      final issues = contraTaxonomy.validateFigure(
        testFigure(
          move: 'petronella',
          params: {
            petronellaTwoPersonParam: true,
            'who': 'ones',
            'places': 3,
            'direction': 'left',
          },
        ),
      );
      expect(issues, isEmpty);
    });
  });

  group('display', () {
    String line(Map<String, Object?> params) =>
        renderer.render(testFigure(move: 'petronella', params: params), d);

    test('a plain petronella reads as before v41', () {
      expect(line(const {}), 'petronella');
      expect(
        renderer.renderSummary(testFigure(move: 'petronella'), d),
        'balance & petronella',
      );
    });

    test('each param shows only while it is not the default', () {
      expect(
        line({'who': 'everyone', 'places': 1, 'direction': 'right'}),
        'petronella',
      );
      expect(line({'who': 'role2s'}), 'role2s petronella');
      expect(line({petronellaTwoPersonParam: true}), 'two-person petronella');
      expect(line({'places': 3}), 'petronella 3 places');
      expect(line({'direction': 'left'}), 'petronella to the left');
    });

    test('in the order who, two-person, move, places, direction', () {
      expect(
        line({
          'who': 'ones',
          petronellaTwoPersonParam: true,
          'places': 2,
          'direction': 'left',
        }),
        'ones two-person petronella 2 places to the left',
      );
      expect(
        renderer.renderSummary(
          testFigure(
            move: 'petronella',
            params: {'who': 'partners', petronellaTwoPersonParam: true},
          ),
          d,
        ),
        'balance & partner two-person petronella',
      );
    });

    test('a "while" line keeps two-person with the move', () {
      final line = renderer.render(
        Figure.modifier(
          figures: [
            testFigure(move: 'swing', params: {'who': 'partners'}),
            testFigure(
              move: 'petronella',
              params: {
                'balance': false,
                'who': 'ones',
                petronellaTwoPersonParam: true,
                'places': 2,
                'direction': 'left',
              },
            ),
          ],
          beats: 8,
        ),
        d,
      );
      expect(
        line,
        endsWith('ones doing a two-person petronella 2 places to the left'),
      );
    });

    test('canonical text is unchanged', () {
      expect(
        renderer.renderCanonical(
          testFigure(
            move: 'petronella',
            params: {
              'who': 'ones',
              petronellaTwoPersonParam: true,
              'places': 2,
              'direction': 'left',
            },
          ),
        ),
        'petronella',
      );
    });
  });

  group("The Caller's Box lines", () {
    Figure read(String line) {
      final figures = parseFigureLines(
        line,
        beats: 4,
        frontEnd: tcbFigureFrontEnd,
      );
      expect(figures, hasLength(1), reason: line);
      return figures.single;
    }

    Map<String, Object?> shape(Figure f) => {
      for (final key in [
        petronellaTwoPersonParam,
        'who',
        'places',
        'direction',
      ])
        if (f.params.containsKey(key)) key: f.params[key],
    };

    final cases = <String, Map<String, Object?>>{
      'Petronella turn': {},
      'Reverse petronella turn: Move cw one place around ring while spinning '
          'ccw': {
        'direction': 'left',
      },
      'Ones reverse petronella turn: Move cw one place around ring while '
          'spinning ccw': {
        'who': 'ones',
        'direction': 'left',
      },
      'Petronella turn: Move ccw one place around ring while spinning cw': {},
      'Partner two-person Petronella turn': {
        petronellaTwoPersonParam: true,
        'who': 'partners',
      },
      'P3 partner two-person petronella turn': {
        petronellaTwoPersonParam: true,
        'who': 'thirdPartners',
      },
      'Women two-person Petronella turn': {
        petronellaTwoPersonParam: true,
        'who': 'role2s',
      },
      'Women petronella turn': {'who': 'role2s'},
      'Petronella turn 2 places around ring': {'places': 2},
    };
    for (final MapEntry(key: line, value: expected) in cases.entries) {
      test(line, () {
        final f = read(line);
        expect(f.move, 'petronella');
        expect(shape(f), expected);
        expect(f.note, isNull);
      });
    }

    test('a plain petronella\'s values are not stored', () {
      for (final line in [
        'Petronella turn to the right',
        'Petronella turn 1 place around ring',
      ]) {
        final f = read(line);
        expect(f.move, 'petronella', reason: line);
        expect(shape(f), isEmpty, reason: line);
      }
    });

    test('a gloss after N places keeps its own "around ring"', () {
      final f = read(
        'Petronella turn 2 places: Move ccw 2 places around ring while '
        'spinning cw',
      );
      expect(f.move, 'petronella');
      expect(shape(f), {'places': 2});
    });

    test('a line states its balance, or that it has none', () {
      // The flag defaults to true, so a line with no balance says false:
      // an import never shows a balance its source did not give.
      final plain = read('Petronella turn');
      expect(plain.params['balance'], isFalse);
      expect(renderer.renderSummary(plain, d), 'petronella');
      final balanced = read('Balance and petronella turn');
      expect(balanced.params['balance'], isTrue);
      expect(renderer.renderSummary(balanced, d), 'balance & petronella');
      final meanwhile = parseFigureLines(
        'Men petronella turn || Women turn single right',
        beats: 4,
        frontEnd: tcbFigureFrontEnd,
      );
      final line = renderer.renderSummary(meanwhile.single, d);
      expect(line, isNot(contains('balance')), reason: line);
    });

    test('a bracket after a two-person petronella is its note', () {
      final f = read('Neighbor two-person Petronella turn (on side)');
      expect(shape(f), {petronellaTwoPersonParam: true, 'who': 'neighbors'});
      expect(f.note, 'on side');
    });

    for (final line in [
      // A fraction of a place has no value.
      'Petronella turn 1 & 1/2 places around ring',
      'Petronella turn 1/2 places around ring',
      // A gloss naming another shape, or moving the other way.
      'Petronella turn: Move ccw one place around square while spinning cw',
      'Reverse petronella turn: Move cw one place around star while spinning '
          'ccw',
      'Partner reverse two-person Petronella turn: Move ccw 1/4 around '
          'partner while spinning cw',
      'Petronella turn: Move cw one place around ring while spinning ccw',
      'Reverse petronella turn to the right',
      'Petronella turn around entire set',
      // A dancer before the balance is the balance's, not the petronella's.
      'Neighbor balance & petronella',
      'Partner balance and petronella turn',
    ]) {
      test('stays custom: $line', () {
        expect(read(line).isCustom, isTrue);
      });
    }
  });

  group('free-text entry reads the display line back', () {
    for (final params in <Map<String, Object?>>[
      {'places': 3},
      {'places': 10, 'direction': 'left'},
      {
        'who': 'ones',
        petronellaTwoPersonParam: true,
        'places': 2,
        'direction': 'left',
      },
    ]) {
      test('$params', () {
        final figure = testFigure(move: 'petronella', params: params);
        final text = renderer.renderSummary(figure, d);
        final back = parseFreeTextFigureEntry(text);
        expect(back, hasLength(1), reason: text);
        expect(back.single.move, 'petronella');
        expect(renderer.renderSummary(back.single, d), text);
      });
    }
  });
}
