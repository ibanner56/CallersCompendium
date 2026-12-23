# Implementation plan: Device Sync and the Athenaeum

*Execution companion to [ADR-004](../adr/004-device-sync-and-athenaeum.md),
[sync-spec.md](sync-spec.md) (normative behaviour) and [sync.md](sync.md)
(rationale). This document carries neither behaviour nor rationale: it says
**what to build, in what order, and what must not overlap**.*

## 1. Status

**ADR-004 is `Accepted`; S1's prerequisite is satisfied.** The maintainer's
ruling is recorded in the ADR.

**Every work unit W0–W18 has landed.** The engine, the client
(`app/lib/src/sync/`) and the Athenaeum server (`server/lib/src/`) are on
`main`, merged via #1328 and the per-unit PRs behind it, and Device Sync is
reachable from Settings ▸ Device Sync. **`.github/tracking/adr-004/units/` is
the per-unit record** — each unit's completion conditions, evidence and PRs live
there, and this document deliberately does not keep a second copy that would
drift from it.

What remains is the checkpoint side, not the build: **C6** (beta) and **C7**
(the ship gate) are outstanding. The checkpoint table below states what each
requires; C7 in particular needs the server deployed ahead of the client
release (S3).

Nothing below should be read as scheduling work that is already on `main`.
The unit cards are retained as the record of what each unit had to satisfy and
why — they are the contract a reviewer checks the landed code against, not a
queue.

*Amended 2026-09-23 (#1345): this section used to state that none of the sync
client, the server or the network code existed, which contradicted its own W13
card below and would have scheduled the creation of artefacts already on `main`
— the exact failure the sentence beside it warned about.*

The §3.1 schema migration shipped first, tracked as
[#898](https://github.com/ibanner56/CallersCompendium/issues/898) and delivered
by PRs #901 and #903, ahead of the ADR and deliberately — see *What must be
serialised*, **S6**. That unit shipped its *migration* cleanly but not its
*invariant*: §3.1's soft-delete join rule was violated in `main` when **W17**
was written, which is why W17 exists.

Three further units landed out of order, while this document was still in
review, each closing a repair issue raised by the review of this design. They
are called out here because their *order* is the part that is not inferable —
not because they are the only units that have landed:

| Landed | Closes | Unit |
| --- | --- | --- |
| #1115, #1330 | #1109 | **W15** — the privacy-policy amendment |
| #1118 and follow-up W17 ratchet work | #1110 | **W17** — the standing-invariant ratchets |
| #1119, #1124, #1137, #1143 | #1111, #1123 | **W18** — shareable-text normalisation |

All three are complete, as are the other sixteen; `.github/tracking/adr-004/`
carries each one's conditions and evidence.

**W18's final delta was corrective, not additive**, and that is the entry most
likely to be misread. Its card below records the delivered implementation and
the contract it satisfies. Its repository-backed completion is recorded
separately from W17's standing ownership of the routing gate.

Three live defects found while reviewing this plan were filed rather than folded
in, and all three have since been fixed on `main`: **#1016** (an archive
re-import resolving onto a tombstoned venue) by #1018, **#1020** (numeric custom
fields accepting `NaN` and `±Infinity`) by #1022, and **#1021** (import dedupe
missing NFD titles) by #1024. Each was a prerequisite for a §9 bucket here, so
each is now inherited rather than owed — but **only the instance is fixed, not
the class**, which is the whole argument for W17's ratchets: #1016 was a new
read that no list would have covered, and it was closed by adding one filter.

Where this document and the spec disagree, the spec governs. Where this document
and reality disagree, this document is wrong: it is a plan, and plans are the
first thing a programme falsifies.

## 2. How the work is described

Each unit below states five things, and the middle three are the point:

| Field | Meaning |
| --- | --- |
| **Serves** | The spec sections this unit is responsible for. Every implementable section is owned by exactly one unit; the *Coverage* table below is the check on that. |
| **Inherits** | What must already exist, and *what specifically* is consumed — not merely "comes after". |
| **Produces** | The artefact other units consume. If nothing consumes it, it is a leaf and can move freely. |
| **Unblocks** | The units that cannot start without this one's artefact. |
| **Done when** | The conformance bucket in [§9 of the spec](sync-spec.md) that must be green, plus any unit-specific gate. |

"Inherits" and "Unblocks" are the dependency graph. Read them, not the unit
numbers — the numbering is roughly execution order but two units with adjacent
numbers are often parallel, and one late unit (**W10**) is needed unusually
early.

## 3. The six contracts

Parallelism in this programme is gated by **contracts, not files**. Two units
can touch entirely disjoint paths and still collide, because both encode an
assumption about one of these six:

1. **Canonical JSON and the content hash** (§4.1, §4.2). Every hash-derived
   behaviour — the baseline, the manifest, delta sync, the merge
   discriminator — is wrong together if this is wrong. Frozen at **C1**.
2. **The generated allow-list** (§3.3, §7.2). One mapping, imported by the
   client serialiser *and* the server validator. This is the reason the server
   is Dart at all (ADR, *Why Dart for the server*): a second language means a
   second hand-maintained list, which is the drift the registry exists to end.
3. **The blob and manifest schemas** (§4.3, §4.4, §4.5).
4. **The non-content-addressed JSON shapes** — `GET /v1/store` and
   `POST /v1/blobs/missing` (§5.2), and since #1734 and #1747 the request body
   of `POST /v1/blobs/batch` and the results body of `PUT /v1/blobs/batch`,
   whose frame format is
   `packages/compendium_core/lib/src/sync/blob_batch_frames.dart`. These are
   the endpoints nothing *forced* into a schema, which is exactly why they were
   the last to get one.
5. **Sync-ID normalisation and header encoding** (§5.1, §8). Trim → NFC →
   locale-independent
   lowercase, applied identically by client and server before the HMAC — and
   then, on the wire, **base64url of the normalised UTF-8 bytes, unconditionally
   and with padding omitted**, because §8 permits code points RFC 6750's
   `b64token` grammar forbids and `dart:io` throws rather than sending them.
   Encoder and decoder are two halves of one contract for the same reason the
   normalisation is: they are split across W5 and W10, and a disagreement
   resolves one typed ID to two storage keys with no error on either side. The
   plan schedules **W5 and W10 in parallel from C1**, which absent a contract
   is two units independently implementing one algorithm with no file overlap
   — the exact configuration contracts exist to catch. The spec calls the
   divergence the
   nastiest failure in the HTTP contract *because it produces no error*: one ID
   the user typed resolves to two storage keys, and the second device sees a
   working sync of an empty store. This is the same argument that produced the
   generated allow-list, and it applies here for the same reason. The
   resolution is a **single shared definition, written by W5 and imported by
   W10**, carried by a narrow W5 → W10 edge covering the `id_key` derivation
   alone, so everything else in the two units still runs in parallel.
6. **`normalizeTitle`** (§6.10). Normative by reference since round 30,
   consumed by W8. A second implementation that agrees on lowercase ASCII and
   disagrees on a leading article merges records **silently**.

A unit that changes any of the six is **never** parallel with a unit that
consumes it, regardless of file overlap. A unit that merely consumes them is
parallel with anything else that only consumes them.

Contracts 5 and 6 were missing from this list until round 31, and both were
missing for the same reason: they are *shipped or specified elsewhere*, so they
did not look like something this programme decides. That is what makes them
dangerous. A contract does not stop being a contract because it was written
down in another document.

## 4. Work units

### Phase 0 — shipped

#### W0 · Schema migration

- **Serves** §3.1.
- **Inherits** nothing.
- **Produces** `updated_at`, `deleted_at` and `existence_at` across eight tables
  — twenty columns — and six entity-level hard deletes converted to tombstones.
- **Unblocks** everything. Nothing else in the programme changes the schema of
  an existing table.
- **Done when** merged — it is. #898 is the issue; PRs #901 and #903 closed it.

Its early landing is load-bearing rather than incidental, and the reasoning
matters for anyone tempted to treat the gap as wasted time: each device stamps
`updated_at` at *its own* migration time, so while those stamps survive, the
device that upgrades last wins every settings conflict on first sync. Real edits
overwrite migration stamps with meaningful ones. **The delay between W0 and
first sync is what repairs the ordering wart**, so it is a feature of the
schedule, not slack in it.

### Phase 1 — the shared contract (serial with respect to everything after it)

#### W1 · Canonical JSON and the content hash

- **Serves** §4.1, §4.2.
- **Inherits** W18's shared normalisation primitive and normalised-storage
  invariant. W18 in turn inherits W0's migrated storage foundation.
- **Produces** an RFC 8785 (JCS) canonicaliser; SHA-256 content hashing;
  rejection of NaN and ±Infinity; rejection of unpaired surrogates **checked on
  the string before encoding**; and the **golden vector corpus** that every
  later unit tests against, reusing W18's normalisation primitive rather than
  defining another one.
- **Unblocks** W3 and transitively everything below it.
- **Done when** the §9 *Wire format* bucket is green **except** the
  normalisation clauses W18 owns, including the imported RFC 8785 conformance
  vectors, a fractional `custom_field_values.value_num` agreeing across two
  independently written encoders, and the surrogate rejection firing before
  `utf8.encode` rather than after it. W1 also carries the **manifest nesting**
  clause of *Cross-kind identity*: the manifest is keyed kind-then-id, and a
  fixture holding a dance and a program with the same id round-trips both.

W1 consumes rather than owns the normalisation primitive. W18 delivered and
exported `normalizeShareableText`; W1's canonical corpus and conformance work
reuse that shared definition, while the serialiser still emits each string
**as stored**. A serialiser that normalised defensively on the way out would make
the wire bytes converge while the local database stayed NFD — so the
locally-created NFD test would pass, the write-path ratchet would have nothing
to catch, and §6.10's dedupe, which reads *stored* values, would keep failing.
Emitting stored bytes preserves the value of W18's already-delivered write-path
and backfill guarantees rather than creating a competing normalisation layer.

The golden corpus is the real deliverable. Code can be rewritten; the corpus is
what makes a rewrite safe, and what lets the server be built by someone who
never reads the client.

#### W2 · The generated allow-list

- **Serves** §3.3, §7.2 (the generation half; enforcement is W11).
- **Inherits** the existing privacy registry — `field_registry.dart`,
  `settings_registry.dart`. It adds no classifications and invents no list.
- **Produces** a generated `snake_case table.column` → bare camelCase mapping
  keyed by record kind; settings resolution routed through `classifySettingsKey`
  so prefix-declared keys resolve; and **fail-closed** behaviour — an
  unclassified key is treated as `deviceLocal` and never serialised.
- **Unblocks** W3 (client serialiser), W11 (server validator).
- **Done when** the bijection ratchet passes over real `encodeArchive`-shaped
  output, never a hand-written key string, **and the registry half of the §9
  *Classification* bucket is green** — `deviceLocal` is never serialised, as a
  property test over the registry that **must not be allowed to become
  vacuous**. A property test that silently enumerates nothing passes forever;
  assert the population it covered.

Expressed as an allow-list, never a denylist. A denylist admits every key the
lookup fails to resolve, and an unresolved settings key can hold unsaved dance
and program content — which is precisely what the editor-draft keys held until
#973.

#### W3 · Blob, settings-record and manifest codecs

- **Serves** §4.3, §4.4, §4.5.
- **Inherits** W1 (canonicalisation and hashing), W2 (which keys may appear).
- **Produces** encode/decode for the blob envelope and the manifest; `v`
  handling on read; hydration of the fields a record publishes but does not own
  (authorship and tags come from join rows, so the record's own row is not the
  whole of its serialised content).
- **Unblocks** W5, W6, W10.
- **Done when** a blob and a manifest round-trip byte-identically and the
  envelope's absent-versus-null rule is pinned by golden.

> **Checkpoint C1 — the wire format is frozen.** See *Checkpoints* below.

#### W18 · Text normalisation and sanitisation across write paths

- **Serves** §4.1 and §4.6 (each transform's every-write-path rule, and the
  one-time pass they share), and the NFC precondition §6.10 depends on.
