import 'package:drift/drift.dart';

import '../model/enums.dart';
import '../model/difficulty_level.dart';
import '../model/formation.dart';
import '../sync/sync_record_kind.dart';
import 'tables.dart';

part 'database.g.dart';

/// The raw FTS5 virtual table backing full-text search.
///
/// Not a typed drift [Table]: it is a derived index that only the repository
/// layer ever writes to (in lockstep with [DanceFigures]); drift's typed FTS5
/// support targets `content=<table>`/`content=''` tables tied to a rowid
/// convention that doesn't map cleanly onto our text-typed `dances.id`
/// primary key. This table carries `dance_id` as an `UNINDEXED` column
/// instead, matching the DDL sketched in `docs/design/storage.md`, so rows
/// are matched back to a dance directly without any implicit-`rowid`
/// bookkeeping. (The design sketch originally specified a contentless
/// `content=''` table; it was corrected to this `UNINDEXED`-column DDL to
/// match what was actually built.) Same derived/rebuildable behavior,
/// simpler and more robust to maintain.
const String createDanceFtsSql = '''
CREATE VIRTUAL TABLE dance_fts USING fts5(
  dance_id UNINDEXED,
  title, authors, hook, notes, figures_text, custom_values, sources,
  tokenize = 'unicode61 remove_diacritics 1',
  prefix = '1 2'
)
''';

/// FTS5 trigram index for literal 3+ character substring search.
const String createDanceSubstringFtsSql = '''
CREATE VIRTUAL TABLE dance_substring_fts USING fts5(
  dance_id UNINDEXED,
  title, authors, hook, notes, figures_text, custom_values, sources,
  tokenize = 'trigram'
)
''';

/// The schema-v2 helper index for section-aware figure search
/// (`docs/design/search.md`). Only the `(move, section)` index is created:
/// the `Then` sequence self-join is driven by `a.dance_id = b.dance_id`, which
/// is already served by the implicit index SQLite creates for the
/// `dance_figures` composite primary key `{danceId, idx}` (same leading
/// column). The correlation column `group_idx` (#748) is compared inside that
/// per-dance row set, and `Then` also reads the next existing group with two
/// `MIN(group_idx)` subqueries per candidate row. A dance holds only tens of
/// figures, so no separate index on it has been needed. Measured when `Then`
/// became "immediately follows" (`benchmark/search_benchmark.dart`, 20,000
/// dances, `before` pinned by move and section): median 13.7 ms against 14.0 ms
/// for the old `<` correlation. A regression in that case is the signal to add
/// one.
const List<String> searchIndexSql = [
  'CREATE INDEX IF NOT EXISTS dance_figures_move_section '
      'ON dance_figures(move, section)',
];

/// The v14 lookup index over `programs.venue_id`.
///
/// `VenueRepository.delete`'s guard counts the programs still referencing a
/// venue (`SELECT COUNT(id) FROM programs WHERE venue_id = ?`). Because a
/// venue is explicitly reusable across many programs, without this index that
/// COUNT would full-scan the whole `programs` table on every guarded delete
/// (O(total programs)); the index lets SQLite restrict the scan to just the
/// matching references. Declared raw (like [searchIndexSql]) rather than as a
/// drift-managed index. Originally applied in both `onCreate` and the v14
/// upgrade step (so fresh and migrated databases got it identically); the
/// upgrade step was retired along with v11-v19 when the floor was raised to
/// v20 (every surviving database already has this index from its own history),
/// so only `onCreate` still references it.
const List<String> venueLookupIndexSql = [
  'CREATE INDEX IF NOT EXISTS programs_venue_id ON programs(venue_id)',
];

/// Lookup index for `dance_id` on `dance_links` (schema v13).
///
/// Unlike the other dance-child tables — `dance_figures {danceId, idx}`,
/// `dance_authors {danceId, choreographerId}`, `dance_tags {danceId, tagId}`,
/// `dance_sources {danceId, sourceId}`, `custom_field_values {danceId, fieldId}`
/// and `provenance {danceId}` — whose composite primary keys lead with
/// `danceId` (so SQLite's implicit PK index already serves `WHERE dance_id IN
/// (…)`), `dance_links` is keyed on its own `id` alone. Without this index every
/// `dance_id IN (…)` chunk in [DanceRepository.listAll]'s batched link loader
/// (and the single-id lookup behind `getById`) is a full table scan, making the
/// link hydration O(N²) in row work as links grow with the collection. This
/// index turns each lookup into an index seek (`SEARCH … USING INDEX`) — the
/// loader still visits the matched `dance_links` rows to read the other columns
/// (it is a lookup index, not a covering one), but it no longer scans the whole
/// table — so the batching scales in execution work, not only in query count.
const String danceLinksDanceIdIndexSql =
    'CREATE INDEX IF NOT EXISTS dance_links_dance_id ON dance_links(dance_id)';

/// Lookup index for marked related-dance links by target (schema v31).
///
/// Transitive-group reconciliation discovers incoming marked related links by
/// target, marker, and kind. The owner id is included so the query can return
/// its distinct result without reading the table rows.
const String danceLinksTargetTransitiveIndexSql =
    'CREATE INDEX IF NOT EXISTS dance_links_target_transitive '
    'ON dance_links(target_dance_id, transitive, kind, dance_id)';

/// Lookup index for the in-use guard on a configurable difficulty level.
const String dancesDifficultyLevelIdIndexSql =
    'CREATE INDEX IF NOT EXISTS dances_level_id ON dances(level_id)';

/// Lookup index for `dance_id` on `program_slots` (schema v16).
///
/// `program_slots` is keyed on its own `id` alone (not a `{danceId, ...}`
/// composite), so every per-dance calling-history/stats lookup that filters
/// `program_slots` by `dance_id` — `lastCalledByDance`, `countByDance`,
/// `callingHistoryForDance`, `halfCallingStatsForDance`,
/// `_sortByLastCalled`, and `_cleanupDanglingReferences` — full-scans the
/// whole table. This mirrors the v13 `dance_links_dance_id` index: a plain
/// lookup index (not covering) that turns those scans into index seeks.
const String programSlotsDanceIdIndexSql =
    'CREATE INDEX IF NOT EXISTS program_slots_dance_id '
    'ON program_slots(dance_id)';

/// Lookup indexes over the cited-id column of the four dance join tables
/// (schema v41, #1935).
///
/// `dance_authors {danceId, choreographerId}`, `dance_tags {danceId, tagId}`,
/// `dance_sources {danceId, sourceId}` and `custom_field_values {danceId,
/// fieldId}` all lead their primary key with `dance_id`, so the implicit index
/// serves "what does this dance cite" but not "who cites this record". Two
/// queries ask the second question, and without these each is a full scan of
/// the join table:
///
/// * `CompendiumSyncStorage._hasCitation`, for a choreographer, tag,
///   published source or custom field: run for every pending deletion on every
///   `snapshot()` and for each inbound tombstone.
/// * `DanceRepository.danceIdsDerivingFrom` (#1920), which looks up the dances
///   citing a changed choreographer, source or custom field. It never reads
///   `dance_tags`, so that table's index serves `_hasCitation` alone.
///
/// Plain lookup indexes, not covering, as for [danceLinksDanceIdIndexSql]. The
/// `dance_links` target, `program_slots.dance_id`, `programs.venue_id` and
/// `dances.level_id` lookups `_hasCitation` also makes are already indexed.
const List<String> citedIdLookupIndexSql = [
  'CREATE INDEX IF NOT EXISTS dance_authors_choreographer_id '
      'ON dance_authors(choreographer_id)',
  'CREATE INDEX IF NOT EXISTS dance_tags_tag_id ON dance_tags(tag_id)',
  'CREATE INDEX IF NOT EXISTS dance_sources_source_id '
      'ON dance_sources(source_id)',
  'CREATE INDEX IF NOT EXISTS custom_field_values_field_id '
      'ON custom_field_values(field_id)',
];

