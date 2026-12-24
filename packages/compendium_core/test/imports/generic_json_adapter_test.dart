import 'dart:convert';

import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

import '../storage/test_database.dart';
import '../figures_support.dart';

/// Fixtures + tests for [GenericJsonAdapter]: our own canonical
/// [CompendiumArchive] JSON as a per-dance import source.

final _now = DateTime.utc(2026, 7, 15);

String Function() sequentialIds(String prefix) {
  var n = 0;
  return () => '$prefix-${++n}';
}

Dance _dance(
  String id,
  String title, {
  List<String> authorIds = const [],
  List<Figure> figures = const [],
  List<SourceCitation> sourceCitations = const [],
  List<CustomFieldValue> customFields = const [],
  Provenance? provenance,
  String walkthrough = '',
}) => Dance(
  id: id,
  title: title,
  authorIds: authorIds,
  figures: figures,
  sourceCitations: sourceCitations,
  customFields: customFields,
  provenance: provenance,
  walkthrough: walkthrough,
  createdAt: _now,
  updatedAt: _now,
);

CompendiumArchive _archive(
  List<Dance> dances, {
  List<DifficultyLevel> difficultyLevels = const [],
}) => CompendiumArchive(
  schemaVersion: archiveSchemaVersion,
  exportedAt: _now,
  dances: dances,
  difficultyLevels: difficultyLevels,
  choreographers: [Choreographer(id: 'c1', name: 'Cary Ravitz')],
  publishedSources: [PublishedSource(id: 's1', title: 'Give-and-Take')],
  customFields: [
    CustomFieldDef(
      id: 'f1',
      key: 'difficulty',
      label: 'Difficulty',
      type: CustomFieldType.text,
    ),
  ],
);

Map<String, Object?> _danceContentJson(Dance dance) {
  final root =
      jsonDecode(
            encodeArchive(CompendiumArchive(exportedAt: _now, dances: [dance])),
          )
          as Map<String, Object?>;
  final content = Map<String, Object?>.from(
    (root['dances'] as List).single as Map,
  );
  for (final key in ['id', 'provenance', 'createdAt', 'updatedAt']) {
    content.remove(key);
  }
  // A link's id is the sender's, and an import gives it a fresh one.
  content['links'] = [
    for (final link in content['links']! as List)
      Map<String, Object?>.from(link as Map)..remove('id'),
  ];
  return content;
}

/// Runs one dance through the full adapter path and returns the parsed draft.
Future<StructuredDraft> _importOne(
  GenericJsonAdapter adapter,
  DiscoveredRecord record,
) async {
  final raw = await adapter.fetch(record);
  return adapter.parse(raw);
}

