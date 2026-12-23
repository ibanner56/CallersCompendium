import 'dart:convert';

import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

import '../storage/test_database.dart';

Dance _dance(String id, {String walkthrough = '', Provenance? provenance}) =>
    Dance(
      id: id,
      title: 'Dance $id',
      walkthrough: walkthrough,
      provenance: provenance,
      createdAt: DateTime.utc(2026, 1, 1),
      updatedAt: DateTime.utc(2026, 1, 1),
    );

String _payload({
  List<Dance>? dances,
  List<DifficultyLevel> difficultyLevels = const [],
}) => encodeArchive(
  CompendiumArchive(
    exportedAt: DateTime.utc(2026, 1, 1),
    dances: dances ?? [_dance('d1')],
    difficultyLevels: difficultyLevels,
  ),
);

Map<String, Object?> _root() =>
    Map<String, Object?>.from(jsonDecode(_payload()) as Map);

String _json(Map<String, Object?> root) => jsonEncode(root);

class _PublishedProvenanceSelectCounter extends QueryCounter {
  @override
  bool matches(String statement) {
    final normalized = statement.toLowerCase();
    return normalized.startsWith('select') && normalized.contains('provenance');
  }
}

void main() {
  final metadata = PublishedCollectionMetadata(
    collectionId: 'book',
    collectionVersion: 'v1',
    archiveDigest: 'sha256:digest',
    permission: 'author-granted',
    license: 'CC-BY-NC-4.0',
  );

  group('PublishedCollectionArchive', () {
    test('accepts a dance-only archive', () {
      expect(
        PublishedCollectionArchive.decode(_payload()).dances,
        hasLength(1),
      );
    });

    test('accepts and preserves referenced difficulty definitions', () async {
      final level = DifficultyLevel(
        id: 'custom-workshop',
        label: 'Workshop',
        position: 3,
      );
      final dance = _dance(
        'custom-level',
      ).copyWith(difficultyLevelId: level.id);
      final adapter = PublishedCollectionAdapter(metadata);
      final records = await adapter.discover(
        ImportRequest(
          payload: _payload(dances: [dance], difficultyLevels: [level]),
        ),
      );
      final raw = await adapter.fetch(records.single);
      final decoded = decodeArchive(raw.payload).archive;

      expect(decoded.dances.single.difficultyLevelId, level.id);
      expect(decoded.difficultyLevels, [level]);
    });

    for (final entity in [
      'programs',
      'venues',
      'publishedSources',
      'customFields',
    ]) {
      test('rejects non-empty top-level $entity', () {
        final root = _root()
          ..[entity] = <Map<String, Object?>>[<String, Object?>{}];
        expect(
          () => PublishedCollectionArchive.decode(_json(root)),
          throwsA(isA<ImportError>()),
        );
      });
    }

    test('rejects source citations until source import is transactional', () {
      final root = _root();
      final dance =
          Map<String, Object?>.from((root['dances'] as List).single as Map)
            ..['sourceCitations'] = [
              {'sourceId': 'source-1', 'page': '12'},
            ];
      root['dances'] = [dance];
      expect(
        () => PublishedCollectionArchive.decode(_json(root)),
        throwsA(isA<ImportError>()),
      );
    });

    test('rejects an unknown top-level entity', () {
      final root = _root()..['surprise'] = [];
      expect(
        () => PublishedCollectionArchive.decode(_json(root)),
        throwsA(isA<ImportError>()),
      );
    });

    test('rejects duplicate and missing dance ids', () {
      final duplicate = _root();
      duplicate['dances'] = [
        {'id': 'd1', 'title': 'One'},
        {'id': 'd1', 'title': 'Two'},
      ];
      expect(
        () => PublishedCollectionArchive.decode(_json(duplicate)),
        throwsA(isA<ImportError>()),
      );

      final missing = _root();
      missing['dances'] = [
        {'title': 'No id'},
      ];
      expect(
        () => PublishedCollectionArchive.decode(_json(missing)),
        throwsA(isA<ImportError>()),
      );
    });

    test('rejects a dance that references an undefined difficulty level', () {
      final root = _root();
      final dance = Map<String, Object?>.from(
        (root['dances'] as List).single as Map,
      )..['difficultyLevelId'] = 'missing-level';
      root['dances'] = [dance];

      expect(
        () => PublishedCollectionArchive.decode(_json(root)),
        throwsA(isA<ImportError>()),
      );
    });

    test('adapter rejects a record with an undefined difficulty level', () {
      final root = _root();
      final dance = Map<String, Object?>.from(
        (root['dances'] as List).single as Map,
      )..['difficultyLevelId'] = 'missing-level';
      root['dances'] = [dance];

      final adapter = PublishedCollectionAdapter(metadata);
      expect(
        () => adapter.parse(
          RawRecord(
            source: ProvenanceSource.publishedCollection,
            payload: _json(root),
          ),
        ),
        throwsA(isA<ImportError>()),
      );
    });

    test('rejects embedded published provenance', () {
      final root = _root();
      final dance = Map<String, Object?>.from(
        (root['dances'] as List).single as Map,
      )..['provenance'] = {'source': 'publishedCollection'};
      root['dances'] = [dance];
      expect(
        () => PublishedCollectionArchive.decode(_json(root)),
        throwsA(isA<ImportError>()),
      );
    });

    test('rejects any embedded archive provenance', () {
      final root = _root();
      final dance =
          Map<String, Object?>.from((root['dances'] as List).single as Map)
            ..['provenance'] = {
              'source': 'collection',
              'externalId': 'foda-1/d1',
              'sourceVersion': '1',
            };
      root['dances'] = [dance];
      expect(
        () => PublishedCollectionArchive.decode(_json(root)),
        throwsA(isA<ImportError>()),
      );
    });
  });

  group('PublishedCollectionImporter', () {
    late CompendiumDatabase db;
    late DanceRepository dances;
    late DifficultyLevelRepository difficultyLevels;
    late CollectionImportEventRepository events;
    late PublishedCollectionImporter importer;
    late _PublishedProvenanceSelectCounter provenanceSelects;

    setUp(() {
      provenanceSelects = _PublishedProvenanceSelectCounter();
      db = openCountingTestDatabase(provenanceSelects);
      dances = DanceRepository(db, contraTaxonomy);
      difficultyLevels = DifficultyLevelRepository(db);
      events = CollectionImportEventRepository(db);
      importer = PublishedCollectionImporter(
        ImportPipeline(
          dances,
          ChoreographerRepository(db),
          difficultyLevels: difficultyLevels,
        ),
      );
    });

    tearDown(() => db.close());

    test('links a related dance to the collection dance it names', () async {
      final batch = await importer.plan(
        _payload(
          dances: [
            _dance('d1').copyWith(
              links: [
                DanceLink(
                  id: 'link-1',
                  kind: LinkKind.relatedDance,
                  targetDanceId: 'd2',
                ),
              ],
            ),
            _dance('d2'),
          ],
        ),
        metadata,
      );

      final result = await importer.commit(
        batch,
        metadata: metadata,
        now: DateTime.utc(2026, 8, 20),
        newId: uuidV4,
      );

      final all = await dances.listAll();
      final d1 = all.singleWhere((d) => d.title == 'Dance d1');
      final d2 = all.singleWhere((d) => d.title == 'Dance d2');
      expect([for (final l in d1.links) l.targetDanceId], [d2.id]);
      expect(result.session.issues, isEmpty);
    });

    test(
      'links a related dance received from the collection earlier',
      () async {
        // Titles far apart, so d1 is new rather than a possible match of d2.
        Dance d1() => _dance('d1').copyWith(
          title: 'Petronella',
          links: [
            DanceLink(
              id: 'link-1',
              kind: LinkKind.relatedDance,
              targetDanceId: 'd2',
            ),
          ],
        );
        await importer.commit(
          await importer.plan(_payload(dances: [_dance('d2')]), metadata),
          metadata: metadata,
          now: DateTime.utc(2026, 8, 20),
          newId: uuidV4,
        );
        final d2 = (await dances.listAll()).single;

        final planned = await importer.plan(
          _payload(dances: [d1(), _dance('d2')]),
          metadata,
        );
        await importer.commit(
          ImportBatchResult(
            records: [
              for (final r in planned.records)
                if (r.draft.dance.id == 'd1') r,
            ],
          ),
          metadata: metadata,
          now: DateTime.utc(2026, 8, 21),
          newId: uuidV4,
        );

        final imported = (await dances.listAll()).singleWhere(
          (d) => d.title == 'Petronella',
        );
        expect([for (final l in imported.links) l.targetDanceId], [d2.id]);
      },
    );

    test('stamps manifest metadata and exposes an idempotent event', () async {
      final now = DateTime.utc(2026, 8, 20);
      final batch = await importer.plan(
        _payload(
          dances: [
            _dance(
              'd1',
              walkthrough: 'Walk forward, turn, and return.',
            ).copyWith(rating: 5),
          ],
        ),
        metadata,
      );
      final raw = batch.records.single.draft.raw;
      expect(raw.source, ProvenanceSource.publishedCollection);
      expect(raw.externalId, 'book/d1');
      expect(raw.sourceVersion, 'v1');
      expect(raw.permission, 'author-granted');
      expect(raw.license, 'CC-BY-NC-4.0');

      final result = await importer.commit(
        batch,
        metadata: metadata,
        now: now,
        newId: () => 'local-d1',
      );
      await events.record(result.event);
      await events.record(result.event);
      await expectLater(
        events.record(
          CollectionImportEvent(
            collectionId: result.event.collectionId,
            version: result.event.version,
            archiveDigest: 'sha256:other',
            importedAt: now.add(const Duration(days: 1)),
          ),
        ),
        throwsStateError,
      );

      final dance = (await dances.listAll()).single;
      expect(dance.walkthrough, 'Walk forward, turn, and return.');
      expect(dance.rating, isNull);
      expect(dance.provenance?.source, ProvenanceSource.publishedCollection);
      expect(dance.provenance?.externalId, 'book/d1');
      expect(dance.provenance?.sourceVersion, 'v1');
      expect(dance.provenance?.permission, 'author-granted');
      expect(dance.provenance?.license, 'CC-BY-NC-4.0');
      expect(await events.listAll(), hasLength(1));
      expect(await events.heldCount('book'), 1);
      expect(await events.heldCount('book', version: 'v2'), 0);
    });

    test('forwards onProgress to the pipeline commit', () async {
      // Dropping `onProgress` from the importer leaves the review screen's
      // determinate counter frozen on its seed.
      final batch = await importer.plan(
        _payload(dances: [_dance('d1'), _dance('d2')]),
        metadata,
      );
      final events = <(int, int)>[];
      var n = 0;

      await importer.commit(
        batch,
        metadata: metadata,
        now: DateTime.utc(2026, 8, 20),
        newId: () => 'local-${++n}',
        onProgress: (done, total) => events.add((done, total)),
      );

      expect(events, [(1, 2), (2, 2), (2, 2)]);
    });

    test('clears a published custom level absent from the receiver', () async {
      final level = DifficultyLevel(
        id: 'published-workshop',
        label: 'Workshop',
        position: 3,
      );
      final batch = await importer.plan(
        _payload(
          dances: [
            _dance('custom-level').copyWith(difficultyLevelId: level.id),
          ],
          difficultyLevels: [level],
        ),
        metadata,
      );

      expect(batch.records.single.draft.difficultyLevelLabel, 'Workshop');
      expect(batch.records.single.draft.dance.difficultyLevelId, isNull);
      expect(
        batch.records.single.draft.issues.any(
          (issue) => issue.code == 'cc_inactive_level',
        ),
        isTrue,
      );

      final result = await importer.commit(
        batch,
        metadata: metadata,
        now: DateTime.utc(2026, 8, 20),
        newId: () => 'imported-custom-level',
      );
      expect(result.session.records.single.succeeded, isTrue);
      expect(
        (await dances.getById('imported-custom-level'))?.difficultyLevelId,
        isNull,
      );
    });

    test(
      'preserves a published custom id when its label was renamed locally',
      () async {
        final level = DifficultyLevel(
          id: 'published-workshop',
          label: 'Workshop',
          position: 3,
        );
        await difficultyLevels.upsert(level.copyWith(label: 'Seminar'));

        final batch = await importer.plan(
          _payload(
            dances: [
              _dance(
                'renamed-custom-level',
              ).copyWith(difficultyLevelId: level.id),
            ],
            difficultyLevels: [level],
          ),
          metadata,
        );

        expect(batch.records.single.draft.dance.difficultyLevelId, level.id);
        expect(
          batch.records.single.draft.issues.any(
            (issue) => issue.code == 'cc_inactive_level',
          ),
          isFalse,
        );

        final result = await importer.commit(
          batch,
          metadata: metadata,
          now: DateTime.utc(2026, 8, 20),
          newId: () => 'imported-renamed-custom',
        );
        expect(result.session.records.single.succeeded, isTrue);
        expect(
          (await dances.getById('imported-renamed-custom'))?.difficultyLevelId,
          level.id,
        );
      },
    );

    test(
      'held count treats wildcard characters in collection ids literally',
      () async {
        final wildcardMetadata = PublishedCollectionMetadata(
          collectionId: 'book%',
          collectionVersion: 'v1',
          archiveDigest: 'sha256:digest',
          permission: 'author-granted',
          license: 'CC-BY-NC-4.0',
        );
        final batch = await importer.plan(_payload(), wildcardMetadata);
        final result = await importer.commit(
          batch,
          metadata: wildcardMetadata,
          now: DateTime.utc(2026, 8, 20),
          newId: () => 'local-wildcard',
        );
        await events.record(result.event);

        expect(await events.heldCount('book%'), 1);
        expect(await events.heldCount('book'), 0);
      },
    );

    test('batches held counts by exact collection version', () async {
      final importedAt = DateTime.utc(2026, 8, 20);
      await dances.create(
        _dance(
          'local-v1',
          provenance: Provenance(
            source: ProvenanceSource.publishedCollection,
            externalId: 'book/d1',
            sourceVersion: 'v1',
            importedAt: importedAt,
            permission: 'author-granted',
            license: 'CC-BY-NC-4.0',
          ),
        ),
      );
      await dances.create(
        _dance(
          'local-v2',
          provenance: Provenance(
            source: ProvenanceSource.publishedCollection,
            externalId: 'book/d2',
            sourceVersion: 'v2',
            importedAt: importedAt,
            permission: 'author-granted',
            license: 'CC-BY-NC-4.0',
          ),
        ),
      );
      provenanceSelects.reset();

      expect(
        await events.heldCounts([
          ('book', 'v1'),
          ('book', 'v2'),
          ('other', 'v1'),
        ]),
        {('book', 'v1'): 1, ('book', 'v2'): 1, ('other', 'v1'): 0},
      );
      expect(provenanceSelects.count, 1);
    });
  });
}