/// Lookup index over `dance_interpreters.choreographer_id` (schema v42), for
/// the "who credits this person as interpreter" lookups:
/// `CompendiumSyncStorage._hasCitation`, the `ChoreographerRepository.delete`
/// guard, `ReferenceEditRepository`'s live-dance counts and merge joins, and
/// `rewriteLocalReferences`. Unlike the `dance_authors` index in
/// [citedIdLookupIndexSql], it does not serve
/// `DanceRepository.danceIdsDerivingFrom`, which never reads this table: no
/// derived row holds interpreters.
const String danceInterpretersChoreographerIdIndexSql =
    'CREATE INDEX IF NOT EXISTS dance_interpreters_choreographer_id '
    'ON dance_interpreters(choreographer_id)';

/// Settings key marking that a schema migration touched the derived figure
/// index and the `dance_figures` rows must be rebuilt from `figures_json`.
///
/// Written durably inside the migrating open (`beforeOpen`'s FTS repair; the
/// `onUpgrade` steps that used to set it are retired), so it survives a crash
/// between the repair and the rebuild, and cleared by
/// [CompendiumRepositories.ensureMigrated] only after the rebuild succeeds.
const String derivedRebuildRequiredKey = '__derived_rebuild_required__';

/// Settings key marking that the one-time purge-corruption repair (#429/#466)
/// has run against this database.
///
/// A pre-fix hard purge could leave two kinds of row that the domain layer
/// rejects: a *dance-only* `program_slots` row nulled to `(danceId, text) =
/// (null, null)` (#429), and a `relatedDance` `dance_links` row whose
/// `targetDanceId` was SET NULL (#466). Either one throws on load and takes
/// down the whole Programs / Collection listing. [CompendiumRepositories.
/// ensureMigrated] repairs any such legacy rows once and then writes this key
/// so the sweep is skipped on every later open.
///
/// Deliberately a durable settings marker rather than a schema bump: the
/// corruption can exist in databases already stamped at the current schema
/// version, so a version-gated migration would miss them.
const String purgeCorruptionRepairDoneKey = '__purge_corruption_repair_done__';

/// Settings key marking that the `dance_figures.section` column has been
/// recomputed under the corrected zero-beat phrase-boundary rule (#844).
///
/// Previous builds attributed a zero-beat figure at a phrase boundary to the
/// *next* phrase; the fix attributes it to the *preceding* one. Existing rows
/// carry the wrong label and must be recomputed.
///
/// The value names the rules the rows were built with, so raising it rebuilds
/// them once more on every device: `'1'` is the zero-beat rule above, and
/// `'2'` leaves headings, comments and diagrams out of the index (ADR-014 §7),
/// and `'3'` places a step left out of the count, or with its author's phrase
/// label, by ADR-014 §6. Each is for a dance that reached a device before the
/// build that knows the rule.
///
/// The current value means the recomputation has run. [CompendiumRepositories.
/// ensureMigrated] writes this key *after* [DanceRepository.rebuildAllDerived]
/// succeeds, so a crash between them leaves the key absent, or with the value
/// of the older rules, and the rebuild retries on the next open. On a fresh
/// install the collection is empty; the rebuild runs but produces no rows and
/// the key is written immediately.
///
/// Deliberately a settings-marker rather than a schema bump: no column shape
/// is changing, only values. #837 set the schema floor at v11; a no-DDL bump
/// would muddy that history.
const String sectionRuleVersionKey = '__section_rule_version__';

/// The value written to [sectionRuleVersionKey] once the rebuild has run.
const String kSectionRuleVersion = '3';

/// Settings key for the one-time inverse-pair move-id normalisation (#870).
/// Written after a successful pass so it runs at most once per database.
const String inversePairNormalisationDoneKey =
    '__inverse_pair_normalisation_done__';

/// Settings key for the one-time `star_promenade.hand` retirement (#843,
/// taxonomy v26). Written after a successful pass so it runs at most once per
/// database.
const String starPromenadeHandRemovalDoneKey =
    '__star_promenade_hand_removal_done__';

/// Settings key for the one-time grip / singleFile canonical-text promotion
/// (#749 Gap B, taxonomy v27). Written after the derived rebuild that indexes
/// `star.grip`, `promenade.singleFile`, and `circle.singleFile` into
/// `dance_fts`, so the rebuild runs exactly once per database.
///
/// The rebuild is owed by the TAXONOMY CHANGE, not by rewrite count: adding
/// these tokens to `renderCanonical` changes the FTS-indexed text for any
/// figure with a non-default grip or singleFile, regardless of whether
/// `figures_json` itself changes.
const String gripSingleFileCanonicalInclusionDoneKey =
    '__grip_single_file_canonical_inclusion_done__';

/// Settings key for the one-time `chain.hand` role-implied backfill (#976,
/// taxonomy v28). Written after a successful pass so it runs at most once per
/// database.
///
/// For every stored `chain` figure that names a `who` of `role1s`/`role2s`
/// but stores no `hand`, the pass writes the role-implied side
/// (`chainHandForWho`) so structured search (`danceIdsWithFigure`, which
/// queries `move` + stored `params_json` — NOT `Taxonomy.effectiveParams`,
/// per `database.dart`'s own contract below) finds a bare `ladies chain`
/// imported before this release exactly like one imported after it. A chain
/// with no stored `who` is deliberately left alone: its role is unknown, so
/// any hand written for it would come from the taxonomy default rather than
/// the source (see the taxonomy's `chain.hand` doc comment).
///
/// Unlike the taxonomy-version-owed sweeps above (grip/singleFile,
/// star_promenade.hand), this pass's rebuild is owed strictly by ROW COUNT,
/// matching `_normaliseInversePairMoveIdsIfNeeded`: a bare chain's canonical
/// text is unaffected either way (the renderer already silences the
/// role-implied `hand`, whether it is the `unspecified` sentinel pre-backfill
/// or the concrete side post-backfill — see `renderer.dart`'s chain-hand
/// silencing block), so the derived index goes stale only for the rows this
/// pass actually rewrites (`params_json`'s stored `hand`), never
/// unconditionally.
const String chainHandBackfillDoneKey = '__chain_hand_backfill_done__';

/// Settings key for the one-time promenade/circle canonical-text rebuild
/// owed by the v30 taxonomy change (#989): `circle.singleFile`'s canonical
/// parenthetical widened from `(circle)` to carry the spin word (e.g.
/// `(circle, clockwise)`), and `promenade.turn` — a brand-new param with a
/// CONCRETE default (`counterclockwise`) — now renders into every stored
/// promenade's canonical text unless silenced, which happens only at the
/// pure-default combination (`dir=='across' && turn=='counterclockwise'`,
/// mirroring how `dir` itself has always been silenced only at its own
/// default). `destination`'s render gate also widened from
/// `singleFile==true` to `dir != 'across'`, which can newly SUPPRESS a
/// clause that was rendering before (an existing
/// `singleFile==true, dir=='across'` figure with a stored `destination`
/// stops emitting it) as well as newly emit one that wasn't rendering
/// before.
///
/// Exactly the [gripSingleFileCanonicalInclusionDoneKey] shape: no
/// `figures_json` rewrite, only the derived index (canonical text + FTS row)
/// changes, and the rebuild is owed by the TAXONOMY CHANGE, not by rewrite
/// count — a stored promenade whose `figures_json` never changes still has
/// stale canonical/FTS text after this ships. Owner ruling (2026-08-18): "the
/// risks of a rebuild" are accepted knowingly ("this is beta, our users will
/// survive"), overriding the sentinel-default alternative that would have
/// made this rebuild avoidable (see the comment on the taxonomy's
/// `promenade.direction`, `turn` until v35, for the full record).
///
/// Written after a successful pass so it runs at most once per database.
const String promenadeTurnCircleWordingCanonicalRebuildDoneKey =
    '__promenade_turn_circle_wording_canonical_rebuild_done__';

