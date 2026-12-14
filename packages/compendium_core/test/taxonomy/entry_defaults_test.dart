import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:test/test.dart';

/// `ParamSpec.entryDefault` / `Taxonomy.entryParams` (taxonomy v38): what the
/// figure editor seeds on picking a move, where it differs from what a stored
/// figure that omits the param means.
void main() {
  final tax = contraTaxonomy;

  // Every param whose entry value differs from its default, and the entry
  // value. Anything not listed here must seed exactly its default.
  const expectedEntryOverrides = <String, Map<String, Object?>>{
    'box_the_gnat': {'balance': true, 'beats': 8},
    'box_circulate': {'balance': true, 'beats': 8},
    'pass_the_ocean': {'balance': true, 'beats': 8},
    'trade_the_wave': {'balance': true, 'beats': 8},
    'form_long_waves': {'balance': true, 'beats': 4},
    // Taxonomy v40: a new pass states who and where ([requiredOnEntry]), so
    // both start unstated, as does its `pass_by` alias's.
    'pass_through': {'who': ParamVocab.unspecified, 'where': 'unspecified'},
  };

  // The moves whose entry seeds a balance (the rest of the list seeds an
  // unstated required param).
  final balanceSeeded = [
    for (final MapEntry(:key, :value) in expectedEntryOverrides.entries)
      if (value.containsKey('balance')) key,
  ];

  test('entry seeds the default for every param except the listed ones', () {
    for (final id in tax.moves.keys) {
      final effective = tax.effectiveParams(testFigure(move: id));
      final entry = tax.entryParams(id);
      final overrides = expectedEntryOverrides[id] ?? const {};
      final expected = {...effective, ...overrides}
        ..remove(fractionAmountParam) // seeded only with `other` (#2120)
        ..remove(figure8DoubleParam) // stored only while true
        ..remove(roryTwoPlacesParam) // stored only while stated (v40)
        // stored only while a `custom` formation states words (v41)
        ..remove(forwardAndBackFormationTextParam)
        // A roll away's where, stored only while stated (v41, #2736).
        ..removeWhere((k, _) => id == 'roll_away' && k == 'where')
        // A star promenade's center params, stored only while stated (v41).
        ..removeWhere(
          (k, _) =>
              id == 'star_promenade' && starPromenadeCenterParams.contains(k),
        )
        // Stored only while half (v41, #2847). Scoped to the move: a figure
        // 8's and a poussette's `fraction` is seeded like any other param.
        ..removeWhere(
          (key, _) =>
              id == 'contra_corners' && key == contraCornersFractionParam,
        )
        // A circle's or star's who, stored only while it is not everyone
        // (contra v41, #3022).
        ..removeWhere(
          (key, _) => (id == 'circle' || id == 'star') && key == 'who',
        )
        // A petronella's shape, stored only while it is not a plain
        // petronella's (contra v41).
        ..removeWhere(
          (key, _) =>
              id == 'petronella' &&
              const {
                petronellaTwoPersonParam,
                'who',
                'places',
                'direction',
              }.contains(key),
        );
      if (id == 'balance') {
        // A balance's shape is stored only while stated (v41, #2809).
        expected
          ..remove(balanceFormationParam)
          ..remove(balanceFormationTextParam);
      }
      // A mirror figure's center, stored only while stated (v41, #2829);
      // other moves' own `center` params are seeded as ever.
      if (mirrorSideParams.containsKey(id)) expected.remove(mirrorCenterParam);
      // Whom a hall walk faces, stored only beside a `face` ender (v41, #2911).
      if (hallMoveIds.contains(id)) expected.remove(hallFaceWhomParam);
      expect(
        entry,
        expected,
        reason:
            '$id: entry params should be its defaults plus '
            '${overrides.isEmpty ? 'nothing' : overrides}',
      );
    }
  });

  test(
    'a pass by, like a pass through, starts with who and where unstated',
    () {
      // Its own defaults (neighbors, unstated) are what an omitted param means
      // on a stored pass by; entry seeds neither.
      expect(tax.entryParams('pass_by'), {
        'who': ParamVocab.unspecified,
        'where': ParamVocab.unspecified,
        'shoulder': 'right',
        'beats': 2,
        'passType': 'by',
      });
    },
  );

  group('a figure that omits balance is still unbalanced', () {
    for (final id in balanceSeeded) {
      test(id, () {
        expect(tax.effectiveParams(testFigure(move: id))['balance'], isFalse);
        expect(tax.resolve(id)!.params['balance']!.defaultValue, isFalse);
        // And an explicit stored `false` is untouched by entry defaults.
        expect(
          tax.effectiveParams(
            testFigure(move: id, params: {'balance': false}),
          )['balance'],
          isFalse,
        );
      });
    }
  });

  group('the entry state is one the editor itself would produce', () {
    for (final id in balanceSeeded) {
      test('$id: entry values raise no validation issue', () {
        // Catches an entry `beats` that `goodBeats` would flag as atypical.
        final issues = tax.validateFigure(
          testFigure(move: id, params: tax.entryParams(id)),
        );
        expect(issues, isEmpty);
      });

      test('$id: unticking balance gives the plain default beats back', () {
        final params = tax.entryParams(id);
        final plainBeats = tax.effectiveParams(testFigure(move: id))['beats'];
        applyParamChange(
          tax,
          move: id,
          params: params,
          key: 'balance',
          value: false,
          beatsTouched: false,
          aggressiveBeats: false,
        );
        expect(params['balance'], isFalse);
        expect(params['beats'], plainBeats);
      });

      test('$id: editing another param keeps the entry beats', () {
        final params = tax.entryParams(id);
        final entryBeats = params['beats'];
        applyParamChange(
          tax,
          move: id,
          params: params,
          key: 'who',
          value: 'role1s',
          beatsTouched: false,
          aggressiveBeats: false,
        );
        expect(params['beats'], entryBeats);
      });
    }
  });

  test('an unknown move seeds only what effectiveParams gives', () {
    expect(
      tax.entryParams('not_a_move'),
      // invalid-fixture: deliberately unknown move — pins the graceful fallback
      tax.effectiveParams(Figure(move: 'not_a_move')),
    );
  });

  group('v38 stored-figure defaults', () {
    final expected = <(String, String), Object?>{
      ('roll_away', 'who'): 'role1s',
      ('orbit', 'who'): 'role1s',
      ('arch_and_dive', 'who'): 'twos',
      ('box_the_gnat', 'who'): 'neighbors',
      ('figure_8', 'where'): 'above',
    };
    expected.forEach((key, value) {
      test('${key.$1}.${key.$2} is $value', () {
        expect(tax.effectiveParams(testFigure(move: key.$1))[key.$2], value);
      });
    });
  });
}
