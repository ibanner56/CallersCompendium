import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

/// The fifth couple's two dancers, `fivesRole1` and `fivesRole2` (ECD
/// taxonomy v2): an English set can run to five couples, so ECD's selector
/// list names each of its dancers, as it names the first four couples'. Contra
/// does not offer them.
void main() {
  final ecd = shippedTaxonomies.forForm(DanceForm.ecd);
  final renderer = FigureRenderer(ecd);

  Figure read(String line) {
    final figure = parseEcdFigureLine(line);
    expect(figure, isNotNull, reason: line);
    expect(figure!.isCustom, isFalse, reason: line);
    return figure;
  }

  test('the selector list offers them after the fourth couple\'s dancers', () {
    final four = ecdSelectors.indexOf('foursRole2');
    expect(ecdSelectors.sublist(four, four + 4), [
      'foursRole2',
      'fivesRole1',
      'fivesRole2',
      ParamVocab.unspecified,
    ]);
    expect(
      ecd.resolve('ecd_set')!.params['who']!.choices,
      contains('fivesRole1'),
    );
  });

  test('contra does not offer them', () {
    expect(ParamVocab.singleDancers, isNot(contains('fivesRole1')));
    final contra = shippedTaxonomies.forForm(DanceForm.contra);
    final whom = contra.resolve('hey_for_three')!.params['whom']!.choices;
    expect(whom, contains('foursRole2'));
    expect(whom, isNot(contains('fivesRole1')));
  });

  group('the line reader reads them', () {
    for (final (line, who) in [
      ('M5 fall back', 'fivesRole1'),
      ('5W fall back', 'fivesRole2'),
      ('fifth role1 fall back', 'fivesRole1'),
      ('5th role2 fall back', 'fivesRole2'),
      ('role2 5 fall back', 'fivesRole2'),
    ]) {
      test(line, () {
        final f = read(line);
        expect(f.move, 'ecd_fall_back');
        expect(f.params['who'], [who]);
      });
    }

    test('M5 set to W5', () {
      final f = read('M5 set to W5');
      expect(f.move, 'ecd_set');
      expect(f.params['who'], ['fivesRole1']);
      expect(f.params['whom'], 'fivesRole2');
    });

    test('a sixth couple has no dancers to read', () {
      expect(
        parseEcdFigureLine('M6 fall back')?.params['who'],
        isNot(['fivesRole1']),
      );
      expect(parseEcdFigureLine('M6 fall back')!.isCustom, isTrue);
    });
  });

  group('they render as the fifth couple and read back', () {
    test('canonical words', () {
      expect(
        FigureRenderer.singleDancerDefaultTerm('fivesRole1', Dialect.canonical),
        'fifth role1',
      );
      expect(
        FigureRenderer.singleDancerDefaultTerm('fivesRole2', Dialect.canonical),
        'fifth role2',
      );
    });

    test('a set round-trips', () {
      final figure = read('M5 set to W5');
      final line = renderer.render(figure, Dialect.canonical);
      expect(line, contains('fifth role1'));
      expect(line, contains('fifth role2'));
      expect(parseEcdFigureLine(line), figure);
    });
  });
}