/// Settings key for the one-time compact do-si-do/seesaw canonical-text
/// rebuild owed by taxonomy v32. Existing figures keep their stable IDs and
/// JSON, but their rendered canonical names and FTS rows change.
const String compactDosidoSeesawCanonicalRebuildDoneKey =
    '__compact_dosido_seesaw_canonical_rebuild_done__';

/// Settings key for the one-time canonical/FTS rebuild owed by taxonomy v33.
/// The v33 defaults and figure-eight canonical template change effective
/// canonical text for existing figures. The pass also rewrites source JSON in
/// one case: it drops the old parser's explicit `partners` subject from
/// assumed bare `box_circulate` figures, so the new default can apply.
const String taxonomyV33CanonicalRebuildDoneKey =
    '__taxonomy_v33_canonical_rebuild_done__';

/// Settings key for the one-time canonical/FTS rebuild and source normalization
/// owed by taxonomy v34. Existing Callers Box mad robins that assumed an
/// unstated in-front role are rewritten with an explicit `unspecified` subject.
const String taxonomyV34CanonicalRebuildDoneKey =
    '__taxonomy_v34_canonical_rebuild_done__';

/// Settings key for the one-time canonical/FTS rebuild owed by taxonomy v37.
/// The courtesy turn's default rotation became counterclockwise, which changes
/// the canonical text of every stored courtesy turn that does not state its
/// direction, without changing its source JSON.
const String taxonomyV37CanonicalRebuildDoneKey =
    '__taxonomy_v37_canonical_rebuild_done__';

/// Settings key for the one-time canonical/FTS rebuild owed by taxonomy v38.
/// Ten seeded defaults changed (listed in the v38 entry of
/// `docs/design/figure-taxonomy.md`), which changes the canonical text of every
/// stored figure that does not state them, without changing its source JSON.
const String taxonomyV38CanonicalRebuildDoneKey =
    '__taxonomy_v38_canonical_rebuild_done__';

/// Settings key for the one-time canonical/FTS rebuild owed by taxonomy v39
/// (#2120). A figure 8 or poussette fraction of `other` now reads its sibling
/// `amount` and, when it states none, renders as an unstated amount instead of
/// the bare word "other", which changes the canonical text of every stored
/// such figure without changing its source JSON.
const String taxonomyV39CanonicalRebuildDoneKey =
    '__taxonomy_v39_canonical_rebuild_done__';

/// Settings key for the one-time canonical/FTS rebuild owed when the English
/// Country Dance taxonomy first ships (ADR-006). A dance already holding
/// `ecd_` move IDs, from a newer peer or an archive, was indexed while those
/// IDs were unknown, as the bare ID; with the taxonomy they render as
/// movements. Nothing rebuilds from a taxonomy version, so this marker does.
const String ecdTaxonomyCanonicalRebuildDoneKey =
    '__ecd_taxonomy_canonical_rebuild_done__';

/// Settings key for the one-time canonical/FTS rebuild owed when the square
/// taxonomy first ships (ADR-007), for the reason
/// [ecdTaxonomyCanonicalRebuildDoneKey] gives: a dance already holding `sq_`
/// move IDs was indexed while they were unknown, as the bare ID.
const String squareTaxonomyCanonicalRebuildDoneKey =
    '__square_taxonomy_canonical_rebuild_done__';

/// Settings key for the one-time canonical/FTS rebuild owed by ECD taxonomy
/// v2 (ADR-006 §9.7). A build on v1 indexes a v2 figure it receives (by
/// sync, a backup or a share link) with v1's wording: a spiral as its bare
/// ID, a double Mad Robin (#2862) as a plain one. Nothing rebuilds from a
/// taxonomy version, so this marker does, once, after the update. It covers
/// every v2 change (the maintainer's ruling of 12 December 2026), so a
/// change added to v2 before it ships needs no marker of its own.
const String ecdTaxonomyV2CanonicalRebuildDoneKey =
    '__ecd_taxonomy_v2_canonical_rebuild_done__';

/// Settings key for the one-time canonical/FTS rebuild owed by the modifier
/// container structural tokens. Existing figures gain searchable canonical
/// container text without changing their source JSON.
const String modifierContainerCanonicalRebuildDoneKey =
    '__modifier_container_canonical_rebuild_done__';

/// Settings key marking that persisted figures have been normalized to the
/// taxonomy v35 parameter names and move ids.
const String taxonomyV35FigureNormalizationDoneKey =
    '__taxonomy_v35_figure_normalization_done__';

/// Settings key for the one-time repair of legacy CallersBox `roll_away`
/// figures whose per-role annotation was stored only as a note (#1192).
///
/// The pass is provenance-scoped and rewrites only the exact old parser shape;
/// the marker is written after the source rewrite and derived-index rebuild
/// succeed.
const String callersBoxRollAwayRoleRepairDoneKey =
    '__callersbox_roll_away_role_repair_done__';

/// Settings key for the one-time move of a star promenade's center from its
/// note into the `center` and `centerHand` params (taxonomy v41, #2789).
///
/// Until v41 The Caller's Box import wrote a `(WR)`-style cell as the note
/// `<dancers> by the <right|left> in the center`; now it fills the params. The
/// pass rewrites a stored `star_promenade` only when its whole note is exactly
/// one such phrase and neither param is stated yet (the maintainer's decision
/// 1 on #2789), clearing the note in the same write. Every other note is left
/// alone. The marker is written after the source rewrite and the derived
/// rebuild succeed, so an interrupted pass retries on the next open. A backup
/// restored later is converted as it is restored (`ArchiveRestorer`).
const String starPromenadeCenterNoteMigrationDoneKey =
    '__star_promenade_center_note_migration_done__';

/// Settings key for the one-time move of an ECD turn single's end facing from
/// its note into `endFacing` and `endFacingWhom` (ECD taxonomy v2, #2861).
///
/// Until v2 a turn single held no end facing, so the ECD line reader wrote
/// `turn single right face P` as the note `end facing partners` (or
/// `neighbors`), joined by `; ` to any other note (the maintainer, 26
/// November 2026). On 13 December 2026 the maintainer ruled that a turn
/// single holds an end facing and that stored notes are migrated. The pass
/// rewrites a stored `ecd_turn_single` only when one of its note's `; `-parts
/// is exactly such a phrase and it states no end facing yet, and removes that
/// part in the same write. Every other note is left alone. The marker is
/// written after the source rewrite and the derived rebuild succeed, so an
/// interrupted pass retries on the next open. A backup restored later is
/// converted as it is restored (`ArchiveRestorer`).
const String ecdTurnSingleFacingNoteMigrationDoneKey =
    '__ecd_turn_single_facing_note_migration_done__';

