import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:compendium_core/compendium_core.dart';
import 'package:drift/drift.dart' show Variable;
import 'package:test/test.dart';

import '../storage/test_database.dart';
import 'support/fake_adapter.dart';
import 'support/fmp_fixture_builder.dart';

String Function() sequentialIds() {
  var n = 0;
  return () => 'id-${++n}';
}

/// Builds a minimal but structurally real CC `.USR` byte image with two dances,
/// one set, and set items that reference dances by their CC `zk_Dance_ID` field
/// values (`4`, `7`) — plus a text-only break and an item pointing at a dance
/// id (`99`) that is not in the file. Mirrors the real CC schema
/// (record id ≠ `zk_*_ID`) so the importer's FK resolution is exercised
/// end-to-end.
Uint8List _ccUsrBytes({String? secondSetId}) {
  final secondSet = secondSetId == null
      ? const <MapEntry<int, Map<int, String>>>[]
      : [
          MapEntry(21, {
            1: secondSetId,
            2: '3/15/2020',
            3: 'Second Hall',
            4: 'The Other Band',
            5: 'Jane',
            6: 'second set',
          }),
        ];
  final secondSetItems = secondSetId == null
      ? const <MapEntry<int, Map<int, String>>>[]
      : [
          MapEntry(34, {1: secondSetId, 2: '201', 3: '4', 4: '1', 5: '8'}),
        ];
  return buildFmp12Fixture([
    FmpFixtureTable(
      index: 1,
      name: 'Dance',
      columnNames: ['zk_Dance_ID', 'Name', 'Author1'],
      rows: [
        MapEntry(10, {1: '4', 2: 'Simplicity Swing', 3: 'Becky Hill'}),
        MapEntry(11, {1: '7', 2: 'Petronella', 3: 'Trad'}),
      ],
    ),
    FmpFixtureTable(
      index: 2,
      name: 'Set',
      columnNames: ['zk_Set_ID', 'Date', 'Location', 'Band', 'Caller', 'Notes'],
      rows: [
        MapEntry(20, {
          1: '1',
          2: '3/14/2020',
          3: 'Grange Hall',
          4: 'The Band',
          5: 'Jane',
          6: 'a good night',
        }),
        ...secondSet,
      ],
    ),
    FmpFixtureTable(
      index: 3,
      name: 'SetItem',
      columnNames: [
        'zk_Set_ID',
        'zk_SetItem_ID',
        'zk_Dance_ID',
        'Order',
        'Time',
        'Break',
      ],
      rows: [
        MapEntry(30, {1: '1', 2: '101', 3: '4', 4: '1', 5: '8'}),
        MapEntry(31, {1: '1', 2: '102', 3: '7', 4: '2'}),
        MapEntry(32, {1: '1', 2: '103', 4: '3', 6: 'Waltz break'}),
        MapEntry(33, {1: '1', 2: '104', 3: '99', 4: '4'}),
        ...secondSetItems,
      ],
    ),
  ]);
}

/// Same base fixture as [_ccUsrBytes], plus a `Dance_Related` table carrying
/// [relatedRows] (each a `(zk_Dance1_ID, zk_Dance2_ID)` pair) — for issue #688
/// related-dance import tests.
Uint8List _ccUsrBytesWithRelated(
  List<(String, String)> relatedRows, {
  bool thirdDance = false,
}) => buildFmp12Fixture([
  FmpFixtureTable(
    index: 1,
    name: 'Dance',
    columnNames: ['zk_Dance_ID', 'Name', 'Author1'],
    rows: [
      MapEntry(10, {1: '4', 2: 'Simplicity Swing', 3: 'Becky Hill'}),
      MapEntry(11, {1: '7', 2: 'Petronella', 3: 'Trad'}),
      if (thirdDance) MapEntry(12, {1: '9', 2: 'Chorus Jig', 3: 'Trad'}),
    ],
  ),
  FmpFixtureTable(
    index: 2,
    name: 'Set',
    columnNames: ['zk_Set_ID', 'Date', 'Location', 'Band', 'Caller', 'Notes'],
    rows: [
      MapEntry(20, {
        1: '1',
        2: '3/14/2020',
        3: 'Grange Hall',
        4: 'The Band',
        5: 'Jane',
        6: 'a good night',
      }),
    ],
  ),
  FmpFixtureTable(
    index: 3,
    name: 'SetItem',
    columnNames: [
      'zk_Set_ID',
      'zk_SetItem_ID',
      'zk_Dance_ID',
      'Order',
      'Time',
      'Break',
    ],
    rows: [
      MapEntry(30, {1: '1', 2: '101', 3: '4', 4: '1', 5: '8'}),
      MapEntry(31, {1: '1', 2: '102', 3: '7', 4: '2'}),
    ],
  ),
  FmpFixtureTable(
    index: 4,
    name: 'Dance_Related',
    columnNames: [
      'zk_DanceRelatedID',
      'zk_Dance1_ID',
      'zk_Dance2_ID',
      'zk_DanceRelatedID_PairID',
    ],
    rows: [
      for (var i = 0; i < relatedRows.length; i++)
        MapEntry(900 + i, {
          1: '${i + 1}',
          2: relatedRows[i].$1,
          3: relatedRows[i].$2,
          4: '${i + 1}',
        }),
    ],
  ),
]);

