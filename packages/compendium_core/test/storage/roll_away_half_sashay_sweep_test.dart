import 'dart:convert';

import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:drift/drift.dart' show Variable;
import 'package:test/test.dart';

import '../figures_support.dart';
import 'fixtures.dart';
import 'test_database.dart';

/// #2736 (taxonomy v41): the one-time sweep that drops `halfSashay: false`
/// from roll aways stored before v41, when that was the flag's default.
void main() {
  late CompendiumDatabase db;
  late CompendiumRepositories repos;

  setUp(() async {
    db = openTestDatabase();
    repos = CompendiumRepositories(db, contraTaxonomy);
  });
  tearDown(() => db.close());

  Future<void> storeRaw(String id, String raw) => db.customStatement(
    'UPDATE dances SET figures_json = ? WHERE id = ?',
    [raw, id],
  );

  Future<String> stored(String id) async =>
      (await db
              .customSelect(
                'SELECT figures_json FROM dances WHERE id = ?',
                variables: [Variable<String>(id)],
              )
              .getSingle())
          .read<String>('figures_json');

  Future<List<String>> indexedParams(String id) async => [
    for (final row
        in await db
            .customSelect(
              'SELECT params_json FROM dance_figures WHERE dance_id = ? '
              'ORDER BY idx',
              variables: [Variable<String>(id)],
            )
            .get())
      row.read<String>('params_json'),
  ];

  // As the v40 figure editor and ContraDB importer stored every roll away,
  // top-level and inside a modifier.
  const v40 =
      '[{"schemaVersion":1,"move":"roll_away","params":{"who":"role1s",'
      '"whom":"partners","halfSashay":false,"beats":4}},'
      '{"schemaVersion":1,"move":"modifier","params":{"beats":8,"figures":['
      '{"schemaVersion":1,"move":"long_lines","params":{"beats":8}},'
      '{"schemaVersion":1,"move":"roll_away","params":{"halfSashay":false}}'
      ']}}]';

  Future<void> rerunSweep() async {
    await db.customStatement('DELETE FROM settings WHERE key = ?', [
      rollAwayPreV41HalfSashayRepairDoneKey,
    ]);
    await CompendiumRepositories(db, contraTaxonomy).ensureMigrated();
  }

  test('drops the stored false and rebuilds the index', () async {
    await repos.dances.create(sampleDance(id: 'old'));
    await repos.dances.create(
      sampleDance(
        id: 'new',
        figures: [
          testFigure(
            move: 'roll_away',
            params: const {'halfSashay': false, 'where': 'diagonally'},
          ),
        ],
      ),
    );
    await repos.ensureMigrated();
    await storeRaw('old', v40);
    // The index as a v40 build left it: a v41 rebuild already decodes the
    // flag away, so the stale row is written by hand.
    await repos.dances.rebuildAllDerived();
    await db.customStatement(
      'UPDATE dance_figures SET params_json = ? '
      "WHERE dance_id = 'old' AND idx = 0",
      ['{"who":"role1s","whom":"partners","halfSashay":false,"beats":4}'],
    );
    expect(
      await indexedParams('old'),
      contains(contains('"halfSashay":false')),
    );
    final newBefore = await stored('new');

    await rerunSweep();

    final rewritten = jsonDecode(await stored('old')) as List;
    expect(hasPreV41RollAwayHalfSashay(rewritten), isFalse);
    expect(await stored('old'), isNot(contains('halfSashay')));
    expect(
      await indexedParams('old'),
      everyElement(isNot(contains('halfSashay'))),
    );
    // A v41 stay-put roll away keeps its flag, byte for byte.
    expect(await stored('new'), newBefore);
    expect(await stored('new'), contains('"halfSashay":false'));
    expect(
      await repos.settings.get(rollAwayPreV41HalfSashayRepairDoneKey),
      'done',
    );
  });

  test('runs once', () async {
    await repos.dances.create(sampleDance(id: 'old'));
    await repos.ensureMigrated();
    // After the marker, the sweep does not run again: a v40 row arriving later
    // keeps its bytes, and decoding reads it as a half sashay all the same.
    await storeRaw('old', v40);
    await CompendiumRepositories(db, contraTaxonomy).ensureMigrated();
    expect(await stored('old'), v40);
    final figures = figuresOf((await repos.dances.getById('old'))!);
    expect(figures.first.params.containsKey('halfSashay'), isFalse);
  });
}