/// Settings key for the one-time backfill of `ecd_set.bothSides` (ECD
/// taxonomy v2, #2850).
///
/// Before v2 a set had no way to say it went to one side only, so every
/// stored set means the usual set to both sides. The pass writes the flag's
/// default, `true`, into every stored `ecd_set` that does not state it
/// (`DanceRepository.backfillEcdSetBothSidesFigures`), recursing into
/// containers, so the stored bytes and the derived rows' params state what
/// the set means (search already read a missing flag as its default, see
/// `unsetFlagReading`). A set that already states the flag is left alone,
/// and one stored without it later still means both sides. The row rewrites and the durable derived-rebuild
/// marker are committed together, then the derived rows are rebuilt, then
/// this marker is written, so an interrupted pass retries on the next open.
/// A backup restored later is converted as it is restored
/// (`ArchiveRestorer`).
const String ecdSetBothSidesBackfillDoneKey =
    '__ecd_set_both_sides_backfill_done__';

/// Settings key for the one-time rewrite of `roll_away` figures stored before
/// contra taxonomy v41 with `halfSashay: false` (#2736).
///
/// Before v41 that was the flag's default, written on every roll away the
/// figure editor created and every one ContraDB imported; since v41 it means
/// the guiding dancer stays put. Decoding already reads such a figure as a
/// half sashay (`figure_codec.dart`); the sweep drops the stored `false` so the
/// bytes and the derived index agree with that reading. The marker is written
/// after the source rewrite and derived-index rebuild succeed.
const String rollAwayPreV41HalfSashayRepairDoneKey =
    '__roll_away_pre_v41_half_sashay_repair_done__';

/// Settings key for the one-time repair of Caller's Box `roll_away` figures
/// imported before contra taxonomy v41 from a `(W roll R, M stay put)` line
/// (#2736).
///
/// The importer before v41 did not read `stay put`: it left `who` unset and
/// kept the annotation only as a note, so under v41's default such a figure
/// reads as a half sashay. The pass is provenance-scoped, rewrites only that
/// exact shape (setting `who` to the role that stays put and `halfSashay` to
/// false, as a fresh import does), and the marker is written after the source
/// rewrite and derived-index rebuild succeed.
const String callersBoxRollAwayStayPutRepairDoneKey =
    '__callersbox_roll_away_stay_put_repair_done__';

/// Settings marker holding the fingerprint of the twin tables
/// (`shippedTwinTablesFingerprint`) whose pass over the collection has run on
/// this database (ADR-010 §4.6, §9 step 5).
///
/// When the stored fingerprint differs from this build's, absent included,
/// `CompendiumRepositories.ensureMigrated` upgrades every live contra or
/// English dance's borrowed figures that a twin maps fully
/// (`DanceRepository.upgradeBorrowedTwinsInStore`). Each upgrade is an
/// ordinary edit stamped one tick past the dance's own `updatedAt`, so it
/// outranks the version it replaces; a dance whose same-second choice is
/// waiting is skipped, so the choice stays the user's. The content repairs above rewrite
/// `figures_json` in place and keep `updatedAt`, yet sync still uploads the
/// changed body (`SyncMergeEngine.plan`), so a peer that has not run the
/// repair sees two bodies at one stamp (pre-stable audit F-02). The marker
/// is written once the pass has examined every candidate, even if a dance
/// among them could not be written (that dance is reported, and upgraded at
/// its next save or after a sync pass);
/// a pass that throws writes none and runs again on the next open. Its value
/// is the fingerprint as a JSON string.
const String borrowedTwinUpgradeFingerprintKey =
    '__borrowed_twin_upgrade_fingerprint__';

/// Settings marker containing the shareable-text normalization algorithm and
/// exact scope that has been backfilled successfully.
const String shareableTextNormalisationScopeKey =
    '__shareable_text_normalisation_scope__';

/// Settings key marking that this database has had the one-time derived-index
/// repair owed by the normalization pass's dance-only rebuild condition
/// (#1346).
///
/// Between v0.2.0-beta and this fix the pass set its rebuild flag only when the
/// rewritten row was in `dances`, so a pass that repaired
/// `choreographers.name`, `published_sources.title`/`.author` or
/// `custom_field_values.value_text` left `dance_fts` / `dance_substring_fts`
/// holding pre-normalization text and wrote its completion marker anyway.
/// Bumping the algorithm version would not repair those installs: the re-run
/// finds every row already normalized, rewrites nothing, sets no flag and so
/// rebuilds nothing. The index has to be repaired directly, once.
///
/// Owed by an install that completed the pass under the old code, which is why
/// the sweep is gated on the scope marker's presence rather than run
/// unconditionally: a database that has never completed the pass has no
/// pre-fix rewrite to have missed, and the pass itself now rebuilds on any
/// rewrite. A database with nothing owed writes this marker immediately, so the
/// next open cannot mistake its absence for a debt.
///
/// #1346 also deferred the repair while the library held a dance row the
/// rebuild could not read, clearing this marker to re-arm the sweep. That is
/// gone: #1347 made the rebuild tolerate such a row, so there is nothing to
/// defer and this marker has one meaning again — the repair is done.
const String normalisationDerivedIndexRepairDoneKey =
    '__normalisation_derived_index_repair_done__';

/// Settings key for the one-time custom-field index repair (maintainer
/// decision search-index (a), 2026-10-29). Since that change the search bar's
/// text index leaves out the values of a field whose Searchable setting is off
/// and of every yes/no field (`customFieldIndexesValueText`); an index written
/// before it still carries them. The pass reindexes exactly the dances holding
/// a value for such a field, so a library with none pays nothing but the
/// lookup.
///
/// Owed by the RULE CHANGE, not by any row change, like
/// [gripSingleFileCanonicalInclusionDoneKey]. Written after a successful pass
/// so it runs at most once per database; an interrupted pass retries on the
/// next open.
const String customFieldIndexRepairDoneKey =
    '__custom_field_index_repair_done__';

/// Settings key for the one-time custom-number index repair. The search bar's
/// text index used to carry a whole-number custom value as "3.0" (a `double`'s
/// `toString`); it now carries "3" (`_customValueIndexText`), but a row written
/// before that still has the old text, which gave false hits for "0". The pass
/// reindexes exactly the dances holding a value for a number field that is
/// indexed, so a library with none pays only the lookup.
///
/// Owed by the RULE CHANGE, not by any row change, like
/// [customFieldIndexRepairDoneKey]. Written after a successful pass so it runs
/// at most once per database; an interrupted pass retries on the next open.
const String customNumberIndexRepairDoneKey =
    '__custom_number_index_repair_done__';

/// The `(table, column)` address of a column both writers of
/// `normalisation_skips` can record against.
///
/// `docs/design/sync-spec.md` §4.1 requires the spelling to "come from a single
/// generated source shared by both writers", and says why: retry's condition (a)
/// correlates entries by grouping on `(table, column)`, so if the one-time pass
/// and the write-path carve-out spell a column differently their entries never
/// group, collision detection silently degrades, and nothing anywhere raises.
/// Until issue #1348 the carve-out sites each hand-typed their own pair of
/// string literals.
///
/// [address] is the snake_case `table.column` form the classification registry
/// already keys on (`'choreographers.name'`), which is the spelling §4.1 pins —
/// the in-scope column set is defined over it.
class NormalisationSkipColumn {
  const NormalisationSkipColumn(this.table, this.column);

  /// The snake_case table name, as `normalisation_skips.table_name` stores it.
  final String table;

