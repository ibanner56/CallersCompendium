import 'package:compendium_core/compendium_core.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:test/test.dart';

import 'fixtures.dart';
import 'test_database.dart';

/// The proof sync-spec §6.5 asks for before an operation may change a record's
/// content without advancing `updatedAt` (invariant I1): the one-time
/// normalisation pass and its retry, each against both conditions.
void main() {
  // Two devices are two databases here, on purpose.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  const composed = 'caf\u00e9';
  const decomposed = 'cafe\u0301';
  const tagAddress = (kind: SyncRecordKind.tag, recordId: 'tag');
  final stamp = DateTime.utc(2026, 1, 2, 12);

  /// One device's library, holding the same records as every other's and, when
  /// [blocked], one more tag and source that already hold the composed name.
  /// Every record is written properly first, so its stamps are real, and then
  /// put back into the form a build without the normalising write path stored.
  Future<_Device> openDevice(String deviceId, {required bool blocked}) async {
    final db = openTestDatabase();
    addTearDown(db.close);
    final repos = CompendiumRepositories(db, contraTaxonomy);
    await repos.settings.set('sync_device_id', deviceId);
    await repos.dances.create(
      sampleDance(id: 'dance', createdAt: stamp, updatedAt: stamp),
    );
    // ignore: unused_result
    await repos.tags.upsert(
      Tag(id: 'tag', name: 'placeholder'),
      at: stamp,
    );
    // ignore: unused_result
    await repos.choreographers.upsert(
      Choreographer(id: 'author', name: 'placeholder'),
      at: stamp,
    );
    await repos.publishedSources.upsert(
      PublishedSource(id: 'source', title: 'placeholder'),
      at: stamp,
    );
    await repos.settings.set('default_program_band', 'placeholder', at: stamp);
    if (blocked) {
      // ignore: unused_result
      await repos.tags.upsert(
        Tag(id: 'other', name: composed),
        at: stamp,
      );
      await repos.publishedSources.upsert(
        PublishedSource(id: 'other', title: composed),
        at: stamp,
      );
    }
    await db.customStatement('UPDATE dances SET title = ?', [decomposed]);
    await db.customStatement("UPDATE tags SET name = ? WHERE id = 'tag'", [
      decomposed,
    ]);
    await db.customStatement('UPDATE choreographers SET name = ?', [
      decomposed,
    ]);
    await db.customStatement(
      "UPDATE published_sources SET title = ? WHERE id = 'source'",
      [decomposed],
    );
    await db.customStatement(
      "UPDATE settings SET value_json = ? WHERE key = 'default_program_band'",
      ['"$decomposed"'],
    );
    await repos.resetNormalisationStateForRestore();
    return _Device(db);
  }

  /// Leaves a completed pass behind that skipped the blocked tag, so what runs
  /// next is the retry.
  Future<_Device> openDeviceOwingRetry(String deviceId) async {
    final device = await openDevice(deviceId, blocked: true);
    await device.normalise();
    expect(await device.tagName(), decomposed, reason: 'precondition');
    return device;
  }

  /// Checks that the difference in the tag is settled in silence on neither
  /// device. The one that skipped it meets a §6.3 tie, which asks the user. The
  /// one that normalised it refuses the other's copy before the merge, as not
  /// canonical (§6.5), and reports it.
  Future<void> expectSurfaces({
    required _Device normalised,
    required _Device skipped,
  }) async {
    final normalisedTag = await normalised.candidate(tagAddress);
    final skippedTag = await skipped.candidate(tagAddress);
    expect(normalisedTag.blob.body['name'], composed);
    expect(skippedTag.blob.body['name'], decomposed);
    expect(normalisedTag.updatedAt, skippedTag.updatedAt);

    final admitted = admitSyncInboundCandidate(normalisedTag).candidate!;
    final plan = const SyncMergeEngine().plan(
      local: {tagAddress: skippedTag},
      baseline: const {},
      peers: [
        {tagAddress: admitted},
      ],
    );
    final decision = plan.decisions.single;
    expect(decision.action, SyncMergeAction.review);
    expect(decision.conflict!.local!.blob.body['name'], decomposed);
    expect(decision.conflict!.candidates.single.blob.body['name'], composed);

    final refused = admitSyncInboundCandidate(skippedTag);
    expect(refused.candidate, isNull);
    expect(refused.report!.code, SyncReportCode.nonCanonicalWireBody);
  }

  group('the one-time pass', () {
    test('gives the same output on every run, and moves no stamp', () async {
      final outputs = <Map<String, Object?>>[];
      for (final deviceId in ['device-a', 'device-b']) {
        final device = await openDevice(deviceId, blocked: true);
        final before = await device.content();
        await device.normalise();

        final after = await device.content();
        // Everything but the four repaired values is as it was, the stamps
        // included; the blocked tag is not one of them.
        expect(after, {
          ...before,
          'dances/dance': {...before['dances/dance']!, 'title': composed},
          'choreographers/author': {
            ...before['choreographers/author']!,
            'name': composed,
          },
          'published_sources/source': {
            ...before['published_sources/source']!,
            'title': composed,
          },
          'settings/default_program_band': {
            ...before['settings/default_program_band']!,
            'value_json': '"$composed"',
          },
        });
        outputs.add(after);

        // Run again from the start, it changes nothing.
        await CompendiumRepositories(
          device.db,
          contraTaxonomy,
        ).resetNormalisationStateForRestore();
        await device.normalise();
        expect(await device.content(), after);
      }
      expect(outputs.first, outputs.last);
    });

    test('depends on another row only where the difference surfaces', () async {
      final alone = await openDevice('device-a', blocked: false);
      final blocked = await openDevice('device-b', blocked: true);

      await alone.normalise();
      await blocked.normalise();

      final aloneContent = await alone.content();
      final blockedContent = await blocked.content();
      for (final record in aloneContent.keys) {
        if (record == 'tags/tag') continue;
        expect(blockedContent[record], aloneContent[record], reason: record);
      }
      await expectSurfaces(normalised: alone, skipped: blocked);
    });
  });

  group('the retry', () {
    test('gives the same output on every run, and moves no stamp', () async {
      final outputs = <Map<String, Object?>>[];
      for (final deviceId in ['device-a', 'device-b']) {
        final device = await openDeviceOwingRetry(deviceId);
        await device.freeTheName();
        final before = await device.content();
        await device.normalise();

        final after = await device.content();
        expect(after, {
          ...before,
          'tags/tag': {...before['tags/tag']!, 'name': composed},
        });
        outputs.add(after);

        await device.normalise();
        expect(await device.content(), after);
      }
      expect(outputs.first, outputs.last);
    });

    test('depends on another row only where the difference surfaces', () async {
      final freed = await openDeviceOwingRetry('device-a');
      final blocked = await openDeviceOwingRetry('device-b');
      await freed.freeTheName();

      await freed.normalise();
      await blocked.normalise();

      await expectSurfaces(normalised: freed, skipped: blocked);
    });
  });
}

