import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

import 'test_database.dart';

void main() {
  late CompendiumDatabase db;
  late VenueRepository repo;
  late ProgramRepository programs;

  setUp(() {
    db = openTestDatabase();
    repo = VenueRepository(db);
    programs = ProgramRepository(db);
  });

  tearDown(() => db.close());

  Program buildProgram({required String id, String? venueId}) => Program(
    id: id,
    title: 'Spring Contra',
    venueId: venueId,
    createdAt: DateTime.utc(2026),
    updatedAt: DateTime.utc(2026),
    slots: [ProgramSlot(id: '$id-s1', position: 0, text: 'Welcome')],
  );

  test('round-trips a fully-populated venue', () async {
    final v = Venue(
      id: 'v1',
      name: 'Guiding Star Grange',
      address1: '401 Chapman St',
      address2: 'Hall B',
      city: 'Greenfield',
      stateProv: 'MA',
      country: 'USA',
      postalCode: '01301',
      plus4: '1234',
      website: 'https://example.com',
      sponsor: 'Greenfield Dance',
      eventName: 'Second Saturday Contra',
      time: '8pm',
      genericSchedule: '2nd Saturdays',
      price: '\$10',
      notes: 'wooden floor',
      contact1Name: 'Pat',
      contact1Phone: '555-0001',
      contact1Email: 'pat@example.com',
      contact2Name: 'Sam',
      contact2Phone: '555-0002',
      contact2Email: 'sam@example.com',
    );
    await repo.upsert(v);
    expect(await repo.getById('v1'), v);
  });

  test('normalizes venue provenance text on write', () async {
    await repo.upsert(
      Venue(
        id: 'v1',
        name: 'Imported Hall',
        provenance: Provenance(
          source: ProvenanceSource.json,
          importedAt: DateTime.utc(2026),
          permission: 'cafe\u0301',
          license: 'line\u200B\nnext',
          sourceVersion: 'v1\u0301',
        ),
      ),
    );

    final loaded = await repo.getById('v1');
    expect(loaded!.provenance!.permission, 'café');
    expect(loaded.provenance!.license, 'line\nnext');
    expect(loaded.provenance!.sourceVersion, 'v1́');
  });

  test('optional fields default to null', () async {
    await repo.upsert(Venue(id: 'v1', name: 'Minimal Hall'));
    final read = await repo.getById('v1');
    expect(read!.address1, isNull);
    expect(read.city, isNull);
    expect(read.contact1Email, isNull);
    expect(read.contact2Phone, isNull);
    expect(read.genericSchedule, isNull);
  });

  test('upsert updates in place (same id)', () async {
    await repo.upsert(Venue(id: 'v1', name: 'Old Name'));
    await repo.upsert(Venue(id: 'v1', name: 'New Name', city: 'Amherst'));
    final all = await repo.listAll();
    expect(all, hasLength(1));
    expect(all.single.name, 'New Name');
    expect(all.single.city, 'Amherst');
  });

  test('listAll orders by name, case-insensitively', () async {
    await repo.upsert(Venue(id: 'v1', name: 'zephyr Hall'));
    await repo.upsert(Venue(id: 'v2', name: 'Apple Barn'));
    await repo.upsert(Venue(id: 'v3', name: 'Birch Grange'));
    expect((await repo.listAll()).map((v) => v.name), [
      'Apple Barn',
      'Birch Grange',
      'zephyr Hall',
    ]);
  });

  test('getById returns null for an unknown id', () async {
    expect(await repo.getById('nope'), isNull);
  });

  test('external provenance lookup excludes soft-deleted venues', () async {
    await repo.upsert(
      Venue(
        id: 'v1',
        name: 'Imported Hall',
        provenance: Provenance(
          source: ProvenanceSource.json,
          externalId: 'external-v1',
          importedAt: DateTime.utc(2026),
        ),
      ),
    );
    await repo.delete('v1');

    expect(await repo.externalIdToVenueId(ProvenanceSource.json), isEmpty);
  });

  test('delete removes an unreferenced venue', () async {
    await repo.upsert(Venue(id: 'v1', name: 'Solo Hall'));
    await repo.delete('v1');
    expect(await repo.getById('v1'), isNull);
  });

  test('delete throws while a program still references the venue', () async {
    await repo.upsert(Venue(id: 'v1', name: 'Linked Hall'));
    await programs.create(buildProgram(id: 'p1', venueId: 'v1'));

    await expectLater(repo.delete('v1'), throwsA(isA<StateError>()));
    expect(await repo.getById('v1'), isNotNull);
  });

  test('delete succeeds once the referencing program is unlinked', () async {
    await repo.upsert(Venue(id: 'v1', name: 'Linked Hall'));
    await programs.create(buildProgram(id: 'p1', venueId: 'v1'));

    final p = await programs.getById('p1');
    await programs.update(p!.copyWith(clearVenueId: true));

    await repo.delete('v1');
    expect(await repo.getById('v1'), isNull);
  });

  test('the delete guard counts every referencing program', () async {
    await repo.upsert(Venue(id: 'v1', name: 'Popular Hall'));
    await programs.create(buildProgram(id: 'p1', venueId: 'v1'));
    await programs.create(buildProgram(id: 'p2', venueId: 'v1'));

    await expectLater(
      repo.delete('v1'),
      throwsA(
        isA<StateError>().having(
          (e) => e.message,
          'message',
          contains('2 program(s)'),
        ),
      ),
    );
  });

  test('delete has no permanent option, so hardDelete is the only erasure', () {
    // `delete` counts live programs only, so a permanent delete through it
    // erased a venue a program in Recently deleted still named. `hardDelete`
    // applies the retention rule (sync-spec §3.1).
    expect(
      repo.delete,
      isNot(
        isA<Future<void> Function(String, {DateTime? at, bool permanent})>(),
      ),
    );
    expect(repo.delete, isA<Future<void> Function(String, {DateTime? at})>());
  });

  group('hardDelete', () {
    test('removes the named venues, ignoring unknown ids', () async {
      await repo.upsert(Venue(id: 'v1', name: 'Old Hall'));
      await repo.upsert(Venue(id: 'v2', name: 'Keep Hall'));

      await repo.hardDelete(['v1', 'does-not-exist']);

      expect(await repo.getById('v1'), isNull);
      expect(await repo.getById('v2'), isNotNull);
    });

    test('retains a published venue as a tombstone', () async {
      final stamp = DateTime.utc(2026, 1, 2);
      await repo.upsert(
        Venue(id: 'v1', name: 'Published Hall'),
        at: stamp,
      );
      await SyncLocalRepository(
        db,
      ).markPublished(kind: SyncRecordKind.venue, recordId: 'v1');

      await repo.hardDelete(['v1']);

      expect(await repo.getById('v1'), isNull);
      final row = await (db.select(
        db.venues,
      )..where((table) => table.id.equals('v1'))).getSingle();
      expect(row.deletedAt?.toUtc(), isNotNull);
      expect(row.name, 'Published Hall');
    });

    test('retains a venue a tombstoned program still names', () async {
      // `programs.venue_id` is not a foreign key, so nothing at the database
      // level rejects erasing a venue a surviving program still points at, and
      // the venue is user-visible data on that program — erasing it would
      // silently orphan the reference. The caller can no longer be assumed to
      // have removed every referencing program, because a published one is
      // tombstoned rather than erased.
      await repo.upsert(Venue(id: 'v1', name: 'Cited Hall'));
      await programs.create(buildProgram(id: 'p1', venueId: 'v1'));
      await programs.softDelete('p1', at: DateTime.utc(2026, 2));

      await repo.hardDelete(['v1']);

      expect(await repo.getById('v1'), isNotNull);
    });

    test(
      'retains a published venue a surviving program names, live not tombstoned',
      () async {
        // Retention under sync-spec §3.1 has to gate the *tombstone* as well as
        // the erase (issue #1357). Every venue read filters `deleted_at IS
        // NULL` and `ProgramRepository` refuses to link a tombstoned venue, so
        // a tombstone orphans the referencing program's `venueId` exactly as an
        // erasure would — the outcome this method exists to prevent. Before the
        // fix the published-row loop ran first and unconditionally, so this
        // venue was tombstoned despite being referenced.
        final stamp = DateTime.utc(2026, 1, 2);
        await repo.upsert(
          Venue(id: 'v1', name: 'Published Hall'),
          at: stamp,
        );
        await programs.create(buildProgram(id: 'p1', venueId: 'v1'));
        await SyncLocalRepository(
          db,
        ).markPublished(kind: SyncRecordKind.venue, recordId: 'v1');

        await repo.hardDelete(['v1']);

        expect(
          await repo.getById('v1'),
          isNotNull,
          reason: 'a referenced venue must stay visible to its program',
        );
        final row = await (db.select(
          db.venues,
        )..where((table) => table.id.equals('v1'))).getSingle();
        expect(
          row.deletedAt,
          isNull,
          reason: 'retention means untouched, not tombstoned',
        );
      },
    );

    test('an empty id list is a no-op', () async {
      await repo.upsert(Venue(id: 'v1', name: 'Solo Hall'));
      await repo.hardDelete(const []);
      expect(await repo.getById('v1'), isNotNull);
    });

    test('spans an id chunk boundary (#624)', () async {
      // More than one _idChunkSize (500) worth of venues, so the delete must
      // chunk its isIn() batch rather than exceeding SQLite's bound variable
      // limit in a single query.
      const total = 501;
      final ids = [
        for (var i = 0; i < total; i++) 'v${i.toString().padLeft(4, '0')}',
      ];
      for (final id in ids) {
        await repo.upsert(Venue(id: id, name: id));
      }

      await repo.hardDelete(ids);

      for (final id in ids) {
        expect(await repo.getById(id), isNull);
      }
    });
  });
}