- **Inherits** W0's migrated storage foundation. It touches no sync machinery.
- **Produces** the shared `normalizeShareableText` primitive — NFC
  normalisation composed with **`sanitizeImportedText` using
  `allowLineBreaks: true`** applied at every path that populates a `shareable`
  string, composed in the order §4.6 fixes — **sanitise, then NFC**, since the
  two do not commute and NFC-first leaves text decomposed — implemented at the
  **repository write choke point** each kind already
  funnels through rather than per-writer; a **one-time backfill migration**
  applying both transforms over existing rows that leaves `updated_at`,
  `existence_at` and `deleted_at` untouched, excludes record-identity columns
  (`settings.key`), detects collisions by **grouping on `(table, column,
  target)` before writing** rather than by catching the `UNIQUE` violation,
  **skips and reports** whole colliding groups without aborting, applies the
  same grouping to the **object keys inside a `shareable` settings value** and
  skips that settings key whole when two of its keys share a normalised target,
  and **rebuilds derived indexes if it wrote anything**; the
  `normalisation_skips` table (§3.2) — which **exists on `main` in schema v30
  and no longer carries the `target_value` column that §3.2 forbids, dropped
  by #1124**, so this is neither a `createTable` nor a column drop but a unit
  building on a table that is already correct — with its **retry on
  each open judged by
  both halves of the grouping test** — recorded-row grouping by
  `(table, column, target)` *and* live occupancy — its **retirement of entries
  whose row was hard-deleted**, which requires a **new lookup unfiltered by
  `deleted_at`** in all four in-scope repositories, since every existing
  `getById` there filters and would make a tombstone indistinguishable from a
  deleted row; a **primary key on `(table, column, record_id)`** with recording
  as an upsert; its restore-clears rule; and its second writer on the
  ordinary-edit carve-out. The completion marker MUST **record a
  fingerprint of the whole in-scope set — the columns *and* the settings-key
  classifications, exact keys and prefixes alike** — with the pass re-running
  whenever the live in-scope set **differs** from it. Recording columns alone
  fails in both directions: `settings.value_json` is `deviceLocal` at the
  column level, so reclassifying a key to `shareable` changes no column and the
  comparison never differs, leaving that key's existing values unbackfilled
  forever; and the live set already includes those decoded values, so comparing
  it against a column-only marker differs on every open and re-runs the pass
  every launch. The two sides of the comparison must be built from the same
  criteria — a comparison at open, **not** a migration
  hook, since reclassifying a column runs no migration, and inequality rather
  than containment, so a reclassify-out does not make the recorded set a
  high-water mark. That live set MUST be **derived by reflecting over the
  schema's column types intersected with `fieldClassifications`, with identity
  columns excluded via `Table.primaryKey`** and backed by its own ratchet,
  **plus the decoded values of every `shareable` settings key, walked
  recursively** — `settings.value_json` is `deviceLocal` at the column level, so
  a reflection over column classifications alone silently omits every settings
  value the allow-list does let travel, and the omission is invisible to a
  column-level coverage test because the column is correctly classified, since
  `DataClassification` carries no column type and a hand-list would disable the
  comparison at its input. All **three** scope criteria are mechanised, identity
  included: `_key` is classified `shareable`, so a literal string ∩ `shareable`
  set pulls in every id column and renames `settings.key` rather than repairing
  it, and the existing coverage test — which compares only `table.column` names
  — cannot catch that. **Every pass that rewrites a row** — the one-time pass
  *and retry* — MUST commit in **three steps**: rewrites, skips and the durable
  rebuild-owed flag in one transaction; the rebuild outside it, **followed by
  clearing the flag**; the completion marker last, for the one-time pass only.
  The clear belongs to the rebuild step and not to the marker, since retry
  writes no marker and would otherwise leave a rebuild owed that it had already
  performed. The flag's set and its clear MUST share one condition. A pass MAY
  narrow that condition — setting **no flag and running no rebuild** — only
  where a test shows no rewritten column feeds a derived index (`tags.name`,
  `custom_field_defs.key` and `difficulty_levels.label` feed neither FTS table),
  and MUST do both otherwise;
  skipping the rebuild while still setting the flag defers the same
  whole-library rebuild to the next app open. That flag MUST be the existing
  `derivedRebuildRequiredKey`, since the repair is performed by the generic
  pre-check that reads it and not by the sweep. Both writers of
  `normalisation_skips` MUST take their `(table, column)` spelling from
  **constants declared once and imported at all four sites** — built in #1348 as
  `NormalisationSkipColumn` and the `naturalKeyNormalisationColumns` list in
  `storage/database.dart`, which the one-time pass's grouping set is now derived
  from rather than re-typed; and a
  **structural** ratchet asserting that write paths route through the choke
  point — **written here and owned by W17 thereafter** (see the parallelism
  hazards): it asserts a standing property over every write path built after
  this unit, and W18 closes once its backfill has run, so leaving the ratchet
  with W18 parks a perpetual obligation on a unit that ends. The two transforms
  share the choke point, the backfill, the collision
  grouping and `normalisation_skips`, so they are one unit: splitting them makes
  two passes over the same rows and gives one table two owning units, which is
  the ambiguity W4's card exists to avoid.

**Most of this shipped in #1119 (closing #1111), and two parts of it shipped
wrong.** The write-path choke point, the backfill, the collision grouping, the
`normalisation_skips` table and the structural guards are on `main`, at schema
v30 since #1124. #1137 corrected the remaining composition-order violation and
versioned the repair marker so existing rows are revisited:

1. **The composition order was reversed.** `normalizeShareableText` now applies
   `NFC(sanitizeImportedText(value))`, the order specified in §4.6.
   The regression vector `e` + `U+200B` + `U+0301` becomes `U+00E9`, and the
   algorithm-versioned completion marker reruns the backfill for rows repaired
   by the former implementation.
2. **`target_value` had to go, and its classification was wrong.** §3.2
   holds that the table stores "no name, only the address of a row", and
   requires retry to re-derive the target from the live column. The v29 column
   stored the normalised value itself: `choreographer_repository.dart`
   passed `targetValue: name`, and `choreographers.name` is classified
   `DpvTerm.name` / `DataSubject.thirdParty` / `shareable`. The same value was
   classified in `normalisation_skips` as `DpvTerm.nonPersonal` /
   `DataSubject.none`, with the note "Local collision-repair bookkeeping". A
   third party's name does not stop being a third party's name because it was
   copied into a bookkeeping table. Dropping the column resolved both the
   contract violation and the misclassification at once, which is why it was
   preferred to reclassifying in place. **Filed as #1123, fixed on `main` by
   #1124 in schema v30**, so this unit no longer carries the migration — it is
   recorded here because the next such column will be found the same way.

**The classification ratchet did not catch (2), and could not.** It asserts
that every persisted field *has* an entry, not that the entry is *right* —
`normalisation_skips.target_value` was present and green for as long as it
existed. Presence is
mechanisable; correctness of the subject axis is a judgement, which is why
this repo's guidance asks for a stated reason in the `note` and why a note
naming the table rather than the value is the tell.
- **Unblocks** W1's canonical JSON and content-hash work, which reuses the
  shared normalisation primitive; W9's restore half (which must clear the state
  this unit owns),
  and **W17's write-path routing ratchet**, which asserts a property of the
  choke point this unit builds and therefore cannot be written first; otherwise
  nothing directly, but it **gates C1**: the *Wire format*
  bucket's locally-created-NFD vector, pre-existing-row vector, collision,
  idempotence and derived-rebuild clauses are all its, as is the write-path
  clause in *Write-path invariants*.
- **Done when** those clauses are green: a locally-created NFD title uploads as
  NFC, a row written before the normalising build is NFC after upgrade, the
  backfill is proved not to move any of the three stamps, a colliding local
  pair leaves both rows untouched and is reported while the pass completes, a
  tag and a choreographer sharing a name are both normalised, a recorded
  mutually-colliding pair survives re-open **still whole** rather than having
  one member written along iteration order, a retry does not raise against a
  row created after the skip was recorded, an entry whose row was hard-deleted
  is retired while one whose row was soft-deleted is not — proved through the
  unfiltered lookup, with the filtered accessor shown to retire both — a row
  recorded twice across an interrupted pass is still repairable, a
  *reclassified* column re-runs the pass with no migration involved, a column
  reclassified out and back in re-runs it too, a newly `shareable` column
  enters the live set with no list edited, a crash between the commit and the
  derived rebuild still leaves search matching the repaired rows **on the retry
  path as well as the one-time pass**, no primary key enters the live in-scope
  set, a retry that rebuilds leaves no rebuild owed, both writers spell
  `(table, column)` identically, a restore re-runs the pass,
  `normalisation_skips` survives an epoch reset and a detach, an ordinary edit
  to a blocked row succeeds when it leaves the value unchanged while a rename
  onto an occupied value is refused visibly, `settings.key` is untouched, a
  second run of the
  pass changes nothing, a row whose text the pass changed is still found by
  search, and the write-path ratchet catches a **newly added** writer that
  bypasses the choke point rather than a writer removed from a list; and, for
  the sanitiser specifically, a title containing `U+200B` typed into the editor
  is stored clean, a paragraph break in a notes field **survives** the pass, the
  inbound apply path is proved to leave a conforming peer's bytes
  byte-identical, and a row needing only sanitisation, a row needing only
  normalisation and a row needing both are each repaired by the one pass.

**This unit exists because the round-31 fix to §4.1 corrected the rule without
assigning the work it created.** Correcting a rule and leaving its
implementation unowned is a quieter version of not correcting it, because the
plan is what gets built from.

It is deliberately separate from W17 rather than folded in, though both own
standing properties. W17 ratchets invariants over code that already exists and
ships no migration; W18 touches every write surface in the app and carries a
**data** migration over user rows. Those are different risk classes, and a
checkpoint that gates them together tells you less than one that gates them
apart.

The backfill is the part worth not deferring. "Normalise on write" repairs a row
the next time it is written, and a library imported years ago and never edited
is never written again — so the population the rule was written for is precisely
the population it misses. §6.2 step 4 uploads exactly that library verbatim.

**The backfill is the first work in this programme that rewrites stored user
rows, and it should be planned as a migration rather than as a loop.** Three
constraints on it are non-obvious and each has a matching test above.

*It runs under an exception to invariant I1, and the exception is conditional.*
§6.5 permits a content change without a stamp bump only for an operation that is
content-derived — no clock, device identity or randomness — **and** whose every
cross-row dependency is enumerated in the spec and produces divergence that
surfaces under §6.3 rather than being silently resolved. This pass has exactly one such
dependency, the collision skip below. That is not a courtesy extended to the
pass; it is the reason it may leave stamps alone, and every other constraint
here exists to keep the condition true. The §6.5 proof obligation has two
halves, and the second is the one worth reading before writing the test:
running the pass twice over the same database proves nothing about a cross-row
read, because such a read is perfectly deterministic. The pass must also be run
over two databases containing the same row — one where the collision fires, one
where it does not.

*Normalising can collide, and the collision must be found before writing.*
`choreographers.name`, `tags.name`, `custom_field_defs.key` and
`difficulty_levels.label` are `UNIQUE`, so two rows differing only in Unicode
form collapse onto one string. §6.6 already
specifies this collision class for these exact columns — but only for the
**inbound apply** path, so an implementer building W18 in isolation will not
meet it. Compute every target value first, group by it, and skip whole groups
of more than one; do **not** implement this by catching the `UNIQUE` violation.
With try-and-catch the first row of a colliding pair writes successfully —
nothing holds the target yet — so one member is normalised and which one depends
on row order. The spec requires both to be left alone. Grouping must include
soft-deleted rows: soft delete is an `UPDATE` and none of the four `UNIQUE`
indexes is filtered on `deleted_at`, so a tombstone occupies its natural key and
can block a live row.

The pass does not merge. Merging would be a judgement about whether two
similar names are one entity, and a user making that judgement differently on
two devices produces exactly the divergence I1 orders — which would disqualify
the pass from the exemption it depends on.

*Group on `(table, column, target)`, never on the target alone.* The in-scope
rows span four tables with four independent `UNIQUE` indexes, so a tag and a
choreographer named `José` do not collide. Grouping on the value alone skips
both of them **permanently**, because unlike a genuine collision a cross-table
one never stops colliding and retry can never clear it.

*Skips are recorded and retried; they are not final.* This adds a table —
`normalisation_skips (table, column, record_id)` — which is classified in §3.2
and must be created with its classification in the same PR, or the coverage
ratchet fails. Re-attempt the recorded rows on each open. This is the whole of
the tombstone answer: a blocked row unblocks when the row occupying its target
is renamed or deleted, when a blocking tombstone is purged, or when
reconciliation renames one side, and the next open finishes the job. Without
retry a live row can be left un-normalised forever by a tombstone the user
cannot see or list. A later ordinary edit to a blocked row must **not** fail —
store the value un-normalised and record the skip; that carve-out is the
table's second writer.

*Retry runs the same grouping test as the initial pass, re-derived from live
state — both halves of it.* Write a recorded row only when no other recorded row
in the same `(table, column)` currently derives the same target **and** the live
`UNIQUE` column holds no occupant other than the row itself. Implementing either
half alone is a defect, and they fail in opposite directions.

Live occupancy alone splits a mutually-colliding pair: if `A` and `C` are
recorded together, both NFD and both deriving `T`, then neither occupies `T`, so
whichever row the retry loop reaches first is written and the second is then
blocked by it. The pair the initial pass deliberately left whole comes apart
along an iteration order nothing specifies, and two devices can normalise
opposite members. Recorded grouping alone raises: if an unrelated `D` later
takes `T` in NFC — which succeeds, since `A` and `C` still hold un-normalised
bytes — then renaming `C` leaves `A` a singleton by grouping, and the retry
writes `A` straight into `D`. This is why an entry stores only the row's
address: the target and the group are both snapshots, and each must be
re-derived on every attempt.

*Retire an entry whose row was hard-deleted — in the retry loop, not in the
delete paths.* `ImportPipeline.undo` already hard-deletes choreographers
(`delete(id, permanent: true)`), so an entry can outlive its row, at which point
it can never be written, never clears, and gives retry nothing to recompute
from. The table is polymorphic, so `ON DELETE CASCADE` is unavailable; putting
the retirement in retry makes it self-healing rather than an obligation on every
present and future delete path. Do **not** retire on soft delete: a tombstone
still occupies the key, so the repair is still owed and still blocked.