  /// The snake_case column name, as `normalisation_skips.column_name` stores
  /// it.
  final String column;

  /// The `table.column` spelling `fieldClassifications` is keyed on.
  String get address => '$table.$column';

  @override
  String toString() => address;
}

/// `choreographers.name` — one of the four `UNIQUE` natural keys §4.1 groups
/// before writing.
const choreographerNameNormalisation = NormalisationSkipColumn(
  'choreographers',
  'name',
);

/// `tags.name` — one of the four `UNIQUE` natural keys §4.1 groups before
/// writing.
const tagNameNormalisation = NormalisationSkipColumn('tags', 'name');

/// `difficulty_levels.label` — one of the four `UNIQUE` natural keys §4.1
/// groups before writing.
const difficultyLevelLabelNormalisation = NormalisationSkipColumn(
  'difficulty_levels',
  'label',
);

/// `custom_field_defs.key` — one of the four `UNIQUE` natural keys §4.1 groups
/// before writing.
const customFieldKeyNormalisation = NormalisationSkipColumn(
  'custom_field_defs',
  'key',
);

/// Every natural-key column in §4.1's scope, in one list so the pass's grouping
/// set and the four repositories' carve-outs cannot diverge.
const naturalKeyNormalisationColumns = <NormalisationSkipColumn>[
  choreographerNameNormalisation,
  tagNameNormalisation,
  difficultyLevelLabelNormalisation,
  customFieldKeyNormalisation,
];

/// `settings.value_json` — the settings half of the pass, whose collisions are
/// between object keys inside one value rather than between sibling rows. §4.1
/// names this address explicitly ("`table` `settings`, `column` `value_json`
/// and `record_id` the settings key").
const settingsValueNormalisation = NormalisationSkipColumn(
  'settings',
  'value_json',
);

/// Records the address of a row the normalization pass left as stored, so the
/// pass can re-attempt it later.
///
/// There are three reasons a row is left, not one: a unique natural-key value
/// whose normalized form another row already occupies; a settings value whose
/// object keys normalize to the same string; and a JSON column whose stored
/// value cannot be canonicalized at all — malformed, or itself key-colliding
/// (#1347). Only the first is a collision with a sibling row; the pass records
/// all three the same way because the retry unit is the same.
Future<void> recordNormalisationSkip(
  CompendiumDatabase db, {
  required String table,
  required String column,
  required String recordId,
}) => db.customStatement(
  'INSERT OR REPLACE INTO normalisation_skips '
  '(table_name, column_name, record_id) VALUES (?, ?, ?)',
  [table, column, recordId],
);

/// [recordNormalisationSkip] for a column whose address is fixed at compile
/// time.
///
/// The write-path carve-outs use this rather than the string form so a call
/// site cannot spell half an address itself — §4.1 asks for the identifiers to
/// be "declared once … and imported at all four sites", and a helper taking the
/// pair as one object is how that becomes unfalsifiable rather than a
/// convention. The one-time pass keeps the string form because it walks a
/// column set derived from the classification registry at runtime, which is the
/// same single source by a different route.
Future<void> recordNormalisationSkipAt(
  CompendiumDatabase db,
  NormalisationSkipColumn column, {
  required String recordId,
}) => recordNormalisationSkip(
  db,
  table: column.table,
  column: column.column,
  recordId: recordId,
);

/// Removes the entry [recordNormalisationSkip] wrote, once the row it names no
/// longer needs re-attempting.
///
/// `docs/design/sync-spec.md` §4.1 requires the pass to "re-attempt the
/// recorded rows on each subsequent open, **clearing an entry once its row is
/// written**", because the entry is what keeps the pass from taking its early
/// return: while any entry remains, every launch re-scans the whole library
/// (#1346).
///
/// Paired with [recordNormalisationSkip] here rather than written out at each
/// call site so the two writers cannot spell the address differently. §4.1
/// (`:600`–`:619`) requires the `(table, column)` spelling be pinned to one
/// source for exactly that reason — a record and a clear that disagree about
/// the spelling would leave an entry nothing can ever remove.
///
/// **There is no single "is it clear-able?" predicate**, and assuming one is
/// the mistake to avoid. The three things that record an entry fail for three
/// different reasons and become writable under three different conditions — see
/// `_normaliseShareableTextIfNeeded`, which applies each separately.
Future<void> clearNormalisationSkip(
  CompendiumDatabase db, {
  required String table,
  required String column,
  required String recordId,
}) => db.customStatement(
  'DELETE FROM normalisation_skips WHERE table_name = ? '
  'AND column_name = ? AND record_id = ?',
  [table, column, recordId],
);

/// [clearNormalisationSkip] for a column whose address is fixed at compile
/// time, so a clear cannot spell an address the matching record did not.
Future<void> clearNormalisationSkipAt(
  CompendiumDatabase db,
  NormalisationSkipColumn column, {
  required String recordId,
}) => clearNormalisationSkip(
  db,
  table: column.table,
  column: column.column,
  recordId: recordId,
);

/// The current on-disk schema version of [CompendiumDatabase].
///
/// Exposed as a top-level constant (in addition to the [CompendiumDatabase.
/// schemaVersion] getter) so the app-layer migration preflight can compare a
/// file's persisted `user_version` against the running schema *without* opening
/// the database. Keep this and the migration `onUpgrade` steps in lockstep.
const int kCompendiumSchemaVersion = 44;

/// The oldest on-disk schema version this build can still upgrade.
///
/// Schema versions below this were retired (#837, then raised to v35, to v39
/// when every release before v0.7.0 was retired, and to v40 when v0.7.0 was
/// retired): their `onUpgrade` steps, fixture databases and
/// `drift_schemas/generated/` dumps have been deleted, so there is no
/// migration path from such a file to head. `onUpgrade` refuses one
/// explicitly rather than running only the surviving steps and silently
/// producing a structurally wrong database.
///
/// The value is the schema version shipped by the oldest *supported release*,
/// `v0.8.0-beta` — not simply the oldest version whose code still exists.
/// v0.7.0-beta shipped v39 (the last version below this floor ever shipped)
/// and v0.8.0-beta shipped v40, so a database last opened by v0.7.0-beta or
/// earlier is below the floor and will be refused; that is deliberate, on the
/// basis that v0.7.0 reaches its end of life on 2026-11-30 and the next
/// release is cut after that date (maintainer, 2026-11-25).
///
/// Raising this is a user-visible change: databases below the new floor stop
/// opening. It needs an app `changelog.d/` fragment, stated in user-facing
/// terms, with the release whose schema version is being adopted named as the reason.
///
/// The floor keeps a real fixture, `test/storage/fixtures/v40.sqlite`, captured
/// from that release's tag. Its name is derived from this constant in
/// `test/storage/real_release_fixture_test.dart`, so raising the floor fails
/// that test until a fixture for the new floor is committed.
const int kMinSupportedSchemaVersion = 40;

