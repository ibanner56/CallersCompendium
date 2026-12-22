// Migration tests, per the convention documented on [CompendiumDatabase]:
// every schema migration ships a test that opens a database at the previous
// version and asserts the migration behaves.
//
// Coverage starts at [kMinSupportedSchemaVersion], not at v1. Schema versions
// below the floor were retired (#837, floor since raised to v40) along with
// their `onUpgrade` steps, fixtures and dumps, so there is nothing left to
// migrate from; a below-floor database is refused outright, which
// `schema_floor_test.dart` covers.
//
// This file builds its starting databases from the `drift_schemas/` dumps
// (`GeneratedHelper`), which carry structure only; each test seeds the rows it
// needs. Two binary fixtures remain, written by real releases and exercised by
// `real_release_fixture_test.dart`: the floor version's (v40, from
// v0.8.0-beta) and v41 (from v0.10.0-beta, for the figures and data only v0.9
// and v0.10 could write). That is the test that notices a migration destroying
// data these tests never seeded.
//
// Schema *shape* after migration is covered separately by
// `schema_verification_test.dart` (#828); this file covers data semantics.
import 'dart:convert';
import 'dart:io';

import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/src/storage/database.dart'
    show
        callersBoxRollAwayRoleRepairDoneKey,
        chainHandBackfillDoneKey,
        compactDosidoSeesawCanonicalRebuildDoneKey,
        gripSingleFileCanonicalInclusionDoneKey,
        inversePairNormalisationDoneKey,
        modifierContainerCanonicalRebuildDoneKey,
        promenadeTurnCircleWordingCanonicalRebuildDoneKey,
        purgeCorruptionRepairDoneKey,
        sectionRuleVersionKey,
        starPromenadeHandRemovalDoneKey,
        taxonomyV33CanonicalRebuildDoneKey,
        taxonomyV34CanonicalRebuildDoneKey,
        taxonomyV35FigureNormalizationDoneKey,
        kSectionRuleVersion;
import 'package:drift/drift.dart' show DatabaseConnectionUser, Variable;
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart' as sqlite3;
import 'package:test/test.dart';

import 'generated/schema.dart';
import '../figures_support.dart';