*Use the unfiltered lookup, not the accessor you will reach for.* It did not
exist when this card was written; the retry loop in
`packages/compendium_core/lib/src/storage/repositories/repositories.dart` now
reads rows by id itself (`_retireMissingNormalisationSkips`,
`_retryRecordedNaturalKeys`). Telling a tombstone from a hard-deleted row needs
a read that ignores `deleted_at`, and all four in-scope repositories filter:
`ChoreographerRepository.getById`, `TagRepository.getById`,
`CustomFieldDefRepository.getById` and `DifficultyLevelRepository.getById` each
`where` on `deletedAt.isNull()`, and none
takes an `includeDeleted` parameter. Both states come back `null`, so the
natural implementation retires the entries the spec forbids retiring and drops
owed repairs with no error anywhere. `DanceRepository.getById` *does* take
`includeDeleted` (`DanceRepository.getById`), which makes the pattern look
uniform when it is not. The same lookup serves retry's value read, since a
recorded row may legitimately be a tombstone. Three outcomes, not two: live,
tombstoned, absent.

*Make recording an upsert and give the table a primary key on
`(table, column, record_id)`.* The pass writes skips and marker in one
transaction, so an interruption re-runs it from the start rather than resuming;
without a key that re-run inserts a second entry for the same row, and a
duplicate is self-blocking — condition (a) sees "another recorded row deriving
this target" and the row is blocked forever against its own twin.

*Commit in three steps, and copy `_backfillChainHandIfNeeded` rather than the
simpler sweeps.* Rewrites, skips and a durable rebuild-owed flag go in one
transaction; `runDerivedRebuild` runs outside it, and the flag is cleared once
that returns; the completion marker is written last, for the one-time pass
only. The clear belongs with the rebuild and not with the marker, because retry
writes no marker. The shape matters
because a crash in the gap is otherwise permanent rather than transient: the
marker would assert the scan is done, every later pass writes nothing, and "a
pass that wrote nothing MUST NOT rebuild" then forbids the repair — leaving
full-text and substring search silently not matching the rows the pass just
fixed. `repositories.dart` already does exactly this (`_backfillChainHandIfNeeded`,
with the owed-rebuild check at the top of `_runMigration`); the sweeps
`_runMigration` calls that run no derived rebuild, such as
`_repairPurgeCorruptionIfNeeded`, are the ones with no derived data to rebuild,
and copying those here is the mistake.

Two details of that shape are easy to drop and carry the whole guarantee. The
flag must be **the existing `derivedRebuildRequiredKey`**, not one private to
this unit, because the repair is not performed by the sweep that sets it — it is
performed by an unconditional check at the top of the migration path that runs
before any sweep, and a private flag nobody else reads is inert. And the
obligation is on **any pass that writes a row, retry included**, not on the
one-time pass: retry never writes the completion marker, so a rule shaped around
step 3 would skip it, while retry is the path that runs forever and is therefore
the likelier one to be interrupted. The reference implementation keys the flag
off `rewroteAny` (in `_backfillChainHandIfNeeded`) rather than off a lifecycle
for exactly this reason, and says so in a comment there. The same applies to
the *clear*: it goes with the rebuild (in `_backfillChainHandIfNeeded`), not
with the marker, or retry rebuilds and then
leaves the flag standing for the next open to honour with a second
whole-library recomputation.

*Compare in-scope sets at open; do not hang the re-run off a migration.* The
marker records a fingerprint of what the scan covered — the columns **and** the
`shareable` settings classifications — and the pass re-runs when the live
in-scope set **differs** from it. Both halves are needed because the write
path's obligation follows the value, not the column: `settings.value_json` is
`deviceLocal`, so a column-only marker never covers a settings value and
reclassifying a key to `shareable` trips no re-run at all. A migration hook
looks equivalent and is not: reclassifying a column to `shareable` is an edit
to a map entry in `field_registry.dart`, with no schema change, no version bump
and no migration step, so a migration-gated guard is vacuously satisfied for
one of the two triggers it exists to catch. Compare with **inequality**, not
containment: a removal shrinks the live set, containment would pass it
silently, and the recorded set would become a high-water mark that never
notices the same column coming back — after an interval in which its rows
accrued NFD unnormalised and unrecorded. And derive the live set by reflecting
over the schema's column types intersected with `fieldClassifications`:
`DataClassification` has no column-type field, so "string" is a schema fact,
and hand-enumerating it means a newly `shareable` column never enters the live
set and the comparison never fires — disabling this safety net through its own
input. Exclude identity by reflection as well, through `Table.primaryKey`: the
scope is *string, `shareable`, and not identity*, and mechanising two of the
three is worse than mechanising none, because `_key` is itself classified
`shareable`. A literal string ∩ `shareable` set therefore contains every id
column in the schema, and normalising `settings.key` renames records rather
than repairing them. Budget a ratchet that asserts the derived set, not one
shaped like the coverage test: that test compares `table.column` names for
presence and staleness and would pass unchanged with every primary key leaked
into the scan.

*Generate the `(table, column)` spelling; do not write it twice.* The pass and
the write-path carve-out are separate writers, and retry correlates their
entries by grouping on those two strings. Two spellings of the same column —
the registry's `'choreographers.name'` against a Dart accessor name — never
group, so condition (a) stops correlating and collision detection degrades with
nothing raised. §3.3 already demands a generated, test-proven mapping for the
identical registry-versus-code mismatch. The source did not exist when this was
written: the registry's identifiers are inline string literals used as map keys.
#1390 (closing #1348) declared the constants once, as `NormalisationSkipColumn`
and `naturalKeyNormalisationColumns` in
`packages/compendium_core/lib/src/storage/database.dart`, and the pass and the
four natural-key repositories' carve-outs import them.

*Expect the rebuild to be blunter than the repair.* `runDerivedRebuild` is the
only whole-library rebuild routine there is (the others,
`reindexDancesUsingUserFigure`, `reindexDancesHoldingCustomFields` and
`reindexDerived`, each serve a chosen set of dances), and it clears and repopulates the dance FTS and figure tables for
the whole library. Its indexed columns reach `choreographers`
through resolved author names, but neither `tags.name` nor `custom_field_defs`
keys appear in either FTS schema — so a tag-only repair, the likeliest kind,
pays a full recomputation for indexes that did not change. The spec permits
skipping the flag and the rebuild together where a test proves no rewritten
column feeds an index, and requires both otherwise. If that permission is taken,
do not try to reflect the mapping out of the schema — no schema records that
`authors` comes from `choreographers.name`, and the indexed row is assembled by
hand across joins. Declare the mapping once and check it by observing a rebuild:
seed a marker per in-scope column and assert which markers reach indexed
columns. The drift that matters needs no schema change at all.

*`normalisation_skips` does not clear with the baseline.* Its neighbours
`id_aliases` and `review_queue` do, and copying them is the expected mistake: a
`UNIQUE` collision between two Unicode forms is a fact about this library, not
about a store, so it survives an epoch reset and a detach. Clearing it on a
`409` drops every owed repair while the completion marker still says the scan
finished. Restore is the one event that clears the whole table — along with the
marker, because a restore brings in rows the scan never saw and no per-entry
revalidation can discover them.

That is a statement about clearing the table *wholesale*, not about entries.
Individual entries are discharged all the time and must be: the pass and its
retry remove an entry once its row holds its target, and the retire-missing
sweep removes one whose row was hard-deleted. Reading this paragraph as "only a
restore ever removes a row from this table" is how #1346 shipped — with no entry
ever cleared, so one recorded collision turned the one-time pass into a
full-library scan on every launch.

*The pass must be total, not all-or-nothing.* The existing one-time sweeps in
`repositories.dart` write their completion marker only after the whole pass
succeeds, so a throwing row is retried from scratch on every launch and the
sweep never completes. Skip-on-collision is what makes that idiom safe here:
nothing raises, so there is nothing to retry into. Re-running is a no-op. Note
the marker records that a *scan* completed; the recorded skip groups are a
separate, retried set, so the two coexist rather than conflicting.

*`settings.key` is in scope by classification and must be excluded by hand.* It
is a `shareable` string column, so "every `shareable` string column" reaches it,
but §4.4 makes it the settings record's id — normalising it would rename the
record. Harmless today, since settings keys are ASCII app constants, and that is
exactly why it will not be noticed.

*Derived indexes are maintained by the repository layer, not by SQLite.*
`dance_fts` and `dance_substring_fts` hold literal text written on each
repository write; a bulk `UPDATE` that bypasses that layer leaves them holding
pre-normalisation text and search silently stops matching. Call
`runDerivedRebuild()` when the pass wrote something. The nearby precedent is
`_normaliseInversePairMoveIdsIfNeeded`, which gates its rebuild on
`!alreadyRebuilt || rewroteAny` rather than calling it unconditionally, and a
second call site in the same file gates on a rewrite count alone; follow the
rewrite-gated shape. A retry pass in which every recorded row is still blocked
writes nothing and must not rebuild. `runDerivedRebuild()` rebuilds derived
tables only, so it touches none of the three stamps and composes with the rule
above.

**Sizing note for the first sync after this unit ships.** The pass changes
content without moving `updated_at`, so on the first device to upgrade *every*
never-edited non-ASCII record becomes an equal-`updatedAt` difference against a
peer that has not upgraded yet. §10 treats ties as an occasional edge case; here
they arrive in a batch whose size is the user's non-ASCII library. They are
settled by §6.3's tie rule like any other, so this is a UX volume question — it
must not become a prompt per record — rather than a correctness one.

**#1021 is no longer this unit's first act.** It was fixed on `main` by #1024
while this plan was being written, so the red-run instruction that stood here
does not apply. What remains is narrower than it was, and is no longer a first
implementation: #1024 repaired *comparison* in the import dedupe path, and #1119
then added `normalizeShareableText` on every repository write path **and the
one-time backfill**, so stored values **are** normalised today. What remained
was corrective: the helper #1119 shipped composed the two transforms in the
order §4.6 rules out, so the backfill had to be *re-run* — its completion marker
invalidated, as this card's opening requires — rather than written. Scheduling a
new backfill instead would have left the marker standing and repaired nothing.
#1137 fixed the order and versioned the marker, so the backfill ran again.

### Phase 2 — client foundation and server core, in parallel

#### W4 · Sync-local tables

- **Serves** §3.2.
- **Inherits** W0 (the migration is the only change to *existing* tables; these
  are new ones).
- **Produces** `baseline`, `id_aliases`, `pending_deletions`, `review_queue`,
  `published_records` — **with their classifications in the same PR**, or the
  coverage ratchet fails the build. Note the split classification:
  `pending_deletions.tombstone_blob` is `shareable` while the rest of that table
  is `deviceScoped`, because it is retransmitted record content rather than
  device bookkeeping.
- **Unblocks** W6, W7, W8, W9, W14.
- **Done when** the ratchet is green and each table's lifecycle is tested,
  including the three that differ: `pending_deletions` survives an epoch reset,
  clears on detach, and is revalidated against restored data after a restore;
  `published_records` clears on *nothing*; the rest clear with the baseline. W4
  also carries the **baseline** clause of *Cross-kind identity*: an entry is
  addressed by `(kind, record_id)`, so the same fixture keeps two entries rather
  than one. `normalisation_skips` is **not** W4's — it is created and
  lifecycle-tested by W18, which is why "the rest clear with the baseline" is
  true here. Read without that carve-out the sentence is exactly the mistake
  §3.2's lifecycle paragraph warns against, so do not extend this unit to the
  new table by analogy.

`published_records` is the one to get right, because its whole purpose is to
resist the intuitive rule. It records that a record was selected for publication,
marked before any upload. Peers may have fetched it, and no local action can
retract that, so detach, epoch reset and restore all leave
it alone. Clearing it on detach converts "the deletion sticks" into "the
deletion silently reverts".

#### W5 · Sync ID, request addressing and the HTTP client

- **Serves** §5.1, §5.2, §5.3 (client half), §8.
- **Inherits** W3 (what it sends and receives).
- **Produces** diceware generation over the EFF long wordlist; the client-side
  strength **warning**; the structural rule and the **normalisation applied
  before the HMAC** (trim → NFC → locale-independent lowercase), written
  **once** as the shared definition W10 imports rather than reimplements, per
  contract 5; the **base64url sync-ID header encoding** applied unconditionally to
  every sync ID, which is what makes a non-English ID transmissible at all —
  `dart:io` throws `FormatException` on a raw header value carrying any code
  unit outside ASCII 32–127 — `café` throws, not only CJK — so the failure is a
  local exception rather than a rejected request; the ID sent in the
  `Authorization` header (`Bearer` scheme) and never in a URL; and typed
  status handling — a first-time missing store is distinct from a previously successful ID whose store disappeared,
  and neither outcome creates a store; a **stale-epoch `409` from a manifest
  `PUT`** forces fresh attach, while a `409` from a *pairing* `POST /v1/store`
  is reported and stops and is never joined — on the §6.3 step 1 replacement
  path the only possible creator is another holder of this device's own sync
  ID, so there a `409` is adopted and fresh-attached instead; `422` is surfaced
  and **never retried**; `429` honours `Retry-After`.

  W5 also owns **`sync_id` and `sync_device_id` as persisted settings keys, with
  their classifications** — `storeAddress` and `protocolIdentifier` — and
  therefore owns **adding those two members to `EgressClass`**. ADR-004 and spec
  §3.3 specify both classes; neither was in the Dart enum when this card was
  written, deliberately, because
  a member with no registry entry is a member no ratchet exercises. Assigning
  them here lands each member in the same change as its first entry, and keeps
  both in one unit rather than splitting an enum edit across two. W5 landed
  both.

  That this needed saying at all is the point: those two keys are the only
  persisted values in the feature whose classification is neither `shareable`
  nor `deviceScoped`, and no unit's card named them, so the coverage ratchet's
  "classified in the PR that adds it" rule had nothing to bind to. This is my
  assignment, not a ruling.

  W5 MUST also add both keys to **`kBackupSettingsDenylist`** (spec §6.1). The
  backup filter is opt-out — everything not denylisted is content a restore
  replaces — so classifying them is not enough, and #923 settled that
  non-`shareable` does not imply backup-excluded here. A restored
  `sync_device_id` would give two devices one manifest; a restored `sync_id`
  would put a store address in a plaintext file, attaching whatever device
  restores it to that store.
