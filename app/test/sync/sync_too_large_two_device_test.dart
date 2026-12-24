import 'package:compendium_app/src/screens/settings/sync_notice_labels.dart';
import 'package:compendium_app/src/sync/sync_coordinator.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';

import '../support/in_memory_sync_server.dart';
import '../support/test_repositories.dart';

/// A record too large for the store, held back on one device while another
/// goes on using the version it has (sync-spec §6.9). Two real databases sync
/// through an in-memory store that refuses a blob over the cap.
void main() {
  // Two databases in one isolate is the point of these tests.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final productionKdfIterations = syncIdentityKdfIterations;
  setUpAll(() => syncIdentityKdfIterations = 1000);
  tearDownAll(() => syncIdentityKdfIterations = productionKdfIterations);

  const d1 = '00000000-0000-4000-8000-0000000000d1';
  const c1 = '00000000-0000-4000-8000-0000000000c1';
  const c2 = '00000000-0000-4000-8000-0000000000c2';
  final longText = 'n' * maxSyncRecordBlobBytes;

  late InMemorySyncServer server;
  late InMemorySyncDevice a;
  late InMemorySyncDevice b;
  // Each user write is stamped a minute after the last, from the real clock on,
  // so edits never tie and are always later than what sync itself stamps.
  late DateTime clock;
  DateTime tick() => clock = clock.add(const Duration(minutes: 1));

  InMemorySyncDevice device(String id) {
    final result = InMemorySyncDevice(
      server,
      deviceId: id,
      repositories: openTestRepositories(),
    );
    addTearDown(result.dispose);
    return result;
  }

  setUp(() {
    final now = DateTime.now().toUtc();
    clock = DateTime.utc(
      now.year,
      now.month,
      now.day,
      now.hour,
      now.minute,
      now.second,
    );
    server = InMemorySyncServer();
    a = device('device-a');
    b = device('device-b');
  });

  Future<void> create(InMemorySyncDevice on, {String notes = 'short'}) {
    final at = tick();
    return on.repositories.dances.create(
      Dance(
        id: d1,
        title: 'Dance one',
        callingNotes: notes,
        createdAt: at,
        updatedAt: at,
      ),
    );
  }

  Future<Dance?> read(InMemorySyncDevice on) =>
      on.repositories.dances.getById(d1);

  Future<void> edit(InMemorySyncDevice on, Dance Function(Dance) change) async {
    final dance = (await read(on))!;
    await on.repositories.dances.update(
      change(dance).copyWith(updatedAt: tick()),
      localUserEdit: true,
    );
  }

  List<String?> heldBack(SyncPassResult result) => [
    for (final report in result.reports)
      // Text this long is over its own limit as well, and that is reported.
      if (report.code == SyncReportCode.withheldOverLimitText) report.recordId,
  ];

  /// Both devices hold the short dance and have agreed on it.
  Future<void> agree() async {
    await create(a);
    await a.sync();
    await b.sync();
    await a.sync();
    expect((await read(b))?.callingNotes, 'short');
  }

  test('an edit on another device does not replace the long version', () async {
    await agree();
    await edit(a, (dance) => dance.copyWith(callingNotes: longText));
    expect(heldBack(await a.sync()), [d1]);

    await edit(b, (dance) => dance.copyWith(title: 'Renamed on B'));
    await b.sync();
    expect(heldBack(await a.sync()), [d1]);
    expect((await read(a))!.callingNotes, longText);

    // Shortened, it syncs again, and the later edit wins on both.
    await edit(a, (dance) => dance.copyWith(callingNotes: 'shorter'));
    expect(heldBack(await a.sync()), isEmpty);
    await b.sync();
    for (final on in [a, b]) {
      expect((await read(on))!.callingNotes, 'shorter');
      expect((await read(on))!.title, 'Dance one');
    }
  });

  test('a deleted one another device still shows is reported, and deleting it '
      'permanently syncs the deletion', () async {
    await create(a);
    await a.sync();
    await b.sync();
    // Before A has seen B's copy, so nothing here is agreed yet.
    await edit(a, (dance) => dance.copyWith(callingNotes: longText));
    await a.repositories.dances.softDelete(d1, at: tick());

    expect(heldBack(await a.sync()), [d1]);
    await b.sync();
    expect(await read(b), isNotNull);

    const record = (kind: SyncRecordKind.dance, recordId: d1);
    expect(
      await lookupSyncNoticeRecordName(a.repositories, record),
      isA<SyncNoticeRecordNotHere>(),
    );
    expect(
      await lookupSyncNoticeRecordName(
        a.repositories,
        record,
        includeDeleted: true,
      ),
      isA<SyncNoticeRecordNamed>().having((n) => n.name, 'name', 'Dance one'),
    );

    expect(
      await a.repositories.dances.permanentlyDelete(d1, now: tick()),
      PermanentDeletion.blanked,
    );
    expect(heldBack(await a.sync()), isEmpty);
    await b.sync();
    expect(await read(b), isNull);
  });

  test('deleted on another device, it is kept, and shortening it brings it '
      'back there', () async {
    await agree();
    await edit(a, (dance) => dance.copyWith(callingNotes: longText));
    await a.sync();
    await b.repositories.dances.softDelete(d1, at: tick());
    await b.sync();
    expect(heldBack(await a.sync()), [d1]);

    // An ordinary edit does not outrank a deletion; only the restamp does.
    await edit(a, (dance) => dance.copyWith(callingNotes: 'shorter'));
    for (final on in [a, b, a]) {
      await on.sync();
    }
    for (final on in [a, b]) {
      expect((await read(on))?.callingNotes, 'shorter', reason: on.deviceId);
    }
  });

  test('deleted on both devices, it is not reported', () async {
    await agree();
    await edit(a, (dance) => dance.copyWith(callingNotes: longText));
    await a.repositories.dances.softDelete(d1, at: tick());
    await b.repositories.dances.softDelete(d1, at: tick());
    await b.sync();
    expect(heldBack(await a.sync()), isEmpty);
  });

  test('a queued conflict choice about it is dropped', () async {
    await agree();
    // Two different edits at one stamp tie, which queues a choice.
    final at = tick();
    for (final (on, title) in [(a, 'From A'), (b, 'From B')]) {
      await on.repositories.dances.update(
        (await read(on))!.copyWith(title: title, updatedAt: at),
        localUserEdit: true,
      );
    }
    await b.sync();
    await a.sync();
    Future<int> queued() async =>
        (await a.repositories.syncLocal.listReviewQueue()).length;
    expect(await queued(), greaterThan(0));

    await edit(a, (dance) => dance.copyWith(callingNotes: longText));
    expect(heldBack(await a.sync()), [d1]);
    expect(await queued(), 0);
  });

  test('a deleted one no other device has is not reported', () async {
    await create(a, notes: longText);
    await a.repositories.dances.softDelete(d1, at: tick());
    await b.sync();

    expect(heldBack(await a.sync()), isEmpty);
  });

  test('one held back since this device attached stays deleted', () async {
    await agree();
    // A third device attaches with a longer copy, as from a restored backup, so
    // it has agreed on no version of the dance.
    final c = device('device-c');
    await create(c, notes: longText);
    expect(heldBack(await c.sync()), [d1]);
    expect((await read(c))!.callingNotes, longText);

    await c.repositories.dances.softDelete(d1, at: tick());
    expect(
      await c.repositories.dances.permanentlyDelete(d1, now: tick()),
      PermanentDeletion.blanked,
    );
    for (final on in [c, b, a, c]) {
      await on.sync();
    }
    for (final on in [a, b, c]) {
      expect(await read(on), isNull, reason: on.deviceId);
    }
  });

  test('a version agreed under a merged-away id is not its fallback', () async {
    Future<void> author(String id, String name, [String? notes]) async {
      // ignore: unused_result
      await a.repositories.choreographers.upsert(
        Choreographer(id: id, name: name, notes: notes),
        at: tick(),
        localUserEdit: true,
      );
    }

    await author(c2, 'Agreed Author');
    await a.sync();
    await b.sync();
    await a.sync();
    await author(c1, 'Long Author', longText);
    await a.repositories.references.merge(
      ReferenceKind.author,
      intoId: c1,
      otherIds: [c2],
      at: tick(),
    );
    expect(heldBack(await a.sync()), [c1]);

    expect(
      server.manifestOf('device-a')!.records[SyncRecordKind.choreographer] ??
          const {},
      isNot(contains(c1)),
    );
    expect((await b.sync()).reports, isEmpty);
  });
}