void main() {
  group('re-homed migration-agnostic tests (from the retired v11 group)', () {
    late Directory dir;
    late String dbPath;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('compendium_core_mig_floor_');
      dbPath = p.join(dir.path, 'test.sqlite');
      // Build a floor-version file from its schema snapshot, then drop
      // `dance_fts` so `beforeOpen` repairs it and durably sets
      // [derivedRebuildRequiredKey] — the marker these tests rely on. (Every
      // surviving `onUpgrade` step leaves the derived tables alone, so the
      // retired v22 step is no longer what sets it.)
      final historical = GeneratedHelper().databaseForVersion(
        NativeDatabase(File(dbPath)),
        kMinSupportedSchemaVersion,
      );
      await historical.customSelect('SELECT 1').get();
      await historical.customStatement('DROP TABLE dance_fts');
      await historical.close();
    });

    tearDown(() => dir.delete(recursive: true));

    // Re-homed from the retired v11 group (#837; the floor is now v40). The
    // property is not specific to any start version: it asserts that a
    // *failed* derived rebuild is not memoized, so the next `ensureMigrated`
    // retries rather than treating the failure as done. The marker it relies
    // on is set by `beforeOpen` when an FTS table is missing (see `setUp`).
    test('ensureMigrated retries after a failed rebuild', () async {
      final db = CompendiumDatabase(NativeDatabase(File(dbPath)));
      final repos = _FailingOnceRepositories(db, contraTaxonomy);

      // First attempt: beforeOpen sets the durable marker, then the rebuild
      // throws. The failure must propagate and NOT be cached.
      await expectLater(repos.ensureMigrated(), throwsA(isA<StateError>()));
      expect(repos.rebuildAttempts, 1);

      // Marker still set — the rebuild did not complete.
      final marker = await db
          .customSelect(
            'SELECT value_json FROM settings WHERE key = ?',
            variables: [Variable.withString(derivedRebuildRequiredKey)],
          )
          .get();
      expect(marker, isNotEmpty);

      // Second attempt: the memo was cleared, so it retries and now succeeds.
      await repos.ensureMigrated();
      expect(repos.rebuildAttempts, 2);
      final cleared = await db
          .customSelect(
            'SELECT value_json FROM settings WHERE key = ?',
            variables: [Variable.withString(derivedRebuildRequiredKey)],
          )
          .get();
      expect(
        cleared,
        isEmpty,
        reason: 'a successful retry must clear the durable marker',
      );

      await db.close();
    });

    // Also re-homed from the retired v11 group (#837; the floor is now v40).
    test('ensureMigrated with both derivedRebuildRequired and sectionRuleVersion '
        'pending performs exactly one rebuild', () async {
      // Guard for the alreadyRebuilt optimisation (#844): when derivedRebuildRequired
      // fires, the rebuild uses current labelForFigure code and already produces
      // correct section values. _recomputeSectionLabelsIfNeeded must not run a
      // second byte-identical pass — it doubles the startup cost for users
      // upgrading from a schema that also sets derivedRebuildRequired.
      //
      // Falsification target: remove the alreadyRebuilt guard in _runMigration
      // (pass alreadyRebuilt: false unconditionally) and this test goes red.
      final db = CompendiumDatabase(NativeDatabase(File(dbPath)));
      final repos = _CountingRepositories(db, contraTaxonomy);

      // The floor file is missing dance_fts → beforeOpen sets
      // derivedRebuildRequiredKey. sectionRuleVersionKey is absent (fresh
      // snapshot, never run).
      await repos.ensureMigrated();

      expect(
        repos.rebuildAttempts,
        1,
        reason:
            'derivedRebuildRequired and sectionRuleVersion pending together '
            'must produce exactly one rebuild, not two',
      );

      // Key is written so subsequent opens skip the sweep entirely.
      final key = await db
          .customSelect(
            'SELECT value_json FROM settings WHERE key = ? AND value_json = ?',
            variables: [
              Variable.withString(sectionRuleVersionKey),
              Variable.withString('"$kSectionRuleVersion"'),
            ],
          )
          .get();
      expect(key, isNotEmpty, reason: 'sectionRuleVersionKey must be written');

      await db.close();
    });
  });

  group('taxonomy v33 canonical rebuild', () {
    test(
      'normalizes legacy assumed subjects and refreshes effective defaults',
      () async {
        final db = CompendiumDatabase(NativeDatabase.memory());
        final repos = CompendiumRepositories(db, contraTaxonomy);
        addTearDown(db.close);

        await repos.dances.create(
          Dance(
            id: 'v33-canonical',
            title: 'v33 canonical',
            figures: [
              Figure(
                move: 'box_circulate',
                params: {'who': 'partners'},
                assumedSubject: true,
              ),
              Figure(move: 'figure_8'),
              Figure(move: 'box_circulate', params: {'who': 'partners'}),
            ],
            createdAt: DateTime.utc(2026),
            updatedAt: DateTime.utc(2026),
          ),
        );

        final beforeJson =
            (await db
                    .customSelect(
                      'SELECT figures_json FROM dances WHERE id = ?',
                      variables: [Variable.withString('v33-canonical')],
                    )
                    .getSingle())
                .read<String>('figures_json');
        expect(beforeJson, contains('"assumedSubject":true'));
        expect(beforeJson, contains('"who":"partners"'));
        for (final key in [
          purgeCorruptionRepairDoneKey,
          inversePairNormalisationDoneKey,
          starPromenadeHandRemovalDoneKey,
          gripSingleFileCanonicalInclusionDoneKey,
          promenadeTurnCircleWordingCanonicalRebuildDoneKey,
          compactDosidoSeesawCanonicalRebuildDoneKey,
          modifierContainerCanonicalRebuildDoneKey,
          taxonomyV37CanonicalRebuildDoneKey,
          taxonomyV38CanonicalRebuildDoneKey,
          taxonomyV39CanonicalRebuildDoneKey,
          ecdTaxonomyCanonicalRebuildDoneKey,
          squareTaxonomyCanonicalRebuildDoneKey,
          ecdTaxonomyV2CanonicalRebuildDoneKey,
          chainHandBackfillDoneKey,
        ]) {
          await repos.settings.set(key, 'done');
        }
        await repos.settings.set(sectionRuleVersionKey, kSectionRuleVersion);
        await db.customUpdate(
          'UPDATE dance_figures SET canonical_text = CASE idx '
          'WHEN 0 THEN ? WHEN 1 THEN ? WHEN 2 THEN ? END WHERE dance_id = ?',
          variables: [
            Variable.withString('partners box circulate'),
            Variable.withString('ones figure 8 half'),
            Variable.withString('partners box circulate'),
            Variable.withString('v33-canonical'),
          ],
          updates: {db.danceFigures},
        );
        await db.customUpdate(
          'UPDATE dance_fts SET figures_text = ? WHERE dance_id = ?',
          variables: [
            Variable.withString(
              'partners box circulate ones figure 8 half partners box circulate',
            ),
            Variable.withString('v33-canonical'),
          ],
        );
        final marker = await db
            .customSelect(
              'SELECT 1 FROM settings WHERE key = ?',
              variables: [
                Variable.withString(taxonomyV33CanonicalRebuildDoneKey),
              ],
            )
            .get();
        expect(marker, isEmpty);

        await repos.ensureMigrated();

        final rows = await db
            .customSelect(
              'SELECT idx, canonical_text FROM dance_figures '
              'WHERE dance_id = ? ORDER BY idx',
              variables: [Variable.withString('v33-canonical')],
            )
            .get();
        expect(rows.map((row) => row.read<String>('canonical_text')).toList(), [
          'role2s box circulate',
          'ones half figure 8',
          'partners box circulate',
        ]);
        final fts = await db
            .customSelect(
              'SELECT figures_text FROM dance_fts WHERE dance_id = ?',
              variables: [Variable.withString('v33-canonical')],
            )
            .getSingle();
        expect(
          fts.read<String>('figures_text'),
          'role2s box circulate ones half figure 8 partners box circulate',
        );
        final afterJson =
            (await db
                    .customSelect(
                      'SELECT figures_json FROM dances WHERE id = ?',
                      variables: [Variable.withString('v33-canonical')],
                    )
                    .getSingle())
                .read<String>('figures_json');
        expect(afterJson, isNot(beforeJson));
        expect(afterJson, isNot(contains('"assumedSubject":true')));
        expect(afterJson, contains('"who":"partners"'));

        final completed = await db
            .customSelect(
              'SELECT value_json FROM settings WHERE key = ?',
              variables: [
                Variable.withString(taxonomyV33CanonicalRebuildDoneKey),
              ],
            )
            .getSingle();
        expect(completed.read<String>('value_json'), '"done"');
      },
    );
  });

  group('taxonomy v34 mad robin canonical rebuild', () {
    test(
      'normalizes assumed TCB subjects and retries safely after interruption',
      () async {
        final db = CompendiumDatabase(NativeDatabase.memory());
        final repos = _FailingOnceRepositories(db, contraTaxonomy);
        addTearDown(db.close);

        final legacyFigures = [
          Figure(
            move: 'mad_robin',
            params: const {'direction': 'clockwise', 'whom': 'neighbors'},
            assumedSubject: true,
          ),
          Figure.meanwhile(
            figures: [
              Figure(
                move: 'mad_robin',
                params: const {
                  'direction': 'counterclockwise',
                  'whom': 'partners',
                },
                assumedSubject: true,
              ),
              Figure(
                move: 'swing',
                params: const {'who': 'partners', 'beats': 16},
              ),
            ],
            beats: 8,
          ),
          Figure(
            move: 'mad_robin',
            params: const {
              'who': 'ones',
              'direction': 'clockwise',
              'whom': 'partners',
            },
            assumedSubject: true,
          ),
        ];
        await repos.dances.create(
          Dance(
            id: 'v34-canonical',
            title: 'v34 canonical',
            figures: legacyFigures,
            createdAt: DateTime.utc(2026),
            updatedAt: DateTime.utc(2026),
          ),
        );
        // Seed the pre-v34 persisted shape below the repository write
        // convergence point. This keeps the test focused on ensureMigrated's
        // source rewrite and retry-safe rebuild rather than the later ingress
        // guard.
        await db.customUpdate(
          'UPDATE dances SET figures_json = ? WHERE id = ?',
          variables: [
            Variable<String>(encodeFigures(legacyFigures)),
            Variable<String>('v34-canonical'),
          ],
          updates: {db.dances},
        );
        final legacy = await db
            .customSelect(
              'SELECT figures_json FROM dances WHERE id = ?',
              variables: [Variable<String>('v34-canonical')],
            )
            .getSingle();
        final legacyFirst =
            (jsonDecode(legacy.read<String>('figures_json')) as List<dynamic>)
                    .first
                as Map<String, dynamic>;
        expect(
          (legacyFirst['params'] as Map<String, dynamic>).containsKey('who'),
          isFalse,
        );
        expect(legacyFirst['assumedSubject'], isTrue);

        for (final key in [
          purgeCorruptionRepairDoneKey,
          inversePairNormalisationDoneKey,
          starPromenadeHandRemovalDoneKey,
          gripSingleFileCanonicalInclusionDoneKey,
          promenadeTurnCircleWordingCanonicalRebuildDoneKey,
          compactDosidoSeesawCanonicalRebuildDoneKey,
          chainHandBackfillDoneKey,
          taxonomyV33CanonicalRebuildDoneKey,
        ]) {
          await repos.settings.set(key, 'done');
        }
        await repos.settings.set(sectionRuleVersionKey, kSectionRuleVersion);

        await db.customUpdate(
          'UPDATE dance_figures SET canonical_text = ? WHERE dance_id = ?',
          variables: [
            Variable<String>('stale canonical'),
            Variable<String>('v34-canonical'),
          ],
          updates: {db.danceFigures},
        );
        await db.customUpdate(
          'UPDATE dance_fts SET figures_text = ? WHERE dance_id = ?',
          variables: [
            Variable<String>('stale figures'),
            Variable<String>('v34-canonical'),
          ],
        );

        await expectLater(repos.ensureMigrated(), throwsA(isA<StateError>()));
        expect(repos.rebuildAttempts, 1);

        final rewritten = await db
            .customSelect(
              'SELECT figures_json FROM dances WHERE id = ?',
              variables: [Variable<String>('v34-canonical')],
            )
            .getSingle();
        final rewrittenFigures =
            jsonDecode(rewritten.read<String>('figures_json')) as List<dynamic>;
        final rewrittenFirst = rewrittenFigures[0] as Map<String, dynamic>;
        final rewrittenMeanwhile = rewrittenFigures[1] as Map<String, dynamic>;
        final rewrittenMeanwhileParams =
            rewrittenMeanwhile['params'] as Map<String, dynamic>;
        final rewrittenNested =
            (rewrittenMeanwhileParams['figures'] as List<dynamic>)[0]
                as Map<String, dynamic>;
        final rewrittenExplicit = rewrittenFigures[2] as Map<String, dynamic>;
        expect(
          (rewrittenFirst['params'] as Map<String, dynamic>)['who'],
          ParamVocab.unspecified,
        );
        expect(rewrittenFirst.containsKey('assumedSubject'), isFalse);
        expect(
          (rewrittenNested['params'] as Map<String, dynamic>)['who'],
          ParamVocab.unspecified,
        );
        expect(rewrittenNested.containsKey('assumedSubject'), isFalse);
        expect(
          (rewrittenExplicit['params'] as Map<String, dynamic>)['who'],
          'ones',
        );
        expect(rewrittenExplicit['assumedSubject'], isTrue);
        final pendingRebuild = await db
            .customSelect(
              'SELECT 1 FROM settings WHERE key = ? AND deleted_at IS NULL',
              variables: [Variable<String>(derivedRebuildRequiredKey)],
            )
            .get();
        expect(pendingRebuild, isNotEmpty);
        final incomplete = await db
            .customSelect(
              'SELECT 1 FROM settings WHERE key = ? AND deleted_at IS NULL',
              variables: [Variable<String>(taxonomyV34CanonicalRebuildDoneKey)],
            )
            .get();
        expect(incomplete, isEmpty);

        await repos.ensureMigrated();
        expect(repos.rebuildAttempts, 2);

        final dance = (await repos.dances.getById('v34-canonical'))!;
        final expectedCanonical = [
          'mad robin once clockwise neighbors',
          'mad robin once counterclockwise partners',
          'partners swing',
          'ones mad robin once clockwise partners',
        ];
        final rows = await db
            .customSelect(
              'SELECT canonical_text FROM dance_figures '
              'WHERE dance_id = ? ORDER BY idx',
              variables: [Variable<String>('v34-canonical')],
            )
            .get();
        expect(
          rows.map((row) => row.read<String>('canonical_text')).toList(),
          expectedCanonical,
        );
        final expectedFts = [
          expectedCanonical[0],
          'mad robin once counterclockwise partners meanwhile partners swing',
          expectedCanonical[1],
          expectedCanonical[2],
          expectedCanonical[3],
        ].join(' ');
        final fts = await db
            .customSelect(
              'SELECT figures_text FROM dance_fts WHERE dance_id = ?',
              variables: [Variable<String>('v34-canonical')],
            )
            .getSingle();
        expect(fts.read<String>('figures_text'), expectedFts);
        final pendingAfterRetry = await db
            .customSelect(
              'SELECT 1 FROM settings WHERE key = ? AND deleted_at IS NULL',
              variables: [Variable<String>(derivedRebuildRequiredKey)],
            )
            .get();
        expect(pendingAfterRetry, isEmpty);
        final completed = await db
            .customSelect(
              'SELECT value_json FROM settings WHERE key = ? AND deleted_at IS NULL',
              variables: [Variable<String>(taxonomyV34CanonicalRebuildDoneKey)],
            )
            .getSingle();
        expect(completed.read<String>('value_json'), '"done"');
        expect(figuresOf(dance).first.params['who'], ParamVocab.unspecified);
        expect(
          figuresOf(dance)[1].subFigures.first.params['who'],
          ParamVocab.unspecified,
        );
        expect(figuresOf(dance)[2].params['who'], 'ones');
        expect(figuresOf(dance)[2].assumedSubject, isTrue);
      },
    );
  });

  group('modifier container canonical rebuild', () {
    test(
      'refreshes structural canonical and FTS text once when marker is absent',
      () async {
        final db = CompendiumDatabase(NativeDatabase.memory());
        final repos = _CountingRepositories(db, contraTaxonomy);
        addTearDown(db.close);

        final figure = Figure.modifier(
          figures: [
            Figure(move: 'swing'),
            Figure.meanwhile(
              figures: [
                Figure(move: 'petronella'),
                Figure(move: 'circle'),
              ],
              beats: 8,
            ),
          ],
          beats: 8,
        );
        await repos.dances.create(
          Dance(
            id: 'modifier-canonical-rebuild',
            title: 'Modifier canonical rebuild',
            figures: [figure],
            createdAt: DateTime.utc(2026),
            updatedAt: DateTime.utc(2026),
          ),
        );
        await _markPre1192SweepsComplete(repos);
        await repos.settings.remove(modifierContainerCanonicalRebuildDoneKey);
        await db.customUpdate(
          'UPDATE dance_figures SET canonical_text = ? WHERE dance_id = ?',
          variables: [
            Variable<String>('stale canonical'),
            Variable<String>('modifier-canonical-rebuild'),
          ],
        );
        await db.customUpdate(
          'UPDATE dance_fts SET figures_text = ? WHERE dance_id = ?',
          variables: [
            Variable<String>('stale FTS'),
            Variable<String>('modifier-canonical-rebuild'),
          ],
        );

        final expected = FigureRenderer(contraTaxonomy).renderCanonical(figure);
        await repos.ensureMigrated();

        final indexed = await db
            .customSelect(
              'SELECT canonical_text FROM dance_figures WHERE dance_id = ?',
              variables: [Variable<String>('modifier-canonical-rebuild')],
            )
            .get();
        expect(
          indexed.map((row) => row.read<String>('canonical_text')),
          containsAll(['partners swing', 'petronella', 'circle left 3 places']),
        );
        final fts = await db
            .customSelect(
              'SELECT figures_text FROM dance_fts WHERE dance_id = ?',
              variables: [Variable<String>('modifier-canonical-rebuild')],
            )
            .getSingle();
        expect(fts.read<String>('figures_text'), contains(expected));

        final marker = await db
            .customSelect(
              'SELECT value_json FROM settings WHERE key = ? '
              'AND deleted_at IS NULL',
              variables: [
                Variable<String>(modifierContainerCanonicalRebuildDoneKey),
              ],
            )
            .getSingle();
        expect(marker.read<String>('value_json'), '"done"');

        await _expectNoRebuildOnRelaunch(db, contraTaxonomy);
      },
    );
  });

  group('taxonomy v37 canonical rebuild', () {
    test(
      'a courtesy turn with no stated direction re-derives as counterclockwise',
      () async {
        final db = CompendiumDatabase(NativeDatabase.memory());
        final repos = _CountingRepositories(db, contraTaxonomy);
        addTearDown(db.close);

        final unstated = Figure(
          move: 'courtesy_turn',
          params: {'who': 'partners', 'beats': 4},
        );
        final stated = Figure(
          move: 'courtesy_turn',
          params: {'who': 'partners', 'direction': 'clockwise', 'beats': 4},
        );
        await repos.dances.create(
          Dance(
            id: 'v37-courtesy',
            title: 'v37 courtesy turns',
            figures: [unstated, stated],
            createdAt: DateTime.utc(2026),
            updatedAt: DateTime.utc(2026),
          ),
        );
        await _markPre1192SweepsComplete(repos);
        await repos.settings.remove(taxonomyV37CanonicalRebuildDoneKey);
        // What a v36 install derived for both figures.
        await db.customUpdate(
          'UPDATE dance_figures SET canonical_text = ? WHERE dance_id = ?',
          variables: [
            Variable<String>('partners courtesy turn clockwise'),
            Variable<String>('v37-courtesy'),
          ],
        );
        await db.customUpdate(
          'UPDATE dance_fts SET figures_text = ? WHERE dance_id = ?',
          variables: [
            Variable<String>('stale FTS'),
            Variable<String>('v37-courtesy'),
          ],
        );
        final sourceBefore =
            (await db
                    .customSelect(
                      'SELECT figures_json FROM dances WHERE id = ?',
                      variables: [Variable<String>('v37-courtesy')],
                    )
                    .getSingle())
                .read<String>('figures_json');

        await repos.ensureMigrated();

        final indexed = await db
            .customSelect(
              'SELECT canonical_text FROM dance_figures WHERE dance_id = ? '
              'ORDER BY idx',
              variables: [Variable<String>('v37-courtesy')],
            )
            .get();
        expect(indexed.map((row) => row.read<String>('canonical_text')), [
          'partners courtesy turn counterclockwise',
          'partners courtesy turn clockwise',
        ]);
        final fts = await db
            .customSelect(
              'SELECT figures_text FROM dance_fts WHERE dance_id = ?',
              variables: [Variable<String>('v37-courtesy')],
            )
            .getSingle();
        expect(
          fts.read<String>('figures_text'),
          contains('partners courtesy turn counterclockwise'),
        );
        // Source JSON is untouched: only derived text was stale.
        final sourceAfter =
            (await db
                    .customSelect(
                      'SELECT figures_json FROM dances WHERE id = ?',
                      variables: [Variable<String>('v37-courtesy')],
                    )
                    .getSingle())
                .read<String>('figures_json');
        expect(sourceAfter, sourceBefore);

        final marker = await db
            .customSelect(
              'SELECT value_json FROM settings WHERE key = ? '
              'AND deleted_at IS NULL',
              variables: [Variable<String>(taxonomyV37CanonicalRebuildDoneKey)],
            )
            .getSingle();
        expect(marker.read<String>('value_json'), '"done"');

        await _expectNoRebuildOnRelaunch(db, contraTaxonomy);
      },
    );
  });

  group('taxonomy v38 canonical rebuild', () {
    test(
      'a figure with no stated circle places re-derives with the new default',
      () async {
        final db = CompendiumDatabase(NativeDatabase.memory());
        final repos = _CountingRepositories(db, contraTaxonomy);
        addTearDown(db.close);

        final unstated = Figure(move: 'circle', params: {'beats': 8});
        final stated = Figure(
          move: 'circle',
          params: {'places': 4, 'beats': 8},
        );
        await repos.dances.create(
          Dance(
            id: 'v38-circle',
            title: 'v38 circles',
            figures: [unstated, stated],
            createdAt: DateTime.utc(2026),
            updatedAt: DateTime.utc(2026),
          ),
        );
        await _markPre1192SweepsComplete(repos);
        await repos.settings.remove(taxonomyV38CanonicalRebuildDoneKey);
        // What a v37 install derived for both figures.
        await db.customUpdate(
          'UPDATE dance_figures SET canonical_text = ? WHERE dance_id = ?',
          variables: [
            Variable<String>('circle left 4 places'),
            Variable<String>('v38-circle'),
          ],
        );
        final sourceBefore =
            (await db
                    .customSelect(
                      'SELECT figures_json FROM dances WHERE id = ?',
                      variables: [Variable<String>('v38-circle')],
                    )
                    .getSingle())
                .read<String>('figures_json');

        await repos.ensureMigrated();

        final indexed = await db
            .customSelect(
              'SELECT canonical_text FROM dance_figures WHERE dance_id = ? '
              'ORDER BY idx',
              variables: [Variable<String>('v38-circle')],
            )
            .get();
        expect(indexed.map((row) => row.read<String>('canonical_text')), [
          'circle left 3 places',
          'circle left 4 places',
        ]);
        // Source JSON is untouched: only derived text was stale.
        final sourceAfter =
            (await db
                    .customSelect(
                      'SELECT figures_json FROM dances WHERE id = ?',
                      variables: [Variable<String>('v38-circle')],
                    )
                    .getSingle())
                .read<String>('figures_json');
        expect(sourceAfter, sourceBefore);

        final marker = await db
            .customSelect(
              'SELECT value_json FROM settings WHERE key = ? '
              'AND deleted_at IS NULL',
              variables: [Variable<String>(taxonomyV38CanonicalRebuildDoneKey)],
            )
            .getSingle();
        expect(marker.read<String>('value_json'), '"done"');

        await _expectNoRebuildOnRelaunch(db, contraTaxonomy);
      },
    );
  });

  group('taxonomy v39 canonical rebuild (#2120)', () {
    test('an other fraction re-derives as its amount or as unstated', () async {
      final db = CompendiumDatabase(NativeDatabase.memory());
      final repos = _CountingRepositories(db, contraTaxonomy);
      addTearDown(db.close);

      await repos.dances.create(
        Dance(
          id: 'v39-other',
          title: 'v39 fractions',
          figures: [
            Figure(
              move: 'figure_8',
              params: {'fraction': 'other', 'where': 'none', 'beats': 8},
            ),
            Figure(
              move: 'figure_8',
              params: {
                'fraction': 'other',
                'amount': 1.5,
                'where': 'none',
                'beats': 24,
              },
            ),
          ],
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
        ),
      );
      await _markPre1192SweepsComplete(repos);
      await repos.settings.remove(taxonomyV39CanonicalRebuildDoneKey);
      // What a v38 install derived: the bare word "other".
      await db.customUpdate(
        'UPDATE dance_figures SET canonical_text = ? WHERE dance_id = ?',
        variables: [
          Variable<String>('ones other figure 8'),
          Variable<String>('v39-other'),
        ],
      );
      final sourceBefore =
          (await db
                  .customSelect(
                    'SELECT figures_json FROM dances WHERE id = ?',
                    variables: [Variable<String>('v39-other')],
                  )
                  .getSingle())
              .read<String>('figures_json');

      await repos.ensureMigrated();

      final indexed = await db
          .customSelect(
            'SELECT canonical_text FROM dance_figures WHERE dance_id = ? '
            'ORDER BY idx',
            variables: [Variable<String>('v39-other')],
          )
          .get();
      expect(indexed.map((row) => row.read<String>('canonical_text')), [
        'ones unstated amount figure 8',
        'ones 1½ figure 8',
      ]);
      // No amount is invented for the legacy row: source JSON is untouched.
      final sourceAfter =
          (await db
                  .customSelect(
                    'SELECT figures_json FROM dances WHERE id = ?',
                    variables: [Variable<String>('v39-other')],
                  )
                  .getSingle())
              .read<String>('figures_json');
      expect(sourceAfter, sourceBefore);
      expect(
        repos.oneTimeRepairMarkers,
        contains(taxonomyV39CanonicalRebuildDoneKey),
      );

      await _expectNoRebuildOnRelaunch(db, contraTaxonomy);
    });
  });

  group('ECD taxonomy v2 canonical rebuild (#2862)', () {
    test('a double Mad Robin indexed on v1 re-derives with "double"', () async {
      final db = CompendiumDatabase(NativeDatabase.memory());
      final repos = _CountingRepositories(db, shippedTaxonomies.anyForm);
      addTearDown(db.close);

      await repos.dances.create(
        Dance(
          id: 'ecd-double-mad-robin',
          title: 'An English dance',
          form: DanceForm.ecd,
          figures: [
            Figure(
              move: 'ecd_mad_robin',
              params: {
                'who': ['ones'],
                'whom': 'twos',
                'double': true,
                'beats': 8,
              },
            ),
          ],
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
        ),
      );
      await _markPre1192SweepsComplete(repos);
      await repos.settings.remove(ecdTaxonomyV2CanonicalRebuildDoneKey);
      // What a build on ECD taxonomy v1 derived: no `double` in its
      // template.
      await db.customUpdate(
        'UPDATE dance_figures SET canonical_text = ? WHERE dance_id = ?',
        variables: [
          Variable<String>('ones mad robin around twos'),
          Variable<String>('ecd-double-mad-robin'),
        ],
      );
      final sourceBefore =
          (await db
                  .customSelect(
                    'SELECT figures_json FROM dances WHERE id = ?',
                    variables: [Variable<String>('ecd-double-mad-robin')],
                  )
                  .getSingle())
              .read<String>('figures_json');

      await repos.ensureMigrated();

      final indexed = await db
          .customSelect(
            'SELECT canonical_text FROM dance_figures WHERE dance_id = ?',
            variables: [Variable<String>('ecd-double-mad-robin')],
          )
          .get();
      expect(indexed.map((row) => row.read<String>('canonical_text')), [
        'ones double mad robin around twos',
      ]);
      // Only the index is rebuilt: the stored figure is untouched.
      final sourceAfter =
          (await db
                  .customSelect(
                    'SELECT figures_json FROM dances WHERE id = ?',
                    variables: [Variable<String>('ecd-double-mad-robin')],
                  )
                  .getSingle())
              .read<String>('figures_json');
      expect(sourceAfter, sourceBefore);
      expect(
        repos.oneTimeRepairMarkers,
        contains(ecdTaxonomyV2CanonicalRebuildDoneKey),
      );
      expect(
        await repos.settings.get(ecdTaxonomyV2CanonicalRebuildDoneKey),
        isNotNull,
        reason: 'the marker is written',
      );

      await _expectNoRebuildOnRelaunch(db, shippedTaxonomies.anyForm);
    });
  });

  group('ECD taxonomy canonical rebuild (ADR-006)', () {
    test(
      'an ecd_ figure indexed while unknown re-derives as a movement',
      () async {
        final db = CompendiumDatabase(NativeDatabase.memory());
        final repos = _CountingRepositories(db, shippedTaxonomies.anyForm);
        addTearDown(db.close);

        await repos.dances.create(
          Dance(
            id: 'ecd-known',
            title: 'An English dance',
            form: DanceForm.ecd,
            figures: [
              Figure(
                move: 'ecd_cast',
                params: {
                  'who': ['ones'],
                  'direction': 'down',
                  'beats': 8,
                },
              ),
            ],
            createdAt: DateTime.utc(2026),
            updatedAt: DateTime.utc(2026),
          ),
        );
        await _markPre1192SweepsComplete(repos);
        await repos.settings.remove(ecdTaxonomyCanonicalRebuildDoneKey);
        // What a build without the ECD taxonomy derived: the bare move ID.
        await db.customUpdate(
          'UPDATE dance_figures SET canonical_text = ? WHERE dance_id = ?',
          variables: [
            Variable<String>('ecd_cast'),
            Variable<String>('ecd-known'),
          ],
        );

        await repos.ensureMigrated();

        final indexed = await db
            .customSelect(
              'SELECT canonical_text FROM dance_figures WHERE dance_id = ?',
              variables: [Variable<String>('ecd-known')],
            )
            .get();
        expect(indexed.map((row) => row.read<String>('canonical_text')), [
          'ones cast down',
        ]);
        expect(
          repos.oneTimeRepairMarkers,
          contains(ecdTaxonomyCanonicalRebuildDoneKey),
        );

        await _expectNoRebuildOnRelaunch(db, shippedTaxonomies.anyForm);
      },
    );
  });

  group('Square taxonomy canonical rebuild (ADR-007)', () {
    test('an sq_ figure indexed while unknown re-derives as a call', () async {
      final db = CompendiumDatabase(NativeDatabase.memory());
      final repos = _CountingRepositories(db, shippedTaxonomies.anyForm);
      addTearDown(db.close);

      await repos.dances.create(
        Dance(
          id: 'sq-known',
          title: 'A square',
          form: DanceForm.square,
          figures: [
            Figure(
              move: 'sq_swing',
              params: {'who': 'heads', 'whom': 'opposites'},
            ),
          ],
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
        ),
      );
      await _markPre1192SweepsComplete(repos);
      await repos.settings.remove(squareTaxonomyCanonicalRebuildDoneKey);
      // What a build without the square taxonomy derived: the bare move ID.
      await db.customUpdate(
        'UPDATE dance_figures SET canonical_text = ? WHERE dance_id = ?',
        variables: [Variable<String>('sq_swing'), Variable<String>('sq-known')],
      );

      await repos.ensureMigrated();

      final indexed = await db
          .customSelect(
            'SELECT canonical_text FROM dance_figures WHERE dance_id = ?',
            variables: [Variable<String>('sq-known')],
          )
          .get();
      expect(indexed.map((row) => row.read<String>('canonical_text')), [
        'heads swing opposites',
      ]);
      expect(
        repos.oneTimeRepairMarkers,
        contains(squareTaxonomyCanonicalRebuildDoneKey),
      );

      await _expectNoRebuildOnRelaunch(db, shippedTaxonomies.anyForm);
    });
  });

  group('taxonomy v35 figure normalization', () {
    // invalid-fixture: these figures deliberately use the pre-v35 persisted vocabulary
    test('rewrites legacy keys and nested structural figures', () async {
      final db = CompendiumDatabase(NativeDatabase.memory());
      final repos = CompendiumRepositories(db, contraTaxonomy);
      addTearDown(db.close);

      final legacyFigures = [
        Figure(
          move: 'pull_by_dancers',
          params: const {'who': 'partners', 'hand': 'left'},
        ),
        Figure.meanwhile(
          figures: [
            Figure(move: 'circle', params: const {'turn': 'left', 'beats': 8}),
            Figure(move: 'swing'),
          ],
          beats: 8,
        ),
        Figure.modifier(
          figures: [
            Figure(
              move: 'pull_by_dancers',
              params: const {'who': 'partners', 'hand': 'left'},
            ),
            Figure.meanwhile(
              figures: [
                Figure(
                  move: 'circle',
                  params: const {'turn': 'left', 'beats': 8},
                ),
                Figure(move: 'swing'),
              ],
              beats: 8,
            ),
          ],
          beats: 8,
        ),
      ];
      await repos.dances.create(
        Dance(
          id: 'v35-normalization',
          title: 'v35 normalization',
          figures: legacyFigures,
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
        ),
      );
      await db.customUpdate(
        'UPDATE dances SET figures_json = ? WHERE id = ?',
        variables: [
          Variable<String>(encodeFigures(legacyFigures)),
          Variable<String>('v35-normalization'),
        ],
        updates: {db.dances},
      );
      await repos.settings.set(taxonomyV35FigureNormalizationDoneKey, 'false');

      await repos.ensureMigrated();

      final dance = (await repos.dances.getById('v35-normalization'))!;
      expect(figuresOf(dance)[0].move, 'pull_by');
      expect(figuresOf(dance)[0].params, {'who': 'partners', 'hand': 'left'});
      final circle = figuresOf(
        dance,
      )[1].subFigures.firstWhere((figure) => figure.move == 'circle');
      expect(circle.params['direction'], 'left');
      expect(circle.params.containsKey('turn'), isFalse);
      final modifier = figuresOf(dance)[2];
      expect(modifier.subFigures.first.move, 'pull_by');
      final nestedCircle = modifier.subFigures[1].subFigures.first;
      expect(nestedCircle.params['direction'], 'left');
      expect(nestedCircle.params.containsKey('turn'), isFalse);
      final marker = await db
          .customSelect(
            'SELECT value_json FROM settings WHERE key = ?',
            variables: [
              Variable.withString(taxonomyV35FigureNormalizationDoneKey),
            ],
          )
          .getSingle();
      expect(marker.read<String>('value_json'), 'true');
    });

    // invalid-fixture: this exercises a v35 database that predates the taxonomy migration marker
    test('runs when the taxonomy marker is absent', () async {
      final db = CompendiumDatabase(NativeDatabase.memory());
      final repos = CompendiumRepositories(db, contraTaxonomy);
      addTearDown(db.close);

      final legacyFigures = [
        Figure(
          move: 'pull_by_dancers',
          params: const {'who': 'partners', 'hand': 'left'},
        ),
        Figure(move: 'circle', params: const {'turn': 'left'}),
      ];
      await repos.dances.create(
        Dance(
          id: 'v35-absent-marker',
          title: 'v35 absent marker',
          figures: legacyFigures,
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
        ),
      );
      await db.customUpdate(
        'UPDATE dances SET figures_json = ? WHERE id = ?',
        variables: [
          Variable<String>(encodeFigures(legacyFigures)),
          Variable<String>('v35-absent-marker'),
        ],
        updates: {db.dances},
      );

      await repos.ensureMigrated();

      final dance = (await repos.dances.getById('v35-absent-marker'))!;
      expect(figuresOf(dance).first.move, 'pull_by');
      expect(figuresOf(dance)[1].params, {'direction': 'left'});
      final marker = await db
          .customSelect(
            'SELECT value_json FROM settings WHERE key = ? AND deleted_at IS NULL',
            variables: [
              Variable.withString(taxonomyV35FigureNormalizationDoneKey),
            ],
          )
          .getSingle();
      expect(marker.read<String>('value_json'), 'true');
    });
  });

  group('purge-corruption repair (#429/#466)', () {
    test(
      'ensureMigrated removes legacy corrupt rows once and marks it done',
      () async {
        final db = CompendiumDatabase(NativeDatabase.memory());
        final repos = CompendiumRepositories(db, contraTaxonomy);
        addTearDown(db.close);

        // A healthy dance + a program whose slot references it, plus a VALID
        // owner->target relatedDance link (both dances present) that the
        // destructive repair sweep must PRESERVE.
        await repos.dances.create(
          Dance(
            id: 'd-target',
            title: 'Target Dance',
            createdAt: DateTime.utc(2026),
            updatedAt: DateTime.utc(2026),
          ),
        );
        await repos.dances.create(
          Dance(
            id: 'd-ok',
            title: 'Good Dance',
            links: [
              DanceLink(
                id: 'l-good',
                kind: LinkKind.relatedDance,
                targetDanceId: 'd-target',
              ),
            ],
            createdAt: DateTime.utc(2026),
            updatedAt: DateTime.utc(2026),
          ),
        );
        await repos.programs.create(
          Program(
            id: 'p1',
            title: 'Set',
            slots: [ProgramSlot(id: 's-ok', position: 0, danceId: 'd-ok')],
            createdAt: DateTime.utc(2026),
            updatedAt: DateTime.utc(2026),
          ),
        );

        // Inject the two row shapes a pre-fix hard purge would have left: a
        // (danceId, text)-both-null slot (#429) and a relatedDance link whose
        // target was SET NULL (#466). Written raw so they bypass the domain
        // guards, exactly like a legacy on-disk database.
        await db.customStatement(
          'INSERT INTO program_slots (id, program_id, position, dance_id, '
          'text, is_alt) VALUES (?, ?, ?, NULL, NULL, 0)',
          ['s-bad', 'p1', 1],
        );
        await db.customStatement(
          'INSERT INTO dance_links (id, dance_id, kind, target_dance_id) '
          'VALUES (?, ?, ?, NULL)',
          ['l-bad', 'd-ok', LinkKind.relatedDance.name],
        );

        await repos.ensureMigrated();

        // The corrupt rows are gone; the healthy rows — including the VALID
        // relatedDance link — survive untouched (the sweep is not over-eager).
        final slots = await db
            .customSelect('SELECT id FROM program_slots ORDER BY id')
            .get();
        expect(slots.map((r) => r.read<String>('id')), ['s-ok']);
        final links = await db
            .customSelect('SELECT id FROM dance_links ORDER BY id')
            .get();
        expect(links.map((r) => r.read<String>('id')), ['l-good']);

        // Loads succeed after the repair, and the valid link still hydrates.
        final programs = await repos.programs.listAll();
        expect(programs.single.slots.single.danceId, 'd-ok');
        final loadedDances = await repos.dances.listAll();
        expect(loadedDances, hasLength(2));
        final owner = loadedDances.firstWhere((d) => d.id == 'd-ok');
        expect(owner.links.single.id, 'l-good');
        expect(owner.links.single.targetDanceId, 'd-target');

        // The database is referentially clean and its FTS index is a perfect
        // 1:1 mirror of `dances`. We compare the ORDERED id multisets (not just
        // row counts): dance_fts.dance_id is an unconstrained FTS column, so a
        // count-only check would pass even if one dance were missing while
        // another had a duplicate row. Comparing sorted id lists catches
        // missing, orphaned, and duplicated FTS rows alike.
        final fkViolations = await db
            .customSelect('PRAGMA foreign_key_check')
            .get();
        expect(fkViolations, isEmpty, reason: 'no dangling FKs after repair');
        final ftsIds =
            (await db
                    .customSelect(
                      'SELECT dance_id FROM dance_fts ORDER BY dance_id',
                    )
                    .get())
                .map((r) => r.read<String>('dance_id'))
                .toList();
        final danceIds =
            (await db.customSelect('SELECT id FROM dances ORDER BY id').get())
                .map((r) => r.read<String>('id'))
                .toList();
        expect(
          ftsIds,
          danceIds,
          reason: 'dance_fts must be an exact 1:1 mirror of dances',
        );

        // The one-shot marker is durably recorded.
        final marker = await db
            .customSelect(
              'SELECT value_json FROM settings WHERE key = ?',
              variables: [Variable.withString(purgeCorruptionRepairDoneKey)],
            )
            .get();
        expect(marker, hasLength(1));
      },
    );

    test('skips the repair when the done-marker is already set', () async {
      final db = CompendiumDatabase(NativeDatabase.memory());
      final repos = CompendiumRepositories(db, contraTaxonomy);
      addTearDown(db.close);

      // Pre-stamp the marker (this first statement also triggers onCreate), so
      // a later corrupt row must be left alone — the sweep runs at most once.
      await db.customStatement(
        'INSERT OR REPLACE INTO settings (key, value_json) VALUES (?, ?)',
        [purgeCorruptionRepairDoneKey, 'true'],
      );
      await repos.programs.create(
        Program(
          id: 'p1',
          title: 'Set',
          slots: [ProgramSlot(id: 's-ok', position: 0, text: 'Waltz')],
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
        ),
      );
      await db.customStatement(
        'INSERT INTO program_slots (id, program_id, position, dance_id, text, '
        'is_alt) VALUES (?, ?, ?, NULL, NULL, 0)',
        ['s-bad', 'p1', 1],
      );

      await repos.ensureMigrated();

      final slots = await db
          .customSelect('SELECT id FROM program_slots ORDER BY id')
          .get();
      expect(slots.map((r) => r.read<String>('id')), ['s-bad', 's-ok']);
    });
  });

  group('CallersBox roll-away role repair (#1192)', () {
    test(
      'repairs only exact legacy figures and preserves dance metadata',
      () async {
        final db = CompendiumDatabase(NativeDatabase.memory());
        final repos = CompendiumRepositories(db, contraTaxonomy);
        addTearDown(db.close);

        final meanwhile = Figure.meanwhile(
          beats: 8,
          extraParams: {'preserve': 'container metadata'},
          figures: [
            Figure(
              move: 'roll_away',
              params: {'who': 'neighbors', 'beats': 4},
              note: 'role2s roll right, role1s side-step left',
            ),
            Figure(move: 'figure_8', note: 'untouched sibling'),
          ],
        );
        final affected = _rollAwayDance(
          id: 'callersbox-affected',
          figures: [
            Figure(
              move: 'roll_away',
              params: {'who': 'partners', 'beats': 4},
              note: 'role1s roll left, role2s step aside right',
            ),
            meanwhile,
          ],
          provenance: Provenance(
            source: ProvenanceSource.callersbox,
            externalId: 'affected',
            importedAt: DateTime.utc(2024),
          ),
        );
        final nonCallersBox = _rollAwayDance(
          id: 'other-source',
          figures: [
            Figure(
              move: 'roll_away',
              params: {'who': 'neighbors'},
              note: 'role1s roll right, role2s side-step left',
            ),
          ],
          provenance: Provenance(
            source: ProvenanceSource.json,
            importedAt: DateTime.utc(2024),
          ),
        );
        final absentProvenance = _rollAwayDance(
          id: 'no-provenance',
          figures: [
            Figure(
              move: 'roll_away',
              params: {'who': 'neighbors'},
              note: 'role1s roll right, role2s side-step left',
            ),
          ],
        );
        final alreadyCorrect = _rollAwayDance(
          id: 'already-correct',
          figures: [
            Figure(
              move: 'roll_away',
              params: {'who': 'role1s', 'whom': 'neighbors'},
              note: 'role1s roll right, role2s side-step left',
            ),
          ],
          provenance: _callersBoxProvenance('already-correct'),
        );
        final divergentNote = _rollAwayDance(
          id: 'divergent-note',
          figures: [
            Figure(
              move: 'roll_away',
              params: {'who': 'neighbors'},
              note: 'role1s roll right; role2s side-step left',
            ),
          ],
          provenance: _callersBoxProvenance('divergent-note'),
        );
        final unsupportedRelationship = _rollAwayDance(
          id: 'unsupported-relationship',
          figures: [
            Figure(
              move: 'roll_away',
              params: {'who': 'ones'},
              note: 'role1s roll right, role2s side-step left',
            ),
          ],
          provenance: _callersBoxProvenance('unsupported-relationship'),
        );
        final assumedSubject = _rollAwayDance(
          id: 'assumed-subject',
          figures: [
            Figure(
              move: 'roll_away',
              params: {'who': 'neighbors'},
              note: 'role1s roll right, role2s side-step left',
              assumedSubject: true,
            ),
          ],
          provenance: _callersBoxProvenance('assumed-subject'),
        );
        final softDeleted = _rollAwayDance(
          id: 'soft-deleted',
          figures: [
            Figure(
              move: 'roll_away',
              params: {'who': 'neighbors'},
              note: 'role1s roll right, role2s side-step left',
            ),
          ],
          provenance: _callersBoxProvenance('soft-deleted'),
          deletedAt: DateTime.utc(2024, 1, 2),
        );

        for (final dance in [
          affected,
          nonCallersBox,
          absentProvenance,
          alreadyCorrect,
          divergentNote,
          unsupportedRelationship,
          assumedSubject,
          softDeleted,
        ]) {
          await repos.dances.create(dance);
        }
        await _markPre1192SweepsComplete(repos);

        await repos.ensureMigrated();

        final repaired = await repos.dances.getById(affected.id);
        expect(repaired!.callingNotes, affected.callingNotes);
        expect(repaired.rating, affected.rating);
        expect(figuresOf(repaired)[0].params, {
          'who': 'role2s',
          'whom': 'partners',
          'beats': 4,
        });
        final repairedMeanwhile = figuresOf(repaired)[1];
        expect(repairedMeanwhile.params['preserve'], 'container metadata');
        expect(repairedMeanwhile.subFigures[0].params, {
          'who': 'role1s',
          'whom': 'neighbors',
          'beats': 4,
        });
        expect(repairedMeanwhile.subFigures[1].note, 'untouched sibling');

        for (final id in [
          nonCallersBox.id,
          absentProvenance.id,
          alreadyCorrect.id,
          divergentNote.id,
          unsupportedRelationship.id,
          assumedSubject.id,
        ]) {
          final unchanged = await repos.dances.getById(id);
          expect(
            figuresOf(unchanged!),
            figuresOf(
              ([
                nonCallersBox,
                absentProvenance,
                alreadyCorrect,
                divergentNote,
                unsupportedRelationship,
                assumedSubject,
              ].firstWhere((dance) => dance.id == id)),
            ),
            reason: '$id must not match the legacy repair predicate',
          );
        }
        final deleted = await repos.dances.getById(
          softDeleted.id,
          includeDeleted: true,
        );
        expect(figuresOf(deleted!).single.params, {
          'who': 'role2s',
          'whom': 'neighbors',
        });

        for (final table in ['dance_fts', 'dance_substring_fts']) {
          final indexed = await db
              .customSelect(
                'SELECT figures_text FROM $table WHERE dance_id = ?',
                variables: [Variable.withString(affected.id)],
              )
              .getSingle();
          expect(indexed.read<String>('figures_text'), contains('role1s'));
          expect(indexed.read<String>('figures_text'), contains('partners'));
        }

        final marker = await db
            .customSelect(
              'SELECT 1 FROM settings WHERE key = ?',
              variables: [
                Variable.withString(callersBoxRollAwayRoleRepairDoneKey),
              ],
            )
            .get();
        expect(marker, isNotEmpty);
      },
    );

    test(
      'commits source rewrite and retries derived rebuild after failure',
      () async {
        final db = CompendiumDatabase(NativeDatabase.memory());
        final dance = _rollAwayDance(
          id: 'callersbox-retry',
          figures: [
            Figure(
              move: 'roll_away',
              params: {'who': 'neighbors'},
              note: 'role1s roll right, role2s side-step left',
            ),
          ],
          provenance: _callersBoxProvenance('retry'),
        );
        final setup = CompendiumRepositories(db, contraTaxonomy);
        await setup.dances.create(dance);
        await _markPre1192SweepsComplete(setup);
        final repos = _FailingOnceRepositories(db, contraTaxonomy);
        addTearDown(db.close);

        await expectLater(repos.ensureMigrated(), throwsA(isA<StateError>()));
        expect(repos.rebuildAttempts, 1);
        final failedSource = await db
            .customSelect(
              'SELECT figures_json FROM dances WHERE id = ?',
              variables: [Variable.withString(dance.id)],
            )
            .getSingle();
        expect(
          failedSource.read<String>('figures_json'),
          contains('"whom":"neighbors"'),
        );
        expect(
          await db
              .customSelect(
                'SELECT 1 FROM settings WHERE key = ?',
                variables: [Variable.withString(derivedRebuildRequiredKey)],
              )
              .get(),
          isNotEmpty,
        );
        expect(
          await db
              .customSelect(
                'SELECT 1 FROM settings WHERE key = ?',
                variables: [
                  Variable.withString(callersBoxRollAwayRoleRepairDoneKey),
                ],
              )
              .get(),
          isEmpty,
        );

        await repos.ensureMigrated();
        expect(repos.rebuildAttempts, 2);
        expect(
          await db
              .customSelect(
                'SELECT 1 FROM settings WHERE key = ?',
                variables: [Variable.withString(derivedRebuildRequiredKey)],
              )
              .get(),
          isEmpty,
        );
        expect(
          await db
              .customSelect(
                'SELECT 1 FROM settings WHERE key = ?',
                variables: [
                  Variable.withString(callersBoxRollAwayRoleRepairDoneKey),
                ],
              )
              .get(),
          isNotEmpty,
        );
      },
    );
  });

  group('v41 -> v42 upgrade (ECD meter, key, improper and interpreters, '
      'ADR-006)', () {
    Future<Set<String>> danceColumns(DatabaseConnectionUser db) async => {
      for (final row
          in await db
              .customSelect("SELECT name FROM pragma_table_info('dances')")
              .get())
        row.read<String>('name'),
    };

    const added = {
      'formation_improper',
      'meter',
      'musical_key',
      'interpreted_on',
    };

    Future<Set<String>> schemaNames(DatabaseConnectionUser db) async => {
      for (final row
          in await db
              .customSelect(
                "SELECT name FROM sqlite_master "
                "WHERE name LIKE 'dance_interpreters%'",
              )
              .get())
        row.read<String>('name'),
    };

    test('adds the four columns and the interpreters table, and an existing '
        'dance reads as proper with no meter, key or interpreters', () async {
      final raw = sqlite3.sqlite3.openInMemory();
      final historical = GeneratedHelper().databaseForVersion(
        NativeDatabase.opened(raw, closeUnderlyingOnClose: false),
        41,
      );
      await historical.customSelect('SELECT 1').get();
      expect(
        (await danceColumns(historical)).intersection(added),
        isEmpty,
        reason: 'a v41 database has none of them',
      );
      expect(await schemaNames(historical), isEmpty);
      await historical.customStatement(
        "INSERT INTO dances (id, title, form, formation_shape, "
        "formation_detail, progression, status, created_at, updated_at) "
        "VALUES ('d1', 'Keep', 'ecd', 'tripleMinor', 'as many as will', "
        "'single', 'active', 0, 0)",
      );
      await historical.close();

      final db = CompendiumDatabase(
        NativeDatabase.opened(raw, closeUnderlyingOnClose: false),
      );
      addTearDown(() async {
        await db.close();
        raw.close();
      });
      await db.customSelect('SELECT 1').get();

      expect(await danceColumns(db), containsAll(added));
      expect(
        await schemaNames(db),
        containsAll([
          'dance_interpreters',
          'dance_interpreters_choreographer_id',
        ]),
      );
      final dance = await CompendiumRepositories(
        db,
        contraTaxonomy,
      ).dances.getById('d1');
      expect(dance, isNotNull);
      expect(dance!.title, 'Keep');
      expect(dance.form, DanceForm.ecd);
      expect(
        dance.formation,
        const Formation(FormationShape.tripleMinor, detail: 'as many as will'),
      );
      expect(dance.formation.improper, isFalse);
      expect(dance.meter, '');
      expect(dance.musicalKey, '');
      expect(dance.interpreterIds, isEmpty);
      expect(dance.interpretedOn, isNull);
      final version = await db.customSelect('PRAGMA user_version').getSingle();
      expect(version.read<int>('user_version'), kCompendiumSchemaVersion);
    });

    test(
      'is idempotent over a column and a table that already exist',
      () async {
        final raw = sqlite3.sqlite3.openInMemory();
        final historical = GeneratedHelper().databaseForVersion(
          NativeDatabase.opened(raw, closeUnderlyingOnClose: false),
          41,
        );
        await historical.customSelect('SELECT 1').get();
        await historical.close();
        raw.execute(
          "ALTER TABLE dances ADD COLUMN meter TEXT NOT NULL DEFAULT ''",
        );
        raw.execute(
          'CREATE TABLE dance_interpreters (dance_id TEXT NOT NULL, '
          'choreographer_id TEXT NOT NULL, position INTEGER NOT NULL, '
          'PRIMARY KEY (dance_id, choreographer_id))',
        );

        final db = CompendiumDatabase(
          NativeDatabase.opened(raw, closeUnderlyingOnClose: false),
        );
        addTearDown(() async {
          await db.close();
          raw.close();
        });
        await db.customSelect('SELECT 1').get();

        expect(await danceColumns(db), containsAll(added));
      },
    );
  });

  group('v41 -> v42 upgrade (other titles and Barnes reference)', () {
    Future<Set<String>> danceColumns(DatabaseConnectionUser db) async => {
      for (final row
          in await db
              .customSelect("SELECT name FROM pragma_table_info('dances')")
              .get())
        row.read<String>('name'),
    };

    const added = {'alternate_titles', 'barnes_reference'};

    test('adds both columns empty, and an existing dance reads with no other '
        'title and no Barnes reference', () async {
      final raw = sqlite3.sqlite3.openInMemory();
      final historical = GeneratedHelper().databaseForVersion(
        NativeDatabase.opened(raw, closeUnderlyingOnClose: false),
        41,
      );
      await historical.customSelect('SELECT 1').get();
      expect(
        (await danceColumns(historical)).intersection(added),
        isEmpty,
        reason: 'a v41 database has neither column',
      );
      await historical.customStatement(
        "INSERT INTO dances (id, title, form, formation_shape, "
        "progression, status, created_at, updated_at) "
        "VALUES ('d1', 'Money Musk', 'contra', 'tripleMinor', "
        "'single', 'active', 1700000000, 1700000100)",
      );
      await historical.close();

      final db = CompendiumDatabase(
        NativeDatabase.opened(raw, closeUnderlyingOnClose: false),
      );
      addTearDown(() async {
        await db.close();
        raw.close();
      });
      await db.customSelect('SELECT 1').get();

      expect(await danceColumns(db), containsAll(added));
      final dance = await CompendiumRepositories(
        db,
        contraTaxonomy,
      ).dances.getById('d1');
      expect(dance, isNotNull);
      expect(dance!.title, 'Money Musk');
      expect(dance.alternateTitles, isEmpty);
      expect(dance.barnesReference, '');
      expect(
        dance.updatedAt,
        DateTime.fromMillisecondsSinceEpoch(1700000100 * 1000, isUtc: true),
        reason:
            'the migration must not touch updated_at, or sync would '
            'republish every dance',
      );
      final version = await db.customSelect('PRAGMA user_version').getSingle();
      expect(version.read<int>('user_version'), kCompendiumSchemaVersion);
    });

    test('is idempotent over a column that already exists', () async {
      final raw = sqlite3.sqlite3.openInMemory();
      final historical = GeneratedHelper().databaseForVersion(
        NativeDatabase.opened(raw, closeUnderlyingOnClose: false),
        41,
      );
      await historical.customSelect('SELECT 1').get();
      await historical.close();
      raw.execute(
        "ALTER TABLE dances ADD COLUMN alternate_titles TEXT NOT NULL "
        "DEFAULT ''",
      );

      final db = CompendiumDatabase(
        NativeDatabase.opened(raw, closeUnderlyingOnClose: false),
      );
      addTearDown(() async {
        await db.close();
        raw.close();
      });
      await db.customSelect('SELECT 1').get();

      expect(await danceColumns(db), containsAll(added));
    });
  });

  group('v41 -> v42 upgrade (square dance fields, ADR-007 §8.1)', () {
    Future<Set<String>> danceColumns(DatabaseConnectionUser db) async => {
      for (final row
          in await db
              .customSelect("SELECT name FROM pragma_table_info('dances')")
              .get())
        row.read<String>('name'),
    };

    const added = {
      'square_kind',
      'repeat_order',
      'repeat_order_text',
      'new_partner',
      'new_partner_text',
      'singing',
      'free_form',
    };

    Future<(sqlite3.Database, CompendiumDatabase)> upgrade(
      void Function(sqlite3.Database raw) before,
    ) async {
      final raw = sqlite3.sqlite3.openInMemory();
      final historical = GeneratedHelper().databaseForVersion(
        NativeDatabase.opened(raw, closeUnderlyingOnClose: false),
        41,
      );
      await historical.customSelect('SELECT 1').get();
      expect(
        (await danceColumns(historical)).intersection(added),
        isEmpty,
        reason: 'a v41 database has none of the columns',
      );
      await historical.close();
      before(raw);
      final db = CompendiumDatabase(
        NativeDatabase.opened(raw, closeUnderlyingOnClose: false),
      );
      addTearDown(() async {
        await db.close();
        raw.close();
      });
      await db.customSelect('SELECT 1').get();
      return (raw, db);
    }

    test('adds the columns at their defaults, and an existing square reads as '
        'a main part with nothing stated', () async {
      final (_, db) = await upgrade(
        (raw) => raw.execute(
          "INSERT INTO dances (id, title, form, formation_shape, "
          "progression, status, created_at, updated_at) "
          "VALUES ('d1', 'Circle Three Quarters', 'square', 'square', "
          "'none', 'active', 1700000000, 1700000100)",
        ),
      );
      expect(await danceColumns(db), containsAll(added));
      final dance = await CompendiumRepositories(
        db,
        contraTaxonomy,
      ).dances.getById('d1');
      expect(dance, isNotNull);
      expect(dance!.squareKind, SquareKind.main);
      expect(dance.repeatOrder, SquareRepeatOrder.unstated);
      expect(dance.repeatOrderText, '');
      expect(dance.newPartner, SquareNewPartner.unstated);
      expect(dance.newPartnerText, '');
      expect(dance.singing, isFalse);
      // NULL: the dance follows its kind, and a main part is phrased.
      expect(dance.freeForm, isNull);
      expect(dance.isFreeForm, isFalse);
      expect(
        dance.updatedAt,
        DateTime.fromMillisecondsSinceEpoch(1700000100 * 1000, isUtc: true),
        reason:
            'the migration must not touch updated_at, or sync would '
            'republish every dance',
      );
    });

    test('is idempotent over a column that already exists', () async {
      final (_, db) = await upgrade(
        (raw) => raw.execute(
          "ALTER TABLE dances ADD COLUMN square_kind TEXT NOT NULL "
          "DEFAULT 'main'",
        ),
      );
      expect(await danceColumns(db), containsAll(added));
    });
  });

  group(
    'v41 -> v42 upgrade (programs.archived_at #2218, calendar_event_key #2352)',
    () {
      Future<Set<String>> programColumns(DatabaseConnectionUser db) async => {
        for (final row
            in await db
                .customSelect("SELECT name FROM pragma_table_info('programs')")
                .get())
          row.read<String>('name'),
      };

      test('adds archived_at as NULL and keeps every program', () async {
        final raw = sqlite3.sqlite3.openInMemory();
        final historical = GeneratedHelper().databaseForVersion(
          NativeDatabase.opened(raw, closeUnderlyingOnClose: false),
          41,
        );
        await historical.customSelect('SELECT 1').get();
        expect(
          await programColumns(historical),
          isNot(contains('archived_at')),
          reason: 'a v41 database has no archived_at column',
        );
        await historical.customStatement(
          "INSERT INTO programs (id, title, notes, status, hide_alternates, "
          "created_at, updated_at) "
          "VALUES ('p1', 'Keep', 'n', 'performed', 0, 1700000000, 1700000100)",
        );
        await historical.close();

        final db = CompendiumDatabase(
          NativeDatabase.opened(raw, closeUnderlyingOnClose: false),
        );
        addTearDown(() async {
          await db.close();
          raw.close();
        });
        await db.customSelect('SELECT 1').get();

        expect(await programColumns(db), contains('archived_at'));
        final program = await ProgramRepository(db).getById('p1');
        expect(program, isNotNull);
        expect(program!.title, 'Keep');
        expect(program.status, ProgramStatus.performed);
        expect(program.archivedAt, isNull);
        expect(
          program.updatedAt,
          DateTime.fromMillisecondsSinceEpoch(1700000100 * 1000, isUtc: true),
          reason:
              'the migration must not touch updated_at, or sync would '
              'republish every program',
        );
        final version = await db
            .customSelect('PRAGMA user_version')
            .getSingle();
        expect(version.read<int>('user_version'), kCompendiumSchemaVersion);
      });

      test('is idempotent over a column that already exists', () async {
        final raw = sqlite3.sqlite3.openInMemory();
        final historical = GeneratedHelper().databaseForVersion(
          NativeDatabase.opened(raw, closeUnderlyingOnClose: false),
          41,
        );
        await historical.customSelect('SELECT 1').get();
        await historical.close();
        raw.execute('ALTER TABLE programs ADD COLUMN archived_at INTEGER NULL');

        final db = CompendiumDatabase(
          NativeDatabase.opened(raw, closeUnderlyingOnClose: false),
        );
        addTearDown(() async {
          await db.close();
          raw.close();
        });
        await db.customSelect('SELECT 1').get();

        expect(await programColumns(db), contains('archived_at'));
      });

      test('adds calendar_event_key as NULL (#2352)', () async {
        final raw = sqlite3.sqlite3.openInMemory();
        final historical = GeneratedHelper().databaseForVersion(
          NativeDatabase.opened(raw, closeUnderlyingOnClose: false),
          41,
        );
        await historical.customSelect('SELECT 1').get();
        expect(
          await programColumns(historical),
          isNot(contains('calendar_event_key')),
        );
        await historical.customStatement(
          "INSERT INTO programs (id, title, notes, status, hide_alternates, "
          "created_at, updated_at) "
          "VALUES ('p1', 'Keep', 'n', 'draft', 0, 1700000000, 1700000100)",
        );
        await historical.close();

        final db = CompendiumDatabase(
          NativeDatabase.opened(raw, closeUnderlyingOnClose: false),
        );
        addTearDown(() async {
          await db.close();
          raw.close();
        });
        await db.customSelect('SELECT 1').get();

        expect(await programColumns(db), contains('calendar_event_key'));
        // #2354's change tracking joined the same step.
        expect(
          await programColumns(db),
          containsAll([
            'calendar_event_fingerprint',
            'calendar_written_at',
            'calendar_flag',
            // Which calendar it came from (E1-01), later still.
            'calendar_feed_digest',
          ]),
        );
        final program = await ProgramRepository(db).getById('p1');
        expect(program!.calendarEventKey, isNull);
        expect(program.calendarEventFingerprint, isNull);
        expect(program.calendarWrittenAt, isNull);
        expect(program.calendarFlag, isNull);
        expect(
          program.calendarFeedDigest,
          isNull,
          reason: 'an existing program is compared with no calendar',
        );
        expect(
          program.updatedAt,
          DateTime.fromMillisecondsSinceEpoch(1700000100 * 1000, isUtc: true),
          reason: 'the migration must not touch updated_at',
        );
      });

      test('is idempotent over an existing calendar_event_key', () async {
        final raw = sqlite3.sqlite3.openInMemory();
        final historical = GeneratedHelper().databaseForVersion(
          NativeDatabase.opened(raw, closeUnderlyingOnClose: false),
          41,
        );
        await historical.customSelect('SELECT 1').get();
        await historical.close();
        raw.execute('ALTER TABLE programs ADD COLUMN archived_at INTEGER NULL');
        raw.execute(
          'ALTER TABLE programs ADD COLUMN calendar_event_key TEXT NULL',
        );
        raw.execute(
          'ALTER TABLE programs ADD COLUMN calendar_event_fingerprint TEXT NULL',
        );
        raw.execute(
          'ALTER TABLE programs ADD COLUMN calendar_written_at INTEGER NULL',
        );
        raw.execute('ALTER TABLE programs ADD COLUMN calendar_flag TEXT NULL');

        final db = CompendiumDatabase(
          NativeDatabase.opened(raw, closeUnderlyingOnClose: false),
        );
        addTearDown(() async {
          await db.close();
          raw.close();
        });
        await db.customSelect('SELECT 1').get();

        expect(await programColumns(db), contains('calendar_event_key'));
      });
    },
  );

  group('v41 -> v42 upgrade (program times, #2350)', () {
    const timeColumns = [
      'start_minute',
      'end_minute',
      'lesson_minute',
      'arrival_minute',
    ];
    Future<Set<String>> programColumns(DatabaseConnectionUser db) async => {
      for (final row
          in await db
              .customSelect("SELECT name FROM pragma_table_info('programs')")
              .get())
        row.read<String>('name'),
    };

    test('adds the four times as NULL and keeps every program', () async {
      final raw = sqlite3.sqlite3.openInMemory();
      final historical = GeneratedHelper().databaseForVersion(
        NativeDatabase.opened(raw, closeUnderlyingOnClose: false),
        41,
      );
      await historical.customSelect('SELECT 1').get();
      expect(
        (await programColumns(historical)).intersection(timeColumns.toSet()),
        isEmpty,
        reason: 'a v41 database has no time columns',
      );
      await historical.customStatement(
        "INSERT INTO programs (id, title, event_date, notes, status, "
        "hide_alternates, created_at, updated_at) "
        "VALUES ('p1', 'Keep', 1700000000, 'n', 'finalized', 0, 1700000000, "
        "1700000100)",
      );
      await historical.close();

      final db = CompendiumDatabase(
        NativeDatabase.opened(raw, closeUnderlyingOnClose: false),
      );
      addTearDown(() async {
        await db.close();
        raw.close();
      });
      await db.customSelect('SELECT 1').get();

      expect(await programColumns(db), containsAll(timeColumns));
      // The same column order as a database created fresh at v42, which
      // schema_verification_test does not check (it compares by name).
      Future<List<String>> orderedColumns(DatabaseConnectionUser d) async => [
        for (final row
            in await d
                .customSelect(
                  "SELECT name FROM pragma_table_info('programs') ORDER BY cid",
                )
                .get())
          row.read<String>('name'),
      ];
      final fresh = CompendiumDatabase(NativeDatabase.memory());
      addTearDown(fresh.close);
      await fresh.customSelect('SELECT 1').get();
      expect(await orderedColumns(db), await orderedColumns(fresh));
      final program = await ProgramRepository(db).getById('p1');
      expect(program, isNotNull);
      expect(program!.title, 'Keep');
      expect(program.eventDate, isNotNull);
      expect(program.startMinute, isNull);
      expect(program.endMinute, isNull);
      expect(program.lessonMinute, isNull);
      expect(program.arrivalMinute, isNull);
      expect(
        program.updatedAt,
        DateTime.fromMillisecondsSinceEpoch(1700000100 * 1000, isUtc: true),
        reason:
            'the migration must not touch updated_at, or sync would '
            'republish every program',
      );
    });

    test('is idempotent over a column that already exists', () async {
      final raw = sqlite3.sqlite3.openInMemory();
      final historical = GeneratedHelper().databaseForVersion(
        NativeDatabase.opened(raw, closeUnderlyingOnClose: false),
        41,
      );
      await historical.customSelect('SELECT 1').get();
      await historical.close();
      raw.execute('ALTER TABLE programs ADD COLUMN start_minute INTEGER NULL');

      final db = CompendiumDatabase(
        NativeDatabase.opened(raw, closeUnderlyingOnClose: false),
      );
      addTearDown(() async {
        await db.close();
        raw.close();
      });
      await db.customSelect('SELECT 1').get();

      expect(await programColumns(db), containsAll(timeColumns));
    });
  });

  group('v41 -> v42 upgrade (event rules, #2340)', () {
    Future<Set<String>> columnsOf(
      DatabaseConnectionUser db,
      String table,
    ) async => {
      for (final row
          in await db
              .customSelect("SELECT name FROM pragma_table_info('$table')")
              .get())
        row.read<String>('name'),
    };

    test('creates event_rules and gives every program no rule', () async {
      final raw = sqlite3.sqlite3.openInMemory();
      final historical = GeneratedHelper().databaseForVersion(
        NativeDatabase.opened(raw, closeUnderlyingOnClose: false),
        41,
      );
      await historical.customSelect('SELECT 1').get();
      expect(await columnsOf(historical, 'event_rules'), isEmpty);
      expect(
        await columnsOf(historical, 'programs'),
        isNot(contains('event_rule_ids')),
        reason: 'a v41 database has no applied rules',
      );
      await historical.customStatement(
        "INSERT INTO programs (id, title, event_date, notes, status, "
        "hide_alternates, created_at, updated_at) "
        "VALUES ('p1', 'Keep', 1700000000, 'n', 'finalized', 0, 1700000000, "
        "1700000100)",
      );
      await historical.close();

      final db = CompendiumDatabase(
        NativeDatabase.opened(raw, closeUnderlyingOnClose: false),
      );
      addTearDown(() async {
        await db.close();
        raw.close();
      });
      await db.customSelect('SELECT 1').get();

      expect(await columnsOf(db, 'event_rules'), {
        'id',
        'saved_search_id',
        'quantifier',
        'count',
        'scope',
        'nickname',
        'position',
        'updated_at',
        'deleted_at',
        'existence_at',
      });
      expect(await columnsOf(db, 'programs'), contains('event_rule_ids'));
      // The same column order as a fresh v42 database.
      Future<List<String>> ordered(DatabaseConnectionUser d) async => [
        for (final row
            in await d
                .customSelect(
                  "SELECT name FROM pragma_table_info('programs') ORDER BY cid",
                )
                .get())
          row.read<String>('name'),
      ];
      final fresh = CompendiumDatabase(NativeDatabase.memory());
      addTearDown(fresh.close);
      await fresh.customSelect('SELECT 1').get();
      expect(await ordered(db), await ordered(fresh));

      final program = await ProgramRepository(db).getById('p1');
      expect(program!.title, 'Keep');
      expect(program.eventRuleIds, isEmpty);
      expect(
        program.updatedAt,
        DateTime.fromMillisecondsSinceEpoch(1700000100 * 1000, isUtc: true),
        reason: 'the migration must not touch updated_at',
      );
      final stored = await db
          .customSelect("SELECT event_rule_ids FROM programs WHERE id = 'p1'")
          .getSingle();
      expect(stored.read<String>('event_rule_ids'), '[]');
    });

    test('is idempotent over a table and column that already exist', () async {
      final raw = sqlite3.sqlite3.openInMemory();
      final historical = GeneratedHelper().databaseForVersion(
        NativeDatabase.opened(raw, closeUnderlyingOnClose: false),
        41,
      );
      await historical.customSelect('SELECT 1').get();
      await historical.close();
      raw.execute(
        "ALTER TABLE programs ADD COLUMN event_rule_ids TEXT NOT NULL "
        "DEFAULT '[]'",
      );
      // An event_rules table as #2340 first made it, before the nickname
      // (#2341) joined v42, holding a rule. That build named its column
      // `name`; nothing reads it now, and its value is not carried over.
      raw.execute(
        'CREATE TABLE event_rules (id TEXT NOT NULL, '
        'saved_search_id TEXT NOT NULL, name TEXT NULL, '
        'quantifier TEXT NOT NULL, '
        'count INTEGER NOT NULL DEFAULT 0, scope TEXT NOT NULL, '
        'position INTEGER NOT NULL DEFAULT 0, updated_at INTEGER NULL, '
        'deleted_at INTEGER NULL, existence_at INTEGER NULL, '
        'PRIMARY KEY (id))',
      );
      raw.execute(
        "INSERT INTO event_rules (id, saved_search_id, name, quantifier, "
        "count, scope) VALUES ('r1', 's1', 'Old name', 'atMost', 1, "
        "'wholeProgram')",
      );

      final db = CompendiumDatabase(
        NativeDatabase.opened(raw, closeUnderlyingOnClose: false),
      );
      addTearDown(() async {
        await db.close();
        raw.close();
      });
      await db.customSelect('SELECT 1').get();
      expect(await columnsOf(db, 'programs'), contains('event_rule_ids'));
      expect(await columnsOf(db, 'event_rules'), contains('saved_search_id'));
      expect(
        await columnsOf(db, 'event_rules'),
        contains('nickname'),
        reason: 'the upgrade adds the nickname (#2341) to a table without it',
      );
      final rule = await EventRuleRepository(db).get('r1');
      expect(rule, isNotNull, reason: 'the rule is kept and reads');
      expect(rule!.nickname, isNull);
    });
  });

  group('v41 -> v42 upgrade (program_slots.placeholder_search_id, #2338)', () {
    Future<List<String>> slotColumns(DatabaseConnectionUser db) async => [
      for (final row
          in await db
              .customSelect(
                "SELECT name FROM pragma_table_info('program_slots')",
              )
              .get())
        row.read<String>('name'),
    ];

    test('adds placeholder_search_id as NULL, last, and keeps every slot '
        'and stamp', () async {
      final raw = sqlite3.sqlite3.openInMemory();
      final historical = GeneratedHelper().databaseForVersion(
        NativeDatabase.opened(raw, closeUnderlyingOnClose: false),
        41,
      );
      await historical.customSelect('SELECT 1').get();
      expect(
        await slotColumns(historical),
        isNot(contains('placeholder_search_id')),
        reason: 'a v41 database has no placeholder_search_id column',
      );
      await historical.customStatement(
        "INSERT INTO programs (id, title, notes, status, hide_alternates, "
        "created_at, updated_at) "
        "VALUES ('p1', 'Keep', '', 'draft', 0, 1700000000, 1700000100)",
      );
      await historical.customStatement(
        "INSERT INTO program_slots (id, program_id, position, dance_id, text, "
        "is_alt) VALUES ('s1', 'p1', 0, NULL, 'Waltz', 0)",
      );
      await historical.close();

      final db = CompendiumDatabase(
        NativeDatabase.opened(raw, closeUnderlyingOnClose: false),
      );
      addTearDown(() async {
        await db.close();
        raw.close();
      });
      await db.customSelect('SELECT 1').get();

      // Last, as a database created fresh at v42 has it.
      expect((await slotColumns(db)).last, 'placeholder_search_id');
      final program = await ProgramRepository(db).getById('p1');
      expect(program!.slots.single.text, 'Waltz');
      expect(program.slots.single.placeholderSearchId, isNull);
      expect(
        program.updatedAt,
        DateTime.fromMillisecondsSinceEpoch(1700000100 * 1000, isUtc: true),
        reason: 'the migration must not touch updated_at',
      );
      final version = await db.customSelect('PRAGMA user_version').getSingle();
      expect(version.read<int>('user_version'), kCompendiumSchemaVersion);
    });

    test('is idempotent over an existing placeholder_search_id', () async {
      final raw = sqlite3.sqlite3.openInMemory();
      final historical = GeneratedHelper().databaseForVersion(
        NativeDatabase.opened(raw, closeUnderlyingOnClose: false),
        41,
      );
      await historical.customSelect('SELECT 1').get();
      await historical.close();
      raw.execute(
        'ALTER TABLE program_slots ADD COLUMN placeholder_search_id TEXT NULL',
      );

      final db = CompendiumDatabase(
        NativeDatabase.opened(raw, closeUnderlyingOnClose: false),
      );
      addTearDown(() async {
        await db.close();
        raw.close();
      });
      await db.customSelect('SELECT 1').get();

      expect(
        (await slotColumns(db)).where((c) => c == 'placeholder_search_id'),
        hasLength(1),
      );
    });
  });

  group('v41 -> v42 upgrade (slot rules and event rules together)', () {
    Future<Set<String>> columnsOf(
      DatabaseConnectionUser db,
      String table,
    ) async => {
      for (final row
          in await db
              .customSelect("SELECT name FROM pragma_table_info('$table')")
              .get())
        row.read<String>('name'),
    };

    test('one upgrade adds placeholder_search_id, event_rule_ids and the '
        'event_rules table, in a fresh database\'s column order', () async {
      final raw = sqlite3.sqlite3.openInMemory();
      final historical = GeneratedHelper().databaseForVersion(
        NativeDatabase.opened(raw, closeUnderlyingOnClose: false),
        41,
      );
      await historical.customSelect('SELECT 1').get();
      await historical.close();

      final db = CompendiumDatabase(
        NativeDatabase.opened(raw, closeUnderlyingOnClose: false),
      );
      addTearDown(() async {
        await db.close();
        raw.close();
      });
      await db.customSelect('SELECT 1').get();

      expect(
        await columnsOf(db, 'program_slots'),
        contains('placeholder_search_id'),
      );
      expect(await columnsOf(db, 'programs'), contains('event_rule_ids'));
      expect(await columnsOf(db, 'event_rules'), contains('saved_search_id'));
      Future<Map<String, List<String>>> ordered(
        DatabaseConnectionUser d,
      ) async => {
        for (final table in ['programs', 'program_slots', 'event_rules'])
          table: [
            for (final row
                in await d
                    .customSelect(
                      "SELECT name FROM pragma_table_info('$table') "
                      'ORDER BY cid',
                    )
                    .get())
              row.read<String>('name'),
          ],
      };
      final fresh = CompendiumDatabase(NativeDatabase.memory());
      addTearDown(fresh.close);
      await fresh.customSelect('SELECT 1').get();
      expect(await ordered(db), await ordered(fresh));
    });
  });

  group('v42 -> v43 upgrade (dance tempo #2969, beats per bar #2970)', () {
    Future<Set<String>> danceColumns(DatabaseConnectionUser db) async => {
      for (final row
          in await db
              .customSelect("SELECT name FROM pragma_table_info('dances')")
              .get())
        row.read<String>('name'),
    };

    test('adds tempo as NULL, and an existing English dance reads with no '
        'tempo and keeps the rest', () async {
      final raw = sqlite3.sqlite3.openInMemory();
      final historical = GeneratedHelper().databaseForVersion(
        NativeDatabase.opened(raw, closeUnderlyingOnClose: false),
        42,
      );
      await historical.customSelect('SELECT 1').get();
      expect(
        await danceColumns(historical),
        isNot(contains('tempo')),
        reason: 'a v42 database has no tempo column',
      );
      await historical.customStatement(
        "INSERT INTO dances (id, title, form, formation_shape, "
        "progression, status, meter, barnes_reference, created_at, "
        "updated_at) VALUES ('d1', 'Hole in the Wall', 'ecd', 'dupleMinor', "
        "'single', 'active', '3/2', 'BI p. 60', 1700000000, 1700000100)",
      );
      await historical.close();

      final db = CompendiumDatabase(
        NativeDatabase.opened(raw, closeUnderlyingOnClose: false),
      );
      addTearDown(() async {
        await db.close();
        raw.close();
      });
      await db.customSelect('SELECT 1').get();

      expect(await danceColumns(db), containsAll(['tempo', 'beats_per_bar']));
      final dance = await CompendiumRepositories(
        db,
        contraTaxonomy,
      ).dances.getById('d1');
      expect(dance, isNotNull);
      expect(dance!.tempo, isNull);
      expect(dance.beatsPerBar, isNull);
      expect(dance.meter, '3/2');
      expect(dance.barnesReference, 'BI p. 60');
      expect(
        dance.updatedAt,
        DateTime.fromMillisecondsSinceEpoch(1700000100 * 1000, isUtc: true),
        reason:
            'the migration must not touch updated_at, or sync would '
            'republish every dance',
      );
      final version = await db.customSelect('PRAGMA user_version').getSingle();
      expect(version.read<int>('user_version'), kCompendiumSchemaVersion);

      // The new column holds a tempo once the dance states one.
      final repos = CompendiumRepositories(db, contraTaxonomy);
      await repos.dances.update(dance.copyWith(tempo: 112));
      expect((await repos.dances.getById('d1'))!.tempo, 112);

      // And a stated beats per bar once the dance states one (#2970).
      await repos.dances.update(
        (await repos.dances.getById('d1'))!.copyWith(beatsPerBar: 2),
      );
      expect((await repos.dances.getById('d1'))!.beatsPerBar, 2);
    });

    test('is idempotent over a column that already exists', () async {
      final raw = sqlite3.sqlite3.openInMemory();
      final historical = GeneratedHelper().databaseForVersion(
        NativeDatabase.opened(raw, closeUnderlyingOnClose: false),
        42,
      );
      await historical.customSelect('SELECT 1').get();
      await historical.close();
      raw.execute('ALTER TABLE dances ADD COLUMN tempo INTEGER NULL');

      final db = CompendiumDatabase(
        NativeDatabase.opened(raw, closeUnderlyingOnClose: false),
      );
      addTearDown(() async {
        await db.close();
        raw.close();
      });
      await db.customSelect('SELECT 1').get();

      expect(await danceColumns(db), contains('tempo'));
      final version = await db.customSelect('PRAGMA user_version').getSingle();
      expect(version.read<int>('user_version'), kCompendiumSchemaVersion);
    });

    test('adds beats_per_bar beside a tempo column that already exists, and '
        'is idempotent over beats_per_bar too', () async {
      final raw = sqlite3.sqlite3.openInMemory();
      final historical = GeneratedHelper().databaseForVersion(
        NativeDatabase.opened(raw, closeUnderlyingOnClose: false),
        42,
      );
      await historical.customSelect('SELECT 1').get();
      await historical.close();
      raw.execute('ALTER TABLE dances ADD COLUMN tempo INTEGER NULL');

      var db = CompendiumDatabase(
        NativeDatabase.opened(raw, closeUnderlyingOnClose: false),
      );
      await db.customSelect('SELECT 1').get();
      expect(await danceColumns(db), containsAll(['tempo', 'beats_per_bar']));
      await db.close();

      // Again from v42 with both columns there: no duplicate-column error.
      raw.execute('PRAGMA user_version = 42');
      db = CompendiumDatabase(
        NativeDatabase.opened(raw, closeUnderlyingOnClose: false),
      );
      addTearDown(() async {
        await db.close();
        raw.close();
      });
      await db.customSelect('SELECT 1').get();
      expect(await danceColumns(db), containsAll(['tempo', 'beats_per_bar']));
      final version = await db.customSelect('PRAGMA user_version').getSingle();
      expect(version.read<int>('user_version'), kCompendiumSchemaVersion);
    });
  });

  group('v43 -> v44 upgrade (English formation fields, ADR-009)', () {
    Future<Set<String>> danceColumns(DatabaseConnectionUser db) async => {
      for (final row
          in await db
              .customSelect("SELECT name FROM pragma_table_info('dances')")
              .get())
        row.read<String>('name'),
    };

    Future<sqlite3.Database> v43File({bool withDance = false}) async {
      final raw = sqlite3.sqlite3.openInMemory();
      final historical = GeneratedHelper().databaseForVersion(
        NativeDatabase.opened(raw, closeUnderlyingOnClose: false),
        43,
      );
      await historical.customSelect('SELECT 1').get();
      expect(
        await danceColumns(historical),
        isNot(contains('formation_fields_json')),
      );
      if (withDance) {
        await historical.customStatement(
          "INSERT INTO dances (id, title, form, formation_shape, "
          "formation_detail, formation_improper, progression, status, "
          "created_at, updated_at) VALUES ('d1', 'A Test Dance', 'ecd', "
          "'threeCoupleLongways', 'a detail', 1, 'none', 'active', "
          "1700000000, 1700000100)",
        );
      }
      await historical.close();
      return raw;
    }

    test('adds the column as NULL and leaves an existing dance as it was; '
        'its fields are read from its shape', () async {
      final raw = await v43File(withDance: true);
      final db = CompendiumDatabase(
        NativeDatabase.opened(raw, closeUnderlyingOnClose: false),
      );
      addTearDown(() async {
        await db.close();
        raw.close();
      });
      expect(
        (await db
                .customSelect('SELECT formation_fields_json AS f FROM dances')
                .get())
            .single
            .readNullable<String>('f'),
        isNull,
      );
      final repos = CompendiumRepositories(db, contraTaxonomy);
      final dance = (await repos.dances.getById('d1'))!;
      expect(dance.formation.shape, FormationShape.threeCoupleLongways);
      expect(dance.formation.detail, 'a detail');
      expect(dance.formation.improper, isTrue);
      expect(dance.formation.ecdFields, isNull);
      expect(dance.formation.fields.setSize, EcdSetSize.of(3));
      expect(dance.formation.fields.improperUnstated, isTrue);
      expect(
        dance.updatedAt,
        DateTime.fromMillisecondsSinceEpoch(1700000100 * 1000, isUtc: true),
        reason:
            'the migration must not touch updated_at, or sync would '
            'republish every dance',
      );
      final version = await db.customSelect('PRAGMA user_version').getSingle();
      expect(version.read<int>('user_version'), 44);

      // The new column holds what the shape cannot say.
      final fields = EcdFormationFields(
        shape: EcdSetShape.longways,
        setSize: EcdSetSize.of(3),
        unit: EcdSetUnit.couple,
        minorSet: EcdMinorSet.none,
        improperCouples: const [2],
      );
      await repos.dances.update(
        dance.copyWith(formation: fields.toFormation(detail: 'a detail')),
      );
      final back = (await repos.dances.getById('d1'))!.formation;
      expect(back.ecdFields, fields);
      expect(back.detail, 'a detail');
    });

    test('is idempotent over a column that already exists', () async {
      final raw = await v43File();
      raw.execute(
        'ALTER TABLE dances ADD COLUMN formation_fields_json TEXT NULL',
      );
      final db = CompendiumDatabase(
        NativeDatabase.opened(raw, closeUnderlyingOnClose: false),
      );
      addTearDown(() async {
        await db.close();
        raw.close();
      });
      expect(await danceColumns(db), contains('formation_fields_json'));
      final version = await db.customSelect('PRAGMA user_version').getSingle();
      expect(version.read<int>('user_version'), 44);
    });
  });

  group('v40 -> v41 upgrade (cited-id lookup indexes, #1935)', () {
    const indexes = {
      'dance_authors_choreographer_id',
      'dance_tags_tag_id',
      'dance_sources_source_id',
      'custom_field_values_field_id',
    };

    Future<Set<String>> indexNames(DatabaseConnectionUser db) async => {
      for (final row
          in await db
              .customSelect(
                "SELECT name FROM sqlite_master WHERE type = 'index'",
              )
              .get())
        row.read<String>('name'),
    };

    test('creates the four indexes and keeps every row', () async {
      final raw = sqlite3.sqlite3.openInMemory();
      final historical = GeneratedHelper().databaseForVersion(
        NativeDatabase.opened(raw, closeUnderlyingOnClose: false),
        40,
      );
      await historical.customSelect('SELECT 1').get();
      expect(
        (await indexNames(historical)).intersection(indexes),
        isEmpty,
        reason: 'a v40 database has none of them',
      );
      await historical.customStatement(
        "INSERT INTO choreographers "
        "(id, name) VALUES ('c1', 'Keep')",
      );
      await historical.close();

      final db = CompendiumDatabase(
        NativeDatabase.opened(raw, closeUnderlyingOnClose: false),
      );
      addTearDown(() async {
        await db.close();
        raw.close();
      });
      await db.customSelect('SELECT 1').get();

      expect(await indexNames(db), containsAll(indexes));
      final kept = await db
          .customSelect("SELECT name FROM choreographers WHERE id = 'c1'")
          .getSingle();
      expect(kept.read<String>('name'), 'Keep');
      final version = await db.customSelect('PRAGMA user_version').getSingle();
      expect(version.read<int>('user_version'), kCompendiumSchemaVersion);
    });

    test('is idempotent over an index that already exists', () async {
      final raw = sqlite3.sqlite3.openInMemory();
      final historical = GeneratedHelper().databaseForVersion(
        NativeDatabase.opened(raw, closeUnderlyingOnClose: false),
        40,
      );
      await historical.customSelect('SELECT 1').get();
      await historical.close();
      raw.execute('CREATE INDEX dance_tags_tag_id ON dance_tags(tag_id)');

      final db = CompendiumDatabase(
        NativeDatabase.opened(raw, closeUnderlyingOnClose: false),
      );
      addTearDown(() async {
        await db.close();
        raw.close();
      });
      await db.customSelect('SELECT 1').get();

      expect(await indexNames(db), containsAll(indexes));
    });
  });
}

