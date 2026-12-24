import 'package:compendium_app/src/sync/sync_coordinator.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';

import '../support/in_memory_sync_server.dart';
import '../support/test_repositories.dart';

/// A record with text over a limit, or text that looks like encoded data, held
/// back on one device while the rest syncs (sync-spec §6.9). Two real databases
/// sync through an in-memory store.
void main() {
  // Two databases in one isolate is the point of these tests.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final productionKdfIterations = syncIdentityKdfIterations;
  setUpAll(() => syncIdentityKdfIterations = 1000);
  tearDownAll(() => syncIdentityKdfIterations = productionKdfIterations);

  const d1 = '00000000-0000-4000-8000-0000000000d1';
  const d2 = '00000000-0000-4000-8000-0000000000d2';
  const v1 = '00000000-0000-4000-8000-0000000000e1';
  final encoded = 'QUJD' * 60;
  final long = 'step ' * 4001;

  late InMemorySyncServer server;
  late InMemorySyncDevice a;
  late InMemorySyncDevice b;
  late DateTime clock;
  DateTime tick() => clock = clock.add(const Duration(minutes: 1));

  setUp(() {
    final now = DateTime.now().toUtc();
    clock = DateTime.utc(now.year, now.month, now.day, now.hour, now.minute);
    server = InMemorySyncServer();
    InMemorySyncDevice device(String id) {
      final result = InMemorySyncDevice(
        server,
        deviceId: id,
        repositories: openTestRepositories(),
      );
      addTearDown(result.dispose);
      return result;
    }

    a = device('device-a');
    b = device('device-b');
  });

  Future<void> create(
    InMemorySyncDevice on,
    String id, {
    String notes = 'short',
  }) {
    final at = tick();
    return on.repositories.dances.create(
      Dance(
        id: id,
        title: 'Dance $id',
        callingNotes: notes,
        createdAt: at,
        updatedAt: at,
      ),
    );
  }

  Future<String?> notesOn(InMemorySyncDevice on, [String id = d1]) async =>
      (await on.repositories.dances.getById(id))?.callingNotes;

  Future<void> setNotes(InMemorySyncDevice on, String notes) async {
    final dance = (await on.repositories.dances.getById(d1))!;
    await on.repositories.dances.update(
      dance.copyWith(callingNotes: notes, updatedAt: tick()),
      localUserEdit: true,
    );
  }

  List<String?> heldBack(SyncPassResult result) => [
    for (final report in result.reports)
      if (report.code == SyncReportCode.withheldOverLimitText) report.recordId,
  ];

  for (final (what, text) in [('encoded', encoded), ('long', long)]) {
    test('$what text is held back and named, and the rest syncs', () async {
      await create(a, d1, notes: text);
      await create(a, d2);
      final result = await a.sync();
      expect(heldBack(result), [d1]);
      expect(result.reports.single.message, contains('callingNotes'));
      await b.sync();
      expect(await notesOn(b), isNull);
      expect(await notesOn(b, d2), 'short');

      await setNotes(a, 'shorter');
      expect(heldBack(await a.sync()), isEmpty);
      await b.sync();
      expect(await notesOn(b), 'shorter');
    });
  }

  test('an edit on another device does not replace unsent text', () async {
    await create(a, d1);
    for (final on in [a, b, a]) {
      await on.sync();
    }
    await setNotes(a, long);
    await a.sync();
    await setNotes(b, 'edited on B');
    await b.sync();
    expect(heldBack(await a.sync()), [d1]);
    expect(await notesOn(a), long);
    expect(await notesOn(b), 'edited on B');
  });

  group('text every device already had', () {
    // Shared by a device on a version of the app from before the limits, which
    // has since stopped naming it: only what A and B recorded says it is agreed.
    setUp(() async {
      // A is attached before the dance arrives, and B attaches to it.
      await a.sync();
      final at = tick();
      final body = encodeSyncRecordBlobUtf8(
        syncRecordBlobForEntity(
          SyncRecordKind.dance,
          Dance(
            id: d1,
            title: 'Dance',
            callingNotes: long,
            createdAt: at,
            updatedAt: at,
          ),
          updatedAt: at,
          existenceAt: at,
        )!,
      );
      final older = server.transportFor('device-older');
      Future<void> publish(Map<String, String> dances) => older.putManifest(
        'device-older',
        encodeSyncManifestUtf8(
          SyncManifest(
            deviceId: 'device-older',
            epoch: server.epoch,
            writtenAt: at,
            records: {SyncRecordKind.dance: dances},
          ),
        ),
      );
      await older.putBlob(sha256Hex(body), body);
      await publish({d1: sha256Hex(body)});
      for (final on in [a, b, a]) {
        final result = await on.sync();
        expect(await notesOn(on), long);
        expect(heldBack(result), [d1]);
      }
      await publish({});
    });

    test('is cleared by shortening it on one of them', () async {
      await setNotes(b, 'shorter');
      expect(heldBack(await b.sync()), isEmpty);
      expect(heldBack(await a.sync()), isEmpty);
      expect(await notesOn(a), 'shorter');
    });

    test('is deleted everywhere by deleting it for good on one', () async {
      await b.repositories.dances.softDelete(d1, at: tick());
      await b.repositories.dances.permanentlyDelete(d1, now: tick());
      expect(heldBack(await b.sync()), isEmpty);
      expect(heldBack(await a.sync()), isEmpty);
      expect(await notesOn(a), isNull);
      await b.sync();
      expect(await notesOn(b), isNull);
    });
  });

  test(
    'a deleted venue with text over a limit is deleted everywhere',
    () async {
      Future<void> venue(String notes) => a.repositories.venues.upsert(
        Venue(id: v1, name: 'Hall', notes: notes),
        at: tick(),
        localUserEdit: true,
      );
      await venue('short');
      for (final on in [a, b, a]) {
        await on.sync();
      }
      await venue(long);
      expect(heldBack(await a.sync()), [v1]);
      await a.repositories.venues.delete(v1, at: tick());
      expect(heldBack(await a.sync()), isEmpty);
      await b.sync();
      expect(await b.repositories.venues.getById(v1), isNull);
      for (final on in [a, b]) {
        expect([
          for (final r in (await on.sync()).reports)
            '${on.deviceId} ${r.code} ${r.message}',
        ], isEmpty);
      }
    },
  );

  group('a venue every device already had, with text over a limit', () {
    const p1 = '00000000-0000-4000-8000-0000000000f1';

    /// Publishes the venue as a version of the app from before the limits.
    Future<void> publishOlder(DateTime at, {DateTime? deletedAt}) async {
      final live = syncRecordBlobForEntity(
        SyncRecordKind.venue,
        Venue(id: v1, name: 'Hall', notes: long),
        updatedAt: at,
        existenceAt: at,
      )!;
      final body = encodeSyncRecordBlobUtf8(
        SyncRecordBlob(
          kind: SyncRecordKind.venue,
          id: v1,
          updatedAt: at,
          deletedAt: deletedAt,
          existenceAt: deletedAt ?? at,
          body: live.body,
        ),
      );
      final older = server.transportFor('device-older');
      await older.putBlob(sha256Hex(body), body);
      await older.putManifest(
        'device-older',
        encodeSyncManifestUtf8(
          SyncManifest(
            deviceId: 'device-older',
            epoch: server.epoch,
            writtenAt: at,
            records: {
              SyncRecordKind.venue: {v1: sha256Hex(body)},
            },
          ),
        ),
      );
    }

    Future<String?> venueNotes(InMemorySyncDevice on) async =>
        (await on.repositories.venues.getById(v1))?.notes;

    late DateTime at;
    setUp(() async {
      await a.sync();
      at = tick();
      await publishOlder(at);
      for (final on in [a, b, a]) {
        expect(heldBack(await on.sync()), [v1]);
      }
      expect(await venueNotes(b), long.trimRight());
    });

    test('is deleted everywhere when an older version deletes it', () async {
      await publishOlder(at, deletedAt: tick());
      for (final on in [a, b, a, b]) {
        expect(
          [for (final report in (await on.sync()).reports) report.code],
          isEmpty,
          reason: on.deviceId,
        );
        expect(await venueNotes(on), isNull);
      }
    });

    test('keeps its text when restoring a program brings it back', () async {
      final made = tick();
      await a.repositories.programs.create(
        Program(
          id: p1,
          title: 'Program',
          venueId: v1,
          createdAt: made,
          updatedAt: made,
        ),
      );
      for (final on in [a, b, a]) {
        await on.sync();
      }
      await a.repositories.programs.softDelete(p1, at: tick());
      await a.repositories.venues.delete(v1, at: tick());
      for (final on in [a, b, a, b]) {
        // About the venue only: a deleted program that names a deleted venue
        // raises a report of its own, whatever the venue's text.
        expect(
          (await on.sync()).reports.where(
            (report) => report.kind == SyncRecordKind.venue,
          ),
          isEmpty,
          reason: on.deviceId,
        );
      }
      expect(await venueNotes(b), isNull);

      await b.repositories.programs.restore(p1, at: tick());
      expect(await venueNotes(b), long.trimRight());
      expect(heldBack(await b.sync()), [v1]);
      expect(await venueNotes(b), long.trimRight());
    });

    Future<int?> storedNotes(InMemorySyncDevice on) async =>
        (await on.repositories.db
                .customSelect(
                  "SELECT length(notes) AS n FROM venues WHERE id = '$v1'",
                )
                .getSingle())
            .read<int?>('n');

    test('keeps its text on a device where it was already deleted', () async {
      await a.repositories.venues.delete(v1, at: tick());
      await b.repositories.venues.delete(v1, at: tick());
      for (final on in [a, b, a, b]) {
        expect((await on.sync()).reports, isEmpty, reason: on.deviceId);
      }
      expect(await storedNotes(a), long.trimRight().length);
      expect(await storedNotes(b), long.trimRight().length);
      expect(
        server.manifestOf('device-a')!.records[SyncRecordKind.venue],
        server.manifestOf('device-b')!.records[SyncRecordKind.venue],
      );
    });

    test('keeps an edit made after the epoch changed, whatever is deleted '
        'elsewhere', () async {
      final next = InMemorySyncServer(epoch: 'epoch-2');
      final [a2, b2] = [
        for (final on in [a, b])
          InMemorySyncDevice(
            next,
            deviceId: on.deviceId,
            repositories: on.repositories,
          ),
      ];
      for (final on in [a2, b2, a2, b2]) {
        expect(heldBack(await on.sync()), [v1], reason: on.deviceId);
      }
      await a2.repositories.venues.upsert(
        Venue(id: v1, name: 'Hall', notes: '${long}unsent'),
        at: tick(),
      );
      await b2.repositories.venues.delete(v1, at: tick());
      for (final on in [b2, a2, b2]) {
        await on.sync();
      }
      expect(heldBack(await a2.sync()), [v1]);
      expect(await venueNotes(a2), '${long}unsent');
    });

    test('keeps its text when a second deletion comes while one waits for a '
        'program here', () async {
      final c = InMemorySyncDevice(
        server,
        deviceId: 'device-c',
        repositories: openTestRepositories(),
      );
      addTearDown(c.dispose);
      await c.sync();
      final made = tick();
      await a.repositories.programs.create(
        Program(
          id: p1,
          title: 'Program',
          venueId: v1,
          createdAt: made,
          updatedAt: made,
        ),
      );
      await b.repositories.venues.delete(v1, at: tick());
      await b.sync();
      await a.sync();
      expect(await venueNotes(a), long.trimRight(), reason: 'still cited');
      await c.repositories.venues.delete(v1, at: tick());
      await c.sync();
      await a.sync();
      await a.repositories.programs.softDelete(p1, at: tick());
      for (final on in [a, b, c, a]) {
        await on.sync();
      }
      expect(await venueNotes(a), isNull);
      expect(await storedNotes(a), long.trimRight().length);
    });

    test('keeps its text when another field was edited before the '
        'deletion', () async {
      await b.repositories.venues.upsert(
        Venue(id: v1, name: 'New hall', notes: long.trimRight()),
        at: tick(),
      );
      await b.repositories.venues.delete(v1, at: tick());
      for (final on in [b, a, b, a]) {
        await on.sync();
      }
      final row = await a.repositories.db
          .customSelect("SELECT name FROM venues WHERE id = '$v1'")
          .getSingle();
      expect(row.read<String>('name'), 'New hall');
      expect(await venueNotes(a), isNull);
      expect(await storedNotes(a), long.trimRight().length);
      expect(
        server.manifestOf('device-a')!.records[SyncRecordKind.venue],
        server.manifestOf('device-b')!.records[SyncRecordKind.venue],
      );
    });

    test('keeps its text when a deletion dated far ahead is redated', () async {
      await b.repositories.venues.delete(v1, at: tick());
      await b.sync();
      await a.sync();
      await a.repositories.venues.restore(v1, at: tick());
      await a.repositories.venues.delete(
        v1,
        at: clock.add(const Duration(days: 40)),
      );
      for (final on in [a, b, a, b]) {
        await on.sync();
      }
      final row = await a.repositories.db
          .customSelect("SELECT existence_at AS e FROM venues WHERE id = '$v1'")
          .getSingle();
      expect(
        row.read<DateTime>('e').isBefore(clock.add(const Duration(days: 2))),
        isTrue,
        reason: 'redated',
      );
      expect(await storedNotes(a), long.trimRight().length);
    });
  });

  test('a setting only a newer version knows is deleted here too', () async {
    const key = 'setting_of_a_newer_version';
    await a.sync();
    final at = tick();
    Future<String> publish({DateTime? deletedAt}) async {
      final blob = publishableDeletedBlob(
        SyncRecordBlob(
          kind: SyncRecordKind.setting,
          id: key,
          updatedAt: deletedAt ?? at,
          deletedAt: deletedAt,
          existenceAt: deletedAt ?? at,
          body: {'value': long.trimRight()},
        ),
      );
      final body = encodeSyncRecordBlobUtf8(blob);
      final newer = server.transportFor('device-newer');
      await newer.putBlob(sha256Hex(body), body);
      await newer.putManifest(
        'device-newer',
        encodeSyncManifestUtf8(
          SyncManifest(
            deviceId: 'device-newer',
            epoch: server.epoch,
            writtenAt: at,
            records: {
              SyncRecordKind.setting: {key: sha256Hex(body)},
            },
          ),
        ),
      );
      return sha256Hex(body);
    }

    String? published() =>
        server.manifestOf('device-a')!.records[SyncRecordKind.setting]?[key];

    final live = await publish();
    await a.sync();
    await a.sync();
    expect(published(), live);

    final deleted = await publish(deletedAt: tick());
    await a.sync();
    await a.sync();
    expect(published(), deleted);

    // A later change is still taken over the kept deletion.
    final again = await publish(deletedAt: tick());
    expect(again, isNot(deleted));
    await a.sync();
    await a.sync();
    expect(published(), again);
  });

  test(
    'a deleted record whose id is over a limit does not stop sync',
    () async {
      await a.sync();
      final id = 'x' * 300;
      await a.repositories.venues.upsert(
        Venue(id: id, name: 'Hall'),
        at: tick(),
      );
      await a.repositories.venues.delete(id, at: tick());
      await create(a, d2);
      final result = await a.sync();
      expect(result.status, SyncPassStatus.completed);
      final records = server.manifestOf('device-a')!.records;
      expect(records[SyncRecordKind.dance], contains(d2));
      expect(records[SyncRecordKind.venue], isNull);
    },
  );
}