/// The Caller's Compendium local database.
///
/// The per-version schema log — every version from v1, including the
/// v1–v39 entries retired by #837 and the floor raises since — lives in `docs/design/storage.md` under
/// "Schema version history". **Every bump appends an entry there in the same
/// PR**; `tools/ci/check_version_history.py` fails the build otherwise. It is
/// kept there because it is a ledger of decisions already shipped, and it grew
/// on every bump; what constrains this declaration stays below.
///
/// - v34 (issue #1200): adds the Device Sync timestamp triple to the
///   difficulty-level vocabulary, converting level deletion into a tombstone.
///
/// - v26 (issue #899): provenance-based venue dedupe for shared bundles.
///   Adds one brand-new table, `venue_provenance` (one row per imported venue,
///   keyed on the venue id, mirroring `provenance` and `program_provenance`).
///   The importer stamps provenance on every freshly-minted venue so that
///   re-importing the same bundle can recognise the venue by its exact
///   `(source, external_id)` pair even when the postal address block is absent
///   (it is redacted in shared bundles, making the content-fingerprint path
///   produce no key). Purely additive: one new table; no columns are added to
///   existing tables and no data is back-filled (existing imported venues have
///   no `venue_provenance` row and will not provenance-dedupe, but the new path
///   takes effect for every bundle imported after the upgrade). No figure index
///   is touched; no derived rebuild is required.
///
/// Bump [schemaVersion] only when the current value has shipped in a release.
/// While it has not, a schema change joins that version's `MigrationStrategy`
/// step, test, history entry and dump instead of adding a version that would
/// never be released. CONTRIBUTING.md ("Adding to an unreleased version")
/// gives the check and the steps.
///
/// Every bump must (a) bump [schemaVersion], (b) add a
/// `MigrationStrategy` step for the new version, (c) ship a test that
/// opens a fixture DB created at the previous version and asserts the
/// migrated schema/data (see `test/storage/migration_test.dart`), and (d) add a
/// drift schema dump for the new version under `drift_schemas/` (see the README
/// there). CI enforces (c) and (d): a change to this constant fails the build
/// unless the same PR also adds/changes a migration test, a
/// `test/storage/fixtures/` fixture, or a `drift_schemas/` dump — and
/// `test/storage/schema_verification_test.dart` fails outright if a version has
/// no dump.
///
/// (d) is what asserts *shape*: that a database which reached head by migration
/// is structurally identical to one created fresh at head. The tests under (c)
/// assert data semantics and deliberately do not cover that.
///
/// Release rule: **never bump [schemaVersion] in a stable PATCH release** — a
/// schema change is a data-format change and must ride at least a MINOR bump,
/// or a re-soak beta while its minor has no stable (see CONTRIBUTING.md).
@DriftDatabase(
  tables: [
    Dances,
    DifficultyLevels,
    Choreographers,
    DanceAuthors,
    DanceInterpreters,
    DanceFigures,
    Programs,
    ProgramSlots,
    CustomFieldDefs,
    CustomFieldValues,
    Tags,
    DanceTags,
    DanceLinks,
    Provenance,
    PublishedSources,
    DanceSources,
    Settings,
    ProgramProvenance,
    Venues,
    VenueProvenance,
    CollectionImportEvents,
    NormalisationSkips,
    BaselineState,
    BaselineEntries,
    IdAliases,
    PendingDeletions,
    ReviewQueue,
    PublishedRecords,
    RetainedSyncFields,
    PeerManifests,
    UserGlossaryEntries,
    FigureNotes,
    EventRules,
  ],
)
class CompendiumDatabase extends _$CompendiumDatabase {
  /// Opens the database over [executor].
  ///
  /// Pass [closeStreamsSynchronously] `true` in **widget tests**, and only
  /// there. When the last listener of a `.watch()` stream detaches, drift by
  /// default keeps that stream's cache for one event-loop iteration — via a
  /// zero-duration `Timer` — so a `StreamBuilder` that re-subscribes during a
  /// rebuild does not re-run the query. That is the right behaviour in the app.
  ///
  /// `flutter_test` runs inside `fake_async`, which fails any test that ends
  /// with a timer outstanding. So a widget test that unmounts a screen holding
  /// a reactive read (issue #768) fails with "Pending timers" pointing into
  /// `StreamQueryStore.markAsClosed` — a harness artefact, not a leak, and one
  /// that appears in tests which never mention streams themselves because they
  /// merely mount a shell containing a converted screen. Drift exposes this
  /// flag for exactly that case (see `DatabaseConnection`), and the app's test
  /// helpers set it; production keeps the cache.
  CompendiumDatabase(
    QueryExecutor executor, {
    bool closeStreamsSynchronously = false,
  }) : super(
         DatabaseConnection(
           executor,
           closeStreamsSynchronously: closeStreamsSynchronously,
         ),
       );

  /// The v41 additions (#1935): the cited-id lookup indexes. No table or
  /// column changes, so no data is touched and no derived rebuild is needed;
  /// `IF NOT EXISTS` keeps the step idempotent.
  Future<void> _ensureV41Schema() async {
    for (final sql in citedIdLookupIndexSql) {
      await customStatement(sql);
    }
  }

  /// The v42 additions (ADR-006 §12, F2 and F3, and §9.2's interpreter
  /// credits): four columns on `dances` (ECD's proper/improper flag, the
  /// tune's meter and key, and `interpreted_on`) and the `dance_interpreters`
  /// join table with its lookup index. Each column has a default (`false`,
  /// `''`, `''`, `NULL`), so every existing row reads as proper with no meter,
  /// key or interpretation, which is what it held before; the new table starts
  /// empty. No data is rewritten and no derived index reads them, so no
  /// rebuild is needed.
  ///
  /// Also `dances.alternate_titles` and `dances.barnes_reference` (a dance's
  /// other titles and its Barnes book reference), both `''` by default, so
  /// every existing dance has neither. They joined v42 while v42 was
  /// unreleased.
  ///
  /// Also the square dance fields (ADR-007 §8.1): `dances.square_kind`
  /// (`'main'`), `repeat_order` and `new_partner` (`'unstated'`),
  /// `repeat_order_text` and `new_partner_text` (`''`) and `singing`
  /// (`false`), so every existing dance reads as a main part with nothing
  /// stated. They joined v42 while v42 was unreleased. So, after them, did
  /// `dances.free_form`, nullable, so every existing dance follows its kind.
  ///
  /// Also `programs.archived_at` (program archiving, #2218), nullable, so
  /// every existing program stays unarchived. It joined v42 while v42 was
  /// unreleased (CONTRIBUTING.md, "Adding to an unreleased version").
  ///
  /// Also `programs.calendar_event_key` (calendar import, #2352), nullable, so
  /// no existing program is taken for an imported one. It joined v42 while
  /// v42 was unreleased, the same way.
  ///
  /// Also the program times (#2350): `programs.start_minute`, `end_minute`,
  /// `lesson_minute` and `arrival_minute`, all nullable, so every existing
  /// program has none. They joined v42 while v42 was unreleased, after
  /// `calendar_event_key`. So, after them, did the calendar import's change
  /// tracking (#2354): `calendar_event_fingerprint`, `calendar_written_at`
  /// and `calendar_flag`, all nullable.
  ///
  /// Also `program_slots.placeholder_search_id` (#2338), added by
  /// [_ensureV42PlaceholderSearchId].
  ///
  /// The live-schema checks only keep the step idempotent.
  Future<void> _ensureV42Schema(Migrator m) async {
    await _ensureV42PlaceholderSearchId(m);
    final columns = await customSelect(
      "SELECT name FROM pragma_table_info('${dances.actualTableName}')",
    ).get();
    final present = {for (final row in columns) row.read<String>('name')};
    for (final column in <GeneratedColumn<Object>>[
      dances.formationImproper,
      dances.meter,
      dances.musicalKey,
      dances.interpretedOn,
      dances.alternateTitles,
      dances.barnesReference,
      dances.squareKind,
      dances.repeatOrder,
      dances.repeatOrderText,
      dances.newPartner,
      dances.newPartnerText,
      dances.singing,
      dances.freeForm,
    ]) {
      if (!present.contains(column.name)) await m.addColumn(dances, column);
    }
    final interpreters = await customSelect(
      "SELECT name FROM sqlite_master WHERE type = 'table' "
      "AND name = '${danceInterpreters.actualTableName}'",
    ).get();
    if (interpreters.isEmpty) await m.createTable(danceInterpreters);
    await customStatement(danceInterpretersChoreographerIdIndexSql);
    final programColumns = await customSelect(
      "SELECT name FROM pragma_table_info('${programs.actualTableName}')",
    ).get();
    final presentProgramColumns = {
      for (final row in programColumns) row.read<String>('name'),
    };
    // In declaration order, so a migrated database's columns line up with a
    // fresh one's.
    for (final column in <GeneratedColumn<Object>>[
      programs.archivedAt,
      programs.calendarEventKey,
      programs.startMinute,
      programs.endMinute,
      programs.lessonMinute,
      programs.arrivalMinute,
      programs.calendarEventFingerprint,
      programs.calendarWrittenAt,
      programs.calendarFlag,
    ]) {
      if (!presentProgramColumns.contains(column.name)) {
        await m.addColumn(programs, column);
      }
    }
  }