Dance _rollAwayDance({
  required String id,
  required List<Figure> figures,
  Provenance? provenance,
  DateTime? deletedAt,
}) => Dance(
  id: id,
  title: id,
  figures: figures,
  provenance: provenance,
  callingNotes: 'preserve this dance metadata',
  rating: 4,
  createdAt: DateTime.utc(2024),
  updatedAt: DateTime.utc(2024),
  deletedAt: deletedAt,
);

Provenance _callersBoxProvenance(String externalId) => Provenance(
  source: ProvenanceSource.callersbox,
  externalId: externalId,
  importedAt: DateTime.utc(2024),
);

Future<void> _markPre1192SweepsComplete(CompendiumRepositories repos) async {
  for (final key in [
    purgeCorruptionRepairDoneKey,
    inversePairNormalisationDoneKey,
    starPromenadeHandRemovalDoneKey,
    gripSingleFileCanonicalInclusionDoneKey,
    promenadeTurnCircleWordingCanonicalRebuildDoneKey,
    compactDosidoSeesawCanonicalRebuildDoneKey,
    taxonomyV33CanonicalRebuildDoneKey,
    taxonomyV34CanonicalRebuildDoneKey,
    modifierContainerCanonicalRebuildDoneKey,
    taxonomyV37CanonicalRebuildDoneKey,
    taxonomyV38CanonicalRebuildDoneKey,
    taxonomyV39CanonicalRebuildDoneKey,
    ecdTaxonomyCanonicalRebuildDoneKey,
    squareTaxonomyCanonicalRebuildDoneKey,
    ecdTaxonomyV2CanonicalRebuildDoneKey,
    chainHandBackfillDoneKey,
  ]) {
    await repos.settings.set(key, 'done');
  }
  await repos.settings.set(sectionRuleVersionKey, kSectionRuleVersion);
  await repos.settings.set(taxonomyV35FigureNormalizationDoneKey, true);
}

