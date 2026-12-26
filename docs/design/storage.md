# Design: Local storage

*Roadmap item 1.12 · v0.1 (2026-07-10). SQLite via drift (ADR-001); schema
lives in the core package; all access through repositories.*

## Approach

- One SQLite database file per profile (`compendium.sqlite`), in a per-app
  data directory that is never a user-visible, cloud-synced folder
  (`resolveDatabaseFile`): `%LOCALAPPDATA%\org.callerscompendium\Caller's
  Compendium` on Windows (Local, not Roaming: roaming profiles copy Roaming, a
  poor home for a live WAL database; `path_provider` exposes LocalAppData only
  as the application *cache* directory, which is what the resolver asks for),
  the application support directory (`$XDG_DATA_HOME/<app id>`) on Linux, and the
  app's own documents directory on Android, iOS and macOS (sandboxed or
  app-private). On Windows the `<CompanyName>` folder comes from the
  `Runner.rc` version resource, pinned to `org.callerscompendium` by
  `tools/ci/check_windows_company_name.py`: changing it moves every Windows data
  folder. Earlier builds used `Documents` on Windows and Linux, which
  OneDrive's folder backup syncs and which on Linux is `$HOME` itself when
  `XDG_DOCUMENTS_DIR` is unset. The first launch after updating moves the
  database, its `-wal`/`-shm` sidecars and the pre-migration snapshots out of
  Documents (and out of the Roaming fallback directory an earlier build could
  use on Windows) inside the migration preflight, before anything opens the file
  (`relocateLegacyDatabase`): copy, fsync, verify size, rename into place, then
  delete the source; it never overwrites a destination, and if a database exists
  at both the old and new location, or the move fails, nothing is deleted and
  startup stops on a non-retryable screen (`DatabaseRelocationBlocked`) that
  lists each conflicting copy's location, size and last change (never a path).
  The whole move runs under an exclusive advisory lock on `.relocation.lock` in the
  database directory (the single-instance guard's `AdvisoryFileLock`, plus an
  in-process queue), and its preconditions are checked only once that lock is
  held, so a second process that waited finds nothing left to move. It refuses
  to move a database another connection has open, and keeps every other
  connection out until the old file is deleted: the checking connection stays
  open from the check to the delete with `locking_mode = EXCLUSIVE` and
  `BEGIN EXCLUSIVE`, after taking a WAL database out of WAL mode (which SQLite
  refuses while any other connection, even an idle one, has the file). The
  main file is copied through a handle kept open until after that connection
  closes, because closing any other descriptor would release POSIX record
  locks. Limits: a pre-WAL rollback-journal file gives no signal for an idle
  connection; on Windows the lock is released just before the delete (an open
  file cannot be deleted there, so an opener in that gap makes the delete fail
  and the move roll back), and a database over 1 GiB cannot be copied while
  locked (the move fails, nothing deleted). The Windows behaviour is reasoned
  from SQLite's and Dart's sources; CI does not run tests on Windows.
  A rollback never removes the new copy unless the old database file is still
  there. While no database exists at the new location, a Documents path that does not
  exist (a redirected folder on a disconnected share or drive letter), or a
  Documents folder Windows cannot resolve, also stops startup
  (`legacyUnreachable`) instead of reading as "no library". Only a missing path
  is detected: an unmounted volume that leaves an empty mount-point folder
  behind reads as an empty Documents. After a move, a breadcrumb *folder*
  named `compendium.sqlite` (holding a `README.txt` that names the new
  location) is at the old path: it is made inside the delete step, right after
  the main file is deleted (on Windows, after the lock was released for that
  delete), so a move
  that cannot make it rolls back (only a crash in the instant between the
  delete and the breadcrumb leaves the path free, unrepaired), and it is added
  best-effort at each other old path whose folder exists. Every
  earlier build (v0.1.0 to v0.5.4, all on drift_flutter 0.3.1) skips its
  preflight because `File.exists()` is false for a folder, then fails to open
  the path (SQLite cannot open a folder) and shows its startup error screen
  instead of creating an empty library; the relocation ignores it for the same
  reason. Pre-migration snapshots go in `db_backups/` beside
  the file. User-triggered backup/restore = timestamped JSON export/import (6.6), not
  file copying.
