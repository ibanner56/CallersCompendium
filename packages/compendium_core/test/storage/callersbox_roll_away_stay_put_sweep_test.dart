import 'dart:convert';

import 'package:compendium_core/compendium_core.dart';
import 'package:drift/drift.dart' show Variable;
import 'package:test/test.dart';

import '../figures_support.dart';
import 'fixtures.dart';
import 'test_database.dart';

/// #2736 (taxonomy v41): the one-time repair of Caller's Box roll aways that
/// an importer before v41 stored from a `(W roll R, M stay put)` line, with no
/// `who` and the annotation kept only as a note. They read as a fresh import
/// does: the role that stays put is `who`, and `halfSashay` is false.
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

  Provenance callersBox(String externalId) => Provenance(
    source: ProvenanceSource.callersbox,
    externalId: externalId,
    importedAt: DateTime.utc(2024),
  );

  // Exactly what the importer before v41 stored for La Grande Voyage's
  // `(4) Partner roll away (W roll R, M stay put)` and
  // `(4) Partner roll away (M roll R, W stay put)` (run on the commit before
  // the v41 change), and for the same line inside a modifier.
  const before =
      '[{"schemaVersion":1,"move":"roll_away","params":{"whom":"partners",'
      '"beats":4},"note":"role2s roll right, role1s stay put",'
      '"assumedSubject":true},'
      '{"schemaVersion":1,"move":"roll_away","params":{"whom":"partners",'
      '"beats":4},"note":"role1s roll right, role2s stays put",'
      '"assumedSubject":true},'
      '{"schemaVersion":1,"move":"modifier","params":{"beats":8,"figures":['
      '{"schemaVersion":1,"move":"long_lines","params":{"beats":8}},'
      '{"schemaVersion":1,"move":"roll_away","params":{"whom":"neighbors",'
      '"beats":4},"note":"role1s stay put, role2s roll left",'
      '"assumedSubject":true}]}}]';

  // Shapes the repair must leave alone: a side-step (a half sashay), a roll
  // away that already names who, both roles staying put, and a note with no
  // roll clause.
  const untouched =
      '[{"schemaVersion":1,"move":"roll_away","params":{"whom":"partners",'
      '"beats":4},"note":"role2s roll right, role1s side-step left",'
      '"assumedSubject":true},'
      '{"schemaVersion":1,"move":"roll_away","params":{"who":"role2s",'
      '"whom":"partners","beats":4},"note":"role2s roll right, role1s stay '
      'put"},'
      '{"schemaVersion":1,"move":"roll_away","params":{"whom":"partners",'
      '"beats":4},"note":"role2s stay put, role1s stay put",'
      '"assumedSubject":true},'
      '{"schemaVersion":1,"move":"roll_away","params":{"whom":"partners",'
      '"beats":4},"note":"role1s stay put","assumedSubject":true}]';

  Future<void> rerunSweep() async {
    await db.customStatement('DELETE FROM settings WHERE key = ?', [
      callersBoxRollAwayStayPutRepairDoneKey,
    ]);
    await CompendiumRepositories(db, contraTaxonomy).ensureMigrated();
  }

  test('a stay-put line imported before v41 reads as a fresh import', () async {
    await repos.dances.create(
      sampleDance(id: 'cb', provenance: callersBox('15227')),
    );
    await repos.dances.create(
      sampleDance(id: 'kept', provenance: callersBox('7607')),
    );
    await repos.ensureMigrated();
    await storeRaw('cb', before);
    await storeRaw('kept', untouched);
    await repos.dances.rebuildAllDerived();
    expect(
      await indexedParams('cb'),
      everyElement(isNot(contains('halfSashay'))),
    );

    await rerunSweep();

    final figures = figuresOf((await repos.dances.getById('cb'))!);
    final modifierRoll = figures[2].subFigures.last;
    for (final (figure, who) in [
      (figures[0], 'role1s'),
      (figures[1], 'role2s'),
      (modifierRoll, 'role1s'),
    ]) {
      expect(figure.params['who'], who);
      expect(figure.params['halfSashay'], isFalse);
      expect(figure.assumedSubject, isFalse);
      // The note is kept, as a fresh import keeps it.
      expect(figure.note, isNotNull);
    }
    expect(await indexedParams('cb'), contains(contains('"halfSashay":false')));
    expect(await stored('kept'), untouched);
    expect(
      await repos.settings.get(callersBoxRollAwayStayPutRepairDoneKey),
      'done',
    );
  });

  test('a fresh import and a repaired one store the same bytes', () async {
    // The repaired figure is what the v41 importer produces for the line.
    await repos.dances.create(
      sampleDance(id: 'cb', provenance: callersBox('15227')),
    );
    await repos.ensureMigrated();
    await storeRaw('cb', before);
    await rerunSweep();
    final first = (jsonDecode(await stored('cb')) as List).first;
    expect(first, {
      'schemaVersion': 1,
      'move': 'roll_away',
      'params': {
        'whom': 'partners',
        'beats': 4,
        'who': 'role1s',
        'halfSashay': false,
        'guideStaysPut': true,
      },
      'note': 'role2s roll right, role1s stay put',
    });
  });

  test('only Caller\'s Box dances are repaired', () async {
    // The note could be typed by hand on a figure from anywhere else.
    await repos.dances.create(sampleDance(id: 'mine'));
    await repos.ensureMigrated();
    await storeRaw('mine', before);
    await rerunSweep();
    expect(await stored('mine'), before);
  });

  test('runs once', () async {
    await repos.dances.create(
      sampleDance(id: 'cb', provenance: callersBox('15227')),
    );
    await repos.ensureMigrated();
    await storeRaw('cb', before);
    await CompendiumRepositories(db, contraTaxonomy).ensureMigrated();
    expect(await stored('cb'), before);
  });
}