/// A [CompendiumRepositories] whose derived-index rebuild throws on its first
/// invocation and succeeds thereafter — used to prove [ensureMigrated] retries
/// after a transient failure rather than caching it.
class _FailingOnceRepositories extends CompendiumRepositories {
  _FailingOnceRepositories(super.db, super.taxonomy);

  int rebuildAttempts = 0;

  @override
  Future<void> runDerivedRebuild({
    DerivedRebuildProgressCallback? onProgress,
  }) async {
    rebuildAttempts++;
    if (rebuildAttempts == 1) {
      throw StateError('injected rebuild failure');
    }
    await super.runDerivedRebuild(onProgress: onProgress);
  }
}

/// Asserts that the next launch over [db] runs no derived rebuild: a one-time
/// sweep's marker, not [CompendiumRepositories.ensureMigrated]'s memo, must
/// stop it. A second `ensureMigrated` on the same repositories object returns
/// the memoized first run, so it could never show a sweep running twice.
Future<void> _expectNoRebuildOnRelaunch(
  CompendiumDatabase db,
  Taxonomy taxonomy,
) async {
  final relaunched = _CountingRepositories(db, taxonomy);
  await relaunched.ensureMigrated();
  expect(relaunched.rebuildAttempts, 0, reason: 'runs once');
}

/// Counts [runDerivedRebuild] calls without interfering with the real rebuild.
class _CountingRepositories extends CompendiumRepositories {
  _CountingRepositories(super.db, super.taxonomy);

  int rebuildAttempts = 0;

  @override
  Future<void> runDerivedRebuild({
    DerivedRebuildProgressCallback? onProgress,
  }) async {
    rebuildAttempts++;
    await super.runDerivedRebuild(onProgress: onProgress);
  }
}
