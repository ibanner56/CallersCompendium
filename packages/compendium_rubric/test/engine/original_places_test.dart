// N2, N3 and N4 are counted from dancers' original places (user-ruled
// 2026-12-02): after a progression a distance figure travels the distance
// left, but with the couples that started the named distance apart.
import 'package:compendium_rubric/compendium_rubric.dart';
import 'package:test/test.dart';

Map<String, Object?> _fig(
  String move,
  Map<String, Object?> params, {
  bool progression = false,
}) => {
  'schemaVersion': 1,
  'move': move,
  'params': params,
  if (progression) 'progression': true,
};

/// The Round Trip (The Caller's Box 39), as the importer reads it: the slide
/// is its progression, and the N3 shoulder round after it travels one
/// grouping, with the couple that started two away.
Dance _roundTrip() {
  final parsed = parseDance({
    'title': 'The Round Trip',
    'form': 'contra',
    'formation': {'shape': 'becketCw'},
    'progression': 'single',
    'figures': [
      _fig('promenade', {'who': 'partners', 'where': 'across', 'beats': 6}),
      _fig('slide_along_set', {
        'slide': 'right',
        'beats': 2,
      }, progression: true),
      _fig('chain', {'who': 'role2s', 'hand': 'right', 'beats': 8}),
      _fig('circle', {'direction': 'left', 'places': 2, 'beats': 4}),
      _fig('roll_away', {'whom': 'nextNeighbors', 'who': 'role2s', 'beats': 4}),
      _fig('circle', {'direction': 'left', 'places': 2, 'beats': 4}),
      _fig('california_twirl', {'who': 'partners', 'beats': 4}),
      _fig('shoulder_round', {
        'who': 'thirdNeighbors',
        'shoulder': 'right',
        'travel': 1.0,
        'beats': 6,
      }),
      _fig('swing', {'who': 'nextNeighbors', 'beats': 10}),
      _fig('give_and_take', {'who': 'role1s', 'whom': 'partners', 'beats': 4}),
      _fig('swing', {'who': 'partners', 'beats': 12}),
    ],
  });
  if (parsed is! Ok<Dance, DanceParseError>) throw StateError('$parsed');
  return parsed.value;
}

void main() {
  test('an N3 figure after a progression meets the couple that started two '
      'groupings away', () {
    final dance = _roundTrip();
    var state = dance.instantiate();
    final fold = FigureFold();
    for (var i = 0; i < 8; i++) {
      final step = fold.step(dance.figures[i], state, index: i);
      expect(step, isA<Ok<Formation, OpError>>(), reason: 'figure $i: $step');
      state = (step as Ok<Formation, OpError>).value;
    }
  });

  // Not a guard for the rule above on its own: before it, the Ring of Power
  // retry also got the dance through.
  test('The Round Trip compiles', () {
    final result = compile(_roundTrip());
    expect(result, isA<Compiled>(), reason: '$result');
  });
}
