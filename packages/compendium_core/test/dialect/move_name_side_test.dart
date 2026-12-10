import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:test/test.dart';

/// A dialect move name with `%S` states the figure's side itself, so the line
/// does not state it again (#2810 follow-up): "%S hand balance" reads
/// "neighbor right hand balance", not "neighbor right hand balance right
/// hand". An unstated side fills `%S` with nothing, never "unspecified".
void main() {
  final renderer = FigureRenderer(contraTaxonomy);

  Dialect named(String move, String name) =>
      Dialect(name: 'Sides', moves: {move: name});

  group('the side is said once', () {
    final cases = <(String, Map<String, Object?>, String, String)>[
      (
        'balance',
        {'hand': 'right'},
        '%S hand balance',
        'neighbor right hand balance',
      ),
      (
        'allemande',
        {'hand': 'left'},
        '%S-hand turn',
        'neighbor left-hand turn 1½',
      ),
      ('chain', {'hand': 'left'}, '%S-hand chain', 'role2s left-hand chain'),
      ('pull_by', {'hand': 'left'}, 'pull by the %S', 'pull by the left'),
      ('star', {'hand': 'right'}, '%S-hand star', 'right-hand star 4 places'),
      (
        'pass_through',
        {'shoulder': 'left'},
        'pass %S shoulders',
        'pass left shoulders',
      ),
    ];
    for (final (move, params, name, line) in cases) {
      test('$move as "$name"', () {
        final figure = testFigure(move: move, params: params);
        expect(renderer.render(figure, named(move, name)), line);
      });
    }
  });

  group('an unstated side fills %S with nothing', () {
    for (final move in ['balance', 'chain']) {
      test(move, () {
        final line = renderer.render(
          testFigure(move: move, params: {'hand': ParamVocab.unspecified}),
          named(move, '%S $move'),
        );
        expect(line, isNot(contains('unspecified')));
      });
    }

    test('with the joiner written against it', () {
      for (final (move, line) in [
        ('balance', 'neighbor hand balance'),
        ('chain', 'role2s hand chain'),
      ]) {
        expect(
          renderer.render(
            testFigure(move: move, params: {'hand': ParamVocab.unspecified}),
            named(move, '%S-hand $move'),
          ),
          line,
          reason: move,
        );
      }
      // Only a hyphen is a joiner: a bracket keeps its partner.
      expect(
        renderer.render(
          testFigure(move: 'balance', params: {'hand': ParamVocab.unspecified}),
          named('balance', 'balance (%S)'),
        ),
        'neighbor balance ()',
      );
    });
  });

  group('English country dance lines', () {
    final ecd = FigureRenderer(ecdTaxonomy);
    String render(String move, Map<String, Object?> params, String name) =>
        ecd.render(
          testFigure(move: move, params: params),
          Dialect(name: 'ECD sides', moves: {move: name}),
        );

    test('the ECD words for the side are not added again', () {
      expect(
        render('ecd_change_places', {'hand': 'left'}, '%S change places'),
        'left change places',
      );
    });

    test('a line that never shows the name keeps its side', () {
      // "{hand} hands across" and "arm {hand}" leave no room for the name.
      expect(
        render('ecd_star', {'hand': 'left'}, '%S star'),
        'left hands across',
      );
      expect(render('ecd_arm_turn', {'hand': 'left'}, '%S arm'), 'arm left');
    });
  });

  test('a name without %S keeps the side in its slot', () {
    expect(
      renderer.render(
        testFigure(move: 'balance', params: {'hand': 'right'}),
        named('balance', 'set'),
      ),
      'neighbor set right hand',
    );
  });

  test('a forced {!hand} in a wording still shows the side', () {
    final dialect = Dialect(
      name: 'Forced',
      moves: const {'allemande': '%S-hand turn'},
      moveWordings: const {'allemande': '{who} {move} by the {!hand}'},
    );
    expect(
      renderer.render(
        testFigure(move: 'allemande', params: {'hand': 'right'}),
        dialect,
      ),
      'neighbor right-hand turn by the right',
    );
  });

  test('a wording that writes the slot out keeps it', () {
    for (final (move, wording, line) in [
      (
        'allemande',
        '{who} {move} by the {hand}',
        'neighbor right-hand turn by the right',
      ),
      (
        'balance',
        '{who} {move} with {hand} hands',
        'neighbor right-hand turn with right hands',
      ),
    ]) {
      final dialect = Dialect(
        name: 'Written',
        moves: {move: '%S-hand turn'},
        moveWordings: {move: wording},
      );
      expect(
        renderer.render(
          testFigure(move: move, params: {'hand': 'right'}),
          dialect,
        ),
        line,
        reason: move,
      );
    }
  });

  test('a move with a usual side fills %S with it', () {
    // An allemande's hand defaults to right; nothing is unstated.
    expect(
      renderer.render(
        testFigure(move: 'allemande'),
        named('allemande', '%S-hand turn'),
      ),
      'neighbor right-hand turn 1½',
    );
  });

  test('the built-in %S names under no dialect are unchanged', () {
    expect(
      renderer.render(
        testFigure(move: 'shoulder_round', params: {'shoulder': 'left'}),
        Dialect.canonical,
      ),
      'neighbor left shoulder round once',
    );
    expect(
      renderer.render(
        testFigure(move: 'pass_by', params: {'shoulder': 'left'}),
        Dialect.canonical,
      ),
      'neighbor pass by left shoulders',
    );
  });

  test('a side worded inside a phrase keeps its phrase', () {
    // "take {hand} hands" would not read as "take hands"; the revolving door
    // states the side in its clause whatever the name says.
    final line = renderer.render(
      testFigure(move: 'revolving_door', params: {'hand': 'left'}),
      named('revolving_door', '%S revolving door'),
    );
    expect(line, contains('take left hands'));
  });
}