void main() {
  late CompendiumDatabase db;
  late DanceRepository dances;
  late ChoreographerRepository choreographers;
  late ProgramRepository programs;
  late VenueRepository venues;
  late CustomFieldDefRepository customFieldDefs;
  late ImportPipeline pipeline;
  late CallersCompanionUsrImporter importer;
  late String Function() nextId;

  setUp(() {
    db = openTestDatabase();
    dances = DanceRepository(db, contraTaxonomy);
    choreographers = ChoreographerRepository(db);
    programs = ProgramRepository(db);
    venues = VenueRepository(db);
    customFieldDefs = CustomFieldDefRepository(db);
    pipeline = ImportPipeline(dances, choreographers);
    importer = CallersCompanionUsrImporter(
      pipeline,
      programs,
      venues,
      customFieldDefs,
      publishedSources: PublishedSourceRepository(db),
      difficultyLevels: DifficultyLevelRepository(db),
    );
    nextId = sequentialIds();
  });

  tearDown(() => db.close());

  final now = DateTime.utc(2026, 7, 15);

  Future<int> programExistenceStamp(String id) async {
    final rows = await db
        .customSelect(
          'SELECT existence_at AS v FROM programs WHERE id = ?',
          variables: [Variable.withString(id)],
        )
        .get();
    return rows.single.read<int>('v');
  }

  Future<Map<String, String>> danceIdByExternalId(ImportSession session) async {
    final map = <String, String>{};
    for (final id in session.insertedDanceIds) {
      final dance = await dances.getById(id);
      map[dance!.provenance!.externalId!] = id;
    }
    return map;
  }

  group('import (end-to-end from .USR bytes)', () {
    test('plans the file as English dances only when asked', () async {
      final asContra = await importer.plan(_ccUsrBytes());
      final asEnglish = await importer.plan(_ccUsrBytes(), englishDances: true);
      expect(asContra.records, isNotEmpty);
      expect(
        asContra.records.map((r) => r.draft.dance.form),
        everyElement(DanceForm.contra),
      );
      expect(asEnglish.records, hasLength(asContra.records.length));
      expect(
        asEnglish.records.map((r) => r.draft.dance.form),
        everyElement(DanceForm.ecd),
      );
    });

    test('decodes the file exactly once', () async {
      var reads = 0;
      final counting = CallersCompanionUsrImporter(
        pipeline,
        programs,
        venues,
        customFieldDefs,
        publishedSources: PublishedSourceRepository(db),
        difficultyLevels: DifficultyLevelRepository(db),
        adapter: CallersCompanionUsrAdapter(
          reader: (bytes, limits) async {
            reads++;
            return readCcUsrArchive(bytes, limits: limits);
          },
        ),
      );
      final result = await counting.import(
        _ccUsrBytes(),
        now: now,
        venueEntityMode: false,
        newId: nextId,
        newSlotId: sequentialIds(),
      );
      expect(reads, 1);
      // ...and the programs still came from that one read.
      expect(result.insertedProgramIds, isNotEmpty);
    });

    test(
      'an unreadable file fails once, with the error planning captured',
      () async {
        // `plan` turns a failed discovery into an error batch instead of
        // rethrowing. Decoding the bytes again to find out why would fail the same
        // way after a second full scan of a file that may be hundreds of MiB, so
        // `import` surfaces the error planning already has.
        var reads = 0;
        final counting = CallersCompanionUsrImporter(
          pipeline,
          programs,
          venues,
          customFieldDefs,
          publishedSources: PublishedSourceRepository(db),
          difficultyLevels: DifficultyLevelRepository(db),
          adapter: CallersCompanionUsrAdapter(
            reader: (bytes, limits) async {
              reads++;
              return readCcUsrArchive(bytes, limits: limits);
            },
          ),
        );
        await expectLater(
          counting.import(
            Uint8List.fromList(List<int>.filled(64, 0x41)),
            now: now,
            venueEntityMode: false,
            newId: nextId,
            newSlotId: sequentialIds(),
          ),
          throwsA(
            isA<ImportError>().having(
              (e) => e.stage,
              'stage',
              ImportStage.discover,
            ),
          ),
        );
        expect(reads, 1);
        expect(await dances.listAll(), isEmpty);
      },
    );

    test('a file over its limits fails once with the friendly error', () async {
      var reads = 0;
      final counting = CallersCompanionUsrImporter(
        pipeline,
        programs,
        venues,
        customFieldDefs,
        publishedSources: PublishedSourceRepository(db),
        difficultyLevels: DifficultyLevelRepository(db),
        adapter: CallersCompanionUsrAdapter(
          limits: const FmpReadLimits(maxTables: 1),
          reader: (bytes, limits) async {
            reads++;
            return readCcUsrArchive(bytes, limits: limits);
          },
        ),
      );
      await expectLater(
        counting.import(
          _ccUsrBytes(),
          now: now,
          venueEntityMode: false,
          newId: nextId,
          newSlotId: sequentialIds(),
        ),
        throwsA(
          isA<ImportError>().having(
            (e) => e.message,
            'message',
            'That file is too large to import.',
          ),
        ),
      );
      expect(reads, 1);
    });

    test('never decodes a file outside its adapter', () {
      // The count above sees only reads made through the adapter's reader, so
      // a direct `readCcUsrArchive(bytes)` in the importer would slip past it
      // (it is exactly how the file used to be decoded twice, and it would also
      // bypass an isolate-backed reader).
      final src = File(
        'lib/src/imports/callers_companion_usr_import.dart',
      ).readAsStringSync();
      final code = src
          .split('\n')
          .where((l) => !l.trimLeft().startsWith('//'))
          .join('\n');
      expect(code, isNot(contains('readCcUsrArchive(')));
      expect(code, isNot(contains('readFmp12(')));
    });

    test('commits dances and persists FK-mapped programs', () async {
      final result = await importer.import(
        _ccUsrBytes(),
        now: now,
        venueEntityMode: false,
        newId: nextId,
        newSlotId: sequentialIds(),
      );

      // Both dances committed via the real pipeline.
      expect(result.danceSession.committedCount, 2);
      expect(await dances.listAll(), hasLength(2));
      final byExternal = await danceIdByExternalId(result.danceSession);

      // Exactly one program, persisted (not just built).
      expect(result.programs, hasLength(1));
      final loaded = await programs.getById(result.programs.single.id);
      expect(loaded, isNotNull);
      expect(loaded!.title, '2020/03/14 - Grange Hall');
      expect(loaded.eventDate, DateTime.utc(2020, 3, 14));
      // The slot naming dance #99, which the file does not have, is left out:
      // it was deleted in Caller's Companion (#1976).
      expect(loaded.slots, hasLength(3));

      // Slots resolve to the *new* Compendium dance ids the commit minted.
      expect(loaded.slots[0].danceId, byExternal['4']);
      expect(loaded.slots[1].danceId, byExternal['7']);
      // Text-only break slot.
      expect(loaded.slots[2].danceId, isNull);
      expect(loaded.slots[2].text, 'Waltz break');
      expect(
        result.programIssues.map((i) => i.code),
        contains('cc_program_deleted_dance'),
      );
      expect(
        result.programIssues.map((i) => i.code),
        isNot(contains('cc_program_unresolved_dance')),
      );
    });

    test('a dance whose commit fails keeps its title and the marker '
        '(#1976)', () async {
      final failing = _FailingCreateDanceRepository(db, title: 'Petronella');
      final failingImporter = CallersCompanionUsrImporter(
        ImportPipeline(failing, choreographers),
        programs,
        venues,
        customFieldDefs,
        publishedSources: PublishedSourceRepository(db),
        difficultyLevels: DifficultyLevelRepository(db),
      );
      final result = await failingImporter.import(
        _ccUsrBytes(),
        now: now,
        venueEntityMode: false,
        newId: nextId,
        newSlotId: sequentialIds(),
      );

      expect(result.danceSession.committedCount, 1);
      final program = result.programs.single;
      expect(program.slots[1].danceId, isNull);
      expect(
        program.slots[1].text,
        "Petronella\n\nDance not imported (Caller's Companion dance #7)",
      );
      expect(
        result.programIssues.map((i) => i.code),
        contains('cc_program_unresolved_dance'),
      );
    });

    test('undo removes both the programs and the dances (symmetric)', () async {
      final result = await importer.import(
        _ccUsrBytes(),
        now: now,
        venueEntityMode: false,
        newId: nextId,
      );

      expect(await programs.listAll(), isNotEmpty);
      expect(await dances.listAll(), isNotEmpty);

      await importer.undo(result);

      expect(result.isUndone, isTrue);
      expect(
        await programs.listAll(includeDeleted: true),
        isEmpty,
        reason: 'imported programs are hard-deleted',
      );
      expect(
        await dances.listAll(includeDeleted: true),
        isEmpty,
        reason: 'imported dances are hard-deleted',
      );

      // Idempotent: a second undo is a no-op.
      await importer.undo(result);
      expect(await programs.listAll(includeDeleted: true), isEmpty);
    });
  });

  group('commit (progress)', () {
    test('forwards onProgress to the dance commit', () async {
      // The review screen's determinate "n / total" depends on this
      // forwarding: dropping `onProgress` here leaves the screen on its seed.
      final adapter = FakeSourceAdapter([
        {'id': '4', 'title': 'Simplicity Swing'},
        {'id': '7', 'title': 'Petronella'},
      ]);
      final planned = await pipeline.plan(adapter, const ImportRequest());
      final archive = CcUsrArchive(
        dances: const [],
        sets: const [],
        warnings: const [],
      );
      final events = <(int, int)>[];

      await importer.commit(
        planned,
        archive,
        now: now,
        venueEntityMode: false,
        newId: nextId,
        onProgress: (done, total) => events.add((done, total)),
      );

      // One report per record, then the closing (total, total).
      expect(events, [(1, 2), (2, 2), (2, 2)]);
    });
  });

  group('commit (FK map robustness)', () {
    test('a dance skipped mid-batch does not misalign the FK map', () async {
      // Three dances planned in order; the MIDDLE one (id '7') is skipped at
      // commit. A positional/index-aligned map would shift dance '13' into '7'
      // s slot and mis-resolve the program FKs — this asserts the map is keyed
      // by each committed record's own external id, so #1 and #3 stay correct.
      final adapter = FakeSourceAdapter([
        {'id': '4', 'title': 'Simplicity Swing'},
        {'id': '7', 'title': 'Petronella'},
        {'id': '13', 'title': 'Chorus Jig'},
      ]);
      final planned = await pipeline.plan(adapter, const ImportRequest());
      final committing = ImportBatchResult(
        records: [
          planned.records[0],
          ImportRecordPlan(
            draft: planned.records[1].draft,
            verdict: DedupeVerdict.ambiguous(const []),
          ),
          planned.records[2],
        ],
      );

      final archive = CcUsrArchive(
        dances: const [],
        sets: [
          CcSet(
            recordId: '1',
            location: 'Grange Hall',
            items: [
              CcSetItem(order: 1, danceRecordId: '4'),
              CcSetItem(order: 2, danceRecordId: '7'),
              CcSetItem(order: 3, danceRecordId: '13'),
            ],
          ),
        ],
        warnings: const [],
      );

      final result = await importer.commit(
        committing,
        archive,
        now: now,
        venueEntityMode: false,
        newId: nextId,
      );

      // Only '4' and '13' committed; '7' was skipped.
      expect(result.danceSession.committedCount, 2);
      final byExternal = await danceIdByExternalId(result.danceSession);
      expect(byExternal.keys, containsAll(['4', '13']));
      expect(byExternal.containsKey('7'), isFalse);

      final program = result.programs.single;
      // #1 and #3 resolve to the correct new ids; the skipped middle is its
      // title, with no marker (#1976).
      expect(program.slots[0].danceId, byExternal['4']);
      expect(program.slots[1].danceId, isNull);
      expect(program.slots[1].text, 'Petronella');
      expect(program.slots[2].danceId, byExternal['13']);
    });

    test('a row left out of the commit batch takes its title from the '
        'caller (#1976)', () async {
      // The review screen commits only the rows it acts on; the titles of the
      // rest arrive beside the batch.
      final adapter = FakeSourceAdapter([
        {'id': '4', 'title': 'Simplicity Swing'},
      ]);
      final planned = await pipeline.plan(adapter, const ImportRequest());
      final archive = CcUsrArchive(
        dances: const [],
        sets: [
          CcSet(
            recordId: '1',
            location: 'Grange Hall',
            items: [
              CcSetItem(order: 1, danceRecordId: '4'),
              CcSetItem(order: 2, danceRecordId: '7'),
              CcSetItem(order: 3, danceRecordId: '13'),
            ],
          ),
        ],
        warnings: const [],
      );

      final result = await importer.commit(
        planned,
        archive,
        now: now,
        venueEntityMode: false,
        newId: nextId,
        danceTitleByCcRowId: {'7': 'Petronella'},
      );

      final slots = result.programs.single.slots;
      expect(slots[1].text, 'Petronella');
      // No title for #13: the marker alone.
      expect(
        slots[2].text,
        "Dance not imported (Caller's Companion dance #13)",
      );
    });

    test('a dance skipped at commit is excluded from the map', () async {
      // Plan two dances through the real pipeline, then commit only the first —
      // the second is left ambiguous with no resolution, so it is skipped.
      final adapter = FakeSourceAdapter([
        {'id': '4', 'title': 'Simplicity Swing'},
        {'id': '7', 'title': 'Petronella'},
      ]);
      final planned = await pipeline.plan(adapter, const ImportRequest());
      final committing = ImportBatchResult(
        records: [
          planned.records[0],
          ImportRecordPlan(
            draft: planned.records[1].draft,
            verdict: DedupeVerdict.ambiguous(const []),
          ),
        ],
      );

      final archive = CcUsrArchive(
        dances: const [],
        sets: [
          CcSet(
            recordId: '1',
            location: 'Grange Hall',
            items: [
              CcSetItem(order: 1, danceRecordId: '4'),
              CcSetItem(order: 2, danceRecordId: '7'),
            ],
          ),
        ],
        warnings: const [],
      );

      final result = await importer.commit(
        committing,
        archive,
        now: now,
        venueEntityMode: false,
        newId: nextId,
      );

      // Only dance '4' was committed.
      expect(result.danceSession.committedCount, 1);
      final byExternal = await danceIdByExternalId(result.danceSession);
      expect(byExternal.keys, ['4']);

      final program = result.programs.single;
      // The committed dance resolves; the skipped one is its title, with no
      // marker and no warning (#1976).
      expect(program.slots[0].danceId, byExternal['4']);
      expect(program.slots[1].danceId, isNull);
      expect(program.slots[1].text, 'Petronella');
      expect(
        result.programIssues.map((i) => i.code),
        isNot(contains('cc_program_unresolved_dance')),
      );

      // Undo still reverts the one dance and the program.
      await importer.undo(result);
      expect(await programs.listAll(includeDeleted: true), isEmpty);
      expect(await dances.listAll(includeDeleted: true), isEmpty);
    });
  });

  group('commit (programs built on the worker it is given)', () {
    CallersCompanionUsrImporter withRunner(ImportWorkRunner runWork) =>
        CallersCompanionUsrImporter(
          pipeline,
          programs,
          venues,
          customFieldDefs,
          publishedSources: PublishedSourceRepository(db),
          difficultyLevels: DifficultyLevelRepository(db),
          runWork: runWork,
        );

    test('which can be another isolate', () async {
      // Thousands of sets take seconds to build, so the app builds them off
      // the UI isolate. What crosses to the worker must be sendable: the
      // importer's repositories hold a database and are not.
      var runs = 0;
      Future<T> onWorker<T>(T Function() work) {
        runs++;
        return Isolate.run(work);
      }

      final result = await withRunner(onWorker).import(
        _ccUsrBytes(),
        now: now,
        venueEntityMode: false,
        newId: uuidV4,
        newSlotId: uuidV4,
      );
      expect(runs, 1);
      final byExternal = await danceIdByExternalId(result.danceSession);
      final loaded = await programs.getById(result.programs.single.id);
      expect(loaded!.slots[0].danceId, byExternal['4']);
      expect(loaded.slots[1].danceId, byExternal['7']);
    });

    test('a worker that fails takes back the dances already written', () async {
      Future<T> failing<T>(T Function() work) async =>
          throw StateError('worker did not start');

      await expectLater(
        withRunner(failing).import(
          _ccUsrBytes(),
          now: now,
          venueEntityMode: false,
          newId: nextId,
        ),
        throwsA(isA<StateError>()),
      );
      expect(await dances.listAll(includeDeleted: true), isEmpty);
      expect(await programs.listAll(includeDeleted: true), isEmpty);
    });
  });

  group('commit (compensating rollback)', () {
    test(
      'a program-persist failure reverts the already-committed dances',
      () async {
        final failing = _FailingProgramRepository(db);
        final rollbackImporter = CallersCompanionUsrImporter(
          pipeline,
          failing,
          venues,
          customFieldDefs,
          publishedSources: PublishedSourceRepository(db),
          difficultyLevels: DifficultyLevelRepository(db),
        );

        await expectLater(
          rollbackImporter.import(
            _ccUsrBytes(),
            now: now,
            venueEntityMode: false,
            newId: nextId,
          ),
          throwsA(isA<StateError>()),
        );

        // The dances committed before the failure were rolled back, so the DB is
        // left clean (all-or-nothing).
        expect(await dances.listAll(includeDeleted: true), isEmpty);
        expect(await programs.listAll(includeDeleted: true), isEmpty);
      },
    );

    test(
      'a later program failure re-tombstones a program restored earlier',
      () async {
        final first = await importer.import(
          _ccUsrBytes(secondSetId: '2'),
          now: now,
          venueEntityMode: false,
          newId: nextId,
          newSlotId: sequentialIds(),
        );
        final restoredId = first.programs.first.id;
        await programs.softDelete(
          restoredId,
          at: now.add(const Duration(days: 1)),
        );
        final tombstone = await programExistenceStamp(restoredId);

        final failing = _FailingSecondProgramUpdateRepository(db);
        final rollbackImporter = CallersCompanionUsrImporter(
          pipeline,
          failing,
          venues,
          customFieldDefs,
          publishedSources: PublishedSourceRepository(db),
          difficultyLevels: DifficultyLevelRepository(db),
        );
        await expectLater(
          rollbackImporter.import(
            _ccUsrBytes(secondSetId: '2'),
            now: now.add(const Duration(days: 2)),
            venueEntityMode: false,
            newId: nextId,
            newSlotId: sequentialIds(),
          ),
          throwsA(isA<StateError>()),
        );

        final rolledBack = await programs.getById(
          restoredId,
          includeDeleted: true,
        );
        expect(rolledBack, isNotNull);
        expect(rolledBack!.deletedAt, isNotNull);
        expect(
          await programExistenceStamp(restoredId),
          greaterThan(tombstone),
          reason: 'compensating rollback must leave a later tombstone',
        );
      },
    );
  });

  group('program dedupe on re-import', () {
    test('re-importing the same .USR updates in place (no duplicate)', () async {
      final first = await importer.import(
        _ccUsrBytes(),
        now: now,
        venueEntityMode: false,
        newId: sequentialIds(),
        newSlotId: sequentialIds(),
      );
      expect(first.programs, hasLength(1));
      expect(first.insertedProgramCount, 1);
      expect(first.updatedProgramCount, 0);
      final firstId = first.programs.single.id;
      final stampBeforeReimport = await programExistenceStamp(firstId);

      // Re-import the identical archive with a *fresh* id minter — a naive
      // insert would mint a new program id and duplicate. Dedupe must reuse the
      // existing program keyed on (callersCompanion, zk_Set_ID).
      final second = await importer.import(
        _ccUsrBytes(),
        now: DateTime.utc(2026, 8, 1),
        venueEntityMode: false,
        newId: sequentialIds(),
        newSlotId: sequentialIds(),
      );

      expect(second.insertedProgramCount, 0);
      expect(second.updatedProgramCount, 1);
      expect(second.programs.single.id, firstId, reason: 'same program reused');
      expect(
        await programExistenceStamp(firstId),
        stampBeforeReimport,
        reason: 'a live re-import is a content update, not an existence change',
      );

      // Exactly one program in the DB, still carrying its provenance.
      final all = await programs.listAll();
      expect(all, hasLength(1));
      expect(all.single.id, firstId);
      expect(all.single.provenance!.externalId, '1');
      expect(all.single.provenance!.source, ProvenanceSource.callersCompanion);
      // Dances also deduped via the pipeline: still just the two.
      expect(await dances.listAll(), hasLength(2));
    });

    // INTAKE-1: the review defaults a re-import row to Skip (#446) and leaves
    // it out of the commit batch, then passes its verdict's target in
    // `existingDanceIdByExternalId`. The program's slot must keep linking to
    // that dance, not become a "Dance not imported" placeholder.
    group('a dance left out of the commit', () {
      Future<CcUsrImportResult> reimportSkippingFirst(
        Uint8List bytes, {
        ImportBatchResult? planned,
      }) async {
        final batch = planned ?? await importer.plan(bytes);
        expect(batch.records.map((r) => r.verdict.kind), [
          DedupeKind.reimport,
          DedupeKind.reimport,
        ]);
        final result = await importer.commit(
          // Row 0 (CC dance 4) skipped, as the review's default leaves it.
          ImportBatchResult(records: [batch.records[1]]),
          readCcUsrArchive(bytes),
          now: DateTime.utc(2026, 8, 1),
          venueEntityMode: false,
          newId: sequentialIds(),
          newSlotId: sequentialIds(),
          existingDanceIdByExternalId: {
            for (final r in batch.records)
              r.draft.raw.externalId!: r.verdict.targetDanceId!,
          },
        );
        return result;
      }

      test('still links its program slot to the existing dance, and is not '
          'written', () async {
        final first = await importer.import(
          _ccUsrBytes(),
          now: now,
          venueEntityMode: false,
          newId: sequentialIds(),
          newSlotId: sequentialIds(),
        );
        final slotDanceIds = first.programs.single.slots
            .map((s) => s.danceId)
            .toList();
        final swingId = slotDanceIds[0]!;
        final swing = await dances.getById(swingId);
        await dances.update(swing!.copyWith(title: 'My Simplicity Swing'));

        final second = await reimportSkippingFirst(_ccUsrBytes());

        final program = (await programs.getById(first.programs.single.id))!;
        expect(
          program.slots.map((s) => s.danceId).toList(),
          slotDanceIds,
          reason: 'the skipped dance keeps its slot link',
        );
        expect(
          program.slots[0].text,
          isNull,
          reason: 'no "Dance not imported" placeholder for a dance we have',
        );
        // The dance not in the file (#99) is left out, and nothing is a
        // "not imported" note (#1976).
        expect(
          second.programIssues.map((i) => i.code),
          isNot(contains('cc_program_unresolved_dance')),
        );
        expect(
          second.programIssues.map((i) => i.code),
          contains('cc_program_deleted_dance'),
        );
        expect(
          (await dances.getById(swingId))!.title,
          'My Simplicity Swing',
          reason: 'Skip still means "keep the local dance as it is"',
        );
        expect(second.danceSession.updatedDancePriorStates, hasLength(1));
      });

      test('a dance deleted since planning keeps the placeholder', () async {
        final first = await importer.import(
          _ccUsrBytes(),
          now: now,
          venueEntityMode: false,
          newId: sequentialIds(),
          newSlotId: sequentialIds(),
        );
        final swingId = first.programs.single.slots[0].danceId!;
        final batch = await importer.plan(_ccUsrBytes());
        await dances.softDelete(swingId, at: now);

        final second = await reimportSkippingFirst(
          _ccUsrBytes(),
          planned: batch,
        );

        final slot = second.programs.single.slots[0];
        expect(slot.danceId, isNull);
        expect(slot.text, contains(kUnresolvedDanceMarkerPrefix));
      });

      test('gets no related-dance link: it was not written, and undo could '
          'not revert one', () async {
        final bytes = _ccUsrBytesWithRelated([('4', '7')]);
        await importer.import(
          bytes,
          now: now,
          venueEntityMode: false,
          newId: sequentialIds(),
          newSlotId: sequentialIds(),
        );
        final batch = await importer.plan(bytes);
        final swingId = batch.records[0].verdict.targetDanceId!;
        // Clear the link the first import added, as a user might.
        final swing = await dances.getById(swingId);
        await dances.update(swing!.copyWith(links: const []));

        final second = await reimportSkippingFirst(bytes);

        expect((await dances.getById(swingId))!.links, isEmpty);
        await importer.undo(second);
        expect((await dances.getById(swingId))!.links, isEmpty);
      });
    });

    test('re-importing a deleted program restores existence ordering and undo '
        're-tombstones it', () async {
      final first = await importer.import(
        _ccUsrBytes(),
        now: now,
        venueEntityMode: false,
        newId: nextId,
        newSlotId: sequentialIds(),
      );
      final programId = first.programs.single.id;
      await programs.softDelete(
        programId,
        at: now.add(const Duration(days: 1)),
      );
      final tombstone = await programExistenceStamp(programId);

      final importedAt = now.add(const Duration(days: 2));
      final second = await importer.import(
        _ccUsrBytes(),
        now: importedAt,
        venueEntityMode: false,
        newId: nextId,
        newSlotId: sequentialIds(),
      );

      expect(second.restoredProgramIds, [programId]);
      final revived = await programs.getById(programId);
      expect(revived, isNotNull);
      expect(revived!.id, programId);
      final revivedStamp = await programExistenceStamp(programId);
      expect(revivedStamp, greaterThan(tombstone));

      final undoAt = importedAt.add(const Duration(days: 90));
      await importer.undo(second, now: () => undoAt);
      final undone = await programs.getById(programId, includeDeleted: true);
      expect(undone, isNotNull);
      expect(undone!.deletedAt, isNotNull);
      expect(
        await programExistenceStamp(programId),
        greaterThan(revivedStamp),
        reason: 'undo must create a later causal tombstone',
      );
      expect(
        undone.updatedAt,
        undoAt,
        reason: 'undo must not move updatedAt back to the import timestamp',
      );
      expect(
        await programs.purgeDeleted(now: undoAt),
        0,
        reason:
            'a delayed undo must not make the program immediately purgeable',
      );
    });

    test(
      'duplicate set ids restore the original prior program only once',
      () async {
        final first = await importer.import(
          _ccUsrBytes(),
          now: now,
          venueEntityMode: false,
          newId: nextId,
          newSlotId: sequentialIds(),
        );
        final programId = first.programs.single.id;
        await programs.softDelete(
          programId,
          at: now.add(const Duration(days: 1)),
        );

        final second = await importer.import(
          _ccUsrBytes(secondSetId: '1'),
          now: now.add(const Duration(days: 2)),
          venueEntityMode: false,
          newId: nextId,
          newSlotId: sequentialIds(),
        );

        await importer.undo(
          second,
          now: () => now.add(const Duration(days: 90)),
        );
        final undone = await programs.getById(programId, includeDeleted: true);
        expect(undone, isNotNull);
        expect(undone!.deletedAt, isNotNull);
        expect(undone.notes, 'a good night');
      },
    );

    test(
      're-import preserves a venueId linked after the first import',
      () async {
        final first = await importer.import(
          _ccUsrBytes(),
          now: now,
          venueEntityMode: false,
          newId: sequentialIds(),
          newSlotId: sequentialIds(),
        );
        final programId = first.programs.single.id;

        // Simulate a user linking the imported program to a venue entity (the
        // work PR B wires into the UI). `.USR` data can never supply this id.
        await venues.upsert(Venue(id: 'v1', name: 'Guiding Star Grange'));
        final imported = await programs.getById(programId);
        await programs.update(imported!.copyWith(venueId: 'v1'));

        // Re-import the identical archive: the provenance-matched rebuild must
        // carry the app-local venueId forward rather than overwriting it with
        // null (a silent link loss).
        final second = await importer.import(
          _ccUsrBytes(),
          now: DateTime.utc(2026, 8, 1),
          venueEntityMode: false,
          newId: sequentialIds(),
          newSlotId: sequentialIds(),
        );
        expect(second.updatedProgramCount, 1);

        final reloaded = await programs.getById(programId);
        expect(reloaded!.venueId, 'v1', reason: 'venueId survives re-import');
      },
    );

    test('re-import keeps a program the caller archived archived', () async {
      final first = await importer.import(
        _ccUsrBytes(),
        now: now,
        venueEntityMode: false,
        newId: sequentialIds(),
        newSlotId: sequentialIds(),
      );
      final programId = first.programs.single.id;
      final archivedAt = DateTime.utc(2026, 7, 15);
      expect(await programs.archive(programId, at: archivedAt), isTrue);

      // `.USR` data cannot express an archived program, so the rebuild must
      // carry it forward rather than bring the program back into the list.
      final second = await importer.import(
        _ccUsrBytes(),
        now: DateTime.utc(2026, 8, 1),
        venueEntityMode: false,
        newId: sequentialIds(),
        newSlotId: sequentialIds(),
      );
      expect(second.updatedProgramCount, 1);
      expect((await programs.getById(programId))!.archivedAt, archivedAt);
    });

    test('re-import keeps the times the caller added (#2350)', () async {
      final first = await importer.import(
        _ccUsrBytes(),
        now: now,
        venueEntityMode: false,
        newId: sequentialIds(),
        newSlotId: sequentialIds(),
      );
      final programId = first.programs.single.id;
      final imported = (await programs.getById(programId))!;
      await programs.update(
        imported.copyWith(
          startMinute: 1170,
          endMinute: 1350,
          lessonMinute: 1140,
          arrivalMinute: 1110,
        ),
      );

      // A `.USR` file has no times, so the rebuild must carry them forward.
      final second = await importer.import(
        _ccUsrBytes(),
        now: DateTime.utc(2026, 8, 1),
        venueEntityMode: false,
        newId: sequentialIds(),
        newSlotId: sequentialIds(),
      );
      expect(second.updatedProgramCount, 1);
      final reloaded = (await programs.getById(programId))!;
      expect(reloaded.startMinute, 1170);
      expect(reloaded.endMinute, 1350);
      expect(reloaded.lessonMinute, 1140);
      expect(reloaded.arrivalMinute, 1110);
    });

    // A re-import rewrites only the columns in `rewritten`: what a `.USR` file
    // says, and the status, which goes back to Draft because a set has none.
    // It must keep every other column of the matched program as the caller
    // left it.
    // The census is the table's own column list, so a column added to
    // `programs` fails this test until it is sorted into one of the two sets.
    test('re-import keeps every column a .USR file does not write, and '
        'rewrites the ones it does', () async {
      const rewritten = {
        'title',
        'event_date',
        'venue',
        'band',
        'caller',
        'dancer_level',
        'notes',
        'status',
        'hide_alternates',
        'updated_at',
      };
      const kept = {
        'id',
        'created_at',
        'deleted_at',
        'existence_at',
        'venue_id',
        'archived_at',
        'dialect_name',
        'pay_minor_units',
        'pay_currency',
        'start_minute',
        'end_minute',
        'lesson_minute',
        'arrival_minute',
        'calendar_event_key',
        'calendar_event_fingerprint',
        'calendar_written_at',
        'calendar_flag',
        'calendar_feed_digest',
        'event_rule_ids',
      };
      expect(
        {for (final c in db.programs.$columns) c.$name},
        {...rewritten, ...kept},
        reason: 'sort a new programs column into rewritten or kept',
      );

      Future<Map<String, Object?>> row(String id) async =>
          (await db
                  .customSelect(
                    'SELECT * FROM programs WHERE id = ?',
                    variables: [Variable.withString(id)],
                  )
                  .getSingle())
              .data;

      final first = await importer.import(
        _ccUsrBytes(),
        now: now,
        venueEntityMode: false,
        newId: sequentialIds(),
        newSlotId: sequentialIds(),
      );
      final programId = first.programs.single.id;
      final fromFirstImport = await row(programId);
      await venues.upsert(Venue(id: 'venue-kept', name: 'The Grange'));
      final imported = (await programs.getById(programId))!;
      await programs.update(
        imported.copyWith(
          // The caller's edits to what the file says, which it rewrites.
          title: 'Renamed here',
          eventDate: DateTime.utc(2027, 1, 2),
          venue: 'Typed here',
          band: 'Band here',
          caller: 'Caller here',
          dancerLevel: 'Level here',
          notes: 'Notes here',
          status: imported.status == ProgramStatus.performed
              ? ProgramStatus.draft
              : ProgramStatus.performed,
          hideAlternates: !imported.hideAlternates,
          updatedAt: DateTime.utc(2026, 7, 21),
          // What the file cannot say, which it keeps.
          venueId: 'venue-kept',
          archivedAt: DateTime.utc(2026, 7, 20),
          dialectName: 'Larks & Robins',
          payMinorUnits: 25000,
          payCurrency: 'USD',
          startMinute: 1170,
          endMinute: 1350,
          lessonMinute: 1140,
          arrivalMinute: 1110,
          calendarEventKey: 'cal-key-1',
          calendarEventFingerprint: 'cal-fingerprint-1',
          calendarWrittenAt: DateTime.utc(2026, 7, 16),
          calendarFlag: calendarFlagCancelled,
          calendarFeedDigest: 'cal-feed-digest-1',
          eventRuleIds: const ['rule-1', 'rule-2'],
        ),
      );
      final before = await row(programId);
      // Every kept column but the tombstone holds a value, so the comparison
      // below cannot pass by comparing a default with a default.
      for (final column in kept.difference({'deleted_at'})) {
        expect(before[column], isNotNull, reason: column);
      }
      expect(before['event_rule_ids'], isNot('[]'));
      // Every column the file writes was edited, so the second loop below
      // cannot pass by finding the caller's value still in place.
      for (final column in rewritten) {
        expect(before[column], isNot(fromFirstImport[column]), reason: column);
      }

      final second = await importer.import(
        _ccUsrBytes(),
        now: DateTime.utc(2026, 8, 1),
        venueEntityMode: false,
        newId: sequentialIds(),
        newSlotId: sequentialIds(),
      );
      expect(second.updatedProgramCount, 1);
      final after = await row(programId);
      for (final column in kept) {
        expect(after[column], before[column], reason: column);
      }
      for (final column in rewritten.difference({'updated_at'})) {
        expect(after[column], fromFirstImport[column], reason: column);
      }
      expect(
        after['updated_at'],
        isNot(before['updated_at']),
        reason: 'the rewrite is stamped',
      );
    });

    group('a prior venue link that no row backs', () {
      // The repository's save guard refuses a dead id, so the column is
      // rewritten directly: the state #2076 leaves on a restore.
      Future<String> importThenLink(String venueId) async {
        final first = await importer.import(
          _ccUsrBytes(),
          now: now,
          venueEntityMode: false,
          newId: sequentialIds(),
          newSlotId: sequentialIds(),
        );
        final programId = first.programs.single.id;
        await db.customStatement(
          'UPDATE programs SET venue_id = ? WHERE id = ?',
          [venueId, programId],
        );
        return programId;
      }

      test(
        'is dropped, and the location resolved afresh, in venue mode',
        () async {
          final programId = await importThenLink('gone');

          final second = await importer.import(
            _ccUsrBytes(),
            now: DateTime.utc(2026, 8, 1),
            venueEntityMode: true,
            newId: sequentialIds(),
            newSlotId: sequentialIds(),
          );

          final reloaded = await programs.getById(programId);
          expect(second.insertedVenueIds, hasLength(1));
          expect(reloaded!.venueId, second.insertedVenueIds.single);
          expect(await venues.getById(reloaded.venueId!), isNotNull);
        },
      );

      test('is kept with venue mode off: no venue resolved to replace it (a '
          'peer\'s venue may not have arrived)', () async {
        final programId = await importThenLink('gone');

        await importer.import(
          _ccUsrBytes(),
          now: DateTime.utc(2026, 8, 1),
          venueEntityMode: false,
          newId: sequentialIds(),
          newSlotId: sequentialIds(),
        );

        expect((await programs.getById(programId))!.venueId, 'gone');
      });

      test('is kept when the venue is only soft-deleted (#2076)', () async {
        await venues.upsert(Venue(id: 'v1', name: 'Guiding Star Grange'));
        await venues.delete('v1');
        final programId = await importThenLink('v1');

        final second = await importer.import(
          _ccUsrBytes(),
          now: DateTime.utc(2026, 8, 1),
          venueEntityMode: true,
          newId: sequentialIds(),
          newSlotId: sequentialIds(),
        );

        expect(second.insertedVenueIds, isEmpty);
        expect((await programs.getById(programId))!.venueId, 'v1');
      });
    });

    test('undo after a re-import restores the prior program state', () async {
      await importer.import(
        _ccUsrBytes(),
        now: now,
        venueEntityMode: false,
        newId: sequentialIds(),
        newSlotId: sequentialIds(),
      );
      final before = (await programs.listAll()).single;

      final second = await importer.import(
        _ccUsrBytes(),
        now: DateTime.utc(2026, 8, 1),
        venueEntityMode: false,
        newId: sequentialIds(),
        newSlotId: sequentialIds(),
      );
      expect(second.updatedProgramCount, 1);

      await importer.undo(second);
      expect(second.isUndone, isTrue);

      // The program is restored (not deleted) to its pre-re-import state.
      final restored = await programs.getById(before.id);
      expect(restored, isNotNull);
      expect(restored!.id, before.id);
      expect(restored.title, before.title);
      expect(restored.updatedAt, before.updatedAt);
      expect(restored.createdAt, before.createdAt);
      expect(restored.slots.length, before.slots.length);
      // Dances the re-import updated are rolled back too; still the two.
      expect(await dances.listAll(), hasLength(2));
    });

    test('a null-provenance user program is never matched', () async {
      // A user-created program with no provenance must never be overwritten by
      // a CC import, even if it shares a title/venue.
      await programs.create(
        Program(
          id: 'user-prog',
          title: 'Grange Hall',
          createdAt: DateTime.utc(2025),
          updatedAt: DateTime.utc(2025),
        ),
      );

      final result = await importer.import(
        _ccUsrBytes(),
        now: now,
        venueEntityMode: false,
        newId: sequentialIds(),
        newSlotId: sequentialIds(),
      );

      // The CC program was inserted fresh; the user program is untouched.
      expect(result.insertedProgramCount, 1);
      expect(result.updatedProgramCount, 0);
      expect(await programs.listAll(), hasLength(2));
      final user = await programs.getById('user-prog');
      expect(user!.provenance, isNull);
      expect(user.updatedAt, DateTime.utc(2025));
    });
  });

  group('venue-entity linking (issue #687)', () {
    test('toggle off: no venue reads/writes, venueId stays null (today\'s '
        'behavior exactly)', () async {
      final result = await importer.import(
        _ccUsrBytes(),
        now: now,
        venueEntityMode: false,
        newId: sequentialIds(),
        newSlotId: sequentialIds(),
      );

      expect(result.insertedVenueIds, isEmpty);
      expect(result.insertedVenueCount, 0);
      final program = result.programs.single;
      expect(program.venueId, isNull);
      expect(program.venue, 'Grange Hall', reason: 'text venue unchanged');
      expect(await venues.listAll(), isEmpty, reason: 'no venue touched');
    });

    test(
      'mode on, no existing venues: mints a fresh venue and links it',
      () async {
        final result = await importer.import(
          _ccUsrBytes(),
          now: now,
          venueEntityMode: true,
          newId: sequentialIds(),
          newSlotId: sequentialIds(),
        );

        expect(result.insertedVenueIds, hasLength(1));
        expect(result.insertedVenueCount, 1);
        final program = result.programs.single;
        expect(program.venueId, result.insertedVenueIds.single);
        expect(program.venue, 'Grange Hall', reason: 'text kept as fallback');

        final minted = await venues.getById(result.insertedVenueIds.single);
        expect(minted!.name, 'Grange Hall');
      },
    );

    test('the ordinary bare-location .USR case never reads the venue '
        'repository (lazy fingerprint index: a name-only candidate is always '
        'weak-key, so the fingerprint index is never built/seeded)', () async {
      final countingVenues = _CountingVenueRepository(db);
      final spiedImporter = CallersCompanionUsrImporter(
        pipeline,
        programs,
        countingVenues,
        customFieldDefs,
        publishedSources: PublishedSourceRepository(db),
        difficultyLevels: DifficultyLevelRepository(db),
      );

      final result = await spiedImporter.import(
        _ccUsrBytes(),
        now: now,
        venueEntityMode: true,
        newId: sequentialIds(),
        newSlotId: sequentialIds(),
      );

      // A venue is still minted (the mint path itself only ever writes),
      // but resolving it must never have paid a listAll() read.
      expect(result.insertedVenueIds, hasLength(1));
      expect(
        countingVenues.listAllCallCount,
        0,
        reason:
            'a bare-name candidate is always weak-key; the fingerprint '
            'index must never be built/seeded for it',
      );
    });

    test('two sets sharing the same location within one import collapse to '
        'one minted venue', () async {
      final archive = CcUsrArchive(
        dances: const [],
        sets: [
          CcSet(
            recordId: '1',
            location: 'Grange Hall',
            items: [CcSetItem(order: 1, danceRecordId: '4')],
          ),
          CcSet(
            recordId: '2',
            location: '  GRANGE   Hall ',
            items: [CcSetItem(order: 1, danceRecordId: '7')],
          ),
        ],
        warnings: const [],
      );
      final adapter = FakeSourceAdapter([
        {'id': '4', 'title': 'Simplicity Swing'},
        {'id': '7', 'title': 'Petronella'},
      ]);
      final planned = await pipeline.plan(adapter, const ImportRequest());
      final result = await importer.commit(
        planned,
        archive,
        now: now,
        venueEntityMode: true,
        newId: sequentialIds(),
      );

      expect(
        result.insertedVenueIds,
        hasLength(1),
        reason: 'same normalized location text collapses to one venue',
      );
      expect(result.programs, hasLength(2));
      final ids = result.programs.map((p) => p.venueId).toSet();
      expect(ids, {result.insertedVenueIds.single});
    });

    test('a unique fingerprint match links to the existing venue instead of '
        'minting (exercises the shared VenueFingerprintIndex branch — a bare '
        '.USR location alone can never produce a strong key, so this seeds a '
        'venue descriptive enough to match, matching the generic branch rather '
        'than a naturally-arising .USR scenario)', () async {
      // Seed an existing venue whose fingerprint (name + city) a location-
      // only candidate can't itself produce — this test exercises the
      // matchFor->link branch generically, wiring it in via a pre-seeded
      // index entry that shares venueFingerprint's normalized name.
      await venues.upsert(
        Venue(id: 'existing-venue', name: 'Grange Hall', city: 'Anytown'),
      );

      final result = await importer.import(
        _ccUsrBytes(),
        now: now,
        venueEntityMode: true,
        newId: sequentialIds(),
        newSlotId: sequentialIds(),
      );

      // A bare-text candidate has a null fingerprint (no city/address), so
      // matchFor can't fire from `.USR` data alone here; this asserts the
      // realistic .USR outcome (fresh mint, existing venue left alone) —
      // the matchFor->link branch itself is covered at the
      // VenueFingerprintIndex level in venue_dedupe_test.dart.
      expect(result.insertedVenueIds, hasLength(1));
      expect(await venues.listAll(), hasLength(2));
      final existing = await venues.getById('existing-venue');
      expect(existing!.name, 'Grange Hall');
    });

    test('two existing venues sharing a fingerprint (poisoned/ambiguous) are '
        'never guessed onto — a fresh venue is minted instead. The ambiguous- '
        'match branch itself (matchFor returning null + isAmbiguous true) is '
        'exercised generically in venue_dedupe_test.dart, since a bare .USR '
        'location can never itself produce a fingerprint strong enough to '
        'reach that branch (no city/address1); this test only asserts the '
        'realistic .USR-side consequence: neither existing venue is touched '
        'or overwritten', () async {
      // Two distinct venues that share a fingerprint (poisoning it) can
      // only arise from directly-seeded storage, not from `.USR` text
      // alone — construct that state at the repository level.
      await venues.upsert(Venue(id: 'a', name: 'Grange Hall', city: 'Anytown'));
      await venues.upsert(Venue(id: 'b', name: 'Grange Hall', city: 'Anytown'));

      final result = await importer.import(
        _ccUsrBytes(),
        now: now,
        venueEntityMode: true,
        newId: sequentialIds(),
        newSlotId: sequentialIds(),
      );

      // Bare `.USR` text alone can't reach the poisoned fingerprint (no
      // city/address on the candidate), so this asserts the realistic
      // .USR outcome: a third, fresh venue is minted, and neither existing
      // (poisoned) venue is touched.
      expect(result.insertedVenueIds, hasLength(1));
      expect(
        result.insertedVenueIds.single,
        isNot(anyOf('a', 'b')),
        reason: 'never guesses between the two poisoned candidates',
      );
      expect(await venues.listAll(), hasLength(3));
      expect((await venues.getById('a'))!.name, 'Grange Hall');
      expect((await venues.getById('b'))!.name, 'Grange Hall');
    });

    test('re-import of an already-linked program mints zero new venues and '
        'preserves the priorVenueId', () async {
      final first = await importer.import(
        _ccUsrBytes(),
        now: now,
        venueEntityMode: true,
        newId: sequentialIds(),
        newSlotId: sequentialIds(),
      );
      expect(first.insertedVenueIds, hasLength(1));
      final programId = first.programs.single.id;
      final linkedVenueId = first.insertedVenueIds.single;

      // Re-import the identical archive with venue-entity mode still on: the
      // program already carries a venueId, so resolution must be skipped
      // entirely for it rather than minting an orphan venue nobody links to.
      final second = await importer.import(
        _ccUsrBytes(),
        now: DateTime.utc(2026, 8, 1),
        venueEntityMode: true,
        newId: sequentialIds(),
        newSlotId: sequentialIds(),
      );

      expect(second.updatedProgramCount, 1);
      expect(
        second.insertedVenueIds,
        isEmpty,
        reason: 'no orphan venue minted on re-import',
      );
      expect(await venues.listAll(), hasLength(1));

      final reloaded = await programs.getById(programId);
      expect(reloaded!.venueId, linkedVenueId);
    });

    test('undo removes the venues minted by that import', () async {
      final result = await importer.import(
        _ccUsrBytes(),
        now: now,
        venueEntityMode: true,
        newId: sequentialIds(),
        newSlotId: sequentialIds(),
      );
      expect(result.insertedVenueIds, hasLength(1));

      await importer.undo(result);

      expect(await venues.listAll(), isEmpty);
      expect(await venues.getById(result.insertedVenueIds.single), isNull);
    });

    test('undo leaves a minted venue in place when a surviving program still '
        'links to it', () async {
      final result = await importer.import(
        _ccUsrBytes(),
        now: now,
        venueEntityMode: true,
        newId: sequentialIds(),
        newSlotId: sequentialIds(),
      );
      final mintedVenueId = result.insertedVenueIds.single;

      // A second, independently-created program also links to the same
      // minted venue (simulating another import/user action deduping onto
      // it after the fact).
      await programs.create(
        Program(
          id: 'other-prog',
          title: 'Other Dance',
          venueId: mintedVenueId,
          createdAt: now,
          updatedAt: now,
        ),
      );

      await importer.undo(result);

      // The venue survives because 'other-prog' still references it; the
      // imported program itself is gone.
      expect(await venues.getById(mintedVenueId), isNotNull);
      expect(await programs.getById(result.programs.single.id), isNull);
    });

    test('undo leaves a minted venue in place when only a TOMBSTONED program '
        'links to it (#1357)', () async {
      // `programs.venue_id` is not a foreign key, so a soft-deleted program
      // keeps it and can be restored later. Undo used to call
      // `VenueRepository.delete(permanent: true)`, whose guard #1328 narrowed
      // to live programs, so the tombstoned program did not hold the venue
      // back and it was erased — the restored program would then name a venue
      // row that no longer exists. Undo now calls `hardDelete`, which retains
      // a venue any surviving program row names (sync-spec §3.1).
      final result = await importer.import(
        _ccUsrBytes(),
        now: now,
        venueEntityMode: true,
        newId: sequentialIds(),
        newSlotId: sequentialIds(),
      );
      final mintedVenueId = result.insertedVenueIds.single;

      await programs.create(
        Program(
          id: 'other-prog',
          title: 'Other Dance',
          venueId: mintedVenueId,
          createdAt: now,
          updatedAt: now,
        ),
      );
      await programs.softDelete(
        'other-prog',
        at: now.add(const Duration(days: 1)),
      );

      await importer.undo(result);

      final tombstoned = await programs.getById(
        'other-prog',
        includeDeleted: true,
      );
      expect(tombstoned, isNotNull);
      expect(tombstoned!.deletedAt, isNotNull);
      expect(
        tombstoned.venueId,
        mintedVenueId,
        reason: 'the tombstoned program still names the venue',
      );
      expect(
        await venues.getById(mintedVenueId),
        isNotNull,
        reason: 'so undo must not erase it',
      );
    });
  });

  // The review's per-row Edit commits one dance before the rest of the file;
  // the batch Import then gets that dance's CC id as `earlierDanceIds`.
  group('dances an earlier Edit committed', () {
    /// Plans [bytes], commits the CC row [ccId] alone through
    /// [CallersCompanionUsrImporter.commitDances], and returns the rest of the
    /// batch with the id that dance was written under.
    Future<(ImportBatchResult rest, String danceId)> editFirst(
      Uint8List bytes,
      String ccId,
      CallersCompanionUsrImporter importer,
    ) async {
      final batch = await importer.plan(bytes);
      final row = batch.records.indexWhere(
        (r) => r.draft.raw.externalId == ccId,
      );
      final session = await importer.commitDances(
        ImportBatchResult(records: [batch.records[row]]),
        now: now,
        newId: nextId,
      );
      return (
        ImportBatchResult(
          records: [
            for (var i = 0; i < batch.records.length; i++)
              if (i != row) batch.records[i],
          ],
        ),
        session.records.single.danceId!,
      );
    }

    CallersCompanionUsrImporter importerWith(
      CallersCompanionUsrAdapter adapter,
    ) => CallersCompanionUsrImporter(
      pipeline,
      programs,
      venues,
      customFieldDefs,
      publishedSources: PublishedSourceRepository(db),
      difficultyLevels: DifficultyLevelRepository(db),
      adapter: adapter,
    );

    test('their set slots name the dance, not a placeholder', () async {
      final adapter = CallersCompanionUsrAdapter();
      final importer = importerWith(adapter);
      final (rest, editedId) = await editFirst(_ccUsrBytes(), '4', importer);

      final result = await importer.commit(
        rest,
        adapter.discoveredArchive!,
        now: now,
        venueEntityMode: false,
        newId: nextId,
        earlierDanceIds: {'4': editedId},
      );

      final slots = result.programs.single.slots;
      expect(slots.first.danceId, editedId);
      expect(slots.first.text, isNull);
      expect(
        result.programIssues.map((i) => i.message),
        isNot(contains(contains('#4,'))),
      );
    });

    test(
      'a dance deleted since is ignored and its slot stays a placeholder',
      () async {
        final adapter = CallersCompanionUsrAdapter();
        final importer = importerWith(adapter);
        final (rest, editedId) = await editFirst(_ccUsrBytes(), '4', importer);
        await dances.softDelete(editedId, at: now);

        final result = await importer.commit(
          rest,
          adapter.discoveredArchive!,
          now: now,
          venueEntityMode: false,
          newId: nextId,
          earlierDanceIds: {'4': editedId},
        );

        final slot = result.programs.single.slots.first;
        expect(slot.danceId, isNull);
        expect(slot.text, contains('#4'));
      },
    );

    test('related dances link both ways, and undo removes only the link on '
        'the earlier dance', () async {
      final adapter = CallersCompanionUsrAdapter();
      final importer = importerWith(adapter);
      final (rest, editedId) = await editFirst(
        _ccUsrBytesWithRelated([('4', '7'), ('7', '4')]),
        '4',
        importer,
      );

      final result = await importer.commit(
        rest,
        adapter.discoveredArchive!,
        now: now,
        venueEntityMode: false,
        newId: nextId,
        earlierDanceIds: {'4': editedId},
      );

      expect(result.relatedDanceLinkIssues, isEmpty);
      final otherId = result.danceSession.insertedDanceIds.single;
      final edited = (await dances.getById(editedId))!;
      final other = (await dances.getById(otherId))!;
      expect(edited.links.single.targetDanceId, otherId);
      expect(other.links.single.targetDanceId, editedId);
      expect(result.linksAddedToEarlierDances, {
        editedId: [edited.links.single.id],
      });

      await importer.undo(result);

      expect(await dances.getById(otherId, includeDeleted: true), isNull);
      final kept = (await dances.getById(editedId))!;
      expect(kept.links, isEmpty, reason: 'no link to the removed dance');
      expect(await programs.listAll(), isEmpty);
    });

    test('undo removes the link it added to the earlier dance even when its '
        'target survives the undo', () async {
      // A re-import: undo restores dance 7 rather than deleting it, so the
      // repository's own clean-up of links to a deleted dance does not apply.
      await importer.import(
        _ccUsrBytesWithRelated([]),
        now: now,
        venueEntityMode: false,
        newId: nextId,
      );
      final adapter = CallersCompanionUsrAdapter();
      final reimporter = importerWith(adapter);
      final (rest, editedId) = await editFirst(
        _ccUsrBytesWithRelated([('4', '7')]),
        '4',
        reimporter,
      );

      final result = await reimporter.commit(
        rest,
        adapter.discoveredArchive!,
        now: now,
        venueEntityMode: false,
        newId: nextId,
        earlierDanceIds: {'4': editedId},
      );
      final targetId = (await dances.getById(
        editedId,
      ))!.links.single.targetDanceId!;
      expect(result.danceSession.insertedDanceIds, isEmpty);

      await reimporter.undo(result);

      expect(await dances.getById(targetId), isNotNull);
      expect((await dances.getById(editedId))!.links, isEmpty);
    });
    test("the batch's own dance wins for a CC id it also commits", () async {
      await dances.create(
        Dance(id: 'other', title: 'Other', createdAt: now, updatedAt: now),
      );
      final adapter = CallersCompanionUsrAdapter();
      final importer = importerWith(adapter);
      final batch = await importer.plan(_ccUsrBytes());

      final result = await importer.commit(
        batch,
        adapter.discoveredArchive!,
        now: now,
        venueEntityMode: false,
        newId: nextId,
        earlierDanceIds: {'4': 'other'},
      );

      final byExternal = await danceIdByExternalId(result.danceSession);
      expect(result.programs.single.slots.first.danceId, byExternal['4']);
    });

    test('a dance the earlier Edit re-imported gets none of the file\'s links '
        '(INTAKE-7)', () async {
      final adapter = CallersCompanionUsrAdapter();
      final importer = importerWith(adapter);
      await importer.import(
        _ccUsrBytesWithRelated([]),
        now: now,
        venueEntityMode: false,
        newId: nextId,
      );
      final (rest, editedId) = await editFirst(
        _ccUsrBytesWithRelated([('4', '7')]),
        '4',
        importer,
      );

      final result = await importer.commit(
        rest,
        adapter.discoveredArchive!,
        now: now,
        venueEntityMode: false,
        newId: nextId,
        earlierDanceIds: {'4': editedId},
        earlierReimportedCcIds: {'4'},
      );

      expect(result.danceSession.records.single.action, CommitAction.reimport);
      expect((await dances.getById(editedId))!.links, isEmpty);
      expect(result.linksAddedToEarlierDances, isEmpty);
      expect(result.relatedDanceLinkIssues, isEmpty);
    });

    test('a dance the earlier Edit re-imported still gets the file\'s links '
        'when this batch links another row onto it', () async {
      final adapter = CallersCompanionUsrAdapter();
      final importer = importerWith(adapter);
      final first = await importer.import(
        _ccUsrBytesWithRelated([], thirdDance: true),
        now: now,
        venueEntityMode: false,
        newId: nextId,
      );
      final ids = await danceIdByExternalId(first.danceSession);
      final (rest, editedId) = await editFirst(
        _ccUsrBytesWithRelated([('7', '9')], thirdDance: true),
        '4',
        importer,
      );
      expect(editedId, ids['4']);
      // Row 7 is treated as the same dance as the one row 4 re-imported: a
      // link replaces that dance wholesale, so it takes row 7's links.
      final linked = ImportBatchResult(
        records: [
          for (final r in rest.records)
            r.draft.raw.externalId == '7'
                ? ImportRecordPlan(
                    draft: r.draft,
                    verdict: DedupeVerdict.ambiguous(const []),
                  )
                : r,
        ],
      );
      final row7 = linked.records.indexWhere(
        (r) => r.draft.raw.externalId == '7',
      );

      final result = await importer.commit(
        linked,
        adapter.discoveredArchive!,
        now: now,
        venueEntityMode: false,
        newId: nextId,
        resolutions: {row7: DedupeResolution.link(editedId)},
        earlierDanceIds: {'4': editedId},
        earlierReimportedCcIds: {'4'},
      );

      expect(result.danceSession.records[row7].action, CommitAction.link);
      expect(
        [
          for (final l in (await dances.getById(editedId))!.links)
            l.targetDanceId,
        ],
        [ids['9']],
      );
    });

    test(
      'a failed commit removes the link it added to the earlier dance',
      () async {
        // Dance 7 is linked onto a dance the person already has, so the failed
        // commit restores that dance rather than deleting it, and the
        // repository cannot clean the link up itself. (Not a re-import, as
        // above: a re-imported dance gets no links, INTAKE-7, so its write
        // would not fail.)
        final trad = await choreographers.upsert(
          Choreographer(id: 'trad', name: 'Trad'),
        );
        await dances.create(
          Dance(
            id: 'mine-7',
            title: 'Petronella',
            authorIds: [trad],
            createdAt: now,
            updatedAt: now,
          ),
        );
        final adapter = CallersCompanionUsrAdapter();
        final failing = _FailingLinkWriteDanceRepository(db);
        final reimporter = CallersCompanionUsrImporter(
          ImportPipeline(failing, choreographers),
          programs,
          venues,
          customFieldDefs,
          publishedSources: PublishedSourceRepository(db),
          difficultyLevels: DifficultyLevelRepository(db),
          adapter: adapter,
        );
        final (rest, editedId) = await editFirst(
          _ccUsrBytesWithRelated([('4', '7'), ('7', '4')]),
          '4',
          reimporter,
        );
        failing.failLinksOnOtherThan = editedId;
        expect(rest.records.single.verdict.isAmbiguous, isTrue);

        await expectLater(
          reimporter.commit(
            rest,
            adapter.discoveredArchive!,
            now: now,
            venueEntityMode: false,
            newId: nextId,
            resolutions: {0: DedupeResolution.link('mine-7')},
            earlierDanceIds: {'4': editedId},
          ),
          throwsA(isA<StateError>()),
        );

        expect((await dances.getById(editedId))!.links, isEmpty);
        expect(await dances.getById('mine-7'), isNotNull);
        expect(await dances.listAll(), hasLength(2));
      },
    );
  });

  group('related-dance links (issue #688)', () {
    test('both endpoints imported: adds a directed relatedDance link on the '
        'source dance, targeting the other new Compendium dance id', () async {
      final result = await importer.import(
        _ccUsrBytesWithRelated([('4', '7')]),
        now: now,
        venueEntityMode: false,
        newId: sequentialIds(),
      );

      expect(result.relatedDanceLinkIssues, isEmpty);
      final byExternal = await danceIdByExternalId(result.danceSession);
      final source = await dances.getById(byExternal['4']!);
      final target = await dances.getById(byExternal['7']!);

      expect(source!.links, hasLength(1));
      final link = source.links.single;
      expect(link.kind, LinkKind.relatedDance);
      expect(link.targetDanceId, byExternal['7']);
      // Directional only: the target dance gets no reciprocal link.
      expect(target!.links, isEmpty);
    });

    test('a re-imported dance gets none of the file\'s links and keeps its '
        'own (INTAKE-7)', () async {
      final first = await importer.import(
        _ccUsrBytesWithRelated([]),
        now: now,
        venueEntityMode: false,
        newId: nextId,
      );
      final id4 = (await danceIdByExternalId(first.danceSession))['4']!;
      final mine = DanceLink(
        id: 'mine',
        kind: LinkKind.video,
        url: 'https://example.com/video',
      );
      await dances.update((await dances.getById(id4))!.copyWith(links: [mine]));

      final again = await importer.import(
        _ccUsrBytesWithRelated([('4', '7')]),
        now: now,
        venueEntityMode: false,
        newId: nextId,
      );

      expect(again.danceSession.records.map((r) => r.action), [
        CommitAction.reimport,
        CommitAction.reimport,
      ]);
      expect(
        [for (final l in (await dances.getById(id4))!.links) l.id],
        ['mine'],
      );
    });

    test('a re-imported dance\'s pair raises no unresolved-endpoint warning, '
        'since its link is left out anyway', () async {
      await importer.import(
        _ccUsrBytesWithRelated([]),
        now: now,
        venueEntityMode: false,
        newId: nextId,
      );

      final again = await importer.import(
        _ccUsrBytesWithRelated([('4', '999')]), // '999' is not in the file
        now: now,
        venueEntityMode: false,
        newId: nextId,
      );

      expect(
        again.danceSession.records.map((r) => r.action),
        everyElement(CommitAction.reimport),
      );
      expect(again.relatedDanceLinkIssues, isEmpty);
    });

    test('a mirrored pair of rows in the archive yields two independent '
        'directed links (never synthesized by us)', () async {
      final result = await importer.import(
        _ccUsrBytesWithRelated([('4', '7'), ('7', '4')]),
        now: now,
        venueEntityMode: false,
        newId: sequentialIds(),
      );

      expect(result.relatedDanceLinkIssues, isEmpty);
      final byExternal = await danceIdByExternalId(result.danceSession);
      final dance4 = await dances.getById(byExternal['4']!);
      final dance7 = await dances.getById(byExternal['7']!);

      expect(dance4!.links.single.targetDanceId, byExternal['7']);
      expect(dance7!.links.single.targetDanceId, byExternal['4']);
    });

    test('a related row whose target dance was not imported is skipped with a '
        'non-fatal warning and creates NO dangling targetDanceId', () async {
      final result = await importer.import(
        _ccUsrBytesWithRelated([('4', '999')]), // '999' is not in the file
        now: now,
        venueEntityMode: false,
        newId: sequentialIds(),
      );

      expect(result.relatedDanceLinkIssues, hasLength(1));
      expect(
        result.relatedDanceLinkIssues.single.code,
        'cc_related_dance_unresolved',
      );
      final byExternal = await danceIdByExternalId(result.danceSession);
      final source = await dances.getById(byExternal['4']!);
      expect(
        source!.links,
        isEmpty,
        reason: 'never a link with an unresolved/dangling targetDanceId',
      );
    });

    test('re-importing the same archive does not duplicate the link', () async {
      final bytes = _ccUsrBytesWithRelated([('4', '7')]);
      final first = await importer.import(
        bytes,
        now: now,
        venueEntityMode: false,
        newId: sequentialIds(),
      );
      final byExternal = await danceIdByExternalId(first.danceSession);

      final second = await importer.import(
        bytes,
        now: DateTime.utc(2026, 8, 1),
        venueEntityMode: false,
        newId: sequentialIds(),
      );
      expect(second.relatedDanceLinkIssues, isEmpty);

      // Dances deduped via the pipeline (same provenance) — still the two
      // originals, same ids, and still exactly one relatedDance link.
      final source = await dances.getById(byExternal['4']!);
      expect(source!.links, hasLength(1));
      expect(source.links.single.targetDanceId, byExternal['7']);
    });

    test('undo removes the created link (freshly-inserted dances vanish '
        'entirely)', () async {
      final result = await importer.import(
        _ccUsrBytesWithRelated([('4', '7')]),
        now: now,
        venueEntityMode: false,
        newId: sequentialIds(),
      );

      await importer.undo(result);

      expect(await dances.listAll(includeDeleted: true), isEmpty);
    });

    test(
      'regression: a dance matched via a "link" resolution (not inserted, not '
      'field-updated by a straightforward reimport) still has its '
      'related-dance link fully reverted on undo, alongside every other '
      'field, because ImportPipeline.undo restores its full pre-commit '
      'snapshot',
      () async {
        // Seed a pre-existing dance whose title fuzzy-matches (but does not
        // exactly match) the incoming CC dance '4' — "The X" vs "X" is the
        // same near-miss shape `import_pipeline_test.dart` uses to force an
        // `ambiguous` verdict (never an automatic `reimport`, since this
        // dance carries no provenance at all).
        final priorLink = DanceLink(
          id: 'prior-source-link',
          kind: LinkKind.source,
          url: 'https://example.com/prior',
        );
        final existing = Dance(
          id: 'existing-dance',
          title: 'The Simplicity Swing',
          createdAt: DateTime.utc(2019),
          updatedAt: DateTime.utc(2019),
          links: [priorLink],
        );
        await dances.create(existing);

        final bytes = _ccUsrBytesWithRelated([('4', '7')]);
        final batch = await importer.plan(bytes);
        expect(
          batch.records[0].verdict.isAmbiguous,
          isTrue,
          reason:
              'the fuzzy near-match must be ambiguous, not auto-resolved, '
              'so the test actually exercises CommitAction.link',
        );

        final archive = readCcUsrArchive(bytes);
        final result = await importer.commit(
          batch,
          archive,
          now: now,
          venueEntityMode: false,
          newId: sequentialIds(),
          resolutions: {0: DedupeResolution.link('existing-dance')},
        );
        expect(
          result.danceSession.records[0].action,
          CommitAction.link,
          reason: 'sanity-check the resolution actually took the link path',
        );

        // The pipeline's `link`/`reimport` rebuild replaces dance CONTENT
        // wholesale from the incoming draft (a CC `.USR` draft never carries
        // links) — so the seeded prior link is gone the instant `commit`
        // rebuilds the dance, same as every other field (title, etc.);
        // that's pre-existing pipeline behavior, unrelated to #688. Our
        // related-dance-link step then appends its ONE new link on top of
        // that already-rebuilt (link-less) dance.
        final afterCommit = await dances.getById('existing-dance');
        expect(afterCommit!.links, hasLength(1));
        expect(afterCommit.links.single.kind, LinkKind.relatedDance);
        // The imported title overwrote the seeded one (link = update in
        // place) — the interesting bit for undo to prove it reverts.
        expect(afterCommit.title, 'Simplicity Swing');

        await importer.undo(result);
        expect(result.isUndone, isTrue);

        // Not hard-deleted — this dance pre-existed the import.
        final afterUndo = await dances.getById('existing-dance');
        expect(afterUndo, isNotNull);
        expect(
          afterUndo!.title,
          'The Simplicity Swing',
          reason: 'full prior snapshot restored, not just the links',
        );
        expect(
          afterUndo.links,
          [priorLink],
          reason:
              'the related-dance link this commit appended is gone; the '
              'pre-existing link is back — closing the "undo gap" '
              'concern raised during planning (which further code-reading '
              'showed does not actually exist: ImportPipeline.undo already '
              'captures/restores a full pre-commit Dance snapshot for '
              'link-matched dances, and DanceRepository fully replaces '
              '`dance_links` on every update).',
        );
      },
    );
  });
}

