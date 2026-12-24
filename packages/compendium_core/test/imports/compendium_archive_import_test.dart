import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:drift/drift.dart' show Variable;
import 'package:test/test.dart';

import '../storage/test_database.dart';

String Function() sequentialIds(String prefix) {
  var n = 0;
  return () => '$prefix-${++n}';
}

Dance _dance(String id, String title) => Dance(
  id: id,
  title: title,
  createdAt: DateTime.utc(2026, 1, 1),
  updatedAt: DateTime.utc(2026, 1, 1),
);

/// A dance carrying choreography content (and optional authors), for the
/// content/author confidence tests below.
Dance _danceWith(
  String id,
  String title, {
  List<Figure> figures = const [],
  List<String> authorIds = const [],
  Provenance? provenance,
}) => Dance(
  id: id,
  title: title,
  authorIds: authorIds,
  figures: figures,
  provenance: provenance,
  createdAt: DateTime.utc(2026, 1, 1),
  updatedAt: DateTime.utc(2026, 1, 1),
);

Figure _fig(String move, {int beats = 8}) => invalidTestFigure(
  move: move,
  params: {'beats': beats},
  reason:
      'archive fixtures carry move ids straight from untrusted import content, including unknown ones',
);

/// A one-slot program referencing [danceId], for the confidence tests.
Program _programRef(String danceId) => Program(
  id: 'orig-p1',
  title: 'Spring Fling',
  status: ProgramStatus.draft,
  slots: [ProgramSlot(id: 'orig-sl1', position: 0, danceId: danceId)],
  createdAt: DateTime.utc(2026, 4, 1),
  updatedAt: DateTime.utc(2026, 4, 1),
);

/// An archive carrying one program whose slots reference two dances present in
/// the bundle, a note-only slot, and a slot referencing a dance id that is NOT
/// in the bundle (so the importer's graceful degradation is exercised).
CompendiumArchive _bundle() {
  final d1 = _dance('orig-d1', 'Simplicity Swing');
  final d2 = _dance('orig-d2', 'Petronella');
  final program = Program(
    id: 'orig-p1',
    title: 'Spring Fling',
    venue: 'Grange Hall',
    band: 'The Fiddleheads',
    caller: 'Alice',
    notes: 'sound check at 6',
    status: ProgramStatus.performed,
    slots: [
      ProgramSlot(id: 'orig-sl1', position: 0, danceId: 'orig-d1'),
      ProgramSlot(id: 'orig-sl2', position: 1, text: 'Waltz break'),
      ProgramSlot(
        id: 'orig-sl3',
        position: 2,
        danceId: 'orig-d2',
        isAlt: true,
        guestCaller: 'Bob',
        danceMinutes: 8,
      ),
      // References a dance that is not carried by the bundle.
      ProgramSlot(id: 'orig-sl4', position: 3, danceId: 'orig-missing'),
    ],
    createdAt: DateTime.utc(2026, 4, 1),
    updatedAt: DateTime.utc(2026, 4, 20),
  );
  return CompendiumArchive(
    exportedAt: DateTime.utc(2026, 7, 15),
    dances: [d1, d2],
    programs: [program],
  );
}