- **Hybrid figure storage** (fixing ContraDB's unqueryable JSON blob):
  1. `dances.figures_json` — authoritative ordered figure list (named params,
     schemaVersion) for lossless load/save.
  2. `dance_figures` — derived, rebuilt on every dance write: one row per
     figure for indexed structural search. A heading, a comment or a diagram
     (ADR-014) has none, and only its words are indexed, in the full-text
     tables ([search.md](search.md#headings-comments-and-diagrams-have-no-row-adr-014-7)).
  3. `dance_fts` — FTS5 virtual table over canonical text for full-text search.
  Derived tables are rebuildable from `figures_json` at any time (integrity
  check + repair on migration). One more input since #1023: a use of a figure
  of your own is indexed as it renders, from its live definition in
  `user_glossary_entries`, and its reference stays in `params_json` only while
  the use is attached and its figure is live. A local write of such a
  definition rebuilds the derived rows of the live dances using it (found by
  their `figures_json`) without rewriting the dances themselves; a dance in
  the Trash is rebuilt when restored, and a sync apply batch that applies a
  glossary entry rebuilds the rows of every dance using it, in the Trash too,
  from the live figures (#1920). Deleting a figure freezes each use
  in a live dance as plain text; a dance in the Trash keeps the line its use
  last stored. After the delete, the app also freezes the uses in the default
  figure lists in the settings, rendering them as the dances are
  (`freezeUserFigureUsesIn`), and drops the figure's dialect entries and
  matrix column (plan C9). These are settings values, not dances, so the
  delete's caller writes them, outside the delete's transaction and best
  effort: a failure is logged, and the figure stays deleted.
  Switching a figure to the shipped figure of its name (maintainer decision 5,
  for a name a later version ships) is the delete's twin:
  `switchUserFigureToBuiltIn` rewrites each attached use in a live dance as a
  figure of the shipped move or alias, through a mapping of every parameter
  and choice value (`switchUserFigureUsesIn`), and retires the figure, in one
  transaction. Each switched use states its beats, so a dance's sections
  don't move. A use it can't map (detached, or holding a value no longer the
  figure's) is frozen as plain text instead, and the Trash is left as it is.
  As for a delete, the uses in the settings, the dialect entries and the
  matrix column are its caller's to rewrite or drop, outside the transaction.

## Tables (abridged)

A sketch, not the schema: the authoritative column list is `tables.dart`, and
the FTS and index DDL is `database.dart`.

```sql
dances(id PK, title, form, formation_shape, formation_detail,
       formation_improper, formation_fields_json NULL, progression,
       phrase_structure, figures_json, hook,
       calling_notes, meter, musical_key, alternate_titles,
       barnes_reference, tempo NULL, beats_per_bar NULL, square_kind,
       repeat_order,
       repeat_order_text,
       new_partner, new_partner_text, singing, free_form NULL,
       interpreted_on NULL, status, level_id NULL,
       tunes_json,
       created_at, updated_at, deleted_at, existence_at)
difficulty_levels(id PK, label UNIQUE, position,
                  updated_at, deleted_at, existence_at)
choreographers(id PK, name UNIQUE, website, notes,
               updated_at, deleted_at, existence_at)
dance_authors(dance_id, choreographer_id, position,
             PK(dance_id, choreographer_id),
             UNIQUE(dance_id, position))       -- no ambiguous ordering
dance_interpreters(dance_id, choreographer_id, position,
                   PK(dance_id, choreographer_id),
                   UNIQUE(dance_id, position)) -- same shape, ADR-006 §9.2

dance_figures(dance_id, idx, group_idx, move, beats, progression,
              params_json, canonical_text, section,
              PK(dance_id, idx))              -- derived
CREATE INDEX dance_figures_move_section ON dance_figures(move, section);

CREATE VIRTUAL TABLE dance_fts USING fts5(     -- derived; canonical text only
  dance_id UNINDEXED, title, authors, hook, notes, figures_text,
  custom_values, sources,
  tokenize = 'unicode61 remove_diacritics 1', prefix = '1 2');
-- `dance_id` is UNINDEXED, so deleting a dance's row is a scan of the whole table.
-- Writing an *existing* dance therefore replaces its rows (delete, then insert);
-- writing a *new* one only inserts — a dance with no `dances` row has none to
-- delete, since a hard delete removes its derived rows with it — and a bulk
-- rebuild clears the table once instead of deleting per dance. Deleting per new
-- dance made an N-dance import O(N²) (1,000 → 8,000 dances: 0.57 → 1.66 ms per
-- dance).
-- The one exception is the batch edits of level, status, rating and tunes
-- (`DanceRepository._updateMany`, `rebuildDerived: false`): none of them is an
-- input to a derived row, so they leave the rows as they are. A custom-field
-- batch edit changes `custom_values` and does rebuild.

programs(id PK, title, event_date, venue, venue_id NULL, notes, status,
         start_minute NULL, end_minute NULL, lesson_minute NULL,
         arrival_minute NULL, archived_at NULL, calendar_event_key NULL,
         calendar_event_fingerprint NULL, calendar_flag NULL,
         calendar_written_at NULL, event_rule_ids,
         created_at, updated_at, deleted_at,
         existence_at)                         -- venue_id → venues.id (v14)
program_slots(id PK, program_id FK, position, dance_id NULL, text,
              is_alt, performed_at, placeholder_search_id NULL)

event_rules(id PK, saved_search_id, quantifier, count, scope, nickname NULL,
            position, updated_at, deleted_at, existence_at)  -- (v42, #2340)

venues(id PK, name, address1, address2, city, state_prov, country,
       postal_code, plus4, website, sponsor, event_name, time,
       generic_schedule, price, notes,
       contact1_name, contact1_phone, contact1_email,
       contact2_name, contact2_phone, contact2_email,
       updated_at, deleted_at, existence_at)           -- reusable venue (v14)

custom_field_defs(id PK, key UNIQUE, label, type, choices_json,
                  show_in_list, searchable,
                  updated_at, deleted_at, existence_at)
custom_field_values(dance_id, field_id, value_text, value_num,
                    PK(dance_id, field_id))
tags(id PK, name UNIQUE, color, updated_at, deleted_at, existence_at)
dance_tags(dance_id, tag_id, PK(...))
dance_links(id PK, dance_id, kind, url, target_dance_id, label)
provenance(dance_id PK, source, external_id, imported_at, permission,
           license, source_version)
settings(key PK, value_json,
         updated_at, deleted_at, existence_at)  -- dialects, prefs, source URLs

-- published_sources also carries (updated_at, deleted_at, existence_at); see
-- "The delete model" below for what the three mean and why they are separate.
```

Two pieces of this sketch were built and later removed, both at schema v21:

- `provenance.raw_payload` (and its `program_provenance` twin) stored the
  verbatim imported source record. Nothing ever read it, and for an HTML import
  it held the whole source page, so it was dropped (#781). Re-import dedupes on
  `(source, external_id)` and re-fetches from the source, which needs no stored
  copy.
- A `snapshots(source PK, snapshot_date, manifest_json, imported_at)` table
  recorded the last-imported hosted-archive snapshot so the app could offer
  "update available" prompts. That feature was cut in favour of direct in-app
  import (items 6.2/6.3 in [ROADMAP-archive.md](../ROADMAP-archive.md); see
  `callersbox-snapshot.md`, marked superseded), and
  nothing ever wrote a row, so the table was dropped (#782).

## Search execution

Filter expressions (ContraDB-style composable tree — and/or/no/then/figure/
formation/…, see [search.md](search.md)) compile to SQL:
- structural leaves → `id IN (SELECT dance_id FROM dance_figures WHERE move = ?
  AND json_extract(params_json, '$.who') = ?)` (JSON1 on derived rows),
- text leaves → `MATCH` on `dance_fts` or `dance_substring_fts`, by the length
  of each word,
- `then` (sequence) → self-join within a dance, correlated on
  `dance_figures.group_idx` (not `idx`; #748).
No full-table in-memory scans (ContraDB pitfall #2). Target: <50 ms over
20k dances (TCB-scale) on tablet hardware — benchmarked in CI.

## Migrations

- drift schema versions with stepwise migrations; every migration ships with
  a test that instantiates the previous version from its generated schema
  snapshot (`GeneratedHelper`) and seeds the rows it asserts on.
- The **floor version also keeps a real binary fixture**:
  `test/storage/fixtures/v40.sqlite`, written by the `v0.8.0-beta` release with
  representative rows. A schema snapshot carries structure only, so it cannot
  show that `onUpgrade` preserved data; `real_release_fixture_test.dart`
  opens the fixture, migrates it to head and reads the rows, FTS content,
  links, provenance, program and settings back. A second real fixture,
  `v41.sqlite` from `v0.10.0-beta`, holds the data only v0.9 and v0.10 could
  write. See "Floor fixtures" below.
- A **schema floor** (`kMinSupportedSchemaVersion`): versions below it are
  retired — their migration steps, fixtures and `drift_schemas/generated/`
  dumps are
  deleted — and a database stamped below the floor is refused rather than
  partially migrated. See "Retiring a schema version" below.
- A stored figure's `schemaVersion` drives no migration. It has stayed 1, new
  keys being additive; a change to stored figures ships as a one-time
  `ensureMigrated` pass (below), and sync refuses a peer's figure stating a
  newer version (`unsupportedFigurePath`).
- Derived tables rebuilt after any migration touching figures.
- A change to how a derived index is *written*, with no schema change, is
  repaired by a one-time `ensureMigrated` pass keyed by a device-scoped
  `__*_done` settings marker instead of a schema bump, written after the pass
  succeeds so an interrupted one retries. The pass reindexes only the dances the
  rule changes. Two exist for `dance_fts.custom_values`:
  `__custom_field_index_repair_done__` (Searchable off and yes/no fields left
  out of the index, 2026-10-29) and `__custom_number_index_repair_done__`
  (2026-11-05: a whole-number custom value indexes as "3", not "3.0"; the pass
  reindexes the dances holding a value for an indexed number field). Neither
  travels in a backup or syncs: each says a pass ran over *this* database.

## Retiring a schema version

`kMinSupportedSchemaVersion`, declared in
[`database.dart`](../../packages/compendium_core/lib/src/storage/database.dart),
is the oldest on-disk version this build can still upgrade. It
is the schema version of the oldest *supported release*, not the oldest version
whose code happens to still exist.

Retiring versions below a new floor means deleting, together:

- the `if (from < N)` steps that can no longer fire (note the off-by-one:
  retiring versions up to and including vX kills steps through `if (from < X+1)`,
  because that step only ever applies to a vX-or-below database),
- the fixtures under `test/storage/fixtures/` and their generators under
  `tool/fixture_generators/` for the retired versions (the **new floor keeps
  its own**: see the next list),
- the dumps under `drift_schemas/generated/` and their generated classes, and
- the corresponding `migration_test.dart` groups.

And adding, together, a fixture for the new floor:

- **capture `test/storage/fixtures/v<new floor>.sqlite` from the new floor
  release's tag** with a generator written against that release's API (the
  recipe, including making the package resolve standalone at the tag, is in
  each generator's header), record its sha256 under "Floor fixtures" below,
  and give `_floorMigratesAndKeepsItsData` in `real_release_fixture_test.dart`
  the assertions for its rows. **At a floor of 41 this is already done:**
  `v41.sqlite` and its assertions become the floor's; do not re-capture it with
  the v40 generator, which would drop its v0.9 and v0.10 data. The
  existence test in `real_release_fixture_test.dart` derives the file name from
  `kMinSupportedSchemaVersion`, so a floor raise without the new fixture is a
  red test, not a silent loss of coverage.

And noting that the release which carries the raise must decide whether to
announce the end of life for versions below the new floor: an entry in
`tools/release/retirements.json`, committed before the tag
([releasing.md](../dev/releasing.md), "Announcing an end of life for older
builds"). No CI check ties a floor raise to an entry, so the release checklist
asks.

**The floor check is not bookkeeping.** Deleting those steps without it would
let a below-floor database open, run only the surviving steps and be stamped at
head while missing everything the deleted steps would have added — silently
corrupt, and permanently mislabelled, since no later migration would ever fire
for it. `onUpgrade` therefore refuses such a file outright, and
`test/storage/schema_floor_test.dart` covers both halves: below-floor is
refused and left untouched, at-floor still migrates to head.

Raising the floor is **user-visible** — databases below it stop opening — so it
needs an app entry in a `changelog.d/` fragment, naming the release whose schema
version is being adopted. `tools/ci/check_schema_migration.py` fails any
PR that reintroduces a per-version artefact below the floor, and any that
changes a released version's dump (other than to semantically equal JSON) or
schema class, unless the change makes it exactly what a release shipped for
that version and no release shipped the form it replaces (realigning `main`
with a line's re-soak:
[`drift_schemas/README.md`](../../packages/compendium_core/drift_schemas/README.md)).

### Floor fixtures

A drift schema snapshot has the tables but no rows, so the tests built on
`GeneratedHelper` seed only what they assert on and cannot detect a migration
that destroys, truncates or reinterprets existing data (an
`UPDATE dances SET figures_json = '[]'` at the top of `onUpgrade` leaves every
one of them green). The fixtures below are databases written by the real
release code. The floor fixture holds four dances (a fully populated one with
figures including a `meanwhile`, tags, an author, tunes, links, a source citation, a custom field
and provenance; a plain one; a soft-deleted one; a diacritic-titled one), a
program with three slots, a venue, choreographers, and the settings markers that
release's startup wrote. The `v41.sqlite` fixture, from `v0.10.0-beta`, holds
what no v0.8 database can: a contra dance with one figure of each kind contra
taxonomy v38 and v39 added (long lines, now an alias, and forward and back; a
figure 8 and a poussette with an `other` fraction and its `amount`; a double
figure 8; hey for three, starburst and trade the wave; the third and fourth
couples' dancers, third corners and opposites; a circle with its distance
unstated; a titled meanwhile around a titled sequence), pass by and pass
through stored as the two moves they were before taxonomy v40 made them one;
an English dance and a square dance; a performed program with pay, a dialect,
hidden alternates and a performed slot; a venue; a glossary compound whose
template holds a pass by and a figure 8 amount; and a figure note. They are not
shipped user databases: they are what that release produces for this seed,
which is the same code path a real collection went through.

`real_release_fixture_test.dart` copies each one to a temporary directory, opens
it with the current `CompendiumDatabase`, runs `ensureMigrated`, and asserts
`user_version` reached head, `foreign_key_check` and `integrity_check` are
clean, and that every value the generator seeds to something other than a
default reads back unchanged in the tables a user sees content from: the dances
(titles, hooks, calling notes, walkthrough, rating, tunes, timestamps, figures
with their moves and params, tags, authors, custom-field values, links with
kind, url, label and target, citations, provenance), the tags and their colours,
authors, the venue, the published source, the custom-field definition, the
program (date, venue, level, caller, band, notes, timestamps, and slots with
ids, positions, minutes and guest caller), the `ui.*` settings and the default
difficulty levels. Columns left at their defaults are not read, nor are the
bookkeeping timestamps of the tag, author, venue, source, custom-field,
difficulty-level and settings rows. FTS search is only checked to *work*
(including diacritic folding). Values the open legitimately rebuilds are not
compared: the FTS tables, `dance_figures` (including `canonical_text`) and the
`__*_done` repair markers, which a migration that deleted them would be
indistinguishable from, because startup re-creates them.

| Fixture | Written by | Schema | sha256 |
| --- | --- | --- | --- |
| `v40.sqlite` (the floor) | `v0.8.0-beta` (`e233ce40`) | 40 | `81f02295404f90d170533af19e99e8a92f0a26ea00259e5422f9d291a1017856` |
| `v41.sqlite` | `v0.10.0-beta` (`311eca4e`) | 41 | `973be8f802e8864aa23ddd2485d980aa5ca9485436d699114c9d442db7958519` |

The floor fixture's name is derived from the constant, so raising the floor
without a new fixture fails the existence test, and a test fails if any
`v*.sqlite` below the floor is left in the fixtures directory. `v41.sqlite` is
opened by name; at a floor of 41 it is the floor fixture, and raising the floor
past v41 retires it with its generator and the other below-floor artefacts. (Until the
floor reached v39 a second fixture, `v38.sqlite` from `v0.6.0-beta`, covered
the release the below-floor bridge then sent v20–v34 collections through. It
was retired with the versions below v39. The v39 fixture, from `v0.7.0-beta`,
was retired when the floor reached v40.)

Every release from `v0.9.0-beta` to `v0.10.0-beta` writes schema v41
(`kCompendiumSchemaVersion` at each tag). For the *schema steps* a fixture from
any of them adds little:
the floor fixture already runs every step from v40, including `from < 41`. It
is there for the *data*. The floor fixture's dances use only swing, balance,
circle, robins chain and one meanwhile, so nothing else showed that what v0.9
and v0.10 could write — the figures and params of contra taxonomy v38 and v39,
pass by and pass through before taxonomy v40 merged them, English and square
dances, program pay — still reads with today's taxonomy and migrations. Its
test reads every seeded figure back as stored, checks the ones whose meaning a
later taxonomy changed (pass by, pass through, long lines, the new params) as
today's taxonomy resolves them, and decodes the glossary compound with today's
taxonomy.

Neither guard stops someone deleting the test itself or editing both the
constant and the expectations in the same PR: review still has to notice that.

Regenerate by running the fixture's generator from a checkout of its release
tag (recipe in each header): `tool/fixture_generators/generate_release_fixture.dart`
for `v40.sqlite` at `v0.8.0-beta`, and
`tool/fixture_generators/generate_v41_fixture.dart` for `v41.sqlite` at
`v0.10.0-beta`. They are separate files because each is written against its own
release's API, which the other's does not compile against. The output is
byte-reproducible on the same sqlite3 build, so the digests above can be
re-derived.

## Schema version history

`CompendiumDatabase.schemaVersion` (in
[`database.dart`](../../packages/compendium_core/lib/src/storage/database.dart))
is the on-disk schema version, and this is its per-version log. It lives here
rather than on the class because it is a ledger of decisions already shipped:
it constrains nothing on the declaration, and it grows on every bump, so every
reader of that file paid for the whole history. What *does* constrain the
declaration — the four things a bump must ship, and the rule that a bump never
rides a stable PATCH release — stays there, next to the constant it governs.

**Every bump appends an entry here, in the same PR.**
`tools/ci/check_version_history.py` fails a PR that moves the constant without
adding the matching entry. A change added to a version that has not shipped yet
(see CONTRIBUTING.md, "Adding to an unreleased version") amends that version's
entry instead. The gate cannot see that case, because the constant does not
move.

### Retired (v1–v39): history only

**v1–v39 are RETIRED** (#837, then floor raises since: to v39 once every
release before `v0.7.0-beta` was retired, maintainer, 2026-11-12, and to v40
when v0.7.0 was retired, maintainer, 2026-11-25): they predate `v0.8.0-beta`,
the oldest supported release, so their migration steps, fixtures and schema
dumps have been deleted and [kMinSupportedSchemaVersion] refuses a database
stamped below v40. Their entries are kept below as history — they explain why later
columns exist and are still referenced by the steps that survive — but there
is no longer any code path that migrates from them.

- v1 (2026-07-10): initial schema — see ["Tables (abridged)"](#tables-abridged)
  above.
- v2 (2026-07-11): section-aware search (`docs/design/search.md`). Adds the
  nullable `dance_figures.section` column plus the `dance_figures_move_
  section` index (the `Then` self-join's `(dance_id, idx)` access is
  already served by the composite primary key's implicit index).
  `onUpgrade` performs the DDL and durably records
  [derivedRebuildRequiredKey]; the derived `section` values are back-filled
  by a post-open integrity pass ([DanceRepository.rebuildAllDerived]) that
  [CompendiumRepositories.ensureMigrated] runs when the marker is set — the
  rebuild needs the taxonomy/renderer, which `MigrationStrategy` can't
  reach.
- v3 (2026-07-13): CC-parity program event metadata (`docs/design/
  domain-model.md` "CC parity backfill"). Adds nullable `programs.band`,
  `programs.caller`, `programs.dancer_level`, `program_slots.guest_caller`,
  and `program_slots.planned_minutes`. All nullable with no back-fill
  (existing rows get NULL); programs/slots do not feed the derived
  `dance_figures`/`dance_fts` indexes, so no derived rebuild is required.
- v4 (2026-07-13): CC-parity dance difficulty (`docs/design/domain-model.md`
  "CC parity backfill", ROADMAP-archive 4b.1). Adds the nullable
  `dances.level` (ordered [DanceLevel], persisted by name) and
  `dances.mixed_level` (bool, defaults `false`) columns. Existing rows get
  `level` NULL / `mixed_level` false. `level`/`mixed_level` are dance-scalar
  metadata, not figure text, so they do not feed the derived
  `dance_figures`/`dance_fts` indexes and no derived rebuild is required.
- v5 (2026-07-13): CC-parity composed/revised dates (`docs/design/
  domain-model.md` "CC parity backfill", ROADMAP-archive 4b.2). Adds the nullable
  `dances.composed_on` and `dances.revised_on` columns, each holding a
  canonical partial-precision [PartialDate] string (`YYYY`/`YYYY-MM`/
  `YYYY-MM-DD`). Existing rows get NULL. These are author/bibliographic
  scalar metadata (distinct from the record stamps `created_at`/
  `updated_at`), not figure text, so they do not feed the derived
  `dance_figures`/`dance_fts` indexes and no derived rebuild is required.
- v6 (2026-07-13): CC-parity dance rating (`docs/design/domain-model.md`
  "CC parity backfill", ROADMAP-archive 4b.3). Adds the nullable `dances.rating`
  column (an `int` star rating validated to `1..5` at the [Dance] boundary;
  `null` = unrated). Existing rows get NULL. `rating` is dance-scalar
  curation metadata, not figure text, so it does not feed the derived
  `dance_figures`/`dance_fts` indexes and no derived rebuild is required.
- v7 (2026-07-14): CC-parity author contact (`docs/design/domain-model.md`
  "CC parity backfill", ROADMAP-archive 4b.4). Adds the nullable
  `choreographers.email` and `choreographers.location` columns plus
  `choreographers.deceased` (bool, defaults `false`). Existing rows get
  email/location NULL and deceased false. Choreographer contact is
  scalar author metadata (not figure text) and choreographers do not feed
  the derived `dance_figures`/`dance_fts` indexes, so no derived rebuild is
  required. (`email`/`location` are private — never emitted in shareable
  exports; see [Choreographer].)
- v8 (2026-07-14): first-class published-source citations
  (`docs/design/domain-model.md` "CC parity backfill", ROADMAP-archive 4b.5).
  Adds two brand-new tables: `published_sources` (a reusable bibliographic
  entity — id/title plus nullable author/year/url/notes) and the ordered
  `dance_sources` join (danceId/sourceId FKs cascade, freeform nullable
  page/number, position). No columns are added to existing tables and no
  data is back-filled (fresh tables start empty). These new tables do NOT
  feed the derived `dance_fts`/`dance_figures` indexes (searchability is
  ROADMAP-archive 4b.5b), so NO derived rebuild is required by this migration.
- v9 (2026-07-14): published-source citations become SEARCHABLE (ROADMAP-archive
  4b.5b). Adds a `sources` column to the `dance_fts` FTS5 virtual table
  holding the searchable text (title + author) of each cited
  [PublishedSources] row. Because an FTS5 table's column set is fixed at
  creation, the migration DROPs and recreates `dance_fts` with the new
  shape; the FTS rows cannot be repopulated in the migration (that needs the
  taxonomy/renderer to re-derive figure text and the repository to join the
  citation → published-source text), so — exactly like the v2
  `dance_figures.section` back-fill — `onUpgrade` durably records
  [derivedRebuildRequiredKey] and [CompendiumRepositories.ensureMigrated]
  performs the full derived rebuild ([DanceRepository.rebuildAllDerived]),
  which repopulates every `dance_fts` row (including the new `sources`
  column) and clears the marker. No table columns are added elsewhere.
- v10 (2026-07-15): program import provenance. Adds one brand-new table
  (`program_provenance`); no columns added to existing tables and no
  back-fill. It does NOT feed the derived `dance_fts`/`dance_figures`
  indexes, so no derived rebuild is required.
- v11 (2026-07-15): CC-parity "hide alternates in set list". Adds a single
  additive boolean column `hide_alternates` on `programs` (defaults false).
  Programs don't feed the derived indexes, so no derived rebuild is required.
- v12 (2026-07-19): issue #290 ocean-wave cleanup — the sanctioned
  canonical-changing migration. The `form_an_ocean_wave` MoveDef was removed
  from the taxonomy, so `onUpgrade` REWRITES every stored figure with
  `move == 'form_an_ocean_wave'` in each `dances.figures_json` blob to
  `pass_the_ocean` (when `passThru` is true — its default) or
  `form_a_short_wave` (when false), dropping `passThru` and carrying the rest.
  This changes those figures' `canonicalText`/FTS, so — like the v2/v9 steps
  — `onUpgrade` durably records [derivedRebuildRequiredKey] and
  [CompendiumRepositories.ensureMigrated] runs the full
  [DanceRepository.rebuildAllDerived] (which regenerates `dance_figures` +
  `dance_fts` from the rewritten `figures_json` through the renderer) and
  clears the marker. The rewrite is parse-never-throw and lossless: any row
  or figure that can't be cleanly remapped is left byte-identical so it falls
  through to the non-destructive unknown-move path (issue #358) at read time,
  never dropped or corrupted.
- v13 (2026-07-22): performance-only index. Adds
  `dance_links_dance_id` (`dance_links(dance_id)`) so the batched link
  hydration in [DanceRepository.listAll] (and the single-id lookup behind
  `getById`) seeks by index instead of full-scanning `dance_links` on every
  `dance_id IN (…)` chunk. Pure DDL: no columns/tables added, no data
  rewritten, and the derived `dance_fts`/`dance_figures` indexes are
  untouched, so no derived rebuild is required.
- v14 (2026-07-22): first-class venue entity. Adds one brand-new table,
  `venues` (a reusable venue — id/name plus 20 nullable address/contact/
  schedule columns, faithful to CC's `Venue` table), and a single nullable
  `programs.venue_id` soft reference to it. Purely additive: `createTable` +
  `addColumn`, no data back-fill (fresh table starts empty; existing
  programs get `venue_id` NULL and keep their free-text `venue` label). The
  free-text `programs.venue` label and the `venue_id` entity link coexist
  non-destructively. `venue_id` is a deliberately un-constrained soft
  reference (no FK) — referential integrity is enforced at the app layer by
  `VenueRepository.delete`'s guard — so this migration adds NO FK and no
  rebuild marker. It DOES add one plain lookup index, `programs_venue_id`
  (see [venueLookupIndexSql]), so that guard's reference-count query stays
  cheap instead of full-scanning `programs`. Venues do NOT feed the derived
  `dance_fts`/`dance_figures` indexes, so NO derived rebuild is required.
- v15 (2026-07-28): dedicated per-dance walkthrough (issue #370). Adds a
  single additive `dances.walkthrough` text column (defaults to `''`) — a
  free-form step-by-step walkthrough, distinct from the short
  `calling_notes`. Purely additive `addColumn`; existing rows get `''` and
  stay valid. It is dance-scalar *content* (not figure text), so it does NOT
  feed the derived `dance_fts`/`dance_figures` indexes and NO derived rebuild
  is required.
- v16 (2026-07-30): performance-only index (issue #627). Adds
  `program_slots_dance_id` (`program_slots(dance_id)`) so the per-dance
  calling-history/stats lookups (`lastCalledByDance`, `countByDance`,
  `callingHistoryForDance`, `halfCallingStatsForDance`,
  `_sortByLastCalled`, `_cleanupDanglingReferences`) seek by index instead
  of full-scanning `program_slots`. Mirrors the v13 `dance_links_dance_id`
  index. Pure DDL: no columns/tables added, no data rewritten, and the
  derived `dance_fts`/`dance_figures` indexes are untouched, so no derived
  rebuild is required.
- v17 (2026-07-30, REVERTED before release): typed-prose canonicalization
  (issue #613). The step routed `hook`/`calling_notes`/`walkthrough` through
  `canonicalizeText`, but that substitution's always-on synonym set includes
  ordinary English words and proper nouns (`man`, `men`, `lady`, `ladies`,
  `lark(s)`, `robin(s)`, …), so across long-form prose it corrupted dance
  titles, tune names and people's names ("Lady of the Lake" → "role2 of the
  Lake"). No released build ever contained it, so no database in the wild
  was rewritten. The version number is retained as a no-op step so v18+
  keep their numbering. Free prose is stored verbatim; figure notes are
  still canonicalized (they carry figure-adjacent modifiers).
- v18 (issue #295): fused-move retirement + figure rewrite. The
  `allemande_orbit` MoveDef was removed from the taxonomy (v19); its stored
  figures are rewritten in each `dances.figures_json` blob to a
  `meanwhile` container `[allemande{who, hand, turn=old inner},
  orbit{who=invert(who), turn=direction derived from hand, amount=old
  outer}]`, carrying the fused figure's `beats` as the shared container
  total. This is a SANCTIONED canonical-changing migration (cf. the v12
  ocean-wave rewrite): rewriting `figures_json` changes those figures'
  derived `canonicalText`/FTS, so it schedules a derived rebuild (marker),
  but only when a figure actually changed. Per-row and per-figure
  parse-never-throw: a blob or entry that can't be cleanly remapped (e.g. a
  wildcard `hand`, or a `who` with no pair-inverse) is left byte-identical,
  falling through to the #358 unknown-move path rather than being
  dropped/corrupted.
- v19 (issue #295): taxonomy move RENAME. `form_a_short_wave` became
  `form_short_waves` at taxonomy v21, so every stored figure with
  `move == 'form_a_short_wave'` in each `dances.figures_json` blob is
  rewritten to the new id — including sides nested inside a `meanwhile`
  container (which the v18 rewrite can itself create). Params are carried
  over untouched: this is purely an identity change. Like v12/v18 it is a
  SANCTIONED canonical-changing migration (the display/canonical text moves
  from "form a wave" to "form short waves"), so it schedules a derived
  rebuild (marker) — but only when a figure actually changed. Per-row and
  per-figure parse-never-throw: a malformed blob or entry is left
  byte-identical, falling through to the #358 unknown-move path. Note the
  historical v12 step still writes the OLD id (it is frozen history); a
  long-hop upgrade from ≤ v11 therefore lands on `form_a_short_wave` at v12
  and is renamed here at v19.

- v20 (gate merge): duplicate-move retirement + figure rewrite. `gate` and
  `rotation_gate` — which both rendered the display name "gate" and showed
  as two identical picker rows — are MERGED into one `gate` move (taxonomy
  v22), and stored figures of BOTH are rewritten in each
  `dances.figures_json` blob onto it. `rotation_gate`'s `who` becomes the
  merged move's **`pair`**, NOT its `who`: TCB's subject names the pairing
  you gate WITH, while ContraDB's `who` names the side that extends a hand
  and backs up (libfigure `figure.js:844`), so reusing the slot would
  silently reinterpret every TCB-imported gate. The legacy `gate`'s `who`,
  `whom` and `face` keep their meaning exactly (`face` was already the
  ENDING facing). Each retired move's own defaults are materialized
  explicitly for omitted params, since the merged move defaults every slot
  to `unspecified`; `beats` is carried verbatim so beat totals are
  unchanged. Recurses into `meanwhile` containers (a TCB `||` line can hold
  two gates), bounded in depth. A SANCTIONED derived-data-changing migration
  (cf. v12, v18, and the v19 wave-move rename): it schedules a derived
  rebuild, but only when a figure actually changed. The rebuild is owed
  because `dance_figures` projects the move id and `params_json` as well as
  the canonical text — `danceIdsWithFigure` queries exactly those two — so
  skipping it would leave structured search matching the RETIRED
  `rotation_gate` id and missing every migrated `gate`. Per-row and per-figure
  parse-never-throw. Chains cleanly after v19 — that step only rewrites the
  `form_a_short_wave` move id and touches no gate figure, and neither step
  adds a column or table, so schema 18/19/20 are structurally identical.
- v21 (issues #781/#782): first structural REMOVAL. Drops
  `provenance.raw_payload` and `program_provenance.raw_payload` (rebuilt via
  `TableMigration`, the portable route that doesn't require SQLite 3.35+
  `DROP COLUMN`) and the unused `snapshots` table. None fed the derived
  `dance_fts`/`dance_figures` indexes, so NO derived rebuild is required.
- v22 (issue #748): adds the derived `dance_figures.group_idx` correlation
  column so the `Then` sequence operator distinguishes a genuine before/after
  pair from two *concurrent* sides of one `meanwhile` container. Previously
  `Then` correlated on `a.idx < b.idx`, but the #590 flattener gives a
  container's sides consecutive `idx` (the `{danceId, idx}` PK forces a
  distinct idx per row), so simultaneous sides looked sequential and
  `Then(X, Y)`/`Then(Y, X)` both matched an `X while Y` container. The signal
  was absent from the index, so this needs a column, not just a query change.
  `group_idx` is shared by every row flattened from one top-level figure and
  monotonic across them; `Then` correlates `a` with the next group after it
  (wrapping), so concurrent sides, which share a group, are never adjacent.
  Like the v2 `section` add, existing rows get the column DEFAULT (0) — wrong
  for correlation — so it schedules a derived rebuild (marker) that
  repopulates `group_idx` from `figures_json`.
- v23 (issue #780): adds `custom_field_defs.shareable` — a per-field flag
  controlling whether this field's definition and values may travel in a
  shared archive (file export, share sheet, future sync). Purely additive
  `addColumn`; existing rows get `DEFAULT 1` (shareable = true), preserving
  today's behaviour exactly — every previously-created custom field
  continues to travel in archives. Users opt out per-field via the custom
  fields settings screen. No figure index is involved; no derived rebuild
  is required.
- v24 (issue #732): adds `dances.mixer` — a boolean flag marking a dance in
  which dancers change partners each time through (a "mixer"). Modelled as a
  flag orthogonal to `formation`, not a `FormationShape` value, because the
  two are independent in the corpus (830 Caller's Box mixers, 176 of them in
  non-mixer formations; 628 mixer-named non-mixers, 589 of them Sicilian
  Circles) — see `Dance.mixer`. Purely additive `addColumn`; existing rows
  get `DEFAULT 0` (mixer = false), preserving today's behaviour exactly
  (nothing was a mixer before because the concept could not be expressed).
  No figure index is touched; no derived rebuild is required.

- v25 (issue #898): the Device Sync schema migration. Adds the sync
  timestamp triple — `updated_at`, `deleted_at`, `existence_at` — to every
  syncable kind: twenty columns over eight tables. Six tables (`settings`,
  `choreographers`, `tags`, `published_sources`, `custom_field_defs`,
  `venues`) gain all three; `dances` and `programs` already carried the
  first two and gain only `existence_at`. All are nullable, because SQLite
  cannot ADD COLUMN a NOT NULL column without a *constant* default and no
  constant is a truthful timestamp; the step back-fills every existing row
  instead. `updated_at` is stamped at migration time, while `existence_at`
  takes a single sampled constant T₀ for live rows and the row's own
  `deleted_at` for an already-tombstoned one — and specifically NOT
  `updated_at`, which would make an ordinary content edit read as an
  existence transition and resurrect records on first sync. The same step
  converts the six entity-level hard deletes (`ChoreographerRepository`,
  `TagRepository`, `PublishedSourceRepository`, `CustomFieldDefRepository`,
  `VenueRepository`, `SettingsRepository`) to tombstones, so a deletion
  leaves something a peer can learn from; the `hardDelete` import-undo paths
  stay hard, because a rollback must leave nothing to publish. No figure
  index is touched; no derived rebuild is required. Behaviour-preserving from
  the user's point of view: nothing reads `existence_at` for a merge decision
  yet. The stamping helper in `storage/existence.dart` does read it, to
  advance a tie causally — see the note below, which corrects the flat form of
  this claim.
- v26 (issue #899): provenance-based venue dedupe for shared bundles. Adds
  one brand-new table, `venue_provenance` (one row per imported venue,
  keyed on the venue id, mirroring `provenance` and `program_provenance`).
  The importer stamps provenance on every freshly-minted venue so that
  re-importing the same bundle can recognise the venue by its exact
  `(source, external_id)` pair even when the postal address block is absent
  (it is redacted in shared bundles, making the content-fingerprint path
  produce no key). Purely additive: `createTable`; no columns are added to
  existing tables and no data is back-filled (existing imported venues have
  no `venue_provenance` row and will not provenance-dedupe, but the new path
  takes effect for every bundle imported after the upgrade). No figure index
  is touched; no derived rebuild is required.
- v27 (issue #862): published collection import history. Adds the
  `collection_import_events` table, keyed by collection id and manifest
  version, with the archive digest and import timestamp. The row is
  idempotent and remains after imported dances are deleted; no existing data is
  back-filled and no derived rebuild is required.
- v28 (issue #1005): scoped Collection text search. Recreates `dance_fts` with
  short-token prefix indexes and adds the raw `dance_substring_fts` trigram
  index. Existing dances are repopulated through the durable derived-rebuild
  marker before reads proceed; both indexes remain derived and are maintained
  by every dance write, delete, archive replacement, and repair path.
- v29 (issue #1111): adds `normalisation_skips`, durable local bookkeeping for
  unique natural-key collisions encountered by the shareable-text repair pass.
  Repository writes now store NFC/sanitized shareable text, and the post-open
  pass backfills existing values without changing timestamp triples. The table
  is device-local and is not part of transfer or sync payloads.
- v30 (issue #1123): removes the redundant normalized target snapshot from
  `normalisation_skips`. Existing skip identities are preserved while the
  target is re-derived from the live source row on each retry; no user content
  or timestamps are changed.
- v31 (issue #1130): adds `dance_links.transitive`, a boolean marker for
  related-dance links that participate in editor-managed transitive groups.
  Existing links default to `false`, preserving ordinary pairwise behavior;
  import paths remain directional and do not invoke group reconciliation.
- v32 (ADR-004/W4): adds the local-only Device Sync baseline metadata and
  entries, ID aliases, pending deletions, review queue, and published-record
  history. Baseline metadata uses an enforced singleton row so an empty
  manifest retains its epoch; all six tables are device-scoped except the
  retransmitted pending tombstone blob.
- v33 (issue #1196): adds `program_slots.is_purged_dance`, an explicit marker
  for text captions left behind when a dance is purged. New slots use `false`
  for ordinary text-only announcements, while pre-v33
  rows remain `NULL` because their text-only meaning is ambiguous. New purge
  captions are marked so ordinary text-only announcements can receive
  display-only discouraged-term conversion without rewriting tombstone titles.
- v34 (issue #1200): replaces `dances.level`'s fixed enum-name storage with
  the `difficulty_levels` vocabulary and nullable `dances.level_id` reference,
  including Device Sync timestamps. The migration seeds immutable IDs for
  Beginner, Intermediate, and Advanced, then maps every valid legacy enum name
  to that ID. Invalid legacy names abort the migration rather than being
  discarded. The foreign key and repository write guard reject dangling IDs;
  repository deletion is transactional and refuses a level used by any dance,
  including a tombstoned dance that could be restored later.
  *Amended 2026-10-30:* deletion now refuses only a level a **live** dance
  uses. By the maintainer's trash-policy decision (2026-10-29, option b), a
  dance in Recently Deleted no longer protects its level, as it already did not
  protect its tags, authors, sources, custom fields or venue. Such a dance keeps
  its `level_id`, naming the tombstoned row. Because the foreign key has no
  `ON DELETE` action, `DifficultyLevelRepository.hardDelete` (an import's
  rollback) tombstones rather than erases a level only such a dance names.
- v35 (issues #1104 and #1233): rewrites persisted figure parameter keys and
  consolidates the legacy `pull_by_dancers`/`pull_by_direction` move IDs to
  the v35 taxonomy representation, and replaces nullable
  `program_slots.planned_minutes` with nullable `walkthrough_minutes` and
  `dance_minutes`. The migration recursively normalizes nested `meanwhile`
  figures, copies legacy slot timing to `dance_minutes`, and rebuilds the
  derived figure and search indexes.
- v36: adds nullable `review_queue.local_hash`, the queue-time wire hash of
  the affected local record. Actionable review resolution rejects a row whose
  local record changed after enqueue; v35 rows retain NULL and fail closed.
- v37 (issue #1554): adds nullable `programs.dialect_name`, the name of the
  dialect Perform uses for that program; NULL (every existing row) means Perform
  follows the application dialect. A soft reference by name, deliberately not
  validated at write time and not cascaded on dialect delete (amended 2026-10-29:
  a dialect rename is now carried to the programs that name it, trashed ones
  included, by `ProgramRepository.renameDialect`; see `dialect.md`): a name
  that does not resolve falls back to the application dialect when Perform
  resolves it. Written NFC-normalised like every shareable string: the dialect
  library's own names are NFC-normalised on their way to storage
  (`custom_dialects` is a shareable setting), and Device Sync rejects a program
  body that is not already canonical. Not length-limited, because the library
  imposes no name cap. Additive `addColumn`; no back-fill and no derived
  rebuild.
- v38 (issue #1418): adds nullable `programs.pay_minor_units` (integer) and
  `programs.pay_currency` (ISO 4217 code): what the caller is paid for the
  program, as integer minor units so no floating point is stored. The two are
  set together or not at all and the amount is never negative (enforced by
  `Program` and by archive decode); NULL in both (every existing row) means no
  pay recorded. Shareable, so it syncs and is exported in archives and
  backups, but share files (program share file and Export JSON) omit it
  (`sanitizeProgramForShare`, maintainer decision R2-out2-export,
  2026-10-30), and it is not part of the shared program text or PDF; the
  programs CSV export carries it (`sanitizeProgramForCsv`, ruling 2, #2333), and
  `Program.duplicate` does not copy it. A backup holding pay or a v37 dialect name is written under backup
  envelope v2 (`backupSchemaVersionProgramPay`), so 0.5.2 to 0.5.4 refuse it
  instead of restoring it without them; the core archive version is unchanged,
  so share files are not affected (#1885). Additive `addColumn`s; no back-fill
  and no derived rebuild.
- v39 (sync-spec §6.7): adds the `retained_sync_fields` table — `kind`,
  `record_id`, `whole_record` (bool) and `payload` (canonical JSON text), keyed
  by `(kind, record_id)`. It holds what this device keeps of a synced record
  for a newer version of the app: the parts of a peer's body this build does
  not sync, put back verbatim whenever it shares the record again, or, for a
  setting whose key this build does not sync, the peer's whole blob. `payload`
  is `shareable` (unclassifiedPersonal / thirdParty, the tombstone payload's
  classification); the other columns are Device Sync bookkeeping. Sync state,
  not library content: never backed up or exported. Additive `createTable`; no
  back-fill and no derived rebuild.
  The same step adds nullable `baseline_state.published_manifest_hash`
  (SHA-256 of the manifest this device last published, encoded with its
  `writtenAt` fixed) and `baseline_state.published_verified_at` (when the store
  last confirmed every blob that manifest names, epoch milliseconds UTC;
  sync-spec §6.3 step 8). A pass whose manifest hashes the same, within the
  refresh interval, skips the blob check and the manifest `PUT`. Device Sync
  bookkeeping: never backed up, exported or synchronized. They live on the
  epoch row so that anything that resets the epoch or the baseline forgets them
  too. Additive `addColumn`s; no back-fill (null means "publish as before").
  Added to v39 before it was released, rather than as v40.
  The same step adds the `peer_manifests` table: `peer_id` (primary key), `epoch`,
  `etag` and `body`. Each row is the last verified manifest of another device and
  the `ETag` the server sent with it, so the first pass after a restart asks with
  `If-None-Match` instead of downloading every peer's manifest again
  (sync-spec §5.2). It is a cache: any row can be dropped and the next pass
  fetches that manifest in full. `peer_id` and `etag` are `protocolIdentifier`s
  (both are sent back to the store); `epoch` and `body` are Device Sync
  bookkeeping. It is cleared with the baseline, and so on
  an epoch change, detach and restore. Never backed up, exported or
  synchronized. Additive `createTable`; no back-fill.
### Supported (v40 and later)

These are the versions a database can still be stamped at. v40 is the floor:
its own migration step is retired along with the older ones, because a floor
database already carries it. The steps that can still fire are v41 onward.
(v39's on-open repair, for files a development build stamped v39 before all of
its pieces existed, was retired with v39: every build that could stamp such a
file past v39 already ran that repair on the same open.)

- v40 (issue #709): adds two tables for the user's own glossary.
  `user_glossary_entries` holds every kind of user entry in one table, keyed
  by a UUID `id`: `kind` (`compound`, #709; `customFigure` and `term`,
  #1023), the required `name` and `definition`, and `description` (shown to the user as
  "More Details"; required text until it became optional, so it may be empty),
  `keywords_json` (a JSON array of strings, default `[]`), nullable `notes`,
  nullable `payload_json` (the kind's payload: a compound's definition, a
  figure of your own's definition, or a term's dance form and source citation), and
  `created_at`, which an edit never moves, so of two entries sharing a name the
  later-created one is the one flagged for rename. Names are not unique: a
  duplicate that arrives by restore or by sync is kept, not refused.
  `figure_notes` holds the user's note on a shipped figure, keyed by the
  shipped move or alias id (`figure_id`); a note on an id the taxonomy no
  longer has is kept and not shown. Both carry the `updated_at` /
  `deleted_at` / `existence_at` triple and are `shareable`. They travel in a
  backup's `app.glossary` section, not in the core archive, and never in a
  `.ccshare` export. *Amended 2026-10-16 (#1804):* a `.ccshare` export now
  carries the user's own figures (`customFigure`) that its dances use, without
  their notes (the registry's `notInShareFiles`); compounds, terms and figure
  notes still never go in one. Device Sync carries them as the `glossaryEntry` and
  `figureNote` record kinds, behind the capability gate (sync-spec §4.3,
  §6.15); those kinds came later in #709 and needed no schema change. An entry
  of a kind this build does not know, or whose payload no longer decodes as a
  definition, is kept as it is. Additive `createTable`s; no back-fill and no
  derived rebuild.

  **The glossary's size budget.** Each field has its own bound
  (`maxUserGlossaryNameLength`, `maxUserGlossaryTextLength`,
  `maxUserGlossaryPayloadLength`), but the two tables together are also held to
  `maxUserGlossaryBytes` (4 MiB) when the user writes a row, because a backup is
  one file capped at 50 MiB (`kMaxBackupFileBytes`) that export refuses to write
  past: without a total, a large glossary left the user unable to back up at
  all. A row counts for the UTF-8 bytes of its stored text columns (an entry's
  `id`, `kind`, `name`, `definition`, `description`, `keywords_json`, `notes`
  and `payload_json`; a note's `figure_id` and `notes`) plus
  `kGlossaryRowOverheadBytes` (512, for the keys and timestamp the backup writes
  around it); tombstones count for nothing, as a backup does not carry them.
  `UserGlossaryRepository.upsert` and `FigureNoteRepository.set` measure the
  tables after the write, inside the transaction, and roll back with
  `UserGlossaryEntryInvalid.overBudget()` (`field` is `budget`) or
  `FigureNoteInvalid(overBudget: true)` when the total is past the budget **and**
  the row grew. A write that does not grow its row always succeeds, so a
  glossary already over the budget still loads, exports, and can be edited down
  and deleted from; it cannot grow. The budget is 4 MiB because the
  double-encoded backup container writes a stored `"` or `\` as four bytes (a
  newline as three), so the glossary adds at most four times its counted size to
  the file: 16 MiB, under a third of the cap, leaving 34 MiB for the rest (about
  30 MiB for a lean 20,000-dance library, per `kMaxBackupFileBytes`).
  `app/test/data/backup_glossary_budget_test.dart` measures that factor, and the
  per-row overhead, on a real export. A collection that is near the cap by
  itself can still reach it; the budget bounds only what the glossary adds.

  **Two paths are exempt, on purpose** (the decision of the session that wrote
  this change, not the maintainer's; both bring in data the user already had).
  *Device Sync* (`writeFromSync`, a separate path from `upsert` and `set` per
  sync-spec §6.7): refusing a peer's row would leave the two devices unable to
  converge, so a synced glossary can exceed the budget (devices with different
  entries add up). Held-back alternative: refuse at apply and quarantine the
  row, which needs a sync-spec change. *Restore* (`upsertFromRestore` and
  `setFromRestore`, called only by `BackupService._applyGlossary`): the backup
  already fit the file cap and was exportable, and a restore that stopped at the
  budget would delete live rows the backup lacks (replace mode) and then skip
  the newest entries and notes, which the user would see only as a generic
  "problems skipped" count: silent loss on the operation meant to bring data
  back. Every per-field bound still applies to a restored item. Rejected:
  keeping the refusal and naming it in the restore outcome. Either way a
  glossary left over the budget exports while the file is under the cap, and can
  be edited down and deleted from, but not grown; the user-initiated writes stay
  budgeted.

- v41 (issue #1935): performance-only indexes. Adds
  `dance_authors_choreographer_id`, `dance_tags_tag_id`,
  `dance_sources_source_id` and `custom_field_values_field_id`, one plain
  lookup index on the cited-id column of each dance join table (see
  [citedIdLookupIndexSql]). Each table's primary key leads with `dance_id`, so
  "who cites this record" scanned the whole table. Two queries ask it:
  `CompendiumSyncStorage._hasCitation` (a choreographer, tag, published source
  or custom field; run per pending deletion on every `snapshot()` and per
  inbound tombstone) and `DanceRepository.danceIdsDerivingFrom` (all but
  tags). `_hasCitation` also became one `EXISTS` over the join and `dances`,
  not a `dances` select per citing row. The other lookups it makes were
  already indexed (`dance_links_target_transitive`, `program_slots_dance_id`,
  `programs_venue_id`, `dances_level_id`). Run in `onCreate` and in the
  `from < 41` step, guarded by `IF NOT EXISTS`. Pure DDL: no columns or tables
  added, no data rewritten, no derived rebuild.

- v42 (ADR-006 §12, F2 and F3): adds three columns to `dances` for English
  country dance. `formation_improper` is ECD's proper/improper flag
  (`Formation.improper`), stored apart from the shape because ECD's shapes
  name only the set; contra's shapes already say proper or improper, so a
  contra dance keeps it `0`. `meter` and `musical_key` are the tune's written
  meter and key as free text (`Dance.meter`, `Dance.musicalKey`), `''` when
  not given; the column is not named `key`, which SQL reserves. Phrase
  structure still holds the beats per bar that timing uses. Each column has a
  default (`0`, `''`, `''`), so every existing row reads as proper with no
  meter or key, as before. The ECD formation shapes are new values of the
  existing `formation_shape` text, which needs no DDL. Run in the `from < 42`
  step, each column added only if absent. No data rewritten; no derived
  index reads the columns, so no rebuild. All fields search reads meter and
  key from these rows with `LIKE`, not from the text index
  ([search.md](search.md), "Meter, key and interpreters").

  Also in v42, before it shipped (ADR-006 §9.2): the interpreter credits.
  `dances.interpreted_on` is the partial date the dance was interpreted
  (`Dance.interpretedOn`), stored like `composed_on`, `NULL` when unknown.
  `dance_interpreters` is the ordered join to the people who interpreted it
  (`Dance.interpreterIds`), shaped exactly like `dance_authors` and drawing on
  the same `choreographers`, with the lookup index
  `dance_interpreters_choreographer_id`. Everything that treats an author
  credit as a citation of a person treats an interpreter credit the same way:
  the delete guards, the live-dance counts, merge and its Undo, natural-key
  adoption, and the purge's collection of people nobody credits. The step
  creates the table only if absent; it starts empty. All fields search
  matches the live interpreters' names through this join with `LIKE`, not
  through the text index ([search.md](search.md), "Meter, key and
  interpreters").

  Also in v42, before it shipped: a dance's other titles and its Barnes
  reference (maintainer, 22 November 2026: "Alternate titles would be useful
  generally", and a free-text field for "the book and page number for each
  dance (in one field)"). `dances.alternate_titles` holds
  `Dance.alternateTitles`, one title per line in the order entered, `''` for
  none; a title never holds a line break (`normalizeAlternateTitles`), so the
  value is plain text that cannot fail to decode. `dances.barnes_reference`
  holds `Dance.barnesReference`, where the tune is printed in the Barnes books
  ("BIII p. 92", or "NiB", Not in Barnes), `''` when not given and always
  `''` for a form other than ECD (maintainer, 23 November 2026: "ECD only";
  the `Dance` constructor clears it, `formHasBarnesReference`, and a dance
  moved off ECD loses it when saved: "Clear it"). Both default
  to `''`, so every existing dance has neither; other titles are stored for
  every form. Added in the `from < 42` step, each only if absent. No derived index
  reads them: the Title scope and All fields read the other titles, and All
  fields the Barnes reference, from these rows with `LIKE`
  ([search.md](search.md), "Meter, key and interpreters").

  Also in v42, before it shipped: a square dance's own fields (ADR-007 §8.1).
  `dances.square_kind` holds `Dance.squareKind` as its wire name (`main`,
  `break`, `patter`; `main` by default); `repeat_order` and `new_partner`
  hold `Dance.repeatOrder` and `Dance.newPartner` the same way (`unstated` by
  default); `repeat_order_text` and `new_partner_text` hold what `other`
  means, `''` unless the value is `other`; and `singing` is a flag, `false`
  by default. Every existing dance reads as a main part with nothing stated.
  `free_form` (added after them, still before v42 shipped) holds
  `Dance.freeForm`: the caller's free-form setting, or NULL to follow the
  kind (on for patter, off for the others); every existing dance is NULL.
  The figure index gives a free-form square's figures no section
  (`dance_figures.section` is `''`), as `Dance.sectionedFigures` does.
  The values are plain text rather than an enum converter, so a value a newer
  build wrote reads as the default instead of failing the row. They are
  stored for every form, as ADR-007 §8.1 chose. Added in the `from < 42`
  step, each only if absent. No derived index reads them, except that
  `free_form` and `square_kind` decide whether the figure index gives a
  square's figures sections.

  Also in v42, before it shipped: program archiving (#2218). Adds the
  nullable `programs.archived_at` column
  (`Program.archivedAt`); NULL, which every existing row gets, means not
  archived. Archiving hides a program from the Programs list (unless "Show
  archived" is on) and from the Add to program sheet; calling history, Last
  called and the venue counts still count it, and search still finds it. It is
  an ordinary content edit: `ProgramRepository.archive` and `unarchive` advance
  `updated_at` and leave `existence_at` alone. Device Sync and backups carry
  it; program share files drop it (`sanitizeProgramForShare`). The archive
  key is written only when set, so an unarchived program keeps its sync wire
  hash, and a backup holding an archived program is written under backup
  envelope v3 (`backupSchemaVersionArchivedPrograms`), so 0.5.2 to 0.10.0
  refuse to replace-restore it instead of restoring its archived programs
  unarchived (builds before 0.5.2 do not check, and a merge restore on an older
  build stays best-effort and drops the field, as for pay); archiving raises
  no core archive version. A Caller's Companion re-import keeps a
  program's archived state, as it keeps its venue link. A restore from
  Recently deleted clears it (`restore(unarchive: true)`, which stamps like
  `unarchive`); a delete's Undo does not. Added by the same `from < 42`
  step with `Migrator.addColumn`, guarded on `pragma_table_info`. No data
  rewritten, no derived rebuild.

  Also in v42, before it shipped: the calendar import (#2352). Adds the
  nullable `programs.calendar_event_key` column (`Program.calendarEventKey`):
  a SHA-256 hex digest of the calendar event's `UID` and recurrence id that a
  program was imported from, never the `UID` itself; NULL, which every
  existing row gets, means not imported from a calendar. A later calendar
  import matches on it (`ProgramRepository.calendarEventKeyStates`, which
  counts Recently deleted programs and ignores permanently deleted ones).
  Device Sync and backups carry it; share files drop it
  (`sanitizeProgramForShare`); a duplicate does not copy it. The archive key
  is written only when set, so other programs keep their wire hash; the codec
  drops a value that is not 64 lower-case hex digits rather than refusing the
  program. A backup holding one is written under envelope v3
  (`backupSchemaVersionCalendarEventKeys`, the same number as archiving,
  because v3 had not shipped). Added by the same `from < 42` step, guarded on
  `pragma_table_info`. No data rewritten, no derived rebuild.

  Also in v42, before it shipped: a program's times (#2350). Adds four
  nullable integer columns, `programs.start_minute`, `end_minute`,
  `lesson_minute` and `arrival_minute` (`Program.startMinute` and the others):
  minutes after midnight, 0–1439, a wall-clock time at the hall with no time
  zone. NULL, which every existing row gets, means not recorded. Device Sync,
  backups and program share files carry all four; each key is written only
  when set, so a program without times keeps its sync wire hash. They travel
  as top-level integers, so a build that does not know them keeps them
  verbatim (`retained_sync_fields`, sync-spec §6.7) and they need no
  capability gate. An archive holding one is stamped core archive v8
  (`archiveSchemaVersionProgramTimes`, the same number as the dance fields
  above), so 0.10.0 and older warn on import and refuse a replace-restore
  rather than drop them. A Caller's Companion re-import keeps a program's
  times, since a `.USR` file has none. Added by the same `from < 42` step,
  after `calendar_event_key`, each only if absent. No data rewritten, no derived rebuild.
  Also in v42, before it shipped: the calendar import's change tracking
  (#2354). Adds three nullable `programs` columns: `calendar_event_fingerprint`
  (`Program.calendarEventFingerprint`, per-field truncated hashes of the
  event's title, date, venue label (the stored venue), and start and end times as
  last imported, `v2:`; for a UTC event the date and times as written, the
  date marked as UTC, so a reader in another time zone sees no change),
  `calendar_written_at` (`Program.calendarWrittenAt`, the `updated_at` the
  import last wrote; a Draft whose `updated_at` still equals it is
  "untouched") and `calendar_flag` (`Program.calendarFlag`: `cancelled`,
  `missing` or NULL, a free string decoded leniently so a later value never
  refuses the program). All three sync, are kept in backups (envelope v3, as
  for the key), and are stripped from share files; clearing the key clears
  them. Added by the same step, after the times, each only if absent; no data
  rewritten.
  Also in v42, before it shipped: placeholder slots (#2338). Adds one nullable
  `program_slots` column, `placeholder_search_id`
  (`ProgramSlot.placeholderSearchId`): the id of the saved search (a
  `saved_search:` settings value) an unfilled placeholder slot made from a
  program template's slot rule is to be filled from; NULL on every other slot,
  and cleared when the slot gets a dance. It syncs (`slots.placeholderSearchId`),
  is kept in backups (envelope v3) and is stripped from share files and the
  programs CSV. Added by the same `from < 42` step, first, in its own
  helper at the start of `_ensureV42Schema`, only if absent
  (`_ensureV42PlaceholderSearchId`); no data
  rewritten, no derived rebuild. The template side needs no schema: a slot rule
  is an entry `{"savedSearchId", "label"}` in a `program_template:` settings
  value (a label that is the break token is refused on read, and written as a
  plain break), which is then written at template `version` 2 (a template without a
  rule stays version 1, byte for byte).
  The template side of event rules (#2342) needs no schema either: a template's
  rules are a top-level `eventRuleIds` (1 to 64 distinct rule ids, each at
  most 200 units, as a rule id may be on the wire) at the end of its `program_template:` settings value, which
  is then written at template `version` 3; a template without one stays
  version 1 or 2, byte for byte. The ids are copied into
  `programs.event_rule_ids` when a program is made from the template (New
  program, or the Default template for a calendar import), live rules only and
  only while Event rules is on; the template keeps a deleted rule's id, so an
  Undo of the delete brings it back there too. A build that cannot read a
  version 3 value skips the template and never rewrites it; a template holding
  rules syncs only once `eventRules.v1` is open as well as
  `programTemplates.v1` (sync-spec §6.15).

  Also in v42, before it shipped: event rules (#2340, Experimental). Adds the
  `event_rules` table (`EventRule`): `saved_search_id` names a saved search
  (a `settings` row, never a foreign key), `quantifier` (`atMost`, `atLeast`,
  `none`) and `scope` (`wholeProgram`, `beforeFirstBreak`, `afterFirstBreak`,
  `neighbouring`) are stored as names and read leniently, so a value a newer
  build wrote is kept and the rule reads as one this build cannot check;
  `count` is 0 for `none`; `nickname` is optional (#2341; see below);
  `position` orders the manager's list; and the usual sync triple. No `created_at`. A delete is a
  tombstone, and a rule in the trash does not stop its saved search being
  deleted (`SavedSearchUsageRegistry`). Also adds
  `programs.event_rule_ids`, a JSON array of rule ids as TEXT, default
  `'[]'`, which every existing row gets: the rules applied to that program,
  in order, de-duplicated on write. An id with no live rule is ignored when
  checking. Duplicate, archive import and share-file import all leave it
  empty, and a program is created with it empty unless it is made from a
  program template that carries rules (#2342, above: New program, or a
  calendar import's draft from the Default template), and share files and the
  CSV drop it (`sanitizeProgramForShare`, `sanitizeProgramForCsv`). The
  rules travel under their own gated record kind (`eventRule`, capability
  `eventRules.v1`); the program's ids travel as a top-level array on the
  `program` record, which older builds keep verbatim (sync-spec §6.7). An
  archive holding a program with rules is stamped core archive v8. Backups
  carry the rules under `app.eventRules` (envelope v3,
  `backupSchemaVersionEventRules`); a backup without the section leaves the
  live rules alone (none is written for no rules, keeping the v1 envelope),
  except that a Replace deletes softly, at the backup's time, each live rule
  the backup does not hold whose saved search the settings replace removes
  (a `saved_search:` key stored before and not restored), and counts them in
  `BackupRestoreOutcome.removedEventRules`; a rule whose search was already
  gone is kept, and a Merge deletes none. A rule the restore refuses is
  skipped and reported, and its id stays on the programs (#2529). The table and the column are added by
  `_ensureV42EventRules`, run from
  the `from < 42` step and from the on-open v42 ensure below, each time right
  after `_ensureV42Schema` (so after the placeholder column and the other v42
  columns), each only if absent. No data rewritten, no derived rebuild.

  Also in v42, before it shipped: rule nicknames (#2341, Experimental).
  `event_rules.nickname`, nullable TEXT, is the short name a caller gives a
  rule, shown as its title above its sentence and matched by the rule
  picker's search. #2340 first kept that name as `event_rules.name`; it was
  renamed while neither had shipped, so no build reads `name`. The table is
  created with `nickname`, and `_ensureV42EventRules` adds it, NULL for
  every rule, to an `event_rules` table that lacks it (one a file stamped 42
  made before it joined), from the `from < 42` step and the on-open ensure
  alike, only if absent; a leftover `name` column is left as it is, unread.
  The rule picker's **Most used** order counts the live programs whose
  `event_rule_ids` hold each rule when the picker opens
  (`EventRuleRepository.usageCounts`); no count is stored. The picker's
  order setting is the settings key `event_rule_order`, not a column.

  Also in v42, before it shipped: which calendar a program came from
  (pre-release audit finding E1-01). Adds one nullable `programs` column,
  `calendar_feed_digest` (`Program.calendarFeedDigest`): a 128-bit salt drawn
  for each program and the first 128 bits of HMAC-SHA256, keyed with it, of
  the calendar address in a normal form (`normalizedCalendarFeedAddress`:
  `webcal://` read as `https://`, scheme and host lower-cased), 64 hex digits;
  never the address. A
  calendar import compares a program (change offers, `cancelled`, `missing`)
  only with a calendar whose address matches it, and NULL, which every
  existing program has, matches none. It syncs, is kept in backups (envelope
  v3, as for the key) and is stripped from share files and the programs CSV;
  clearing the key clears it. The privacy registry's entry gives the threat.
  Added by `_ensureV42CalendarFeedDigest`, after `_ensureV42EventRules` (so
  after `event_rule_ids`) in the `from < 42` step and the on-open ensure,
  only if absent. No data rewritten, no derived rebuild.

  Because test builds stamped v42 before these later pieces joined it,
  `beforeOpen` also ensures v42's pieces on every open of a file at v42 or
  later, as it did for v39 until v39 was retired
  (`v42_partial_stamp_repair_test.dart`).

- v43 (#2969, #2970): an English dance's tempo and its stated beats per
  bar. Adds two nullable INTEGER columns. The first is
  `dances.tempo` (`Dance.tempo`): a whole number of beats per minute from 30
  to 300 (`kMinDanceTempo`, `kMaxDanceTempo`, the range the Perform
  metronome clamps to), NULL when not stated, which every existing dance is.
  Only an English dance keeps one (`formHasTempo`): the `Dance` constructor
  reads a tempo out of range, or on another form, as not stated, so a dance
  moved off ECD loses it when saved, as the Barnes reference is lost. Added by
  `_ensureV43Schema` in the `from < 43` step, only if absent. No data
  rewritten, no derived index reads it: the Tempo filter compares the column
  itself ([search.md](search.md), "Tempo"). An archive holding a dance with a
  tempo is stamped core archive v9 (`archiveSchemaVersionDanceTempo`); Device
  Sync carries it as the dance key `tempo` without a wire bump
  ([sync-spec.md](sync-spec.md) §4.1 and §6.7).
  The second, `dances.beats_per_bar` (`Dance.beatsPerBar`, #2970), joined
  v43 while v43 was unreleased: how many beats (steps) a bar of the dance is
  counted in, as its source states it, a whole number from 1 to 12
  (`ecdMaxBeatsPerBar`), NULL when not stated, which every existing dance is.
  It outranks the meter in counting the dance's bars (ADR-006 §5.5). English
  dances only (`formHasBeatsPerBar`), read tolerantly as the tempo is. Added
  by the same `_ensureV43Schema`, column by column, each only if absent; the
  v43 drift dump and schema class were taken again for it. A database a
  build from `main` stamped v43 before it joined has no `beats_per_bar`
  column and is not repaired on open: recreate it (the default for an
  unreleased version; Claude's call on #2970, rejecting a `beforeOpen`
  repair like v42's because no such file was known to be in use). An archive holding a dance with a count is stamped v9
  (`archiveSchemaVersionDanceBeatsPerBar`); Device Sync carries it as the
  dance key `beatsPerBar` without a wire bump.

- v44 (ADR-009): what an English formation states beyond its shape. Adds one
  nullable TEXT column, `dances.formation_fields_json` (`Formation.fieldsJson`): the
  set's shape, size, unit, minor set, improper couples, Becket direction,
  Sicilian and permutation, as JSON with every unstated field left out. NULL
  when the shape, the improper flag and the detail say it all, which every
  existing dance's do. The text is kept as received, so it can hold a value
  this build cannot read, or sit on a dance an older build has moved off ECD.
  Read a formation through `Formation.fields`, which ignores fields that
  cannot be read or that the shape no longer agrees with (ADR-009 §8.2). Added by `_ensureV44Schema` in the `from < 44` step, only
  if absent. No data rewritten; no derived index reads it. An archive holding
  a dance with fields is stamped core archive v10
  (`archiveSchemaVersionEcdFormationFields`); Device Sync carries them as
  `formation.fields` without a wire bump ([sync-spec.md](sync-spec.md) §4.1
  and §6.7).

## The delete model

Every syncable kind — dances, programs, choreographers, tags, published
sources, custom field definitions, difficulty levels, venues, settings keys,
event rules, and the user's glossary entries and figure notes —
carries three timestamps. Most kinds gained this shape in schema v25 (issue
#898); difficulty levels gained the same triple in v34, and the glossary's two
tables (v40) and `event_rules` (v42) were created with it. They answer three
different questions and are deliberately not collapsed into fewer columns:

| Column | Question it answers |
| --- | --- |
| `updated_at` | Which copy's **content** is newer. |
| `deleted_at` | **Retention**: NULL is live, non-NULL is a tombstone and starts the purge / "Recently deleted" countdown. |
| `existence_at` | Which **existence transition** — live→deleted or deleted→live — happened later. |

`existence_at` is separate from `updated_at` because an ordinary content edit
must not read as an existence transition, and separate from `deleted_at`
because a *revival* has no `deleted_at` to order by: that column is NULL exactly
when the record is live. It is stamped causally, as
`max(localNow, currentExistenceAt + 1 tick)`, so a transition is always strictly
later than the one it supersedes even when the clock has not advanced — delete
and undo inside one second is an ordinary user action, and a tie resolves in
favour of the tombstone. One tick is one **second**, because drift stores
`DateTime` as unix seconds; a smaller increment would round away and the stamp
would tie. See `lib/src/storage/existence.dart`.

`existence_at` is the discriminator Device Sync (ADR-004) merges on:
`SyncMergeEngine` resolves existence from it before it looks at content, and
never from `updated_at`. The causal advance described just above reads it too.
Until the sync engine landed this paragraph said nothing read it for a merge
decision and that Device Sync was not implemented; both are now false, and the
migration that added the column remains behaviour-preserving on its own.

**Deletion is a tombstone, with named exceptions.** Deleting an entity
writes `deleted_at` and leaves the row on disk, so the deletion is something a
peer can learn from rather than an absence. The exceptions are all erasures
rather than deletions:

- The `hardDelete` / `permanent: true` paths that roll back a
  just-committed import. A rollback treats the import as never having happened,
  so a tombstone would advertise the removal of a record no other device saw.
  **Unless the record was already published**: once Device Sync has named a
  record in a final manifest snapshot it forfeits the right to erase it
  (`sync-spec.md` §3.1), because a peer may hold it live and the next pass
  would download it back. Those rows are tombstoned instead, so an undo of an
  already-synced import is a partial rollback by construction.
- `SettingsRepository.remove(key, permanent: true)`, for editor drafts and
  keys that never sync. No peer needs to learn that one is gone, and
  a draft is cleared on every save, so its tombstones would pile up.
- The retention purge and **Permanently delete**, for a dance or program that
  was never published (see [Durability](#durability)).
- A Replace restore, which clears the user's tables before it loads the backup,
  in one transaction (`ArchiveRestorer._clearAll`).
- Device Sync, in two places. When it finds that two rows are one record, it
  moves the references to the surviving id and deletes the losing row
  (`_applyDanceDedupeMerge` for the dances a fresh attach merges,
  `_deleteIdentityRow` for a natural-key match). And when a dance or program it has just
  written has to be undone, it deletes the row if the device had none before
  (`restorePreImage`).
- `DanceRepository`'s orphaned-reference GC (#462), which runs when a dance is
  erased or blanked (an import rollback opts out) and collects the reusable
  rows this leaves unreferenced.
  Nobody deleted those; they went away as a side effect. Only *bare* rows go
  (N2-6 (b)): a tag with a colour, an author with a website, notes, email,
  location or deceased mark, or a source with an author, year, URL or notes
  survives, unused. The user can remove it in the Tags, Authors and Sources
  managers ([tags-and-people.md](tags-and-people.md)).

**Two consequences follow from soft delete, and both are load-bearing:**

- **Reads that join through a soft-deletable parent must filter
  `parent.deleted_at IS NULL`.** A tombstone fires no FK cascade, so the
  `dance_tags`, `custom_field_values`, `dance_sources` and `dance_authors` rows
  a hard delete used to clear now outlive the delete. They are kept
  deliberately — clearing them would mean a revived tag came back with no
  dances — so the reads filter instead. `tags` is the case that bites: its
  ordinary tombstoning delete is the one converted kind's delete with no
  referential guard, so a tombstone with live join rows is reachable by ordinary
  use rather than only defensively. (That is safe precisely because it strands
  nothing. The tag's *erasing* branch is a different matter, and has carried a
  guard since issue #1357 — see below.) A user's delete of a tag is not that
  delete: `ReferenceEditRepository.deleteTag` takes the tag off every dance,
  trashed ones included, before tombstoning it (see below).
- **The referential guards stay.** Soft delete does not make it safe to remove
  an entity a live record still references, and a tombstone for a still-cited
  entity could not be applied by a peer anyway.
- **An erasure must not cascade off a tombstoned owner either.** The four join
  tables above are `ON DELETE CASCADE`, so a `permanent: true` erase of a
  choreographer, tag, published source or custom field definition destroys the
  join rows a *tombstoned* dance is still holding — and the dance comes back
  without its author, tag, citation or value when the user restores it. Those
  hatches therefore downgrade to a tombstone whenever any join row survives,
  which keeps the association and still takes the parent out of every live view.
  Venues are the one soft-reference case (`programs.venue_id` is not a foreign
  key, so nothing cascades) and are kept **live** instead, because the
  referencing program has no other way to show its venue. Issue #1357; the
  ruling is stated in `sync-spec.md` §3.1.

**A tombstone still occupies its UNIQUE natural key.** `choreographers.name`,
`tags.name` and `custom_field_defs.key` are UNIQUE, and drift's upsert targets
the primary key, so re-creating a deleted entity under the same name would hit
the constraint on a row every read filters out — the name looks free and the
insert fails. The upsert therefore *adopts* a tombstoned row holding the
incoming natural key: it writes onto that row's id and returns it. A **live**
row holding the key is left alone and still raises the constraint, exactly as
before. Callers minting a fresh UUID must use the id the upsert returns.

Adoption is **not** revival, and the difference is visible to the user.
Re-writing an entity under *its own* id is "this record is back", and it keeps
its join rows — a revived tag returns with its dances. Adoption is a *new*
entity that happens to want a name a tombstone still holds, so it clears the
adopted row's join rows: before v25 the hard delete had cascaded them away and
the user got an empty tag, and keeping them would mean deleting a tag from two
hundred dances and then re-creating it silently re-tagged all two hundred.
Reusing the old row's id is an implementation detail forced by the foreign keys
and does not leak into what the user sees.

**A user's rename, merge and delete of a tag, author or source** (added
2026-10-30; `ReferenceEditRepository`, `docs/design/tags-and-people.md`) work
around both rules above rather than through them:

- **A name a tombstone holds is freed, not adopted.** A rename onto it, and the
  name a merge leaves, first rename every tombstone holding the name (as the
  app matches names, folding case) to `<name>_<first 8 hex digits of its id>`,
  or all 32 digits if that is taken. It is a name-only write: it bumps
  `updated_at` and leaves `deleted_at` and `existence_at` alone. It cannot go
  through the upsert, which would revive the tombstone.
- **A merge keeps the smaller id** (`sync-spec.md` §6.6), writes the fields of
  the entry the user merged into under it, and for every other entry frees its
  name the same way, moves its join rows to the survivor with
  `rewriteLocalReferences` (shared with sync's reconciliation), tombstones it,
  and records an `id_aliases` row through `remapIdentity`. Dances in Recently
  deleted are re-pointed too. Undo restores the before-image, including the
  alias rows the remap collapsed, and is kept in memory only. It is refused,
  writing nothing, if a live row has taken an old name since.
- **A tag delete strips its join rows** from live and trashed dances and bumps
  them, then tombstones the tag (D-N2-7). So, unlike the repository's own
  delete above, bringing the tag back does not re-tag old dances. Author and
  source deletes keep their guard.

## Durability

- WAL mode; foreign keys ON; `PRAGMA quick_check` once per launch, after the first frame (advisory banner on failure).
- WAL and the busy timeout are set by `applyCompendiumSqliteSetup`, which
  **every** connection to the database file must run. Device Sync opens a
  second connection from its worker isolate, so both it and `openAppDatabase`
  pass it as their `DatabaseSetup`. Neither is a default: sqlite ships the
  rollback journal (under which a sync write blocks every app read) and a zero
  busy timeout (under which an app write landing during an inbound apply fails
  with "database is locked" rather than waiting). The same setup registers
  `cc_venue_key(text)`, the venue fold a typed-venue calling-history search
  compiles to, `cc_fold(text)`, the accent and case fold that meter, key,
  other-title and interpreter matches use, and `cc_ecd_set`, whether an
  English formation states what a search asks (see [search.md](search.md)); the
  shared test-database helpers and the core benchmarks pass it too, so those
  searches run there.
- All writes in transactions via repository layer; dance/program soft deletes
  purge after a configurable retention (default 30 days) via startup sweep,
  except for rows Device Sync has published: those are retained as tombstones
  indefinitely so peers keep the deletion evidence (`sync-spec.md` §3.1), and
  once expired are **blanked** as Permanently delete blanks them (next bullet),
  except that `existence_at` is left alone (a tie between tombstones takes the
  mark, `sync-spec.md` §6.4), and the records citing a dance are not rewritten
  (a cited dance keeps its title until nothing cites it); `sync-spec.md` §3.2
  gives the reasons. The
  other syncable kinds have no retention sweep: their tombstones stay.
- **Permanently delete** (Recently deleted) marks a dance or program with
  `deleted_at` = the unix epoch, then erases it, or, if it is published,
  **blanks** it: every content column is reset, its join rows, derived rows,
  `retained_sync_fields` row and `review_queue` rows are deleted, and
  `updated_at` is stamped after the
  content it replaces, so the blank body wins on peers too. Only the deletion
  record remains, and Recently deleted hides any row with the epoch mark
  (LIFE-2; maintainer decision 2026-10-29, round 2: hide and blank, no
  retirement). Program slots and related-dance links that cited a blanked dance
  get what a purge would leave them, and their owners are restamped. A startup
  sweep finishes every marked row whatever the retention setting, which also
  blanks rows marked by builds that predate blanking; being automatic and
  pre-sync, it leaves citers alone and a cited dance keeps its title. See
  `lib/src/storage/permanent_deletion.dart`.

  *Amended 2026-11-05:* the `review_queue` rows were added to what a blank
  deletes: every row about the record, and for a dance either side of a
  fresh-attach ambiguity pair. A conflict choice holds another device's whole
  version, so until then the content stayed on the device until a pass
  happened to drop the row, and for good once Device Sync was off. A program
  slot that another device added before its blank arrived still cites the
  blanked dance, because only the deleting device rewrites citers; the app
  shows that slot as "Deleted dance" rather than the placeholder title
  (maintainer decision Q-6, 2026-10-31, recorded in
  `docs/dev/audits/2026-10-behavior/maintainer-decisions-2026-10-30.md`). A program share
  sends such a slot as a purged-dance text slot reading "Deleted dance" and
  leaves the blank out, and the PDF's figure pages skip it (the maintainer's
  option (a) for follow-up row 49, 2026-11-05); the slot shape is archive
  v4's, so no archive key or version changes. A dance a
  retention sweep kept the title of, because a slot still cites it, is shown
  as any dance in Recently deleted.

### Migration safety (app-layer preflight)

Before the app opens the drift database it runs a preflight
(`app/lib/src/data/migration_guard.dart`). It first moves a database an earlier
build left in a legacy location into the database directory
(`relocateLegacyDatabase`, see Approach). It then reads the file's persisted
`PRAGMA user_version` — via a short-lived, WAL-aware `sqlite3` connection, not
by opening drift — and compares it to the running `kCompendiumSchemaVersion`:

- **Downgrade protection.** If the file's version is *higher* than the running
  schema (it was written by a newer build), the preflight refuses to open it and
  routes to the `AppBootstrap` error screen ("created by a newer version …
  Update the app, then reopen it"). drift is forward-only with no `onDowngrade`, so
  migrating such a file would silently stamp the version down and risk
  corruption; a belt-and-suspenders guard in `MigrationStrategy.onUpgrade`
  (`from > to` throws) backstops any open path that bypasses the preflight.
- **Schema floor.** If the file's version is *below* `kMinSupportedSchemaVersion`
  (its upgrade steps were retired), the preflight throws
  `DatabaseBelowFloorError`, which names the bridge release that can still
  migrate the file, and `AppBootstrap` renders a recovery screen with
  Back-Up-and-Reset / Reset and no Retry (issue #841). The same
  belt-and-suspenders guard in `onUpgrade` (`from < kMinSupportedSchemaVersion`
  throws) backstops any open path that bypasses the preflight; without it a
  below-floor file would run only the surviving steps and end up structurally
  wrong with no error at all.
- **Atomic upgrade.** drift runs `onUpgrade` with no transaction of its own and
  stamps `user_version` only after it returns, so `onUpgrade` runs every step
  inside a single `transaction()` (after the two refusal guards, which throw
  before any DDL). A failure anywhere in the body — an exception from a later
  step, a process death — rolls back to the pre-upgrade file, which the next
  launch migrates again from the start, instead of leaving earlier steps' DDL
  committed under the old stamp where the next open re-enters them and fails.
- **Backup-before-migrate.** If an upgrade is pending (file version < running),
  the preflight first checkpoints the WAL and copies the whole SQLite file to
  `<database directory>/db_backups/compendium.pre-v<from>-<UTC-timestamp>.sqlite.bak`,
  retaining the newest 5. This is a raw byte snapshot, distinct from the
  user-triggered JSON backup/restore (6.6/G.5): the JSON path is a *logical*
  export through the current-schema repositories and cannot run against a file
  that hasn't been migrated to that schema yet, whereas a byte copy is
  schema-agnostic and the highest-fidelity rollback for a botched migration.

  **A one-time repair still owed also snapshots** (UPGRADE-1). The marker-gated
  sweeps in `CompendiumRepositories.ensureMigrated` run after the preflight on
  every open, and several rewrite `figures_json` or shareable text in place
  without moving `user_version` — repairs ship as settings markers rather than
  schema bumps, because a stable PATCH release may not bump the schema. So the
  preflight also reads each sweep's completion marker
  (`CompendiumRepositories.oneTimeRepairMarkers`, raw `package:sqlite3`, before
  drift opens) and snapshots a file at the running version when any is absent,
  tombstoned or stale — including the shareable-text scope marker, so a
  privacy-registry change that widens the normalisation pass is covered. Such a
  snapshot is named `pre-v<running>` because no schema change is pending. A
  fully repaired file reads every marker as done and does not snapshot, so an
  ordinary launch costs one short raw read, plus two listings of `db_backups`
  for a pin to release (below). Markers that cannot be read at all
  are treated as owed, so the failure mode is an extra snapshot rather than a
  repair with none. Not covered: retries of recorded `normalisation_skips`
  entries, which are ordinary-use state that would snapshot on every launch,
  and `promoteRetainedSyncFields`, whose debt cannot be told from its rows
  without decoding them.

  **The first copy of a repair debt is pinned.** A repair that keeps failing
  meets the same debt on every launch and Retry, and snapshots each time.
  Sweeps commit separately (the derived rebuild in chunks), so with plain
  retention the copy from before the first attempt would be pruned after five
  more failed attempts, leaving only copies taken after some sweeps had
  committed. So the first snapshot taken while any repair is owed — on a
  repair-only launch or a schema bump — is written as
  `compendium.pre-v<from>-<UTC-timestamp>.pinned.sqlite.bak`, which pruning
  skips: at most one pinned copy beside the newest 5 ordinary ones. A later
  attempt never pins another while one exists, and a `db_backups` that exists
  but cannot be listed counts as holding one, so it never gathers a pin per
  launch. The pin is released as soon as the debt clears: by the app, in the
  same session, once `ensureMigrated` succeeds, and as a backstop by any
  preflight at the running version that owes no repair. The same-session
  release is what lets a later build that owes a *new* repair pin its own
  first copy rather than find the old pin still there; if that release fails
  (a file lock, say) and the next launch owes a new repair, the stale pin is
  kept and nothing new is pinned. Release renames the pinned copy into the
  ordinary rotation and stamps it with the current time, so it is the newest
  there and survives at least the next 4 snapshots instead of being pruned the
  moment its repair first completes, when a botched repair would first show.
  On a schema bump that owes no repair the preflight neither pins nor releases, so
  its retention is unchanged. A build at the same schema version that does not
  know a newer build's repair (an older PATCH, sideloaded) reads it as not
  owed and releases that build's pin. The pin lives only in the file name: no
  setting or column records it, so there is nothing to classify or to keep out
  of backups. Relocation moves a pinned copy with the other snapshots.

  Every snapshot is copied under a `.partial` name, flushed to disk, and
  renamed into place (retrying briefly, for a scanner holding the new file on
  Windows), so a copy cut short by a crash, force-quit or power loss never
  counts as a snapshot, least of all as a pin that nothing would replace; the
  next snapshot deletes such leftovers.

  **The copy is refused rather than taken incomplete.** The checkpoint pragma
  does not throw when another connection is in the way: a reader whose read
  transaction began before the newest commits stops it short of them, and it
  says so only in its result row (`busy` = 1). A byte copy of the main file
  would then silently lack those commits. So the preflight reads that row,
  retries for about 0.4 s, and treats a WAL still busy as a snapshot failure
  (below), never copying. A `busy` result whose WAL frames were all checkpointed
  (`log == checkpointed`) is accepted: TRUNCATE reports busy whenever it cannot
  reset the WAL, including for a reader that already sees every commit, and the
  main file is complete then. The checkpoint throws `SnapshotDatabaseInUse`,
  classified as `SnapshotFailureCause.databaseInUse` (the maintainer chose on
  2026-11-11 to add it in this change rather than a follow-up; the PR
  description records it), so the consent dialog and the terminal screen use
  their own copy, telling the user to close any other app that has the library
  open, instead of the generic advice to free up space or fix the backups
  folder; the below-floor reset flow appends the matching cause sentence. Only a
  checkpoint that stays incomplete is classified this way: another app holding a
  write or exclusive lock makes the pragma itself fail (`SQLITE_BUSY`), and a
  Windows sharing violation on the copy is an OS error with no in-use code, so
  both still reach the dialog as an unknown cause. Copying the `-wal` beside the
  main file instead was rejected: the two files are not copied atomically, the
  restore steps would have to carry both, and a writer could append between the
  two reads. No holder inside the app has been found: on launch the preflight
  runs before the app's drift connection opens and before sync starts; Retry
  closes the app's connection and disposes the sync coordinator first, which
  waits for any running pass, and a pass closes its isolate's own connection
  when it ends; and a second desktop instance hands off and exits before
  reaching the preflight. So the holder would be another process, such as a
  SQLite browser left open on the file.

  **If the snapshot fails, the preflight fails closed** (issue #442). A backup
  that cannot be written (disk full, unwritable `db_backups`, a checkpoint that
  fails or stays busy) previously logged and migrated anyway; it now instead
  surfaces a blocking consent dialog that explains the data-loss risk and names
  the likely cause (low storage / unwritable backups folder / another app has
  the library open, above). The user chooses **Quit** (the default — abort so
  they can free space, fix permissions, close the other app, or take a manual
  backup first) or **Proceed without a backup**. Without an explicit "proceed"
  the migration is aborted (`MigrationSnapshotAborted`, rendered on a
  non-retryable `AppBootstrap` screen, mirroring the downgrade guard) so a
  failed upgrade can never become an unrecoverable one. A successful snapshot is
  unchanged — no prompt.

  **Restoring a pre-migration snapshot:** quit the app, replace the live
  `compendium.sqlite` in the database directory (see Approach) with the chosen
  `.sqlite.bak` (renaming it back to `compendium.sqlite`), and relaunch. Because
  the snapshot is stamped at the older `user_version`, opening it with the build
  that created the backup migrates it forward again; if the migration itself was
  the problem, open it with the matching older app version instead. A
  repair-only snapshot lacks the repair's marker, so the same build runs the
  repair again on relaunch.

**The four terminal startup screens (amendment, 2026-10-30).** The downgrade,
below-floor, snapshot-aborted and relocation-blocked outcomes above each render
a terminal `AppBootstrap` screen. Every one offers **Copy details** and says
where to report the problem; none offers Retry or a "Check again". All but
below-floor also link to the Releases page. Below-floor instead links straight
to the bridge release on Windows, macOS and Linux, and on Android and iOS offers
a scrubbed copy to share and a guide to updating it on a computer. Copy details is the
error's type, typed discriminators (storage versions, the failure cause or
reason as an enum name, each conflicting copy's folder and size) and the stack
scrubbed by `CrashRedactor`; it never includes the error's own message, which
can carry a path or text from the database that just failed (CWE-209). The
reason for no re-run (maintainer decision R2-check-again, 2026-10-30): whatever
the caller does to clear the cause, the app has to be reopened afterwards, so
each screen's copy says to reopen it. A re-run could succeed for the last two
outcomes (the caller frees disk space, or moves a copy aside), so this was a
choice rather than a necessity; it was rejected to keep these screens strictly
terminal.