class _Device {
  _Device(this.db);

  final CompendiumDatabase db;

  /// Opens the library as the app does at launch: the pass, or its retry.
  Future<void> normalise() =>
      CompendiumRepositories(db, contraTaxonomy).ensureMigrated();

  /// Moves the other tag off the name both want.
  Future<void> freeTheName() =>
      db.customStatement("UPDATE tags SET name = 'renamed' WHERE id = 'other'");

  Future<String> tagName() async => (await (db.select(
    db.tags,
  )..where((t) => t.id.equals('tag'))).getSingle()).name;

  /// Every column, stamps included, of the records the tests write.
  Future<Map<String, Map<String, Object?>>> content() async => {
    for (final table in [
      'dances',
      'tags',
      'choreographers',
      'published_sources',
    ])
      for (final row in await db.customSelect('SELECT * FROM $table').get())
        '$table/${row.data['id']}': row.data,
    'settings/default_program_band':
        (await db
                .customSelect(
                  'SELECT * FROM settings '
                  "WHERE key = 'default_program_band' AND deleted_at IS NULL",
                )
                .getSingle())
            .data,
  };

  /// This device's copy of a record, as it would publish it.
  Future<SyncMergeCandidate> candidate(SyncRecordAddress address) async {
    final storage = CompendiumSyncStorage(
      CompendiumRepositories(db, contraTaxonomy),
    );
    return (await storage.snapshot()).publication[address]!;
  }
}