void main() {
  late CompendiumDatabase db;
  late DanceRepository dances;
  late ChoreographerRepository choreographers;
  late ProgramRepository programs;
  late VenueRepository venues;
  late DifficultyLevelRepository difficultyLevels;
  late CompendiumRepositories repositories;
  late ImportPipeline pipeline;
  late CompendiumArchiveImporter importer;

  setUp(() {
    db = openTestDatabase();
    dances = DanceRepository(db, contraTaxonomy);
    choreographers = ChoreographerRepository(db);
    programs = ProgramRepository(db);
    venues = VenueRepository(db);
    difficultyLevels = DifficultyLevelRepository(db);
    repositories = CompendiumRepositories(db, contraTaxonomy);
    pipeline = ImportPipeline(dances, choreographers);
    importer = CompendiumArchiveImporter(
      pipeline,
      programs,
      venues,
      repositories: repositories,
      difficultyLevels: difficultyLevels,
    );
  });

  tearDown(() => db.close());

  final now = DateTime.utc(2026, 7, 18);

  test('archive import clears sync and normalization conclusions but preserves '
      'unrelated pending deletions', () async {
    final candidate = SyncMergeCandidate.fromBlob(
      SyncRecordBlob(
        kind: SyncRecordKind.tag,
        id: 'review-tag',
        updatedAt: now,
        deletedAt: null,
        existenceAt: now,
        body: const {'id': 'review-tag', 'name': 'Review tag'},
      ),
    );
    await repositories.syncLocal.replaceBaseline(
      epoch: 'archive-import-epoch',
      entries: [
        SyncBaselineEntry(
          kind: candidate.blob.kind,
          recordId: candidate.blob.id,
          wireHash: candidate.wireHash,
        ),
      ],
    );
    await repositories.syncLocal.upsertAlias(
      kind: SyncRecordKind.tag,
      losingId: 'loser',
      survivingId: 'survivor',
    );
    await repositories.syncLocal.enqueueReview(
      kind: candidate.blob.kind,
      recordId: candidate.blob.id,
      counterpartId: 'other-tag',
      reason: 'test',
      candidateBlob: encodeSyncRecordBlob(candidate.blob),
      candidateHash: candidate.wireHash,
      queuedAt: now,
    );
    await repositories.settings.set(
      shareableTextNormalisationScopeKey,
      'stale',
    );
    await db.customStatement(
      'INSERT INTO normalisation_skips '
      '(table_name, column_name, record_id) VALUES (?, ?, ?)',
      ['tags', 'name', 'stale-tag'],
    );
    await dances.create(_dance('pre-existing-unnormalized', 'placeholder'));
    await db.customStatement('UPDATE dances SET title = ? WHERE id = ?', [
      'cafe\u0301',
      'pre-existing-unnormalized',
    ]);

    final pending = _dance('pending', 'Untouched pending dance');
    await dances.create(pending);
    await programs.create(
      Program(
        id: 'pending-program',
        title: 'Pending citation',
        slots: [
          ProgramSlot(id: 'pending-slot', position: 0, danceId: pending.id),
        ],
        createdAt: now,
        updatedAt: now,
      ),
    );
    final tombstone = SyncRecordBlob(
      kind: SyncRecordKind.dance,
      id: pending.id,
      updatedAt: now,
      deletedAt: now,
      existenceAt: now,
      body: syncBodyForEntity(SyncRecordKind.dance, pending),
    );
    await repositories.syncLocal.upsertPendingDeletion(
      kind: tombstone.kind,
      recordId: tombstone.id,
      tombstonedAt: tombstone.deletedAt!,
      tombstoneHash: SyncMergeCandidate.fromBlob(tombstone).wireHash,
      tombstoneBlob: encodeSyncRecordBlob(tombstone),
    );
    final absentTombstone = SyncRecordBlob(
      kind: SyncRecordKind.dance,
      id: 'already-absent',
      updatedAt: now,
      deletedAt: now,
      existenceAt: now,
      body: syncBodyForEntity(
        SyncRecordKind.dance,
        _dance('already-absent', 'Already absent'),
      ),
    );
    await repositories.syncLocal.upsertPendingDeletion(
      kind: absentTombstone.kind,
      recordId: absentTombstone.id,
      tombstonedAt: absentTombstone.deletedAt!,
      tombstoneHash: SyncMergeCandidate.fromBlob(absentTombstone).wireHash,
      tombstoneBlob: encodeSyncRecordBlob(absentTombstone),
    );

    final archive = _bundle();
    final result = await importer.import(
      encodeArchive(archive),
      archive,
      now: now,
      newId: sequentialIds('import'),
      newSlotId: sequentialIds('slot'),
    );

    expect(result.programIssues, isNotEmpty);
    expect(await repositories.syncLocal.getBaselineState(), isNull);
    expect(await repositories.syncLocal.listBaselineEntries(), isEmpty);
    expect(await repositories.syncLocal.listAliases(), isEmpty);
    expect(await repositories.syncLocal.listReviewQueue(), isEmpty);
    expect(
      await repositories.syncLocal.getPendingDeletion(
        kind: SyncRecordKind.dance,
        recordId: pending.id,
      ),
      isNotNull,
    );
    expect(
      await repositories.syncLocal.getPendingDeletion(
        kind: SyncRecordKind.dance,
        recordId: absentTombstone.id,
      ),
      isNull,
    );
    expect(
      await repositories.settings.contains(shareableTextNormalisationScopeKey),
      isTrue,
    );
    expect(
      await db.customSelect('SELECT 1 FROM normalisation_skips').get(),
      isEmpty,
    );
    final normalized = await dances.getById('pre-existing-unnormalized');
    expect(normalized?.title, 'café');
  });

  test(
    'failed archive import rolls back sync and normalization cleanup',
    () async {
      final candidate = SyncMergeCandidate.fromBlob(
        SyncRecordBlob(
          kind: SyncRecordKind.tag,
          id: 'review-tag',
          updatedAt: now,
          deletedAt: null,
          existenceAt: now,
          body: const {'id': 'review-tag', 'name': 'Review tag'},
        ),
      );
      await repositories.syncLocal.replaceBaseline(
        epoch: 'archive-import-epoch',
        entries: [
          SyncBaselineEntry(
            kind: candidate.blob.kind,
            recordId: candidate.blob.id,
            wireHash: candidate.wireHash,
          ),
        ],
      );
      await repositories.syncLocal.upsertAlias(
        kind: SyncRecordKind.tag,
        losingId: 'loser',
        survivingId: 'survivor',
      );
      await repositories.syncLocal.enqueueReview(
        kind: candidate.blob.kind,
        recordId: candidate.blob.id,
        counterpartId: 'other-tag',
        reason: 'test',
        candidateBlob: encodeSyncRecordBlob(candidate.blob),
        candidateHash: candidate.wireHash,
        queuedAt: now,
      );
      await repositories.settings.set(
        shareableTextNormalisationScopeKey,
        'stale',
      );
      await db.customStatement(
        'INSERT INTO normalisation_skips '
        '(table_name, column_name, record_id) VALUES (?, ?, ?)',
        ['tags', 'name', 'stale-tag'],
      );
      final existing = _dance('pre-existing', 'Existing dance');
      await dances.create(existing);
      await repositories.syncLocal.upsertPendingDeletion(
        kind: SyncRecordKind.dance,
        recordId: 'uncited-pending',
        tombstonedAt: now,
        tombstoneHash: 'not-the-real-hash',
        tombstoneBlob: 'not-a-sync-record',
      );

      final baselineStateBefore = await repositories.syncLocal
          .getBaselineState();
      final baselineEntriesBefore = await repositories.syncLocal
          .listBaselineEntries();
      final aliasesBefore = await repositories.syncLocal.listAliases();
      final reviewBefore = await repositories.syncLocal.listReviewQueue();
      final pendingBefore = await repositories.syncLocal.getPendingDeletion(
        kind: SyncRecordKind.dance,
        recordId: 'uncited-pending',
      );
      final markerBefore = await db
          .customSelect(
            'SELECT value_json FROM settings WHERE key = ?',
            variables: [
              Variable.withString(shareableTextNormalisationScopeKey),
            ],
          )
          .get();
      final skipsBefore = await db
          .customSelect(
            'SELECT table_name, column_name, record_id '
            'FROM normalisation_skips',
          )
          .get();

      final archive = _bundle();
      await expectLater(
        importer.import(
          encodeArchive(archive),
          archive,
          now: now,
          newId: sequentialIds('failed-import'),
          newSlotId: sequentialIds('failed-slot'),
        ),
        throwsA(isA<Object>()),
      );

      expect(
        (await repositories.syncLocal.getBaselineState())?.epoch,
        baselineStateBefore?.epoch,
      );
      final baselineEntriesAfter = await repositories.syncLocal
          .listBaselineEntries();
      expect(baselineEntriesAfter, hasLength(baselineEntriesBefore.length));
      expect(
        baselineEntriesAfter.single.kind,
        baselineEntriesBefore.single.kind,
      );
      expect(
        baselineEntriesAfter.single.recordId,
        baselineEntriesBefore.single.recordId,
      );
      expect(
        baselineEntriesAfter.single.wireHash,
        baselineEntriesBefore.single.wireHash,
      );
      expect(
        await repositories.syncLocal.listAliases(),
        hasLength(aliasesBefore.length),
      );
      final aliasAfter = (await repositories.syncLocal.listAliases()).single;
      expect(aliasAfter.losingId, aliasesBefore.single.losingId);
      expect(aliasAfter.survivingId, aliasesBefore.single.survivingId);
      expect(
        await repositories.syncLocal.listReviewQueue(),
        hasLength(reviewBefore.length),
      );
      final reviewAfter =
          (await repositories.syncLocal.listReviewQueue()).single;
      expect(reviewAfter.recordId, reviewBefore.single.recordId);
      expect(reviewAfter.counterpartId, reviewBefore.single.counterpartId);
      expect(reviewAfter.candidateHash, reviewBefore.single.candidateHash);
      final pendingAfter = await repositories.syncLocal.getPendingDeletion(
        kind: SyncRecordKind.dance,
        recordId: 'uncited-pending',
      );
      expect(pendingAfter?.tombstoneHash, pendingBefore?.tombstoneHash);
      expect(pendingAfter?.tombstoneBlob, pendingBefore?.tombstoneBlob);
      final markerAfter = await db
          .customSelect(
            'SELECT value_json FROM settings WHERE key = ?',
            variables: [
              Variable.withString(shareableTextNormalisationScopeKey),
            ],
          )
          .get();
      expect(
        markerAfter.single.read<String>('value_json'),
        markerBefore.single.read<String>('value_json'),
      );
      final skipsAfter = await db
          .customSelect(
            'SELECT table_name, column_name, record_id '
            'FROM normalisation_skips',
          )
          .get();
      expect(skipsAfter, hasLength(skipsBefore.length));
      expect(skipsAfter.single.read<String>('table_name'), 'tags');
      expect(skipsAfter.single.read<String>('column_name'), 'name');
      expect(skipsAfter.single.read<String>('record_id'), 'stale-tag');
      expect(await dances.getById(existing.id), isNotNull);
      expect(await dances.getById('failed-import-1'), isNull);
    },
  );

  test('a received program arrives as a Draft with the sender\'s marks and '
      'event date cleared (F6)', () {
    final gig = DateTime.utc(2026, 10, 24, 20);
    final archive = CompendiumArchive(
      exportedAt: now,
      programs: [
        Program(
          id: 'orig-performed',
          title: 'Saturday',
          eventDate: gig,
          venue: 'Grange Hall',
          caller: 'Alice',
          status: ProgramStatus.performed,
          slots: [
            ProgramSlot(
              id: 'orig-s1',
              position: 0,
              danceId: 'orig-d1',
              performedAt: gig,
            ),
            ProgramSlot(
              id: 'orig-s2',
              position: 1,
              danceId: 'orig-d2',
              isAlt: true,
              performedAt: gig,
            ),
          ],
          createdAt: now,
          updatedAt: now,
        ),
      ],
    );

    final program = buildArchivePrograms(
      archive,
      danceIdByOriginalId: const {'orig-d1': 'd1', 'orig-d2': 'd2'},
      newId: sequentialIds('program'),
      newSlotId: sequentialIds('slot'),
      now: now,
    ).programs.single;

    expect(program.status, ProgramStatus.draft);
    expect(program.eventDate, isNull);
    expect(program.slots.map((s) => s.performedAt), [null, null]);
    // Everything else about the plan travels.
    expect(program.venue, 'Grange Hall');
    expect(program.caller, 'Alice');
    expect(program.slots.map((s) => s.danceId), ['d1', 'd2']);
    expect(program.slots[1].isAlt, isTrue);
  });

  test('a received Performed program adds nothing to the receiver\'s '
      'performed history (OUT-2)', () async {
    final archive = _bundle();
    final performed = archive.programs.single.copyWith(
      eventDate: DateTime.utc(2026, 10, 24),
    );
    final received = CompendiumArchive(
      exportedAt: archive.exportedAt,
      dances: archive.dances,
      programs: [performed],
    );
    await importer.import(
      encodeArchive(received),
      received,
      now: now,
      newId: sequentialIds('new'),
      newSlotId: sequentialIds('slot'),
    );

    // Persisting a Performed status would stamp the primaries on create; the
    // Draft import leaves every slot unmarked and the program undated.
    final stored = (await programs.listAll()).single;
    expect(stored.slots.map((s) => s.performedAt), everyElement(isNull));
    expect(await programs.lastCalledByDance(), isEmpty);
    final counts = await programs.countByDance();
    expect(counts.values.map((c) => c.performed), everyElement(0));
    expect(counts.values.map((c) => c.dated), everyElement(0));
  });

  test('preserves purge markers when rebuilding imported programs', () {
    final archive = CompendiumArchive(
      exportedAt: now,
      programs: [
        Program(
          id: 'orig-purge-program',
          title: 'Purge',
          slots: [
            ProgramSlot(
              id: 'orig-purge-slot',
              position: 0,
              text: 'Lady of the Lake',
              isPurgedDance: true,
            ),
          ],
          createdAt: now,
          updatedAt: now,
        ),
      ],
    );

    final result = buildArchivePrograms(
      archive,
      danceIdByOriginalId: const {},
      newId: sequentialIds('program'),
      newSlotId: sequentialIds('slot'),
      now: now,
    );

    expect(result.issues, isEmpty);
    expect(result.programs.single.slots.single.isPurgedDance, isTrue);
  });

  Future<int> programExistenceStamp(String id) async {
    final rows = await db
        .customSelect(
          'SELECT existence_at AS v FROM programs WHERE id = ?',
          variables: [Variable.withString(id)],
        )
        .get();
    return rows.single.read<int>('v');
  }

  test('imports the program AND its referenced dances', () async {
    final archive = _bundle();
    final result = await importer.import(
      encodeArchive(archive),
      archive,
      now: now,
      newId: sequentialIds('new'),
      newSlotId: sequentialIds('slot'),
    );

    // Both bundled dances landed.
    final allDances = await dances.listAll();
    expect(
      allDances.map((d) => d.title),
      containsAll(<String>['Simplicity Swing', 'Petronella']),
    );

    // The program landed, once.
    final allPrograms = await programs.listAll();
    expect(allPrograms, hasLength(1));
    expect(result.insertedProgramCount, 1);

    final program = allPrograms.single;
    expect(program.title, 'Spring Fling');
    expect(program.venue, 'Grange Hall');
    expect(program.band, 'The Fiddleheads');
    expect(program.caller, 'Alice');
    // The sender's Performed status does not travel (see the F6 tests below).
    expect(program.status, ProgramStatus.draft);
    // Provenance keyed on the original program id, recording where it came
    // from.
    expect(program.provenance?.source, ProvenanceSource.json);
    expect(program.provenance?.externalId, 'orig-p1');
  });

  test('undo removes difficulty levels imported by a shared archive', () async {
    final level = DifficultyLevel(
      id: 'custom-level',
      label: 'Custom',
      position: 3,
    );
    final archive = CompendiumArchive(
      exportedAt: now,
      difficultyLevels: [level],
      dances: [
        _dance(
          'orig-d1',
          'Simplicity Swing',
        ).copyWith(difficultyLevelId: level.id),
      ],
    );
    final result = await importer.import(
      encodeArchive(archive),
      archive,
      now: now,
      newId: sequentialIds('new'),
      newSlotId: sequentialIds('slot'),
    );

    expect(await difficultyLevels.getById(level.id), level);
    await importer.undo(result, now: () => now.add(const Duration(minutes: 1)));
    expect(await difficultyLevels.getById(level.id), isNull);
  });

  test(
    'reconciles archive levels onto live or tombstoned matching labels',
    () async {
      for (final deleted in [false, true]) {
        final suffix = deleted ? 'tombstone' : 'live';
        final local = await difficultyLevels.createCustom(
          label: 'Workshop $suffix',
          position: 3,
          newId: () => 'local-$suffix',
        );
        if (deleted) {
          await difficultyLevels.delete(local.id, at: now);
        }
        final incoming = DifficultyLevel(
          id: 'archive-$suffix',
          label: local.label,
          position: 0,
        );
        final archive = CompendiumArchive(
          exportedAt: now,
          difficultyLevels: [incoming],
          dances: [
            _dance(
              'archive-dance-$suffix',
              'Archive $suffix dance',
            ).copyWith(difficultyLevelId: incoming.id),
          ],
        );

        await importer.import(
          encodeArchive(archive),
          archive,
          now: now,
          newId: sequentialIds('new-$suffix'),
          newSlotId: sequentialIds('slot-$suffix'),
        );

        expect(
          (await dances.listAll())
              .singleWhere((dance) => dance.title == 'Archive $suffix dance')
              .difficultyLevelId,
          local.id,
        );
        expect(await difficultyLevels.getById(local.id), local);
        expect(await difficultyLevels.getById(incoming.id), isNull);
      }
    },
  );

  group("a shared file never changes the receiver's difficulty levels "
      '(#3231)', () {
    /// An archive with one dance per entry of [levelIdByDance], each at that
    /// level, carrying [levels].
    CompendiumArchive leveled(
      List<DifficultyLevel> levels,
      Map<String, String?> levelIdByDance, {
      List<Program> programs = const [],
    }) => CompendiumArchive(
      exportedAt: now,
      difficultyLevels: levels,
      dances: [
        for (final MapEntry(:key, :value) in levelIdByDance.entries)
          _dance(key, 'Dance $key').copyWith(difficultyLevelId: value),
      ],
      programs: programs,
    );

    Future<CompendiumArchiveImportResult> receive(
      CompendiumArchive archive, {
      String ids = 'new',
    }) => importer.import(
      encodeArchive(archive),
      archive,
      now: now,
      newId: sequentialIds(ids),
      newSlotId: sequentialIds('$ids-slot'),
    );

    Future<String?> levelOf(String title) async => (await dances.listAll())
        .singleWhere((dance) => dance.title == title)
        .difficultyLevelId;

    /// Every row as stored, with the stamps sync compares, so a write that
    /// leaves the label and position alone still shows.
    Future<List<Map<String, Object?>>> rows() async => [
      for (final row
          in await db
              .customSelect('SELECT * FROM difficulty_levels ORDER BY id')
              .get())
        row.data,
    ];

    test('a stock level does not undo a rename and a move', () async {
      final mine = DifficultyLevel(
        id: DifficultyLevel.beginnerId,
        label: 'Easy',
        position: 5,
      );
      await difficultyLevels.upsert(mine);
      final before = await rows();

      await receive(
        leveled([DifficultyLevel.beginner], {'a': DifficultyLevel.beginnerId}),
      );

      expect(await rows(), before);
      expect(await levelOf('Dance a'), mine.id);
    });

    test(
      'a level the sender renamed lands on the receiver\'s level of that id, '
      'whose name stays',
      () async {
        final before = await rows();
        await receive(
          leveled(
            [DifficultyLevel.beginner.copyWith(label: 'Kids', position: 9)],
            {'a': DifficultyLevel.beginnerId},
          ),
        );
        expect(await rows(), before);
        expect(await levelOf('Dance a'), DifficultyLevel.beginnerId);
      },
    );

    test('a label another of the receiver\'s levels holds does not fail the '
        'import', () async {
      await difficultyLevels.upsert(
        DifficultyLevel.beginner.copyWith(label: 'Novice'),
      );
      final mine = await difficultyLevels.createCustom(
        label: 'Beginner',
        position: 3,
        newId: () => 'mine',
      );
      final before = await rows();

      await receive(
        leveled([DifficultyLevel.beginner], {'a': DifficultyLevel.beginnerId}),
      );

      expect(await rows(), before);
      // The id decides, not the label.
      expect(await levelOf('Dance a'), DifficultyLevel.beginnerId);
      expect(await levelOf('Dance a'), isNot(mine.id));
    });

    test('a sender who gave a stock label to a level of their own does not '
        'fail the import', () async {
      final before = await rows();
      await receive(
        leveled(
          [
            DifficultyLevel.beginner.copyWith(label: 'Easy'),
            DifficultyLevel(id: 'theirs', label: 'Beginner', position: 3),
          ],
          {'a': DifficultyLevel.beginnerId, 'b': 'theirs'},
        ),
      );
      expect(await rows(), before);
      expect(await levelOf('Dance a'), DifficultyLevel.beginnerId);
      expect(await levelOf('Dance b'), DifficultyLevel.beginnerId);
    });

    test('a new level goes after the receiver\'s levels, whatever its position '
        'in the file', () async {
      final before = await difficultyLevels.listAll();
      final result = await receive(
        leveled(
          [
            DifficultyLevel(id: 'x', label: 'First theirs', position: 0),
            DifficultyLevel(id: 'y', label: 'Second theirs', position: 1),
          ],
          {'a': 'x', 'b': 'y'},
        ),
      );
      final after = await difficultyLevels.listAll();
      expect(after.take(before.length), before);
      expect(
        [for (final level in after.skip(before.length)) level.id],
        ['x', 'y'],
      );
      expect(result.insertedDifficultyLevelIds, ['x', 'y']);
      expect({for (final level in after) level.position}, hasLength(5));
    });

    test(
      'a level no written dance uses is not added or brought back',
      () async {
        // Two dances the receiver already has, so the second file re-imports
        // them, and one of their own that makes a row ambiguous.
        await receive(
          leveled(const [], {'known': null, 'known-2': null}),
          ids: 'first',
        );
        await dances.create(_dance('mine', 'Dance other'));
        await difficultyLevels.delete(DifficultyLevel.advancedId, at: now);
        await difficultyLevels.delete(DifficultyLevel.intermediateId, at: now);
        final before = await rows();

        final archive = leveled(
          [
            DifficultyLevel.advanced,
            DifficultyLevel.intermediate,
            DifficultyLevel(id: 'unused', label: 'Unused', position: 4),
            DifficultyLevel(id: 'reimported', label: 'Reimported', position: 5),
          ],
          {
            'known': 'reimported',
            'known-2': DifficultyLevel.advancedId,
            'other': DifficultyLevel.intermediateId,
          },
        );
        final plan = await importer.plan(encodeArchive(archive));
        final session = await importer.commit(
          plan,
          archive,
          now: now,
          newId: sequentialIds('second'),
          resolutions: {2: DedupeResolution.skip()},
        );

        expect(
          [for (final record in session.danceSession.records) record.action],
          [CommitAction.reimport, CommitAction.reimport, CommitAction.skip],
        );
        expect(await dances.listAll(), hasLength(3));
        expect(await rows(), before);
      },
    );

    test('a level only a failed row needed is taken back', () async {
      final failing = CompendiumArchiveImporter(
        ImportPipeline(_FailingCreateRepository(db, 'Dance b'), choreographers),
        programs,
        venues,
        repositories: repositories,
        difficultyLevels: difficultyLevels,
      );
      await difficultyLevels.delete(DifficultyLevel.advancedId, at: now);
      final archive = leveled(
        [
          DifficultyLevel(id: 'kept', label: 'Kept', position: 4),
          DifficultyLevel(id: 'dropped', label: 'Dropped', position: 5),
          DifficultyLevel.advanced,
        ],
        {'a': 'kept', 'b': 'dropped'},
      );
      final withFailedRestore = CompendiumArchive(
        exportedAt: now,
        difficultyLevels: archive.difficultyLevels,
        dances: [
          ...archive.dances,
          _dance(
            'c',
            'Dance b',
          ).copyWith(difficultyLevelId: DifficultyLevel.advancedId),
        ],
      );

      final plan = await failing.plan(encodeArchive(withFailedRestore));
      final result = await failing.commit(
        plan,
        withFailedRestore,
        now: now,
        newId: sequentialIds('new'),
      );

      expect([for (final d in await dances.listAll()) d.title], ['Dance a']);
      expect(await difficultyLevels.getById('kept'), isNotNull);
      expect(await difficultyLevels.getById('dropped'), isNull);
      expect(
        await difficultyLevels.getById(DifficultyLevel.advancedId),
        isNull,
      );
      expect(result.insertedDifficultyLevelIds, ['kept']);
      expect(result.restoredDifficultyLevelIds, isEmpty);
    });

    test('a deleted level comes back under the receiver\'s own name, and undo '
        'deletes it again', () async {
      final mine = DifficultyLevel.advanced.copyWith(label: 'Hard');
      await difficultyLevels.upsert(mine);
      await difficultyLevels.delete(mine.id, at: now);

      final result = await receive(
        leveled([DifficultyLevel.advanced], {'a': DifficultyLevel.advancedId}),
      );
      expect(await difficultyLevels.getById(mine.id), mine);
      expect(await levelOf('Dance a'), mine.id);
      expect(result.restoredDifficultyLevelIds, [mine.id]);

      await importer.undo(
        result,
        now: () => now.add(const Duration(minutes: 1)),
      );
      expect(await dances.listAll(), isEmpty);
      expect(await difficultyLevels.getById(mine.id), isNull);
      final row = (await difficultyLevels.listAllWithDeleted()).singleWhere(
        (item) => item.level.id == mine.id,
      );
      expect(row, (level: mine, deleted: true));
    });

    test('a new level goes after a level the same file restores', () async {
      final last = DifficultyLevel(id: 'mine', label: 'Mine', position: 9);
      await difficultyLevels.upsert(last);
      await difficultyLevels.delete(last.id, at: now);
      await receive(
        leveled(
          [DifficultyLevel(id: 'club', label: 'Club', position: 0), last],
          {'a': 'club', 'b': last.id},
        ),
      );
      final after = await difficultyLevels.listAll();
      expect([for (final level in after.skip(3)) level.id], ['mine', 'club']);
      expect(after.last.position, greaterThan(last.position));
    });

    test('of two rows linked to one dance, only the level it ends at is '
        'kept', () async {
      await dances.create(_dance('mine', 'Dance mine'));
      await difficultyLevels.delete(DifficultyLevel.advancedId, at: now);
      final archive = CompendiumArchive(
        exportedAt: now,
        difficultyLevels: [
          DifficultyLevel(id: 'l1', label: 'One', position: 3),
          DifficultyLevel.advanced,
          DifficultyLevel(id: 'l2', label: 'Two', position: 4),
        ],
        dances: [
          for (final level in ['l1', DifficultyLevel.advancedId, 'l2'])
            _dance(
              'at-$level',
              'Dance mine',
            ).copyWith(difficultyLevelId: level),
        ],
      );
      final plan = await importer.plan(encodeArchive(archive));
      final result = await importer.commit(
        plan,
        archive,
        now: now,
        newId: sequentialIds('new'),
        resolutions: {
          for (var i = 0; i < 3; i++) i: DedupeResolution.link('mine'),
        },
      );
      expect(await dances.listAll(), hasLength(1));
      expect(await levelOf('Dance mine'), 'l2');
      expect(await difficultyLevels.getById('l1'), isNull);
      expect(
        await difficultyLevels.getById(DifficultyLevel.advancedId),
        isNull,
      );
      expect(result.insertedDifficultyLevelIds, ['l2']);
      expect(result.restoredDifficultyLevelIds, isEmpty);
    });

    test(
      'levels that repeat a label within the file share one level',
      () async {
        final result = await receive(
          leveled(
            [
              DifficultyLevel(id: 'nfc', label: 'Caf\u00e9', position: 0),
              DifficultyLevel(id: 'nfd', label: 'Cafe\u0301', position: 1),
              DifficultyLevel(id: 'x1', label: 'X', position: 2),
              DifficultyLevel(id: 'x2', label: 'x', position: 3),
            ],
            {'a': 'nfc', 'b': 'nfd'},
          ),
        );
        expect(await levelOf('Dance a'), 'nfc');
        expect(await levelOf('Dance b'), 'nfc');
        expect(result.insertedDifficultyLevelIds, ['nfc']);
      },
    );

    test('a level at the highest position there is does not fail the '
        'import', () async {
      await difficultyLevels.upsert(
        DifficultyLevel(id: 'max', label: 'Max', position: 0x7fffffffffffffff),
      );
      await receive(
        leveled(
          [DifficultyLevel(id: 'club', label: 'Club', position: 0)],
          {'a': 'club'},
        ),
      );
      expect(await levelOf('Dance a'), 'club');
      // Nothing comes after it, so the two tie rather than the new one going
      // before.
      expect(
        (await difficultyLevels.getById('club'))!.position,
        0x7fffffffffffffff,
      );
    });

    test('a label both a live and a deleted level hold means the live '
        'one', () async {
      // The repository refuses the second of two such labels, but rows from
      // before labels were normalised can hold both spellings.
      for (final (id, label, position) in [
        ('gone-before', 'CAF\u00c9', 0),
        ('live', 'Caf\u00e9', 3),
        ('gone-after', 'Cafe\u0301', 9),
      ]) {
        await db.customStatement(
          'INSERT INTO difficulty_levels (id, label, position) VALUES (?, ?, ?)',
          [id, label, position],
        );
      }
      await difficultyLevels.delete('gone-before', at: now);
      await difficultyLevels.delete('gone-after', at: now);
      final before = await rows();
      await receive(
        leveled(
          [DifficultyLevel(id: 'theirs', label: 'caf\u00e9', position: 0)],
          {'a': 'theirs'},
        ),
      );
      expect(await rows(), before);
      expect(await levelOf('Dance a'), 'live');
    });

    test('two levels of the file that mean one deleted level restore it '
        'once', () async {
      await difficultyLevels.delete(DifficultyLevel.advancedId, at: now);
      final result = await receive(
        leveled(
          [
            DifficultyLevel.advanced.copyWith(label: 'Hard'),
            DifficultyLevel(id: 'theirs', label: 'Advanced', position: 3),
          ],
          {'a': DifficultyLevel.advancedId, 'b': 'theirs'},
        ),
      );
      expect(await levelOf('Dance a'), DifficultyLevel.advancedId);
      expect(await levelOf('Dance b'), DifficultyLevel.advancedId);
      expect(result.restoredDifficultyLevelIds, [DifficultyLevel.advancedId]);
    });

    test(
      'undo keeps an added or restored level a dance has since taken up',
      () async {
        await difficultyLevels.delete(DifficultyLevel.advancedId, at: now);
        final result = await receive(
          leveled(
            [
              DifficultyLevel.advanced,
              DifficultyLevel(id: 'club', label: 'Club', position: 3),
            ],
            {'a': DifficultyLevel.advancedId, 'b': 'club'},
          ),
        );
        await dances.create(
          _dance('mine-1', 'Mine 1').copyWith(difficultyLevelId: 'club'),
        );
        await dances.create(
          _dance(
            'mine-2',
            'Mine 2',
          ).copyWith(difficultyLevelId: DifficultyLevel.advancedId),
        );

        await importer.undo(result);

        expect(await difficultyLevels.getById('club'), isNotNull);
        expect(
          await difficultyLevels.getById(DifficultyLevel.advancedId),
          isNotNull,
        );
      },
    );

    test('a failure after the dances leaves the levels as they were', () async {
      await difficultyLevels.delete(DifficultyLevel.advancedId, at: now);
      final before = await difficultyLevels.listAllWithDeleted();
      final failing = CompendiumArchiveImporter(
        pipeline,
        _FailingSecondProgramCreateRepository(db),
        venues,
        repositories: repositories,
        difficultyLevels: difficultyLevels,
      );
      Program program(String id) => Program(
        id: id,
        title: id,
        slots: [ProgramSlot(id: 's-$id', position: 0, danceId: 'a')],
        createdAt: now,
        updatedAt: now,
      );
      final archive = leveled(
        [
          DifficultyLevel.advanced,
          DifficultyLevel(id: 'club', label: 'Club', position: 3),
        ],
        {'a': DifficultyLevel.advancedId, 'b': 'club'},
        programs: [program('p1'), program('p2')],
      );
      final plan = await failing.plan(encodeArchive(archive));

      await expectLater(
        failing.commit(plan, archive, now: now, newId: sequentialIds('new')),
        throwsStateError,
      );

      expect(await dances.listAll(), isEmpty);
      expect(await difficultyLevels.listAllWithDeleted(), before);
    });
  });

  test(
    'remaps slot dance references to the newly-committed dance ids',
    () async {
      final archive = _bundle();
      await importer.import(
        encodeArchive(archive),
        archive,
        now: now,
        newId: sequentialIds('new'),
        newSlotId: sequentialIds('slot'),
      );

      final program = (await programs.listAll()).single;
      final byTitle = {for (final d in await dances.listAll()) d.title: d.id};

      // Slot 0 -> Simplicity Swing's NEW id (not the original 'orig-d1').
      expect(program.slots[0].danceId, byTitle['Simplicity Swing']);
      expect(program.slots[0].danceId, isNot('orig-d1'));
      // Slot 2 (alt) -> Petronella's NEW id, structured fields preserved.
      expect(program.slots[2].danceId, byTitle['Petronella']);
      expect(program.slots[2].isAlt, isTrue);
      expect(program.slots[2].guestCaller, 'Bob');
      expect(program.slots[2].danceMinutes, 8);
    },
  );

  test('preserves slot order and note-only slots verbatim', () async {
    final archive = _bundle();
    await importer.import(
      encodeArchive(archive),
      archive,
      now: now,
      newId: sequentialIds('new'),
      newSlotId: sequentialIds('slot'),
    );

    final program = (await programs.listAll()).single;
    expect(program.slots, hasLength(4));
    expect(program.slots.map((s) => s.position), [0, 1, 2, 3]);
    // The note-only slot kept its text and carries no dance.
    expect(program.slots[1].danceId, isNull);
    expect(program.slots[1].text, 'Waltz break');
  });

  test('degrades an unresolved dance reference to a text placeholder', () async {
    final archive = _bundle();
    final result = await importer.import(
      encodeArchive(archive),
      archive,
      now: now,
      newId: sequentialIds('new'),
      newSlotId: sequentialIds('slot'),
    );

    final program = (await programs.listAll()).single;
    // Slot 3 referenced a dance not in the bundle -> kept as a placeholder note.
    expect(program.slots[3].danceId, isNull);
    expect(program.slots[3].text, contains('orig-missing'));
    expect(
      result.programIssues.any(
        (i) => i.code == 'archive_program_unresolved_dance',
      ),
      isTrue,
    );
  });

  test('re-receiving a program adds a new copy and leaves the caller\'s copy '
      'alone (F6)', () async {
    final archive = _bundle();
    final first = await importer.import(
      encodeArchive(archive),
      archive,
      now: now,
      newId: sequentialIds('first'),
      newSlotId: sequentialIds('firstslot'),
    );
    final mine = first.programs.single;
    final firstStamp = await programExistenceStamp(mine.id);

    // The caller makes the received program their own: dates it, marks a
    // slot performed, and edits its notes.
    final gig = DateTime.utc(2026, 8, 1, 20);
    final edited = mine.copyWith(
      eventDate: gig,
      notes: 'my notes',
      status: ProgramStatus.performed,
      slots: [
        mine.slots.first.copyWith(performedAt: gig),
        ...mine.slots.skip(1),
      ],
    );
    await programs.update(edited);

    // The sender then sends an updated version of the same program.
    final updatedArchive = CompendiumArchive(
      exportedAt: archive.exportedAt,
      dances: archive.dances,
      programs: [archive.programs.single.copyWith(title: 'Updated Fling')],
    );
    final result2 = await importer.import(
      encodeArchive(updatedArchive),
      updatedArchive,
      now: now.add(const Duration(days: 1)),
      newId: sequentialIds('second'),
      newSlotId: sequentialIds('secondslot'),
    );

    // Dances still dedupe...
    final titles = (await dances.listAll()).map((d) => d.title).toList();
    expect(titles.where((t) => t == 'Simplicity Swing'), hasLength(1));
    expect(titles.where((t) => t == 'Petronella'), hasLength(1));
    // ...but the program arrives as a new one beside the caller's.
    expect(result2.insertedProgramCount, 1);
    final copy = result2.programs.single;
    expect(copy.id, isNot(mine.id));
    expect(copy.title, 'Updated Fling');
    expect(await programs.listAll(), hasLength(2));

    final kept = (await programs.getById(mine.id))!;
    expect(kept.title, 'Spring Fling');
    expect(kept.eventDate, gig);
    expect(kept.notes, 'my notes');
    expect(kept.status, ProgramStatus.performed);
    expect(kept.slots.first.performedAt, gig);
    expect(
      await programExistenceStamp(mine.id),
      firstStamp,
      reason: 'the caller\'s copy is not written at all',
    );

    // Undo removes only the new copy.
    await importer.undo(result2);
    expect((await programs.listAll()).map((p) => p.id), [mine.id]);
  });

  test('re-receiving a program the caller deleted adds a new one and leaves '
      'the deleted one in Recently deleted', () async {
    final archive = _bundle();
    final first = await importer.import(
      encodeArchive(archive),
      archive,
      now: now,
      newId: sequentialIds('first'),
      newSlotId: sequentialIds('firstslot'),
    );
    final deletedId = first.programs.single.id;
    await programs.softDelete(deletedId, at: now.add(const Duration(days: 1)));
    final tombstone = await programExistenceStamp(deletedId);

    final second = await importer.import(
      encodeArchive(archive),
      archive,
      now: now.add(const Duration(days: 2)),
      newId: sequentialIds('second'),
      newSlotId: sequentialIds('secondslot'),
    );

    final live = await programs.listAll();
    expect(live.map((p) => p.id), [second.programs.single.id]);
    expect(second.programs.single.id, isNot(deletedId));
    final stillDeleted = await programs.getById(
      deletedId,
      includeDeleted: true,
    );
    expect(stillDeleted!.deletedAt, isNotNull);
    expect(await programExistenceStamp(deletedId), tombstone);

    await importer.undo(second);
    expect(await programs.listAll(), isEmpty);
    expect(
      (await programs.getById(deletedId, includeDeleted: true))!.deletedAt,
      isNotNull,
    );
  });

  test(
    'a later program failure removes the programs inserted before it',
    () async {
      final archive = _bundle();
      final secondProgram = Program(
        id: 'orig-p2',
        title: 'Second Fling',
        slots: [ProgramSlot(id: 'orig-sl5', position: 0, danceId: 'orig-d1')],
        createdAt: DateTime.utc(2026, 4, 2),
        updatedAt: DateTime.utc(2026, 4, 2),
      );
      final twoPrograms = CompendiumArchive(
        exportedAt: archive.exportedAt,
        dances: archive.dances,
        programs: [archive.programs.single, secondProgram],
      );
      final failing = _FailingSecondProgramCreateRepository(db);
      final rollbackImporter = CompendiumArchiveImporter(
        ImportPipeline(
          DanceRepository(db, contraTaxonomy),
          ChoreographerRepository(db),
        ),
        failing,
        venues,
        repositories: repositories,
      );
      await expectLater(
        rollbackImporter.import(
          encodeArchive(twoPrograms),
          twoPrograms,
          now: now,
          newId: sequentialIds('new'),
          newSlotId: sequentialIds('slot'),
        ),
        throwsA(isA<StateError>()),
      );

      expect(await programs.listAll(includeDeleted: true), isEmpty);
      expect(await dances.listAll(), isEmpty);
    },
  );

  test('undo reverts the imported program and dances', () async {
    final archive = _bundle();
    final result = await importer.import(
      encodeArchive(archive),
      archive,
      now: now,
      newId: sequentialIds('new'),
      newSlotId: sequentialIds('slot'),
    );

    expect(await programs.listAll(), hasLength(1));
    await importer.undo(result);

    expect(await programs.listAll(), isEmpty);
    expect(await dances.listAll(), isEmpty);
    // Idempotent.
    await importer.undo(result);
    expect(await programs.listAll(), isEmpty);
  });

  test(
    'a crafted archive with duplicate program ids collapses to one program',
    () async {
      // Untrusted input: two programs sharing the same id (=> same provenance
      // externalId) within a single bundle must not insert twice.
      final d1 = _dance('orig-d1', 'Simplicity Swing');
      Program dup(String title) => Program(
        id: 'orig-dup',
        title: title,
        status: ProgramStatus.draft,
        slots: [ProgramSlot(id: 'sl-$title', position: 0, danceId: 'orig-d1')],
        createdAt: DateTime.utc(2026, 4, 1),
        updatedAt: DateTime.utc(2026, 4, 1),
      );
      final archive = CompendiumArchive(
        exportedAt: DateTime.utc(2026, 7, 15),
        dances: [d1],
        programs: [dup('First'), dup('Second')],
      );

      final result = await importer.import(
        encodeArchive(archive),
        archive,
        now: now,
        newId: sequentialIds('new'),
        newSlotId: sequentialIds('slot'),
      );

      // Exactly one program persisted, carrying the last-seen state.
      final all = await programs.listAll();
      expect(all, hasLength(1));
      expect(all.single.title, 'Second');
      expect(result.programs, hasLength(1));
      expect(result.insertedProgramCount, 1);

      // Undo removes it cleanly (the second occurrence was an in-commit update
      // of our own insert).
      await importer.undo(result);
      expect(await programs.listAll(), isEmpty);
    },
  );

  test('a re-import that repeats an existing externalId adds one new program '
      'and leaves the existing one alone', () async {
    // First import establishes a program in the DB (externalId "orig-dup").
    final d1 = _dance('orig-d1', 'Simplicity Swing');
    Program variant(String title) => Program(
      id: 'orig-dup',
      title: title,
      notes: title == 'Original' ? 'keep me' : 'edited notes',
      status: ProgramStatus.draft,
      slots: [ProgramSlot(id: 'sl-$title', position: 0, danceId: 'orig-d1')],
      createdAt: DateTime.utc(2026, 4, 1),
      updatedAt: DateTime.utc(2026, 4, 1),
    );
    final first = CompendiumArchive(
      exportedAt: DateTime.utc(2026, 7, 15),
      dances: [d1],
      programs: [variant('Original')],
    );
    await importer.import(
      encodeArchive(first),
      first,
      now: now,
      newId: sequentialIds('first'),
      newSlotId: sequentialIds('firstslot'),
    );
    final preImport = (await programs.listAll()).single;

    // Re-import: an (untrusted) archive that repeats the SAME externalId twice.
    final second = CompendiumArchive(
      exportedAt: DateTime.utc(2026, 7, 16),
      dances: [d1],
      programs: [variant('Edited A'), variant('Edited B')],
    );
    final result2 = await importer.import(
      encodeArchive(second),
      second,
      now: now.add(const Duration(days: 1)),
      newId: sequentialIds('second'),
      newSlotId: sequentialIds('secondslot'),
    );

    // The repeat collapses to one new program carrying the last-seen state;
    // the existing program is untouched.
    expect(result2.insertedProgramCount, 1);
    expect(result2.programs.single.title, 'Edited B');
    final all = await programs.listAll();
    expect(all, hasLength(2));
    final kept = all.singleWhere((p) => p.id == preImport.id);
    expect(kept.title, 'Original');
    expect(kept.notes, 'keep me');

    await importer.undo(result2);
    final restored = (await programs.listAll()).single;
    expect(restored.id, preImport.id);
    expect(restored.title, 'Original');
  });

  test(
    'imports carry every program time, Arrive by included (#2350)',
    () async {
      final archive = CompendiumArchive(
        exportedAt: DateTime.utc(2026, 7, 15),
        programs: [
          Program(
            id: 'orig-times',
            title: 'Spring Fling',
            eventDate: DateTime.utc(2026, 5, 1),
            startMinute: 1170,
            endMinute: 1350,
            lessonMinute: 1140,
            arrivalMinute: 1110,
            createdAt: DateTime.utc(2026, 4, 1),
            updatedAt: DateTime.utc(2026, 4, 1),
          ),
        ],
      );
      await importer.import(
        encodeArchive(archive),
        archive,
        now: now,
        newId: sequentialIds('first'),
        newSlotId: sequentialIds('first-slot'),
      );
      final loaded = (await programs.listAll()).single;
      expect(loaded.startMinute, 1170);
      expect(loaded.endMinute, 1350);
      expect(loaded.lessonMinute, 1140);
      expect(loaded.arrivalMinute, 1110);
      // The sender's date is still cleared; only the schedule travels.
      expect(loaded.eventDate, isNull);
    },
  );

  test('unresolved dance placeholder preserves any existing note', () async {
    final program = Program(
      id: 'orig-p1',
      title: 'Spring Fling',
      status: ProgramStatus.draft,
      slots: [
        ProgramSlot(
          id: 'orig-sl1',
          position: 0,
          danceId: 'orig-missing',
          text: 'Caller intro',
        ),
      ],
      createdAt: DateTime.utc(2026, 4, 1),
      updatedAt: DateTime.utc(2026, 4, 1),
    );
    final archive = CompendiumArchive(
      exportedAt: DateTime.utc(2026, 7, 15),
      dances: const [],
      programs: [program],
    );

    await importer.import(
      encodeArchive(archive),
      archive,
      now: now,
      newId: sequentialIds('new'),
      newSlotId: sequentialIds('slot'),
    );

    final slot = (await programs.listAll()).single.slots.single;
    expect(slot.danceId, isNull);
    // Original note kept AND the failed reference surfaced.
    expect(slot.text, contains('Caller intro'));
    expect(slot.text, contains('orig-missing'));
  });

  group('ambiguous share-receive dances resolve instead of skipping', () {
    test(
      'links each ambiguous dance to the receiver\'s identical existing copy — '
      'no duplicate, every slot resolves',
      () async {
        // The receiver already holds independent copies (different ids, NO
        // shared externalId) with IDENTICAL content to the bundle's dances.
        final figs1 = [
          _fig('balance_and_swing', beats: 16),
          _fig('circle_left'),
        ];
        final figs2 = [_fig('petronella_turn'), _fig('balance_and_swing')];
        await dances.create(
          _danceWith('recv-d1', 'Simplicity Swing', figures: figs1),
        );
        await dances.create(
          _danceWith('recv-d2', 'Petronella', figures: figs2),
        );

        final archive = CompendiumArchive(
          exportedAt: DateTime.utc(2026, 7, 15),
          dances: [
            _danceWith('orig-d1', 'Simplicity Swing', figures: figs1),
            _danceWith('orig-d2', 'Petronella', figures: figs2),
          ],
          programs: [
            Program(
              id: 'orig-p1',
              title: 'Spring Fling',
              status: ProgramStatus.draft,
              slots: [
                ProgramSlot(id: 'orig-sl1', position: 0, danceId: 'orig-d1'),
                ProgramSlot(id: 'orig-sl2', position: 1, danceId: 'orig-d2'),
              ],
              createdAt: DateTime.utc(2026, 4, 1),
              updatedAt: DateTime.utc(2026, 4, 1),
            ),
          ],
        );

        final result = await importer.import(
          encodeArchive(archive),
          archive,
          now: now,
          newId: sequentialIds('new'),
          newSlotId: sequentialIds('slot'),
        );

        // No new duplicates: still exactly the two existing copies.
        final all = await dances.listAll();
        expect(all, hasLength(2));
        expect(all.where((d) => d.title == 'Simplicity Swing'), hasLength(1));
        expect(all.where((d) => d.title == 'Petronella'), hasLength(1));

        // Both slots resolve to the EXISTING (linked) dance ids.
        final program = (await programs.listAll()).single;
        expect(program.slots[0].danceId, 'recv-d1');
        expect(program.slots[1].danceId, 'recv-d2');
        expect(program.slots.every((s) => s.danceId != null), isTrue);

        // No "Dance not imported" placeholders/issues.
        expect(
          result.programIssues.where(
            (i) => i.code == 'archive_program_unresolved_dance',
          ),
          isEmpty,
        );
      },
    );

    test(
      'imports a same-title but different-content dance as a duplicate — never '
      'mis-linked to the different existing dance',
      () async {
        await dances.create(
          _danceWith(
            'recv-x',
            'Simplicity Swing',
            figures: [_fig('circle_left'), _fig('do_si_do')],
          ),
        );

        final archive = CompendiumArchive(
          exportedAt: DateTime.utc(2026, 7, 15),
          dances: [
            _danceWith(
              'orig-d1',
              'Simplicity Swing',
              figures: [_fig('balance_and_swing', beats: 16)],
            ),
          ],
          programs: [_programRef('orig-d1')],
        );

        final result = await importer.import(
          encodeArchive(archive),
          archive,
          now: now,
          newId: sequentialIds('new'),
          newSlotId: sequentialIds('slot'),
        );

        // Two dances now share the title: the existing one + the new import.
        final all = await dances.listAll();
        expect(all.where((d) => d.title == 'Simplicity Swing'), hasLength(2));

        // The slot resolves to the NEWLY imported dance, not the different
        // existing one — and is a real dance reference, not a placeholder note.
        final slot = (await programs.listAll()).single.slots.single;
        expect(slot.danceId, isNotNull);
        expect(slot.danceId, isNot('recv-x'));
        expect(slot.text, isNull);
        expect(
          result.programIssues.where(
            (i) => i.code == 'archive_program_unresolved_dance',
          ),
          isEmpty,
        );
      },
    );

    test(
      'links on matching normalized title + author-set even when content differs',
      () async {
        // ignore: unused_result
        await choreographers.upsert(Choreographer(id: 'alice', name: 'Alice'));
        await dances.create(
          _danceWith(
            'recv-d1',
            'Simplicity Swing',
            authorIds: ['alice'],
            figures: [_fig('circle_left')],
          ),
        );

        final archive = CompendiumArchive(
          exportedAt: DateTime.utc(2026, 7, 15),
          choreographers: [Choreographer(id: 'alice', name: 'Alice')],
          dances: [
            _danceWith(
              'orig-d1',
              'Simplicity Swing',
              authorIds: ['alice'],
              figures: [_fig('do_si_do')],
            ),
          ],
          programs: [_programRef('orig-d1')],
        );

        final result = await importer.import(
          encodeArchive(archive),
          archive,
          now: now,
          newId: sequentialIds('new'),
          newSlotId: sequentialIds('slot'),
        );

        // Linked onto the existing dance despite the differing figures.
        final all = await dances.listAll();
        expect(all.where((d) => d.title == 'Simplicity Swing'), hasLength(1));
        expect(
          (await programs.listAll()).single.slots.single.danceId,
          'recv-d1',
        );
        expect(
          result.programIssues.where(
            (i) => i.code == 'archive_program_unresolved_dance',
          ),
          isEmpty,
        );
      },
    );

    test(
      'a same-title dance with a DIFFERENT author and content is duplicated, '
      'not mis-linked',
      () async {
        // ignore: unused_result
        await choreographers.upsert(Choreographer(id: 'alice', name: 'Alice'));
        // 'bob' exists on the receiver so the new duplicate\'s author FK holds.
        // ignore: unused_result
        await choreographers.upsert(Choreographer(id: 'bob', name: 'Bob'));
        await dances.create(
          _danceWith(
            'recv-d1',
            'Simplicity Swing',
            authorIds: ['alice'],
            figures: [_fig('circle_left')],
          ),
        );

        final archive = CompendiumArchive(
          exportedAt: DateTime.utc(2026, 7, 15),
          choreographers: [Choreographer(id: 'bob', name: 'Bob')],
          dances: [
            _danceWith(
              'orig-d1',
              'Simplicity Swing',
              authorIds: ['bob'],
              figures: [_fig('do_si_do')],
            ),
          ],
          programs: [_programRef('orig-d1')],
        );

        final result = await importer.import(
          encodeArchive(archive),
          archive,
          now: now,
          newId: sequentialIds('new'),
          newSlotId: sequentialIds('slot'),
        );

        // A distinct dance sharing only the title -> duplicated, not linked.
        final all = await dances.listAll();
        expect(all.where((d) => d.title == 'Simplicity Swing'), hasLength(2));
        final slot = (await programs.listAll()).single.slots.single;
        expect(slot.danceId, isNotNull);
        expect(slot.danceId, isNot('recv-d1'));
        expect(
          result.programIssues.where(
            (i) => i.code == 'archive_program_unresolved_dance',
          ),
          isEmpty,
        );
      },
    );

    test(
      'an exact (source, externalId) match still reimports in place — untouched '
      'by auto-resolution',
      () async {
        // A dance previously received from a bundle carries (json, <origId>)
        // provenance; re-receiving it is an exact reimport, not an ambiguity.
        await dances.create(
          _danceWith(
            'recv-1',
            'Petronella',
            provenance: Provenance(
              source: ProvenanceSource.json,
              externalId: 'orig-d1',
              importedAt: DateTime.utc(2026, 1, 1),
            ),
          ),
        );

        final archive = CompendiumArchive(
          exportedAt: DateTime.utc(2026, 7, 15),
          dances: [_danceWith('orig-d1', 'Petronella')],
          programs: [_programRef('orig-d1')],
        );

        final result = await importer.import(
          encodeArchive(archive),
          archive,
          now: now,
          newId: sequentialIds('new'),
          newSlotId: sequentialIds('slot'),
        );

        // Reimported onto the existing dance; no duplicate; slot resolves to it.
        expect((await dances.listAll()), hasLength(1));
        expect(
          (await programs.listAll()).single.slots.single.danceId,
          'recv-1',
        );
        expect(
          result.programIssues.where(
            (i) => i.code == 'archive_program_unresolved_dance',
          ),
          isEmpty,
        );
      },
    );

    test('a genuinely missing dance (not in the bundle) still degrades to a '
        'placeholder + issue', () async {
      final archive = CompendiumArchive(
        exportedAt: DateTime.utc(2026, 7, 15),
        dances: const [],
        programs: [_programRef('orig-absent')],
      );

      final result = await importer.import(
        encodeArchive(archive),
        archive,
        now: now,
        newId: sequentialIds('new'),
        newSlotId: sequentialIds('slot'),
      );

      final slot = (await programs.listAll()).single.slots.single;
      expect(slot.danceId, isNull);
      expect(slot.text, contains('orig-absent'));
      expect(
        result.programIssues.any(
          (i) => i.code == 'archive_program_unresolved_dance',
        ),
        isTrue,
      );
    });
  });

  group('upstream provenance ids are namespaced by their source', () {
    Provenance upstream(ProvenanceSource source) => Provenance(
      source: source,
      externalId: '457',
      importedAt: DateTime.utc(2026, 1, 1),
    );

    test('two bundled dances whose upstream sources share an id land as two '
        'dances, and each slot resolves to its own', () async {
      // The sender pulled ContraDB #457 and The Caller's Box #457 — two
      // unrelated dances that happen to share a small sequential id — and
      // programmed both. Keyed on the bare upstream id they collide inside
      // the bundle, and the original-id correlation is last-wins, so the
      // first slot silently pointed at the second dance.
      final archive = CompendiumArchive(
        exportedAt: DateTime.utc(2026, 7, 15),
        dances: [
          _danceWith(
            'orig-d1',
            'Contra Four Fifty-Seven',
            provenance: upstream(ProvenanceSource.contradb),
          ),
          _danceWith(
            'orig-d2',
            'Box Four Fifty-Seven',
            provenance: upstream(ProvenanceSource.callersbox),
          ),
        ],
        programs: [
          Program(
            id: 'orig-p1',
            title: 'Spring Fling',
            status: ProgramStatus.draft,
            slots: [
              ProgramSlot(id: 'orig-sl1', position: 0, danceId: 'orig-d1'),
              ProgramSlot(id: 'orig-sl2', position: 1, danceId: 'orig-d2'),
            ],
            createdAt: DateTime.utc(2026, 4, 1),
            updatedAt: DateTime.utc(2026, 4, 1),
          ),
        ],
      );

      final result = await importer.import(
        encodeArchive(archive),
        archive,
        now: now,
        newId: sequentialIds('new'),
        newSlotId: sequentialIds('slot'),
      );

      final all = await dances.listAll();
      expect(
        all.map((d) => d.title),
        unorderedEquals(<String>[
          'Contra Four Fifty-Seven',
          'Box Four Fifty-Seven',
        ]),
      );
      final idByTitle = {for (final d in all) d.title: d.id};
      final slots = (await programs.listAll()).single.slots;
      expect(
        slots[0].danceId,
        idByTitle['Contra Four Fifty-Seven'],
        reason: 'the first slot must not silently follow the second dance',
      );
      expect(slots[1].danceId, idByTitle['Box Four Fifty-Seven']);
      expect(
        result.programIssues.where(
          (i) => i.code == 'archive_program_unresolved_dance',
        ),
        isEmpty,
      );
      expect(
        all.map((d) => d.provenance?.externalId),
        unorderedEquals(<String>['contradb:457', 'callersbox:457']),
        reason: 'the receive key carries the upstream source',
      );
    });

    test('a dance the library received under the bare upstream id still '
        're-imports in place (legacy key fallback)', () async {
      // Received before the source namespace existed: stored as
      // (json, "457"). Re-receiving the same bundle must match it as a
      // reimport, not mint a duplicate.
      await dances.create(
        _danceWith(
          'recv-1',
          'Contra Four Fifty-Seven',
          provenance: Provenance(
            source: ProvenanceSource.json,
            externalId: '457',
            importedAt: DateTime.utc(2026, 1, 1),
          ),
        ),
      );
      final archive = CompendiumArchive(
        exportedAt: DateTime.utc(2026, 7, 15),
        dances: [
          _danceWith(
            'orig-d1',
            'Contra Four Fifty-Seven',
            provenance: upstream(ProvenanceSource.contradb),
          ),
        ],
        programs: [_programRef('orig-d1')],
      );

      final batch = await importer.plan(encodeArchive(archive));
      expect(batch.records.single.verdict.isReimport, isTrue);
      expect(batch.records.single.verdict.targetDanceId, 'recv-1');

      await importer.commit(
        batch,
        archive,
        now: now,
        newId: sequentialIds('new'),
        newSlotId: sequentialIds('slot'),
      );
      expect(await dances.listAll(), hasLength(1));
      expect((await programs.listAll()).single.slots.single.danceId, 'recv-1');
    });
  });

  // INTAKE-1, scenario B: a friend shares program A (dance d1 is new, so it
  // imports), then program B, which also uses d1. d1 now plans as a re-import
  // that the review defaults to Skip and leaves out of the commit, passing its
  // verdict's target instead. B's slot must link to the local d1, not become a
  // "Dance not imported" placeholder, and d1 must not be rewritten.
  test('a re-imported dance left out of the commit still links the slot of a '
      'program that uses it', () async {
    final now = DateTime.utc(2026, 7, 15);
    final first = CompendiumArchive(
      exportedAt: now,
      dances: [_dance('orig-d1', 'Shared Reel')],
      programs: [_programRef('orig-d1')],
    );
    await importer.import(
      encodeArchive(first),
      first,
      now: now,
      newId: sequentialIds('a'),
      newSlotId: sequentialIds('a-slot'),
    );
    final local = (await dances.listAll()).single;
    await dances.update(local.copyWith(title: 'My Shared Reel'));

    final second = CompendiumArchive(
      exportedAt: now,
      dances: [_dance('orig-d1', 'Shared Reel')],
      programs: [
        Program(
          id: 'orig-p2',
          title: 'Summer Social',
          slots: [ProgramSlot(id: 'orig-sl9', position: 0, danceId: 'orig-d1')],
          createdAt: DateTime.utc(2026, 5, 1),
          updatedAt: DateTime.utc(2026, 5, 1),
        ),
      ],
    );
    final batch = await importer.plan(encodeArchive(second));
    final row = batch.records.single;
    expect(row.verdict.targetDanceId, local.id);

    final result = await importer.commit(
      ImportBatchResult(records: const []),
      second,
      now: now,
      newId: sequentialIds('b'),
      newSlotId: sequentialIds('b-slot'),
      existingDanceIdByExternalId: {
        row.draft.raw.externalId!: row.verdict.targetDanceId!,
      },
    );

    final summer = result.programs.singleWhere(
      (p) => p.title == 'Summer Social',
    );
    expect(summer.slots.single.danceId, local.id);
    expect(summer.slots.single.text, isNull);
    expect(result.programIssues, isEmpty);
    expect((await dances.getById(local.id))!.title, 'My Shared Reel');
  });

  // INTAKE-6: a shared file opened in the review gets the caller's default
  // import tags on the dances it creates, as every other import screen route
  // does. A dance it updates keeps the tags it has.
  test('default import tags go on the dances a commit creates, not on one it '
      're-imports', () async {
    final tagId = await TagRepository(
      db,
    ).upsert(Tag(id: 'mine', name: 'Imported'));
    final first = CompendiumArchive(
      exportedAt: now,
      dances: [_dance('orig-d1', 'Simplicity Swing')],
    );
    await importer.import(
      encodeArchive(first),
      first,
      now: now,
      newId: sequentialIds('a'),
      newSlotId: sequentialIds('a-slot'),
    );
    final archive = _bundle();
    final batch = await importer.plan(encodeArchive(archive));
    expect(
      batch.records.map((r) => r.verdict.kind),
      containsAll([DedupeKind.reimport, DedupeKind.isNew]),
    );

    await importer.commit(
      batch,
      archive,
      now: now,
      newId: sequentialIds('b'),
      newSlotId: sequentialIds('b-slot'),
      defaultTagIds: [tagId],
    );

    final byTitle = {for (final d in await dances.listAll()) d.title: d};
    expect(byTitle['Petronella']!.tagIds, [tagId]);
    expect(byTitle['Simplicity Swing']!.tagIds, isEmpty);
  });

  group('venue wiring (community import path)', () {
    CompendiumArchive bundleWithVenue({
      String? programVenueId,
      List<Venue> venues = const [],
      bool? slotMarker = false,
    }) {
      final d1 = _dance('orig-d1', 'Simplicity Swing');
      final program = Program(
        id: 'orig-p1',
        title: 'Spring Fling',
        venueId: programVenueId,
        status: ProgramStatus.draft,
        slots: [
          ProgramSlot(
            id: 'orig-sl1',
            position: 0,
            danceId: 'orig-d1',
            isPurgedDance: slotMarker,
          ),
        ],
        createdAt: DateTime.utc(2026, 4, 1),
        updatedAt: DateTime.utc(2026, 4, 1),
      );
      return CompendiumArchive(
        exportedAt: DateTime.utc(2026, 7, 15),
        dances: [d1],
        programs: [program],
        venues: venues,
      );
    }

    Future<CompendiumArchiveImportResult> run(CompendiumArchive archive) =>
        importer.import(
          encodeArchive(archive),
          archive,
          now: now,
          newId: sequentialIds('new'),
          newSlotId: sequentialIds('slot'),
        );

    test('persists bundled venues and remaps the program venueId', () async {
      final archive = bundleWithVenue(
        programVenueId: 'orig-v1',
        venues: [
          Venue(id: 'orig-v1', name: 'Guiding Star Grange', city: 'Greenfield'),
          Venue(id: 'orig-v2', name: 'Town Hall'),
        ],
      );
      final result = await run(archive);

      final allVenues = await venues.listAll();
      expect(
        allVenues.map((v) => v.name),
        containsAll(<String>['Guiding Star Grange', 'Town Hall']),
      );
      expect(result.insertedVenueCount, 2);

      final program = (await programs.listAll()).single;
      // The link is remapped to the newly-inserted venue, never the untrusted
      // bundle id (which could otherwise clobber an existing venue).
      expect(program.venueId, isNotNull);
      expect(program.venueId, isNot('orig-v1'));
      final linked = await venues.getById(program.venueId!);
      expect(linked, isNotNull);
      expect(linked!.name, 'Guiding Star Grange');
      // The address stays behind (#3231).
      expect(linked.city, isNull);
    });

    test(
      'does not overwrite an existing venue that shares the bundle id',
      () async {
        // A venue the receiver already holds under the same id the (untrusted)
        // bundle reuses must survive untouched — the import inserts a fresh copy.
        await venues.upsert(
          Venue(id: 'orig-v1', name: 'Receiver Hall', city: 'Local'),
        );
        final archive = bundleWithVenue(
          programVenueId: 'orig-v1',
          venues: [Venue(id: 'orig-v1', name: 'Bundle Grange')],
        );
        await run(archive);

        final existing = await venues.getById('orig-v1');
        expect(existing?.name, 'Receiver Hall');
        // A distinct new venue was inserted for the bundle's record.
        expect(
          (await venues.listAll()).map((v) => v.name),
          containsAll(<String>['Receiver Hall', 'Bundle Grange']),
        );
      },
    );

    test(
      'nulls a program venueId absent from the bundle (dangling ref)',
      () async {
        final archive = bundleWithVenue(
          programVenueId: 'orig-missing',
          venues: [Venue(id: 'orig-v2', name: 'Town Hall')],
        );
        final result = await run(archive);

        final program = (await programs.listAll()).single;
        // OWASP: an unresolvable reference is nulled, never persisted dangling.
        expect(program.venueId, isNull);
        // The drop is surfaced as a non-fatal issue, not silently swallowed.
        expect(
          result.programIssues.map((i) => i.code),
          contains('archive_program_unresolved_venue'),
        );
        // The unrelated bundled venue still landed.
        expect((await venues.listAll()).map((v) => v.name), ['Town Hall']);
      },
    );

    test('a legacy bundle with no venues imports cleanly', () async {
      final result = await run(bundleWithVenue());

      expect(await venues.listAll(), isEmpty);
      expect(result.insertedVenueCount, 0);
      expect((await programs.listAll()).single.venueId, isNull);
    });

    test('undo removes the venues the import inserted', () async {
      final archive = bundleWithVenue(
        programVenueId: 'orig-v1',
        venues: [Venue(id: 'orig-v1', name: 'Guiding Star Grange')],
      );
      final result = await run(archive);
      expect(await venues.listAll(), hasLength(1));

      await importer.undo(result);
      expect(await venues.listAll(), isEmpty);
      expect(await programs.listAll(), isEmpty);
      // Idempotent — a second undo is a no-op.
      await importer.undo(result);
      expect(await venues.listAll(), isEmpty);
    });

    test('undo retains an imported venue a surviving program references', () async {
      // After a successful import a user program can link to an imported venue.
      // Undo must NOT hard-delete that venue out from under the survivor (which
      // would orphan its venueId); the guarded delete retains it.
      final archive = bundleWithVenue(
        programVenueId: 'orig-v1',
        venues: [Venue(id: 'orig-v1', name: 'Guiding Star Grange')],
      );
      final result = await run(archive);
      final importedVenueId = (await venues.listAll()).single.id;

      await programs.create(
        Program(
          id: 'user-p1',
          title: 'Local Dance',
          venueId: importedVenueId,
          status: ProgramStatus.draft,
          slots: const [],
          createdAt: DateTime.utc(2026, 5, 1),
          updatedAt: DateTime.utc(2026, 5, 1),
        ),
      );

      await importer.undo(result);

      // The imported program is reverted, but the venue survives because the
      // user program still references it — no dangling venueId.
      final survivor = await programs.getById('user-p1');
      expect(survivor, isNotNull);
      expect(survivor!.venueId, importedVenueId);
      expect(await venues.getById(importedVenueId), isNotNull);
    });

    test(
      'undo retains an imported venue a TOMBSTONED program references (#1357)',
      () async {
        // The same scenario, except the surviving program has since been
        // soft-deleted. `programs.venue_id` is not a foreign key, so a
        // tombstoned program keeps it, and the venue is user-visible data on
        // that program — restoring it with the venue erased would show a
        // program pointing at a row that no longer exists.
        //
        // Undo used to call `VenueRepository.delete(permanent: true)`, whose
        // guard #1328 narrowed to live programs, so the tombstoned program did
        // not hold the venue back and it was erased. Undo now calls
        // `hardDelete`, where the retention rule (sync-spec §3.1) lives.
        final archive = bundleWithVenue(
          programVenueId: 'orig-v1',
          venues: [Venue(id: 'orig-v1', name: 'Guiding Star Grange')],
        );
        final result = await run(archive);
        final importedVenueId = (await venues.listAll()).single.id;

        await programs.create(
          Program(
            id: 'user-p1',
            title: 'Local Dance',
            venueId: importedVenueId,
            status: ProgramStatus.draft,
            slots: const [],
            createdAt: DateTime.utc(2026, 5, 1),
            updatedAt: DateTime.utc(2026, 5, 1),
          ),
        );
        await programs.softDelete('user-p1', at: DateTime.utc(2026, 5, 2));

        await importer.undo(result);

        final tombstoned = await programs.getById(
          'user-p1',
          includeDeleted: true,
        );
        expect(tombstoned, isNotNull);
        expect(tombstoned!.deletedAt, isNotNull);
        expect(
          tombstoned.venueId,
          importedVenueId,
          reason: 'the tombstoned program still names the venue',
        );
        expect(
          await venues.getById(importedVenueId),
          isNotNull,
          reason: 'so undo must not erase it',
        );
      },
    );

    test('collapses duplicate venue ids within one bundle (no orphan)', () async {
      // Untrusted input: two venue entries sharing the same original id must
      // collapse to a single minted row (last-seen content wins), never leaving
      // an orphaned extra venue.
      final archive = bundleWithVenue(
        programVenueId: 'orig-v1',
        venues: [
          Venue(id: 'orig-v1', name: 'First Name'),
          Venue(id: 'orig-v1', name: 'Second Name'),
        ],
      );
      final result = await run(archive);

      final all = await venues.listAll();
      expect(all, hasLength(1));
      expect(all.single.name, 'Second Name');
      expect(result.insertedVenueCount, 1);
      expect((await programs.listAll()).single.venueId, all.single.id);
    });

    test(
      're-importing a strong-key venue dedupes — no duplicate (#456)',
      () async {
        // Regression for #456: a strong-key venue (name + a locating field) is
        // matched on re-import (by provenance since #899, as the address is not
        // stored), so the second import mints ZERO venues and points the new program copy at the venue already
        // imported — no cross-import duplicate.
        final archive = bundleWithVenue(
          programVenueId: 'orig-v1',
          venues: [
            Venue(
              id: 'orig-v1',
              name: 'Guiding Star Grange',
              city: 'Greenfield',
            ),
          ],
        );
        final result1 = await importer.import(
          encodeArchive(archive),
          archive,
          now: now,
          newId: sequentialIds('first'),
          newSlotId: sequentialIds('firstslot'),
        );
        expect(result1.insertedVenueCount, 1);

        final result2 = await importer.import(
          encodeArchive(archive),
          archive,
          now: now.add(const Duration(days: 1)),
          newId: sequentialIds('second'),
          newSlotId: sequentialIds('secondslot'),
        );

        // The program arrives as a new copy (F6)...
        final programsAfter = await programs.listAll();
        expect(programsAfter, hasLength(2));
        expect(result2.insertedProgramCount, 1);
        // ...but the venue deduped: no new venue, one row total.
        expect(result2.insertedVenueCount, 0);
        final venuesAfter = await venues.listAll();
        expect(venuesAfter, hasLength(1));
        // Both programs link to that single existing venue.
        expect(
          programsAfter.map((p) => p.venueId),
          everyElement(venuesAfter.single.id),
        );
      },
    );

    test(
      're-importing a weak-key (name-only) venue dedupes by provenance (#899)',
      () async {
        // A name-only venue lacks the content fields for a fingerprint match, so
        // it cannot dedupe across senders. But re-importing the *same bundle* now
        // dedupes by provenance (issue #899): the first import stamps a
        // (source=json, externalId=orig-v1) provenance row, and the second import
        // finds it by exact-id lookup — no duplicate.
        final archive = bundleWithVenue(
          programVenueId: 'orig-v1',
          venues: [Venue(id: 'orig-v1', name: 'Town Hall')],
        );
        await importer.import(
          encodeArchive(archive),
          archive,
          now: now,
          newId: sequentialIds('first'),
          newSlotId: sequentialIds('firstslot'),
        );
        final result2 = await importer.import(
          encodeArchive(archive),
          archive,
          now: now.add(const Duration(days: 1)),
          newId: sequentialIds('second'),
          newSlotId: sequentialIds('secondslot'),
        );

        // Provenance match fires: no new venue minted on the re-import.
        expect(result2.insertedVenueCount, 0);
        expect(await venues.listAll(), hasLength(1));
      },
    );

    test('re-importing one hall listed under two ids adds no venue', () async {
      // The second id has no provenance row of its own, and the stored venue
      // has no address, so only the file's own addresses say they are one hall.
      final archive = bundleWithVenue(
        programVenueId: 'orig-v2',
        venues: [
          Venue(id: 'orig-v1', name: 'Town Hall', city: 'Amherst'),
          Venue(id: 'orig-v2', name: 'Town Hall', city: 'Amherst'),
        ],
      );
      expect((await run(archive)).insertedVenueCount, 1);
      final result = await importer.import(
        encodeArchive(archive),
        archive,
        now: now,
        newId: sequentialIds('second'),
        newSlotId: sequentialIds('secondslot'),
      );
      expect(result.insertedVenueCount, 0);
      final hall = (await venues.listAll()).single;
      expect(
        (await programs.listAll()).map((p) => p.venueId),
        everyElement(hall.id),
      );
    });

    test('a known hall is found whichever of its ids the file lists '
        'first', () async {
      await run(
        bundleWithVenue(
          programVenueId: 'orig-v5',
          venues: [Venue(id: 'orig-v5', name: 'Town Hall', city: 'Amherst')],
        ),
      );
      final hall = (await venues.listAll()).single;
      final archive = bundleWithVenue(
        programVenueId: 'orig-v3',
        venues: [
          Venue(id: 'orig-v3', name: 'Town Hall', city: 'Amherst'),
          Venue(id: 'orig-v5', name: 'Town Hall', city: 'Amherst'),
        ],
      );
      final result = await importer.import(
        encodeArchive(archive),
        archive,
        now: now,
        newId: sequentialIds('second'),
        newSlotId: sequentialIds('secondslot'),
      );
      expect(result.insertedVenueCount, 0);
      expect((await venues.listAll()).single, hall);
      expect(
        (await programs.listAll()).map((p) => p.venueId),
        everyElement(hall.id),
      );
    });

    test('a known id repeated with another address keeps the first', () async {
      await run(
        bundleWithVenue(
          programVenueId: 'orig-v1',
          venues: [Venue(id: 'orig-v1', name: 'Town Hall', city: 'Amherst')],
        ),
      );
      final known = (await venues.listAll()).single;
      final archive = bundleWithVenue(
        programVenueId: 'orig-v2',
        venues: [
          Venue(id: 'orig-v1', name: 'Town Hall', city: 'Amherst'),
          Venue(id: 'orig-v1', name: 'Town Hall', city: 'Greenfield'),
          Venue(id: 'orig-v2', name: 'Town Hall', city: 'Greenfield'),
          Venue(id: 'orig-v3', name: 'Town Hall', city: 'Amherst'),
        ],
      );
      final result = await importer.import(
        encodeArchive(archive),
        archive,
        now: now,
        newId: sequentialIds('second'),
        newSlotId: sequentialIds('secondslot'),
      );
      expect(result.insertedVenueCount, 1, reason: 'orig-v2, not orig-v3');
      final program = await programs.getById(result.insertedProgramIds.single);
      expect(program!.venueId, isNot(known.id));
    });

    test(
      'a known venue the sender renamed gives its address to no other id',
      () async {
        await run(
          bundleWithVenue(
            programVenueId: 'orig-v1',
            venues: [Venue(id: 'orig-v1', name: 'Town Hall', city: 'Amherst')],
          ),
        );
        final known = (await venues.listAll()).single;
        final archive = bundleWithVenue(
          programVenueId: 'orig-v2',
          venues: [
            Venue(id: 'orig-v1', name: 'Grange', city: 'Greenfield'),
            Venue(id: 'orig-v2', name: 'Town Hall', city: 'Greenfield'),
          ],
        );
        final result = await importer.import(
          encodeArchive(archive),
          archive,
          now: now,
          newId: sequentialIds('second'),
          newSlotId: sequentialIds('secondslot'),
        );
        expect(result.insertedVenueCount, 1);
        final program = await programs.getById(
          result.insertedProgramIds.single,
        );
        expect(program!.venueId, isNot(known.id));
      },
    );

    test('a venue is not taken for a known one the sender or the receiver has '
        'since made another hall', () async {
      Future<String> venueOfNewProgram(List<Venue> bundled, String ids) async {
        final archive = bundleWithVenue(
          programVenueId: 'orig-v2',
          venues: bundled,
        );
        final result = await importer.import(
          encodeArchive(archive),
          archive,
          now: now,
          newId: sequentialIds(ids),
          newSlotId: sequentialIds('$ids-slot'),
        );
        final program = await programs.getById(
          result.insertedProgramIds.single,
        );
        return (await venues.getById(program!.venueId!))!.name;
      }

      await run(
        bundleWithVenue(
          programVenueId: 'orig-v1',
          venues: [Venue(id: 'orig-v1', name: 'Town Hall', city: 'Amherst')],
        ),
      );
      // The sender made it another hall, and lists that hall twice.
      expect(
        await venueOfNewProgram([
          Venue(id: 'orig-v1', name: 'Grange', city: 'Greenfield'),
          Venue(id: 'orig-v2', name: 'Grange', city: 'Greenfield'),
        ], 'second'),
        'Grange',
      );

      // The receiver gave theirs another address.
      final mine = (await venues.listAll()).singleWhere(
        (v) => v.name == 'Town Hall',
      );
      await venues.upsert(mine.copyWith(city: 'Exampleton'));
      final archive = bundleWithVenue(
        programVenueId: 'orig-v3',
        venues: [
          Venue(id: 'orig-v1', name: 'Town Hall', city: 'Amherst'),
          Venue(id: 'orig-v3', name: 'Town Hall', city: 'Amherst'),
        ],
      );
      final result = await importer.import(
        encodeArchive(archive),
        archive,
        now: now,
        newId: sequentialIds('third'),
        newSlotId: sequentialIds('third-slot'),
      );
      final program = await programs.getById(result.insertedProgramIds.single);
      expect(program!.venueId, isNot(mine.id));
    });

    test(
      're-import restores an exact soft-deleted venue before linking',
      () async {
        final archive = bundleWithVenue(
          programVenueId: 'orig-v1',
          venues: [
            Venue(id: 'orig-v1', name: 'Town Hall', city: 'Amherst'),
            Venue(id: 'orig-v2', name: 'Town Hall', city: 'Amherst'),
          ],
        );
        final result1 = await run(archive);
        final deletedVenueId = (await venues.listAll()).single.id;

        // The venue delete guard counts soft-deleted programs too, so remove the
        // imported program before tombstoning the venue.
        await programs.hardDelete(result1.insertedProgramIds);
        await venues.delete(deletedVenueId);
        expect(await venues.getById(deletedVenueId), isNull);

        final result2 = await run(archive);

        expect(result2.insertedVenueCount, 0);
        final program = (await programs.listAll()).single;
        expect(program.venueId, deletedVenueId);
        expect(await venues.getById(deletedVenueId), isNotNull);
        expect(result2.restoredVenueIds, [deletedVenueId]);

        await importer.undo(result2);
        expect(await venues.getById(deletedVenueId), isNull);
      },
    );

    test('local-only venue with no provenance row is never matched by an '
        'incoming bundle id (no false provenance-match)', () async {
      // A locally-created venue (not imported from any bundle) has no
      // venue_provenance row. An incoming bundle that happens to carry the
      // same id string must NOT provenance-match it — the lookup is
      // keyed on rows that actually exist in venue_provenance, and a
      // locally-minted venue has none. The importer fresh-mints a new
      // venue for the bundle, leaving the local one untouched.
      //
      // This guards the "id collision by coincidence" hazard: a bundle
      // from an external sender might carry an id that matches a local
      // UUID by chance (unlikely) or, more critically, a malicious bundle
      // might replay a known local id to attempt a provenance shortcut.
      // Neither can fire without an actual provenance row in the DB.
      final localVenue = Venue(id: 'local-hall', name: 'Local Hall');
      await venues.upsert(localVenue);
      // That local venue has no provenance row, so a bundle arriving with
      // externalId 'local-hall' must NOT match it.
      final bundleWithLocalId = bundleWithVenue(
        programVenueId: 'local-hall',
        venues: [Venue(id: 'local-hall', name: 'Bundle Hall')],
      );
      final result = await importer.import(
        encodeArchive(bundleWithLocalId),
        bundleWithLocalId,
        now: now.add(const Duration(days: 2)),
        newId: sequentialIds('new'),
        newSlotId: sequentialIds('newslot'),
      );
      // A new venue was minted (the local venue has no provenance, so no
      // provenance match fires despite the id collision attempt).
      expect(result.insertedVenueCount, 1);
      final named = (await venues.listAll())
          .where((v) => v.name == 'Bundle Hall')
          .toList();
      expect(named, hasLength(1));
      expect(named.single.id, isNot('local-hall'));
    });

    test('dedupe never overwrites the matched venue\'s fields', () async {
      // The receiver already holds a venue; a later bundle carries a
      // fingerprint-equal venue with DIFFERENT contact/address2/notes. Matching
      // must repoint only — never mutate the existing record — preserving the
      // untrusted-bundle guarantee.
      await venues.upsert(
        Venue(
          id: 'local-v1',
          name: 'Guiding Star Grange',
          city: 'Greenfield',
          address2: 'Room A',
          contact1Name: 'Local Contact',
          notes: 'local notes',
        ),
      );
      final archive = bundleWithVenue(
        programVenueId: 'orig-v1',
        venues: [
          Venue(
            id: 'orig-v1',
            name: 'GUIDING STAR GRANGE', // case/space differences still match
            city: 'greenfield',
            address2: 'Basement',
            contact1Name: 'Bundle Contact',
            notes: 'bundle notes',
          ),
        ],
      );
      final result = await importer.import(
        encodeArchive(archive),
        archive,
        now: now,
        newId: sequentialIds('new'),
        newSlotId: sequentialIds('slot'),
      );

      expect(result.insertedVenueCount, 0);
      final all = await venues.listAll();
      expect(all, hasLength(1));
      final existing = all.single;
      expect(existing.id, 'local-v1');
      expect(existing.address2, 'Room A', reason: 'never overwritten');
      expect(
        existing.contact1Name,
        'Local Contact',
        reason: 'never overwritten',
      );
      expect(existing.notes, 'local notes', reason: 'never overwritten');
      expect((await programs.listAll()).single.venueId, 'local-v1');
    });

    test('an ambiguous fingerprint match fresh-mints (never guesses)', () async {
      // Two existing venues share a fingerprint (e.g. an earlier weak-key merge
      // was never applied). An incoming venue that fingerprint-equals both is
      // ambiguous, so the importer mints a fresh venue rather than guessing.
      await venues.upsert(
        Venue(id: 'local-a', name: 'Grange', city: 'Amherst'),
      );
      await venues.upsert(
        Venue(id: 'local-b', name: 'Grange', city: 'Amherst'),
      );
      final archive = bundleWithVenue(
        programVenueId: 'orig-v1',
        venues: [Venue(id: 'orig-v1', name: 'Grange', city: 'Amherst')],
      );
      final result = await importer.import(
        encodeArchive(archive),
        archive,
        now: now,
        newId: sequentialIds('new'),
        newSlotId: sequentialIds('slot'),
      );

      expect(result.insertedVenueCount, 1);
      final program = (await programs.listAll()).single;
      expect(program.venueId, isNot('local-a'));
      expect(program.venueId, isNot('local-b'));
      expect(await venues.listAll(), hasLength(3));
    });

    test(
      'two fingerprint-equal venues within one bundle collapse to one',
      () async {
        // Distinct original ids, identical descriptive fields: the first is
        // minted and folded into the index, so the second dedupes to it.
        final d1 = _dance('orig-d1', 'Simplicity Swing');
        final pA = Program(
          id: 'orig-pA',
          title: 'A',
          venueId: 'orig-v1',
          status: ProgramStatus.draft,
          slots: [ProgramSlot(id: 'orig-slA', position: 0, danceId: 'orig-d1')],
          createdAt: DateTime.utc(2026, 4, 1),
          updatedAt: DateTime.utc(2026, 4, 1),
        );
        final pB = Program(
          id: 'orig-pB',
          title: 'B',
          venueId: 'orig-v2',
          status: ProgramStatus.draft,
          slots: [ProgramSlot(id: 'orig-slB', position: 0, danceId: 'orig-d1')],
          createdAt: DateTime.utc(2026, 4, 1),
          updatedAt: DateTime.utc(2026, 4, 1),
        );
        final archive = CompendiumArchive(
          exportedAt: DateTime.utc(2026, 7, 15),
          dances: [d1],
          programs: [pA, pB],
          venues: [
            Venue(
              id: 'orig-v1',
              name: 'Guiding Star Grange',
              city: 'Greenfield',
            ),
            Venue(
              id: 'orig-v2',
              name: 'Guiding Star Grange',
              city: 'Greenfield',
            ),
          ],
        );
        final result = await importer.import(
          encodeArchive(archive),
          archive,
          now: now,
          newId: sequentialIds('new'),
          newSlotId: sequentialIds('slot'),
        );

        expect(result.insertedVenueCount, 1);
        final all = await venues.listAll();
        expect(all, hasLength(1));
        final progs = await programs.listAll();
        expect(progs, hasLength(2));
        expect(progs.map((p) => p.venueId).toSet(), {all.single.id});
      },
    );

    test(
      'a repeated deduped id never overwrites another id\'s minted venue',
      () async {
        // Untrusted bundle: id B mints a venue; id A (fingerprint-equal) dedupes
        // onto B's minted row; then A repeats with DIFFERENT content. A never
        // minted, so its repeat must be a no-op — it must not clobber the row B
        // (and A's first occurrence) resolved to. Guards the non-deterministic
        // "deduped id later mutates a shared minted venue" hazard.
        final archive = bundleWithVenue(
          programVenueId: 'B',
          venues: [
            Venue(
              id: 'B',
              name: 'Guiding Star Grange',
              city: 'Greenfield',
              notes: 'Side door.',
            ),
            // A fingerprint-equals B → dedupes onto B's minted row.
            Venue(id: 'A', name: 'Guiding Star Grange', city: 'Greenfield'),
            // A repeats with hijacked content: must NOT overwrite the row.
            Venue(id: 'A', name: 'Evil Hall', city: 'Nowhere', notes: 'Evil.'),
          ],
        );
        final result = await run(archive);

        expect(result.insertedVenueCount, 1);
        final all = await venues.listAll();
        expect(all, hasLength(1));
        expect(all.single.name, 'Guiding Star Grange', reason: 'not clobbered');
        expect(all.single.notes, 'Side door.', reason: 'not clobbered');
      },
    );

    test('a repeated minting id still refreshes to last-seen content', () async {
      // Counterpart to the above: an id that actually MINTED its row keeps the
      // documented within-bundle "last-seen wins" refresh.
      final archive = bundleWithVenue(
        programVenueId: 'orig-v1',
        venues: [
          Venue(id: 'orig-v1', name: 'Guiding Star Grange', notes: 'First.'),
          Venue(id: 'orig-v1', name: 'Guiding Star Grange', notes: 'Last.'),
        ],
      );
      final result = await run(archive);

      expect(result.insertedVenueCount, 1);
      final all = await venues.listAll();
      expect(all, hasLength(1));
      expect(all.single.notes, 'Last.', reason: 'last-seen wins for a minter');
    });

    test('undo after a dedupe deletes only newly-minted venues', () async {
      // The receiver already holds a venue; a bundle dedupes to it. Undo must
      // remove nothing — the matched venue is pre-existing, never in
      // insertedVenueIds, so undo can't delete a venue the user already had.
      await venues.upsert(
        Venue(id: 'local-v1', name: 'Guiding Star Grange', city: 'Greenfield'),
      );
      final archive = bundleWithVenue(
        programVenueId: 'orig-v1',
        venues: [
          Venue(id: 'orig-v1', name: 'Guiding Star Grange', city: 'Greenfield'),
        ],
      );
      final result = await run(archive);
      expect(result.insertedVenueCount, 0);

      await importer.undo(result);

      // The pre-existing venue survives undo untouched.
      final survivor = await venues.getById('local-v1');
      expect(survivor, isNotNull);
      expect(survivor!.name, 'Guiding Star Grange');
      expect(await venues.listAll(), hasLength(1));
    });

    test('validates venueIds against the live snapshot (no per-program venue '
        'SELECT)', () async {
      final counter = VenueSelectCounter();
      final countingDb = openCountingTestDatabase(counter);
      addTearDown(countingDb.close);
      final countingPrograms = ProgramRepository(countingDb);
      final countingVenues = VenueRepository(countingDb);
      final countingImporter = CompendiumArchiveImporter(
        ImportPipeline(
          DanceRepository(countingDb, contraTaxonomy),
          ChoreographerRepository(countingDb),
        ),
        countingPrograms,
        countingVenues,
        repositories: CompendiumRepositories(countingDb, contraTaxonomy),
      );

      Program p(String id, String venueId) => Program(
        id: id,
        title: 'P $id',
        venueId: venueId,
        status: ProgramStatus.draft,
        slots: [ProgramSlot(id: '$id-s0', position: 0, danceId: 'orig-d1')],
        createdAt: DateTime.utc(2026, 4, 1),
        updatedAt: DateTime.utc(2026, 4, 1),
      );
      final archive = CompendiumArchive(
        exportedAt: DateTime.utc(2026, 7, 15),
        dances: [_dance('orig-d1', 'Simplicity Swing')],
        programs: [
          p('orig-p1', 'orig-v1'),
          p('orig-p2', 'orig-v2'),
          p('orig-p3', 'orig-v1'),
        ],
        venues: [
          // Strong keys (name + city) so the dedupe preload actually runs; the
          // point of this test is that it runs *once*, not per program.
          Venue(id: 'orig-v1', name: 'Grange A', city: 'Amherst'),
          Venue(id: 'orig-v2', name: 'Grange B', city: 'Northampton'),
        ],
      );

      counter.reset();
      await countingImporter.import(
        encodeArchive(archive),
        archive,
        now: now,
        newId: sequentialIds('new'),
        newSlotId: sequentialIds('slot'),
      );

      // Two provenance lookups (live and tombstoned), one fingerprint-index
      // preload, and one live-id snapshot are fixed reads; the program write
      // phase adds no per-program venue existence SELECT. The required
      // post-import normalization sweep adds eight full-table reads.
      expect(counter.count, 12);
      expect(await countingPrograms.listAll(), hasLength(3));
    });

    test('a weak-key-only bundle skips the fingerprint preload', () async {
      // No bundled venue clears the strong-key threshold, so the fingerprint
      // preload is skipped. Provenance lookups and the linked-program snapshot
      // remain necessary.
      final counter = VenueSelectCounter();
      final countingDb = openCountingTestDatabase(counter);
      addTearDown(countingDb.close);
      final countingImporter = CompendiumArchiveImporter(
        ImportPipeline(
          DanceRepository(countingDb, contraTaxonomy),
          ChoreographerRepository(countingDb),
        ),
        ProgramRepository(countingDb),
        VenueRepository(countingDb),
        repositories: CompendiumRepositories(countingDb, contraTaxonomy),
      );
      final archive = CompendiumArchive(
        exportedAt: DateTime.utc(2026, 7, 15),
        dances: [_dance('orig-d1', 'Simplicity Swing')],
        programs: [
          Program(
            id: 'orig-p1',
            title: 'P1',
            venueId: 'orig-v1',
            status: ProgramStatus.draft,
            slots: [ProgramSlot(id: 'p1-s0', position: 0, danceId: 'orig-d1')],
            createdAt: DateTime.utc(2026, 4, 1),
            updatedAt: DateTime.utc(2026, 4, 1),
          ),
        ],
        // Name-only venue: below the strong-key threshold (null fingerprint).
        venues: [Venue(id: 'orig-v1', name: 'Town Hall')],
      );

      counter.reset();
      await countingImporter.import(
        encodeArchive(archive),
        archive,
        now: now,
        newId: sequentialIds('new'),
        newSlotId: sequentialIds('slot'),
      );

      // The three venue reads are followed by the eight full-table reads from
      // the required post-import normalization sweep.
      expect(counter.count, 11);
    });

    test(
      're-receiving a pre-venue archive leaves a user-linked venueId alone',
      () async {
        final preVenue = bundleWithVenue(slotMarker: null);
        await run(preVenue);
        final imported = (await programs.listAll()).single;
        expect(imported.venueId, isNull);

        // The user later links that program to a venue locally.
        await venues.upsert(Venue(id: 'user-v1', name: 'User Hall'));
        await programs.update(imported.copyWith(venueId: 'user-v1'));

        final second = await importer.import(
          encodeArchive(preVenue),
          preVenue,
          now: now.add(const Duration(days: 1)),
          newId: sequentialIds('second'),
          newSlotId: sequentialIds('secondslot'),
        );

        // The caller's program is never rewritten, so its link survives; the
        // re-received copy is a separate program with no link.
        final kept = (await programs.getById(imported.id))!;
        expect(kept.venueId, 'user-v1', reason: 'app-local link preserved');
        expect(second.programs.single.id, isNot(imported.id));
        expect(second.programs.single.venueId, isNull);
        expect(await venues.getById('user-v1'), isNotNull);
      },
    );

    test('re-importing a shared (address-redacted) bundle dedupes venue by '
        'provenance (#899)', () async {
      // Regression guard for issue #899 / PR #882 accepted-limitation fix.
      //
      // Share bundles redact the postal address, so venueFingerprint returns
      // null and the content-fingerprint path cannot fire. Before issue #899
      // this meant every re-import of the same shared bundle minted a second
      // venue record. The provenance-based path (introduced in #899) fires
      // first: the first import stamps (source=json, externalId=orig-v1) on
      // the minted venue, and the second import finds it by that exact key.
      final sharedVenue = Venue(
        id: 'orig-v1',
        name: 'Guiding Star Grange',
        // Address intentionally absent — simulates sanitizeVenueForShare().
      );
      final archive = bundleWithVenue(
        programVenueId: 'orig-v1',
        venues: [sharedVenue],
      );

      // First import mints the venue.
      final result1 = await importer.import(
        encodeArchive(archive),
        archive,
        now: now,
        newId: sequentialIds('first'),
        newSlotId: sequentialIds('firstslot'),
      );
      expect(result1.insertedVenueCount, 1);
      final mintedId = (await venues.listAll()).single.id;

      // Second import (re-import of the same bundle) must dedupe by provenance,
      // not mint a second row.
      final result2 = await importer.import(
        encodeArchive(archive),
        archive,
        now: now.add(const Duration(days: 1)),
        newId: sequentialIds('second'),
        newSlotId: sequentialIds('secondslot'),
      );

      expect(
        result2.insertedVenueCount,
        0,
        reason: 'provenance path fires; no new venue minted',
      );
      final allVenues = await venues.listAll();
      expect(allVenues, hasLength(1));
      expect(allVenues.single.id, mintedId);

      // Both programs (the first import and the re-received copy) link to the
      // single existing venue.
      final progs = await programs.listAll();
      expect(progs, hasLength(2));
      expect(progs.map((p) => p.venueId), everyElement(mintedId));
    });
  });
}

/// Lets the first program insert succeed, then fails the next one so the
/// importer's compensation must remove the first program.
class _FailingSecondProgramCreateRepository extends ProgramRepository {
  _FailingSecondProgramCreateRepository(super.db);

  var _createCount = 0;

  @override
  Future<void> create(Program program, {LiveVenueIds? knownVenueIds}) {
    _createCount++;
    if (_createCount == 2) {
      throw StateError('simulated later program persist failure');
    }
    return super.create(program, knownVenueIds: knownVenueIds);
  }
}

/// Fails to create any dance titled [_failingTitle], so its import record is
/// reported as failed while the rest of the batch commits.
class _FailingCreateRepository extends DanceRepository {
  _FailingCreateRepository(CompendiumDatabase db, this._failingTitle)
    : super(db, contraTaxonomy);

  final String _failingTitle;

  @override
  Future<void> create(Dance dance, {bool upgradeBorrowedTwins = true}) {
    if (dance.title == _failingTitle) {
      throw StateError('simulated dance write failure');
    }
    return super.create(dance, upgradeBorrowedTwins: upgradeBorrowedTwins);
  }
}
