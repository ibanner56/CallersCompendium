import 'dart:convert';

import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/src/storage/database.dart' show ReviewQueueRow;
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
  // Every automatic upgrade is stamped one stored tick past the body it
  // rewrote, whatever the clock says.
  final upgradeStamp = created.add(storedTimestampTick);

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

    final outcome = await repos.dances.upgradeBorrowedTwinsInStore();
    expect(outcome.upgraded, 1);
    expect(outcome.failed, 0);
    final upgraded = (await repos.dances.getById('upgradable'))!;
    expect(moves(upgraded), ['ecd_circle']);
    expect(upgraded.updatedAt, upgradeStamp);
    // The derived rows follow the upgraded figures, one search row a dance.
    expect(await indexedMoves(db, 'upgradable'), ['ecd_circle']);
    expect(await ftsRows(db, 'upgradable'), 1);
    for (final id in ['kept', 'contra']) {
      final dance = (await repos.dances.getById(id))!;
      expect(dance.updatedAt, created, reason: id);
    }
    expect(moves((await repos.dances.getById('kept'))!), ['mad_robin']);
    expect(moves((await repos.dances.getById('contra'))!), ['circle']);

    // Already upgraded: nothing is written, so nothing is stamped (I2).
    expect((await repos.dances.upgradeBorrowedTwinsInStore()).upgraded, 0);
    expect((await repos.dances.getById('upgradable'))!.updatedAt, upgradeStamp);
    // Named ids too.
    expect(
      (await repos.dances.upgradeBorrowedTwinsInStore(
        danceIds: ['upgradable', 'kept', 'contra', 'missing'],
      )).upgraded,
      0,
    );
    expect((await repos.dances.getById('upgradable'))!.updatedAt, upgradeStamp);
  });

  test('the upgrade is stamped one tick past the body it rewrote: a later '
      'human edit elsewhere still wins last-writer-wins', () async {
    final db = openTestDatabase();
    addTearDown(db.close);
    final repos = reposFor(db);
    final rewritten = DateTime.utc(2026, 3, 1);
    await repos.dances.writeFromSync(
      english('e', [circle]).copyWith(updatedAt: rewritten),
    );
    // Another device's human edit of the same dance, made after the body the
    // upgrade rewrote and before this device ran it, and not yet here.
    final peerEdit = rewritten.add(const Duration(minutes: 5));
    await repos.dances.upgradeBorrowedTwinsInStore();
    final dance = (await repos.dances.getById('e'))!;
    expect(moves(dance), ['ecd_circle']);
    expect(dance.updatedAt, rewritten.add(storedTimestampTick));
    // Both changed since the baseline: the higher stamp wins (sync-spec
    // §6.3), and that is the human edit.
    expect(dance.updatedAt.isBefore(peerEdit), isTrue);
  });

  test('two devices on one build that upgrade the same body publish the same '
      'record', () async {
    // The whole wire record each device would publish (body, stamps and
    // all), not only the figures and the stamp: two devices with the same
    // twin tables must hold one version, or Device Sync meets an
    // equal-stamp tie between them.
    final published = <SyncMergeCandidate>[];
    const address = (kind: SyncRecordKind.dance, recordId: 'e');
    for (var device = 0; device < 2; device++) {
      final db = openTestDatabase();
      addTearDown(db.close);
      final repos = reposFor(db);
      await repos.dances.writeFromSync(english('e', [circle]));
      final before = (await CompendiumSyncStorage(
        repos,
      ).currentCandidates({address}))[address]!;
      await repos.dances.upgradeBorrowedTwinsInStore();
      final after = (await CompendiumSyncStorage(
        repos,
      ).currentCandidates({address}))[address]!;
      // Control: the upgrade did change what the device publishes.
      expect(after.wireHash, isNot(before.wireHash));
      expect(after.updatedAt, upgradeStamp);
      published.add(after);
    }
    expect(published[0].wireHash, published[1].wireHash);
    expect(published[0].blob.body, published[1].blob.body);
  });

  test('a dance that cannot be written is rolled back alone and reported; '
      'the rest are upgraded', () async {
    final db = openTestDatabase();
    addTearDown(db.close);
    final repos = reposFor(db);
    final level = await repos.difficultyLevels.createCustom(
      label: 'Challenge',
      position: 9,
    );
    await repos.dances.writeFromSync(
      english('blocked', [circle]).copyWith(difficultyLevelId: level.id),
    );
    await repos.dances.writeFromSync(english('fine', [circle]));
    // The level is tombstoned under the live dance, so writing it throws.
    await tombstoneLevel(db, level.id);

    final failures = <String>[];
    final outcome = await repos.dances.upgradeBorrowedTwinsInStore(
      onDanceFailed: (id, _, _) => failures.add(id),
    );
    expect(outcome.upgraded, 1);
    expect(outcome.failed, 1);
    expect(failures, ['blocked']);
    expect(moves((await repos.dances.getById('fine'))!), ['ecd_circle']);
    final blocked = (await repos.dances.getById('blocked'))!;
    expect(moves(blocked), ['circle']);
    expect(blocked.updatedAt, created);
    expect(await indexedMoves(db, 'blocked'), ['circle']);
  });

  test('a dance whose write fails after its row is written is rolled back '
      'alone', () async {
    final db = openTestDatabase();
    addTearDown(db.close);
    final repos = reposFor(db);
    final _ = await repos.choreographers.upsert(
      Choreographer(id: 'c1', name: 'Alice'),
    );
    for (final id in ['a', 'b', 'c']) {
      await repos.dances.writeFromSync(
        english(id, [circle]).copyWith(authorIds: ['c1']),
      );
    }
    // The write of `b` fails after its dances row and the removal of its
    // author rows, when it puts the author back.
    await db.customStatement(
      "CREATE TRIGGER fail_b BEFORE INSERT ON dance_authors "
      "WHEN NEW.dance_id = 'b' BEGIN SELECT RAISE(ABORT, 'boom'); END",
    );
    final failures = <String>[];
    final outcome = await repos.dances.upgradeBorrowedTwinsInStore(
      onDanceFailed: (id, _, _) => failures.add(id),
    );
    expect(failures, ['b']);
    expect(outcome.upgraded, 2);
    expect(outcome.failed, 1);
    for (final id in ['a', 'c']) {
      expect(moves((await repos.dances.getById(id))!), ['ecd_circle']);
    }
    final b = (await repos.dances.getById('b'))!;
    expect(moves(b), ['circle']);
    expect(b.updatedAt, created);
    expect(b.authorIds, ['c1']);
  });

  test(
    'a chunk that fails as a whole reports and counts each dance once',
    () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final repos = reposFor(db);
      final level = await repos.difficultyLevels.createCustom(
        label: 'Challenge',
        position: 9,
      );
      await repos.dances.writeFromSync(
        english('blocked', [circle]).copyWith(difficultyLevelId: level.id),
      );
      await repos.dances.writeFromSync(english('fine', [circle]));
      await tombstoneLevel(db, level.id);
      // The chunk's index rebuild fails, after `blocked` has already failed on
      // its own.
      await db.customStatement(
        'CREATE TRIGGER fail_index BEFORE INSERT ON dance_figures '
        "BEGIN SELECT RAISE(ABORT, 'index'); END",
      );
      final failures = <String>[];
      final outcome = await repos.dances.upgradeBorrowedTwinsInStore(
        onDanceFailed: (id, _, _) => failures.add(id),
      );
      expect(failures..sort(), ['blocked', 'fine']);
      expect(outcome.failed, 2);
      expect(outcome.upgraded, 0);
      final fine = (await repos.dances.getById('fine'))!;
      expect(moves(fine), ['circle']);
      expect(fine.updatedAt, created);
    },
  );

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
      expect(dance.updatedAt, upgradeStamp);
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

    test('never stops startup: a dance it cannot write is reported, the '
        'others are upgraded, and the marker is written', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final setup = reposFor(db);
      await setup.ensureMigrated();
      final level = await setup.difficultyLevels.createCustom(
        label: 'Challenge',
        position: 9,
      );
      await setup.dances.writeFromSync(
        english('blocked', [circle]).copyWith(difficultyLevelId: level.id),
      );
      await setup.dances.writeFromSync(english('fine', [circle]));
      await tombstoneLevel(db, level.id);
      await db.customUpdate(
        'DELETE FROM settings WHERE key = ?',
        variables: [Variable<String>(borrowedTwinUpgradeFingerprintKey)],
      );

      final errors = <Object>[];
      await reposFor(
        db,
      ).ensureMigrated(onRecoverableError: (error, _) => errors.add(error));
      expect(errors, hasLength(1));
      expect(moves((await setup.dances.getById('fine'))!), ['ecd_circle']);
      expect(moves((await setup.dances.getById('blocked'))!), ['circle']);
      // Written all the same: the dance is retried by its next save or the
      // upgrade after a sync pass, not by a pass at every launch.
      expect(await marker(db), jsonEncode(shippedTwinTablesFingerprint));
    });

    test('a pass that throws outright is reported, not rethrown, and writes '
        'no marker', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final failing = _FailingUpgradeDances(db);
      final errors = <Object>[];
      await reposFor(
        db,
        dances: failing,
      ).ensureMigrated(onRecoverableError: (error, _) => errors.add(error));
      expect(failing.calls, 1);
      expect(errors.single, isStateError);
      expect(await marker(db), isNull);

      await reposFor(db).ensureMigrated();
      expect(await marker(db), jsonEncode(shippedTwinTablesFingerprint));
    });

    test('does not report its progress as the search index\'s', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final setup = reposFor(db);
      await setup.ensureMigrated();
      for (final id in ['a', 'b', 'c']) {
        await setup.dances.writeFromSync(english(id, [circle]));
      }
      await db.customUpdate(
        'DELETE FROM settings WHERE key = ?',
        variables: [Variable<String>(borrowedTwinUpgradeFingerprintKey)],
      );
      final seen = <DerivedRebuildProgress>[];
      await reposFor(db).ensureMigrated(onDerivedRebuildProgress: seen.add);
      expect(moves((await setup.dances.getById('c'))!), ['ecd_circle']);
      expect(seen, isEmpty);
    });
  });

  // Pre-stable audit item F-15 (#3163): an upgrade stamps a dance one tick
  // newer, which would settle a same-second tie the user has been asked about.
  group('a dance whose same-second choice is waiting', () {
    const tied = (kind: SyncRecordKind.dance, recordId: 'e');

    /// Another device's version of the stored dance [tied]: the same second,
    /// another title.
    Future<SyncMergeCandidate> otherVersion(CompendiumRepositories r) async {
      final local = (await CompendiumSyncStorage(r).snapshot()).local[tied]!;
      return SyncMergeCandidate.fromBlob(
        SyncRecordBlob(
          kind: local.blob.kind,
          id: local.blob.id,
          updatedAt: local.updatedAt,
          deletedAt: null,
          existenceAt: local.existenceAt,
          body: {...local.blob.body, 'title': 'theirs'},
        ),
        peerId: 'peer',
      );
    }

    /// Merges [peer] as a sync pass does, and queues the choices it raises.
    Future<SyncMergePlan> merge(
      CompendiumRepositories r,
      SyncMergeCandidate peer,
    ) async {
      final storage = CompendiumSyncStorage(r);
      final plan = const SyncMergeEngine().plan(
        local: {tied: (await storage.snapshot()).local[tied]!},
        baseline: const {},
        peers: [
          {tied: peer},
        ],
      );
      await storage.refreshConflictReviews(plan.reviews);
      return plan;
    }

    Future<List<ReviewQueueRow>> waiting(CompendiumRepositories r) async => [
      for (final row in await r.syncLocal.listReviewQueue())
        if (row.reason == syncConflictChoiceReason) row,
    ];

    /// This device's copy is as it was, the choice still waits after the next
    /// merge, and the other device's version is still the one on offer.
    Future<void> expectStillAsked(
      CompendiumRepositories r,
      SyncMergeCandidate peer,
    ) async {
      final dance = (await r.dances.getById('e'))!;
      expect(moves(dance), ['circle']);
      expect(dance.title, 'e');
      expect(dance.updatedAt, created);
      final plan = await merge(r, peer);
      expect(plan.uploads, isEmpty);
      expect((await waiting(r)).single.candidateHash, peer.wireHash);
    }

    /// Stores the tied dance and an untied one the upgrade changes too, and
    /// queues the choice.
    Future<SyncMergeCandidate> plantTie(CompendiumRepositories r) async {
      await r.dances.writeFromSync(english('e', [circle]));
      await r.dances.writeFromSync(english('untied', [circle]));
      final peer = await otherVersion(r);
      await merge(r, peer);
      expect(await waiting(r), hasLength(1));
      return peer;
    }

    Future<void> staleMarker(CompendiumDatabase db) => db.customUpdate(
      'UPDATE settings SET value_json = ? WHERE key = ?',
      variables: [
        Variable<String>(jsonEncode('stale')),
        Variable<String>(borrowedTwinUpgradeFingerprintKey),
      ],
    );

    test('is left alone by the pass over the collection, and by the pass '
        'after a sync, until the choice is made', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final repos = reposFor(db);
      await repos.ensureMigrated();
      final peer = await plantTie(repos);
      await staleMarker(db);

      await reposFor(db).ensureMigrated();
      expect(moves((await repos.dances.getById('untied'))!), ['ecd_circle']);
      expect(await marker(db), jsonEncode(shippedTwinTablesFingerprint));
      await expectStillAsked(repos, peer);

      // What the app's sync runtime runs after a pass that applied a dance.
      final afterSync = await repos.dances.upgradeBorrowedTwinsInStore();
      expect(afterSync.upgraded, 0);
      expect(afterSync.failed, 0);
      await expectStillAsked(repos, peer);

      await CompendiumSyncStorage(repos).resolveConflicts([
        SyncConflictDecision(
          kind: SyncRecordKind.dance,
          recordId: 'e',
          keepCandidateHash: peer.wireHash,
        ),
      ]);
      expect(await waiting(repos), isEmpty);
      final decided = await repos.dances.upgradeBorrowedTwinsInStore();
      expect(decided.upgraded, 1);
      final dance = (await repos.dances.getById('e'))!;
      expect(dance.title, 'theirs');
      expect(moves(dance), ['ecd_circle']);
    });

    for (final mode in RestoreMode.values) {
      test('is left alone by an archive restore (${mode.name}), which clears '
          'the queue the next sync fills again', () async {
        final db = openTestDatabase();
        addTearDown(db.close);
        final repos = reposFor(db);
        await repos.ensureMigrated();
        final peer = await plantTie(repos);

        final result = await ArchiveRestorer(repos).restore(
          CompendiumArchive(
            exportedAt: DateTime.utc(2026, 2, 1),
            dances: [
              english('e', [circle]),
              english('untied', [circle]),
            ],
          ),
          mode: mode,
          backupCreatedAt: DateTime.utc(2026, 2, 1),
        );
        expect(result.errors, isEmpty);
        // Control: the restore did upgrade, and did clear the queue.
        expect(moves((await repos.dances.getById('untied'))!), ['ecd_circle']);
        expect(await waiting(repos), isEmpty);
        await expectStillAsked(repos, peer);
      });
    }

    test('is not held back by a queued row that is not such a choice, or not '
        'about a dance', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final repos = reposFor(db);
      await repos.ensureMigrated();
      await repos.dances.writeFromSync(english('e', [circle]));
      for (final (kind, reason) in [
        (SyncRecordKind.dance, syncDanceChoreographyAmbiguityReason),
        (SyncRecordKind.program, syncConflictChoiceReason),
      ]) {
        await repos.syncLocal.enqueueReview(
          kind: kind,
          recordId: 'e',
          counterpartId: 'other',
          reason: reason,
          candidateBlob: '',
          candidateHash: 'other',
          queuedAt: created,
        );
      }
      final outcome = await repos.dances.upgradeBorrowedTwinsInStore();
      expect(outcome.upgraded, 1);
    });

    test('is not known until a sync has queued it: the upgrade still outranks '
        'a same-second edit this device has not synced', () async {
      // Accepted by the maintainer (#3163, 24 December 2026).
      final db = openTestDatabase();
      addTearDown(db.close);
      final repos = reposFor(db);
      await repos.ensureMigrated();
      await repos.dances.writeFromSync(english('e', [circle]));
      final peer = await otherVersion(repos);
      await repos.dances.upgradeBorrowedTwinsInStore();
      final plan = await merge(repos, peer);
      expect(plan.reviews, isEmpty);
      expect(plan.uploads, hasLength(1));
    });
  });

  group('an archive restore', () {
    test('reports a dance it cannot upgrade, and still succeeds', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final repos = reposFor(db);
      await repos.ensureMigrated();
      // The restore's own write stores the contra circle; only the upgrade
      // after it writes the twin, and that write fails.
      await db.customStatement(
        'CREATE TRIGGER fail_upgrade BEFORE UPDATE ON dances '
        "WHEN NEW.figures_json LIKE '%ecd_circle%' "
        "BEGIN SELECT RAISE(ABORT, 'boom'); END",
      );
      final errors = <Object>[];
      final result = await ArchiveRestorer(repos).restore(
        CompendiumArchive(
          exportedAt: DateTime.utc(2026, 2, 1),
          dances: [
            english('e', [circle]),
          ],
        ),
        backupCreatedAt: DateTime.utc(2026, 2, 1),
        onRecoverableError: (error, _) => errors.add(error),
      );
      expect(result.errors, isEmpty);
      expect(errors, hasLength(1));
      final dance = (await repos.dances.getById('e'))!;
      expect(moves(dance), ['circle']);
      expect(dance.updatedAt, created);
    });

    test('writes the archive\'s dance as it is, then upgrades it as an edit '
        'stamped one tick past the archived body\'s', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final repos = reposFor(db);
      await repos.ensureMigrated();
      final backupMade = DateTime.utc(2026, 2, 1);
      final archived = english('e', [circle]);
      final result = await ArchiveRestorer(repos).restore(
        CompendiumArchive(exportedAt: backupMade, dances: [archived]),
        backupCreatedAt: backupMade,
      );
      expect(result.errors, isEmpty);
      final dance = (await repos.dances.getById('e'))!;
      expect(moves(dance), ['ecd_circle']);
      // One tick past the archived body's own stamp, not the backup's
      // creation time, so an edit made after the archived body still wins.
      expect(archived.updatedAt.isBefore(backupMade), isTrue);
      expect(dance.updatedAt, archived.updatedAt.add(storedTimestampTick));
    });
  });
}

