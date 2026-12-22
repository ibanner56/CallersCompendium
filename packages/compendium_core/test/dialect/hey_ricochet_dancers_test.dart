import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:test/test.dart';

/// [FigureRenderer.heyRicochetDancers] (#3199): the dancers a hey's ricochet
/// flag names, for a label beside it.
void main() {
  final renderer = FigureRenderer(contraTaxonomy);
  const flags = ['rico1', 'rico2', 'rico3', 'rico4'];

  List<String?> dancers(Map<String, Object?> params, {Dialect? dialect}) => [
    for (final flag in flags)
      renderer.heyRicochetDancers(flag, params, dialect ?? Dialect.larksRobins),
  ];

  test('names the pair in the first pass, else the one in the second', () {
    expect(dancers({'pass1': 'role2s', 'pass2': 'partners'}), [
      'robins',
      'larks',
      'robins',
      'larks',
    ]);
    expect(dancers({'pass1': 'partners', 'pass2': 'twos'}), [
      'twos',
      'ones',
      'twos',
      'ones',
    ]);
  });

  test('the first pass wins where both are pairs, in the line too', () {
    const params = {'pass1': 'ones', 'pass2': 'role1s'};
    expect(dancers(params).take(2), ['ones', 'twos']);
    expect(
      renderer.render(
        testFigure(
          move: 'hey',
          params: {...params, 'rico1': true, 'rico2': true},
        ),
        Dialect.larksRobins,
      ),
      endsWith(' - ones ricochet, twos ricochet'),
    );
  });

  test('names whoever passes first, and the others, with no pair', () {
    // Without the mark the renderer tags a line's subject with.
    expect(dancers({'pass1': 'neighbors', 'pass2': ParamVocab.unspecified}), [
      'neighbors',
      'others',
      'neighbors',
      'others',
    ]);
  });

  test('is null where the params leave the dancers open', () {
    final open = [null, null, null, null];
    expect(dancers({}), open);
    // A pair in the unstated first pass would take precedence.
    expect(dancers({'pass2': 'role1s'}), open);
    // A pair in the unstated second pass would.
    expect(dancers({'pass1': 'partners'}), open);
    // A pair in the first pass settles it alone.
    expect(dancers({'pass1': 'role1s'}).first, 'larks');
  });

  test('is null for a param that is no ricochet flag', () {
    expect(
      renderer.heyRicochetDancers('length', {
        'pass1': 'role2s',
      }, Dialect.larksRobins),
      isNull,
    );
  });
}