/// A [ProgramRepository] whose [create] always throws, to exercise the
/// importer's compensating rollback when program persistence fails after the
/// dances have already committed. [hardDelete] (used by the rollback) keeps its
/// real behavior.
class _FailingProgramRepository extends ProgramRepository {
  _FailingProgramRepository(super.db);

  @override
  Future<void> create(Program program, {LiveVenueIds? knownVenueIds}) async =>
      throw StateError('simulated program persist failure');
}

/// Lets the first re-import update succeed, then fails the next one so the
/// importer's compensation must restore and re-tombstone the first program.
class _FailingSecondProgramUpdateRepository extends ProgramRepository {
  _FailingSecondProgramUpdateRepository(super.db);

  var _updateCount = 0;

  @override
  Future<void> update(Program program, {LiveVenueIds? knownVenueIds}) {
    _updateCount++;
    if (_updateCount == 2) {
      throw StateError('simulated later program persist failure');
    }
    return super.update(program, knownVenueIds: knownVenueIds);
  }
}

/// A [VenueRepository] that counts [listAll] calls, to assert the venue-
/// resolution path in [CallersCompanionUsrImporter.commit] never reads the
/// venue table when every candidate's fingerprint is weak/absent (the
/// ordinary `.USR` case — a bare `Location` string has only `name`, never a
/// city/address1) — a lazy-index-build regression should be caught here.
class _CountingVenueRepository extends VenueRepository {
  _CountingVenueRepository(super.db);

