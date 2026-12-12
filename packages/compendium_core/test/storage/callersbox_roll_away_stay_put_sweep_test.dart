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

  // The lines [before] was stored from, in order (the modifier aside).
  const lines = [
    '(4) Partner roll away (W roll R, M stay put)',
    '(4) Partner roll away (M roll R, W stays put)',
    '(4) Gents roll away partners (W roll R, M stay put)',
  ];

  // Exactly what the importer before v41 stored for La Grande Voyage's
  // `(4) Partner roll away (W roll R, M stay put)`, a `stays put` sibling,
  // the same line inside a modifier, and a line that names its subject (each
  // run on the commit before the v41 change).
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
      '"assumedSubject":true}]}},'
      '{"schemaVersion":1,"move":"roll_away","params":{"who":"role1s",'
      '"whom":"partners","beats":4},"note":"role2s roll right, role1s stay '
      'put"}]';

  // Shapes the repair must leave alone: a side-step (a half sashay), a roll
  // away whose who is the roller, both roles staying put, a note with no roll
  // clause, a flag already stated (`with a half sashay`, or set by hand), and
  // a named subject that rolls rather than stays (`Gents roll away partners
  // (M roll R, W stay put)`, which a fresh import also reads as no stay put).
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
      '"beats":4},"note":"role1s stay put","assumedSubject":true},'
      '{"schemaVersion":1,"move":"roll_away","params":{"whom":"partners",'
      '"halfSashay":true,"beats":4},"note":"role2s roll right, role1s stay '
      'put","assumedSubject":true},'
      '{"schemaVersion":1,"move":"roll_away","params":{"who":"role1s",'
      '"whom":"partners","beats":4},"note":"role1s roll right, role2s stay '
      'put"}]';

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
      (figures[3], 'role1s'),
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

  test('a repaired figure is the figure a fresh import gives', () async {
    await repos.dances.create(
      sampleDance(id: 'cb', provenance: callersBox('15227')),
    );
    await repos.ensureMigrated();
    await storeRaw('cb', before);
    await rerunSweep();
    final repaired = figuresOf((await repos.dances.getById('cb'))!);

    final adapter = CallersBoxAdapter();
    final payload = jsonEncode({
      'ID': '1',
      'Name': 'Fresh',
      'Permission': 'full',
      'phrases': [
        {'name': 'A1', 'figures': lines},
      ],
    });
    final discovered = await adapter.discover(ImportRequest(payload: payload));
    final fresh = figuresOf(
      adapter.parse(await adapter.fetch(discovered.single)).dance,
    );
    expect(fresh, hasLength(3));
    expect([repaired[0], repaired[1], repaired[3]], fresh);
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