  /// The event rules' part of v42 (#2340), joined while v42 was unreleased:
  /// the `event_rules` table and `programs.event_rule_ids` (default `'[]'`,
  /// so every existing program has no rule applied). Kept in its own helper,
  /// called from the `from < 42` step and from `beforeOpen` for a file
  /// already stamped 42, so it stays self-contained beside the other v42
  /// pieces. The live-schema checks only keep it idempotent.
  ///
  /// `event_rules.nickname` (#2341) joined later still: a file stamped 42
  /// whose table was made without it gains it here, NULL for every rule.
  Future<void> _ensureV42EventRules(Migrator m) async {
    final table = await customSelect(
      "SELECT name FROM sqlite_master WHERE type = 'table' "
      "AND name = '${eventRules.actualTableName}'",
    ).get();
    if (table.isEmpty) {
      await m.createTable(eventRules);
    } else {
      final ruleColumns = await customSelect(
        "SELECT name FROM pragma_table_info('${eventRules.actualTableName}')",
      ).get();
      final presentRuleColumns = {
        for (final row in ruleColumns) row.read<String>('name'),
      };
      if (!presentRuleColumns.contains(eventRules.nickname.name)) {
        await m.addColumn(eventRules, eventRules.nickname);
      }
    }
    final columns = await customSelect(
      "SELECT name FROM pragma_table_info('${programs.actualTableName}')",
    ).get();
    final present = {for (final row in columns) row.read<String>('name')};
    if (!present.contains(programs.eventRuleIds.name)) {
      await m.addColumn(programs, programs.eventRuleIds);
    }
  }

  /// The calendar import's record of which calendar a program came from
  /// (pre-release audit finding E1-01): `programs.calendar_feed_digest`,
  /// nullable, so no existing program is compared with any calendar until an
  /// import records one. It joined v42 while v42 was unreleased, after
  /// `event_rule_ids`, so it is added after [_ensureV42EventRules] wherever
  /// that runs, which keeps a migrated database's column order the same as a
  /// fresh one's. The live-schema check keeps it idempotent.
  Future<void> _ensureV42CalendarFeedDigest(Migrator m) async {
    final columns = await customSelect(
      "SELECT name FROM pragma_table_info('${programs.actualTableName}')",
    ).get();
    final present = {for (final row in columns) row.read<String>('name')};
    if (!present.contains(programs.calendarFeedDigest.name)) {
      await m.addColumn(programs, programs.calendarFeedDigest);
    }
  }

  /// The v42 addition for slot rules (#2338):
  /// `program_slots.placeholder_search_id`, nullable, so every existing slot
  /// is an ordinary slot rather than an unfilled placeholder. It joined v42 while v42 was
  /// unreleased. Its own helper, so the step that adds it reads alone; it runs
  /// wherever [_ensureV42Schema] does, the upgrade from v41 and every open of
  /// a file already at 42. The live-schema check keeps it idempotent.
  Future<void> _ensureV42PlaceholderSearchId(Migrator m) async {
    final columns = await customSelect(
      "SELECT name FROM pragma_table_info('${programSlots.actualTableName}')",
    ).get();
    final present = {for (final row in columns) row.read<String>('name')};
    if (!present.contains(programSlots.placeholderSearchId.name)) {
      await m.addColumn(programSlots, programSlots.placeholderSearchId);
    }
  }

  /// The v43 additions: `dances.tempo` (#2969), a dance's tempo in beats per
  /// minute, and `dances.beats_per_bar` (#2970, joined while v43 was
  /// unreleased), the beats a bar is counted in as its source states it. Both
  /// nullable, so every existing dance states none, which is what it held
  /// before. No data is rewritten and no derived index reads them, so no
  /// rebuild is needed. The live-schema check keeps each column's step
  /// idempotent. A database a build from `main` took to v43 with only `tempo`
  /// is not one this step meets (`from` is 43 there); as CONTRIBUTING.md's
  /// "Adding to an unreleased version" sets as the default, such a file is
  /// recreated rather than repaired on open.
  Future<void> _ensureV43Schema(Migrator m) async {
    final columns = await customSelect(
      "SELECT name FROM pragma_table_info('${dances.actualTableName}')",
    ).get();
    final present = {for (final row in columns) row.read<String>('name')};
    if (!present.contains(dances.tempo.name)) {
      await m.addColumn(dances, dances.tempo);
    }
    if (!present.contains(dances.beatsPerBar.name)) {
      await m.addColumn(dances, dances.beatsPerBar);
    }
  }

  /// The v44 addition: `dances.formation_fields_json` (ADR-009), what an English
  /// formation states beyond its shape. Nullable, and no existing dance states
  /// anything its shape does not, so no data is rewritten. No derived index
  /// reads it, so no rebuild is needed.
  Future<void> _ensureV44Schema(Migrator m) async {
    final columns = await customSelect(
      "SELECT name FROM pragma_table_info('${dances.actualTableName}')",
    ).get();
    if (!columns.any(
      (row) => row.read<String>('name') == dances.formationFieldsJson.name,
    )) {
      await m.addColumn(dances, dances.formationFieldsJson);
    }
  }