void main() {
  group('GenericJsonAdapter', () {
    test('source is ProvenanceSource.json', () {
      expect(GenericJsonAdapter().source, ProvenanceSource.json);
    });

    test('round-trip preserves dance content through the codec', () async {
      final structured = _dance(
        'd1',
        'Give and Take',
        authorIds: ['c1'],
        figures: [
          Figure(move: 'swing', params: {'beats': 16, 'who': 'partners'}),
          customFigure('scoop them up', beats: 8),
        ],
        sourceCitations: [SourceCitation(sourceId: 's1', page: '42')],
        customFields: [CustomFieldValue(fieldId: 'f1', value: 'medium')],
        walkthrough: 'Walk forward, turn, and return.',
      );
      final custom = _dance(
        'd2',
        'All Custom',
        figures: [customFigure('do the thing', beats: 16)],
      );

      final json = encodeArchive(_archive([structured, custom]));
      final adapter = GenericJsonAdapter();
      final discovered = await adapter.discover(ImportRequest(payload: json));

      final byId = {
        for (final r in discovered)
          (r.locator['danceId'] as String): await _importOne(adapter, r),
      };

      final d1 = byId['d1']!.dance;
      expect(d1.title, 'Give and Take');
      expect(d1.authorIds, ['c1']);
      expect(figuresOf(d1), figuresOf(structured));
      expect(d1.sourceCitations, structured.sourceCitations);
      expect(d1.customFields, structured.customFields);
      expect(d1.walkthrough, structured.walkthrough);
      expect(d1.provenance, isNull, reason: 'pipeline attaches provenance');

      final d2 = byId['d2']!.dance;
      expect(figuresOf(d2).single.isCustom, isTrue);
      expect(byId['d2']!.quality.isFullyCustom, isTrue);
    });

    test('preserves the referenced difficulty definition per dance', () async {
      final level = DifficultyLevel(
        id: 'custom-workshop',
        label: 'Workshop',
        position: 3,
      );
      final dance = _dance(
        'custom-level',
        'Custom Level',
      ).copyWith(difficultyLevelId: level.id);
      final adapter = GenericJsonAdapter();
      final records = await adapter.discover(
        ImportRequest(
          payload: encodeArchive(_archive([dance], difficultyLevels: [level])),
        ),
      );
      final raw = await adapter.fetch(records.single);
      final decoded = decodeArchive(raw.payload).archive;

      expect(decoded.dances.single.difficultyLevelId, level.id);
      expect(decoded.difficultyLevels, [level]);
    });

    test('clears an archive custom level absent from the receiver', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final dances = DanceRepository(db, contraTaxonomy);
      final pipeline = ImportPipeline(
        dances,
        ChoreographerRepository(db),
        difficultyLevels: DifficultyLevelRepository(db),
      );
      final level = DifficultyLevel(
        id: 'custom-workshop',
        label: 'Workshop',
        position: 3,
      );
      final batch = await pipeline.plan(
        GenericJsonAdapter(),
        ImportRequest(
          payload: encodeArchive(
            _archive(
              [
                _dance(
                  'custom-level',
                  'Custom Level',
                ).copyWith(difficultyLevelId: level.id),
              ],
              difficultyLevels: [level],
            ),
          ),
        ),
      );

      expect(batch.records.single.draft.difficultyLevelLabel, 'Workshop');
      expect(batch.records.single.draft.dance.difficultyLevelId, isNull);
      expect(
        batch.records.single.draft.issues.any(
          (issue) => issue.code == 'cc_inactive_level',
        ),
        isTrue,
      );

      final session = await pipeline.commit(
        batch,
        now: _now,
        newId: sequentialIds('generic'),
      );
      expect(session.records.single.succeeded, isTrue);
      expect((await dances.listAll()).single.difficultyLevelId, isNull);
    });

    test('pipeline preserves every archive dance content field but the '
        'rating', () async {
      final source = Dance(
        id: 'parity',
        title: 'Parity Dance',
        formation: const Formation(
          FormationShape.becketCw,
          detail: 'double progression',
        ),
        progression: Progression.double,
        phraseStructure: '4*8*4',
        figures: [customFigure('balance, swing')],
        hook: 'A memorable hook',
        callingNotes: 'Keep the transitions crisp.',
        walkthrough: 'Walk forward, turn, and return.',
        status: DanceStatus.deprecated,
        difficultyLevelId: DifficultyLevel.advancedId,
        mixedLevel: true,
        mixer: true,
        rating: 4,
        tunes: ['Parity Reel'],
        links: [
          DanceLink(
            id: 'link-1',
            kind: LinkKind.video,
            url: 'https://example.com/parity',
            label: 'Demo',
          ),
        ],
        composedOn: PartialDate(1998),
        revisedOn: PartialDate(2025, 4),
        createdAt: _now,
        updatedAt: _now,
      );
      final db = openTestDatabase();
      addTearDown(db.close);
      final dances = DanceRepository(db, contraTaxonomy);
      final pipeline = ImportPipeline(dances, ChoreographerRepository(db));
      final session = await pipeline.commit(
        await pipeline.plan(
          GenericJsonAdapter(),
          ImportRequest(payload: encodeArchive(_archive([source]))),
        ),
        now: _now,
        newId: sequentialIds('parity'),
      );

      final imported = await dances.getById(session.insertedDanceIds.single);
      expect(imported, isNotNull);
      // A share file leaves the sender's rating out (#3231).
      expect(imported!.rating, isNull);
      expect(
        _danceContentJson(imported),
        _danceContentJson(source.copyWith(clearRating: true)),
      );
      expect(imported.links.single.id, isNot('link-1'));
    });

    test('enumerates one record per dance with correct labels/ids', () async {
      final json = encodeArchive(
        _archive([_dance('a', 'Alpha'), _dance('b', 'Beta')]),
      );
      final discovered = await GenericJsonAdapter().discover(
        ImportRequest(payload: json),
      );

      expect(discovered.map((r) => r.label), ['Alpha', 'Beta']);
      expect(discovered.map((r) => r.externalId), ['a', 'b']);
      expect(discovered.every((r) => r.source == ProvenanceSource.json), true);
    });

    test('externalId uses provenance.externalId when present', () async {
      final withProv = _dance(
        'internal-id',
        'Shared',
        provenance: Provenance(
          source: ProvenanceSource.json,
          externalId: 'shared-external-1',
          importedAt: _now,
        ),
      );
      final json = encodeArchive(_archive([withProv]));
      final adapter = GenericJsonAdapter();
      final discovered = await adapter.discover(ImportRequest(payload: json));

      expect(discovered.single.externalId, 'shared-external-1');
      final draft = await _importOne(adapter, discovered.single);
      expect(draft.raw.externalId, 'shared-external-1');
      // Provenance is stripped from the draft; pipeline re-derives it.
      expect(draft.dance.provenance, isNull);
    });

    test(
      'an upstream (non-json) externalId is namespaced by its source',
      () async {
        // ContraDB #457 and The Caller's Box #457 are unrelated dances; the bare
        // upstream id would make them one `(json, "457")` key.
        Dance withUpstream(String id, ProvenanceSource source) => _dance(
          id,
          'Shared',
          provenance: Provenance(
            source: source,
            externalId: '457',
            importedAt: _now,
          ),
        );
        final json = encodeArchive(
          _archive([
            withUpstream('a', ProvenanceSource.contradb),
            withUpstream('b', ProvenanceSource.callersbox),
          ]),
        );
        final adapter = GenericJsonAdapter();
        final discovered = await adapter.discover(ImportRequest(payload: json));

        expect(discovered.map((r) => r.externalId), [
          'contradb:457',
          'callersbox:457',
        ]);
        final draft = await _importOne(adapter, discovered.first);
        expect(draft.raw.externalId, 'contradb:457');
        // The key the same dance was received under before the namespace
        // existed, so a library holding it still sees a re-import.
        expect(draft.raw.priorExternalIds, ['457']);
      },
    );

    test('a json-sourced externalId is already a receive key and passes '
        'through unchanged, with no legacy fallback', () async {
      final json = encodeArchive(
        _archive([
          _dance(
            'a',
            'Shared',
            provenance: Provenance(
              source: ProvenanceSource.json,
              externalId: 'contradb:457',
              importedAt: _now,
            ),
          ),
        ]),
      );
      final adapter = GenericJsonAdapter();
      final discovered = await adapter.discover(ImportRequest(payload: json));
      final draft = await _importOne(adapter, discovered.single);
      expect(draft.raw.externalId, 'contradb:457');
      expect(draft.raw.priorExternalIds, isEmpty);
    });

    test('a dance received under the bare upstream id re-imports through the '
        'pipeline (legacy key fallback)', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final dances = DanceRepository(db, contraTaxonomy);
      final pipeline = ImportPipeline(dances, ChoreographerRepository(db));
      await dances.create(
        _dance(
          'recv-1',
          'Shared',
          provenance: Provenance(
            source: ProvenanceSource.json,
            externalId: '457',
            importedAt: _now,
          ),
        ),
      );
      final json = encodeArchive(
        _archive([
          _dance(
            'orig-1',
            'Shared',
            provenance: Provenance(
              source: ProvenanceSource.contradb,
              externalId: '457',
              importedAt: _now,
            ),
          ),
        ]),
      );

      final batch = await pipeline.plan(
        GenericJsonAdapter(),
        ImportRequest(payload: json),
      );
      final verdict = batch.records.single.verdict;
      expect(verdict.kind, DedupeKind.reimport);
      expect(verdict.targetDanceId, 'recv-1');
    });

    group('parse-never-fails', () {
      test('a fully-custom dance parses without error', () async {
        final json = encodeArchive(
          _archive([
            _dance(
              'c',
              'Custom Only',
              figures: [customFigure('a'), customFigure('b')],
            ),
          ]),
        );
        final adapter = GenericJsonAdapter();
        final discovered = await adapter.discover(ImportRequest(payload: json));
        final draft = await _importOne(adapter, discovered.single);

        expect(draft.quality.isFullyCustom, isTrue);
        expect(figuresOf(draft.dance).every((f) => f.isCustom), isTrue);
      });
    });

    group('malformed input', () {
      test('non-JSON payload fails discover with a structured error', () async {
        final db = openTestDatabase();
        addTearDown(db.close);
        final pipeline = ImportPipeline(
          DanceRepository(db, contraTaxonomy),
          ChoreographerRepository(db),
        );
        final result = await pipeline.plan(
          GenericJsonAdapter(),
          const ImportRequest(payload: 'not json {'),
        );
        expect(result.errors, hasLength(1));
        expect(result.errors.single.stage, ImportStage.discover);
        expect(result.plannedCount, 0);
      });

      test('non-object root fails discover', () async {
        final adapter = GenericJsonAdapter();
        expect(
          () => adapter.discover(const ImportRequest(payload: '[1,2,3]')),
          throwsA(isA<ImportError>()),
        );
      });

      test('missing payload fails discover', () async {
        final adapter = GenericJsonAdapter();
        expect(
          () => adapter.discover(const ImportRequest()),
          throwsA(isA<ImportError>()),
        );
      });

      test('a valid archive with zero dances yields no records', () async {
        final json = encodeArchive(_archive(const []));
        final discovered = await GenericJsonAdapter().discover(
          ImportRequest(payload: json),
        );
        expect(discovered, isEmpty);
      });

      test('unknown/extra fields on a dance are tolerated', () async {
        final json = encodeArchive(_archive([_dance('d', 'Forward Compat')]));
        final map = jsonDecode(json) as Map<String, Object?>;
        (((map['dances'] as List).first) as Map<String, Object?>)['futureKey'] =
            {'anything': true};
        final adapter = GenericJsonAdapter();
        final discovered = await adapter.discover(
          ImportRequest(payload: jsonEncode(map)),
        );
        expect(discovered.single.label, 'Forward Compat');
        final draft = await _importOne(adapter, discovered.single);
        expect(draft.dance.title, 'Forward Compat');
      });

      test('a structurally broken dance is skipped, not crashed', () async {
        final json = encodeArchive(
          _archive([_dance('ok', 'Good'), _dance('bad', 'Bad')]),
        );
        final map = jsonDecode(json) as Map<String, Object?>;
        final dances = (map['dances'] as List).cast<Map<String, Object?>>();
        // Corrupt the "Bad" dance: title must be a string (a non-string raises
        // a FormatException the codec skips, not a crash).
        dances.firstWhere((d) => d['id'] == 'bad')['title'] = 42;
        final adapter = GenericJsonAdapter();
        final discovered = await adapter.discover(
          ImportRequest(payload: jsonEncode(map)),
        );
        // The broken dance is skipped by the codec; enumeration survives.
        expect(discovered.map((r) => r.label), ['Good']);
      });

      // F20 (#3119): a skipped entry is counted in a file-level warning, so a
      // partly unreadable file cannot finish reading "Skipped: 0".
      group('unreadable entries warning (#3119)', () {
        Map<String, Object?> archiveMap() =>
            jsonDecode(
                  encodeArchive(
                    _archive([_dance('ok', 'Good'), _dance('bad', 'Bad')]),
                  ),
                )
                as Map<String, Object?>;

        List<ImportIssue> unreadable(GenericJsonAdapter adapter) => [
          for (final w in adapter.batchWarnings)
            if (w.code == 'archive_entries_unreadable') w,
        ];

        test('counts a dance that could not be read', () async {
          final map = archiveMap();
          (map['dances'] as List).cast<Map<String, Object?>>().firstWhere(
            (d) => d['id'] == 'bad',
          )['title'] = 42;
          final adapter = GenericJsonAdapter();
          await adapter.discover(ImportRequest(payload: jsonEncode(map)));
          final warning = unreadable(adapter).single;
          expect(warning.severity, ImportIssueSeverity.warning);
          expect(warning.data['count'], 1);
        });

        test('counts an entry that is not an object, and an unreadable '
            'program', () async {
          final map = archiveMap();
          (map['dances'] as List).add('not a dance');
          map['programs'] = [
            {'id': 'p1'},
          ];
          final adapter = GenericJsonAdapter();
          await adapter.discover(ImportRequest(payload: jsonEncode(map)));
          expect(unreadable(adapter).single.data['count'], 2);
        });

        test('a dance with an unknown level reference is read, not '
            'counted', () async {
          final map = archiveMap();
          (map['dances'] as List).cast<Map<String, Object?>>().firstWhere(
            (d) => d['id'] == 'bad',
          )['difficultyLevelId'] = 'missing-level';
          final adapter = GenericJsonAdapter();
          final discovered = await adapter.discover(
            ImportRequest(payload: jsonEncode(map)),
          );
          expect(discovered, hasLength(2));
          expect(unreadable(adapter), isEmpty);
        });

        test('a whole readable file raises no warning', () async {
          final adapter = GenericJsonAdapter();
          await adapter.discover(
            ImportRequest(payload: jsonEncode(archiveMap())),
          );
          expect(unreadable(adapter), isEmpty);
        });

        test('the warning never carries the file text', () async {
          final map = archiveMap();
          (map['dances'] as List).cast<Map<String, Object?>>().firstWhere(
            (d) => d['id'] == 'bad',
          )['title'] = 42;
          (map['dances'] as List).cast<Map<String, Object?>>().firstWhere(
            (d) => d['id'] == 'bad',
          )['id'] = 'SECRET-ID';
          final adapter = GenericJsonAdapter();
          await adapter.discover(ImportRequest(payload: jsonEncode(map)));
          final warning = unreadable(adapter).single;
          expect(warning.message, isNot(contains('SECRET-ID')));
          expect(warning.data.values, everyElement(isA<int>()));
        });
      });
    });

    test('fetch rejects a record with an invalid locator', () async {
      final adapter = GenericJsonAdapter();
      expect(
        () => adapter.fetch(
          const DiscoveredRecord(source: ProvenanceSource.json),
        ),
        throwsA(
          isA<ImportError>().having((e) => e.stage, 'stage', ImportStage.fetch),
        ),
      );
    });

    test('a failed discover clears stale records from a prior run', () async {
      final adapter = GenericJsonAdapter();
      final good = encodeArchive(_archive([_dance('keep', 'Keep')]));
      final firstRecord = (await adapter.discover(
        ImportRequest(payload: good),
      )).single;

      await expectLater(
        adapter.discover(const ImportRequest(payload: 'not json {')),
        throwsA(isA<ImportError>()),
      );
      expect(() => adapter.fetch(firstRecord), throwsA(isA<ImportError>()));
    });

    test('exact (json, externalId) re-import resolves to reimport', () async {
      final dance = _dance('x1', 'Reimport Me', authorIds: ['c1']);
      final json = encodeArchive(_archive([dance]));
      final adapter = GenericJsonAdapter();
      final discovered = await adapter.discover(ImportRequest(payload: json));
      final draft = await _importOne(adapter, discovered.single);

      // An index that already contains this (source, externalId).
      final index = DedupeIndex([
        DedupeEntry(
          danceId: 'existing-99',
          title: 'Reimport Me',
          source: ProvenanceSource.json,
          externalId: 'x1',
        ),
      ]);
      final verdict = index.verdictFor(
        source: draft.raw.source,
        externalId: draft.raw.externalId,
        title: draft.dance.title,
      );
      expect(verdict.kind, DedupeKind.reimport);
      expect(verdict.targetDanceId, 'existing-99');
    });

    test('re-import keeps the persisted walkthrough (INTAKE-7)', () async {
      final db = openTestDatabase();
      addTearDown(db.close);
      final dances = DanceRepository(db, contraTaxonomy);
      final pipeline = ImportPipeline(dances, ChoreographerRepository(db));

      Future<ImportSession> commit(Dance dance) async => pipeline.commit(
        // A new adapter instance mirrors the independent source fetches used by
        // a real re-import.
        await pipeline.plan(
          GenericJsonAdapter(),
          ImportRequest(payload: encodeArchive(_archive([dance]))),
        ),
        now: _now,
        newId: sequentialIds('reimport'),
      );

      final first = await commit(
        _dance(
          'reimport-1',
          'Reimport Walkthrough',
          walkthrough: 'The original walkthrough.',
        ),
      );
      final id = first.insertedDanceIds.single;

      final second = await commit(
        _dance(
          'reimport-1',
          'Reimport Walkthrough',
          walkthrough: 'The revised walkthrough.',
        ),
      );

      expect(second.records.single.action, CommitAction.reimport);
      // The walkthrough is the caller's, not choreography: a re-import only
      // replaces figures, formation and progression.
      expect(
        (await dances.getById(id))!.walkthrough,
        'The original walkthrough.',
      );
    });

    // #412: the adapter must carry the referenced choreographers' display names
    // through parse so the pipeline can resolve/create author rows on commit.
    // Without this, a received authored dance's raw authorIds reference
    // choreographer rows the receiver never creates -> FK 787 -> dance dropped.
    group('author attribution round-trip (#412)', () {
      test(
        'parse recovers author names from the payload choreographers',
        () async {
          final json = encodeArchive(
            _archive([
              _dance('d1', 'Give and Take', authorIds: ['c1']),
            ]),
          );
          final adapter = GenericJsonAdapter();
          final discovered = await adapter.discover(
            ImportRequest(payload: json),
          );
          final draft = await _importOne(adapter, discovered.single);

          // The draft credits by NAME (resolvable on any receiver), not the
          // sender's opaque id; dance.authorIds is left untouched.
          expect(draft.authorNames, ['Cary Ravitz']);
          expect(draft.dance.authorIds, ['c1']);
        },
      );

      test(
        'an author id with no matching choreographer yields no name',
        () async {
          // authorIds references 'ghost', absent from the archive's choreographers.
          final json = encodeArchive(
            _archive([
              _dance('d1', 'Orphaned', authorIds: ['ghost']),
            ]),
          );
          final adapter = GenericJsonAdapter();
          final discovered = await adapter.discover(
            ImportRequest(payload: json),
          );
          final draft = await _importOne(adapter, discovered.single);

          expect(draft.authorNames, isEmpty);
          expect(
            draft.dance.title,
            'Orphaned',
            reason: 'still parses, never fatal',
          );
        },
      );

      test('committing creates the choreographer row and points authorIds at it '
          'with no FK failure', () async {
        final db = openTestDatabase();
        addTearDown(db.close);
        final dances = DanceRepository(db, contraTaxonomy);
        final choreographers = ChoreographerRepository(db);
        final pipeline = ImportPipeline(dances, choreographers);

        final json = encodeArchive(
          _archive([
            _dance('d1', 'Give and Take', authorIds: ['c1']),
          ]),
        );
        final batch = await pipeline.plan(
          GenericJsonAdapter(),
          ImportRequest(payload: json),
        );
        final session = await pipeline.commit(
          batch,
          now: _now,
          newId: sequentialIds('new'),
        );

        expect(session.committedCount, 1);
        final imported = await dances.getById(session.insertedDanceIds.single);
        // authorIds now reference the RECEIVER's own row (not the sender's 'c1').
        expect(imported!.authorIds, isNot(contains('c1')));
        expect(imported.authorIds, hasLength(1));
        final author = await choreographers.getById(imported.authorIds.single);
        expect(author!.name, 'Cary Ravitz');
      });

      test(
        'reuses a choreographer the receiver already has, matched by name',
        () async {
          final db = openTestDatabase();
          addTearDown(db.close);
          final dances = DanceRepository(db, contraTaxonomy);
          final choreographers = ChoreographerRepository(db);
          final pipeline = ImportPipeline(dances, choreographers);
          // Receiver knows this author under a DIFFERENT id than the sender.
          // ignore: unused_result
          await choreographers.upsert(
            Choreographer(id: 'local-cary', name: 'Cary Ravitz'),
          );

          final json = encodeArchive(
            _archive([
              _dance('d1', 'Give and Take', authorIds: ['c1']),
            ]),
          );
          final batch = await pipeline.plan(
            GenericJsonAdapter(),
            ImportRequest(payload: json),
          );
          final session = await pipeline.commit(
            batch,
            now: _now,
            newId: sequentialIds('new'),
          );

          final imported = await dances.getById(
            session.insertedDanceIds.single,
          );
          expect(imported!.authorIds, [
            'local-cary',
          ], reason: 'matched by name');
          expect(
            await choreographers.listAll(),
            hasLength(1),
            reason: 'no duplicate',
          );
        },
      );
    });
  });
}