Future<void> tombstoneLevel(CompendiumDatabase db, String id) =>
    db.customUpdate(
      'UPDATE difficulty_levels SET deleted_at = ? WHERE id = ?',
      variables: [
        Variable<int>(DateTime.utc(2026, 5).millisecondsSinceEpoch ~/ 1000),
        Variable<String>(id),
      ],
    );

Future<List<String>> indexedMoves(CompendiumDatabase db, String id) async => [
  for (final row
      in await db
          .customSelect(
            'SELECT move FROM dance_figures WHERE dance_id = ? ORDER BY idx',
            variables: [Variable<String>(id)],
          )
          .get())
    row.read<String>('move'),
];

Future<int> ftsRows(CompendiumDatabase db, String id) async =>
    (await db
            .customSelect(
              'SELECT count(*) AS n FROM dance_fts WHERE dance_id = ?',
              variables: [Variable<String>(id)],
            )
            .getSingle())
        .read<int>('n');

final class _FailingUpgradeDances extends DanceRepository {
  _FailingUpgradeDances(CompendiumDatabase db)
    : super(
        db,
        shippedTaxonomies.anyForm,
        taxonomyForForm: shippedTaxonomies.forForm,
      );

  int calls = 0;

  @override
  Future<BorrowedTwinStoreUpgrade> upgradeBorrowedTwinsInStore({
    Iterable<String>? danceIds,
    void Function(String danceId, Object error, StackTrace stack)?
    onDanceFailed,
  }) async {
    calls++;
    throw StateError('upgrade failed');
  }
}