  @override
  int get schemaVersion => kCompendiumSchemaVersion;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await _seedDifficultyLevels();
      await customStatement(createDanceFtsSql);
      await customStatement(createDanceSubstringFtsSql);
      for (final sql in searchIndexSql) {
        await customStatement(sql);
      }
      await customStatement(danceLinksDanceIdIndexSql);
      await customStatement(danceLinksTargetTransitiveIndexSql);
      await customStatement(dancesDifficultyLevelIdIndexSql);
      for (final sql in venueLookupIndexSql) {
        await customStatement(sql);
      }
      await customStatement(programSlotsDanceIdIndexSql);
      await _ensureV41Schema();
      await customStatement(danceInterpretersChoreographerIdIndexSql);
    },
    onUpgrade: (m, from, to) async {
      // Belt-and-suspenders downgrade guard. drift is forward-only and has no
      // `onDowngrade`; it invokes `onUpgrade` whenever the stored version
      // differs from the running one — *including* `from > to` (a file written
      // by a newer build). None of the `if (from < N)` steps below would fire,
      // so drift would silently stamp `user_version` DOWN to `to` while leaving
      // newer tables/columns in place, risking corruption. Refuse instead. The
      // app layer normally catches this earlier (see the migration preflight in
      // `app/lib/src/data/migration_guard.dart`); this is the last line of
      // defense for any open path that bypasses it.
      if (from > to) {
        throw StateError(
          'Refusing to migrate the database down: it was created at schema '
          'version $from by a newer build, but this build only understands '
          'version $to.',
        );
      }
      // Schema floor (#828). Versions below [kMinSupportedSchemaVersion] were
      // retired: their `onUpgrade` steps, fixtures and schema dumps are gone, so
      // there is no path from such a file to head. Refuse it explicitly.
      //
      // This check is NOT optional cleanup. Without it a below-floor database
      // would open, run only the surviving steps, and end up structurally wrong
      // with no error at all — silent corruption of a user's collection, which
      // is a far worse outcome than refusing to open the file.
      //
      // As with the downgrade case, the app layer normally catches this
      // earlier: `runMigrationPreflight` (`app/lib/src/data/migration_guard.dart`)
      // throws `DatabaseBelowFloorError`, which `AppBootstrap` renders as a
      // recovery screen with Back-Up-and-Reset / Reset and no Retry (#841).
      // This throw is the backstop for any open path that bypasses it.
      if (from < kMinSupportedSchemaVersion) {
        throw StateError(
          'This database was created at schema version $from by a build from '
          'before the first supported release, and cannot be upgraded: the '
          'migration steps for versions below $kMinSupportedSchemaVersion were '
          'retired. Open it with an older build of Caller\'s Compendium first, '
          'or start from a fresh database.',
        );
      }

      // Every step below runs inside ONE transaction, whose last statement
      // stamps `user_version` itself, so the schema and the version commit or
      // roll back together. drift 2.34.3 does not wrap `onUpgrade` in a
      // transaction of its own and stamps `user_version` only after the whole
      // open hook returns — after `onUpgrade` *and* after `beforeOpen`
      // (`_runMigrations` in `runtime/executor/helpers/engines.dart`;
      // `beforeOpen` in `runtime/api/db_base.dart`). Without this wrap, each
      // step commits as it goes: a throw or a process death after one step
      // leaves that step's DDL committed under the OLD version stamp, and the
      // next open re-enters the step and fails forever (the retired v35
      // `program_slots` rebuild failed this way on `no such column:
      // planned_minutes`). Wrapping
      // the steps alone narrows that window but does not close it: a process
      // death after this transaction commits and before drift's own stamp —
      // which still has the whole of `beforeOpen` to run first — would leave
      // the same stale-version symptom. Stamping `user_version` as this
      // transaction's own last statement closes that window too: SQLite keeps
      // `user_version` in the database header and writes it through the
      // pager, so the pragma commits or rolls back with the DDL above it.
      // drift's own stamp afterwards then just rewrites the same value.
      //
      // Two consequences to know about:
      //
      //   * drift's table-rebuild helper (Migrator.alterTable; no surviving
      //     step uses it, a future one may) opens its own `transaction()`.
      //     Nested inside this one it becomes a savepoint, released into —
      //     and rolled back with — the enclosing transaction.
      //   * That helper toggles `PRAGMA foreign_keys` OFF and back ON around
      //     its rebuild if it finds it ON, and SQLite makes that pragma a
      //     no-op inside a transaction. That does not matter here: foreign
      //     keys are OFF for the whole of `onUpgrade` — SQLite's default, and
      //     `beforeOpen` below is what turns them ON, after this returns — so
      //     the helper reads OFF and never issues the toggle.
      //
      // The two refusal guards above stay outside the transaction: they
      // throw before any DDL, so there is nothing for them to roll back.
      //
      // `test/storage/migration_atomicity_test.dart` covers both windows: one
      // test injects a throw inside the v42 step, after the whole v41 step has
      // run, and asserts the stamp and the DDL are unchanged; another lets
      // this transaction commit and then throws from `beforeOpen`, asserting
      // `user_version` already reads the new value even though drift's own
      // stamp never ran.
      await transaction(() async {
        if (from < 41) await _ensureV41Schema();
        if (from < 42) {
          await _ensureV42Schema(m);
          await _ensureV42EventRules(m);
          await _ensureV42CalendarFeedDigest(m);
        }
        if (from < 43) await _ensureV43Schema(m);
        if (from < 44) await _ensureV44Schema(m);

        // Last statement in the transaction: see the comment above its
        // opening for why this closes the remaining crash window. `to` is
        // drift's own destination version, never user input.
        await customStatement('PRAGMA user_version = $to');
      });
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
      if (details.wasCreated) return;
      // v42 filled in pieces while unreleased: a test build stamped it
      // before later pieces joined it (alternate titles, the square dance
      // fields, the program calendar and time columns, a slot's placeholder
      // search, the event rules, the program's calendar digest), and no
      // `onUpgrade` step runs for a file already at 42, so reading a dance
      // then failed on a NULL from a missing column. Idempotent; run it on every open.
      if (details.versionNow >= 42) {
        final migrator = createMigrator();
        await _ensureV42Schema(migrator);
        await _ensureV42EventRules(migrator);
        await _ensureV42CalendarFeedDigest(migrator);
      }
      // Defensive: guards a hand-rolled DB (e.g. restored from an external
      // backup) that lacks either raw FTS5 table. Creating a missing index
      // alone would silently return incomplete results, so schedule a durable
      // rebuild.
      //
      // This runs on a migrating open too. drift calls `onUpgrade` before this
      // callback, so the schema is already at head here. (A former
      // early return for `versionBefore != head` deferred the repair to the
      // *next* launch, after the post-open sweeps had already failed once.)
      // `test/storage/fts_repair_on_migrating_open_test.dart` covers this.
      final tables = await customSelect(
        "SELECT name FROM sqlite_master WHERE type='table' "
        "AND name IN ('dance_fts', 'dance_substring_fts')",
      ).get();
      final present = {for (final row in tables) row.read<String>('name')};
      var repaired = false;
      if (!present.contains('dance_fts')) {
        await customStatement(createDanceFtsSql);
        repaired = true;
      }
      if (!present.contains('dance_substring_fts')) {
        await customStatement(createDanceSubstringFtsSql);
        repaired = true;
      }
      if (repaired) {
        await customStatement(
          'INSERT OR REPLACE INTO settings (key, value_json) VALUES (?, ?)',
          [derivedRebuildRequiredKey, 'true'],
        );
      }
    },
  );

  /// Seeds the shipped vocabulary. `OR IGNORE` is retained from the retired
  /// v34 step, which ran over a table that could already hold some of these
  /// rows; on a fresh `onCreate` nothing is there to ignore.
  Future<void> _seedDifficultyLevels() async {
    final now = DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000;
    for (final level in DifficultyLevel.shipped) {
      await customStatement(
        'INSERT OR IGNORE INTO difficulty_levels '
        '(id, label, position, updated_at, existence_at) '
        'VALUES (?, ?, ?, ?, ?)',
        [level.id, level.label, level.position, now, now],
      );
    }
  }

  /// Runs SQLite's `PRAGMA quick_check`, returning `true` when the database
  /// reports `ok`. The app runs it once per launch, after the first frame
  /// (`_CompendiumAppState._runDeferredIntegrityProbe` in `app/lib/main.dart`),
  /// per `docs/design/storage.md` ("Durability"); a failure is surfaced to the
  /// user as a non-fatal corruption warning.
  Future<bool> quickCheck() async {
    final rows = await customSelect('PRAGMA quick_check').get();
    return rows.length == 1 && rows.first.data.values.first == 'ok';
  }
}