- **Unblocks** W6, W8, W13, and **W10 for the sync-ID normalisation definition
  only** (contract 5).
- **Done when** the ID bound cases pass (one code point over rejected, at the
  bound accepted), a client/server `id_key` agreement test passes under
  differing whitespace and Unicode form, **a non-ASCII sync ID produces a
  request that is actually issued** — asserted on the request, not on sync
  succeeding, since the naive implementation throws before the socket is touched
  — **and an all-ASCII ID and the base64url of that same ID resolve to two
  different stores**, which is what pins the encoding as unconditional, **and a
  `302` to a foreign https host is refused with no request carrying the sync
  ID issued**, as are a server presenting an untrusted certificate, a
  `localhost`-prefixed public host such as `localhost.example.com`, **and the
  loopback addresses `http://[::1]` and `http://127.0.0.2`** (§9 *Client isolate
  and robustness*). Those last two are separate cases on purpose: a prefix test
  and a loopback-*range* test are different wrong implementations, and each
  passes the other's test. Certificate verification MUST have no disable switch,
  and the loopback exemption MUST be an exact host match — both are rules about
  who is on the other end of the connection, which the scheme string does not
  constrain. The *standing* half of the certificate rule — that no escape hatch
  is ever added — belongs to W17, not here; this unit owns only the behaviour,
  which a debug flag defaulting to off would satisfy. A previously used store
  returning `404` MUST produce a replacement-required result and MUST NOT issue
  `POST`; mutating that path back to automatic creation makes the test fail.

The strength score **warns and never blocks**, here or anywhere else, and is
computed over the **normalised** ID rather than the string as typed — an
estimator run on the raw form credits case and Unicode differences that
normalisation collapses, and so reports a strength the ID does not
have. Blocking has no safe home: the ID *is* the store address, joining means
typing an existing one, and a newer client with a stricter estimator locks a
user out of an ID an older client accepted, exactly as a stricter server would.
This unit inherits the rule and not its original third leg: spec §5.2 now splits
creation onto `POST /v1/store`, so the server *can* tell creating from joining
and a server-side floor is buildable. It is still not built. Maintainer's
ruling, re-affirmed after the split; spec §8 carries the re-derivation.

#### W10 · Athenaeum core — storage, endpoints, limits

- **Serves** §7.1, §5.1–§5.4 (server half), §8 (server half — the structural
  sync-ID rule and its `403`, and the prohibition on the server running its own
  strength estimator, which now follows from the score blocking nowhere at
  all).
- **Inherits** W3 (schemas), and **W5 for the sync-ID normalisation and
  header-encoding definitions only** (contract 5).

  That second edge is narrow by design — it gates the `id_key` derivation and
  nothing else, so the rest of this unit still runs beside W5 from C1, exactly
  as the schedule intends. It is declared because the rule above forbids a
  consumer running parallel with the producer of a contract, and contract 5's
  resolution makes W5 that producer; left undeclared, the two units sit in
  precisely the configuration that contract exists to prevent while reading as
  though nothing connected them. W2 is deliberately not an edge here: it
  arrives later, via W11, so it constrains that unit and not this one.
- **Produces** the Dart + `shelf` service; `HMAC-SHA256(pepper, syncID)` storage
  keying, with the pepper in configuration, **generated per deployment at 256
  bits or more from a CSPRNG, with no built-in or default value and a refusal
  to start when it is unset** — a shipped constant is public in a self-hostable
  server and reduces the key to the bare hash §8's advisory strength ruling
  assumes it is not — and **no version scheme** — the spec
  specifies none, and §10 records pepper rotation as an unresolved limitation
  whose proposed answer is versioned lazy re-keying, so building versioning here
  would implement a resolution the design has not adopted, with no schema column
  and no conformance case behind it; the store, manifest and blob endpoints,
  **including `POST /v1/store` as a separate creation call that `GET` never
  performs**; strong quoted `ETag` equal to the manifest content hash, with
  `If-None-Match`; permissive `Content-Type` handling; **base64url sync-ID
  decoding that rejects malformed input with `401` rather than repairing it —
  never `U+FFFD` substitution, which maps distinct IDs onto one store**; **the
  failed store-resolution limits, per-IP and server-wide**, counting all four of
  §5.4's outcomes rather than `401` alone — counting only `401` leaves a
  structurally valid guess costing nothing — scoped so that a request resolving
  an existing store still succeeds while the budget is saturated. **Neither
  limit is §8's enumeration bound, and W10 MUST NOT be tested as though it
  were**: that scoping is exactly what makes a shed guess an answered guess, so
  the limits buy visibility and load control while entropy carries the bound;
  the **separate server-wide cap on store creations**, which bounds stored rows
  rather than guessing and must not share the failure budget; and **every limit
  enforced before allocation**, streaming-abort style.
- **Unblocks** W11, W12, W16 — and, critically, **W6**.
- **Done when** the loopback round trip at **C2** passes, and the
  store-lifecycle half of §9 *Client isolate and robustness* is green, together
  with §9's *Server* cases for the endpoint split: `GET /v1/store` for an
  unknown store is `404` and creates nothing; every `POST /v1/store` returning
  `201` mints an epoch no peer has seen (mutation: derive it from the `id_key`,
  so a `DELETE` and recreate reproduces it and nobody fresh-attaches); a `POST`
  against a store that already exists is `409` and mints nothing; concurrent
  creators observe one epoch; a stale-epoch manifest `PUT` is `409` and does not
  land; a blob `PUT` not hashing to its path segment is rejected, and a `PUT` to
  an existing hash neither replaces the bytes nor refreshes `uploaded_at`. The
  budget cases are part of this gate rather than W12's, because the counting
  rule is a protocol obligation rather than an operational tuning knob: all four
  failure outcomes increment the counter, successes do not, and creation is
  capped separately. They are not §8's bound — §8 rests on entropy — but a
  counter that misses three of the four outcomes stops showing an attack in
  progress. Plus the §8 server case: a structurally valid but *weak* user-chosen
  ID is **accepted** (mutation: re-run the client's estimator server-side, which
  is the lockout — and note the split makes this mutation *buildable*, where
  previously it had no endpoint to live on). Blob and manifest paths are
  namespaced by **epoch** as well as `id_key`, so a wipe or a sweep still
  deleting an old incarnation cannot remove content uploaded into its successor
  (mutation: key on `id_key` alone and interleave a `DELETE /v1/store` with the
  recreating `POST`).

**This unit is numbered late and is scheduled early by maintainer decision.** It is the cheaper
half of the programme and it is the *test fixture* for the expensive half: a
merge engine developed against a mock server is a merge engine whose first
contact with the real contract happens at the end. Start W10 at C1, after the
shared W5 sync-ID encoding definition it needs, and treat "the client team has a real
server to run against" as the point of it rather than a side effect.

#### W13 · Settings blade, pairing, triggers and user-facing obligations

- **Serves** §6.1, §6.12, §6.13, §6.14.
- **Inherits** W5 for the ID, endpoint and typed missing-store outcomes, and
  **W6 + W9 for the
  `sync_exclude_imports` filter alone** — that clause acts on the publish set
  and needs §6.9's citation closure, so it is the one part of this unit that
  cannot be built against a fake engine. The blade, pairing, triggers, status
  surface and the §6.13 hint can, from C1 onward. It also inherits **W8 for the
  attach-completion report and confirmed replacement attach**.
- **Produces** the top-level Settings blade; **off on every installation until
  the user turns it on, with no sync-related network call while off**; the
  pairing flow, which must work for a user reading an ID aloud over the phone;
  an explicit offer to export a backup before first connection, with no
  automatic export on either acceptance or refusal;
  *Sync only on Wi-Fi* defaulting to on, with a manual attempt on a metered
  connection naming the setting; the status surface;
  **`sync_exclude_imports`** and the publish-set filter it drives, including the
  §6.9 citation closure that keeps a cited imported dance published and the
  upload-only scope that keeps it convergent; and the **partial-venue hint** of
  §6.13, derived on read and naming the local-only fields; and the six
  **§6.14 user-visible obligations**, each at the moment it is about — sharing
  is not collaboration where a second person can be added, no-recovery and
  no-revocation in the pairing flow, not-a-backup wherever success is reported,
  the approaching-expiry warning, explicit create-or-connect choice, and an
  explanation that a previously used missing collection may have expired or
  been removed followed by confirmation before replacement.
- **Unblocks** nothing. It is a leaf, which is what keeps it parallel with
  everything except the two engine clauses it inherits.

The W8 edge is narrow in the same sense as this document's other narrow edges:
W8 produces the after-the-fact duplicate count and this unit owns the surfaces
that show it, so the edge gates the report and not the blade. Without it the two
halves of one screen are scheduled independently. **The report is not scoped to
pairing**, which this document originally scheduled it as: ADR-004 names the
count as the mitigation for a merge the user is never shown, and a fresh attach
also happens after a confirmed replacement, on a stale-epoch auto-join, and on
the deferred continuation of a pairing pass the §6.12 gate suppressed — none of
which has a pairing dialog to put it in. The status surface carries it for all
of them (issue #1350); the pairing dialog remains the immediate report for the
one path that has one.
- **Done when** the enablement test proves the no-network-call property, not
  merely that the toggle renders, **and** the §9 *User-visible sync obligations*
  bucket is green — both `sync_exclude_imports` clauses (a cited imported dance
  stays published; a second pass makes no further request for a peer's imported
  dance), the hint's field-naming clause, and all six §6.14 obligations —
  including that not-a-backup appears on the **status surface** and not only in
  the pairing flow. Cancellation of replacement performs no `POST` and leaves
  the decision available; confirmation creates once. The pre-connection backup
  offer is user-initiated and neither choice silently exports.

**Delivery shape and placement (maintainer direction).** W13 is delivered as
three dependency-ordered PRs, each owned by this unit: enablement and status
(keys, classification, backup denylist, no-network gate, trigger policy, status
surface); pairing and the §6.14 pairing-time obligations; and the
`sync_exclude_imports` publish filter with the §6.13 hint. The
user-visible configuration first shipped in the **Experimental** settings pane
rather than a new top-level pane: a deliberate, temporary departure from spec
§6.1's "top-level Settings blade" that changed presentation only, leaving every
normative MUST unchanged. It has since been promoted: Device Sync is its own
Settings section (between Defaults and Updates), as §6.1 asks.

All three PRs are complete: #1331 (enablement/status), #1332 (pairing/
disclosures/replacement), and the `sync_exclude_imports` filter and §6.13
hint. The filter withholds an imported dance from a device's own manifest
only when it is not reachable, directly or transitively, from any record
published independently of the filter (a non-imported dance, a program, or
any other kind), walking citation edges forward from those roots — the
reverse direction of `syncQuarantineClosure`'s dependents walk. This means an
imported-only citation chain or cycle with no outside citer is withheld in
full rather than only at its root, since none of its members is ever reached
from a root. A tombstone is exempt regardless of provenance, since soft
deletion leaves the dance's provenance row in place and deletion is not an
upload-budget decision. Computed once per
[`CompendiumSyncStorage.snapshot`](../../packages/compendium_core/lib/src/sync/sync_storage.dart)
call and applied to `publication` only — `local` (inbound merge comparison)
is untouched, which is also why a peer's imported dance is still applied
and why a second pass does not re-request it: that convergence is ordinary
W6 baseline behavior, already covered by W6's own test suite, and
structurally unreachable by a filter that only ever nulls an entry in
`publication`.

Its settings keys are themselves `deviceScoped` and MUST NOT sync — a sync
feature whose configuration syncs is a loop. That holds for this unit's keys;
it is **not** true of every key the feature introduces. `sync_device_id` is
`protocolIdentifier` and `sync_id` is `storeAddress` (spec §6.1, §3.3):
both travel on every request, and a card that called them `deviceScoped` would
classify the store address as never-transmittable while the protocol
requires it. Those two belong to W5, not here.

