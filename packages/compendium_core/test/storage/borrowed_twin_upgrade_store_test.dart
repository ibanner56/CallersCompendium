import 'dart:convert';

import 'package:compendium_core/compendium_core.dart';
import 'package:drift/drift.dart' show Variable;
import 'package:test/test.dart';

import 'fixtures.dart';
import 'test_database.dart';

/// ADR-010 §4.6, §9 step 5: where the silent upgrade of borrowed figures to
/// their twins runs. A save or import upgrades as it writes; a sync write
/// keeps the peer's bytes and is upgraded afterwards as a stamped edit; and
/// the collection is passed over once per change of the twin tables,
/// recorded by [borrowedTwinUpgradeFingerprintKey].
///
/// Other sessions edit the taxonomies and the twin tables, so the first test
/// checks the twins these rely on (the positive control).
void main() {
  final circle = Figure(
    move: 'circle',
    params: const {'direction': 'left', 'beats': 8},
    note: 'keep me',
  );
  final madRobin = Figure(move: 'mad_robin', params: const {'beats': 8});
  final created = DateTime.utc(2026, 1, 1);
  final now = DateTime.utc(2026, 6, 1);

  CompendiumRepositories reposFor(
    CompendiumDatabase db, {
    DanceRepository? dances,
  }) => CompendiumRepositories(
    db,
    shippedTaxonomies.anyForm,
    taxonomyForForm: shippedTaxonomies.forForm,
    dances: dances,
  );

  Dance english(String id, List<Figure> figures, {DanceForm? form}) =>
      sampleDance(
        id: id,
        title: id,
        figures: figures,
        createdAt: created,
        updatedAt: created,
      ).copyWith(form: form ?? DanceForm.ecd);

  List<String> moves(Dance dance) => [
    for (final f in (dance.figuresSource as DecodedFigures).figures)
      f.isContainer ? '${f.move}(${f.subFigures.map((c) => c.move)})' : f.move,
  ];

  Future<String?> marker(CompendiumDatabase db) async {
    final rows = await db
        .customSelect(
          'SELECT value_json FROM settings WHERE key = ? '
          'AND deleted_at IS NULL',
          variables: [Variable<String>(borrowedTwinUpgradeFingerprintKey)],
        )
        .get();
    return rows.isEmpty ? null : rows.single.read<String>('value_json');
  }

  test('controls: the twins these tests rely on', () {
    expect(
      shippedCounterparts.fullTwin(circle, DanceForm.ecd)?.move,
      'ecd_circle',
    );
    expect(shippedCounterparts.fullTwin(madRobin, DanceForm.ecd), isNull);
  });

  test('a save or an import stores the upgraded figure, with the stamp its '
      'caller gave', () async {
    final db = openTestDatabase();
    addTearDown(db.close);
    final repos = reposFor(db);
    await repos.dances.create(
      english('e', [
        circle,
        Figure.sequence(figures: [circle, madRobin], beats: 16),
      ]),
    );
    final stored = (await repos.dances.getById('e'))!;
    expect(moves(stored), ['ecd_circle', 'sequence((ecd_circle, mad_robin))']);
    final first = (stored.figuresSource as DecodedFigures).figures.first;
    expect(first.note, 'keep me');
    expect(first.params['beats'], 8);
    expect(stored.updatedAt, created);
    // The derived rows are built from the upgraded figures.
    final indexed = await db
        .customSelect(
          'SELECT move FROM dance_figures WHERE dance_id = ? ORDER BY idx',
          variables: [Variable<String>('e')],
        )
        .get();
    expect(indexed.map((r) => r.read<String>('move')), [
      'ecd_circle',
      'ecd_circle',
      'mad_robin',
    ]);

    // A contra dance keeps its own circle.
    await repos.dances.create(english('c', [circle], form: DanceForm.contra));
    expect(moves((await repos.dances.getById('c'))!), ['circle']);
  });

  test('a sync write keeps the peer\'s bytes; the upgrade after it stamps '
      'only the dances it changes', () async {
    final db = openTestDatabase();
    addTearDown(db.close);
    final repos = reposFor(db);
    await repos.dances.writeFromSync(english('upgradable', [circle]));
    await repos.dances.writeFromSync(english('kept', [madRobin]));
    await repos.dances.writeFromSync(
      english('contra', [circle], form: DanceForm.contra),
    );
    expect(moves((await repos.dances.getById('upgradable'))!), ['circle']);

    final changed = await repos.dances.upgradeBorrowedTwinsInStore(now: now);
    expect(changed, 1);
    final upgraded = (await repos.dances.getById('upgradable'))!;
    expect(moves(upgraded), ['ecd_circle']);
    expect(upgraded.updatedAt, now);
    for (final id in ['kept', 'contra']) {
      final dance = (await repos.dances.getById(id))!;
      expect(dance.updatedAt, created, reason: id);
    }
    expect(moves((await repos.dances.getById('kept'))!), ['mad_robin']);
    expect(moves((await repos.dances.getById('contra'))!), ['circle']);

    // Already upgraded: nothing is written, so nothing is stamped (I2).
    final later = DateTime.utc(2026, 7, 1);
    expect(await repos.dances.upgradeBorrowedTwinsInStore(now: later), 0);
    expect((await repos.dances.getById('upgradable'))!.updatedAt, now);
    // Named ids too.
    expect(
      await repos.dances.upgradeBorrowedTwinsInStore(
        danceIds: ['upgradable', 'kept', 'contra', 'missing'],
        now: later,
      ),
      0,
    );
    expect((await repos.dances.getById('upgradable'))!.updatedAt, now);
  });

  group('the pass over the collection', () {
    test('runs when the marker is absent, stamping what it upgrades, and '
        'records the fingerprint', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final setup = reposFor(db);
      await setup.ensureMigrated();
      expect(await marker(db), jsonEncode(shippedTwinTablesFingerprint));
      await setup.dances.writeFromSync(english('e', [circle]));
      await db.customUpdate(
        'DELETE FROM settings WHERE key = ?',
        variables: [Variable<String>(borrowedTwinUpgradeFingerprintKey)],
      );

      final repos = reposFor(db);
      await repos.ensureMigrated();
      final dance = (await repos.dances.getById('e'))!;
      expect(moves(dance), ['ecd_circle']);
      expect(dance.updatedAt.isAfter(created), isTrue);
      expect(await marker(db), jsonEncode(shippedTwinTablesFingerprint));
    });

    test('runs when the stored fingerprint is stale', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final setup = reposFor(db);
      await setup.ensureMigrated();
      await setup.dances.writeFromSync(english('e', [circle]));
      await db.customUpdate(
        'UPDATE settings SET value_json = ? WHERE key = ?',
        variables: [
          Variable<String>(jsonEncode('stale')),
          Variable<String>(borrowedTwinUpgradeFingerprintKey),
        ],
      );

      await reposFor(db).ensureMigrated();
      expect(moves((await setup.dances.getById('e'))!), ['ecd_circle']);
      expect(await marker(db), jsonEncode(shippedTwinTablesFingerprint));
    });

    test('is skipped when the stored fingerprint matches', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final setup = reposFor(db);
      await setup.ensureMigrated();
      await setup.dances.writeFromSync(english('e', [circle]));

      await reposFor(db).ensureMigrated();
      final dance = (await setup.dances.getById('e'))!;
      expect(moves(dance), ['circle']);
      expect(dance.updatedAt, created);
    });

    test('writes no marker when the pass throws, so it runs again', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final failing = _FailingUpgradeDances(db);
      final repos = reposFor(db, dances: failing);
      await expectLater(repos.ensureMigrated(), throwsStateError);
      expect(failing.calls, 1);
      expect(await marker(db), isNull);

      // The next open, whose pass succeeds, records it.
      await reposFor(db).ensureMigrated();
      expect(await marker(db), jsonEncode(shippedTwinTablesFingerprint));
    });
  });
}

final class _FailingUpgradeDances extends DanceRepository {
  _FailingUpgradeDances(CompendiumDatabase db)
    : super(
        db,
        shippedTaxonomies.anyForm,
        taxonomyForForm: shippedTaxonomies.forForm,
      );

  int calls = 0;

  @override
  Future<int> upgradeBorrowedTwinsInStore({
    Iterable<String>? danceIds,
    required DateTime now,
  }) async {
    calls++;
    throw StateError('upgrade failed');
  }
}