  int listAllCallCount = 0;

  @override
  Future<List<Venue>> listAll({bool includeDeleted = false}) {
    listAllCallCount++;
    return super.listAll(includeDeleted: includeDeleted);
  }
}

/// A [DanceRepository] that refuses to write a dance carrying related links,
/// unless it is the dance [failLinksOnOtherThan] names: the related-dance step
/// of a `.USR` commit then fails after linking that one dance.
class _FailingLinkWriteDanceRepository extends DanceRepository {
  _FailingLinkWriteDanceRepository(CompendiumDatabase db)
    : super(db, contraTaxonomy);

  String? failLinksOnOtherThan;

  @override
  Future<void> update(
    Dance dance, {
    bool localUserEdit = false,
    bool upgradeBorrowedTwins = true,
  }) {
    final spare = failLinksOnOtherThan;
    if (spare != null && dance.id != spare && dance.links.isNotEmpty) {
      throw StateError('simulated related-link write failure');
    }
    return super.update(
      dance,
      localUserEdit: localUserEdit,
      upgradeBorrowedTwins: upgradeBorrowedTwins,
    );
  }
}

/// A [DanceRepository] that refuses to create the dance titled [title], so
/// that one record of a `.USR` commit fails while the rest commit.
class _FailingCreateDanceRepository extends DanceRepository {
  _FailingCreateDanceRepository(CompendiumDatabase db, {required this.title})
    : super(db, contraTaxonomy);

  final String title;

  @override
  Future<void> create(Dance dance, {bool upgradeBorrowedTwins = true}) {
    if (dance.title == title) {
      throw StateError('simulated dance write failure');
    }
    return super.create(dance, upgradeBorrowedTwins: upgradeBorrowedTwins);
  }
}