**MUST NOT sync is only half of it: this unit's keys must also not travel in a
backup** (spec §6.1). The two exclusions are enforced by different mechanisms —
the sync side by classification, the backup side by `kBackupSettingsDenylist`,
which is opt-out and is deliberately not derived from `EgressClass` (#923) — so
a non-shareable key can satisfy the first and fail the second. This unit MUST
add `sync_enabled`, the endpoint and every other key it adds to the denylist,
and its enablement test MUST cover restore as well as first run: restoring a
backup taken on a syncing device leaves sync off and makes no network call.

#### W14 · A kind-agnostic review surface

- **Serves** the review-queue surface required by §3.2.
- **Inherits** W4 (`review_queue` is the storage this reviews) and W7 (the
  production queue and collision machinery).
- **Produces** a generic queue list. **No per-kind editors are required**, which
  is the scope control on this unit. Mutating **merge** and **keep both**
  actions are exposed for the §6.6 baseline-absence tombstone reason, the §6.6
  **step-1** natural-key rename collisions (both the ordinary and the
  shipped-difficulty variant), and W8's live-dance choreography ambiguity.
  Other current or future reasons remain visible as retained/unsupported rows
  with no mutating action. Two exceptions came with #1527: a record whose
  versions conflict (§6.6, *Conflict choices*) is actionable on a surface of its
  own, and the bookkeeping rows that record such a choice are not listed. For the four `UNIQUE` natural-key kinds, resolving **keep both** MUST
  rename a live row before the counterpart record is applied: the surviving
  local row for a tombstone (§6.6 step 2), and the row that *holds the
  colliding name* for a step-1 collision — which is `counterpart_id` there, not
  `record_id`, because a step-1 row stores the candidate under `record_id`. A
  W8 dance ambiguity's **keep both** similarly renames the local live dance.
  The index is not filtered on `deleted_at`, so without the rename the
  resolution simply fails to write. These are name prompts on an otherwise
  kind-agnostic surface, not per-kind editors.

  **Step-1 merge does not coalesce** (§6.6). Two pre-existing local rows are
  involved, so the losing row's `deviceLocal` fields — a choreographer's email,
  location and deceased marker — are not carried onto the survivor and exist
  nowhere else. The surface warns before that merge rather than after it.

  An actionable step-1 row therefore also carries a queue-time `local_hash`,
  recorded against `record_id`, so the resolver can refuse a decision taken
  against a record edited since it was queued.
- **Unblocks** W8.
- **Done when** a queued supported pair survives an app restart and can be
  resolved, unsupported reasons remain retained without mutation, and a "keep
  both" resolution on a name collision leaves both rows stored.

The existing `import_review_screen.dart` reviews **dances only**, and is driven
by `ImportSession`, whose own doc comment says it is deliberately not persisted.
Sync runs non-interactively with nobody watching, so there is no in-progress
import to attach a decision to. This is a new resolver and surface over the
existing persisted queue, not a new storage path and not a reuse of
`ImportSession`/`ImportReviewScreen` — the ADR corrects an earlier draft that
implied otherwise.

#### W17 · Standing-invariant ratchets

- **Serves** the enforcement of §3.1's join rule, §6.5's **I1**/**I2**, and §5's
  ban on any certificate-validation escape hatch — the properties that are not
  behaviours of any one unit.
- **Inherits** W0 (the soft-delete columns exist), and — **for the write-path
  routing ratchet only** — W18, which builds the choke point that ratchet
  asserts every write reaches. Independent of everything else, and its other
  ratchets can start the moment the ADR is accepted.

  The scope label is doing real work: without it this card would either
  contradict itself — claiming independence while owning a gate that cannot be
  written before W18 — or overstate the edge, parking W17's certificate and
  single-definition scans behind a data migration they have nothing to do with.
  Same shape as W9's *restore half only* and W10's *sync-ID rule only*.
- **Produces** a CI ratchet enumerating every read that joins through to a
  soft-deletable parent and asserting the `deleted_at IS NULL` filter; a ratchet
  for I1/I2 over write paths; and a source scan asserting that no
  certificate-validation escape hatch exists anywhere in the client —
  `badCertificateCallback`, `SecurityContext` construction,
  `setTrustedCertificates` and equivalents — over the same roots and with the
  same comment-stripping as `app/test/data/settings_classification_test.dart`
  (its `sourceRoots` and `blankComments`) (*as shipped, 2026-12-22: it reads
  `app/lib` and `packages/*/lib`, and matches a `badCertificateCallback`
  assignment, `SecurityContext(withTrustedRoots: false)`,
  `setTrustedCertificates` with its `Bytes` form, and any
  `onBadCertificate`, but not other `SecurityContext` construction*); and two
  **single-definition** source scans, one
  asserting that sync-ID normalisation (contract 5) exists once and is imported
  by both W5 and W10, the other that `normalizeTitle` (contract 6) is the only
  title-normalising definition in the tree **and that every sync call site
  reaches it by import** — counting declarations of the name `normalizeTitle`
  is not sufficient and MUST NOT be what the scan asserts. A second
  implementation is introduced under a *different* name, so a copy called
  `_normalizeTitleForSync` leaves the count at one and the scan green while
  contract 6 is broken; that is the state the scan exists to detect, and the
  name-counting form cannot fail in it. Scan for the behaviour — additional
  definitions performing title normalisation, and call sites reaching one
  without importing the shared definition — on the same footing as the
  contract-5 scan beside it, which already binds the call path rather than the
  name. **W18's write-path routing ratchet is also W17's** once written: it
  asserts that every path populating a `shareable` string routes through the
  normalisation choke point, which is a standing property over write paths that
  do not exist yet, and W18 closes when its backfill completes. W18 writes it;
  W17 owns it and keeps asserting it. **The fix for #1016 is inherited, not
  owed** — #1018 closed
  the instance on `main`, leaving W17 the class.
- **Unblocks** nothing — no unit must wait for it.

  That is a claim about scheduling, not about force. Its I1/I2 ratchet
  **constrains** W6 and every write path built after it, and it gates **C0's
  honesty** (see below). A constraint is not a dependency: W6 can start without
  W17, it just cannot be trusted to have held I1/I2 without it. The graph draws
  the relation as `W17 -.constrains.-> W6`, which is deliberately not a
  dependency arrow.
- **Done when** the §9 *Soft-delete join coverage* **and** *Write-path
  invariants* buckets are both green, **and** the *Client isolate and
  robustness* clause *"No certificate-validation escape hatch exists in the
  client source at all"* is green — this unit carries that one clause of that
  bucket and no other, per the clause-splitting rule below. The first is proved
  by dropping the `deleted_at` predicate from one existing read and watching CI
  go red, the second by a write that changes a record's serialised content
  through a join-hydrated field without advancing `updatedAt`, and the third by
  adding a `badCertificateCallback` behind a debug flag defaulting to off and
  watching CI go red — the arrangement W5's behavioural test passes. None is
  proved by adding a test beside the current code and observing it pass.

  **Three of these landed in #1118 (closing #1110)**, as
  `tools/ci/check_sync_invariants.py`: the soft-delete join rule, I1/I2 over
  both raw-SQL and typed Drift writes, and the certificate-hatch scan. This
  change completes the standing unit by hardening the shared-normalizer scans,
  recording mutation proofs for every named check, and retaining W18's
  write-path routing guard as a W17-owned gate.

  The two single-definition scans are the exception to this unit's pattern: they
  are gated by **no §9 bucket**, and deliberately. §9 is scoped to the rules the
  specification states normatively, and the specification requires the two sides
  to *agree*, not to share source — an implementation that duplicates the
  function correctly conforms. "Exactly one definition" is this plan's chosen
  means of guaranteeing that agreement, so the plan owns it. Their mutation is a
  second copy that currently agrees, which is precisely the state no behavioural
  test can distinguish from the correct one.

Every ratchet and scan in this unit MUST be **structural** — flagging any new
read joining through a soft-deletable parent, any new write path that can change
serialised content, any certificate-validation escape hatch anywhere in the
client, and any second definition of the two shared functions — rather than a
maintained enumeration of the ones known today. An enumeration relocates the
forgetting instead of removing it: it turns "someone forgot the filter" into
"someone forgot to add their read to the list", which fails the same way and is
harder to notice. #1016 arrived as a *new* read, which is exactly the case a
list does not cover.

**This unit exists because "exactly one owning unit" is the wrong tool for a
standing property.** It is the right tool for a behaviour: a behaviour is
built, tested and finished, and the unit closes with it. §3.1's join rule and
I1/I2 are not built — they are *maintained*, against every future PR, for as
long as the app has these columns. The certificate rule is the same kind of
thing said a different way: "no affordance exists anywhere in the client" is
not a behaviour that can be finished. The threat it names is a *future*
addition — a `badCertificateCallback` added to work against a self-signed
server during development, which then ships — and W5's behavioural test cannot
see it, because a debug flag defaulting to off refuses the untrusted
certificate in the test and accepts it in the build that has the flag on. W5
closes early, and from then on the rule would be unowned. Both are kept: one
checks the behaviour, the other checks that the affordance was never written.
Assigning them to W0 and W6 means they are unowned the moment those units
close, which is not hypothetical: the join rule decayed exactly that way. #1016
is an ordinary feature PR (#986) breaking a sync invariant months after v25
landed, found by review rather than by CI. That is the steady state for the
duration of this programme, and prose in a spec has no failure signal.

Nothing about this unit is sync-specific enough to wait for sync. It should be
among the first things built, because every unit after it is a chance to decay
what it protects.

#### W15 · Privacy-policy amendment

- **Serves** the ADR's *Blocking prerequisite*; §10.
- **Inherits** nothing whatsoever.
- **Produces** amended `site/privacy/index.html` **and** its hand-kept mirror
  `docs/dev/store-submission/privacy-policy.md`, changed together, with the effective date
  bumped; the amendment MUST retire the dated no-cloud-sync claim, correct the
  "before it ships" undertaking to S7's gate, and **add** spec §8's affirmative
  disclosures — that the operator can see all store content except venue
  addresses and contacts, and that break-glass access exists and is logged with
  a stated retention (spec §7.4).
- **Unblocks** nothing directly — but **C6 and C7 both depend on it** (S7).
- **Done when** neither file claims the release "has no cloud sync", **and**
  both state the operator-visibility and break-glass disclosures plainly,
  **and** neither defers the amendment to when the feature "ships". Removing a
  false claim is not the same as making the true one, and §8 requires the
  latter: a policy merely silent about operator visibility still implies the
  store is opaque.

  **Substantially delivered by #1119's sibling, #1115 (closing #1109).** Both
  `docs/dev/store-submission/privacy-policy.md` and `site/privacy/index.html`
  now state that the operator can read the plaintext synchronized store, that a
  logged break-glass path exists with a stated 30-day linkability bound, and
  that structured venue address and contact fields do not travel while freeform
  venue notes do. That is this card's `Done when`, including the part a mere
  retraction would not have satisfied. The first beta is now ratified as
  **v0.5.0-beta**, with an effective date of **September 21, 2026**. The
  date must be live before any real user content leaves a device. **That gates
  C6, not C7** — C6 is the beta, and the beta is where real user content first
  leaves a device, which is the event S7 orders the amendment ahead of. C7
  re-checks it at public release, because the date must name the release that
  actually ships. The policy's §9 moves the effective date whenever the policy
  changes, so September 21 is the beta's historical date; the one C7 checks is
  whatever `docs/dev/store-submission/privacy-policy.md` carries.

  **The scope this card was written against no longer exists.** #1086 removed
  the absolute claims ("We have no servers that receive or hold your content,
  and there is no cloud sync"), and #1115 removed what #1086 left: neither file
  now contains the string "cloud sync" at all, and neither defers the amendment
  to "before it ships" — the too-late gate S7 exists to reject. The
  operator-visibility and break-glass half, which #1086 did not touch, is what
  #1115 delivered.

  This card is kept rather than struck because its `Done when` is still the
  thing C7 checks, and because the unit that verifies a disclosure is not the
  unit that wrote it. What remains is the check that the deployed policy
  carries a current effective date, one that precedes the transfer it covers
  and is no earlier than the policy's latest change, not a document repair.

Fully parallel with all code, and best done early: it is the cheapest unit in
the programme and the only one that can block a release on its own.

### Phase 3 — the engine

#### W6 · Steady-state merge

- **Serves** §6.3, §6.4, §6.5, §6.7.
- **Inherits** W3, W4 (the baseline), W5 (transport), **W10 as a live fixture**.
- **Produces** the baseline diff; the merge table including the both-present row
  that resolves as `changed`/`changed`; existence decided by `existenceAt`
  *before* the table is consulted and separately from content; the apply path;
  the isolate boundary; enforcement of **I1** and **I2**; and one coalesced
  replacement-required event when a durably previously successful store is
  missing, with the pass stopped and no `POST`.
- **Unblocks** W7, W8, W9, and **W13**'s `sync_exclude_imports` filter.
- **Done when** the §9 *Merge* and *Existence* buckets are green, including
  ≥3-device convergence with interleaved edits, an equal-`updatedAt` tie the
  user could see being **queued for their choice rather than resolved** (between
  tombstones, reported), and a bystander failing to resurrect a
  tombstone. Merge coverage is **total** over the baseline: a record present in
  the baseline and missing from a peer's manifest survives, and one missing
  locally with its baseline entry standing is downloaded back. Both mutations —
  reading either absence as authoritative — pass every two-device steady-state
  test, so the fixture must remove a peer's manifest (§5.3) or purge a
  tombstone rather than merely stopping a device from syncing. W6 carries the
  **merge** clause of *Cross-kind identity*: a dance
  and a program sharing an id are merged independently and neither is treated as
  the other's remote side. The inbound-apply half of *Classification* is also
  W6's: apply preserves `deviceLocal` columns, never applies a present
  non-shareable key, matched by its **wire** spelling, and never applies a
  peer's `deviceScoped` setting.
  **Both of W5's egress classes are covered by that half**: a peer-supplied
  `sync_device_id` (`protocolIdentifier`) and a peer-supplied `sync_id`
  (`storeAddress`) are never applied from a received record or envelope.
  Their non-adoption vectors are **receive-only**, which is why they need naming
  here — the send side never emits either value, so every serialisation test in
  the suite passes against an implementation that adopts both. The missing-store
  vector preserves local content and baseline state and mutation-proves that
  automatic recreation fails.
  The worker opens the database file on its **own connection**, so it and the
  app are two writers against one file. Both therefore run
  `applyCompendiumSqliteSetup` (WAL, a busy timeout and the `cc_venue_key` and
  `cc_fold` SQL functions); without the first two an
  ordinary app write landing inside the pass's apply transaction fails with
  "database is locked" rather than waiting. See *Durability* in
  [storage.md](storage.md).
  The isolate half of *Client isolate and robustness* lands here too — a
  malformed date rejects one record without aborting the batch or escaping the
  isolate; **an interrupted pass leaves no partial apply**, which is §6.7's
  single apply transaction seen from outside — and, per §6.12, *not* that a
  failed pass leaves local data untouched, since a failure between steps 6 and 8
  keeps the applied content and leaves the baseline unadvanced; and **a blob
  `GET` returning `404` skips and reports the record and leaves the baseline
  unadvanced** rather than deleting it (§6.3 step 5), **and a blob whose
  envelope declares a different `(kind, id)` than the manifest entry it was
  fetched under is skipped and reported rather than applied under either
  identity** — the hash still verifies in that case, so no content-addressing
  test distinguishes it. The *Existence* bucket's **general baseline-absence
  guard** is green here too: a record absent from this device's baseline does
  not have its existence decided by a bare `existenceAt` comparison on any path
  reaching §6.4, settings included. The mutation is to place the guard only on
  §6.6's UUID-collision path, which §6.6 explicitly excludes settings from — so
  every dance, tag and choreographer test passes while a settings existence
  decision is unguarded.

I1 and I2 are normative constraints on *every* new write path in the app, not
just sync's. I1 is easy to violate innocently, because a record's serialised
form includes join-hydrated fields, so a write that never touches the record's
own row can still change what it publishes.

#### W7 · Deletion, tombstones and collision reconciliation

- **Serves** §6.6, §6.8.
- **Inherits** W4, W6.
- **Produces** the `pending_deletions` lifecycle and tombstone blobs;
  natural-key collision reconciliation for the `UNIQUE` kinds; `id_aliases` with
  reference rewriting that **bumps the referring record's `updated_at`**; and
  the forfeiture check against `published_records`.
- **Unblocks** W8, which applies its alias-rewriting rules to the survivor of
  a dedupe it does not itself own. An earlier draft said this unit unblocked
  "nothing directly" in the same sentence that said W8 assumes its rules
  exist — the two halves contradicted each other, and the schedule followed the
  first, permitting the two units to decide independently what a rewritten
  reference means.
- **Done when** the §9 *Reconciliation* and *Deletion* buckets are both green,
  including the rewrite-in-place mutation — where content changes but no row
  does, so peers never learn of it and the reference stays broken everywhere
  else. *Deletion* is the bucket that matters most here and was gated by nothing
  until round 31: absence never deletes, an epoch reset preserves pending
  deletions, a published record tombstones rather than vanishing, and
  detach-then-reattach does not reverse a deletion. This unit builds the whole
  tombstone machinery, so a *Reconciliation*-only gate let it be "done" with
  every one of those unwritten.

Settings are deliberately **not** a collision kind: their id *is* their natural
key, so two devices setting one key hold one id with two bodies, which is a
content conflict for W6's table rather than a reconciliation for this unit.

#### W8 · Attach and fresh-attach dedupe

- **Serves** §6.2, §6.10.
- **Inherits** W5, W6, W4, **W7** (the survivor's references are rewritten by
  its rules), and **W14** (dedupe has nowhere to defer to without a review
  surface).
- **Produces** the union — **absence never deletes at attach, but an explicit
  tombstone with the greater `existenceAt` is applied** (§6.2 step 5, §6.4);
  dedupe on `normalizeTitle` plus the shared `choreographyFingerprint`
  contract, with tombstones excluded from candidacy entirely;
  `program_slots.dance_id` rewiring to the survivor; epoch and baseline
  persistence; confirmed replacement attach after W13 authorizes one
  successful `POST`; and the after-the-fact count
  ("merged 412 duplicates"), which is the mitigation rather than a prompt.

  Dedupe is the **exact normalized-title tier only**. Within a title group,
  equal `choreographyFingerprint` merges silently and differing choreography is
  deferred to `review_queue`; titles that are merely similar are not compared,
  and those pairs simply remain two dances after attach.

  The count reports **merges only**. A deferred pair is a question, not a
  duplicate removed, so it must not inflate "merged N duplicates".

  **A fuzzy title-and-author tier was specified, built, measured and removed**
  (#1355). It caught only independently-arising near-title variants — the
  motivating case is identical titles, which the tier above already handles —
  and cost a measured 912.8 s over 11,500 dances inside the attach transaction,
  plus roughly 0.64 review rows per dance. Spec §6.10 carries the measurement,
  its counting rule, and the rejected alternatives; ADR-004's fresh-attach
  section carries the amendment. Do not reinstate it from the older wording in
  either document without reading those.

- **Unblocks** **W13's attach-completion report only**. The count is surfaced
  after a fresh attach, and every surface that reports one is W13's — the
  pairing dialog and, for the attaches that have no dialog, the status surface
  (see W8's edge above and issue #1350). This is the "what the user is told"
  contract the serialisation rules already name between these two units; it
  needed to be an edge, not only a caution, because nothing else sequences the
  producer ahead of the surface that renders it.
- **Done when** the §9 *Dedupe* bucket is green, and so is the attach half of
  *Attach and restore* — an epoch mismatch produces a fresh attach, and the
  mismatch **itself** is never interpreted as a deletion. That is the whole of
  the guarantee, and the narrow wording is the point: an explicit tombstone
  carrying the greater `existenceAt` still applies at attach, exactly as this
  card's `Produces` states and as the fresh-attach exclusion below requires.
  Read as the broader "a fresh attach never deletes", it would license a test
  that fails the correct implementation. Also green on:
  union and silent merge; an equal-`updatedAt` fresh-attach tie raised rather
  than swallowed, *and* still raised on the next steady pass — queued for the
  user's choice where they could tell the versions apart; referential
  closure across a pending hold; the three-peer case of deleter, pending holder
  and stale peer. A replacement cannot enter this path before confirmation, and
  cancellation leaves both server and baseline untouched. It is also green on
  the *Existence* bucket's **fresh-attach
  exclusion** — a tombstone reached at attach applies rather than being held
  back by §6.4's baseline-absence guard, which at attach has no baseline to
  consult and would otherwise degenerate into *never apply a tombstone*, the
  resurrection defect §6.2 step 5 was rewritten to remove. The mutation is to
  apply **§6.4's** copy uniformly, which passes every steady-state existence
  test. The exclusion is §6.4's alone: §6.6 step 2's copy fires at attach by
  design, because it queues the pair for review instead of suppressing the
  deletion, so a mutation that excludes it there is caught by W14's coverage
  rather than here.

Dedupe compares by reference to the shipped `normalizeTitle`, never a
reimplementation. A second definition that agrees on lowercase ASCII and
disagrees on a leading article is the failure this unit is most likely to ship,
and it merges records **silently**.

#### W9 · Quarantine, repair and restore

- **Serves** §6.9, §6.11.
- **Inherits** W4, W6, and — for the restore half only — W18, whose completion
  marker and `normalisation_skips` table restore must clear. No scheduling
  hazard, since W18 gates C1 and this unit is after it, but the edge is real:
  build restore before W18 exists and the clearing rule has nothing to clear.
- **Produces** clock-skew quarantine on the `localNow + 24h` bound; the repair
  classifier, which compares body hashes and therefore depends on I2 holding;
  and restore, which **drops the baseline to force a fresh attach**, clearing
  `id_aliases` and `review_queue` with it while `pending_deletions` survives and
  is revalidated. Restore MUST additionally clear the §4.1 normalisation
  completion marker and `normalisation_skips` (§6.11). Neither rides on the
  baseline — the marker is not sync state at all, and `normalisation_skips`
  deliberately survives baseline drops — so an implementer clearing "what goes
  with the baseline" clears neither, and the pass never re-runs over restored
  rows. The rule is over the **event**, not the mode: `RestoreMode.merge` writes
  unjudged rows exactly as `replace` does.
- **Produces** a serialized backup UI lifecycle: the active coordinator is
  disposed and awaited before `BackupService.restoreFromJson` writes, and a
  replacement coordinator is created from current settings after the operation
  completes, including refusal and failure paths. The shared
  `CompendiumArchiveImporter` writer uses the same general sync-writer
  lifecycle: the active coordinator is quiesced and awaited before the import
  (and its Undo), then recreated from current settings afterwards.
- **Unblocks** **W13**'s `sync_exclude_imports` filter, which reuses this
  unit's §6.9 citation closure and nothing else here.
- **Done when** the §9 *Quarantine and repair* bucket is green, and so is the
  restore half of *Attach and restore* — a restore converges rather than
  diverging — and a restore is proved to re-run the normalisation pass: a
  restored un-normalised row is NFC afterwards, with the mutation that keeps the
  completion marker across restore shown to leave it un-normalised.

### Phase 4 — server hardening and operations

#### W11 · Server-side allow-list validation

- **Serves** §7.2 (enforcement).
- **Inherits** W2 (the same generated allow-list the client uses), W10.
- **Produces** `422` for any blob carrying a key not classified `shareable` for
  its kind and, since 2026-12-23, for any blob that is not a whole, correctly
  typed record (§7.2); and the unknown-`v` rule — these checks apply regardless
  of `v`, and a blob is **not** rejected merely for carrying a `v` the server
  does not know.
- **Unblocks** nothing.
- **Done when** the generated allow-list is proven by test and the unknown-`v`
  case is pinned.

This is a second line of defence. The client serialiser is the control; neither
is sufficient alone, because server rejection happens *after* the bytes crossed
the wire.

#### W12 · TTL, garbage collection and the break-glass log

- **Serves** §7.3, §7.4.
- **Inherits** W10.
- **Produces** reachability GC; the 24-hour upload grace window that makes a
  recent upload a temporary GC root; **`DELETE /v1/store` deleting
  unconditionally**, grace window or not; quota accounting and `507`; and the
  break-glass access log.
- **Unblocks** W16.
- **Done when** the §9 *Server* bucket is green, including the mutation that
  applies the age bound to `DELETE` — under which the user's only immediate
  remedy for a full store silently does nothing — **and the log vectors: no
  line contains a raw `{deviceId}`, and any log recording one carries a stated
  retention bound** (§7.3). That clause is easy to lose because the identifier
  travels in a request *path*, so the body-logging vector passes while it leaks
  by default through ordinary access logging, and §7.3's own reaping never
  reaches a log file. §3.3's `protocolIdentifier` rule 4 states the same
  obligation for the same value — with the caveat rule 4 now spells out, that
  in `manifests.device_id` the bound is the *store's* lifetime and not the
  device's, so any operator-facing retention statement this unit writes MUST
  say that rather than imply a fixed per-device window.

#### W16 · Operational readiness

- **Serves** §7.5; the operational half of §7.4; §10.
- **Inherits** W10, W12.
- **Produces** the container and deployment documentation; the **six proxy
  conformance requirements**, each of which some common proxy violates by
  default — including that the public listener never serves `/v1` over
  plaintext, and that the per-IP rate limit is enforced against the real client
  address rather than the loopback socket peer the proxy presents; the `https`
  origin's `Strict-Transport-Security` header, which is browser-only defence in
  depth and explicitly **not** part of the guarantee (spec §7.5), since no
  client this app ships honours it; alerting; retention proof; the break-glass
  authorisation process; and lost-ID support.
- **Unblocks** nothing — but **C7 cannot pass without it**.
- **Done when** a from-scratch self-host reaches a working sync using only the
  published documentation; **a plaintext request to `/v1` against the running
  deployment is refused — never redirected, never proxied**; **the per-IP limit
  is shown to separate two clients arriving through the proxy from different
  addresses**, which is the only check that distinguishes a working limiter from
  one counting `127.0.0.1`; **and a run of guesses bearing a different forwarded
  address on each request is still throttled**, which is the half that matters
  for §8 — a deployment trusting the header unconditionally passes the
  two-honest-clients check and buys an attacker unlimited attempts against the
  ID's own strength, so testing only the first mutation gates the capacity
  property and not the security one; **a fresh attach large enough to need
  more than one `POST /v1/blobs/batch` completes in one pass through the
  deployed proxy, and a burst of batches is refused `429` at the cost spec §5.4
  sets for a batch**, which is the only check that the proxy passes the route
  and its streamed, gzip-encoded response through — a proxy answering it `404`
  or `405` still syncs, because the client falls back to one request per
  record (spec §5.2), so nothing else would notice the attach taking sixteen
  minutes instead of seconds — and that a limit enforced at the proxy, which
  counts requests rather than batch cost, is not the one doing the bounding;
  **a first publish large enough to need more than one `PUT /v1/blobs/batch`
  stores every blob through the deployed proxy**, for the same reason on the
  upload side: a proxy refusing a `PUT` there, or one with a request-body cap
  below the batch's 2 MB, still syncs one record at a time;
  and each of the four operational prerequisites has been *exercised*, not
  merely written:
  - **Alerting** — a synthetic quota exhaustion and a synthetic GC failure each
    raise an alert that reaches a human, demonstrated on the running deployment.
  - **Retention proof** — a store left untouched past the disuse TTL is shown to
    be gone, by querying for it rather than by reading the sweep's code, and the
    same check confirms no ordinary log still holds its content (spec §7.3).
  - **Break-glass authorisation** — one access is performed end to end under the
    documented process, and the §7.4 log is then shown to contain exactly the
    row it should.
  - **Lost-ID support** — the documented flow is run once against a real store,
    confirming the answer is that nothing can be recovered and that the response
    says so, since there is no recovery path by design.

Each of the four is a *process*, so none is reachable by a §9 conformance vector
and none was gated by anything. Spec §10 lists them as prerequisites of shipping
rather than of implementation, and C7 inherits that wording — so before this, a
W16 that shipped the container documentation and a correct proxy configuration,
built no alert and wrote no lost-ID process, passed every gate in the plan. That
is the shape this document warns against elsewhere: a checkpoint that cannot
fail is not a checkpoint. Requiring each to have been run once is the cheapest
thing that can fail, and it also catches the case a written procedure hides — an
alert nobody receives, or a retention claim true of the store and false of the
logs.

Requirements (3), (4) and (5) — no proxy-side decompression, the sync ID never
written to a log, and no plaintext `/v1` — are invisible in behaviour, which is
why they are stated rather than left to deployment taste. They cannot be caught
by testing that the thing works.

(5) is also the only transport rule with no client-side counterpart, so it is
checked against the running configuration rather than in a unit test: no test of
the server process can observe which port a proxy accepted a request on. It
matters most for this deployment precisely because of the decision that makes
renewal reliable — the proxy owns `:80` permanently for ACME, so the plaintext
port always has a live listener on it.

## 5. Order of execution

```mermaid
graph LR
  W0[W0 migration<br/>SHIPPED] --> W4[W4 sync-local tables]
  W0 --> W18[W18 NFC across<br/>write paths]
  W18 --> W1[W1 canonical JSON]
  W1 --> W3[W3 codecs]
  W2[W2 allow-list gen] --> W3
  W2 --> W11[W11 server validation]
  W3 --> W5[W5 sync ID + HTTP]
  W3 --> W10[W10 server core]
  W5 -.sync-ID rule.-> W10
  W4 --> W6[W6 merge engine]
  W5 --> W6
  W10 -.fixture.-> W6
  W10 --> W11
  W10 --> W12[W12 GC + TTL]
  W6 --> W7[W7 deletion + aliases]
  W7 --> W8[W8 attach + dedupe]
  W6 --> W9[W9 quarantine + restore]
  W4 --> W14[W14 review surface]
  W7 --> W14
  W14 --> W8
  W8 -.attach report.-> W13
  W5 --> W13[W13 settings + pairing]
  W6 --> W13
  W9 -.exclude-imports.-> W13
  W12 --> W16[W16 ops]
  W15[W15 privacy policy<br/>fully parallel]
  W17[W17 standing-invariant<br/>ratchets] -.constrains.-> W6
  W0 --> W17
  W18 -.restore half.-> W9
  W18 -.routing ratchet.-> W17
```

**The graph is a reading aid, not the authoritative edge list.** It omits edges
that a path already implies, where drawing them would only add clutter — W3→W6,
W4→W7, W4→W8, W4→W9, W5→W8, W6→W8 and W10→W16 are all real dependencies that do
not appear as arrows. A dotted arrow carries a label and is narrow: where the
label names a scope, it records a dependency that gates one named thing rather
than a whole unit, so it does not stand in for the solid edge it runs beside.
The arrow labelled `constrains` is not a dependency at all — W17's ratchets
bind what W6 may do without gating when W6 starts. The **Inherits** and
**Unblocks** fields on each unit are authoritative; where they and this picture
disagree, they win.

**The dependency path is W0 → W18 → W1 → W3 → W5 → W6 → W7 → W8.** Every unit
on it has now landed (§1), so it records what gated what rather than scheduling
work. W2 also gated W3, and no unit carried a duration estimate, so nothing in
this document proved the W1 leg longer than W2's.

Everything else has slack, and the slack is worth spending deliberately:

- **W2 runs beside W1.** It reads the privacy registry and touches none of W1's
  code. Both must land before W3.
- **W10 runs beside W4 and W5**, from C1. It is off the *nominal* critical path
  and on the *practical* one, because W6 is far cheaper to build and far safer
  to trust against a real server than a mock.
- **W13 runs from C1** against fakes and rejoins at W6 + W9 for the
  `sync_exclude_imports` filter only. W14's production resolver and persisted
  review surface begin after W7 and rejoin at W8; UI wiring may use fakes
  during development but is not an independently scheduled deliverable.
- **W15 runs whenever.** It should be done first, being the cheapest thing that
  can block a release — and under S7 it blocks the beta, not just the release.
- **W17 runs first, or as near to first as anything does.** It is independent of
  every other unit and protects an invariant that decays under ordinary feature
  work. Building it late means building it after the decay it exists to catch.
- **W18 runs from W0 and must finish before W1 can start.** It owns the shared
  normalisation primitive and works entirely in app storage code; W1 reuses
  that primitive for canonical JSON conformance rather than defining one.
  W18 also gates C1 directly because most of the normalisation clauses in the
  *Wire format* bucket are its. Treat its backfill as a **migration**: it is the
  first work in the programme to rewrite stored user rows, and it should be
  reviewed by whoever reviews schema changes rather than by whoever reviews
  sync.
- **W11, W12 and W16 follow W10** and are independent of the entire client
  engine — but **C5 must precede C6**, so they are not deferrable past beta.

## 6. What must be serialised

These are not scheduling preferences. Each has a failure mode that scheduling
cannot recover from.

- **S1 · Nothing starts before ADR-004 is Accepted.** The maintainer's ruling.
- **S2 · The §4 contract freezes before parallel work begins.** Not the files —
  the contract. Two units that each assume a different manifest shape conflict
  with zero textual overlap.
- **S3 · The server deploys before any client that emits a new `shareable`
  field, settings key or key prefix, or record kind** (§7.2). Adding any of
  them does **not** bump `v`, so nothing
  on the wire signals the difference: the client simply gets `422` on every
  affected blob, visibly, with no retry. This binds v1's rollout *and every
  future vocabulary change*, and it binds self-hosters too — their upgrade must
  lead the app's. It is the one part of the design a client-side revision cannot
  absorb.
- **S4 · Every new table or settings key is classified in the PR that creates
  it** (§3.2). The ratchet enforces it; scheduling it as follow-up work means a
  red build, not a late doc.
- **S5 · W15 lands before release, and is independent of code.** Superseded in
  scope by **S7** below: "before release" was too late, and W15 gates C6 as well
  as C7.
- **S6 · W0 stays early.** Already satisfied, and the gap it opened is doing
  work — see W0.
- **S7 · W15 lands before *any real user's content leaves a device*, which is
  C6, not C7.** #1115 amended both published policy documents with the required
  Device Sync disclosures, and #1330 dated them for v0.5.0-beta before beta
  content first left a device. C7 re-checks that date for the public release.
- **S8 · The C1 contract freeze needs an amendment path, not just a freeze.**
  Frozen does not mean immutable — a defect found at C4 in the manifest schema
  has to be fixable. What it means is that a change after C1 is an *event*: it
  reopens every unit that consumed the contract, and the units currently in
  flight have to be told. Naming that here is what stops the freeze from being
  quietly ignored the first time it is inconvenient.

**Rollback posture**, which was missing and is reassuring once stated. W0 stands
on its own terms — deletions became observable, defensible with or without sync
— so abandoning the programme after C0 costs nothing already spent. The client
is off by default until the user enables it, so abandoning after C6 strands no
one who did not opt in. The server holds no unique data by construction, so
decommissioning it loses nothing. **The one gap is a user who has attached and
then wants out**, and the honest answer is that the shipped JSON export is the
only rollback they will ever have. The pairing flow therefore offers that export
immediately before first connection, but never starts it automatically: some
platforms cannot grant file access without the user's action, and declining the
offer must remain a valid path.

## 7. Checkpoints

Each checkpoint is a falsifiable gate, not a status report. A checkpoint that
cannot fail is not a checkpoint.

| ID | Lands after | Gate |
| --- | --- | --- |
| **C0** | W0 | **Shipped, with a caveat.** Migration merged as #898 (schema v25, via #901 and #903); eight tables, twenty columns, six entity-level hard deletes converted to tombstones. §3.1 also carries a §9 bucket — *Soft-delete join coverage* — which nothing enforced when this row was written; the one known violation (#1016) was fixed by #1018 while the *rule* still decayed silently. **That is now enforced.** #1118 shipped `tools/ci/check_sync_invariants.py`, which fails the build on a Drift or raw-SQL join, in the shapes it recognises, through any soft-deletable parent with no `deleted_at IS NULL` predicate; its own tests fail when a table with a `deleted_at` column is missing from its list. sync-spec.md §9 names the shapes it does not see. C0 is green on both halves. W17's complementary ratchet is a *different* invariant — that every write reaches W18's choke point — and is gated at C1, not here. |
| **C1** | W1, W2, W3, W17, W18 | **Wire format frozen.** RFC 8785 vectors pass; two independently written encoders agree on a corpus including a fractional `value_num`, an NFC/NFD title pair, a locally-created never-synced NFD title, and a row normalised by W18's backfill; the surrogate rejection fires before encoding; allow-list bijection and W17's write-routing guard are green and non-vacuous. *Parallel work begins here.* |
| **C2** | W10, W5 | **Loopback round trip.** One client against a local server: `POST /v1/store` creates and `GET /v1/store` is `404` until it does, with neither call able to stand in for the other; connecting to a first-time missing ID reports it and performs no `POST`; blob and manifest survive `PUT`/`GET` byte-identically; `413` and `415` paths exercised — **not `422`, which is the allow-list rejection and belongs to W11 at C5**, since W10 inherits W2 only *via* W11 and cannot reject a key it has no mapping for; `ETag`/`304` honoured; client and server agree on `id_key` for the same typed ID under differing whitespace and Unicode form (contract 5). |
| **C3** | W6 | **Two devices converge.** §9 *Merge* and *Existence* green, including the both-present row, ≥3-device interleaved edits, a stale peer failing to roll back newer data, and an equal-`updatedAt` tie the user could see being queued for their choice rather than broken. A previously used store returning `404` pauses without creation and emits one replacement decision. |
| **C4** | W7, W8, W14 | **Attach and dedupe on a real library.** §9 *Dedupe*, *Reconciliation*, *Deletion* and the attach half of *Attach and restore* green; the review queue survives a restart; the merge count is reported after the fact; an accepted replacement creates exactly once and then fresh-attaches. |
| **C5** | W11, W12 | **Server hardened.** §9 *Server* green; **`422` exercised over a blob carrying a non-`shareable` key, and an unknown `v` accepted**; limits rejected before allocation; grace window honoured and `DELETE` exempt from it. |
| **C6** | W9, W13, **C4 and C5** | **Beta.** Off by default with the no-network-call property proven; quarantine, repair and restore working; WiFi-only default honoured; backup offered but never automatic; first-time missing and previously used missing collections distinguished; expiry/removal explained and replacement confirmed before creation, with cancellation network-silent. **W15 must have landed**, *and the policy's effective date must be bumped*, if any real user's content moves (S7) — the amendment text and the date that puts it in force are one prerequisite, not two. Exit is an explicit qualitative maintainer judgment after ordinary low-volume use and repair, with no numeric user or duration threshold. |
| **C7** | W15, W16, **C6** | **Ship gate.** Privacy policy amended in both files with the date bumped; ops prerequisites met; **server deployed ahead of the client release** (S3). |

The tracking record also lists W4 under C2 (`.github/tracking/adr-004/project.json`
and `units/W4.json`), while the table above does not. W4 is complete either
way; the two have not been reconciled.

C2 is the checkpoint most likely to be skipped and least advisable to skip. It
is the first moment the two halves of the programme touch, and every defect it
catches is a contract defect — the class that is cheapest now and most expensive
at C3.

**C5 is a prerequisite of C6, and nothing in the dependency graph made it one.**
W11 and W12 (server hardening) and W9 and W13 (quarantine, settings) have
disjoint dependencies, so C6 was reachable with neither the server-side
allow-list check nor GC, TTL and quota enforcement in place. That would have put
beta users on a server missing half of the "enforced at both ends" property the
whole design is sold on — and the client-side half is the half that runs on a
device an attacker's peer can write to. I added the ordering; it is my call, not
a ruling, and I would not run a beta without it.

**C4 is a prerequisite of C6 for the same reason, and was omitted the same
way.** C6 gates the pairing surface, and the attach-completion report it shows
is produced by W8, which C4 gates — so a C6 reached without C4 gates the surface
while the thing it displays is still unbuilt. That C5 had
to be added by hand is the precedent; leaving C4 implicit would have repeated
it in the checkpoint immediately below the paragraph naming the problem. My
call, on the same footing.

**C7 is a prerequisite of nothing, but C6 is a prerequisite of C7, and that was
missing too.** As written, the ship gate landed after W15 and W16 alone, so it
was reachable with the beta gate unpassed and the client engine unproven —
shipping to the public on the strength of a privacy-policy edit and an ops
runbook. Numeric ordering is not authoritative in this table; the two paragraphs
above exist precisely because it is not, and the same omission had already been
made twice. My call, on the same footing as those.

**Adding that edge immediately falsified something written in the same commit.**
The privacy policy's effective-date bump had just been assigned to "C7's gate"
while the ADR required it *before any real user's content leaves a device* — the
beta. Once C7 depends on C6, C7 runs after the beta, so the prerequisite was
scheduled after the event it exists to precede. Both fixes were correct in
isolation and neither mentioned the other; the contradiction lives in the gap
between them, which is a shape this document has recorded before. The bump now
gates **C6**, with C7 re-checking it because the date must name the release that
actually ships.

**C6 uses qualitative exit criteria by maintainer decision.** This product is
unlikely to have enough beta users for statistical thresholds to say anything
honest. Maintainers use it in ordinary low-volume operation, fix breakage they
observe, and explicitly decide when that experience is satisfactory enough to
advance to C7. Review-queue entries, skipped-record reports, repeated
equal-`updatedAt` ties, queued or reported, and the ADR revisit triggers remain observations to
record, but there is no minimum device count, duration or numerical pass rate.

## 8. Parallelism hazards

Units that look independent and are not. Each is a real collision, not a
theoretical one.

- **W6 and W8** both write the apply path. W8 inherits W6's rules; running them
  concurrently means two authors deciding independently what "apply" means.
- **W7 and W8** both act on dedupe outcomes — W7 owns alias rewriting, W8 owns
  survivor selection, and the survivor's references are rewritten by W7's rules.
- **W8 and W13** share a contract that lives in neither: **what the user is
  told.** The merge count, the queued or reported ties and the skipped-record reports are
  produced by W8 and rendered by W13. Different files, one contract — now also
  a declared edge, for the report specifically.
- **W5 and W10 both implement sync-ID normalisation** (contract 5), in different
  units, in different languages' worth of code, scheduled in parallel from C1.
  They share no file. A disagreement produces no error at all: the same typed ID
  becomes two `id_key`s, and the second device sees a working sync of an empty
  store. **Resolved: write it once and have both sides import it**, rather than
  pinning two implementations against a shared vector set. A vector set fixes
  the cases someone thought of, and this is a Unicode normalisation and
  case-folding rule whose disagreements live in the cases nobody thought of; it
  also has to be re-agreed every time either side is touched. The shared
  definition is owned by **W5** and imported by W10, and **W17** carries a
  standing check that neither side has grown a second implementation — the same
  source-scan shape it already uses for the certificate affordance, and for the
  same reason: the hazard is a copy appearing later, which no behavioural test
  sees while the two copies still agree.
- **W8 and any future reimplementation of `normalizeTitle`** (contract 6). It is
  normative by reference precisely so there is one of it; a copy that agrees on
  lowercase ASCII and disagrees on a leading article merges records silently.
  **W17** carries the standing check here too — that `normalizeTitle` has
  exactly one definition — since "do not reimplement this" is a property of the
  source tree with no behavioural signal until the copy diverges.
- **W18 and W8** both depend on `normalizeTitle`'s behaviour, from opposite
  sides. W18 changes what reaches it — every title becomes NFC, including the
  ones the fold table currently mangles — while W8 builds fresh-attach dedupe on
  top of its output. If W18 lands after W8's dedupe fixtures are written, those
  fixtures encode the pre-normalisation behaviour and will need rewriting; if it
  lands before, they encode the intended one. This is a **sequencing** hazard
  rather than a merge conflict, and it is the reason W18 sits in Phase 1 rather
  than being deferred as an app-code cleanup.
- **W18 and every unit that writes a `shareable` string.** W18's ratchet asserts
  new write paths normalise. Any unit that adds a write path after W18 lands
  inherits that obligation, and any that lands *first* will need revisiting —
  the same standing-property problem W17 exists for. **So the ratchet itself
  belongs to W17, not to W18**, and is assigned there: W18 closes once the
  backfill has run and its rows are normalised, while the obligation it creates
  outlives it and constrains every write path built afterwards. Leaving a
  standing property with a unit that closes is exactly the gap W17 was created
  to remove, and this document had named the hazard here without acting on it.
  W18 still *writes* the scan — it is the unit with the context — but W17 owns
  it thereafter and it is W17's gate that keeps asserting it.
- **Any unit adding a `shareable` field, settings key or key prefix, or a
  record kind, while the server is unreleased** trips
  S3 and produces `422` for real users.
- **Release-note fragments.** Independently mergeable PRs add distinct
  `changelog.d/<id>.json` files; compilation is release-only, eliminating the
  shared `## [Unreleased]` edit hotspot.

**Only the standing checks W17 owns run in CI** — one sync-ID normaliser, one
`normalizeTitle`, and W18's write-path routing. Of the rest, S3 is the one worth
building a detector for. The release workflow holds the mobile uploads and the
update manifest until the hosted server is deployed, but not the release a person
publishes by hand, and self-hosters upgrade themselves. Nothing recognises the
change that needs the order: a PR adding a `shareable` field, settings key or key prefix, or a
new record kind is mechanically recognisable from the field and settings
registry diffs, and recent history shows
ordinary feature PRs adding classified fields routinely. The others are caught by
review or not at all.

## 9. Coverage

Every implementable section of the spec as it stood when these units were planned
is owned. This table is the check on the plan, and such a section appearing twice
or not at all is a defect in this document. Sections and §9 buckets added after
the units closed — §6.15 *Capability gate* (#1770) is one — belong to no unit;
the PRs that added them carry their tests.
§1 (status) and §2 (terminology) carry no behaviour and are not listed.

Several sections name two units, and the pairing is not sloppiness. §3.1 and
§6.5 split into one unit that *builds* the behaviour and one that *keeps it
true* — see W17 for why those are different jobs. §4.1 and §6.10 split into the
unit that defines the rule (W1) and the unit that makes it hold across the
app's existing write paths and stored rows (W18). §3.2 splits into the storage
(W4), the surface that reviews it (W14), and the one table whose storage and
lifecycle belong to the unit that uses it (`normalisation_skips`, W18). In each
case the second unit is the one that is easy to forget, because the first one
is where the interesting code is.

| Spec | Unit | Spec | Unit |
| --- | --- | --- | --- |
| §3.1 | W0 + W17 | §6.4 | W6 |
| §3.2 | W4 + W14 + W18 | §6.5 | W6 + W17 |
| §3.3 | W2 | §6.6 | W7 |
| §4.1 | W1 + W18 | §6.7 | W6 |
| §4.2 | W1 | §6.8 | W7 |
| §4.3 | W3 | §6.9 | W9 |
| §4.4 | W3 | §6.10 | W8 + W18 |
| §4.5 | W3 | §6.11 | W9 |
| §4.6 | W1 + W18 | | |
| §5.1 | W5 + W10 | §6.12 | W13 |
| §5.2 | W5 + W10 | §7.1 | W10 |
| §5.3 | W5 + W10 | §7.2 | W2 + W11 |
| §5.4 | W10 (caps enforced at the boundary) + W12 (store-level quota values) | §7.3 | W12 |
| §6.1 | W13 (including `sync_exclude_imports`: the publish-set filter, its citation closure and its upload-only scope) | §7.4 | W12 + W16 |
| §6.2 | W8 | §7.5 | W16 |
| §6.3 | W6 | §8 | W5 + W10 |
| §6.13 | W13 (the partial-venue hint) | §6.14 | W13 |

§9 is **not** distributed by prose. An earlier draft claimed it was, while only
six of its buckets were named by any unit — leaving *Existence*,
*Soft-delete join coverage*, *Classification*, *Deletion*, *Attach and restore*
and *Client isolate and robustness* gated by nothing, two of them the data-loss
buckets. Ownership is now explicit:

| §9 bucket | Owning unit(s) |
| --- | --- |
| Wire format | W1 + **W18** (every normalisation clause: both form vectors, the collision, idempotence and derived-rebuild clauses) + **W5** (the client half of the base64url sync-ID header encoding, including the unconditional-encoding vector) + **W10** (the server half — decode, and `401` on malformed input) |
| Cross-kind identity | **W1** (the manifest's kind nesting) + **W4** (the baseline's `kind` column) + **W6** (the merge keeping two same-id records of different kinds apart) |
| Merge | W6 |
| Existence | W6 (the general baseline-absence guard on §6.4) + **W8** (the fresh-attach exclusion, which is §6.2's clause and cannot be asserted by a unit that never attaches) |
| Soft-delete join coverage | **W17** |
| Write-path invariants | **W17** (I1, I2 and I1's exception) + **W18** (the write-path normalisation and sanitisation clauses, and the inbound no-op vector) |
| Classification | W2 (registry property test, including the allow-list bijection) + W6 (inbound apply) |
| Reconciliation | W7 + **W14** (the baseline-absence pair is queued by W7, but "keep both" only completes when a resolution renames the live row, which is W14's surface) |
| Dedupe | W8 |
| Quarantine and repair | W9 |
| Deletion | W7 |
| Attach and restore | W8 (attach, including post-confirmation replacement attach) + W9 (restore) |
| Server | **W5** (the sync-ID bound, typed missing-store outcomes, no-auto-create client rule and the client half of `id_key` agreement) + **W10** (`ETag`/`If-None-Match`, `Content-Type`, the blob-namespacing and path-safety clauses, the `{deviceId}`/`{hash}` format clauses, the base64url decode and its `401`, the **endpoint-split clauses** — `GET` on an unknown store `404`s and creates nothing, `POST` mints a fresh epoch, `POST` against an existing store is `409` and mints nothing — the **budget-accounting clauses**, that all four failure outcomes increment the server-wide counter and successes do not, and the saturated-limit clause: a request resolving an existing store still succeeds while the counter is shedding) + **W12** (the `DELETE` grace-window clause and the no-logging clauses, including that no log line carries a raw `{deviceId}`) + **W16** (the plaintext-refusal clause, and the rate-limit clauses — the per-IP and server-wide failure limits, the separate store-creation cap and the cost of a `POST /v1/blobs/batch` and of a `PUT /v1/blobs/batch` — each checked against the running configuration rather than the code, because a limit present in the source and absent from the deployment is exactly what these clauses exist to catch — not because they carry §8's bound, which rests on entropy) |
| User-visible sync obligations | **W13** (the `sync_exclude_imports` publish-set clauses, partial-venue hint, backup offer, create-or-connect choice, and missing-collection explanation and confirmation) |
| Client isolate and robustness | W6 (isolate plus coalesced replacement-required pause) + W5 (redirect, certificate and loopback *behaviour*, client-side decompression abort and no-auto-create outcome) + **W17** (the certificate-affordance source scan) + W10 (store lifecycle) + **W13** (the no-network-call-while-unconfigured clause, §6.12 trigger clauses and network-silent replacement cancellation) |

A bucket split across units is split by clause, not left jointly owned: each
unit's **Done when** names the clauses it carries. §10 (deferred) is owned by
nobody by definition — but two of its entries were shipping prerequisites rather
than deferrals: the **privacy-policy amendment**, carried by W15 and made by
#1115 and #1330, and
**alerting, retention proof, break-glass authorisation and lost-ID support**,
carried by W16 and exercised in `.github/tracking/adr-004/evidence/W16.md`. They are named rather than located, because an earlier draft
said "its last two entries" and §10 has since gained the certificate-pinning
deferral at the end — a positional reference into a list that grows silently
stops pointing at what it meant.

## 10. Relationship to repository work tracking

The grouping below is **mine, not the ADR's.** An earlier draft of this document
said "the ADR anticipated seven issues"; it does not. I carried the list forward from my own planning notes and
attributed it upward, which is the failure this repository's own guidance names
— grep for the property, not the citation — committed in the same document that
records two other instances of it. The grouping remains a useful human overview,
but execution is tracked at the W0–W18 unit boundary in
`.github/tracking/adr-004/`, not in GitHub Issues.

The finer-grained unit records are intentional: a track spanning W1 through W3
cannot say which prerequisite is blocking, while one file per unit lets parallel
PRs update their own state without conflicting:

| Track | Units |
| --- | --- |
| *(shipped — #898)* | W0 |
| Protocol + client engine | W1, W2, W3, W6 |
| Identity + pairing | W5, and W13's pairing flow |
| Fresh attach + dedupe | W4, W7, W8, W9, W14 |
| Athenaeum server | W10, W11 |
| Server ops | W12, W16 |
| Settings & status UI | W13's blade, enablement and status surface |
| Privacy policy amendment | W15 |
| Standing invariants | W17, W18 |

W13 spans two tracks, because pairing *is* a screen in the settings blade and
splitting it puts one flow under two owners. W17 and W18 share a track and do
not fit the others at all, which is the point of them: W17 is the standing owner
of the invariant gates, and W18 is the only work here that changes stored user
rows outside a sync path. They remain distinct work units, and W18 is tracked as
a migration rather than a feature.

## 11. Planning decisions

The previously open plan-level choices were decided by `ibanner56` on
2026-09-01:

1. **Schedule W10 early** and provide a live endpoint before W6 client-engine
   development.
2. **Use qualitative C6 exit criteria**: ordinary low-volume use, repair of
   observed breakage, and an explicit maintainer decision to proceed.
3. **Track implementation without GitHub Issues**, using repository work-unit
   records projected onto a GitHub Project.
4. **Offer a user-initiated backup export before first connection**, never an
   automatic export.
5. **Require confirmation before replacing a previously used missing store**,
   explaining that it may have expired through inactivity or been removed.
