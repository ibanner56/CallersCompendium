# Specification: Device Sync and the Athenaeum protocol

*Normative companion to [ADR-004](../adr/004-device-sync-and-athenaeum.md) and
[design/sync.md](sync.md). Version 1 of the wire protocol.*

## 1. Status and scope

This document specifies what a conforming Device Sync client and a conforming
Athenaeum server must do. It is the implementable artifact: schema, wire format,
HTTP contract, algorithms, limits and conformance tests.

It deliberately carries **no rationale**. Every rule here was argued somewhere,
and that argument lives in [sync.md](sync.md), which records the alternatives
considered, the defects each rule prevents, and the reasoning behind every
choice. Where the two disagree, the ADR governs the decision, this document
governs the behaviour, and `sync.md` explains why — a disagreement between them
is a defect in one of them and should be reported rather than resolved locally.

It also carries **no schedule**. The order in which these sections are built,
what may proceed in parallel, and the checkpoints between are in
[sync-implementation.md](sync-implementation.md), which is a plan rather than a
contract: nothing there constrains a conforming implementation.

**Conformance language.** MUST, MUST NOT, SHOULD, SHOULD NOT and MAY are used as
in RFC 2119. A requirement stated without one of those words is descriptive.

**Out of scope:** end-to-end encryption, local-network discovery, server-side
merging, user accounts, and any sharing of fields not classified `shareable`.

## 2. Terminology

| Term | Meaning |
| --- | --- |
| **sync ID** | A diceware passphrase naming one store — its address on the server, classified `storeAddress` (§3.3). Not a secret and not authentication material: §5.1 carries its *encoding* in the `Authorization` header as a transport mechanic. |
| **store** | Everything held under one sync ID. |
| **device** | One installation. Holds a baseline and publishes one manifest. |
| **peer** | Any other device attached to the same store. |
| **blob** | One record, serialised, content-addressed. |
| **manifest** | One device's map of record id → content hash. |
| **baseline** | A device's record of what it last agreed with its peers. |
| **epoch** | An opaque 128-bit value identifying one incarnation of a store. |
| **pass** | One complete sync cycle. |
| **quarantine** | Local state of a record whose timestamps are implausible. |
| **detach** | Stop syncing on *this* device: forget the sync ID and the baseline locally. The forgetting is local and never waits on the network. Afterwards the client MAY make one best-effort request to remove this device's own manifest, and only when every entry of it is already carried by a peer manifest (§3.3, *detach clean-up*); otherwise it leaves this device's manifest and every blob on the server. (A client resetting its whole database removes its own manifest unconditionally first; §3.3, *reset-time self-removal*.) It affects no peer's data. |
| **wipe** | Destroy the whole store server-side via `DELETE /v1/store`, for every device at once. Not reversible, and not what the Settings detach control does. |
| **report** | Surface a condition to the user as a non-blocking notice that survives the pass which raised it. Reporting MUST NOT block a write, gate a pass, or require a gesture to clear. Distinct from `review_queue`, which holds candidate *records* awaiting a decision: a report names a condition, not a pending choice. |
| **tick** | The smallest interval the timestamp storage representation can distinguish. Currently **one second**: `DateTimeColumn` persists as a unix second count, so a sub-second increment does not survive a write. Every `+ 1 tick` in this document means this quantity, not a fixed millisecond. |

## 3. Data model

### 3.1 Schema migration

**This section is implemented.** It landed as schema **v25** (PR #901, with a
follow-up in #903), before any other Device Sync work and on its own, as
required below. It is recorded here in the imperative because it states the
contract the shipped migration must continue to satisfy, not because it is
outstanding.

The migration MUST land before any other Device Sync work, on its own.

Eight tables, twenty columns:

| Table | Adds |
| --- | --- |
| `settings` | `updated_at`, `deleted_at`, `existence_at` |
| `choreographers` | `updated_at`, `deleted_at`, `existence_at` |
| `tags` | `updated_at`, `deleted_at`, `existence_at` |
| `published_sources` | `updated_at`, `deleted_at`, `existence_at` |
| `custom_field_defs` | `updated_at`, `deleted_at`, `existence_at` |
| `venues` | `updated_at`, `deleted_at`, `existence_at` |
| `dances` | `existence_at` |
| `programs` | `existence_at` |

`dances` and `programs` already carry `updated_at` and `deleted_at`.

Schema v34 also adds the ordered, syncable `difficulty_levels` table:

| Table | Adds |
| --- | --- |
| `difficulty_levels` | `updated_at`, `deleted_at`, `existence_at` |

Each difficulty-level row is carried as a `difficultyLevel` record (§4.3), and
`dances.level_id` contains its stable ID.

Six `_db.delete(` call sites across six repositories MUST convert from hard to
soft delete: `settings`, `choreographers`, `tags`, `published_sources`,
`custom_field_defs`, and `VenueRepository.delete`. The `restore()` paths on
every kind MUST stamp `existence_at`.

`VenueRepository.hardDelete` is **not** converted to an unconditional soft
delete. It exists solely to revert a just-committed import batch, and a
rollback that left tombstones behind would advertise the removal of a record
no other device saw. `DanceRepository` and `ProgramRepository` set the
precedent: both keep a hard-delete path on a kind that already soft-deletes.

It is nonetheless **subject to the forfeiture rule below**, as every
hard-delete path is: a record already named by a final manifest snapshot is
tombstoned rather than erased, because peers may hold it live and erasing it
locally would have the next pass download it back. So the erasure applies to
records that were never selected for publication, which is the ordinary case
for an import the user undoes before a pass runs. An earlier draft of this
paragraph said the method "stays a hard delete" without that qualification,
which contradicted the forfeiture rule thirty lines below it and would have
licensed exactly the resurrection this section exists to prevent.

`hardDelete` MUST also retain any row still referenced by a surviving record,
including a tombstoned one. `programs.venue_id` is not a foreign key, so
nothing at the database level rejects erasing a venue a tombstoned program
still names — but that reference is user-visible data on the program (the
venue it names), and erasing the venue out from under it would silently
orphan the reference, with nothing to tell the user their program's venue
disappeared.

That retention outranks the forfeiture rule above, and "retain" means **leave
the row alone**, not "tombstone it instead of erasing it". Every venue read
filters `deleted_at IS NULL` and the program writer refuses to link a
tombstoned venue, so a tombstone orphans a live referencing program exactly as
an erasure does; a published *and* still-referenced row is therefore kept live.
*Amended 2026-10-30 (B9):* for a program in Recently Deleted the two now
differ, because restoring the program revives a tombstoned venue (§6.8, as
amended the same day) but cannot bring back an erased one. That is a further
reason to retain the row, not a reason to tombstone it.
Forfeiture exists to stop a peer re-downloading a row this device erased,
which a row nobody deleted cannot trigger.

**The generic hard-delete hatch.** The shipped migration also added a
`permanent: true` parameter to `delete()`/`remove()` on six repositories —
`settings`, `choreographers`, `published_sources`, `custom_field_defs`,
`tags` and `venues` — which bypasses the tombstone and removes the row
outright; `UserGlossaryRepository.delete` has since gained one, and
`VenueRepository.delete` lost its own on 2026-12-22: nothing in the app used it,
and it counted live programs only, so it would have erased a venue a tombstoned
program still named.
`TagRepository`, `PublishedSourceRepository` and `CustomFieldDefRepository` also
have a batch `hardDelete` over the same hatch, while
`VenueRepository.hardDelete` (above) and `DifficultyLevelRepository.hardDelete`
are hatches of their own. Every one of these
kinds produces blobs (§4.3). An earlier version of this paragraph
named five repositories and omitted `tags`, which is how that hatch shipped
from `v0.2.0-beta` with no referential guard at all (issue #1357).

**Retention applies to every cascading hatch, not only to venues.**
`dance_authors`, `dance_interpreters`, `dance_tags`, `dance_sources` and
`custom_field_values` are
all `ON DELETE CASCADE`, so erasing a choreographer, tag, published source or
custom field definition that a **tombstoned** dance still references destroys
that dance's credit, tag, citation or value, and the dance comes back without
it on restore. Each of those hatches MUST therefore refuse the erasure when
any join row still names the parent. Venues and the cascading parents resolve
that refusal differently, and both are deliberate:

| Hatch | Referenced only by a tombstoned owner |
| --- | --- |
| `venues` (soft reference, no FK) | retained **live** — the surviving program has no other way to show its venue |
| cascading parents (FK cascade) | **tombstoned** — the join row survives for the owner's restore, and the parent still leaves every live view, which is what import rollback needs |
| `difficulty_levels` (FK, no `ON DELETE` action) | **tombstoned**, as a cascading parent — the erasure would fail the foreign key, and the tombstone keeps `dances.level_id` valid |

A **live** owner blocks either kind outright, with a `StateError`.

*Amended 2026-10-30:* the `difficulty_levels` row was added when the local
level guard stopped counting tombstoned dances (§6.8, amended the same day).
Until then, import rollback asked a guard that counted them before calling
`DifficultyLevelRepository.hardDelete`, so the hatch never met this case.
`hardDelete` now enforces both itself: it refuses a level a live dance uses,
with `DifficultyLevelInUse`, and tombstones one that only a tombstoned dance
names.

A hard delete is permitted **only** where the record can never have been
published to a peer and has no conservative publication-attempt marker. A
tombstone is worth its storage only when there is somebody to inform;
conversely, a row a peer holds live cannot be removed locally without the next
pass taking the "absent from baseline, present remotely → download" path
(§6.3) and restoring it, reversing the deletion on every pass.

That condition is enforced where the hard delete happens, not assumed of each
caller. The repositories' hard-delete paths read the durable marker (§3.2,
written at §6.3 step 7) and **tombstone a marked record instead of erasing it**:
`DanceRepository.hardDelete`, `ProgramRepository.hardDelete` and
`VenueRepository.hardDelete`, `ChoreographerRepository.delete(permanent: true)`,
and the permanent deletes of the other record kinds. A pass writes the markers
in a transaction that first checks that no record it would mark for the first
time was hard-deleted since the scan, and builds again under the lock when one
was, so a hard delete that lands on either side of the marker leaves a tombstone
or leaves the record out of the manifest. Its production callers divide in two:

- **Safe by construction** — settings keys with no `shareable` classification,
  such as the editor draft keys (`editor_draft:<id>`,
  `program_editor_draft:<id>`), which are never published (§3.3).
- **Guarded by the marker** — import undo, on every record kind an import can
  create. `ImportSession` is in memory, so the
  undo window lasts as long as the user leaves the screen open, and a pass can
  land inside it: Device Sync is opt-in, but once it is on, an import's own
  writes arm the debounced post-change pass (§6.12). If a pass has published the
  import, undo tombstones its rows and peers receive the deletion; rows no pass
  has marked are still erased. A venue a surviving program row still names, a
  tombstoned one included, is kept live rather than orphaning that reference
  (#1357). `app/test/sync/sync_import_undo_two_device_test.dart` runs the whole
  sequence on two devices: import, a pass that publishes it, undo, and the
  passes after.

*Amended (#2266):* this section used to say the condition was "currently
assumed, not enforced", and that nothing excluded a pass from landing inside an
import's undo window. The pass can land there, and the repositories' marker
check is what makes that safe. The first of the two options below (suspending
sync for the session) is not implemented and not needed.

A client implementation MUST either suspend sync for the duration of
an undoable import session, or treat a publication attempt as forfeiting the
right to hard delete — falling back to a tombstone for any record this device
has named in a final manifest snapshot selected for publication. This client
takes the second route. The marker is written before blob negotiation, so a
failed negotiation, upload, or manifest `PUT` may conservatively leave a marker
even when no peer could fetch the bytes. That over-mark is intentional: the
alternative is silently losing the ability to publish deletion evidence. The
sibling case has already shipped as a real defect once: an import undo left a
*revived* row live (#903), which would have outranked that deletion on every
peer.

A client taking the forfeiture route MUST evaluate that predicate against the
durable marker in §3.2, written at §6.3 step 7, and MUST NOT evaluate it against
the baseline. A baseline entry advances only where a peer was observed to carry
this device's content hash (§6.3 step 9), so it records *confirmed agreement*,
not *exposure*. Exposure begins at the manifest `PUT` in step 8, so a baseline
test leaves a window between one pass's step 8 and the next pass's step 9 in
which the bytes are already reachable server-side while the check still answers
"never published" — a narrower version of the hole this rule exists to close.

**Backfill.** `updated_at` is stamped at migration time. `existence_at` MUST be
backfilled as:

| Row state at migration | `existence_at` |
| --- | --- |
| live | a single constant `T₀`, identical for every live row |
| already soft-deleted | that row's `deleted_at` |

`existence_at` MUST NOT be backfilled from `updated_at`.

**Per-kind delete semantics.** Converting to soft delete changes behaviour that
`DanceRepository` does not model, because dances are the parent in these
cascades:

- Every read that joins through to a soft-deletable parent MUST filter
  `parent.deleted_at IS NULL`. Soft delete does not fire the FK cascade that
  previously cleared `dance_tags`, `custom_field_values` and `dance_sources`.
- The referential guards in `ChoreographerRepository`, `VenueRepository`,
  `PublishedSourceRepository` and `CustomFieldDefRepository` MUST be kept, and
  `TagRepository`'s erasing branch MUST carry one (it did not until issue
  #1357). A **live** owner blocks the delete outright; see §6.8. A tombstoned
  owner does not block it, but it does downgrade an erasure to a tombstone
  under the §3.1 retention table — so a tombstone applies both where the entity
  is unreferenced and where its only surviving references are held by
  tombstoned owners.
- Any purge added here MUST refuse to hard-delete an entity still referenced by
  a live record. Where the reference is a cascading join row held by a
  *tombstoned* owner, the erasure MUST still be refused — the cascade would
  destroy that owner's data — per the retention table in §3.1.

### 3.2 Sync-local tables

These are a schema change **beyond** the migration in §3.1, belonging to the
sync implementation. Every one is `deviceScoped` except where noted, and each
MUST be classified in the PR that creates it or the coverage ratchet fails.

| Table | Columns | Classification |
| --- | --- | --- |
| baseline | epoch, and per record `kind`, `record_id`, wire hash, `body` hash | `deviceScoped` |
| baseline | the last published manifest's hash and confirmation time (§6.3 step 8) | `deviceScoped` |
| `peer_manifests` | `epoch`, `body` | `deviceScoped` |
| `peer_manifests` | `peer_id`, `etag` | **`protocolIdentifier`** |
| `id_aliases` | `losing_id`, `surviving_id`, `kind` | `deviceScoped` |
| `pending_deletions` | `kind`, `record_id`, `tombstoned_at`, `tombstone_hash` | `deviceScoped` |
| `pending_deletions` | `tombstone_blob` | **`shareable`** |
| `review_queue` | `kind`, `record_id`, `counterpart_id`, `reason`, `candidate_blob`, `candidate_hash`, nullable `local_hash`, `queued_at` | `deviceScoped` |
| `published_records` | `kind`, `record_id` | `deviceScoped` |
| `normalisation_skips` | `table`, `column`, `record_id` | `deviceScoped` |
| `retained_sync_fields` | `kind`, `record_id`, `whole_record` | `deviceScoped` |
| `retained_sync_fields` | `payload` | **`shareable`** |

`tombstone_blob` is `shareable` because it is record content that is
re-transmitted, not device bookkeeping. `retained_sync_fields.payload` is
`shareable` for the same reason (§6.7): parts of a peer's record that this build
does not sync, put back into what it shares. Its content is unknown to this
build by definition, so it is classified the most cautious way that can still
travel — `unclassifiedPersonal`, `thirdParty` — as the maintainer decided.

`peer_manifests` keeps each peer's last verified manifest and its `ETag`
(§5.2), except one listing a record kind this build does not know (§4.5). `peer_id` is another device's per-attachment id, read from the store's
device list and sent back to that store in a manifest request path, so it is a
`protocolIdentifier`, as this device's own id is. The `etag` goes back in
`If-None-Match`, so it is a `protocolIdentifier` too: an opaque validator that
carries no user data and is returned only to the server that issued it.
`deviceScoped`'s "any route" is absolute, so a value the protocol must put on the
wire cannot take that class. The kept `body` names the peer's id too and is
never sent anywhere.

`retained_sync_fields` is record content, not store state: it MUST survive an
epoch reset and a detach, like the record it belongs to. A restore of either
mode and an archive import MUST clear no row: a local edit keeps the kept parts
and these writes are no different, and a record a restore writes
is stamped at the backup's creation time (§6.11), still newer than a
peer's copy that has not changed since, so a body without the
kept parts would win last-writer-wins and strip them from the peer on every
device (§6.7). *Amended 2026-11-11 (SYNC-1): this sentence said a restored
record "is stamped at restore time, newer than the peer's copy". The rule it
supports is unchanged.* A replace restore deletes the old records first, but the row of a
record the backup restores under the same id survives and is put back, and the
row of a record the backup does not hold is dropped by the next snapshot, as
below, so the restore need not clear anything. A row MUST follow its
record when two identities become one, and MUST go when its record is
hard-deleted or purged;
every snapshot drops a row whose record no longer exists, so third-party
content never outlives its record. Only the sync engine writes it, so a write
does not schedule a pass.

**Lifecycle.** All are scoped to the store identity except `published_records`
and `normalisation_skips`, which are treated separately below. `id_aliases`,
`review_queue` and `peer_manifests` clear with the baseline. `pending_deletions` MUST survive an
epoch reset and MUST clear on detach; after a restore its rows MUST be
revalidated against the restored data.

`normalisation_skips` records `(table, column, record_id)` for every row §4.1's
pass left un-normalised — because its target value is occupied, because the
value's own object keys normalise to one key, or because the value cannot be
normalised at all (a JSON column holding malformed text). It is
`deviceScoped` as bookkeeping rather than as content: it stores no name, only
the address of a row, and unlike `pending_deletions`' `tombstone_blob` nothing
in it is ever re-transmitted. Storing the target value would make part of the
row `shareable` for no gain, since §4.1 requires retry to re-derive the target
from the live column anyway.

**It is not an inventory of rows other subsystems cannot read.** This table
records what the normalisation pass could not rewrite, and nothing else. A row
may be absent from it and still be undecodable by some other reader, and present
in it and perfectly decodable. A consumer that needs the second question — *can
this row be read?* — MUST ask that reader, not this table. Keying any gate on
`normalisation_skips` being empty is therefore not a totality argument for
anything except the pass itself.

Its primary key is `(table, column, record_id)`, for the reason §4.1 gives: a
duplicate entry would make a row block itself. Growth is bounded by the number
of rows the pass could not repair, which is bounded in turn by the `UNIQUE`
collisions and un-normalisable values the user's own library contains — normally
zero, and each entry is one row address rather than content. It shrinks as repairs land, so
unlike `published_records` it needs no monotonic-growth argument.

**It is the only entry here that is not store state at all**, and an
implementer who copies the nearest visible precedent will get it wrong in a way
that loses data repairs silently. `id_aliases` and `review_queue` record
conclusions drawn *about a particular store*, so clearing them with the baseline
is right. A local `UNIQUE` collision between two Unicode forms is a property of
**this device's library**: it is equally true before the device ever attaches,
while it is attached, and after it detaches, and no epoch reset makes it false.
So `normalisation_skips` MUST NOT be cleared on an epoch reset and MUST NOT be
cleared on detach — clearing it on a `409` would silently drop owed repairs and
leave rows un-normalised for the life of the install, with the completion marker
still asserting the work was done.

Individual entries also retire when the row they name is hard-deleted, which
§4.1 assigns to retry rather than to the delete paths. Restore is the one event
that clears the table wholesale, and §4.1 gives the reason: a
restore introduces rows the pass never scanned, which entry-by-entry
revalidation cannot discover. Both the marker and this table clear together so
the pass runs again.

`published_records` is required only of clients taking §3.1's forfeiture route.
It is **not** store-scoped bookkeeping and does **not** share
`pending_deletions`' lifecycle: it MUST NOT be cleared on an epoch reset, on
detach, or on restore. It is monotonic — an entry is written and never removed.

It records an irreversible publication-protection decision: a record was named
by a final manifest snapshot and marked before blob negotiation. It does not
prove that the bytes left this device or that a peer fetched them; a failed
negotiation, upload, or manifest `PUT` can leave an intentional over-mark.
An epoch reset un-publishes nothing: peers that already downloaded a record
still hold it live, and that liveness is exactly what forfeiture guards against.
**Detach un-publishes nothing either**, and it is worth being precise about why,
because a store-scoped reading is the intuitive one. Detach forgets the sync ID
*locally* (§6.2 step 3). The detach clean-up (§3.3) may then
`DELETE /v1/manifests/{self}`, but only when every entry of that manifest is
carried, with the identical hash, by a peer manifest written strictly later
than it — so every publication it named stays reachable through the store's other manifests, and a successful
publication remains reachable while any manifest references it. The marker is
retained because a failed attempt cannot later be distinguished from a
publication that peers may have fetched. Clearing on detach would convert "the
deletion sticks" into "the deletion silently reverts", which is the defect this
rule exists to prevent.

*Amended 2026-10-02: this paragraph said detach does not
`DELETE /v1/manifests/{self}`. It now may, under the detach clean-up's
reflected-everywhere condition (§3.3); the conclusion is unchanged, because
that condition is exactly "no publication becomes unreachable".*

Restore needs no revalidation for the same reason it needs no clearing: the
marker's only consumer is the forfeiture check at hard-delete time, so a row
naming a record the restore removed is never read, and one naming a record the
restore brought back is still correct.

**No retirement rule, deliberately.** `id_aliases` retires on a content bound —
no current peer manifest lists the losing id (§6.6) — and that bound is not
available here. This device's own manifest is one of the manifests keeping the
record reachable, and it survives detach unless a peer manifest carries every
entry of it (§3.3), though a client that resets its database removes it
unconditionally (§3.3, *reset-time self-removal*); retiring against peer manifests alone would ignore it. The failure modes are also asymmetric, which is what settles
it: a wrongly-retired alias skips and reports one record, while a
wrongly-retired marker silently resurrects a deletion. Growth is bounded by the
number of records ever selected for publication rather than by activity: one
`(kind, record_id)` pair per record. Each row is smaller than the baseline entry
for the same record, which additionally carries a hash — but the row *counts*
diverge, because the baseline is rebuilt on an epoch reset and drops purged
records while this table is rebuilt by nothing. On a device with churn this
table MUST be expected to hold more rows than the baseline. The bound is
therefore absolute rather than relative: tens of bytes per pair, so a device
that has selected 100,000 records for publication over its lifetime carries a
few megabytes.
An entry MUST be retained even after its record is tombstoned and purged.

**A permanently deleted record stays published.** When the user permanently
deletes a dance or program this marker names, the client blanks it instead of
erasing it: the body is reduced to the kind's empty values with a placeholder
title, `deletedAt` is set to the unix epoch, which is what hides it from
Recently deleted, and `updatedAt` is stamped after the content it replaces. Its
`retained_sync_fields` row goes with the content. The record is still a
tombstone, still in this device's manifest, and its marker
stays. It goes on advertising the deletion, and because content among copies
that agree on existence is decided by the greatest `updatedAt` (§6.4), every
peer replaces its own copy of the body with the blank one. The epoch `deletedAt`
is carried on the envelope like any other, so it hides the record on every peer
running a build that knows the mark, and after a restore. An older build shows
it in Recently deleted under the placeholder title.

The retention purge treats an expired published record the same way, with two
differences, both the implementer's choices rather than part of the decision
below:

- `existenceAt` is left alone. Expiry is not a new deletion, and any later
  stamp could outrank, or tie with, a revival a peer made after the record went
  to the trash. A peer holding the same tombstone ties with it and, on a build
  with the tie rule in §6.4, takes the mark. A build without that rule keeps its
  own `deletedAt` and republishes the blank body with it, so the two copies tie
  on `updatedAt` with different bodies and both devices report
  `equalUpdatedAt` on every pass until it is updated. Nothing is lost: both
  copies are the same blank deletion. Advancing `existenceAt` would avoid the
  report but can tie with, and so delete, a revival stamped one tick after the
  trash; the report was judged the lesser cost.
- It never rewrites the records citing a dance. The purge, like the startup
  sweep that finishes earlier marks, runs before the first sync pass, possibly
  on a device that has been offline for weeks, and restamping its stale copies
  of those records would overwrite other devices' edits. A dance a program slot
  or a related-dance link still cites keeps its title until nothing does. Only
  the user's own Permanently delete rewrites citers.

*Amended 2026-10-30 (LIFE-2): the maintainer decided on 2026-10-29 (round 2,
`R2-life2-retire`) to hide and blank such a record and not to retire it, so
the "no retirement" rule above stands unchanged.*

*Amended 2026-10-30 (LIFE-2 follow-up): the maintainer decided on 2026-10-30
("Blank on retention too") that the retention purge blanks an expired published
record as well, as described above.*

`review_queue` has a review surface of its own, `sync_review_screen.dart`:
`import_review_screen.dart` reviews dances only. A generic keep-both-or-merge
list suffices; no per-kind editors are required.

### 3.3 Classification dependency

Device Sync holds no allow-list of its own. It reads `EgressClass` from the
privacy registry (`field_registry.dart`, `settings_registry.dart`).

- `shareable` — MAY travel.
- `deviceLocal`, `deviceScoped`, `derived`, `protocolIdentifier`,
  `storeAddress` — MUST NOT be serialised into a blob.

**`protocolIdentifier` is a fifth `EgressClass`, added by this programme.** It
covers a value the protocol MUST put on the wire in order to function, and which
carries no user data by construction: `sync_device_id` is the only such value
here (since widened: see the amendment below). It is not `deviceScoped`, because that class means *never transmitted by
any route* and this one is transmitted on every request; it is not `shareable`,
because a receiving device that adopted the sender's value would give two
devices one manifest. A `protocolIdentifier` value MUST:

1. be generated locally from a cryptographically secure source, and derived from
   no device, user or hardware attribute;
2. never be serialised into a record blob, exactly as the other four
   non-`shareable` classes;
3. never be **applied** from a received record or envelope — a device's own
   identifier is minted locally for each attachment and only ever read from
   local storage; and
4. carry a stated retention bound wherever the server durably records it,
   including logs (§7.3) — for `sync_device_id` that bound is the store's
   lifetime rather than the device's, which the paragraph below states
   plainly because it is weaker than it reads.

*Amended 2026-12-22 (#1757): `sync_device_id` is no longer the only value in the
class. By the maintainer's decision of 2026-10-14, recorded in
[sync.md](sync.md), it also holds two values a device keeps with a peer's
manifest: that peer's device id (`peer_manifests.peer_id`) and the `ETag` the
manifest was served with (`peer_manifests.etag`). The server issues the `ETag`,
so rule 1's local generation does not describe it.*

Rule 3 is the one no other class expresses. `shareable` permits adoption and
`deviceScoped` forbids it only by forbidding transmission outright, so a value
that must travel *and* must never be adopted had no correct classification
before this member existed.

**`sync_device_id` identifies one attachment, not one installation.** Detach
and wipe MUST erase it with the sync ID, and pairing MUST erase any value an
earlier attachment left behind, so every attach — first attach, re-attach after
detach (to the same store or another), and a new endpoint — publishes under an
identifier minted for it. A value kept across attachments would let the server,
or anyone reading its logs, link a device's old store to its new one, and
moving to a new store is exactly the step this design tells a user to take to
stop syncing with someone who still has the old sync ID (§6.14 item 2). Two
paths keep the identifier because they are not new attachments: confirming a
replacement store (§6.3 step 1) and the automatic rejoin on a changed epoch.
Both re-use the same sync ID, whose derived `id_key` already links them, so a
new identifier there would buy no unlinkability.

The cost falls on re-attaching to the **same** store. The previous
attachment's manifest can stay on the server under its old identifier, and then
it appears as another device: it occupies one of §5.4's device slots, keeps its
blobs reachable, and, because it lists this device's own hashes, counts as a
peer carrying them in §6.3 step 9's baseline advance, until it is removed under
*Other devices*. Recognising it as this device's would need exactly the link
between attachments that the rule removes. The detach clean-up below removes it
in the common case, where the other devices already have everything it lists;
it remains when they do not, or when the attempt could not be made.

For §6.9's per-peer judgement such a leftover manifest reads as **asleep** — it
never publishes again — so it raises no notice. It still lists the hashes this
device published before it detached, so the *Other devices* line for it counts
as waiting only what changed since, and a record unchanged since that detach is
not counted as waiting for it even when no live device has it.

**A library restored from a device backup.** On Android, Auto Backup and
device-to-device transfer copy the app's database, and so do an iCloud or
computer backup and iPhone-to-iPhone transfer on iOS. The copy carries
`sync_device_id`, `sync_id` and `sync_enabled`, so a phone set up that way
would publish under the identifier of the device it was copied from, which may
still be in use: two devices with one manifest, by a route no envelope check
sees. The client therefore keeps, on Android and iOS, a marker file where device
backup does not copy it (Android: `noBackupFilesDir`; iOS: Application Support,
with `isExcludedFromBackup` set), and a settings flag in the library,
`no_backup_marker_written`. The marker MUST NOT be kept anywhere the system
clears on its own (a cache or temporary directory): one that vanished on a
device that was never restored would read as a restore, and a false restore
costs the user their sync, where a missed one costs only what this paragraph
existed to prevent. At start-up, after migration and before anything reads the
Device Sync settings (`restored_copy_check.dart`):

1. **No flag:** the first start of a build that keeps the marker, on a fresh
   install or after an update. Every install that updates has a library and no
   marker yet, so the missing marker means nothing here. The client writes the
   marker, then the flag, and changes nothing else. The flag is written only
   once the marker is in place, because a flag beside a missing marker is what
   a restored copy looks like.
2. **Flag and marker:** an ordinary start.
3. **Flag, no marker:** a restored copy. In one transaction the client erases
   `sync_device_id`, sets `sync_enabled` to `false` and removes the flag; it
   then writes the marker and the flag as in rule 1, and says why Device Sync
   is off if it was on. A start interrupted before the transaction commits is
   recognised again. If the marker cannot be written afterwards, the failure
   is logged and the notice still shown; with the flag gone, the next start is
   rule 1, so a sync the user has turned back on is not turned off again.

Any other failure to read or write the marker or a setting is logged and
changes nothing: the start goes on with Device Sync as it was. The notice is
shown once, at that start; an app closed before it appears does not show it
again, and Device Sync's own section still shows that sync is off. Desktop platforms
keep no marker and run no check; a desktop library moves by copying files or by
the app's own backup file, and no desktop folder is known to be skipped by its
backup tools.

When the user turns Device Sync on again, the next coordinator mints a new
identifier, as it does whenever none is stored. The restored copy keeps its sync ID, endpoint and
sync-local tables, so it resumes steady-state sync with the copied baseline
rather than attaching afresh. Its first pass publishes in full, because the
store does not list its new identifier and so its last publication is not
current (§6.3 step 8). The identifier it gave up stays with the device the
library came from. Nothing is sent on restore: the detach clean-up below does
not run, and the store keeps the old device's manifest, which is that device's
own as long as it is in use.

The check cannot tell another device from the same one restored. A reinstall
on Android, whose Auto Backup puts the database back, and a phone erased and
restored from its own backup are treated as restored copies too, as is a new
phone whose old one has been wiped. There the old identifier is no longer in
use, and its manifest is the leftover the re-attach paragraph above
describes: it occupies a device slot and counts as a peer until it is removed
under *Other devices*, since manifests do not expire per device (rule 4's
bound, below). That is the cost of not linking
installations, the same one re-attaching already pays.

**Known gap:** a backup taken by a build older than this one holds no flag, so
restoring it reads as rule 1, an update, and the copy keeps the old identifier.
So does any copy whose marker a backup carried despite its exclusion. Neither
can be told apart from a genuine update or an ordinary start without the link
between installations this check avoids.

*Amended 2026-11-27 (pre-release audit finding PRIV-03): added. The maintainer
chose a marker kept out of device backup, and that a restored copy gets a new
identifier with Device Sync off until the user turns it on. The flag that keeps
an update from reading as a restore, the marker's locations, erasing the
identifier rather than minting at start-up, and saying nothing when sync was
already off were the implementing change's calls, not the maintainer's.*

**Detach clean-up.** After detach has committed its local clear, a client MAY
make one attempt to `DELETE /v1/manifests/{self}` for the attachment it has just
left. It MUST NOT delay or fail the detach, MUST NOT be retried later, MUST hold
the sync ID, endpoint and old device ID only in memory for its duration, and
MUST be abandoned if a new pairing starts or Device Sync is turned off. It MUST NOT send the `DELETE` unless
every one of these holds:

1. the connection would permit a pass under §6.12 (online, and not metered while
   *Sync only on Wi-Fi* is on), and Device Sync is on;
2. `GET /v1/store` succeeds and lists at least one device other than this one;
3. `GET /v1/manifests/{self}` succeeds (a `404` means there is nothing to do);
4. every other listed device's manifest is fetched, well formed, and in the
   store's current epoch; and
5. **every entry** of this device's server-side manifest — kind, id and hash,
   leaving out settings withdrawn from sync (§6.7) —
   is carried with the identical hash by at least one of those manifests
   **whose `writtenAt` is strictly later than this device's own manifest's**.
   Hashes are compared raw, with no alias resolution: that can only make a
   carried entry look uncarried, so it may skip a safe removal but never permit
   an unsafe one. The `writtenAt` floor (amended 2026-10-02, @ibanner56's
   ruling) keeps this device's own leftover manifest from an earlier attachment
   — the same hashes, written earlier by the same clock — from counting as the
   carrier: removing the current manifest on its strength would leave those
   entries only on a manifest the user may remove next, and then only in this
   detached device's library. Strictly later, not equal: `writtenAt` is stored
   to the whole second, so a leftover from an attachment detached and replaced
   within one second reads as equal to the current manifest. Comparing two
   devices' clocks can also exclude a live peer whose clock runs slow, or one
   that published in the same second; that only makes the clean-up skip,
   which condition 5 is allowed to do. So does a peer that has synced since
   but had nothing new to publish (§6.3 step 8): it counts only once it
   publishes again, on a change or when its refresh interval passes.

There is no condition on unsynced local edits, and none is needed: an edit this
device never published is not in its server manifest, so removing that manifest
neither loses nor publishes it. The `DELETE`'s answer is not examined. A peer
part-way through a pass may find the manifest gone and report it as unreadable
for that pass, which is the hazard removing a device under *Other devices*
already accepts. The reference client uses a 10-second per-request and 30-second
overall deadline.

**Reset-time self-removal.** A client that is about to delete its whole local
database (the reference client's *Reset database* under Developer Options) MAY
instead remove itself from the store first, because once the database is gone
so is the sync ID, and with it any way to remove this device's manifest. This is
a different operation from the detach clean-up above and does not share its
conditions: it is **unconditional** (no condition 5 — the data the manifest
describes is about to be destroyed anyway), **awaited** rather than best-effort,
and **fail-closed**. The client sends `DELETE /v1/manifests/{self}` with the
sync ID it still holds; `204` (sent whether or not the manifest existed) and
`404` (the store itself is gone) both mean it is gone, and any other answer, a
transport failure, or a detach or wipe already in flight means the client MUST
NOT proceed to delete the database and stays attached. Only then does it clear
the attachment locally, as detach does. Its cost is that records only this
manifest named, which no peer has yet pulled, become unreachable for those
peers; the user is told so before confirming.

*Amended 2026-11-11: wording only. "With the credentials it still holds" is
now "with the sync ID it still holds", following the maintainer's decision
quoted at §6.14 item 2; the request is unchanged.*

*Amended 2026-10-02 (@ibanner56's ruling, from a planning session): detach used
to send no request at all, which left every re-attach's previous manifest
behind. The clean-up is safe because of condition 5 — with it, removing the
manifest makes no publication unreachable — and best-effort because nothing
about it is the user's to act on.*

**Rule 4's bound is the store's lifetime, not the device's.** §7.3 reaps a
store after 30 days of disuse and cascades its manifests, but `last_seen` is
refreshed by *any* device, so a device that syncs once and vanishes keeps its
identifier in `manifests.device_id` for as long as a sibling keeps the store
alive — indefinitely, for a user who goes on syncing. Per-device manifest
expiry would bound it per device, and is deliberately not specified: retiring a
merely *dormant* device's manifest retires an alias it still needs, which
`sync.md` records as the sharper of the two failures. The conforming statement
is therefore that the identifier lives for the life of the store, with removal
as the remedy for a device that is genuinely gone — offered in the app as
Settings ▸ Device Sync ▸ *Other devices*, which issues
`DELETE /v1/manifests/{deviceId}` for the peer the user picks, behind a warning
that the removed device can pair again later. A disclosure implying a fixed
per-device window would be false.

**`storeAddress` is a sixth `EgressClass`, added by this programme.** It covers
a value that names *where* a shared store lives on the configured endpoint — in
effect a path on the sync server, which is how the server handles it. `sync_id`
is the only such value here.

**It is not access-control data, and MUST NOT be described as a credential, a
key, a password or a secret.** A user is allowed and expected to hand it to
another person so the two can sync together; that is a supported case, not an
incident. That the server currently addresses a store by presenting the value
in an `Authorization: Bearer` header is a transport mechanic, not a
classification of the value.

It is not `deviceScoped`, for the same reason `sync_device_id` is not — that
class means never transmitted by any route, and this one travels on every
request. It is not `shareable`, and that is the distinction most easily got
wrong: `shareable` is not a statement about sensitivity but the switch every
serialiser reads, so filing an address there would put it in a record blob and
let a peer's value be adopted over the local one. It is not `protocolIdentifier`
either, and that distinction is the reason the sixth member exists rather than a
second tenant of the fifth: rule 1 of that class requires the value be derived
from nothing and carry no user data by construction, while §8 permits a
**user-chosen** sync ID of four words, each one to thirty-two code points and
otherwise unrestricted apart from whitespace, control characters and `U+002D`. A
user-chosen ID can carry personal content, so classifying it as a protocol
identifier would weaken the guarantee for `sync_device_id`, which is the value
that class exists to protect. A `storeAddress` value MUST:

1. never be serialised into a record blob, exactly as the other four
   non-`shareable` classes;
2. never be **applied** from a received record or envelope — a device's sync ID
   is entered or generated locally and only ever read from local storage, and
   adopting a peer's would silently repoint the device at another store;
3. never be durably recorded by the server, or by any proxy in front of it, in a
   form from which the value can be recovered — only an irreversible derivation
   may be stored (§5.1 requires `HMAC-SHA256(pepper, syncID)`);
4. never be written to any log, including request and access logs (§7.3, and
   proxy requirement 4); and
5. be transmitted only to the configured endpoint's own origin, and never
   carried to any other origin, including across a redirect (§8).

Rule 5 is stated as an origin rule rather than a redirect ban because that is
what §8 actually requires. §8 permits a redirect hop to be followed manually
once every check passes, and the origin row of that table is the load-bearing
one; a client that refuses cross-origin redirects outright is conforming but is
not obliged to. The stronger-sounding "never carried across a redirect" would
have contradicted the section it cites, and a reader resolving the conflict in
its favour would write a test that a conforming client fails. What makes the
absolute form nearly true in practice is a *server* obligation, not a client
one: §7.5 requires `/v1` to refuse to emit redirects at all.

Rules 3 and 4 are what no other class expresses. Every other class is a rule
about whether a value **moves**; this one is additionally a rule about what the
*recipient* may do with a value that has already arrived.

**Those two rules survive the value not being a secret, on their own reasons.**
A store address is not confidential — the user may hand it to whoever they want
to sync with — but it is still user-chosen text that may carry personal content,
and it still names where one person's library lives. An operator has no use for
the plaintext, because §5.1 addresses the store by an irreversible derivation;
retaining or printing it is therefore retention without a purpose, and it is
exactly the kind of by-default leak §7.3 already documents for `{deviceId}` in a
request path. A share location is not a secret, but it is also not something to
scatter through logs. Rule 3's requirement is unchanged and so is rule 4's; only
the reason they are stated has stopped appealing to confidentiality the value
never had.

Those five rules already existed in this specification before the class did —
scattered across §7.1, §7.3, §7.5 and §8, each attached to `sync_id`
individually, with nothing naming the property that makes them one set. The
classification is where
a second store address, if one is ever added, inherits all five instead of
rediscovering them.

`protocolIdentifier` and `storeAddress` are represented by the Dart
`EgressClass` enum. Their first registry entries landed with **W5**:
`sync_id` and `sync_device_id` are persisted settings keys, classified in
`settings_registry.dart`. The store address is persisted locally under that
classification, while the server and any proxy must never retain it
recoverably.

The serialiser MUST filter by classification; the archive codec does not do this
and MUST NOT be relied on for it. The registry uses snake_case `table.column`
and the codec emits bare camelCase, so a mapping is required. It MAY be written
by hand, and tests MUST prove both its coverage and its pairings. The mapping is
`syncWireFields` in `packages/compendium_core/lib/src/sync/wire_mapping.dart`,
the allow-list is generated from it, and `wire_mapping_test.dart` is the proof.

*Amended 2026-12-22: this used to require a generated mapping. The maintainer
accepted the hand-written, tested one (documentation audit, question 11).*

**Keys with no entry.** A `settings` key may be constructed at runtime
(`editor_draft:<id>`, `program_editor_draft:<id>`), so resolution MUST go
through `classifySettingsKey`, which matches an exact `settingsClassifications`
entry first and the longest matching `settingsPrefixClassifications` prefix
second. A serialiser that reads the exact map alone is non-conforming: it
resolves every prefix-keyed classification to nothing.

`classifySettingsKey` returns null for a key matching neither map, so a
persisted key can still carry no classification at all. The serialiser MUST
fail closed: a key with no classification MUST NOT be serialised, exactly as if
it were `deviceLocal`.

Filtering MUST therefore be expressed as an allow-list of keys classified
`shareable`, never as a denylist of the other classes. A denylist admits
every key the lookup fails to resolve, and an unresolved `settings` key can hold
unsaved user-authored dance and program content — which is exactly what the
editor draft keys held for as long as they went unclassified, until #973.
§7.2's server-side rejection is not a substitute: it happens after the bytes
have crossed the wire.

## 4. Wire format

All payloads are UTF-8 JSON.

**Compression.** Requests and responses MAY use `Content-Encoding: gzip`; it is
optional on both sides, so a conforming implementation MUST accept an
uncompressed body and MUST NOT require the header. A receiver that accepts a
compressed body MUST enforce the decompression limits in §5.4 while inflating —
aborting as soon as a running total is exceeded, never after inflating to
completion. Compression is a transport encoding only: it MUST NOT change the
bytes that the content hash in §4.2 is computed over. A sender SHOULD write a
compressed body as one gzip member (RFC 1952 §2.2), and a receiver MAY refuse,
as malformed, one that is not or that has bytes after its member, or MAY read
only its first member.

### 4.1 Canonical JSON

Canonical JSON means:

- **RFC 8785 (JCS)** for key ordering, number form and string escaping. This is
  adopted by reference rather than restated: it fixes key sorting to UTF-16 code
  unit order applied recursively, numbers to the ECMAScript shortest
  round-tripping form (which emits integers without a fractional part, so `8`
  never serialises as `8.0`), and string escaping to the minimal ECMAScript set
  with non-ASCII emitted as raw UTF-8 rather than `\uXXXX`;
- no insignificant whitespace;
- envelope fields always present, `null` where empty;
- body fields: explicit `null` for an empty `shareable` field, omission **only**
  for a field that is not `shareable`, with these exceptions, each omitted
  when it holds its default and read by a receiver as that default when
  missing (§6.7):
  - a dance's `meter`, `musicalKey`, `formation.improper`, `interpreterIds`,
    `interpretedOn`, `alternateTitles` and `barnesReference` (schema v42),
    whose defaults are `''`, `''`, `false`, `[]`, `null`, `[]` and `''`, and
    the square fields `squareKind` (`main`), `repeatOrder` and `newPartner`
    (`unstated`), `repeatOrderText` and `newPartnerText` (`''`), `singing`
    (`false`) and `freeForm` (`null`, following the kind), and an English
    dance's `tempo` (schema v43, #2969; `null`, not stated) and
    `beatsPerBar` (schema v43, #2970; `null`, not stated), and
    `formation.fields` (schema v44, ADR-009; `null`, nothing beyond the
    shape);
  - a program's `dialectName`, `payMinorUnits` and `payCurrency` (omitted
    this way since before v0.10.0-beta), and `archivedAt`, `startMinute`,
    `endMinute`, `lessonMinute`, `arrivalMinute`, `calendarEventKey`,
    `calendarEventFingerprint`, `calendarWrittenAt`, `calendarFlag` and
    `calendarFeedDigest`, all `null`, and `eventRuleIds` (`[]`)
    (`omittedProgramDefaults`);
  - an event rule's `nickname` (`null`; `omittedEventRuleDefaults`);
  - a program slot's `placeholderSearchId` (`null`), which needs no filling:
    `slots` is applied as a whole list, never key by key;
- **timestamps emitted at exactly one-tick precision** (§2), UTC, with the
  sub-tick component always zero;
- **all strings in Unicode NFC**, normalised on write as described below.

RFC 8785 leaves the last of these out of scope, so it MUST be stated separately
and it MUST be applied before hashing. Titles and
`custom_field_values.value_text` are arbitrary user text, and a title pasted
from a macOS filename arrives in NFD while the same title typed on Android
arrives in NFC. Both display identically and hash differently, which under §6.3
is a permanent `changed`/`changed` for two records that are the same record.

**Unicode normalisation applies to every write path, not only to sync.** A
conforming client MUST normalise a `shareable` string column to NFC on **every**
path that can populate it — local edits, every import adapter, and inbound sync
alike — and MUST NOT skip it on the assumption that a sender normalised.

**This obligation follows the value, not the column.** `settings.value_json` is
classified `deviceLocal` at the column level so that no blanket sync of the
settings table can happen by accident, and which *keys* travel is decided per
key by the allow-list in §3.3. A column-level reading therefore puts every
settings value out of scope, including the values of keys that do travel — and
those values are JSON that can carry user-authored strings at any depth, such as
a custom dialect or theme name. A conforming client MUST normalise **every
string inside the decoded value of a `shareable` settings key, recursively**, on
the same write paths and by the same rule. Object keys inside that value are
normalised with it; they are part of the serialised string set §4.1 requires to
be NFC. Omitting this leaves two devices holding the same preference in
different Unicode forms, which is precisely the never-converging
`changed`/`changed` conflict this section exists to prevent, and it is easy to
omit because the column that holds it is not `shareable`.

Satisfying that by normalising in each writer is possible and inadvisable. It is
an enumeration, and enumerations fail by omission: the next import adapter is
correct only if its author remembers. Normalise instead at the single repository
write path each kind already funnels through — in this codebase every dance
write, local or imported, reaches `DanceRepository._upsert` — so a new caller
inherits the rule rather than restating it. This specification requires the
property, not the placement; it names the placement because the property is
cheap to hold this way and expensive to hold any other.

**Normalising in the serialiser is not a substitute, and a conforming client
MUST NOT count it as one.** A serialiser that normalises on the way out
converges the *wire* bytes while the row on disk stays NFD, which reads as a fix
because the hash vectors pass. Two things it does not fix: §6.10's dedupe
compares **stored** values, so a fresh attach still forks the library; and the
one-time pass has nothing to repair from, since the stored text was never the
thing being corrected. The failure it does cause is quieter than the one it
hides — a write path missed by the choke point becomes invisible to every
wire-format test, so §9's locally-created-NFD vector must be asserted over the
stored value and not the uploaded bytes alone. The same holds for §4.6's
sanitiser. A client MAY still apply either transform at serialisation as an
assertion; it MUST NOT be the only place either one runs.

The scope is wider than the timestamp rule below, and the difference is
load-bearing rather than stylistic. A timestamp is stored in a representation
that *physically cannot* hold sub-tick precision, so normalising inbound values
is belt-and-braces: no local write can reintroduce the problem. **A TEXT column
enforces nothing.** If normalisation were scoped to ingest, a device's
pre-existing library would never be normalised at all — §6.2 step 4 uploads it
verbatim, and the device re-serialises from that same unchanged local storage on
every subsequent pass, so an NFD title stays NFD forever. A peer ingesting it
normalises to NFC. The two devices then hold one record id and two byte strings
permanently, which is precisely the `changed`/`changed` this rule exists to
prevent. §6.10's dedupe carries the same assumption: it treats its inputs as
already NFC, and at fresh attach one side of every comparison is a local library
that arrived through no sync path.

**Normalising on write does not reach a row that is never written again.** A
title imported two years ago and never edited is repaired by none of the paths
above, and it is exactly the population the previous paragraph describes — §6.2
step 4 uploads it verbatim on first attach. A conforming client MUST therefore
run a **one-time normalisation pass** over every existing `shareable` string
column when it first upgrades to a normalising build. That pass MUST NOT modify
`updated_at`, `existence_at` or `deleted_at`.

Leaving the stamps untouched is what makes the pass safe to run independently
on each device, at whatever time each device happens to upgrade. Two devices
that normalise the same NFD row arrive at identical bytes *and* identical
stamps, so the row presents as `same` on the next pass and no conflict arises.
Bumping `updated_at` instead would hand every such row to whichever device
upgraded last — a mass, silent, direction-arbitrary resolution over rows nobody
edited.

This is a deliberate, bounded exception to invariant I1 (§6.5), which otherwise
requires any change to serialised content to advance `updatedAt`. It holds
because the pass satisfies I1's exception condition in §6.5 and for no other
reason. NFC is a pure, idempotent function of the stored string, and the pass
consults no clock, device identity or external state; where it does read beyond
the row being written — the collision check below — it does so under the bounded
carve-out §6.5 states, and any divergence that carve-out admits is **always
reported and never silently resolved**. Every constraint below exists to keep
that true.

**The scope is `shareable` string columns that are not record identity.** A
column whose value *is* the record's id MUST be excluded: `settings.key` is a
`shareable` string, but §4.4 makes it the settings record's identity, so
normalising it would rename the record rather than repair its content. Today
this is a no-op — settings keys are ASCII app constants, for which NFC is the
identity function — but the exclusion is stated because the pass is defined over
a classification, and the classification does not know which columns are ids.

**Normalising can collide.** `choreographers.name`, `tags.name`,
`custom_field_defs.key` and `difficulty_levels.label` are `UNIQUE` (§6.6), so
two rows differing only in Unicode form collapse onto one string and the write
fails.

**Collisions MUST be detected against a pre-pass snapshot, not by attempting the
write.** The pass MUST first compute the target value for every in-scope row,
group the rows by that target, and only then write. Any group with more than one
member MUST be skipped whole, leaving **every** member in its stored form.

**The grouping key is `(table, column, target)`, not the target alone.** The
in-scope rows span four tables with four independent `UNIQUE` indexes —
`choreographers.name`, `tags.name`, `custom_field_defs.key` and
`difficulty_levels.label` — and records in different tables bearing the same
name do not collide at the database level.
Grouping by target alone would treat them as colliding and skip both
permanently: unlike a real collision, a cross-table one never stops colliding,
so the retry below can never repair it. Two conforming implementations would
then diverge on ordinary input.

Detecting collisions by catching the `UNIQUE` violation instead is
order-dependent and produces the wrong outcome. If two rows are stored in
different decompositions that normalise to the same target, the first is written
successfully — nothing holds the target yet, because the second is still in its
own un-normalised form — and only the second fails. That normalises one member
of a pair the rule requires to be left alone, and *which* member depends on
row-processing order, which no rule fixes. Two devices could then normalise
opposite members of the same pair. Grouping before writing removes the ordering
question entirely rather than answering it.

Grouping MUST include soft-deleted rows, because a tombstone continues to
occupy its natural key: soft delete is an `UPDATE`, and none of the four
`UNIQUE` indexes is filtered on `deleted_at`. A tombstone can therefore block a
live row.

The pass MUST NOT merge colliding rows. Merging is excluded on the same grounds
§6.6 step 1 excludes it for two pre-existing local rows: whether two
similarly-named choreographers are one person is a judgement, and the rows may
differ in fields beyond the name. It is also excluded by the exemption this pass
depends on — a *user* resolving the same pair differently on two devices is
exactly the divergence I1 orders.

**A skip MUST be recorded and retried, not treated as final.** The pass MUST
record every skipped row in `normalisation_skips` (§3.2) and MUST re-attempt the
recorded rows on each subsequent open, clearing an entry once its row is
written. Re-attempting is bounded by the number of recorded rows rather than by
the size of the library, so it is not a repeated full scan.

**Recording MUST be idempotent, and `normalisation_skips` MUST carry a primary
key on `(table, column, record_id)`.** The pass commits its row rewrites and its
skips together, and an interrupted pass re-runs from the start rather than
resuming, so recording MUST be an upsert. A duplicate entry
is uniquely harmful for this table, because condition (a) of the retry test asks
whether any *other recorded row* derives the same target: a second entry for a
row is, read literally, another recorded row deriving that row's target, so the
row blocks itself permanently for a collision that does not exist, and a
duplicate can never stop colliding with its own twin. The other tables in §3.2
also state columns without keys, but none of them turns a duplicate into a
self-blocking condition.

**The spelling of `table` and `column` MUST be pinned, and MUST come from a
single generated source shared by both writers.** The table has two independent
writers — the one-time pass and the write-path carve-out below — and retry's
condition (a) correlates their entries by grouping on `(table, column)`. If the
two writers spell the same column differently, their entries never group,
condition (a) silently stops correlating them, and collision detection degrades
with no error raised and nothing to notice: the failure is invisible unless
someone compares spellings across two call sites. The values MUST be the
snake_case `table.column` form the classification registry already uses
(`'choreographers.name'`), not the Dart-side accessor names, since that is the
form the in-scope column set is defined over — but the point is the shared
source rather than the choice: §3.3 requires one declared mapping whose coverage
and pairings tests prove, for the same class of mismatch between
registry and codec spellings, and the same standard applies here. That source
was built in #1348 as `NormalisationSkipColumn` and the
`naturalKeyNormalisationColumns` list, declared once beside
`recordNormalisationSkip` and imported at all four carve-out sites; the one-time
pass's grouping set is derived from the same list rather than re-typed. It was
needed because nothing importable existed before: the registry's identifiers are
inline string literals used directly as map keys (`'tags.name': _choreography`),
not exported constants, and the carve-out lives at a separate call site in each
of the four in-scope repositories. The concrete requirement is therefore named
rather than left to inference — the identifiers MUST be declared once, as
constants or generated symbols, and imported at all four sites. Two hand-typed
literals reconciled after the fact by a test would catch drift once someone
thought to write that test, which is not the same as making the two spellings
the same object. Note
that this is not a convergence concern: the table is `deviceScoped` and never
transmitted, so the damage is confined to a single install, which is why
nothing downstream would ever surface it.

**Retry MUST apply the same grouping test as the initial pass, re-derived from
live state.** A recorded row MUST be written only when both conditions hold: no
*other recorded row* in the same `(table, column)` currently derives the same
target, and the live `UNIQUE` column holds no occupant other than the row
itself. If either fails the row stays recorded. Both conditions are
load-bearing, and each catches a case the other misses.

Testing live occupancy alone would split a mutually-colliding pair. Rows `A`
and `C` recorded together, both stored NFD and both deriving target `T`, occupy
nothing: `A` holds its own NFD bytes, and so does `C`. `T` therefore reads as
unoccupied for `A`, which is written; `T` is then occupied for `C`, which stays
skipped. The pair the initial pass deliberately left whole is split, and *which*
member is normalised depends on the order the client walks
`normalisation_skips` — an order no rule fixes. Two devices could then normalise
opposite members of the same pair, which is the divergence grouping exists to
prevent, reintroduced at retry time.

Testing recorded-row grouping alone would raise. Suppose `A` and `C` are
recorded as above, and a later unrelated row `D` is created carrying `T` already
in NFC: that write succeeds, because `A` and `C` still hold their own
un-normalised bytes and nothing yet occupies the value. The user then renames
`C`. `A` is now the only recorded row deriving `T` — a singleton by the grouping
test — so a client consulting only the recorded set would write `A` and raise
against `D`. Judged also against the live column, `A`'s target is plainly
occupied and `A` stays recorded.

This is why an entry stores only `(table, column, record_id)` and neither the
target value nor the membership of the group it was skipped with: both are
snapshots of a moment, and the test above re-derives each from live state on
every attempt. The cost bound is unchanged — the grouping is computed over the
recorded rows and the occupancy check is one indexed lookup per row, neither
scaling with the size of the library.

The two conditions together are equivalent to the initial pass's pre-pass
snapshot, and the reason is worth stating because it is what makes a test over
the recorded set sufficient: **every un-normalised in-scope row is recorded.**
The initial pass records every row it skips, the write-path carve-out below
records any later write it cannot normalise, and the two events that introduce
rows no pass has judged both re-run the full scan. An in-scope row that is *not*
recorded therefore already holds its own target, which is exactly what the
occupancy condition observes.

The first such event is a restore, which clears the marker and the table
(§6.11). The second is **a change to the in-scope column set itself**: a column
reclassified to `shareable`, or a new `shareable` column added, brings rows
into scope that the completed scan never judged, while the marker goes on
asserting the work is done. That is not a hypothetical — §7.2 treats a new
`shareable` field as an anticipated, recurring event — and left unhandled it
reproduces exactly the failure the one-time pass exists to close, since
normalising on write never reaches a row that is never written again. **The
completion marker MUST therefore record a fingerprint of the whole in-scope set
the scan covered — its columns *and* the `shareable` settings classifications,
exact keys and prefixes alike — and the pass MUST re-run whenever the live
in-scope set differs from that recorded set.**

The settings half is not decorative, and recording columns alone fails for it in
both directions. The scan's scope must match the write path's, and the write
path's obligation follows the value rather than the column: every string inside
the decoded value of a `shareable` settings key, recursively. Those values sit
in `settings.value_json`, which is `deviceLocal` at the column level *by design*
— so a marker and a live set built from columns alone contain no settings entry
at all, the scan never judges a settings value, and reclassifying a key to
`shareable` moves no column and so trips no re-run. The values of that key stay
in whatever form they were written in, permanently, which is exactly the
never-written-again population this pass exists for. The opposite error is the
one an implementer hits first: comparing a column-only marker against a live set
that *does* include settings values differs on every open and re-runs the pass
at every launch. Both sides MUST be built from the same criteria.

**For settings the fingerprint covers the classification entries, not the live
keys.** A settings key may be constructed at runtime (`editor_draft:<id>`), so
the set of live keys changes constantly and fingerprinting it would re-run the
pass whenever a user opened an editor. It would also be redundant: a key that
did not exist before is written by the write path, which normalises it. Only a
change to *which keys are classified `shareable`* brings already-written values
newly into scope, so that is what the fingerprint MUST cover — the `shareable`
subset of `settingsClassifications` and of `settingsPrefixClassifications`. The
scan itself walks the live keys, resolving each through `classifySettingsKey`
with its exact-first, longest-prefix-second precedence; reading the exact map
alone resolves every prefix-keyed classification to nothing.

Sibling-row collisions cannot happen in this half, but key collisions can. A
settings value is JSON inside one column under no `UNIQUE` constraint, so
normalising a string within it cannot collide with another row. It can collide
*inside the value*: object keys are normalised with everything else, and a map
holding both `é` and `e` + `U+0301` — two keys a user can type as a custom
dialect, theme or shorthand name — has **one** key afterwards, silently
discarding whichever entry the rebuild writes second. A conforming client MUST
therefore group each object's keys on their normalised target before writing,
the same test the row half applies to `(table, column, target)`, and on a
collision MUST skip the **whole settings key** and record it in
`normalisation_skips` with `table` `settings`, `column` `value_json` and
`record_id` the settings key. Skipping the whole key rather than the offending
sub-object keeps the recorded unit equal to the retry unit: the pass retries a
settings key by re-deriving its normalised form, and a partially rewritten blob
would have no stable identity to retry against. Retry succeeds when the user
renames or deletes one of the colliding keys, which is the same shape as the
row half's live-occupancy test. The two halves otherwise share the pass, the
marker and the derived rebuild, and diverge only in what a collision is.

The obligation is stated over the
*comparison*, not over a migration, because only one of the two triggers
involves a migration at all: adding a column does, but reclassifying one is an
edit to a plain map entry in `field_registry.dart` — changing `egress` there
touches no schema, bumps no schema version, and runs no migration step. An
implementation that satisfies this rule by clearing a boolean marker from a
migration hook would therefore satisfy it *vacuously* for reclassification,
leaving the newly in-scope rows un-normalised behind a standing marker, which
is the failure this paragraph exists to close. Comparing the recorded set
against the live one at open catches both triggers with one mechanism and needs
no migration to remember anything. Re-running is a no-op for every
already-normalised row, so the cost falls on the change that altered the set
rather than on ordinary opens.

**The comparison MUST be inequality, not containment**, which is worth stating
because containment is the tempting form and is subtly directional. A pure
removal shrinks the live set, so it is contained in the recorded one and would
trip nothing; the recorded set therefore never contracts and becomes a
high-water mark. A column reclassified *out* of `shareable` and later back *in*
would then still be contained, and the re-run would stay silent — while during
the interval the column was out of scope, the write-path rule did not apply to
it, so its rows could accrue NFD through ordinary edits, unrecorded, because the
carve-out records only writes it cannot normalise and an out-of-scope column is
not normalised at all. On re-entry those rows are in scope, un-normalised and
unrecorded, which is precisely the completeness invariant above. Inequality
closes it at the price of one harmless no-op scan after a removal, which
refreshes the recorded set so that a later re-entry is seen. Contracting the
recorded set without rescanning would save that scan, and is rejected: it is a
second bookkeeping path that must itself be crash-safe, added to avoid a scan
that happens at most once per reclassification.

**The live in-scope set MUST be derived, not enumerated by hand.** Its column
half is defined as `shareable` string columns that are not record identity, and
that predicate cannot be read off the classification registry alone:
`DataClassification` (in `data_classification.dart`) carries `term`, `subject`,
`egress`, `note`, `isIdentity` and `notInShareFiles`, and no column type, so *string* is a
fact about the schema rather than about the registry. The set MUST therefore be
computed by reflecting over the schema's column types intersected with
`fieldClassifications`, **and with identity columns excluded by reflection
too** — `Table.primaryKey` is declared throughout the schema and is the
mechanical form of the third criterion. All three criteria MUST be mechanised,
and the identity one is the criterion most easily left in prose while the other
two are automated, which would be worse than not mechanising any of them: a
literal *string ∩ `shareable`* set pulls in **every primary key in the
schema**, because `_key` is classified `shareable` and identity columns use it
(`'dances.id': _key`, `'tags.id': _key`) as ordinary text columns.
`settings.key` is the sharpest case — separately classified `shareable`, and
*is* its record's identity (`primaryKey => {key}`) — so an implementation that
normalises it renames records instead of repairing them, contradicting both
this section's own scope sentence and §9's vector that `settings.key` is not
rewritten.

The settings half of the set is derived from the two settings classification
maps filtered to `shareable`, which needs no schema reflection because a
settings entry is already keyed by the thing being classified. It inherits the
identity exclusion by construction rather than by rule: `settings.key` is the
record's id and is a *column*, so it is excluded with the other primary keys,
while what this half contributes is the strings **inside** the value, which are
never identity.

That derivation MUST be backed by a ratchet in the same family as the existing
coverage test, and it MUST assert the identity exclusion specifically. The
coverage test as it stands cannot: it compares `table.column` names for presence
and staleness and inspects neither column type nor primary-key membership, so it
would pass unchanged if the derivation leaked in every primary key in the
schema. A ratchet that checks only what the existing one checks would look like
coverage for this rule without being it. That test already walks
`db.allTables` and each table's `$columns` to build exactly the snake_case
`table.column` keys this rule needs, and Drift's columns are typed, so a string
column is identifiable rather than assumed; the two tables it has to read
untyped through `pragma_table_info` are the derived full-text indexes, which
are rebuilt rather than scanned and are not in scope here. The alternative is
a hand-maintained list with no test behind it, which §3.3 rules out elsewhere,
and here it does something worse than drift: a newly `shareable` column missing from a stale hand-list
never enters the live set, so the comparison never differs, and the safety net
this paragraph exists to provide is disabled by the way its own input is
computed.

Recording a column set turns the marker from a presence latch into a settings
value carrying structured content, which is mechanically ordinary — sweep
markers already store JSON — but worth one note on classification. When this
was written the sweep markers sat outside the settings classification ratchet
(it matched only declarations named `k…Key`, and every marker is named
`…DoneKey` or `…RequiredKey`), and §3.3's fail-closed rule contained that — an
unclassified key is treated as `deviceLocal` and never serialised. The ratchet
has since been widened to any `…Key` declaration and every marker is classified
in `settings_registry.dart` as `deviceScoped` or `deviceLocal` (this one is
`deviceLocal`); §3.3 never serialises either.
The content here is a list of schema identifiers, which carries no user data in
any case. The marker is install state, not store state, and is not part of
§3.2's inventory.

Raise-safety does not rest on this argument. A retry write can only raise if
some row already holds the target, and condition (b) observes that occupant
whether or not it is recorded. Completeness is what condition (a) needs, and
condition (a) is what prevents divergence; the two conditions fail
independently, which is why both are stated.

Retry is what keeps every blocking condition resolvable, and it is the reason
this specification does not need a special case for tombstones. A blocked row
unblocks when the user renames or deletes the row occupying its target, when a
blocking tombstone is purged, or when reconciliation renames one side — and in
each case the next open completes the repair with no further rule. Without
retry, a live row could be left permanently un-normalised by a tombstone the
user cannot see, cannot list and cannot act on, which is strictly worse than the
live-pair case and would be invisible in support.

**An entry whose row has been hard-deleted MUST be retired.** An entry is
cleared when its row is written; it MUST also be discarded when the row it names
no longer exists. Hard deletion is a shipped path, not a hypothesis:
`ImportPipeline.undo` rolls back a just-committed import with
`delete(id, permanent: true)` on `choreographers`, one of the four in-scope
tables. Without retirement the entry names a `record_id` that no longer exists,
can never be written and so never clears — bookkeeping accumulating from an
ordinary user flow — and retry's instruction to recompute the target from the
row's current stored value has no value to read.

Retirement MUST be performed by retry, which discards any entry whose row is
absent, rather than by the delete paths. This is a decision rather than a
constraint, and the reason is that the table is polymorphic — one `record_id`
column spanning four tables — so it cannot carry an `ON DELETE CASCADE`
foreign key, and the alternative is an obligation on every present and future
hard-delete path in four repositories. Placing it in retry makes the table
self-healing against deletions nobody remembered to account for, which is the
failure mode that actually occurs. Retiring an entry is not a repair and MUST
NOT count as a write for the index-rebuild rule below.

**Soft-deleted rows MUST NOT be retired.** A tombstone is an `UPDATE` and
continues to occupy its natural key, exactly as the grouping rule above states;
retiring its entry would drop a repair that is still owed and still blocked.
Only the disappearance of the row itself retires an entry.

**Both the existence check and retry's value read MUST use a lookup that does
not filter `deleted_at`.** `_retireMissingNormalisationSkips` and
`_retryRecordedNaturalKeys` in `repositories.dart` query by id directly for this
reason. No existing accessor is that lookup, and the distinction is the
difference between the two
rules above working and one of them silently destroying repairs. All four
in-scope repositories expose a `getById` that filters on `deleted_at`
(`ChoreographerRepository.getById`, `TagRepository.getById`,
`CustomFieldDefRepository.getById`, `DifficultyLevelRepository.getById`), and
none takes an `includeDeleted`
parameter. Such a lookup returns `null` for a tombstone *and* for a hard-deleted
row, so an implementer reaching for the obvious accessor retires exactly the
entries the rule above forbids retiring — the quiet loss this section is written
to prevent, reached by writing the natural implementation rather than a careless
one. The same lookup is what retry reads the current stored value from, and a
recorded row may legitimately be a tombstone, since grouping deliberately
includes soft-deleted rows.

The trap is sharpened by an inconsistency in the codebase rather than by
anything in this design: `DanceRepository.getById` and
`ProgramRepository.getById` *do* take `includeDeleted`, so the pattern looks
uniform from the places it is implemented and is not. Implementations MUST therefore
distinguish three outcomes, not two: a live row, a tombstoned row, and no row.

**A later ordinary write to a row whose target is occupied MUST NOT fail, and
MUST NOT silently discard the edit either.** §4.1's write-path rule requires
every write to normalise, which would re-attempt the colliding value. A
conforming client MUST distinguish two cases, because the remedy below is only
available in the first:

* **The value is unchanged** — the write derives the same target the row's own
  stored value derives, which is the case a recorded row reaches whenever it is
  re-saved (an archive merge re-importing it, a colour or contact edit beside
  it). The write MUST store the value un-normalised and record the row in
  `normalisation_skips`. "Un-normalised" defers **composition only**: §4.6's
  sanitiser has no carve-out and MUST still be applied, so the stored bytes are
  the sanitised, uncomposed form of the caller's value and therefore still
  derive the same target the pass will re-attempt.
* **The value changed onto a value another row holds** — an ordinary rename onto
  a name already taken. §4.1's remedy cannot apply, because the un-normalised
  form of the user's typed bytes *is* the incumbent's value and storing it is the
  `UNIQUE` violation. The write MUST be refused with an error the calling surface
  can render for the person who made the edit, MUST leave both rows unchanged,
  and MUST record **no** entry in `normalisation_skips` — nothing was left
  un-normalised, so an entry would pin the bounded retry open for a collision
  that ends as soon as the user chooses another value.

A user's edit is never *silently* dropped to satisfy a normalisation rule, and is
never rejected where §4.1's remedy could have kept it. Merging the two rows is
excluded on §6.6 step 1's grounds.

**A restore (§6.11) MUST clear both the completion marker and
`normalisation_skips`, so that the pass runs again over the restored library.**
The marker asserts that a scan completed over *a* library, and a restore writes
rows the scan never saw — a restored row can be un-normalised while the marker
declares the work done, and a recorded entry can name a row the restore replaced
or removed. Revalidating entry by entry would be the cheaper repair but not a
correct one, because it cannot discover never-scanned rows. The cost is one
additional scan on an operation that is rare and already rewrites the library.

Skipping is not free, and the cost is worth stating. A skipped row stays in its
stored form, so it keeps whatever behaviour it has today, including exclusion
from §6.10's dedupe. If one device holds a colliding pair and a peer holds only
one of its members, the peer normalises its copy while this device does not.
Because the pass never touches `updated_at`, the shared record id then presents
to the skipping device as `same`/`changed` with **equal** `updatedAt` — its own
copy is unchanged against its baseline; the peer's has changed. Per §6.3 that
row's `>` is strict, so the difference is left un-downloaded rather than guessed
at, and MUST be queued for the user's choice (§6.3) until the user decides.
The peer meanwhile sees an ordinary `changed`/`same` and uploads, so the
choice is raised by the skipping device; it is a standing,
visible, non-convergent state over a pair the user already has reason to look
at, which this specification prefers to a silent merge, but which is a real cost
and not a formality.

**The pass MUST be idempotent and safe to interrupt.** Because skipping is the
only failure response, the pass is total: no row raises, so an interrupted pass
cannot repeat a failure on every launch. Re-running it over already-normalised
rows is a no-op.

Totality binds the *canonicalisation* too, not only the collision tests. A value
canonicalised as JSON can fail before any target exists to compare, in three
ways: the stored text may not parse; its own object keys may normalise to one
key; or it may parse and then refuse to re-encode. The third is the one an
implementer will not predict, and it is not hypothetical — `1e999` is legal JSON
that decodes to an infinity no JSON encoder will emit, so a decode/encode round
trip is **not** total over the input its own decoder accepts. A conforming
client MUST treat all three as a skip of that unit — left as stored, recorded in
`normalisation_skips` — and MUST NOT let the failure escape the pass. This binds
both halves: the row half under the row's own id, and the settings half under
the settings key. It is what makes the totality claim above true of an
implementation rather than only of its collision handling (#1347).

**Totality of this pass is necessary but not sufficient for a startup that
completes**, and the two sets it turns on are different in both directions. The
pass triggers a derived rebuild, and the rebuild loads every dance — decoding
`figures_json` through a decoder whose accepted set is **not** the normaliser's.
A value may normalise perfectly and fail to decode (`[1, 2, 3]` is valid JSON
and is not a figure list); a value may decode perfectly and fail to normalise (a
figure whose params hold both `é` and `e` + `U+0301`). The two sets overlap only
on text that is not JSON at all. An implementation that makes the pass total and
stops there has closed one of the two, and a rebuild gate keyed on
`normalisation_skips` is blind to precisely the case that raises: a row that
normalises and does not decode.

**A conforming client MUST therefore make the *load* path total as well**,
holding an undecodable transcription in a form that carries the stored text
unchanged rather than raising out of it. Two properties of that form are
load-bearing. It MUST preserve the stored bytes verbatim, because the row is
still the user's transcription and a later build may be able to read it. And it
MUST NOT be substitutable for a readable transcription — a boolean flag beside
an empty list is not sufficient, because every reader keeps compiling and
silently receives the empty list, and many readers load a record, change one
field and write it back, which turns a display defect into the user's
transcription being overwritten with nothing on an ordinary edit.

A client MUST NOT predict which rows the rebuild can read by consulting
`normalisation_skips` (§3.2). The totality has to come from the load path
itself; the skip table answers a different question.

**Every pass that rewrites a row MUST commit in three steps, and MUST NOT write
its completion marker until the derived rebuild has succeeded.** The steps are:
(1) the row rewrites, the `normalisation_skips` upserts and a durable *rebuild
owed* flag, all in one transaction; (2) the derived rebuild, **outside** that
transaction, and then the clearing of the flag, once the rebuild returns; (3)
for the one-time pass only, its completion marker, written last. A pass that
wrote nothing sets no flag and performs no rebuild; the one-time pass still
writes its marker, carrying the column set that run covered.

**The flag's set and its clear MUST share one condition.** Step 1 writes the
flag exactly when step 2 will rebuild, never on a broader trigger, because the
flag asserts *a rebuild is owed*: a path that sets it with no rebuild to follow
leaves nothing to clear it, and the next open's generic pre-check acts on it.
The default condition is "the pass rewrote something". The permission below
narrows that condition, and narrows **both** halves of it together — narrowing
one alone inverts the optimisation rather than partly achieving it.

**Clearing the flag belongs to step 2, not to the marker**, because retry has no
step 3 and would otherwise leave the flag standing after a rebuild it already
performed. The next open's generic pre-check would then see an owed rebuild that
is not owed and perform a second full one before clearing it — self-healing, but
paying a whole-library recomputation per repaired row, on app open. The
reference implementation clears in exactly this position, between the rebuild
and the marker (`_backfillChainHandIfNeeded` in `repositories.dart`), and gives this reason: otherwise *"the next
call's unconditional top-of-`_runMigration` check would redo a rebuild that is
no longer owed"* (its comment, in the same function).

Bundling the marker into the mutation transaction instead — the shape of a sweep
that has no rebuild — is unsafe here, and unsafe permanently rather than until
the next open. A crash between the commit and the rebuild would leave the marker
asserting the scan is done while the full-text and substring indexes still hold
pre-normalisation text; the pass never runs again, and every later retry pass
writes nothing, so the rule below forbids the rebuild that would repair them.
Search would silently stop matching exactly the rows the pass had just fixed.
Running the rebuild *inside* the transaction is the other way to close the gap
and is rejected: it puts a full recomputation of derived data over the whole
library inside a write-locked transaction.

**The durable flag MUST be `derivedRebuildRequiredKey`** — the key already
declared in `database.dart` — and MUST NOT be a flag private to this pass.
This is the load-bearing half of the rule, because the repair does not come from
the sweep that sets the flag. It comes from an unconditional, pass-independent
check at the top of the migration path (`CompendiumRepositories._runMigration` in `repositories.dart`) that
runs *before any sweep*, rebuilds whenever the key is set, and clears
it. A private flag reproduces the shape while leaving the mechanism behind, and
it reopens the exact gap this rule exists to close: a pass that checks and
clears its own flag resumes after a crash, rescans, finds nothing left to
rewrite, never fires its own rebuild, and leaves the flag and the stale index
standing forever. `_backfillChainHandIfNeeded` states this in its own doc comment
— the owed rebuild is performed *"regardless of what this
sweep's own rescan finds"*, and it is performed by the next open's generic
check, not by the sweep. An implementation that introduces a different key
instead MUST first generalise that pre-check to cover it, since a key nothing
reads is not a safety net.

**The obligation attaches to any pass that writes, including retry — not to the
one-time pass's lifecycle.** Retry rewrites rows; that is its entire purpose,
and the rebuild rule below already contemplates it, excusing only a retry pass
in which every recorded row is still blocked. But retry never writes the
completion marker, because the marker already exists, so an obligation phrased
around step 3 would leave retry uncovered — with the same permanent
consequence: retry repairs a row, the process dies before the rebuild, and on
the next open retry rescans, finds nothing left to write, and is then forbidden
from rebuilding. Retry is also the path that runs forever rather than once, so
it is the likelier of the two to be interrupted in the field. The reference
implementation makes exactly this choice, keying the flag off `rewroteAny`
(`_backfillChainHandIfNeeded`) rather than off a pass lifecycle, and its comment names this case: the
flag *"forces the owed rebuild on the next open, even though a retry's own
rescan would find nothing left to rewrite"* (in the same function's comment).

That shape is `_backfillChainHandIfNeeded`'s: rewrites committed with the flag
in one transaction, `runDerivedRebuild` outside it, the flag
deleted once that returns, the done-marker last. It is deliberately
not the two-step shape used by sweeps with no derived
data to rebuild (`_repairPurgeCorruptionIfNeeded`), which is
where the simpler "marker in the same transaction" reading comes from. There is
no single sweep convention in that file to appeal to — markers are written
inside the mutation transaction in some sweeps and only after success in others
— so this specification states the shape it requires rather than citing "the
convention". What every shape does share, and what this pass also requires, is
that an interrupted sweep re-runs from the start rather than resuming.

**The pass MUST rebuild derived indexes if it wrote anything.** Full-text and
substring indexes over `shareable` text are maintained by the repository layer
on each write; a bulk normalisation that bypasses that layer leaves them holding
the pre-normalisation text, so search silently stops matching rows the pass just
changed. Rebuilding derived data is a local recomputation that touches none of
the three stamps, so it composes with the rule above. A pass that wrote nothing
— including a retry pass in which every recorded row is still blocked — leaves
the indexes correct and MUST NOT rebuild them.

**The available rebuild is whole-library and dance-scoped, while three of the
four in-scope columns do not feed it.** `runDerivedRebuild` forwards to
`DanceRepository.rebuildAllDerived`, which clears and repopulates `dance_fts`,
`dance_substring_fts` and `dance_figures` for every dance; it is the only
whole-library rebuild routine. (`reindexDancesUsingUserFigure`, #1023,
rebuilds only the dances that use one figure of your own; `reindexDerived`,
#1920, rebuilds a given set of dances, which an apply batch works out from
the records it applied, and which this pass has no such mapping for.) Its indexed columns are `title, authors, hook,
notes, figures_text, custom_values, sources`, and the row is assembled from
resolved author names, custom-field *values*, source texts and, since #1023,
the live definitions of the user's own figures the dance uses
(`DanceRepository._insertDerivedRows`). Of the four tables this pass exists for,
only `choreographers.name` reaches an index, through `authors`; `tags.name`,
`custom_field_defs.key` and `difficulty_levels.label` reach none. So a pass
that repairs only tags, custom-field keys or difficulty labels — plausible,
since small controlled vocabularies are where these collisions are likeliest —
pays a full recomputation over the whole dance collection for indexes whose
content did not change.

An implementation **MAY** narrow the step-1 condition — setting no flag and
running no rebuild — when it can demonstrate by test that no column it rewrote
feeds any derived index; it MUST do both otherwise. That is one decision with
two consequences, taken once in step 1, and not two independent choices.
Skipping only the rebuild is strictly worse than declining the permission: the
flag is committed, the clear is bound to a rebuild that no longer happens, so
the flag survives and the next open's generic pre-check performs the
whole-library rebuild anyway — the same work, deferred to app open, with the
targeting lost. Narrowing only the set is wrong in the other direction, leaving
a rebuild running with nothing durable recording that it was owed.

It is a permission and not an obligation deliberately: rebuilding unnecessarily
is slow, whereas *not* rebuilding when it was needed is the permanent, silent
staleness this section has been closing, so the two errors are not symmetric and
the default must fall on the safe side. An implementation that never builds the
mapping below is fully conforming and simply pays the rebuild — the conservative
reading, that every rewrite feeds an index, is always available and always
correct. The permission is worth stating at all because the common tag-only
repair otherwise carries the largest cost in the design.

**That mapping is not reflectable, and MUST NOT be reached by reflection.**
Nothing in the schema records that `authors` comes from `choreographers.name`.
The FTS tables are raw `fts5(...)` strings carrying column names and no
provenance, and the indexed row is a positional Dart list assembled by hand
(`DanceRepository._insertDerivedRows`) across joins and many-to-one relations: `authors` resolves
through `dance.authorIds`, and `sources` concatenates *two* columns of
`published_sources` (`DanceRepository._resolveSourceTexts`). Reflection recovers the FTS column names,
which is the half a skip does not depend on.

An implementation that takes the permission MUST instead **declare the mapping
once and check it behaviourally**: seed a distinct marker in every column of the
live in-scope set, run the rebuild, read the indexed rows back, and assert that
the markers reaching indexed columns are exactly those the declaration predicts.
**Every seeded row MUST be reachable from a dance the rebuild covers** — the
tag applied to a dance, the choreographer credited on one. The rebuild is
dance-scoped, so an unreferenced row contributes nothing to any index whatever
the mapping says, and the negative half of the assertion would hold vacuously
for exactly the columns the skip depends on.
`dance_fts` is an ordinary `fts5` table whose columns are selectable, and tests
already read from it directly (`migration_test.dart`). The assertion MUST be
total over the in-scope set, so that a column entering that set fails the test
until it is declared as feeding an index or not.

Observing the assembly is the point, because the drift that would silently
invalidate a skip need not touch the schema at all: `sources` reaches two
columns only because a loop in `_resolveSourceTexts` appends both, and a third
would be the same edit — invisible to any rule watching `CREATE VIRTUAL TABLE`.
This is the same bargain as the rest of this section, and the opposite trade
from the identity exclusion above: where a fact *is* schema-shaped it MUST be
reflected, and where it is not, it MUST be declared and tested rather than
asserted in prose or inferred from a schema that does not carry it.

Two number values that JSON cannot represent MUST be handled rather than
emitted: a `shareable` number can be NaN or ±Infinity in memory, and a `SQLite`
REAL column can hold ±Infinity (it stores NaN as NULL), and RFC 8785 has no
encoding for either. A record whose canonical
form would require one MUST be treated as malformed and rejected on the terms of
§6.7, never coerced to `null` or `0`, which would silently alter user data and
still not converge.

**A string can be un-encodable for the same reason a number can.** Dart strings
are UTF-16 and may contain an unpaired surrogate, which has no UTF-8 encoding
and therefore no RFC 8785 encoding. Implementations disagree about it — some
substitute `U+FFFD`, some emit WTF-8, some throw — and any two that disagree
produce different bytes for one record, which is the same non-convergence the
NaN rule closes. A `shareable` string containing an unpaired surrogate MUST be
treated as malformed and rejected on the terms of §6.7, on both the sending and
the receiving side. It MUST NOT be repaired by substitution: replacing it with
`U+FFFD` converges only if every implementation chooses the same repair, and
silently alters user data if it is ever wrong.

**The platform performs that repair for you, and does not tell you.** In Dart
the substitution is not opt-in: `utf8.encode` on a string holding a lone
`U+D800` returns the three bytes of `U+FFFD` and throws nothing, and
`jsonEncode` emits a `"\ud800"` escape without complaint — both measured
against this repository's toolchain, not inferred. A canonicaliser that
serialises and then encodes therefore hashes the **repaired** bytes. Two
devices then agree on that hash while holding different strings: the sender
keeps its surrogate, the receiver stores `U+FFFD`, both re-serialise to the
same bytes forever, and the record never presents as `changed` again. The
rejection this rule requires would never fire, and the divergence it exists to
prevent would be frozen in rather than caught.

The check MUST therefore run against the string, **before** any encoding step,
because the encoding step cannot signal the error. `utf8.decode(bytes,
allowMalformed: true)` performs the same substitution on the receiving side and
is forbidden here for the same reason.

`sanitizeImportedText` now closes the **import** path.
[#1063](https://github.com/ibanner56/CallersCompendium/issues/1063), filed
separately because it was an import defect that sync makes expensive rather
than a sync defect, was fixed by #1065: a lone surrogate of either half is
stripped and flagged, and a valid surrogate pair is preserved — measured.

That does not discharge the rule above, for two reasons. The platform
substitution is unchanged, so a canonicaliser that checks after encoding still
sees repaired bytes and no error; the check must run on the string regardless of
what any upstream sanitiser did. And rows imported **before** that fix may still
hold a lone surrogate, which is the same shape as the never-normalised library
in §4.1 — a write-path repair does not reach a row that is never written again.
Those rows need no new rule: the send-side rejection above catches them when
they are first serialised, which is the earliest moment sync can observe
them.

**A sub-tick timestamp is malformed, and a receiver MUST reject it rather than
repair it.** Every timestamp is emitted at one-tick precision. A record blob or
manifest carrying a non-zero sub-tick component in any timestamp — `updatedAt`,
`deletedAt`, `existenceAt`, or a manifest's `writtenAt` — MUST be treated as
malformed and rejected on the terms of §6.7. A receiver MUST NOT truncate it to
a tick boundary, and MUST NOT assume a sender emitted it correctly.

This is load-bearing, not tidiness. §4.2 hashes each device's **own**
re-serialisation, so a receiver that truncated instead would store a value its
sender never sent, re-serialise a different byte string, and publish a hash that
disagrees with the sender's on every subsequent pass. The record would then read
`changed`/`changed` forever and never converge. Any peer can emit such a value,
deliberately or by carrying a finer representation, so the repair a truncating
receiver performs is precisely what makes the round trip unclosable.

Rejecting is also what the rest of this section already requires. A value the
local representation cannot hold is the same case as the NaN and lone-surrogate
values above, and the same case as the `nonCanonicalWireBody` rule below: where
a body would have to be *changed* to be storable, the candidate is refused and
the sender is told to update, never cleaned in place. Truncation is the one
outcome that is silently wrong rather than loudly refused.

*Amended 2026-09-22 (maintainer ruling): this paragraph required truncation on
ingest. The codec rejects any non-zero millisecond or microsecond on every one
of the four fields, and rejection is the contract. The non-convergence argument the
paragraph already gave is the reason repair cannot be right; only its conclusion
was inverted.*

Two devices holding an identical record MUST produce identical bytes. A change
to canonicalisation is a wire-format break and MUST bump `v`, unless no release
carries the current `v` yet, in which case the change joins it (§7.2, "An
unreleased `v`").

For `dance` and `program` records, the `updatedAt` and `deletedAt` values in
the body are redundant projections of the envelope fields, not independent
content. A receiver MUST overwrite only those two body fields with the trusted
envelope values before every decode, including reconciliation preflight, and
MUST preserve `createdAt` and every other body field. The operation is
idempotent, so the receiver's persisted and republished blob is canonical; its
wire hash MUST be computed from that canonical blob rather than from the
original body. The admitted candidate's source blob MUST be replaced by that
complete canonical envelope, including the projected fields and excluding any
device-local overlay fields. Pending-tombstone storage and publication MUST use
that admitted source blob; an original noncanonical body MUST NOT be retained
for retransmission.

For every other body field, and for every record kind other than this bounded
timestamp projection, a receiver MUST reject the candidate if shareable JSON
normalization would change its content. The rejection MUST happen before W7
natural-key reconciliation, merge winner selection, or any apply preparation,
skip only that peer candidate, leave local state and reconciliation state
unchanged, and produce the non-blocking `nonCanonicalWireBody` update-required
report. A canonical candidate admitted from another peer may still enter merge
planning; a rejected candidate MUST NOT contribute existence or content fields
to a synthetic winner. The v1 wire blob does not carry sender schema or
canonicalization provenance, so a receiver MUST treat every such body as
requiring the sending device to update before retrying rather than guessing
whether it came from an old schema or a malformed current client.

### 4.2 Content hash

```
hash = lowercase-hex(SHA-256(canonical-json(blob)))
```

The baseline additionally stores a **`body`-scoped comparison hash**, used only
by §6.9. For `dance` and `program`, the comparison removes only the
top-level `updatedAt` and `deletedAt` projections from the body before applying
the canonicalisation; every other body field and record kind is unchanged.
The wire hash remains the full canonical blob hash.

### 4.3 Record blob

Twelve kinds produce blobs: `dance`, `program`, `choreographer`, `tag`,
`publishedSource`, `customFieldDef`, `venue`, `difficultyLevel`, `setting`,
since #709 `glossaryEntry` and `figureNote` (the user's own glossary;
see below, and §6.15 for when they are published), and since #2340
`eventRule` (the caller's event rules; see below).

```json
{
  "v": 1,
  "kind": "dance",
  "id": "8f14e45f-ceea-467a-9f8c-1f3f9a2b7c11",
  "updatedAt": "2026-08-03T04:11:22.000Z",
  "deletedAt": null,
  "existenceAt": "2026-08-03T04:11:22.000Z",
  "body": { }
}
```

| Field | Requirement |
| --- | --- |
| `v` | Envelope version. A client MUST refuse an unknown value rather than guess. It MUST read `v` before any other envelope check — the exact key set included — so that a newer envelope which also adds a key is refused as *newer* and reported as such (§6.9), not as malformed. The same applies to a manifest's `v` (§4.5). |
| `kind` | One of the twelve above. |
| `id` | The record's id — a UUID for entity kinds other than `difficultyLevel`, `glossaryEntry` and `figureNote`, one of the fixed shipped IDs or a UUID for `difficultyLevel`, an opaque id of 1–200 UTF-16 code units already in normalised form for `glossaryEntry` (a UUID when the app creates the entry; one restored from a backup keeps the id it was saved with), the id of the shipped figure (move or alias) a note annotates for `figureNote`, text of 1–200 UTF-16 code units for `eventRule` (a UUID when the app creates the rule; one restored from a backup keeps the id it was saved with), and the settings key for `kind: "setting"` (§4.4). Unique **within its kind only**; see §4.5. |
| `updatedAt` | Content discriminator. UTC, one-tick precision (§2). Plain local clock. |
| `deletedAt` | Non-null means tombstone. Plain local clock; also the retention timestamp. |
| `existenceAt` | Orders live↔deleted transitions. Causally stamped; see §6.4. |
| `body` | Archive-codec output, `shareable` fields only; for `glossaryEntry`, `figureNote` and `eventRule`, which the archive does not carry, the body below, through the same projection. |

Join rows are not separate records; they ride inline with their parent.

**Event rules (#2340).** An `eventRule` body is `id`, `savedSearchId`,
`quantifier`, `count`, `scope` and `position`, every key always present, and
`nickname` only when the rule has one (#2341; `syncEventRuleBody`).
`quantifier` and `scope` are the stored names (`atMost`, `atLeast`, `none`; `wholeProgram`,
`beforeFirstBreak`, `afterFirstBreak`, `neighbouring`) and travel verbatim: a
build that receives a name it does not know stores the rule as it came, shows
it as needing attention, never checks it, and publishes it back byte for
byte. A body whose `id`, `savedSearchId`, `quantifier` or `scope` is not text
of 1–200 units, whose `count` or `position` is not an integer in range, or
whose `nickname` is not short non-empty text is malformed. A program's applied
rules are not records of their own: they travel as `eventRuleIds`, a
top-level array of rule ids in the `program` body, written only when not
empty so a program without rules keeps its wire hash. A build that does not
know the key keeps it verbatim (§6.7), so it needs no capability.

**The user's glossary (#709).** A `glossaryEntry` body is `id`, `kind`,
`name`, `definition`, `description`, `keywords` (an array of strings), `notes`
(string or null), `payload` (string or null) and `createdAt`, every key always
present. A `figureNote` body is `id` and `notes`. Their timestamps travel on the
envelope, as every kind's do. Text holds canonical role words, as stored.

- `description` (shown to the user as "More details") may be an empty string.
  Builds before this change required 1 to N units of text and skip such a
  record as malformed, so an entry saved with it blank, or an edit that clears
  it, does not reach a device on one of those builds, which keeps the version it
  has. This is not held back by a capability: a build that advertises the
  capability gating the entry's kind (`glossary.v2` for `term` and
  `customFigure`, `glossary.v1` for `compound`) is sent it. Accepted by Isaac
  (maintainer) during the beta rather than gated by a new capability (#1899).

- `payload` is the stored payload **text**, not the JSON value it encodes, and
  `kind` is the stored kind name. Both travel verbatim, so sync applies, keeps
  and publishes again byte for byte an entry a build cannot use — a kind it
  does not know, a payload that no longer decodes as a definition, or one only
  a newer build reads; sync never drops or rewrites it, and the app shows it as
  made by a newer version, or as needing repair. Text rather than a JSON value
  because canonical JSON sorts keys: decoding and re-encoding on the way would
  rewrite what the author's device stored, and a payload that is not JSON at
  all could not travel. Carrying it as text is the implementer's choice in
  #709. The guarantee is sync's only: a backup carries a payload as decoded
  JSON, so a payload whose text is not JSON at all does not survive a backup
  restore (judged not worth a second payload form in backups, #1772). The
  editor and backup restore write only encoded JSON; sync stores such a
  payload only as a peer sent it, so one first arises from a corrupted row.
- A receiver MUST refuse (as malformed) a `payload` that parses as JSON but is
  not in the normalised form storage writes (§4.6), and a body over the bounds
  every build enforces: storing either would change the record under its
  peer's wire hash.
- `createdAt` is a UTC time to the second and MUST be stored unchanged. Of two
  entries sharing a name, the later-created one is flagged for rename, derived
  on read and never stored (#709 consolidated spec, decision 6), so carrying
  the creation time unchanged is what lets every device flag the same one.
- Names are not natural keys: two entries with one name are two records, so
  neither kind takes part in collision reconciliation (§6.6).

**A device MUST NOT publish a dance whose stored transcription or tune list it
cannot decode.** The body is the archive codec's output restricted to `shareable`
fields, and those two facts do not compose safely here. The archive shape
carries an undecodable transcription verbatim in `figuresRaw`, beside a
well-formed empty `figures` array — but `figuresRaw` is **not** a `shareable`
wire field, so the shareable projection drops it, and what would go out is an
empty `figures` array and nothing else. The marker does not survive the
projection, so this is not a question of peer vintage: a peer of **any** version
would receive an empty transcription with no signal that anything was missing,
and last-writer-wins would replace a transcription it can read with nothing — on
the strength of a record the sender could not read in the first place. The same
holds for an undecodable tune list, which the archive carries in `tunesRaw`
beside an empty `tunes` (#1391).

Withholding is strictly conservative. A record never published cannot overwrite
anything, the peer keeps what it has, and the local bytes are untouched. The
alternative is the one outcome that is silently destructive rather than merely
absent, which is the same trade §4.1 makes for every other value the wire cannot
faithfully carry.

The archive envelope's own version ledger — including the version that records
`figuresRaw`, stamped only on an archive that actually carries one — lives with
the archive codec and is deliberately not restated here. The only part that
binds sync is that neither key ever reaches the wire.

### 4.4 Settings records

One blob per settings key, `kind: "setting"`, with `id` the settings key.
Per-key rather than per-table, because egress is classified per key.

`settings` carries `deleted_at`, and `SettingsRepository.remove` tombstones by
default — both shipped with the W0 migration (#901, schema v25). Without a
tombstone a removed setting could not be expressed on the wire: the peer would
still hold it, §6.4's "absence never deletes" would preserve it, and the next
pass would download it back. `remove` also implements §3.1's `permanent` hatch,
which is what keeps editor-draft churn from accruing unbounded tombstones.

### 4.5 Manifest

```json
{
  "v": 1,
  "deviceId": "b31f...",
  "epoch": "9c4a...",
  "writtenAt": "2026-08-03T04:11:22.000Z",
  "records": {
    "dance": {
      "8f14e45f-ceea-467a-9f8c-1f3f9a2b7c11": "e3b0c442..."
    },
    "setting": {
      "walkthrough_font_scale": "9f86d081..."
    }
  }
}
```

`records` includes tombstones. A record absent from a manifest was never known
to that device and MUST NOT be treated as a deletion.

**`records` is keyed by kind first and only then by record id, and a flat
`id → hash` map is not an acceptable simplification.** A record id is unique
within its own table and nowhere else: every kind's table declares its own
`primaryKey => {id}`, the schema carries no cross-table uniqueness constraint of
any sort, and archive restore writes incoming ids verbatim
(`ArchiveRestorer.restore` in `archive_service.dart`) without consulting the other tables. Two kinds can
therefore hold the same id string — a shared archive file is enough, and §8
already grants a peer the ability to write any `shareable` record. A flat map
cannot express that: the second entry silently replaces the first, the losing
record disappears from this device's manifest, and §7.3 reaps its blob once no
manifest references it. The loss is silent on both devices.

Nesting rather than a composite `"kind:id"` key is deliberate. A composite key
needs a delimiter rule, and settings ids are natural keys that already contain
colons — `editor_draft:<id>` is a live example (#923) — so the rule would have
to say which colon separates the halves, and an implementation that splits on
the last one is wrong in a way no test over UUID ids can see. Nesting has no
delimiter to get wrong.

The same argument applies to the **baseline**, which is keyed per record and
therefore MUST carry `kind` alongside the record id (§3.2), exactly as
`published_records`, `pending_deletions` and `review_queue` already do. The
baseline was the one per-record structure that did not, which is why this is
stated in both places rather than left to follow.

**A client skips a `records` kind it does not know; the server does not.** A
peer on a newer build may list a kind this build has no table for. A client
reading a **peer's** manifest MUST skip that kind and read the rest, rather
than refuse the whole manifest: refusing it would stop every record that peer
holds from arriving, over records this build could not store anyway. It
reports the peer with code `newerRecordKind` (§6.9). Everything else about the
manifest stays strict, including the shape of the skipped kind's own entries.
Three readers MUST stay strict, and each for its own reason:

- **The server** (§7.2, below): it reads `records` to decide which blobs are
  reachable, so a manifest it half understood would let it collect live blobs.
- **A device's own manifest**: it can only ever hold kinds its own build
  wrote, and detach clean-up (§3.3) decides from it which of this device's
  records peers carry, so a kind skipped there is one it would judge carried
  without having looked. Clean-up also reads its **peers'** manifests strictly.
  That is the conservative choice rather than a necessity — it only asks peers
  about kinds in its own manifest, so a skipped peer kind could make an entry
  look uncarried, never carried — and it means a peer manifest naming an
  unknown kind leaves clean-up undecided, as an unreadable one does.
- **A kept copy of a peer manifest** (§5.2). A tolerant decode re-encodes
  without the skipped kinds, so a client MUST NOT keep one, in the session or
  on disk: after an update that knows those kinds, a `304` against the kept
  ETag would keep serving the stripped copy, and that peer's records of those
  kinds would never download until it next published. Such a manifest is asked
  for in full on every pass instead.

Added in #709 as the client half of introducing new record kinds. It protects
only builds that have it: a build older than it still refuses the whole
manifest. So publishing a new kind's records still has to wait until no
attached device is older than that; the capability gate (§6.15) does that
waiting per store.

### 4.6 Text sanitisation

`sanitizeImportedText`
(`packages/compendium_core/lib/src/util/text_sanitizer.dart`) removes characters
that are invisible, that reorder surrounding text, or that have no valid UTF-8
encoding: unpaired surrogates, C0/C1 controls and `DEL`, the bidi marks and
embedding controls, `U+200B` ZWSP, `U+2028`/`U+2029`, the word-joiner block
through `U+206F`, the Arabic letter mark, the Mongolian vowel separator,
`U+FEFF`, the interlinear annotation controls (`U+FFF9`–`U+FFFB`), the
noncharacters, the tag block (`U+E0000`–`U+E007F`) and the script-specific
format controls. `_isDisallowed` in that file is the authoritative set. It
deliberately keeps
`U+200C`/`U+200D`, which are shaping controls with no spoofing role.

**Sanitisation applies to every write path, on exactly the terms §4.1 sets for
NFC**, and for the same reason: it is a transform on stored text, so if it runs
on some paths and not others, two devices hold one record id and two byte
strings, and §6.3 raises a `changed`/`changed` conflict between versions that
look the same.
A conforming client MUST therefore sanitise every `shareable` string on every
path that can populate it, at the same repository write choke point, including
recursively through the decoded value of a `shareable` settings key; and MUST
run it over existing rows in the **same one-time pass** as the NFC backfill,
under the same rules about stamps, collisions and skips.

**The two transforms compose in one order: sanitise, then NFC.** They do not
commute, and the wrong order breaks the invariant they exist to hold while
looking like it was applied. `e` + `U+200B` + `U+0301` is already NFC — the
zero-width space separates the combining acute from the `e`, so nothing
composes — and sanitising *afterwards* strips the ZWSP to leave `e` + `U+0301`,
which is **not** NFC. Sanitising *first* leaves `e` + `U+0301`, which NFC then
composes to `U+00E9`. A client that runs NFC first therefore stores decomposed
text having run the normaliser over it, and the one-time pass meant to repair
such rows reproduces the defect instead. Every path that applies both — the
write paths of §4.1 and this section, the one-time pass, and the grouping that
computes a row's collision target — MUST apply the composition
`NFC(sanitizeImportedText(s))`, and MUST derive collision targets from that
composition rather than from NFC alone. The order is also the stable one:
sanitisation strips only characters NFC never produces, so applying the
composition again is a no-op.

**The transform is applied with line breaks permitted.** `allowLineBreaks`
governs exactly three code points — tab, LF and CR (`_isDisallowed` in `text_sanitizer.dart`) —
and every other class above is stripped unconditionally. Sanitising on write
with the default therefore removes precisely the characters that threaten hash
stability and touches no legitimate structure. Whether a *title* may contain a
newline is a pre-existing editor question, decided by the editor and unchanged
by this specification: a rule that stripped line breaks from a notes field to
satisfy sync would be destroying user content to fix a problem sync does not
have.

**Why text sanitisation is not a receiver-side repair.** The obvious reading —
the receiver cleans what it is given — is wrong, and it is wrong in a way that
is invisible until two devices are running. A receiver that rewrites inbound
content-bearing text breaks
"the hash identifies the content": it stores bytes whose hash is not the one the
sender's manifest advertised, so under §6.3 step 9 **neither** device's baseline
ever advances, both then read `changed`/`changed`, and because the receiver
copies the envelope's `updatedAt` the tie is equal and §6.3 does not resolve
it on its own. The result is not a bad pass; it is a conflict raised on both devices on
every pass, forever, triggered by a user pasting a zero-width space from a web
page. Sanitising *inbound* is a no-op against a conforming peer for the same
reason NFC is — the sender already ran it, and the function returns its input
unchanged when nothing is stripped — and it is the write path plus the one-time
pass, not the inbound call, that makes that true.

That argument does not prohibit the bounded timestamp normalisation in §4.1.
The two body timestamp fields are metadata projections, so replacing only those
fields with the trusted envelope values does not rewrite user content or invent
a new ordering. The receiver deliberately republishes the resulting canonical
body and its hash; a peer that ingests that publication receives the same
timestamp projections. This is distinct from sanitising arbitrary text, which
would alter content that the sender intentionally hashed.

This closes a divergence that predates sync. Archive **decode** sanitises
(`archive_codec.dart`, including `_sanitizeFigureJson`) and
archive **encode** does not, so an imported dance was clean and the same text
typed into the editor was not.

The write-path half of that gap has since closed, and this section's rule is
what survives it. #1119 routes every repository write through
`normalizeShareableText`, so `DanceRepository._upsert` does sanitise today, and
#1137 corrected that function's **composition order** to
`NFC(sanitizeImportedText(s))` — the order this section requires. Both halves
are therefore in place on the write path.

What remains is only the stored rows: those written before #1119 and those
written between #1119 and #1137 in the reversed order. No write path revisits
either set, so both are the one-time pass's work rather than a second
chokepoint's. #1137 bumped the pass's algorithm version to 2 precisely so that
rows the version-1 pass had already "normalised" in the wrong order are
revisited rather than skipped as done.

Maintainer's ruling, 2026-08-28, on the scope question this raised: the
sanitiser runs on **all** `shareable` text, not only the columns sync
serialises. The rejected alternative was send-side rejection with the receiver
skipping rather than cleaning, which matches the design's skip-and-report stance
elsewhere but leaves the user a permanent, unactionable report — the offending
characters are invisible, so "this dance will not sync" names a title that looks
entirely normal. Scoping the rule to the sync set was rejected as the same kind
of maintained enumeration this section rejects for NFC.

## 5. HTTP contract

Base path `/v1`. TLS required; a client MUST refuse a non-`https` endpoint
except `http://localhost` and `http://127.0.0.1`. The exemption is an **exact,
case-insensitive match on the host** against those two literals, and nothing
else: not a prefix, not a suffix, not a substring. `localhost.example.com` is a
public host that a `startsWith` or `contains` test admits, and it is registrable
by anyone. Nor is the exemption "the loopback range" — `[::1]`, `127.0.0.2`,
and the encodings `2130706433` and `0x7f000001` that many URL parsers accept
are all outside it. This specification does not widen the hole to save a
self-hoster the trouble.

**The consequence, stated rather than left to be discovered: a self-hosted sync
needs a certificate the client will accept, which in practice means a
publicly-trusted one on a routable name whenever a phone is in the sync set.**
Sync involves at least two devices, so the server is by definition not
`localhost` as seen from the second one; the exemption covers same-machine
testing and never a functioning deployment. **A private CA is a real path on
desktop and not one on Android**, and the rule above does not change that
either way: it forbids an in-app `SecurityContext` or `badCertificateCallback`,
which is trust the *app* extends, and says nothing about trust the *operating
system* extends. `dart:io`'s `HttpClient` honours the OS trust store on
Windows, macOS and Linux — on Windows it enumerates the `CURRENT_USER` and
`LOCAL_MACHINE` stores, so nothing about the platform gates this behind
administrator rights — and on Linux it reads the standard bundle locations,
falling back to a compiled-in list only when none exist. A self-hoster who
installs a private root into the OS store on those platforms will find the
shipping client accepts their server, with no in-app affordance and nothing for
this specification to prohibit.

That path is **available rather than recommended**, and the reason belongs next
to it rather than in a support thread later. A private root in a machine's trust
store lets whoever holds its key forge *any* TLS connection that machine makes —
banking, email, updates — not merely this app's. That is a strictly larger
exposure than the in-app trust-anchor affordance the rule above refuses, which
would have compromised this app alone; refusing the smaller risk on principle
and presenting the larger one neutrally would be incoherent. It is also more
work than it looks: on macOS the import must be followed by an explicit *Always
Trust* step, and the private key has to be generated and then kept somewhere it
cannot leak, by the same person who wanted to avoid registering a domain name.

What that path does not do is cross platforms. On Android, `dart:io` loads
`/system/etc/security/cacerts` and only that, so a user-installed CA is not
trusted for app traffic — the same conclusion the API-24 change reaches, by a
stricter route. On iOS it requires a configuration profile with trust enabled
by hand. Editing the two literals in a build you control is likewise not
practical on iOS, where a free-provisioned build needs re-signing weekly. So a
sync set of two desktops has a working private-CA path today, and any set
containing a phone does not.

The **recommended cross-platform path** is therefore a name under a domain the
self-hoster controls, with a certificate issued over the DNS-01 challenge,
which proves control through a TXT record, requires no inbound reachability,
and may be issued for a name that resolves to a private address. One caveat is
worth stating because it bites exactly this audience: issuance and *resolution*
are separate steps, and DNS-rebinding protection, which some resolvers and
consumer routers enable, refuses to return an RFC 1918 address for a public
name. The self-hoster gets a valid certificate and the second device then
cannot resolve the name at all, a failure with no visible connection to the
instructions they followed. The resolver must be configured to permit it, by a
rebinding allow-list entry or split-horizon DNS.

That is the accepted cost of refusing to ship a trust-anchor escape hatch, and
§10 records the alternative that was left open.

**A note for whoever reads this next.** Dart's published API documentation for
`SecurityContext.defaultContext` states the opposite of the paragraph above —
that Windows and Linux use a Mozilla list — and it is **stale**: the behaviour
changed in Dart 2.14 (`dart-lang/sdk#46370`) and the page was never updated. An
earlier draft of this section asserted the documented behaviour, which is the
reasonable thing to do and was wrong. The claims here were verified against
`runtime/bin/security_context_{win,linux,macos}.cc`. Do not "correct" them back
against the documentation.

**A client MUST verify the server's certificate chain and hostname, and MUST NOT
provide any way to disable that.** This is stated because the rest of this
document's transport rules test the *scheme string*, and a scheme string is not
a secure channel. In Dart, `HttpClient.badCertificateCallback` returning `true`
— or a `SecurityContext` that trusts an injected root — leaves every URL
beginning `https://`, satisfies every check in §8's per-hop table, and reduces
the transport to plaintext against anyone positioned to present a certificate.
The failure has no symptom on either side. A conforming client therefore has no
"trust this certificate anyway" affordance, no debug flag that becomes a
shipped one, and no allowance for a user-supplied trust anchor: with the sync ID
riding every request in an `Authorization` header, an accepted bad certificate
is the same total, unrecoverable disclosure that a plaintext request would be --
not because the address is a secret, but because §8 makes holding it the whole
of the read, write and `DELETE` capability.

### 5.1 Carrying the sync ID

The sync ID travels in the `Authorization` request header using the `Bearer`
scheme. It MUST NOT appear in a URL. The header and scheme are how a request
names the store it addresses; they do not make the ID authentication material
(§3.3).

**The header carries an encoding of the sync ID, not the ID itself.** RFC
6750's `b64token` grammar is ASCII-only, and §8 deliberately permits arbitrary
code points in a word, so the identifier and the transport disagree by
construction. This is not
a mangling risk that degrades gracefully: `dart:io` raises `FormatException:
Invalid HTTP header field value` when a header value carries any code unit
outside ASCII 32–127, tab excepted, so a client sending a non-English ID
**throws before the request is issued**. The threshold is ASCII and not
Latin-1, which matters because it makes the affected population larger than it
looks: `café` throws exactly as `Δ` does. The user cannot sync at all, and the
failure is local, so no server log records it.

A client MUST therefore send, as the `Bearer` value, the **base64url encoding
(RFC 4648 §5, padding omitted) of the UTF-8 bytes of the §8-normalised sync
ID**. A server MUST base64url-decode that value, decode those bytes as
UTF-8, normalise per §8, and derive the storage key from the result. A
`Bearer` value that is not valid base64url, or whose bytes are not well-formed
UTF-8, MUST be rejected with `401` — never repaired, and in particular never
decoded with `U+FFFD` substitution, which would map distinct IDs onto one store
by the mechanism §4.1 rejects for record content.

**The encoding MUST be unconditional — applied to every sync ID, ASCII or
not.** Encoding only when a character requires it makes the header value
ambiguous: the server receiving `Y2FmZQ` cannot tell the encoding of `cafe`
from the literal ASCII ID `Y2FmZQ`, and either reading is a legal ID under §8.
Whichever way it guesses, some pair of users share a store or one user's ID
resolves to two — the same one-typed-ID-two-stores failure this section already
warns about, arriving through a different door.

*Amended 2026-11-11: wording only. This section called the encoded ID "the
credential" and said "The sync ID is not the credential; its encoding is." It
now names the `Bearer` value instead, following the maintainer's decision of
2026-11-11, quoted at §6.14 item 2, that nothing here should imply the store ID
is authentication material of any kind. What a client sends, what a server
decodes, and when it answers `401` are unchanged. The same substitution is made
in §5.4's outcome table and in §9's test vectors. The heading, "5.1
Authentication", is renamed for the same reason.*

Because the encoding is applied *after* normalisation and unwound *before* the
HMAC, the storage key is a function of the normalised ID alone. The encoding
changes what travels, not what anything is stored under, so §8's normalisation
rules and contract 5's single shared definition continue to govern unchanged.

The server MUST derive a storage key as `HMAC-SHA256(pepper, syncID)` and MUST
NOT persist the plaintext sync ID. The sync ID is normalised first, exactly as
§8 specifies; a client and server that disagree there resolve one typed ID to
two stores and report no error at all. The pepper MUST live in server
configuration and MUST NOT be stored in the database. This is server-side only;
the client computes no MAC and MUST NOT hold the pepper.

The pepper MUST be at least 256 bits from a cryptographically secure random
source, generated per deployment. A server MUST NOT ship a built-in, default or
example pepper, and MUST refuse to start when none is configured rather than
substituting one.

**That is a conformance requirement rather than a deployment note, because the
pepper is the only barrier between a stolen database and offline recovery of a
sync ID.** §8 deliberately permits a user-chosen ID below the ~2⁴⁰ reference
strength — the score warns and MUST NOT block — so the design's own tolerance
for a weak identifier is underwritten by this derivation and nothing else. A
pepper that is constant across deployments is public by construction in a
server anyone can self-host, which collapses the storage key back to the bare
hash that §8's advisory ruling assumes it is not. Stating where the pepper
lives without stating what it must be leaves that ruling resting on a value a
conforming server is free to hardcode.

**Content types.** Every request and response body in §5.2 is JSON except a blob
body, which is sent as octets and hashed as sent. A client MUST send `application/json` on a JSON
request body and `application/octet-stream` on a blob `PUT`. A server MUST
accept a `Content-Type` carrying parameters — `application/json; charset=utf-8`
is the same media type — and MUST NOT reject on the parameter. A server MAY
reject a body whose media type is wrong with `415`, and MUST NOT treat a
*missing* `Content-Type` as an error, since neither choice affects what is
stored and an exact-string comparison here rejects conforming clients for a
header that carries no information the request does not already imply.

### 5.2 Endpoints

| Method | Path | Purpose |
| --- | --- | --- |
| `GET` | `/v1/store` | Store metadata: epoch, device list, quota usage. `404` if no store exists for the `id_key`. **Creates nothing.** |
| `POST` | `/v1/store` | Create the store and mint its epoch. `201` on success, `409` if it already exists. |
| `DELETE` | `/v1/store` | Wipe store (destructive). |
| `GET` | `/v1/manifests/{deviceId}` | Fetch one manifest. `ETag` / `If-None-Match`. |
| `PUT` | `/v1/manifests/{deviceId}` | Publish this device's manifest. |
| `DELETE` | `/v1/manifests/{deviceId}` | Remove a device's manifest. Idempotent: `204` whether or not one existed. `404` only when no store exists for the `id_key`. |
| `GET` | `/v1/blobs/{hash}` | Fetch one blob. Immutable; long `Cache-Control`. |
| `PUT` | `/v1/blobs/{hash}` | Upload one blob. Idempotent. |
| `POST` | `/v1/blobs/missing` | Given hashes, return the subset the store lacks. |
| `POST` | `/v1/blobs/batch` | Given up to 200 hashes, return their blobs in one streamed response. |
| `PUT` | `/v1/blobs/batch` | Upload up to 50 blobs in one request; each is answered as its own `PUT` would be. |

Blob and manifest bodies are specified byte-exactly in §4.3 and §4.5, because
they are hashed. The other bodies below are not content-addressed, so nothing
forced their shape and it is stated here instead.

**`ETag` on a manifest `GET`.** The value MUST be the manifest's own content
hash (§4.2), serialised as an RFC 7232 strong validator: the lowercase hex
digest wrapped in double quotes, `"a3f5…"`, quotes included. A client MUST send
it back verbatim in `If-None-Match` and MUST treat `304` as "my cached manifest
is current". Both halves are stated because neither is inferable and both fail
quietly: the manifest hash is already computed on both sides, so any other
derivation is gratuitous divergence, and an unquoted value is not a valid
entity-tag — some HTTP clients reject it, others pass it through, so a server
emitting one interoperates with a client library by luck. The failure is a
permanent fallback to refetching every manifest every pass, which is invisible
except as traffic.

A client MAY keep its cached manifests across restarts, and the reference
client does: each peer's last verified manifest and its `ETag` are kept with the
baseline (never one listing a record kind this build does not know, §4.5), so the first pass after a launch is answered `304` rather than
fetching every manifest again. A kept manifest is used only in the epoch it was
fetched in and only for the device it names. One that no longer decodes is
dropped and fetched again, and one for a device the store no longer lists is
forgotten. A `304` puts back a kept copy that is missing — after a restore
clears the kept copies, or after a device drops out of the store's list and
returns — while a session still holds it. Keeping it changes nothing §6.9 judges: a peer's `writtenAt` is
first seen by the session on its first pass either way.

**`GET /v1/store`.** MUST NOT create anything. When no store exists for the
`id_key` it MUST return `404`. Otherwise it returns:

```json
{
  "epoch": "9c4a1f2e8b7d4a6c9e0f1a2b3c4d5e6f",
  "devices": ["b31f...", "7c02..."],
  "quota": { "blobs": 1234, "bytes": 5242880,
             "maxBlobs": 100000, "maxBytes": 262144000 }
}
```

| Field | Requirement |
| --- | --- |
| `epoch` | The store's current epoch, lowercase hex. Compared at §6.3 step 1. |
| `devices` | Device ids with a manifest in this store, including the caller if it has published. Order is unspecified; a client MUST NOT depend on it. |
| `quota.blobs`, `quota.bytes` | Current usage. |
| `quota.maxBlobs`, `quota.maxBytes` | The §5.4 caps, echoed so a client can warn before hitting them rather than discovering a `507`. |

**A client warns from the quota, and does not depend on it.** The reference
client warns that the store is almost full once either `blobs / maxBlobs` or
`bytes / maxBytes` reaches **80%**, and offers the one remedy this device can
apply by itself — turning on `sync_exclude_imports` (§6.1) — while that setting
is off; it MUST NOT offer a wipe there (§5.3). The quota is advice, so a client
MUST NOT fail a pass because `quota` is absent or malformed: it loses the
warning and nothing else. Every pass that reads the store carries the reading
to the status surface, a pass that later fails included, so a `507` at upload
is shown beside how full the store already was.

`devices` is the peer set that drives step 3's per-peer manifest fetches. A
client MUST exclude its own id from that iteration.

**`POST /v1/store`.** Creates the store, mints its epoch (§7.1) and returns
`201` with the same body `GET` returns. Against an `id_key` that already has a
store it MUST return `409` and MUST NOT disturb the existing store — in
particular it MUST NOT re-mint the epoch, which would present every attached
device with a spurious reset.

**Creation is a separate endpoint because a store lookup must be able to fail.**
An earlier draft had `GET /v1/store` create the store if absent, which made
creating and joining one call. That is convenient and it is why the split is
worth explaining rather than just stating: with it, *no request an enumerating
attacker can send ever fails*. A guessed ID is structurally valid, so it is not
a `401` (§5.1) and not a `403` (§8); it resolves to some `id_key`, and the
endpoint then manufactures a store and reports success. Wrong guesses became
successful creations, distinguishable from hits only by an empty `devices` list,
and §8's enumeration bound rested on a counter of `401` responses that
guessing never incremented. Splitting creation out is what makes a wrong guess
observable to the server as a failure at all, which is what §5.4's budget
accounts for. That accounting is a load and visibility control and not the
bound: §8 rests the enumeration bound on identifier entropy alone, because a
refused guess is still an answered guess.

It also removes a silent client-side failure this specification otherwise works
hard to prevent. Under the merged call a mistyped ID produced a *different,
empty store* that looked exactly like a sync with nothing to say — the same
failure the normalisation rules in §8 exist to prevent, arriving through a
different door. Under the split it is a `404`, which a client can report.

**On the pairing path a client MUST NOT convert a `404` into a `POST` of its own
accord.** Auto-creating on absence rebuilds the merged call out of two requests
and restores the silent-typo failure exactly: the ID at §6.2 step 1 has just
been *typed*, so absence is as likely to mean "you mistyped it" as "no store
exists". Which call to issue is a decision the user has already made at that
step, and §6.14 requires the pairing surface to put it to them.

**In steady state the ID has different provenance but creation still requires a
decision.** At §6.3 step 1 the device knows only that it synced against this ID
successfully before and that no store exists now. The server deliberately
retains no deletion history, so the client cannot distinguish §7.3 inactivity
expiry from an operator wipe. It MUST explain both possibilities and MUST NOT
issue `POST /v1/store` until the user confirms replacement. A declined or
pending decision makes no creation, manifest or blob request.

The two paths therefore remain distinct: a newly entered ID reports that no
collection exists and offers creation as a pairing choice; a previously used ID
reports that the collection no longer exists, explains why that may have
happened, and offers replacement. Neither path silently creates. Maintainer
ruling, 2026-09-01.

`POST` carries no request body. The epoch is minted by the server and by nothing
else (§7.1), and there is no other creation-time parameter, so a body could only
carry something a client MUST NOT supply.

**`POST /v1/blobs/missing`.** Request and response are both objects, not bare
arrays, so either can gain a field without a `v` bump:

```json
{ "hashes": ["e3b0c442...", "a3f5b1c9..."] }
```

```json
{ "missing": ["a3f5b1c9..."] }
```

`missing` is the subset of `hashes` the store lacks; a hash the store already
holds is omitted. A store "holds" a hash only if it can serve the bytes: a hash
whose reference exists but whose file is absent (external file loss or a
partial restore) MUST be reported missing, so the client's ordinary `PUT`
below can repair it. Every hash in the request MUST match `^[0-9a-f]{64}$`
(§7.1) — the whole request is rejected `400` if any does not, rather than the
offending hash being skipped, so a client cannot read a short response as
"present".

**`POST /v1/blobs/batch`.** Fetches many blobs in one request, so that a
device's first download of a large library is not one request per record. The
request is an object, like `POST /v1/blobs/missing`'s:

```json
{ "hashes": ["e3b0c442...", "a3f5b1c9..."] }
```

It MUST name at most 200 hashes (§5.4), each matching `^[0-9a-f]{64}$`, and none
twice; a request that breaks any of these is rejected whole, `413` for the
count and `400` otherwise. `GET /v1/blobs/{hash}` is unchanged beside it.

A `200` response has `Content-Type: application/vnd.callers-compendium.blob-batch`
and `Cache-Control: no-store`, and its body is a sequence of **frames, exactly
one per requested hash, in request order**:

| Bytes | Field |
| --- | --- |
| 1 | Status: `0` blob, `1` missing, `2` not sent. |
| 32 | The hash the frame answers, as raw bytes. |
| 4 | Status `0` only: the blob's length, unsigned big-endian. |
| *length* | Status `0` only: the blob's bytes, exactly as `GET /v1/blobs/{hash}` would serve them. |

- **Missing** means what `404` means on `GET /v1/blobs/{hash}`: the store has no
  reference to the hash in its current epoch, or the reference survives and its
  file does not (§7.1). A client MUST treat a missing frame exactly as it treats
  that `404` (§6.3 step 5).
- **Not sent** means the response reached its byte cap (§5.4) before this blob.
  Once one hash is not sent, every later hash in the response is not sent
  either, so what a response carries is always a prefix of what was asked. The
  cap is above the largest blob, so the first blob a response names is always
  sent. A client asks for not-sent hashes again.

The server MUST produce the body as it sends it, reading each blob only when its
frame is reached, and MUST NOT assemble the whole response first. When the
request's `Accept-Encoding` admits `gzip`, the server SHOULD send the body with
`Content-Encoding: gzip`. A client MUST bound what it reads by the response cap
in §5.4, encoded and decoded. A client MUST NOT apply a fixed expansion-ratio
limit to this response: canonical record blobs share most of their keys, and a
batch of them compresses past 10×; the absolute cap is what bounds the memory a
response can cost.

The status of the whole response is about the whole request. A store that does
not resolve is `404` and counts as a failed resolution (§5.4), as on every
store-scoped request; `429` and `5xx` mean what they mean elsewhere. A blob the
store cannot serve is never a `404` *response*: it is a missing frame inside a
`200`.

**A frame stream rather than JSON or `multipart/mixed`.** JSON would carry each
blob base64-encoded, a third larger before compression, and a client could not
use any blob before the closing brace. Multipart needs a boundary that occurs
in no blob, which the server can only promise by scanning every blob first,
and gives the client headers and boundaries to parse for no information it
uses. Length-prefixed frames are read by a few lines of code, need no
scanning on either side, and each one names its hash, so a client verifies and
keeps each blob as it completes. When the connection drops part-way, the blobs
that arrived whole are already usable.

**A server without this route.** A self-hosted server updates on its own
schedule, and a proxy in front of one may refuse a `POST` it would let a `GET`
through. Apart from `429` and the `5xx` statuses that stop downloads (§6.3
step 5), a client MUST treat any non-success answer to this request — `400`,
`404`, `405`, `413`, `501` and the rest — a `200` without the media type above,
or a batch that is malformed or over its caps, as a server that does not serve
the route. It keeps the blobs that arrived whole, fetches the rest with
`GET /v1/blobs/{hash}`, raises no notice, and SHOULD NOT ask again for the
rest of the session; a client that observes a new store epoch MAY ask again.
`400` matters most: an Athenaeum from before the route reads `batch` as a
malformed hash. A client MUST NOT report a refusal of the whole batch against
each of its records: each record gets the answer its own request gets, and a
proxy's `413` on a `POST` says nothing about any of them.

> **Amended 2026-10-11.** This endpoint, its frame format, the caps in §5.4 and
> the fallback rule were added by the change that introduced them, on its
> author's judgement rather than a maintainer ruling. How a batch is charged
> against the request-rate limits (§5.4) was the author's recommendation,
> approved by the maintainer on 2026-10-12.

**Blob `PUT` verification.** The server MUST verify that the body hashes to
`{hash}` under §4.2 and MUST reject `400` if it does not. Without that check
any holder of the sync ID can store arbitrary bytes under a chosen hash, which
would break the content-addressing that "Immutable; long `Cache-Control`"
depends on and let a peer serve one record's bytes under another's name. A
`PUT` to a hash the store already holds MUST be treated as a no-op returning
`200` and MUST NOT overwrite the stored bytes; once verified the bytes are
identical by definition, so a rewrite can only be a downgrade. The one
exception is a hash whose reference exists but whose file is absent: there are
no stored bytes to protect, so the `PUT` writes the verified body back (still
`200`), after checking it against the recorded size, and MUST NOT charge quota
again or alter the reference. The no-op MUST NOT update `uploaded_at` either. That column is the sole input to §7.3's grace
window, so refreshing it on each repeat `PUT` would let a client that re-uploads
the same never-manifested blob every pass keep it collection-immune
indefinitely, and the window would bound nothing.

**`PUT /v1/blobs/batch`.** Uploads many blobs in one request, so that a device
publishing a large library of its own is not one request per record.
`PUT /v1/blobs/{hash}` is unchanged beside it. The request has
`Content-Type: application/vnd.callers-compendium.blob-batch` and its body is a
sequence of frames in the format of the batch response above, every one a blob
frame (status `0`): at most 50 (§5.4), no hash twice, and no blob over the blob
cap. A request that breaks any of these is rejected whole and stores nothing:
`413` for the count or a blob's size, `400` for anything else, a frame cut short
or of another status included. A client SHOULD send the body with
`Content-Encoding: gzip`. The server MUST NOT apply a fixed expansion-ratio
limit to it, for the reason given for the batch response; the absolute cap in
§5.4 bounds it instead.

Each blob is then what its own `PUT /v1/blobs/{hash}` would be: verified against
its frame's hash (`400`), checked against the allow-list (§7.2, `422`, or `413`
for JSON nested past the parse depth), and stored (`201`), or a no-op on a hash
the store already holds (`200`, writing a lost file back as above). A `200` response carries one result per frame, in
request order:

```json
{ "results": [ { "hash": "e3b0c442...", "status": 201 },
               { "hash": "a3f5b1c9...", "status": 422 } ] }
```

Each status is the one that blob's single `PUT` would get, with two
differences. Once a new blob would pass a store quota, it and **every later new
blob in the batch is `507`**, even one small enough to fit, so the new blobs a
batch stores are always a prefix of the new blobs it carried; a blob the store
already holds is still `200` after that point. And a batch checks each blob's
hash and allow-list before the quota, so a malformed or refused blob is `400`
or `422` even in a full store, where its single `PUT` checks the quota first
and is `507`. A blob answered `200` or `201` is stored
whatever the batch's other results are. Below the server's free-space floor
(§5.4), every blob that passes its hash and allow-list checks is `507`, one the
store already holds included, as its single `PUT` would be, and the batch
stores nothing; the response is still a `200`, so a client reads that `507` as
the refusal that stops its upload and not as a server without the route.

As on the batch read, the status of the whole response is about the whole
request: a store that does not resolve is `404` and counts as a failed
resolution (§5.4), and `429` and `5xx` mean what they mean elsewhere. A refused
blob is never the response's status; it is a result inside a `200`.

**A client never sends a blob over the blob cap**: it holds the record back
(§6.9), since one such blob refuses the whole batch with `413`.

**A server without this route.** Apart from `429` and the `5xx` statuses other
than `501` and `507`, a client MUST treat any non-success answer to this request,
or a `200` whose body is not one result per blob in request order, as a server
that does not serve the route. It uploads those blobs with
`PUT /v1/blobs/{hash}`, raises no notice, and SHOULD NOT try the batch again for
the rest of the session; a client that observes a new store epoch MAY try again.
An Athenaeum from before either batch route answers `400`, reading `batch` as a
malformed hash, and one that serves only the batch read answers `405`.

> **Amended 2026-10-12.** This endpoint was added by the change that introduced
> it, on its author's judgement rather than a maintainer ruling: `PUT` on the
> read's path, its frame format, the 50-blob cap, storing a batch in one
> transaction, the `507` prefix, and the fallback rule. How a batch upload is
> charged against the request-rate limits (§5.4) was the author's
> recommendation, approved by the maintainer on 2026-10-12 as an initial
> specification.

### 5.3 Status codes

| Code | Meaning |
| --- | --- |
| `200` | OK. |
| `201` | Blob, manifest, or store created. |
| `204` | Deleted. |
| `304` | Manifest unchanged. |
| `400` | Malformed request. |
| `401` | Missing or malformed `Authorization`. |
| `403` | Sync ID fails the structural rule (four hyphen-separated words), or the operator has suspended it (§7.6). |
| `404` | No such blob, manifest, device — or store. On a store-scoped request this is also the signal an enumerating client sees, and §5.4 budgets it. Not used by `DELETE /v1/manifests/{deviceId}`, which is idempotent — see below. On `POST /v1/blobs/batch` it means only that the store does not resolve: a blob the batch cannot serve is a *missing* frame inside a `200` (§5.2). The same holds for `PUT /v1/blobs/batch`. |
| `409` | Conflict: a stale epoch on a manifest `PUT`, or a `POST /v1/store` against an `id_key` that already has one. |
| `413` | Payload exceeds a cap. A `POST /v1/blobs/batch` naming more than 200 hashes is `413`; a *response* reaching its byte cap is not an error, and lists the rest as not sent (§5.2). A `PUT /v1/blobs/batch` carrying more than 50 blobs, or a blob over the blob cap, is `413`. |
| `415` | Body media type is not the one the endpoint expects (optional; see §5.1). |
| `422` | Payload is not a whole record, or was rejected by the allow-list (§7.2). In a `PUT /v1/blobs/batch` this and every other refusal of one blob is a result inside a `200` (§5.2). |
| `429` | Rate limited. `Retry-After` set. Also a client holding its share of large-body requests in flight (§5.4). |
| `503` | The server is handling as many large-body requests as it allows at once (§5.4). `Retry-After` set; transient. |
| `507` | Store quota exhausted, or the server's storage below its free-space floor (§5.4). |

**Deleting a manifest is idempotent, and deleting a store is not.** `DELETE
/v1/manifests/{deviceId}` MUST return `204` whether or not a manifest existed
for that device; it MUST NOT return `404` for an absent one. `DELETE /v1/store`
keeps the opposite rule and returns `404` when no store exists for the `id_key`,
because that answer is the store-existence signal §5.4 budgets and §5.2's
create/lookup split exists to preserve. The divergence is deliberate: a device
retrying after a lost response needs the retry to be safe, and a `404` here
would tell the caller nothing it could act on — the manifest is gone either way,
and the caller cannot distinguish "already deleted" from "never published".

There is no distinct "expired" status. Reset detection is the epoch's job. A
client receiving `404` from a *within-store* endpoint — a manifest, a blob —
recovers by calling `GET /v1/store`, which tells it whether the store still
exists at all. A `404` from `GET /v1/store` itself means the store is gone:
it may never have existed, §7.3 may have reaped it, or an operator may have
wiped it. On a newly entered ID the client reports a missing collection. On a
durably previously successful ID it requests the replacement confirmation in
§6.3 step 1. Only confirmation issues `POST`; the fresh epoch then makes every
peer fresh-attach. No distinct server status is needed because the client
reports the uncertainty rather than claiming a cause the server cannot prove.

`413` and `507` divide on **per-request versus per-store**, and the split is
normative because it is otherwise a coin toss. A single request exceeding a
size cap — blob size, manifest size, parse depth, decompressed size, or the
number of elements in a request body such as §5.4's hashes-per-request cap — is
`413`. Any *aggregate* cap on the store is `507`: blobs per store, bytes per
store, and **devices per store**, so the 33rd device attaching receives `507`
rather than `413` or `429`. A client MUST surface `507` to the user and MUST NOT
retry it without user action, since nothing the client does alone clears it.
The same holds for the `507` of the free-space floor (§5.4), which is a
server-wide condition and not the store's: only the operator clears it, and the
client has no way to tell the two apart.

That last rule has one qualification the client MUST honour. §7.3 keeps
unreferenced blobs for a 24-hour grace window, so space freed by deleting
records or detaching a device may not be reclaimable immediately: a `507` can
persist after the user has already done the thing that should clear it. The
client MUST NOT present such a `507` as permanent, and MUST NOT treat the
user's corrective action as having failed. `DELETE /v1/store` is the only
in-band remedy that acts at once, and it is destructive, so it MUST NOT be
offered as the first response to a quota error.

`422` MUST be surfaced to the user, logged, and MUST NOT be silently retried.

### 5.4 Limits

Every limit MUST be enforced before allocation, streaming-abort style.

| Limit | Value |
| --- | --- |
| Blob size | 1 MB (1,048,576 bytes); a client holds back a larger record (§6.9) |
| Manifest size | 16 MB |
| Blobs per store | 100,000 |
| Bytes per store (blobs and device manifests) | 250 MB |
| Devices per store | 32 |
| Hashes per `POST /v1/blobs/missing` request | 10,000 |
| Hashes per `POST /v1/blobs/batch` request | 200 |
| `POST /v1/blobs/batch` request body | 64 KB |
| Blob bytes per `POST /v1/blobs/batch` response | 2 MB, plus at most 37 bytes of framing per hash; later blobs are *not sent* (§5.2) |
| Blobs per `PUT /v1/blobs/batch` request | 50 |
| `PUT /v1/blobs/batch` request body, decoded | 2 MB plus 7,400 bytes, the most a batch response occupies; a client keeps a batch's blob bytes within 2 MB |
| JSON parse depth | 32 |
| Decompressed size of a `Content-Encoding: gzip` body (§4) | 10× compressed, cap 32 MB; encoded size also capped per route (decoded limit plus gzip framing slack) |
| Request rate, per client IP | 5/second, burst 300; a `POST /v1/blobs/batch` of *n* hashes costs 1 + ⌈*n*/20⌉ (below); a `PUT /v1/blobs/batch` of *n* blobs costs 1 + ⌈*n*/10⌉ (below) |
| Request rate, per store (`id_key`) | 15/second, burst 600 |
| **Failed store resolutions**, per client IP | 10/minute, burst 20 |
| **Failed store resolutions**, server-wide | 1,000/minute |
| Store creations (`201` from `POST /v1/store`), per client IP | 5, refilled at 5/hour |
| Store creations (`201` from `POST /v1/store`), server-wide | 60/minute |
| Large-body requests in flight, per client IP | 4; one more is `429` with `Retry-After` |
| Large-body requests in flight, server-wide | 16; one more is `503` with `Retry-After` |
| Free space on the filesystem holding the server's data | blob and manifest writes are `507` below 1 GiB |

**The client IP is keyed by network, not by every address, for IPv6.** The
per-client-IP rows count an IPv4 client per address and an IPv6 client per
**/64**. A subscriber is normally delegated a /64 or more and can present 2⁶⁴
distinct source addresses inside it, so a per-address key would hand an IPv6
client a fresh full bucket per address — the per-IP row would see nothing of a
guessing campaign (§7.5 requirement 6) — and minting addresses would fill the
server's bounded bucket tables and evict honest clients. An IPv4-mapped address
(`::ffff:a.b.c.d`) is keyed as its IPv4 address: its /64 is the same for every
IPv4 client, and masking it would be one global bucket. Textual variants and
zone IDs of one address are one client. A /48 holder still gets 65,536 buckets;
that is accepted, and a wider mask was rejected because it would merge unrelated
subscribers at carriers that give each device a /64.

The request-rate rows bound load: the work every request costs whatever it
carries — decoding the header, the store lookup and its `last_seen` write, the
request-path deletion retry (§7.3) — and the bytes it sends. **A
`POST /v1/blobs/batch` naming *n* hashes costs 1 + ⌈*n*/20⌉ tokens on both
rows**, so a full batch of 200 costs 11. The server MUST charge the extra
⌈*n*/20⌉ only once the store resolves: a request for a store that does not
resolve costs one token, as any request does, and counts as a failed
resolution. A batch that either bucket cannot cover MUST be refused whole with
`429`, taking nothing beyond its request token, and never trimmed to what is
affordable — a `429` on a batch then always means nothing was sent, which is
what §6.3 step 5 stops on. Its `Retry-After` is how long until both buckets
could pay for the same batch sent again, request token included, rounded up to
whole seconds. The charge is capped at what a full bucket holds, so a burst an
operator configures below 11 delays a full batch rather than refusing every
one. An operator may change the 20 with the rest of these values.

**A `PUT /v1/blobs/batch` of *n* blobs costs 1 + ⌈*n*/10⌉ tokens on both
rows**, so a full batch of 50 costs 6, under every rule above for a batch read:
charged only once the store resolves, refused whole with `429` and the same
`Retry-After` when either bucket cannot cover it — and a refused batch stores
nothing — and capped at what a full bucket holds. A blob the store already holds
costs what a new one does. The server can count the blobs only once it has read
the body, so a batch refused here has still cost that read, up to the body cap.
An operator may change the 10 with the rest of these values.

**Why 1 + ⌈*n*/20⌉.** Measured on the reference server (in-process, a 4-vCPU
Xeon at 2.1 GHz, across runs), a single-blob `GET` costs 0.45–0.65 ms of handler
time and a 200-hash batch 7–11 ms, or 10.5–15 ms with gzip — about 22 single
`GET`s, for 200 records: nearly all of a request's cost is paid once whatever
it carries. At the per-IP row's 5 a second, charged one token, a batch would
let one address pull 60,000 records a minute instead of 300 and double the
worst-case bytes a token buys. Charged 1 + ⌈*n*/20⌉, one address sustains about
5,500 records a minute in about 0.8 MB of gzip; a token still buys at most
1 MB, so the worst case per address stays at 300 MB a minute; and because the
50 ms deletion retry is charged per request, the worst-case handler time per
address falls from about 15 s a minute to about 1.4 s. A 5,000-record first
download needs 275 tokens for its 25 batches, inside the 300-token burst. (These
figures were first worked at the earlier 60 a minute, where each is a fifth as
large, and the rule was approved on them.)
Exempting batches from the per-IP row instead was rejected: the per-store row
alone bounds nothing per address, which can hold any number of stores, and the
per-IP row is what bounds the work of guessing at stores. When
the per-IP limit is enforced at the proxy (§7.5 requirement 6), the proxy
counts requests, not this cost; the server's own row still applies.

**Why 5 a second, burst 300.** When this rate was chosen, downloads were
batched and a device's first *upload* was still one `PUT` per record (§6.3
step 7), so the per-IP row mostly paced that upload: a 1,000-record upload
spent the burst, met the limit, and finished over a few passes a minute apart
(§6.12; four, measured), where 60 a minute stretched it over a quarter of an hour.
Uploads are now batched too (below). The row is also what a guess at a store costs, so
§8's figures scale with it, five times those at 60 a minute; the maintainer
chose 5 a second, burst 300, on 2026-10-12 with those figures in front of them,
over 10 and 20 a second and over keeping 1 a second with a larger burst. The
per-store row is three times the per-IP row, so that a few of one store's
devices syncing together are not held to one device's pace; that ratio is the
change author's choice. `server/tool/load_test.dart` measures what one server
process sustains on given hardware, and runs these rows with
`--shipped-request-limits` to show where they refuse.

**A server-wide request limit was considered and rejected.** It would cap the
load every client together can place, but it refuses before the store lookup
and so refuses everyone alike: at 150 a second, about thirty addresses at the
per-IP rate, sending even malformed requests, would hold every honest user
out. The server-wide failure row is scoped to failures for exactly that reason
(below). Without one, a server past its capacity answers slowly, and the client
already treats a timed-out request as transient and retries (§6.12).

**Why the batch caps are what they are.** 200 hashes is a request body of about
13 KB and, at the median record size measured when the route was added (1.7 KB
for a dance, 4 KB for a program), a response of about 350 KB before
compression and about 30 KB after it, so a 1,000-record first download takes
five requests. The 2 MB byte cap keeps even a response of unusually large
records inside the client's 30-second request deadline on a slow connection —
about 16 seconds at 1 Mbit/s with no compression at all — and is twice the 1 MB
blob cap, so the first blob always fits.

**Why an upload batch holds 50 blobs, and how it is charged.** The server stores
a batch in one SQLite transaction: one quota check and one commit instead of one
per blob, which is most of what a single `PUT` costs. The reference server
serves every request on one thread, so nothing else is answered while a batch
is stored. Measured on the reference server (in-process, a 4-vCPU Xeon, across
runs, into a store of about 5,000 blobs), a single `PUT` costs 4–13 ms of
handler time, growing with the store because its quota check scans the store's
blob rows; a batch of 200 cost 210–250 ms, a stall every other user of the
server would feel, and a batch of 50 costs 58–147 ms. 50 keeps the stall to
what ten to twenty single `PUT`s cost.

**Why 1 + ⌈*n*/10⌉.** A blob costs far more to store than to read — 1.2–2.9 ms
each in a batch of 50, against 35–75 µs in a batch read — so the read's 20 per
token would let one address spend, in the typical case, up to about three times
the server time single `PUT`s let it spend: at the per-IP row's 5 a second, 75
full batches a minute, 4.4–11 s of handler time against 1.2–3.9 s. At 10 per
token one address sustains 2,500 blobs a minute in at most 50 batches,
2.9–7.4 s, and in the worst case, with the 50 ms deletion retry on every
request, about 9.9 s against single `PUT`s' 18.9 s. (These figures were first
worked at the earlier 60 a minute, where each is a fifth as large, and the rule
was approved on them.) Measured end to end through the reference client against
the reference server at the shipped limits, a device publishing 1,000 records
of its own finished in one pass and 19 seconds and 5,000 in two passes and about
2.5 minutes, where one `PUT` a record, measured the same way, took four passes
and about 4 minutes and seventeen passes and about 26 minutes. 5 per token would match a single `PUT`'s handler
time per token and lengthen those waits.

The failed-store-resolution rows raise the
cost of casual probing and make an enumeration attempt visible in the operator's
metrics, and the server-wide row keeps a distributed prober from consuming the
service — a per-IP limit alone is defeated by distributing the guessing, which
is exactly what an attacker enumerating sync IDs would do.

**They are not §8's enumeration bound, and an earlier version of this
specification said they were.** Because the saturated server must keep serving
requests that resolve — see the rule below, which is right — a throttled
response answers the sender's question as well as an untruncated one would: a
`429` means "would have failed" and a `200` still means "found". Throttling the
label leaves the information intact, so the budget cannot bound guessing and §8
now rests that argument on identifier entropy instead. The rows below stay
because their other jobs are real.

**A failed store resolution is any response that tells the sender whether a
store exists when they had not already shown they knew.** Exactly four outcomes
qualify, and a server MUST count all four:

| Outcome | What it reveals |
| --- | --- |
| `401` | The `Bearer` value was malformed (§5.1). |
| `403` | The sync ID fails the structural rule (§8), or is suspended (§7.6). |
| `404` on a store-scoped request | No store exists for this `id_key`. |
| `409` on `POST /v1/store` | A store *does* exist for this `id_key`. |

**Counting only `401` would bound nothing, and an earlier draft of this
specification did exactly that.** A guessed sync ID is well-formed and
structurally valid, so it produces neither `401` nor `403`; under the merged
`GET`-creates-if-absent endpoint it produced `200`. The counter §8's arithmetic
named could not be incremented by the attack it was supposed to bound, while
appearing configured, firing on broken clients, and reading as correct. The last
row matters for the same reason in the opposite direction: without it, `POST`
becomes the oracle that `GET` used to be, since "already exists" is as
informative as "found".

**The creation rows bound store rows rather than guessing, and not bytes.**
Every `POST` that succeeds costs a row that lives until §7.3 reaps it, and no
per-ID limiter engages because each creation uses a fresh `id_key`. Honest
creation happens once per store in its lifetime, so 60/minute is several orders
of magnitude above legitimate demand and still caps live empty stores at roughly
2.6 million against the 30-day TTL. Without this row the failure budget alone
would leave creation unbounded, because a *successful* creation is not a failure
and must not be counted as one — an honest first pairing would otherwise consume
the same budget as an attack. An earlier version of this paragraph said the row
bounds *storage*. It bounds rows: each store it admits may still fill its own
byte quota, so what the server-wide row protects is the store table and the
sweep that walks it, and the bytes on disk are bounded only by the free-space
floor below (amended 2026-11-11, with the floor).

**The per-client-IP creation row is in front of the server-wide one.** The
server-wide row is one window every address shares, so without a share per
address one client could spend all of it — sixty creations, then `429` for
every honest first pairing anywhere for the rest of the minute. A request the
per-IP row refuses is not charged to the server-wide row, and one the
server-wide row refuses gives its per-IP token back, so an address is charged
only for stores it actually created. A burst of 5, refilled at 5 an hour,
covers a household pairing and then replacing a store (§6.3 step 1) with room
to spare; past it, `Retry-After` is the time to the next token, about twelve
minutes. Behind carrier-grade NAT every subscriber sharing one IPv4 address
shares one share, so a first pairing there can wait for a token; that is
accepted, because creation is once per store and the wait is bounded. The
server-wide row stays because the per-IP row binds nothing against
a client holding many addresses — a /48 holds 65,536 /64s — and is what still
bounds the store table then. Both values are the change author's choice
(2026-11-11), and an operator may tune them with the rest.

**Large-body requests are counted while they are in flight.** A manifest `PUT`
and `POST /v1/blobs/missing` may carry 16 MB, a `PUT /v1/blobs/batch` 2 MB and a
blob `PUT` 1 MB, and the reference server holds each body in memory while it
reads, decodes and stores it. The request-rate rows count requests, not
requests in flight, so they do not bound that memory: one address may start
some 600 requests in a minute (the burst of 300 and 5 a second after it), and a
client that sends its body slowly keeps each one open. Measured on the reference
server before these rows (2026-11-11), 40 stalled 15 MB manifest `PUT`s took its
resident memory from 169 MB to 740 MB, and 40 unread `GET`s of a 15 MB manifest
from 170 MB to 746 MB, held there until the connections closed. With these rows
and the streamed `GET`s below, the same `PUT`s ended at 137 MB from one address
and 362 MB from 40, and the `GET`s at 123 MB.

A server MUST bound how many it holds at once, per client IP and server-wide,
and refuse one past either bound before reading its body: past the client's own
share with `429`, past the server's with `503`, both with `Retry-After`. Other
requests are not counted — their bodies are capped at 64 KB or absent — so a
lookup, a read or a delete is never refused by these rows. A counted request's
body MUST arrive whole within a deadline, or the server stops reading it,
releases its slot and closes the connection; without one, a client that
trickles its body, or sends part of it and falls silent, holds its slot for as
long as the proxy lets it, and a handful of addresses doing so would hold every
upload on the server out. The reference server closes the connection without a
response, so the client sees a dropped connection rather than a status. Its
deadline is 60 seconds, twice the reference client's 30-second request
deadline, so it never cuts off a request that client is still waiting on.

The reference server also answers a manifest `GET` and a blob `GET` from storage
a chunk at a time as the client reads it, rather than holding the body whole
until it is sent, so a client that stops reading pins about one chunk. A
manifest `GET` is not a snapshot: each chunk is read afresh, and if the device
replaces its manifest before the last chunk is read, the response ends short
rather than splicing two manifests, and the reader fails the request as it
would on a dropped connection. A reader on a slow link fetching a large
manifest from a device that publishes often can therefore fail more than once;
the change author accepted that over holding every manifest being sent in
memory, since the next attempt starts again with the then-current manifest.

The server-wide row refuses honest uploads while it is full, which is the cost
§5.4 rejected for a server-wide *request* limit (above). It is accepted here
because the alternative is not a slow server but an exhausted one, which
refuses everyone everything; because it engages only on large-body requests,
after each address's share, so it takes several addresses each holding its
whole share to fill it; and because the body deadline bounds how long any
request can hold a slot. It does not stop an attacker with many addresses — a
/48 holds 65,536 /64s — from keeping it full by sending slow bodies one after
another, any more than the server-wide creation row stops one from spending
its creations; it turns what would be a server out of memory into uploads
refused for as long as the attack lasts, with lookups, reads and deletes
unaffected, and the reference server raises an operational alert when it
engages. A client refused it treats the `503` as transient and retries by
itself (§6.12). The values, 4 per client IP and 16 server-wide, are the change
author's choice (2026-11-11): the reference client sends one request at a time,
so 4 leaves room for a few devices behind one address, and 16 holds the worst
case near 256 MB of bodies. An operator may change them.

**The free-space floor keeps a full disk from becoming an outage** (amended
2026-11-11). Every quota above is per store, and creating a store needs only a
structurally valid sync ID, so nothing per store bounds the bytes all stores
together write. When the disk fills, every SQLite write fails for everyone,
including the `last_seen` write every request makes, and the server stops
answering correctly at all. So a server MUST refuse blob and manifest writes
with `507` while the filesystem holding its data has less free space than a
floor, and MUST keep serving reads and deletes below it. It MUST still admit a
manifest `PUT` no larger than the manifest that device already has stored:
a manifest that drops entries without naming any new blob — the one a device
publishes after the user turns on *Skip unused imported dances*, which is the
advice the reference client gives with a `507`, or after records are erased
outright — is how a user shrinks what a device holds in the store, and refusing
it would leave `DELETE /v1/manifests/{deviceId}` and `DELETE /v1/store` as the
only remedies, where §5.3 forbids offering the destructive one first. Deleting
a record does not shrink anything below the floor: it publishes a tombstone,
which is a new blob, and that upload is refused like any other. A
store's other requests — creation, lookup, `POST /v1/blobs/missing` — write at
most a row and are not refused. A server that cannot read its free space admits
the write: the floor is a margin ahead of a full disk, and refusing every upload
because the margin cannot be measured would be an outage of its own. A floor,
rather than a server-wide byte quota or a cap on live stores, was the
maintainer's (@ibanner56's) choice among the remedies the 2026-11 server audit
put to them; the rule's details and the reference server's default of 1 GiB
are the change author's. That default is four times what its large-body
requests in flight can write at once, so writes already past the check cannot
take the disk to empty; an operator may change it, or set it to zero.

These specific values are my choice, not a derivation from anything in the
design; what is derived is the *shape* — that the limit which matters counts
failures rather than requests, and is global rather than per-IP. An operator may
tune the numbers. Lowering the server-wide row costs visibility and load
headroom; it does not weaken §8's bound, which rests on identifier entropy
alone. A saturated limit still answers every guess it refuses, so it never
bounded guessing to begin with.

A server-wide failure limit would be a denial-of-service vector if it could lock
out honest users, so it MUST be scoped to requests that *fail*: while it is
saturated the server MUST continue to serve requests that resolve an existing
store normally, and reject only those that would have produced one of the four
outcomes above anyway. This is the rule that stops the budget from bounding
guessing — a refused guess is still an answered guess — and it is kept anyway,
because the alternative hands every attacker a total outage for the price of
saturating the budget, and because §8 no longer asks the budget to carry a bound
it cannot carry. A user holding a valid sync ID for an existing store is
therefore never affected by another party's guessing: every request they make
resolves. A user mistyping an ID sees a `429` instead of a `404` — a worse
message for the same outcome. A user creating their *first* store while the
budget is saturated is refused, which is the one honest case this control can
delay; it is bounded by the same window, and it is the price of making a wrong
guess cost something.

*Amended 2026-11-11: wording only, following the maintainer's decision quoted
at §6.14 item 2. "Correctly-authenticated requests" is now "requests that
resolve an existing store" — the set the rule's second clause already
implied, and the wording §9's vector for this rule already used. The requirement is unchanged.*

## 6. Client conformance

### 6.1 Enablement

Device Sync MUST be disabled on every installation until the user turns it on.
An unconfigured app MUST make no sync-related network call. It gets its own
top-level Settings blade.

Every settings key Device Sync introduces, apart from §4.1's completion marker
(`deviceLocal`, and never synced either), is `deviceScoped` and MUST NOT sync,
with three exceptions. `sync_device_id` is `protocolIdentifier` and `sync_id` is
`storeAddress` (§3.3); `sync_capabilities:<deviceId>` is `shareable` and does
sync, because telling the other devices is its purpose (§6.15). The first two
travel on every request and MUST NEVER be
applied from a peer. Neither of those two widens what a *record* may carry: both
settings are forbidden from every blob, and a blanket rule that omitted them would
classify the store address as never-transmittable while the protocol
requires it on every request.

**Every key the feature introduces MUST also be excluded from the JSON
backup.** `isBackupEligibleSettingKey` treats `kBackupSettingsDenylist` as the
whole of the exclusion and everything else as content a restore replaces, so a
key that is merely classified still travels. W5 and W13 MUST denylist each key
they add, and a restore test MUST assert that restoring a backup taken on a
syncing device leaves sync off, adopts no device ID, and stores no sync ID.

This does **not** follow from the classifications above, and MUST NOT be
justified that way. The backup filter is not derived from `EgressClass` and
#923 ruled that it should not be, so "not `shareable`, therefore not in a
backup" is not a rule this codebase enforces. `deviceLocal` explicitly permits
a user-controlled local backup, while the settings classified `deviceScoped`
(`window_frame`, `last_backup_at` and the one-time migration markers among them)
are denylisted by name or prefix. The
protocol's backup exclusions therefore remain key-specific: a newly introduced
sync setting must be added explicitly rather than relying on its classification.
A restored `sync_enabled` contradicts the first paragraph of this section,
which requires sync be off until the user turns it on — consent given on one
device is not consent on another. A restored `sync_device_id` is exactly the
adoption §3.3 rule 3 forbids, and hands two devices one manifest by a route no
envelope check sees. A restored `sync_id` puts a store address into a
plaintext file users mail to themselves, and attaches whatever device restores
it to that store.

*Amended 2026-11-11: wording only. The restore test's "stores no credential" is
now "stores no sync ID", the only value it ever referred to, following the
maintainer's decision quoted at §6.14 item 2. The test is unchanged.*

**`sync_exclude_imports`** is one of those keys: a per-device toggle, default
**off**, which trims what this installation publishes. It is `deviceScoped`
rather than `shareable` because it is a statement about this device's upload
budget, not about the library: a phone may want it on while a laptop does not.

It governs **upload only**. A device with it on still applies imported dances a
peer publishes. Filtering the *download* side does not converge: a peer would go
on advertising the record, this device would never record agreement for it, and
every subsequent pass would re-fetch and re-discard it forever — the merge table
in §6.3 has no "ignore" action, and adding one would need per-record state that
outlives the setting.

**Scope: a dance carrying import provenance that no published record cites.**
Provenance alone decides it; there is no pristine-tracking, so a dance edited
heavily after import is still an imported dance. The citation clause is
load-bearing and is the §6.9 withholding fixpoint run in reverse: withholding an
imported dance outright would withhold every program citing it, by the same
database-enforced-foreign-key closure §6.9 already specifies, and most programs
cite imported dances — so the naive reading removes the user's programs from
sync in order to save space, which is not a lean sync but a broken one.
Retaining cited dances leaves exactly the population the setting exists for: a
large imported corpus of which a handful of dances are actually used.

Two consequences MUST be surfaced rather than left to be discovered. Turning the
setting **on** does not delete anything from peers — absence never deletes
(§6.4, §6.2 step 5) — so records already published stay live on any peer holding
them, and this device simply stops advertising them; the blobs become
collectable under §7.3 only once no manifest references them. Turning it **off**
republishes, which is an ordinary upload and needs no special path.

### 6.2 Attach

1. User chooses **create a new store** or **connect to an existing one**
   (§6.14), then enters or accepts a sync ID and confirms the endpoint.
2. Connecting: `GET /v1/store`. A `404` means nothing has that ID; the client
   MUST report that and MUST NOT turn it into a `POST` (§5.2). Creating:
   `POST /v1/store`. A `409` means the ID is already in use; the client MUST
   report that and MUST NOT silently join, because a user who asked to create
   and was quietly attached to a stranger's store is the exact failure the
   choice exists to prevent. This first-time missing-collection path is distinct
   from §6.3 step 1, where durable prior success permits the client to explain
   disappearance and offer replacement.
3. **Fresh attach** always: on first attach, on re-attach after detach, and on
   `409`. Detach MUST forget the sync ID entirely, and the device ID with it
   (§3.3); the attach that follows mints a new one.
4. Upload every local record; download every remote record. Inbound rejection
   (§6.9) applies here as in steady state.
5. **Union**, then dedupe (§6.10). **Absence never deletes during a fresh
   attach**: a record present on one side and simply missing from the other MUST
   be kept, because an attach has no baseline and so cannot tell "never seen"
   from "deleted". An **explicit tombstone is not absence** — it is evidence,
   and existence disagreements resolve per §6.4 here exactly as in steady state,
   so a tombstone with the greater `existenceAt` MUST be applied and that
   application is a deletion. The two baseline-absence guards are treated
   differently here, and neither treatment is an oversight: **§6.4's MUST NOT
   fire**, because with no baseline every record would satisfy it and no
   tombstone could ever be applied, while **§6.6 step 2's fires as it always
   does** and routes the pair to `review_queue` rather than suppressing the
   deletion outright. Each section states why its own treatment is the right
   trade. Earlier drafts said "no deletion
   occurs during a fresh attach", which contradicted §6.4's "on any path" and
   would license an implementation that discards valid tombstones on every
   attach — resurrecting, on the device that attached, every record any peer had
   deleted. Where two peers advertise the same id with different content, the
   higher `updatedAt` wins. Where the two `updatedAt` values are **equal** and
   the bodies differ, §6.3's tie treatment applies here too: neither body wins,
   the local one is left in place, and the versions MUST be queued for the
   user's choice (§6.6, *Conflict choices*). **No peer carries the local hash,
   so step 6 records no baseline entry for that record** (§6.3 step 9). It is
   absent from the baseline on both sides, resolves as `changed`/`changed` on
   every later pass, and stays queued until the user chooses. What a fresh
   attach MUST NOT do is apply one body over the other silently. The two devices
   do not converge until someone chooses, so the queued choice is the whole of
   the requirement, and dropping it is the whole of the harm.

   *Amended 2026-10-02: this step required the divergence to be reported. A
   report re-raised the same tie on every pass and offered no way to settle it
   but an unrelated edit; the queue asks the question once and terminates when
   it is answered, for the reason §6.6 step 2 already routes there.*

   *Amended 2026-09-22: this step used to have step 6 baseline the tied local
   body's hash, so the record would present as `same`/`changed` afterwards. That
   contradicts §6.3 step 9, §3.1 and ADR-004, which advance an entry only where
   a peer was observed to carry this device's hash — which, in a tie, none does.
   Baselining it would record an agreement no peer confirmed. The reporting duty
   the step was reaching for is unchanged; `changed`/`changed` carries it too.*
6. Build the resulting manifest as the new baseline, advancing **only** entries
   a peer was observed to carry (§6.3 step 9). It and the epoch are persisted
   together at the end of step 7, once that pass has published this device's
   manifest. An attach that fails before then leaves neither, so the next pass
   is a fresh attach again.

   *Amended 2026-12-22: this step used to persist both here, before step 7
   uploads the manifest. The maintainer chose the client's order (documentation
   audit, question 7).*

   Quarantine and repair run **before** the union: a repaired record enters it
   with its repaired stamp, and a quarantined one is excluded from it (§6.9).

   *Amended 2026-12-22: this step used to say they run after it. The maintainer
   chose the client's order (documentation audit, question 8).*
7. **Immediately run one steady-state pass (§6.3).** Attach itself publishes
   nothing: it uploads blobs at step 4 and writes no manifest, so the
   attach-only upload MUST NOT mark `published_records`, except for the records
   it holds back (§6.9, §6.15). Until §6.3's final
   snapshot is protected before its blob negotiation and its step 8 manifest
   runs, this device is absent from §5.2's `devices` list, no peer can see any
   record it holds, and by §7.3 the blobs it just uploaded are unreferenced
   and become collectable once the grace window elapses. A device attaching to
   an empty store — the shape on first attach, and again after a user confirms
   replacement of a store that no longer exists — would otherwise seed nothing
   at all.

   This pass is a **continuation of the attach**, not a second concurrent
   operation, and §6.12's single-flight rule MUST NOT be read as forbidding it.

   **It MUST NOT re-enter attach.** If its §6.3 step 1 observes an epoch other
   than the one this attach observed, the store was re-created underneath this
   attach; the pass MUST stop without publishing and leave the fresh attach to
   the next ordinary trigger. Recursing instead is unbounded in the pathological
   case — a peer that keeps re-creating the store keeps restarting the union —
   and deferring costs only publication delay, since every record is already
   held locally and the next trigger is a §6.12 event away.

### 6.3 Steady-state sync

1. `GET /v1/store`. Epoch differs → fresh attach; stop. `404` on an ID this
   device has used successfully → stop the pass, persist or coalesce one
   replacement-needed state, and explain that the collection no longer exists
   and may have expired through inactivity or been removed. Make no manifest,
   blob or `POST` request while the decision is pending. Confirmation issues
   exactly one `POST /v1/store`, then fresh-attaches and stops; declining leaves
   sync configured but paused so a later user action can reconsider.
   Confirmation is a manual attempt and is subject to §6.12's connection gate,
   so on a metered connection with *Sync only on Wi-Fi* on it sends nothing and
   the decision stays pending; and a `409` on that `POST` means only that a
   store exists for this `id_key` (§5.3), which on this path can only be another
   holder of the same sync ID, so the client MUST adopt it and fresh-attach
   without a second `POST` rather than re-asking. Any other non-2xx fails the
   attempt and leaves the decision pending.
2. Compute the local manifest.
3. `GET /v1/manifests/{peer}` for each peer, with `If-None-Match`. A `429`
   here ends the pass as a transient failure (§6.12) before anything is
   applied. It MUST NOT be reported as an unreadable peer manifest, and on a
   fresh attach it MUST NOT fail the attach as a peer that could not be read:
   it is this device's request rate, not the peer, and it clears by waiting.
   A `5xx` other than `507` here is the server failing, not the peer. On a
   fresh attach, which cannot finish without every peer's list (§6.2), it
   ends the pass as a transient failure, so the client retries by itself
   rather than asking the user to see to their other devices. In steady state
   the pass carries on as for any unreadable peer manifest: without that
   peer's list no baselined record can be decided, so every one waits for the
   next pass, and only records new to this device arrive from the peers that
   could be read. It MUST NOT be reported as an unreadable peer manifest,
   whose remedy is the other device. The pass still applies, publishes and
   advances the baseline as far as it can (steps 4–9), and then ends as that
   transient failure rather than as completed: a completed pass would cancel
   the automatic retry (§6.12) and move the last-success time that §6.14
   item 4's expiry warning reads, so a fault that persisted would hold every
   shared edit back while the status said synced. Any other non-success answer,
   a `404` included, is still about that peer's list and is reported as
   before.

   > **Amended 2026-10-12.** A `5xx` on a peer manifest was reported as an
   > unreadable manifest in steady state and failed a fresh attach as a peer
   > that could not be read; both pointed the user at their other devices
   > for a server fault. The maintainer chose this split in the session that
   > made the change, over stopping every pass on a `5xx` (which would also
   > lose the records new to this device that the readable peers can still
   > deliver) and over leaving it as it was. In the same session the
   > maintainer chose ending the finished steady-state pass as the transient
   > failure, over keeping it completed and over raising a server-fault
   > notice instead; the first version of this rule kept it completed.
4. Per record, resolve existence first (§6.4), then compare hashes and
   `updatedAt`:

   | Local vs baseline | Remote vs baseline | Action |
   | --- | --- | --- |
   | same | same | nothing |
   | changed | same | upload |
   | same | changed | download only if `remote.updatedAt > local.updatedAt` |
   | changed | changed | conflict → higher `updatedAt` wins; equal is a tie, see below |
   | absent from baseline, present locally | absent remotely | upload |
   | absent locally | absent from baseline, present remotely | download |
   | absent from baseline, present locally | absent from baseline, present remotely | resolve as `changed`/`changed` |
   | `same` or `changed` | absent remotely | treat exactly as `same` — never a deletion |
   | absent locally | `same` or `changed` | download |
   | absent locally | absent remotely | nothing; drop the baseline entry |

   The last three rows exist because the table is otherwise **not total** for a
   record that *is* in the baseline. Rows five and six cover one-sided absence
   only when the record is absent from the baseline, which silently implies a
   distinction §4.5 says does not exist: absence from a manifest means the
   record "was never known to that device" and MUST NOT be read as a deletion,
   whether or not the baseline holds an entry. Both remaining combinations are
   ordinary rather than exotic — a peer whose manifest was deleted (§5.3)
   leaves every record it once carried baseline-present and remote-absent, and
   purging a tombstone from Recently deleted leaves one baseline-present and
   locally absent.

   Neither action is a new policy; both are forced by rules stated elsewhere,
   which is exactly the condition under which two implementers diverge. A
   remote that does not list the record supplies **no evidence**, so it cannot
   move anything: it behaves as `same`, which leaves a locally `changed` record
   uploading and an unchanged one alone. A record absent *locally* while its
   baseline entry stands was hard-deleted here, and §3.1 permits that for a
   published record only by **forfeiting** the tombstone guarantee — so the
   peer's copy returning is the specified consequence of the forfeit, not a
   resurrection bug.

   The four combinations the table still omits are **unreachable**, and are
   omitted deliberately: "absent from baseline" is a property of the single
   shared baseline entry, so it cannot hold in one column while the other
   column compares against that entry as `same` or `changed`.

   A quarantined record, and one held back as too large (§6.9), MUST be excluded
   from this table entirely.

   The absent-from-baseline on **both** sides row exists because the two rows
   before it are otherwise both
   satisfied by a record absent from the baseline and present on **both** sides,
   which would make the table say "upload" and "download" for one case and let
   two conforming implementations diverge permanently. It is not an edge case.
   §4.4 makes the settings key the record `id`, so it is a natural key rather
   than a UUID: two attached devices that each set the same shareable preference
   before the next pass reach exactly this state, and any `shareable` settings
   key can: the exact keys `settingsClassifications` marks `shareable`, and those
   under the prefixes `program_template:`, `saved_search:`, `wording_lesson:`,
   `wording_lesson_used:` and `sync_capabilities:` (§6.15).
   Records with UUID ids reach it too, because archive
   import preserves ids, so two devices importing one bundle and then editing it
   locally collide on the same id.

   Resolving it as `changed`/`changed` rather than inventing a rule keeps one
   tie-break in the document: the higher `updatedAt` wins, an equal `updatedAt`
   with differing live bodies does not resolve and MUST be queued for the
   user's choice, and §6.2 step 5 — which already specifies this situation for
   fresh attach — stays consistent with steady state instead of being the only
   place it is written down.

   Both `updatedAt` comparisons are strict, and that is deliberate. Where
   `updatedAt` is **equal** and the live bodies differ, the `changed`/`changed`
   row does **not** resolve: neither side wins, neither body is applied, and
   every distinct version MUST be queued for the user's choice (§6.6,
   *Conflict choices*). The `same`/`changed` row's strict `>` likewise leaves
   an equal-`updatedAt` difference un-downloaded rather than guessing, and MUST
   queue it on the same terms. That row carries the duty because it is where a
   tie left unresolved anywhere else — including at a fresh attach (§6.2 step
   5) — resurfaces on every subsequent pass; without it the divergence would be
   permanent *and* silent. Where the tied versions are all tombstones there is
   nothing a user could choose between, and the divergence MUST be reported
   instead. An implementation MUST NOT invent a tie-break — silently keeping
   local and silently taking remote are both non-convergent, and a device
   choosing either disagrees permanently with a peer that chose the other — and
   it MUST NOT substitute a convergent rule (an ordering of body hashes, say)
   for the user's choice: a rule that converges still discards one device's
   edit without asking, which is the outcome this row exists to prevent
   (@ibanner56's ruling, 2026-10-02).

   The choice is put to the user only when the tied versions differ in
   something the user is shown. Bodies are compared as this device would
   store them: without the body's own `id`, and with references to records
   natural-key reconciliation merged away (§6.6, `id_aliases`) read as the
   records they were merged into. A peer's copy of a merged-away record is
   evaluated under the surviving id but still names its own, and the
   reconciled survivor carries that copy's `updatedAt`, so counting either id
   as content would queue a record against itself. Versions whose
   user-visible fields (`syncUserVisibleBody` in
   `packages/compendium_core/lib/src/sync/sync_conflict_compare.dart`: the
   fields the conflict comparison shows, plus a dance's import source and
   licence, which its page shows) are equal but whose other content differs —
   provenance details, say — are settled without the user. A part this build
   keeps for a newer version is never one of the fields shown, whatever the
   kind and however deep it sits in a field shown whole (§6.7). Every synced
   field is either shown or listed in `syncUserHiddenFields` with the reason nothing
   shows it, and `sync_user_visible_fields_test.dart` fails the build for a
   synced field in neither, so a new field is never settled silently by
   omission. Such a tie is settled the same way everywhere: every device keeps
   the version whose content hash is lowest, so all of them keep the same one.
   That is the convergent rule the ruling above forbids, applied only where
   choosing is arbitrary because nothing the user could weigh differs. The
   exception is not part of that ruling: it was requested in
   [PR #1729](https://github.com/ibanner56/CallersCompendium/pull/1729), merged
   2026-10-11.
   Dances are also compared **as this device would store them** before the
   choice is put to the user: each tied copy's `figures` read as a save on
   this build stores them (`danceFiguresJsonAsStored` in
   `packages/compendium_core/lib/src/taxonomy/figure_as_stored.dart`: legacy
   and inverse-pair move IDs normalised, then a borrowed figure that a twin
   in the dance's own form maps fully rewritten as that twin, ADR-010 §4.6,
   a figure with no count counted in the bars the body's `phraseStructure`,
   `meter` and `beatsPerBar` give, as a save of the decoded dance counts
   them), and nothing else changed. If every copy then has the same user-visible
   body, the tie is settled without the user, as above: the copies differ
   only in figures a save makes the same. Of the copies, the one kept is the
   one with the lowest content hash among those already stored that way
   (whose own user-visible body is that common one), or among all of them
   when none is; a version this build keeps for a newer one still stands
   aside as above (§6.7). Every device running the build makes the same
   choice. A copy kept that still holds a borrowed figure a twin maps fully
   is rewritten by the borrowed-figure upgrade after the pass (ADR-010 §9
   step 5), one stored tick past its `updatedAt`, which every such device
   does alike, so they agree again; one that differs from the common body
   only in a legacy move ID is not rewritten until its next save, and is
   the same kept copy on every such device meanwhile. An upgraded body is a fixed point of the upgrade, so the
   rewrite does not repeat, and the settlement itself re-stamps nothing
   (I2). The case this exists for: the upgrade stamps one tick past the body
   it rewrote, so two devices whose builds have different twin tables, or a
   build before step 5 saving in the same second, hold different bodies
   under one stamp. A build whose own tables do not make the copies the same
   (an older one among them) still asks, as it does for a same-second human
   edit that differs in anything else. *Amended 2026-12-13, the maintainer's
   decision ("One tick past + auto-resolve").*
   Where several versions are offered, one that looks the same as this
   device's or as another offered version is not shown. A version offered
   from a merged-away copy is written through the apply engine, which rewrites
   its id to the survivor.

   **Whole-collection settings.** Eight settings keys hold a whole user-built
   collection behind one key: `compound_shorthands`, `custom_dialects`,
   `custom_dialects_ecd`, `custom_dialects_square`, `custom_themes`, `shorthand_mappings`, `user_figure_shorthands` and
   `walkthrough_snippets`. For these, a
   `changed`/`changed` conflict MUST be queued for the user's choice whatever
   the two `updatedAt` values, because last-writer-wins would discard one
   device's entire set rather than one edit. Both sides must have changed since
   the baseline; with no baseline (a fresh attach) both count as changed. A
   one-sided change still uploads or downloads as the table says.

   **The borrowed-figure upgrade MUST NOT settle a queued choice.** It
   (ADR-010 §4.6) stamps one tick past the body it rewrote, which would win
   the tie and drop the choice, so it MUST skip a dance with a choice queued
   under this step. An archive restore clears the
   queue (§6.11), so it MUST leave out of the upgrade that follows it the
   dances whose choice was queued when it began; the next pass that
   reads the other copy raises the tie again if it still stands. A
   same-second edit this device has not fetched is in no queue, and the
   upgrade still outranks it. The same holds for a choice whose queue was
   cleared (a restore, a file import, a fresh attach) until a pass has read
   the other copy again.
   *Decided by Isaac (maintainer), 2026-12-24 (#3163): fix the queued case,
   accept the unfetched one; 2026-12-25 (#3163): accept the cleared-queue
   one as a known limit.*

   One tick is one second (§2), so this is reachable in ordinary use: bulk
   imports, fresh attaches, and concurrent repairs (§6.9) all produce edits that
   land within the same second. Recorded as a limitation in §10.

   With N peers, evaluate against all and take the newest `updatedAt`.
5. Fetch the blob for each needed hash that this device does not already
   hold: `POST /v1/blobs/batch` (§5.2) for up to 200 at a time, in the order
   the records are needed (below), and `GET /v1/blobs/{hash}` against a server
   without that route. A hash a response did not send is asked for again in
   the next batch. The client MUST verify every blob's hash before applying,
   however it arrived, and MUST verify that the decoded envelope's `kind` and `id`
   are exactly the pair the fetched manifest entry was filed under (§4.5).
   A blob whose envelope declares a different identity MUST be skipped and
   reported, never applied under either identity. Hash verification alone does
   not establish this: the hash proves the bytes are the bytes that were
   uploaded, and says nothing about *which* record the manifest claimed they
   were. A manifest is peer-supplied, and ADR-004 (*Harder, and knowingly
   accepted*, "Sharing is not collaboration") makes two people
   sharing one sync ID an accepted configuration, so a manifest that files
   record `Y`'s blob under record `X` is reachable without positing a hostile
   peer at all — a partially-applied restore is enough. Applying it under the
   manifest's identity stores one record's body under another's id; applying it
   under the envelope's identity mutates a record the manifest never named while
   step 9 advances the baseline for the one it did.
   A `404` here — or a *missing* frame in a batch, which means the same —
   MUST be treated as an **unresolved reference**
   — skip the record and report it (§6.7) — and MUST NOT be treated as a
   deletion, since absence never deletes (§6.8) and the peer's manifest still
   asserts the record exists. The record MUST NOT advance in the baseline, so
   the next pass retries it; if this device is the record's origin, step 7 will
   find the blob missing and re-upload it — at the latest once the refresh
   interval of step 8 has passed, since until then step 7 does not ask again
   about a blob its published manifest already names. This is reachable
   without a faulty peer: a manifest can outlive its blob by §7.3.

   **A `429`, a `5xx` other than `507`, or a network failure is not about the
   record, and MUST NOT be reported as one.** After a `429` every later
   request fails the same way until the limit refills, and such a `5xx` or a
   dropped connection says the server or the link is in trouble, so the client
   MUST stop requesting blobs for the rest of the pass. This holds for a batch
   exactly as for a single request, with one addition: every blob a batch
   delivered whole before its connection dropped is kept, verified and applied
   like any other. The record whose request failed, and every record still to
   fetch, is *not fetched yet*: it is excluded from the merge, the
   baseline does not advance for it, and nothing is decided about it — exactly
   as for a `404` — but it raises no report, because nothing was skipped. A
   record whose blob this device already holds needs no request and is still
   taken. The client then merges and applies what it did fetch (step 6) and
   ends the pass as a transient failure (§6.12), carrying the server's
   `Retry-After`, without steps 7–9: every one of their requests would meet
   the same limit or fault. A fresh attach stopped this way stays unfinished
   and is resumed by the next pass. Reporting each such record as unresolved
   told the user that a large first download had skipped most of the library
   because of a version mismatch, and re-fetched it into the same limit on
   every later pass. A `404` and a hash mismatch stay reports, as above.

   So that each later pass resumes rather than restarts, the client MUST fetch
   in kind order across all peers — every other kind a record can cite
   before the record's own kind — and MUST hold back, unreported and as not fetched yet,
   every fetched record that cites a not-fetched one, directly or through
   other fetched records. Kind order alone cannot do it: a dance can link to
   another dance, and those links can form a cycle. Without both, stopping
   between a dance and a tag or dance it names turns the dance into an
   unresolved-reference report about a record that is merely not fetched yet.
   The client SHOULD also keep the blobs it has fetched for the rest of the
   session, keyed by hash, so a record held back costs no request next time. Without the second, a
   blob fetched and then not applied — the local copy won, or the choice waits
   for the user — is fetched again by every pass, and enough of them ahead of
   the rest can spend every pass's request budget on the same records. The
   reference client keeps up to 8 MB of fetched blobs in memory, never on
   disk.

   > **Amended 2026-10-11, batches.** Step 5 fetched one blob per request,
   > so a first download of 1,000 records met the per-IP request limit
   > (§5.4) every minute and took about 16 minutes over 17 passes. The batch
   > route and the order of fetching by batch were added by the change that
   > added this note, by its author rather than the maintainer.
   >
   > **Amended 2026-10-11.** Step 5 said only how a `404` is treated, and the
   > reference client treated every non-success response the same way. A
   > user's first connection met the per-IP request limit (§5.4) part-way and
   > reported 140 records as skipped. Whether `5xx` other than `507` and
   > network failures stop the pass with it was decided in the change that added this paragraph, by
   > its author rather than the maintainer: they are what §6.12 already calls
   > transient on every other request in a pass.
6. Apply in one transaction (§6.7), bringing the derived indexes up to date
   inside it for what the batch applied (§6.7, *Derived indexes*).
7. Recompute the local manifest from the post-apply state. Before any
   publication network request, a client relying on §3.1's forfeiture rule
   MUST record every address named by this final manifest, and every record held
   back from it (§6.9, §6.15), in `published_records`. Then issue `POST /v1/blobs/missing`; `PUT` only what is
   missing from that final manifest. The marker protects a concurrent hard
   delete during blob negotiation and upload, even if either request fails.

   A client MAY leave out of that `POST` any hash named by the manifest it
   last published (step 8), while that publication is *current*: it is
   recorded as landed, the store still lists this device, and the store
   confirmed every blob that manifest names less than the refresh interval
   ago (12 hours in the reference client) by this device's clock, which has
   not gone back since. Such a blob is in the store and stays there while
   this device's manifest names it (§7.3). Asking about every hash again is
   always conforming. A pass that leaves hashes out does not reset the
   interval; one that asks about every hash does.

   Upload with `PUT /v1/blobs/batch` (§5.2), up to 50 blobs and 2 MB of blob
   bytes at a time, and with `PUT /v1/blobs/{hash}` against a server without
   the route. A blob over the blob cap is never sent (§6.9). A blob a batch refuses is that
   refusal of its single `PUT`, and stops the upload as it would; every blob
   the batch stored counts as stored, before the refusal or after it. A `429`,
   a `5xx` other than `501` and `507`, or a network failure answering the whole
   batch stops the upload as it would on a single `PUT`.

   > **Amended 2026-10-12, batches.** Step 7 uploaded one blob per request, so
   > a device publishing 1,000 records of its own met the per-IP request limit
   > (§5.4): over about 16 minutes at the 60 a minute then in force, and over
   > four passes and about 4 minutes at 5 a second, measured. The batch upload was added by the change that added
   > this note, by its author rather than the maintainer.
8. `PUT /v1/manifests/{self}`, unless the last publication is current (step
   7), the final manifest, encoded with its `writtenAt` fixed, is
   byte-identical to the one it recorded, and the pass took every record its
   peers' manifests list. A pass that left any peer's record unresolved,
   refused it (§6.9) or held it back as quarantined publishes regardless, so
   that a device refusing a record keeps publishing as §6.9's judgement of it
   requires. A peer manifest that could not be read, for any reason including
   a `5xx` (step 3), lists records the pass did not take, so it counts the same
   whether or not this device has a baseline. A client that skips the `PUT` skips
   step 7's network requests with it, and still stores the baseline (step 9).
   The record of what was published MUST be cleared before every `PUT` and
   written only after one succeeds: a `PUT` whose answer was lost may still
   have replaced the manifest. A device the store no longer lists has lost its
   manifest (§5.3), so its publication is never current.

   > **Amended 2026-10-13.** Every pass re-checked every blob of the library
   > and rewrote the manifest, and the new `writtenAt` alone gave it a new
   > `ETag`, so each peer downloaded it in full on its next pass even when
   > nothing had changed. The maintainer asked for unchanged passes to send
   > neither, and for the record to persist across restarts. The 12-hour
   > interval, which bounds how long a blob lost to the stall case of §7.3
   > goes unrepaired and how stale a busy device's `writtenAt` can get (§6.9),
   > was chosen by the change that added this note, by its author rather than
   > the maintainer.

   The marker was written in step 7 before blob
   work, and the client MUST retain that protection before issuing this
   request. A crash between the marker and the request then over-marks rather
   than under-marks, and those costs are not equivalent: an under-mark forfeits
   the guarantee, while an over-mark makes a later hard delete of that record
   fall back to a tombstone. The over-mark is not free — a tombstone left
   behind by an undone import is exactly what §3.1's `hardDelete` exemption
   exists to avoid — but it is recoverable and visible, where the under-mark
   is neither. Attach reaches publication only by *running this pass*
   (§6.2 step 7); its attach-only blobs create no exposure window because no
   manifest can reference them before this continuation.
9. Store the new baseline. A record's entry advances **only** where a peer's
   manifest was observed to carry this device's current content hash.

### 6.4 Existence

When two copies disagree about whether a record exists, **the greater
`existenceAt` wins**, and its `deletedAt` says which state that is. Equal values
resolve to the tombstone. `updatedAt` MUST NOT participate in this decision, on
any path.

**A record this device created and no peer has seen MUST NOT be resolved out of
existence silently, on any path that reaches this rule.** Where the comparison
above would resolve a local row to non-existence and that row is **absent from
this device's baseline** — created here, never observed on any peer manifest —
the resolution MUST be reported rather than applied. Report and leave the local
row in place; do not invent a tie-break. §6.6 step 2 states the same obligation for the
natural-key collision path, which reaches non-existence without consulting this
comparison at all; both paths need it, and neither subsumes the other. The
obligation is shared but the **outcome is not**: §6.6 step 2 routes its pair to
`review_queue`, because a natural-key collision names a specific counterpart
the user can rule on. This path frequently has none — a settings key resolved
against its own tombstone offers nothing to choose between — so it reports.

This does not disturb the equal-`existenceAt` rule above, which resolves to the
tombstone silently by design. That case is a genuine tie between two
transitions each stamped against a real prior value; the guard addresses an
*unequal* comparison against a creation stamp that was never floored, so the
ordering it overturns carries no causal meaning to respect. §6.6 step 2 states
the same carve-out for its copy of the guard.

**The guard does not apply during a fresh attach (§6.2 step 5), and that is a
deliberate exclusion rather than an oversight.** Its discriminator is the
baseline, and an attach has no baseline — so every record would satisfy the
condition, the guard would degenerate into "never apply a tombstone", and that
is precisely the resurrection defect §6.2 step 5 was rewritten to remove. The
trade is stated rather than hidden: at fresh attach a valid tombstone is applied
even though the losing local row may be an unconfirmed local creation, because
the failure it avoids is unbounded — every record any peer ever deleted, coming
back on every attach — while the one it accepts is bounded to rows whose
creation stamp lost to a tombstone inside §6.9's window. Fresh attach's own
protection is different in kind and is stated where it belongs: absence never
deletes, and only an explicit tombstone is evidence.

The guard is needed because **creation is the one existence *write* exempt from
the causal floor**: §6.4's stamping table seeds `existenceAt` from the plain
clock, there being no prior value to supersede. Every existence *decision* that
consumes such a stamp therefore needs the guard, whatever kind it is deciding
about and whichever section routes it. Settings make this concrete and are the
easiest case to hit rather than an exotic one: a settings record's id *is* its
natural key (§4.4), so §6.6 routes settings here explicitly, and no UUID
collision is required to reach the loss. A device whose clock is behind sets a
shareable key for the first time, stamps it below a tombstone a
correctly-clocked peer wrote earlier in real time, and — both stamps sitting
inside §6.9's window, so nothing is quarantined — the just-set preference
reverts with nothing reported.

An implementation MUST NOT assume `existenceAt == deletedAt` on a tombstone.
The two are related only in that a tombstone carries both: a deletion stamps
`existenceAt` causally, so it lands ahead of `deletedAt` whenever the record
transitioned within the preceding tick, while migration-backfilled tombstones
copy `deletedAt` verbatim and are exactly equal. Both shapes are valid and a
receiver MUST treat `deletedAt` only as the state indicator this paragraph
describes, never as a second comparand.

**With three or more peers, existence and content are decided separately.** The
greater `existenceAt` decides *whether* the record lives; §6.3 then decides
*which body* it carries, by the greatest `updatedAt` among the copies that agree
with the winning state. The two maxima need not come from the same peer, and an
implementation MUST NOT persist the existence winner's body on the strength of
its having won existence. Doing so silently discards a newer edit whenever the
peer that most recently revived a record is not the peer that most recently
edited it, which with N peers is the ordinary case rather than the exotic one.

**Equal `existenceAt` is resolved silently.** An equal `updatedAt` between
differing live bodies is queued for the user's choice, unless they differ in
nothing the user is shown (§6.3); existence is not, because a tie here has to
resolve somewhere and deletions are sticky. The exposure is narrowed by the
causal stamp — a device reviving a record it received as a tombstone stamps
above that tombstone by construction, so it cannot tie with it — leaving only
genuinely concurrent transitions on two devices that have not yet seen each
other's, within one tick of each other.

**Between tombstones, a tie takes the permanent-deletion mark.** When a
tombstone tied at the greatest `existenceAt` carries
`deletedAt` = the unix epoch (§3.2, *a permanently deleted record stays
published*), the existence winner, and so the `deletedAt` every device keeps, is
that copy. Both copies record the same deletion; the marked one has only gone
further, and taking the other's `deletedAt` would list the record in Recently
deleted again. The rule chooses among deleted copies only, so it never decides
between a tombstone and a revival. *Amended 2026-10-30 (LIFE-2 follow-up); the
implementer's choice, so that the retention purge need not stamp
`existenceAt`.*

**"By construction" holds only where the tombstone was applied to the row.** A
tombstone held pending under §6.8 is deliberately *not* written to the row, so
the row's `existenceAt` is still its pre-deletion value and the causal floor
carries no knowledge of the tombstone at all. Cancelling such a hold MUST
therefore floor explicitly against the held tombstone's own `existenceAt`,
taking `max(localNow, currentExistenceAt + 1 tick, heldExistenceAt + 1 tick)`.
Flooring against the row alone yields the bare clock, and a device whose clock
is behind the deleting peer's — or one that deletes, syncs and edits inside a
single tick — would stamp at or below the tombstone it is cancelling, which
this section then resolves in the tombstone's favour. The floor MUST be read
from the retained tombstone blob, never from `pending_deletions.tombstoned_at`,
for the reason given below: `deletedAt` is a state indicator, never a second
comparand.

This rule MUST be applied on every path that can decide existence:

| Path | Requirement |
| --- | --- |
| Steady-state merge | Decided before the merge table |
| Fresh attach | Same, with no baseline |
| Collision reconciliation | A row in its decision table (§6.6) |
| Fresh-attach dance dedupe | Tombstones excluded from candidacy |
| Record creation | Seeds the field |
| Migration backfill | Per §3.1 |
| Inbound validation | Per §6.9 |
| Quarantine repair | Per §6.9 |

**Stamping.** Every live↔deleted transition driven by a **local decision** MUST
stamp

```
existenceAt = max(localNow, currentExistenceAt + 1 tick)
```

**Writers.** Creation (plain clock), every user-initiated deletion including a
deferred one, and every revival. Every other sync-apply path MUST leave it
alone; applying a peer's blob copies that peer's value.

Quarantine repair also writes `existenceAt`, but MUST NOT use the formula above:
it reads no clock at all and derives the value from a peer (§6.9). A repairing
device's clock is by definition untrusted, so `localNow` is not an input it may
use.

Because dances have no `UNIQUE` natural key, existence does not propagate across
UUIDs for them, unlike the `UNIQUE`-key kinds.

### 6.5 Invariants

Two invariants are normative and any new write path MUST be checked against
both:

> **I1.** Any operation that changes a record's serialised content MUST also
> advance its `updatedAt`.

> **I2.** No write may advance `updatedAt` while leaving both `body` and the
> record's existence state unchanged — except a conflict choice, or a
> reconsideration of one, that keeps a version whose body this device already
> holds (§6.6, *Conflict choices*).

I1 protects the merge discriminator; a record's serialised form includes fields
hydrated from other tables, so a write that never touches the record's own row
can still change what it publishes. I2 protects the repair classifier in §6.9,
which compares body hashes: a metadata-only re-stamp would be invisible to it.

I2's one exception is the user keeping a version this device already holds —
their own in a conflict choice, or, when reconsidering a choice, the version
the first choice already wrote. The body is unchanged by definition, and the re-stamp is the only thing that
lets it reach the other devices as a newer edit. It does not weaken what I2
protects: the stamp is computed from the versions on offer and the local clock,
and a decision that would land outside the clock window is refused rather than
written (§6.6), so the re-stamp can never be the poisoned value §6.9 repairs.

A dance's body carries a custom-field value only while that field's definition is
live and shareable, so the definition's wire eligibility is such a join-hydrated
input to every dance holding a value for it. Changing it — flipping `shareable`,
deleting the definition, or restoring it — MUST advance `updated_at` on every
such dance, live or tombstoned, in the same transaction, and MUST NOT when
eligibility is unchanged (a private definition's delete or restore alters no
body, so I2 forbids the stamp). The stamp is at least one stored tick past the dance's current `updated_at`, so
it never ties or moves backward. Inbound definition writes are exempt (§6.7).
Without the stamp two devices hold one `updatedAt` over two bodies and §6.3
raises the same conflict on every pass.

**Inbound envelope timestamp normalisation is a separate, narrower exception.**
For `dance` and `program`, a receiver MAY change only the body's redundant
`updatedAt` and `deletedAt` projections without advancing the envelope's
`updatedAt` when it replaces them with the trusted envelope values. It MUST
preserve `createdAt` and every other body field, apply the rule before every
decode and before reconciliation, and compute any republished wire hash from
the complete projected blob. This exception is deliberately limited to
metadata whose authoritative copy is already in the envelope. An arbitrary
normalization change MUST instead be rejected and reported as
`nonCanonicalWireBody`; the report skips only that record and does not gate the
rest of the batch.

**Apart from that inbound metadata rule, I1 has exactly one content-derived
exception, and it is stated as a property rather than as a name.** An operation
MAY change serialised content without advancing `updatedAt` if and only if it
satisfies **both** of the following.

1. **Content-derived.** Its output is a pure, idempotent function of the
   database's existing content. It MUST NOT consult the clock, the device
   identity, a random source, peer state, or any input outside the database.
2. **Divergence-surfacing.** It MUST be row-local, *or* every way in which its
   output can depend on rows other than the one being written MUST be
   enumerated in this specification, and each such dependency MUST produce
   divergence that is **surfaced** under §6.3 — queued for the user's choice or,
   between tombstones, reported — and never silently resolved. *As shipped
   (2026-12-22), a difference in nothing the user is shown is settled by rule
   under §6.3, without a report.*

Condition 1 alone was the original formulation and it was **wrong**, because it
was written as "consults no state outside the row" — which §4.1's own collision
rule then violated by design, since whether a row is normalised depends on
whether a sibling row normalises to the same `UNIQUE` value. The rule was not
the mistake; the property was too strong to describe it, and a specification
whose justifying sentence is false for the one path it authorises is worse than
one that never stated a justification.

The two conditions together are what actually make the exception safe. I1 exists
so that peers can **order** content that diverged. Condition 1 ensures the
operation invents no ordering of its own. Condition 2 concedes that a
content-derived operation may still produce different results on two devices
holding different libraries, and requires that when it does, the difference
**surfaces** rather than resolving silently — which is the same protection a
stamp would have provided, obtained without inventing an order over rows nobody
edited.

§4.1's normalisation passes — the one-time pass **and its retry** — are the only
operations in this specification that qualify. Both are covered by the same
proof: they share one cross-row dependency, the `UNIQUE` collision skip
enumerated there, and either one's divergence surfaces as an equal-`updatedAt`
`changed`/`changed` tie under §6.3. Retry is named explicitly because §4.1
attaches the rewrite obligation to *any* pass that writes, retry included, and
because retry is the pass that runs indefinitely rather than once — so an
exception naming only the one-time pass would leave the recurring writer both
unexempted and unstoppable.

A conforming implementation MUST NOT satisfy this by maintaining a list of
exempt operations; a list would relocate the omission it exists to catch, which
is the same argument §3.1's join ratchet rests on. The exemption MUST be proved
per operation, and the proof MUST cover both conditions:

- For condition 1, two independent runs over the **same** database produce
  identical output and leave `updated_at`, `existence_at` and `deleted_at`
  unchanged.
- For condition 2, the operation is run over **two different databases that
  contain the same row** — one where the enumerated cross-row dependency is
  triggered and one where it is not — and either the row's output is identical
  in both, or the resulting difference is shown to surface as a §6.3 tie.

The second half is not optional padding. A same-input-twice test is satisfied by
any deterministic operation, including one that reads every other row in the
table, so on its own it detects nondeterminism and nothing else. The failure
this exception must actually guard against is a *deterministic* cross-row read
whose result differs between two devices — which is precisely what the
single-database test cannot see.

### 6.6 Collision reconciliation

`choreographers.name`, `tags.name`, `custom_field_defs.key` and
`difficulty_levels.label` are `UNIQUE`.
Applying a record of those kinds:

1. **UUID known locally** → update, last-writer-wins on `updatedAt`. If the
   update would move the natural key onto a name another local row holds, it
   MUST NOT merge silently — route to the review queue.
2. **UUID unknown, natural key matches** → reconcile silently.
3. **Neither** → insert.

Difficulty levels use fixed IDs for the three shipped entries. A shipped ID is
the canonical identity when present, even if its label was renamed locally;
unknown custom IDs with the same normalized label reconcile to the existing
entry, and all affected dance references follow the surviving ID.

Settings are **not** in this list, and their absence is a decision rather than
an omission. A settings record's id *is* its natural key (§4.4), so two devices
setting the same key never hold two ids to reconcile — they hold one id with two
bodies, which is a content conflict and resolves in §6.3's table, not here. An
implementer scanning this section for "which kinds need collision handling"
would otherwise conclude settings need none and find no rule anywhere.

Step 2's decisions:

| Decision | Rule |
| --- | --- |
| Which UUID survives | Lexicographically smaller — never `updatedAt` |
| Whether the survivor exists | Greater `existenceAt` — never `updatedAt` |
| Which field values survive | Last-writer-wins on `updatedAt` |
| Which `deviceLocal` values survive | Coalesce onto the survivor |

Every "which record survives" decision in this specification — including the
fresh-attach dance merge — MUST use the lexicographically-smaller-UUID rule. A
rule that decides on "local" versus "incoming" does not converge.

`deviceLocal` coalescing applies to step 2 only. Step 1 involves two
pre-existing local rows and MUST NOT coalesce.

**A step-1 row's identity layout is the reverse of a tombstone row's, and the
reversal is load-bearing.** The candidate is an update to a record this device
already holds, so the queued row carries that record's id as `record_id` — the
candidate blob's own id — and the *other* local row, the one currently holding
the natural key, as `counterpart_id`. A tombstone row carries the live local
row as `record_id` and the peer's tombstoned id as `counterpart_id`. An
implementation that shares one identity precondition across both reasons
rejects every step-1 row without saying so.

**Step-1 rows MUST be resolvable**, by the generic keep-both-or-merge decision
and by nothing kind-specific:

- **Keep both** renames the row holding the name — `counterpart_id` — to a name
  the user supplies, which MUST be rejected if any row already holds it
  (including a tombstoned one, since the indexes are not filtered on
  `deleted_at`), and then applies the candidate to `record_id` unchanged.
- **Merge** adopts onto the lexicographically smaller of the two ids, except
  that a canonical shipped difficulty ID outranks it where one applies, and
  MUST NOT coalesce: the losing row's `deviceLocal` values are not carried
  across. A client MUST tell the user before a merge that discards values held
  nowhere else, which today means a choreographer's contact block.
- Both actions MUST first re-validate the persisted candidate hash and the
  `local_hash` rule below, and MUST refuse if the counterpart no longer holds
  the colliding natural key — a user who renamed one side by hand has already
  answered the question.

Leaving these rows unresolvable is not a neutral omission. The peer's update is
skipped on every pass while the row stands, so the record stops converging
until the user happens to rename one side with nothing telling them to.

**A record this device created and no peer has seen MUST NOT be reconciled out
of existence silently.** Where step 2 resolves the survivor to non-existence
and the losing local row is **absent from this device's baseline** — created
here, never observed on any peer manifest — the resolution MUST NOT be applied.
The local row stays live and the pair MUST route to `review_queue`, carrying
the live local row as `record_id`, the peer's tombstoned id as
`counterpart_id`, and the tombstone as the candidate blob and hash. Do not
invent a tie-break.

**Queueing rather than reporting is what makes that outcome terminate, and the
reason is the `UNIQUE` index.** None of the four natural keys is filtered on
`deleted_at`, so a tombstone continues to occupy its name (§4.1). Leaving the
live local row in place therefore does not merely decline to extend the peer's
deletion — it leaves the peer's tombstone with nowhere to be stored, because
the name it needs is held. §6.3 step 9 never advances the baseline for a record
this device did not store, so a report alone would re-raise the identical pair
on every pass for the life of the install, over a choice no report offers. A
queue entry is where a pending *choice* belongs (§2), and a queued pair MUST
NOT be re-resolved while pending (§6.10) — which is precisely the property a
report lacks.

The choice is genuine and only the user holds it: whether the name they created
here is the record they deleted on the other device. **Merge** applies the
resolution this guard suppressed — the tombstone wins the existence comparison
and the local row goes. **Keep both** MUST rename the live local row *before*
the tombstone is applied, freeing the natural key so both can be stored; a
rename that would collide again re-queues under step 1's rule rather than
renaming a second time. Either resolution converges, and the entry clears with
it. `review_queue` clears with the baseline (§3.2), so an epoch reset discards
a pair still pending — and then re-queues it, because the fresh attach that
follows re-runs this guard against an empty baseline. The entry is therefore
recoverable state rather than the only record of the conflict.

**At a fresh attach this fires for every such pair, and that is why this copy
of the guard needs no attach exclusion.** §6.4's copy takes one because its
discriminator degenerates with an empty baseline into "never apply a tombstone"
and it has no third outcome to fall back on. This copy does have one: with the
queue as the destination, firing universally at attach costs a queue entry per
natural-key collision instead of a suppressed deletion, and the user's library
is not reshaped by a peer's deletions on the single pass where every local row
looks locally created. §6.2 step 5 records the resulting split between the two
guards.

This is not the only existence decision that needs it. Creation is the one
existence *write* exempt from the causal floor — §6.4's stamping table seeds
`existenceAt` from the plain clock, there being no prior value to supersede — so
every decision that consumes such a stamp needs the guard, including the
`existenceAt` comparison in §6.4 that this section routes settings to. §6.4
states the same obligation for that path. A
device whose clock is behind therefore stamps a record it creates *now* below a
tombstone a correctly-clocked peer stamped **earlier** in real time, for a
different UUID on the same natural key. Nothing else catches it. Both values
sit inside the acceptable window, so §6.9 quarantines neither; a moderate
behind-skew never trips clock-suspect, which requires every observed peer value
to fall outside the window; and repair revisits only records already flagged,
so no repair path reaches it. Without this rule the record the user created
moments ago disappears from their own device, with nothing reported.

**A persisted review also carries the local version that made the choice
safe.** For every actionable baseline-absence tombstone row **and every
actionable step-1 rename-collision row**, `local_hash` MUST be the complete
`wireHash` of `record_id` when the row is queued. Before any alias, rename, merge, tombstone, or candidate write, the
resolver MUST reconstruct that local record inside the transaction and require
that its current wire hash equals the non-NULL `local_hash`. A NULL legacy
value or a mismatch MUST fail with the stale-candidate outcome and MUST retain
the queue row without writing. This check is in addition to the persisted
candidate blob/hash, natural-key, and `existence_at` checks. A row left stale
this way is recovered by the next pass, which re-observes the pair and refreshes
the row to the current hashes (below); it does not need an epoch reset, and MUST
NOT be repaired by relaxing the check.

**A queued row is refreshed when the pair moves, and left alone when it does
not.** Re-observing a pair whose `reason`, `candidate_blob`, `candidate_hash`
and `local_hash` all match the queued row MUST be a no-op — in particular it
MUST NOT rewrite `queued_at`, so a row's age stays the age of the observation
that raised it. Where any of those four has moved, the row MUST be replaced
atomically with the current values and a fresh `queued_at`. A decision taken
against the row as it was before a replacement MUST fail with the
stale-candidate outcome, because the resolver compares the whole row and not the
queue key alone.

Refresh updates the inputs of a pending *choice*; it never decides it. §6.10's
"a queued pair MUST NOT be re-resolved while pending" is unaffected, and so is
step 2's argument above, which rests on that rule and not on the row's fields
being frozen.

> **Amended 2026-11-05.** A step-1 row whose collision has ended is dropped.
> Refresh replaces only a row that a pass observes again, and a collision
> that has ended is observed by nothing: the user renamed the name-holder by
> hand and the update then landed, or the peer renamed the record again onto
> a free name. Both actions then refuse the row with the stale-candidate
> outcome for ever, so the review screen kept asking about a pair that no
> longer collides (follow-up N2-T1). After each pass applies, the client MUST
> drop every step-1 row that local state alone shows has ended: `record_id`
> or `counterpart_id` resolves through an alias; `record_id` is missing; its
> wire hash differs from `local_hash`, or `local_hash` is NULL; or the
> counterpart is missing or no longer holds the candidate's natural key. A
> pass that still sees the collision has re-queued the row with the current
> hashes before this runs, so nothing still being asked is dropped. Neither
> side being a tombstone ends the collision: a tombstoned `record_id` still
> meets the peer's live copy every pass, and Keep both still resolves a
> tombstoned counterpart. An undecodable row is left for the resolver to
> report. The client MUST NOT drop a row merely because the pass did not
> observe it: a peer the pass could not read is not evidence that the
> collision ended. Both rules are the implementing session's choices, not the
> maintainer's.

Fresh-attach dance ambiguity rows follow the same rule and the same
local-version check. Explicit dance reconciliation may additionally delete
affected ambiguity rows and reinsert derived pairs; each reinsert records the
current left/`record_id` wire hash as `local_hash` and the right/`counterpart_id`
wire hash as `candidate_hash`.

*Amended 2026-09-22 (maintainer ruling): this paragraph required
`insertOrIgnore` immutability, and the implementation refreshes deliberately.
Under immutability the `local_hash` check above would make any row edited after
queuing permanently unresolvable — the check would fail forever and nothing
would ever update the hash — so an ordinary edit to a queued record would strand
a review until an epoch reset. Immutability was reaching for "a pending choice
must not be decided behind the user's back"; that property is stated directly
above instead, where it does not also freeze the row's inputs.*

This does not disturb the equal-`existenceAt` rule below, which resolves
silently by design. That case is a genuine tie between two transitions each
stamped against a real prior value; this one is an *unequal* comparison against
a value that was never floored, so the ordering carries no causal meaning to
respect.

**Custom-field defs** reconcile only when `type` matches. On mismatch both
survive: the smaller UUID keeps the bare key, the other is renamed.

The renamed key MUST be `<key>_<suffix>`, where `<suffix>` is the first
**eight** lowercase hexadecimal digits of the **losing** UUID with hyphens
removed — losing UUID `7f3a9c2b-…` against key `skill_level` yields
`skill_level_7f3a9c2b`. The suffix MUST derive from the losing UUID and MUST NOT
be a counter. Because the suffix is a pure function of the losing UUID, every
device derives this key without coordinating, and a third device carrying a
third type yields a third distinct key rather than contending for the same one.

This derivation is normative because `custom_field_defs.key` is `shareable` wire
content that participates in the record's content hash: two implementations that
chose different digit counts or separators would produce different keys for the
identical collision on each device, forking the data permanently while each
device remained individually correct.

If the derived key is already taken, the suffix MUST become the losing UUID's
**full 32 hexadecimal digits**, hyphens removed — in a single step, never by
progressive lengthening, so that every device reaches the same second candidate.
Distinct losing UUIDs cannot collide at full length. If the full-length key is
*also* taken — reachable only if a user authored that exact key — the record
MUST route to the review queue rather than renaming again, so the rule always
terminates.

**Shareability is the other custom-field collision, and it resolves the other
way round.** Where an inbound `shareable` definition's `key` matches a local
definition with a **different** UUID that is `shareable: false`, the *private
local* definition MUST be the one renamed, under the same suffix derivation as
above but keyed on its own UUID; the inbound definition is applied unchanged,
keeping its bare key and its own `updatedAt`. If neither suffixed form is free,
the record routes to the review queue as above.

This is not an exception to the symmetric-survivor rule at the head of this
section, and it must not be read as one. A private definition is projected to
an empty body and never reaches the wire, so no peer can observe this collision
at all: every device that *can* see it sees the identical pair and renames the
identical row, which is the convergence the rule exists to produce. Choosing by
smaller UUID here would instead rename a *shared* field on every peer whenever
the shareable UUID happened to be the larger one — on account of a row only one
device holds — which is the divergence the rule exists to prevent. Renaming the
inbound definition, the third option, is device-relative and forbidden outright.

The coordination-free property above covers the primary derivation only. Whether
a key is "already taken" is decided against **local** state, and reconciliation
is re-evaluated per device, per pass, against whatever peer manifests that
device has observed, so two devices with different observed peer sets MAY mint
different keys — one the eight-digit form, the other the full-length one — for
the same losing UUID. That is not a fork. Both rows carry the same UUID, so the
first pass in which those two devices see each other resolves them under step 1
above (UUID known locally, last-writer-wins on `updatedAt`), with that step's
review queue catching a residual name collision.

**The remap.** Reconciliation produces `losing → surviving`, applied to local
references **and** to every inbound record in the same batch, and persisted in
`id_aliases`. Lookups MUST chase the chain to a fixed point; superseded entries
are rewritten in place. An alias is retired once no current peer manifest lists
the losing id.

`published_records` is a local reference to a record id, so it is remapped like
any other — and because it is a set, the remap is a **union**: a marker on
either id marks the survivor, and a marker is never dropped. Dropping the losing
id's marker would reopen §3.1's forfeiture hole by a different route. A
pre-existing published record can lose reconciliation to a just-imported one,
after which the import's undo hard-deletes the survivor; peers still holding the
losing id re-advertise it, the alias maps it onto the survivor, and the record
returns against a device that kept no tombstone.

Rewriting a reference changes a dance's serialised content without touching its
row, so it MUST bump that record's `updated_at` and re-upload it (I1).

A saved search (§6.15, `savedSearches.v1`) names tags, authors, levels and
custom fields by id, so it is a local reference too. Every live saved search
this build can read that names the losing id is rewritten to name the
survivor, as a user's merge rewrites it, and so is an inbound saved search
that names a losing id `id_aliases` holds, whichever merge recorded it. Each
rewrite is an edit of that search's own settings value, stamped one tick past
its own `updated_at` or now, whichever is later, and uploaded. It meets a
peer's concurrent edit of the same search by the usual per-key stamp rule
(§6.3), as the bump of a dance does: a user's rename made offline before the
peer's rewrite loses to it. Two devices that each rewrite one search for the
same merges write the same value, so whichever stamp wins, there is nothing for
the user to choose between; two that merged different records out of one
search and stamped it in the same second can still be queued for a choice.
Each merge is a rewrite of its own, so a pass that merges several records one
search names stamps it once for each. A saved search this build cannot read is
left as it is, and only the alias reads it.

> **Amended 2026-11-27.** Until this amendment reconciliation rewrote no saved
> search. One on a losing id was read as the survivor only through the alias,
> and once the alias was retired it reported as deleted a record nobody had
> deleted (pre-release audit finding D3-05). The maintainer chose to fix that
> in sync for this release (the audit's decision sheet, question 28, answer b,
> 2026-11-27). The stamp rule and the remap of inbound saved
> searches are the implementing branch's own choices, not maintainer
> decisions: it rejected keeping the search's stamp, which ties with a peer's
> unrewritten copy and queues a choice that differs only in an id, and
> leaving inbound searches to the sending device's own rewrite, which leaves
> them naming the loser on this device until that rewrite arrives.

Reconciliation runs inside the apply transaction, before any record that
references the reconciled row, and is re-evaluated against every current peer
manifest each pass.

`venues` and `published_sources` have no `UNIQUE` key and insert without
reconciliation.

#### User merges (amended 2026-10-30)

> **Amended 2026-10-30.** That this section is amended for a user's merge is
> the maintainer's decision (N2-1 = (a), 2026-10-30, recorded in
> `docs/dev/audits/2026-10-behavior/maintainer-decisions-2026-10-30.md`):
> "Merges record an alias, so a
> device that tagged dances offline lands on the merged entry; T1 must still
> choose the fix for one open risk." The rules below are what the implementing
> branch built (`docs/design/tags-and-people.md`, T1). Rules 4 to 7 are that
> branch's own choices, found by its two-device tests, and are not maintainer
> decisions; each names the alternative it rejected.
>
> Three things now write `id_aliases`: reconciliation, the fresh-attach dance
> merge (§6.10), and a user's merge of two or more tags, authors or sources
> (`ReferenceEditRepository.merge`). A user merge adds no record kind and no
> key, so §6.15's gate does not apply. Its peers learn of it from ordinary
> records, among them each saved search (§6.15, `savedSearches.v1`) the merge
> rewrote from a loser's id to the survivor's, which is an ordinary settings
> edit of that search's own key (#2325), so it wins or loses against a peer's
> concurrent edit of the same search by the usual per-key stamp rule.
>
> 1. **The surviving id is the lexicographically smaller UUID** of all the
>    entries merged, whichever one the user merged *into*. That entry's fields
>    are written under the surviving id. Opposite merges on two devices then
>    keep the same id, and differ only in the survivor's fields, which
>    last-writer-wins settles.
> 2. **Each loser gives up its name, then is tombstoned, not erased.** The
>    name becomes `<name>_<first 8 hex digits of its UUID>`, or all 32 if that
>    is taken, by a write that changes only the name and `updatedAt`. It
>    cancels no pending deletion and is not a revival (§6.4, §6.8). The
>    tombstone that follows is stamped past the loser's `updated_at` as well
>    as its `existence_at`, so the two bodies never share a stamp (I1).
>    Erasing the loser would leave peers holding it live, and the next pass
>    would download it back (§3.1).
> 3. **The merge records `loser → survivor` through the remap above**, which
>    collapses chains, moves retained sync fields and unions publication
>    markers. The loser's join rows move to the survivor, trashed dances'
>    included, and every affected dance is bumped (I1).
> 4. **A loser's tombstone keeps its own id.** Where this device still holds a
>    row for an alias's losing id, a tombstone at that id is published,
>    merged and applied under it, and is never resolved through `id_aliases`.
>    A peer manifest's entry at that id is judged under it too (§6.9), or the
>    peer would never be seen to carry the tombstone.
>    Live copies at that id, and references to it, still resolve.
>    Reconciliation never leaves such a row (it erases or migrates its loser),
>    so this changes nothing for it.
>
>    Without this rule the merge never reached a peer. The merging device
>    resolved its own tombstone onto the survivor and left it out of its
>    manifest, so its peers kept the loser live, and the survivor's rename
>    collided with it on every pass. A peer's own tombstone of the loser,
>    resolved the same way, would also have tombstoned the survivor.
> 5. **A peer's edit of the loser, made before it saw the merge, does not
>    survive.** The loser's tombstone wins it, as any deletion wins an earlier
>    edit (§6.4). Only the peer's citations of the loser move, through the
>    alias. Rejected: landing the edit on the survivor, as the design note
>    sketched. The merging device would have to prefer the loser's copy over
>    the survivor's own at the survivor's address, overriding fields the user
>    just chose in the merge.
> 6. **Step 1 waits, without queueing, while the row holding the name is
>    leaving it.** That is the case when the holder's own tombstone or edit is
>    in the same batch under another name, or this device holds the holder's
>    deletion pending (§6.8) and that tombstone gave up this very name. Gave
>    up means it is named `<holder's name>_<hex of its own UUID>`, as rules 2
>    and 7 and a user rename name it. Either way, no other row may hold the
>    holder's next name. The colliding update is then neither applied nor
>    queued. It is planned again next pass, and applies once the holder has
>    gone. Tags and choreographers only.
>
>    Such a hold lasts as long as this device's own citations of the loser,
>    which round-trip through the merging device's alias. Any other held
>    deletion can last as long as a dance only this device holds keeps citing
>    it, so its collision is queued as before.
>
>    This is the fix for the open risk N2-1 names. A peer holding the loser's
>    deletion keeps the row live under its old name, so the survivor's rename
>    collided with it, was queued as "renamed onto a name this device already
>    uses", and stayed queued after the collision ended. The same held for a
>    merge's Undo, and for a rename that frees a tombstone's name on a peer
>    holding that tombstone's deletion. Rejected:
>
>    - applying the held row's name from its tombstone while keeping it live.
>      Every dance still citing the held row would show the suffixed name until
>      the deletion lands, and §6.8 would gain a write to a held row.
>    - ordering natural-key tombstones before renames. A held row keeps its
>      name whatever the order, and reconciliation checks collisions before
>      any record of the batch is written.
>
>    Where the holder's next name is taken too, as when two rows swap names,
>    nothing guarantees it ever moves, and the pair is queued as before.
> 7. **At step 1, a tombstone gives up a tag's or choreographer's name.**
>    Where either side of the collision is a tombstone, the tombstone is
>    renamed as rule 2 renames a loser. A local one is renamed in place. An
>    inbound one is applied renamed, stamped past its own `updatedAt`. Where
>    both are tombstones, the larger UUID yields. The derived name depends only
>    on the tombstone's own UUID, so every device derives the same one.
>
>    This settles a peer that deleted the loser on its own before hearing of
>    the merge. That tombstone still holds the old name, and is newer than the
>    merge's, so it wins the existence comparison everywhere. Queued, the pair
>    would ask the user, on every device, about an entry nobody can see.
>    Rejected: queueing, as before. Custom fields and difficulty levels are
>    unchanged, because their keys follow rules of their own above.
> 8. **Undo** writes the survivor's old fields first, then revives each loser
>    under its old name. Each revival is stamped past the tombstone's
>    `existence_at` (§6.4) and its `updated_at` (I1). Undo puts each loser's
>    join rows back, and the alias rows the remap added or rewrote, except an
>    alias row a pass has changed since. It is refused, writing nothing, if a
>    live record that was not there at the merge now holds an old name. The survivor's
>    publication marker stays: a marker is never dropped, and a pass in
>    between may have published the survivor in its own right.
>
> **Limits.** The branch's tests found these, and did not close them:
>
> - **Three-way merges do not converge.** Suppose A merges L into S while B
>   merges L into T, with S < L < T. A keeps S and tombstones L. B keeps L,
>   under T's name, and tombstones T. Each device then holds pending the
>   deletion the other made of an entry its dances still cite, and each is
>   asked to choose between two versions of such a dance. Nothing is lost,
>   and the user's choice is the only way out. The smaller-UUID rule settles
>   the two-way case only.
> - **A citation that arrives after its alias has gone is not rewritten.** An
>   alias is retired once no current peer manifest lists the losing id, and
>   is dropped at an epoch reset. A peer that kept citing the loser lists it,
>   so retirement needs its manifest gone from the store, or a reset, and
>   then the peer attaches afresh. Tested by removing the alias by hand: the
>   merging device reports the peer's dance as citing an unavailable record
>   on every pass, and the peer keeps holding the deletion.
> - **Matches that differ only in case exist only on the merging device.**
>   Step 2 compares natural keys case-folded, so a peer reconciles "flowy" and
>   "Flowy" into one row at its first sync, and never holds both.

#### Conflict choices (amended 2026-10-02)

A record whose versions only the user can settle — an equal-`updatedAt` live
tie (§6.3, §6.2 step 5), or a `changed`/`changed` conflict on a
whole-collection setting (§6.3) — is queued in `review_queue` under its own
reason:

- one row per offered version that is not this device's own, with `record_id`
  the record itself and `counterpart_id` the version's wire hash, so the
  primary key stays unique however many devices disagree;
- `candidate_blob` holding that version: the newest copy of each version that
  looks different from this device's and from each other (§6.3, compared by
  what the user is shown);
- `local_hash` holding this device's wire hash when the row was queued, null
  when this device holds no live copy;
- one further row, under a reason of its own and never listed, for every other
  copy on offer that is not shown: an older copy of a shown version, or a copy
  that looks the same as this device's or a shown version (the same body, or
  one differing only in fields the user is not shown), each under its own wire
  hash. Two devices
  holding one body at different stamps publish two hashes. Deciding goes against
  both copies, so both have to be known when the choice is written (below).

Every pass MUST bring the queue in line with that pass's merge: queue each
conflict it raises, drop every queued choice it no longer raises, and leave
untouched the rows of any address the merge skipped (a peer that could not be
read is not evidence the conflict ended). An unchanged row keeps its
`queued_at`. A record awaiting a choice is excluded from §6.9's per-peer
judgement: it is judged neither asleep nor refusing and is not counted as
waiting, since it would otherwise be reported a second time.

Deciding writes the kept version — this device's, or one of the queued
candidates — through the inbound apply path, with `updatedAt` one tick past
every version that was on offer, or the local clock if later, and with
existence untouched: a content choice decides nothing about existence. A batch
of decisions is all or none. A decision MUST be refused, writing nothing, when
this device's copy has changed since the row was queued (its wire hash no
longer matches `local_hash`), and when the stamp would fall outside the local
clock window (§6.9). The written version reaches every other device as an
ordinary newer edit. For an equal-`updatedAt` tie that settles it: last-writer-wins
takes the decision, so the other devices' queued choices for that record clear
on their next pass. If two devices decide before either syncs, the later decision wins,
by the same last-writer-wins — unless both decisions land in the same stored
tick with different bodies, which is itself an equal-`updatedAt` tie and is
queued again.

**Whole-collection decisions** (amended 2026-10-06, @ibanner56's ruling).
The whole-collection rule (§6.3) ignores `updatedAt`, so on its own the
decision cannot end the conflict. The baseline advances only once a peer
carries the decided version (§6.3 step 9). Until then, a peer that has not
synced since still publishes the version the user chose against. A leftover
manifest from an earlier attachment (§3.3) never stops publishing it. Both
still count as changed. So when a choice is written for a whole-collection
setting, the deciding device MUST record every version that was on offer and
was not written: every copy of the other versions, shown or not, and its own
pre-decision copy. It records
them in `review_queue` under their own reason, one row per wire hash, with no
candidate body, and never lists them for review. The whole-collection rule
MUST then not count a changed version whose wire hash is recorded. This
device's own copy always counts. Last-writer-wins settles what remains, and the
decision wins it by construction. The deciding device therefore raises no
conflict for that record on its next pass, or on any later pass, while the
versions it chose against are still published. The record is local. It is
cleared with the rest of `review_queue` whenever the baseline is (§3.2).

The record is local by design, and that sets a limit. Another device that also
changed the set sees the decision as an ordinary concurrent change and is asked
once more, unless the user kept that device's version, which matches its own
body. Taking the decided version there settles both, because every copy then
has the same body. Keeping its own version instead writes a newer version, which
the first device has not chosen against, so the first device is asked again. Stopping the other devices from asking would need a
wire-visible marker on the written blob naming the versions it supersedes, or a
last-writer-wins rule for blobs marked as decisions. Either is a wire change,
deferred to the next one.

**Combine both** (amended 2026-10-05, @ibanner56's ruling). For a
whole-collection setting with exactly two versions on offer, the user may
combine them instead of keeping one: every entry either version holds, in this
device's order and then the other's, matched as each library identifies its
entries (a dialect by name, a theme by id, a shorthand by its normalized token,
a snippet by its figure signature). Snippet libraries are first read as the
library loads them, so a version saved under an older signature scheme is
migrated to the current one before matching, and the combination is written at
the current scheme; the alternatives either library retained for a signature
are all kept, as far as the library can keep them (below). Where both hold an
entry with different contents, the user chooses that entry's version; none is
preselected. The combined value is written exactly as a kept version is. A
combination holding more entries than its library keeps (128 dialects, 500
shorthands, 2000 snippets) MUST be refused rather than written, because loading
it would drop entries without a word.
*Amended 2026-12-23 (@ibanner56's decision, after the December 2026
documentation audit's decision sheet asked for a warning or a refusal):* a
snippet library keeps at most 32 retained alternatives for one signature
(`kMaxSnippetConflictValues`), and alternatives for at most 2000 signatures. A
combination that would drop any past those limits, counted before either
library is cut to them, is still offered, with a warning, because every figure
keeps its snippet. Refusing it, as first built on
2026-12-22, left the user only one device's whole library to keep, which loses
more. Before that the extra alternatives were dropped without a message.

The write MUST refuse such a combination unless the decision says that the user
accepted the loss (`SyncConflictDecision.dropSnippetVersions`). The app sets it
only when the option showed the warning as the user picked it, so alternatives
that arrive while the choice is open are not lost without a word. That check is
the implementer's.
*Amended 2026-12-23 (@ibanner56's decision to fix it; the mechanism is the
implementer's):* a combination MUST name the two versions the user was shown, by
wire hash (`SyncConflictDecision.combineOf`), and the write MUST refuse it,
changing nothing, unless those are still the two on offer. Until then a version
that arrived while the choice was open was combined as if the user had seen it,
so an entry it newly clashed in kept this device's contents and lost the other
device's without asking. An undo needs no such check: it holds the versions
themselves.

**Undo** (amended 2026-10-05, @ibanner56's ruling). Once written, a choice is
the newest version everywhere, so the record cannot be returned to undecided.
The next pass on the deciding device raises no conflict for it. For a tie, that
holds on every device; for a whole-collection setting, see above. Undo instead
reconsiders the choice. It offers again the versions the choice was made
between, held in memory by the client and never queued or stored; the
decided-against record above keeps only their hashes. It writes nothing until the
user chooses again. The new choice is written as any choice is, stamped one tick
past the first choice too, so it supersedes it on every device. It MUST be
refused, writing nothing, when this device's copy is no longer what the first
choice wrote: something newer has arrived, and undoing would overwrite it.

### 6.7 Apply

Apply MUST be read-modify-write inside the apply transaction — never the
repository `upsert` path, which writes every column:

1. read the local record;
2. overlay only the fields the blob carries;
3. write the merged result.

Step 2 goes key by key only through a container of the wire mapping
(`formation`, `provenance`). Any other field is one value, and an object there
(`formation.fields`, a setting's `value`) replaces the stored one whole
(`overlaySyncBody`), or a key the sender removed would stay. 1.0.0 overlays a
setting's object key by key, so an entry removed on another device (a
walkthrough snippet, a formation color, a saved search's filter) stays there.
Its merged copy then ties with the sender's at one `updatedAt`, a conflict on
both devices, and choosing the removal does not hold until the 1.0.0 device is
updated.

In this implementation every kind has a `writeFromSync` entry point and the
`sync-interactive-upsert` ratchet (`tools/ci/check_sync_invariants.py`) fails
the build on any `upsert*` call or tear-off inside the inbound write path (the
core `sync/` directory), whatever its receiver, outside a `writeFromSync*` body;
a deliberate exception carries `// sync-invariant-exclusion: upsert — <reason>`
on the line above. The rule is structural rather than behavioural on purpose: `upsert`
carries behaviour that exists for a person editing a record and is wrong for a
peer's — adopting a tombstoned row's identity, and keeping the local name when
another row holds the incoming one, which stores an altered copy while still
reporting success. Auditing today's behaviour would not hold, because the risk
is a future edit to the editor's path silently changing what an inbound apply
does.

> **Amended 2026-11-05.** One effect of a local custom-field edit also belongs
> to the inbound write. When an applied definition's type or options no longer
> admit a value that a dance in Recently deleted holds, `writeFromSync`
> deletes that value, as a local edit has done since #2062. Without it, a
> peer's type change left that dance unreadable here: a text value under a
> number field does not decode. Unlike the local edit, the inbound write does
> not restamp the dance. The device that changed the field dropped the same
> value from its own copy and restamped that copy, which reaches this device
> as an ordinary newer edit. A live dance's value is never dropped, here or by
> a local edit. This is the implementing session's choice, not the
> maintainer's. Rejected: restamping here too, which would make every
> receiving device republish the same change under its own stamp.
>
> **Limits.** A dance restored on this device while another device changed
> the field is live here, so it keeps a value that no longer fits, as it did
> before this amendment. A peer on a build older than #2062 neither drops nor
> restamps, so it and this device hold the trashed dance at one `updatedAt`
> with different bodies until the peer updates.

**Sender/receiver contract.** The sender emits explicit `null` for an empty
`shareable` field and omits only non-`shareable` fields. The receiver MUST
independently consult the registry to decide which absences mean *preserve*.

The exception is the dance fields added after Device Sync shipped, listed in
`omittedDanceDefaults` and `omittedFormationDefaults`
(`archive_entity_codec.dart`): `meter`, `musicalKey` and `formation.improper`
(ADR-006 §12, F2 and F3), `interpreterIds` and `interpretedOn` (ADR-006
§9.2), `alternateTitles` and `barnesReference` (ADR-006 §9.2, point 9), and
the square fields `squareKind`, `repeatOrder`, `repeatOrderText`,
`newPartner`, `newPartnerText`, `singing` and `freeForm` (ADR-007 §8.1), and
an English dance's `tempo` (#2969, schema v43; added without a wire bump, as
the others were) and `beatsPerBar` (#2970, schema v43, likewise), and
`formation.fields` (ADR-009, schema v44, likewise). The
sender omits
each when it holds its default, so a
dance that never had one keeps the body, and the content hash, it had before
the field existed: no device republishes every dance on updating, and a device
on an older build has nothing to keep for it. A receiver that knows the field
reads its absence as the default, not as *preserve*, and fills it in before
applying the body (`syncInboundKnownBody`), so a value cleared on one device is
cleared on the others. A receiver that does not know the field keeps the key
when present and drops it when absent, which gives the same result. Decided by
Claude while implementing ADR-006 W3; the rejected alternative, always sending
the keys as this section otherwise requires, changes every dance's body at once
and leaves every dance with kept parts on an older device.

The program and event rule keys §4.1 lists (`omittedProgramDefaults`,
`omittedEventRuleDefaults`) follow the same rule, for the same reason, and are
filled in the same way, so a program un-archived on one device is un-archived
on the others. A peer on v0.7.0 to v0.10.0-beta keeps the program keys it does
not know and sends them back when it edits the program, so its edit does not
clear them here. Such a peer does know `dialectName` and the pay keys, and
fills nothing: until it updates, it keeps a value another device cleared,
holds the program at the same `updatedAt` with a different body, and the user
is asked to choose between the two (§6.3), as before this rule. **Limit:** a
build older than v0.7.0 reports a record carrying a key it does not know as
malformed and keeps the copy it had (§6.15), so an edit made there clears the
newer keys here, as it already does a dance's.
Decided by Claude, not the maintainer, in a pre-release audit; the rejected
alternative, sending an explicit `null`, changes every program's body and
content hash at once.

`interpreterIds` cites choreographers as `authorIds` does: identity
reconciliation rewrites it, a dance naming a choreographer the receiver lacks
is an unresolved reference, and a choreographer it names is held back from an
inbound tombstone while a live dance cites it. A fresh-attach merge unions it
as it does `authorIds` and takes `interpretedOn` from the latest copy (but see
*Which copy speaks for them* below); neither
is part of the choreography fingerprint. **Limit:** a device on a build older
than v42 keeps the key aside without knowing it cites anyone, so a deletion of
a person credited only as interpreter there is not refused, and a merge of two
people there leaves the kept key naming the loser until a newer device
rewrites it through the alias.

A fresh-attach merge also unions `alternateTitles`, every copy's other titles
in order with repeats dropped, and takes `barnesReference` from the latest
copy, as it takes `meter` (but see *Which copy speaks for them* below), and
only from a copy that has the merged dance's form: only an ECD dance holds one, and a merge the person chose may join
copies of different forms, so a newer copy of another form leaves the
survivor's value alone. `formation.improper` is taken the same way, only
from a copy of the merged dance's form, because only an ECD dance holds one
(`formHasImproperFlag`): a newer contra copy leaves an English survivor's
mark alone (amended 2026-11-27, the audit lead's call as an agent, not the
maintainer's; until then a merge took it from the latest copy of any form).
Neither `alternateTitles` nor `barnesReference` is part of the choreography
fingerprint, which a build older than v42 computes without them.

`tempo` (#2969) is taken only from a copy of the merged dance's form too,
since only an ECD dance holds one (`formHasTempo`), but not by the rule
below: a build up to v0.11.2-beta never sets one (it only keeps and puts back
a tempo a newer build sent it, as for any unknown top-level key), and those
builds do write the other fields, so a latest copy that holds them may not
carry a tempo: a duplicate such a build created never had one. The merged dance takes the tempo of the most recent copy of its form
that holds one (ties as below), or none. It is not part of the choreography
fingerprint. **Limit:** a tempo cleared on the latest copy comes back from an
older copy of the same form that still holds one; the person clears it again.
Decided by Claude while implementing #2969; the rejected alternative, letting
the latest copy speak for it as for the fields below, would drop a tempo
whenever the latest copy came from a build that predates it.

`beatsPerBar` (#2970), an English dance's stated beats per bar, is merged by
the tempo's rule for the same reason: no build up to v0.11.2-beta sets one,
so a latest copy without the key may come from such a build rather than
have cleared it. The merged dance takes the count of the most recent copy of
its form that holds one, or none; it is not part of the choreography
fingerprint, and the same **limit** applies: a count cleared on the latest
copy comes back from an older copy of the same form that holds one. Only a
copy with the merged dance's phrase structure (the survivor's) speaks for
it, so the count taken is always one set beside that same structure. A
fresh-attach group shares a structure anyway, since it is part of the
choreography fingerprint (`_choreographyFields` in `dedupe.dart`) that groups
it; the review queue's **Merge** does not, since it joins title matches
whose choreography differs, and there a newer copy's count over another
structure is not taken.
An older build keeps a count it was sent verbatim, as it keeps any unknown
top-level key, but counts the dance's bars by its meter; a Meter edit on
such a build rewrites the structure's beats per bar to the meter's and
leaves the count as it was, so the count can then disagree with the
structure until a build that reads it sets one or the other again. Decided
by the agent while implementing #2970, following the tempo; the rejected
alternative is the same as the tempo's.

`formation.fields` (ADR-009), what an English formation states beyond its
shape, is one value: a build that cannot read all of it reads none of it. The
merged dance takes it from the most recent copy of its form that holds one and
has the merged formation's shape, detail and improper flag, or has none. A
copy whose fields disagree with its own formation supplies none. It is not
part of the choreography fingerprint, and the tempo's **limit** applies.
1.0.0 keeps the key and sends it back even after its user changes the shape or
the form, so a receiver stores the value, any JSON object, as received, on a
dance of any form, and ignores it while it does not apply; dropping them on
arrival would leave its copy different from the sender's at one `updatedAt`, a
conflict for the user. **Limit:** a value that is not an object, or nests more
than 32 objects deep, is dropped on arrival all the same; no build writes one.
Decided by the implementer.

The square fields are taken from the latest copy too (but see *Which copy
speaks for them* below), each one omitted when
that copy leaves it at its default. They are kept for every form, so unlike
`barnesReference` the latest copy's form does not matter. None is part of the
choreography fingerprint. A value this build does not know (a newer build's)
reads as the default, as an unknown `progression` or `status` does, so an
edit here writes the default back. Each text depends on its value as well as its own
column (`wire_mapping.dart`): a value moved off `other` drops the text.

**Which copy speaks for them (amended 2026-11-27).** The latest copy speaks
for all of these fields only when it holds at least one of them: `meter`,
`musicalKey`, `interpretedOn`, `barnesReference`, a square field,
`formation.improper`, `alternateTitles` or `interpreterIds`. A released build
that writes one knows them all, so what such a copy leaves out it cleared, and the
merged dance leaves it out too. A latest copy that holds none of them cannot
say so: no build up to v0.10.0-beta writes any of them, and this build's copy
that holds none is the same bytes as one of those. Each field is then taken
from the most recent copy that holds it (for `barnesReference` and
`formation.improper`, the most recent copy of the merged dance's form), or
left out when none does. Ties
go to the survivor, and between other copies to the smaller id, as for the
latest copy. `alternateTitles` and
`interpreterIds` are unioned either way.

**Limit:** a newer build's latest copy in which the caller cleared every one
of these fields reads as one that cannot speak for them, so a value another
copy still holds comes back in the merged dance. The same holds for a newer
build's copy that is not the latest: when the latest copy cannot speak, each
field comes from the most recent copy that holds it, which can be older than a
copy that cleared it. With two copies, the common case, only the first
situation arises. Telling the two apart needs
a marker every dance would carry, which changes every dance's body and
content hash at once.

> The maintainer chose this rule (the audit's decision sheet, question 37,
> answer c, 2026-11-27), after pre-release audit finding MIG-05 showed a
> v0.10.0-beta copy edited last clearing every one of these fields from the
> merged dance. It was chosen over adding that marker, over always keeping
> the most recent copy that holds a field (which undoes a clear this build
> made), and over leaving the merge as it was with the limit documented.

**A field the receiver does not sync is kept, not dropped and not applied.**
Any part of an inbound body that the receiver does not classify `shareable` for
that kind and nesting context — a field a newer build added, or one a newer
build reclassified to travel that this build keeps private — MUST be stored
verbatim beside the record (`retained_sync_fields`, §3.2) and put back, in the
same place, into every body this device builds for that record: what it
publishes, hashes, offers in a review, matches for dedupe and compares for a
natural key. It MUST NOT be written into the record itself, so a peer's value
for a field this build keeps private never reaches this device's own column.
Overlay (step 2 below) applies the part the receiver syncs; the kept part
replaces whatever was kept for the record before, because the inbound body is
the whole record: a field it no longer carries is gone everywhere. Decided by
Isaac (maintainer) in planning this change, including that a known-but-private
field is kept like an unknown one.

> **Amended 2026-10-29, by the maintainer's decision.** A setting that this
> build *withdrew* from sync is not kept. It is dropped. Here, withdrawn means
> an older build classified the key `shareable` and this build does not. The
> withdrawn keys are named in `syncWithdrawnSettingKeys`
> (`packages/compendium_core/lib/src/sync/sync_withdrawn_settings.dart`):
> `app_locale`, `reduce_motion`, `auto_size_perform_cards` and
> `perform_stage_mode`. The maintainer made these per-device on 2026-10-29
> (settings-sync-scope), and the settings registry classifies them
> `deviceLocal`.
>
> A client MUST leave a withdrawn setting out of every peer manifest it reads
> for a pass, so the record is never downloaded or merged. Its apply MUST also
> discard any such record that still reaches it. The record is not applied,
> not stored, not published back and not reported. The copy of a peer's
> manifest kept for the next `ETag` request stays as the peer published it.
>
> Keeping the record whole, as this section otherwise requires, would never
> end. Every pass would publish the kept copy back. A peer that upgrades later
> would receive its own last value from this device, keep it in turn and
> publish it on. It would also raise `keptNewerFields` on every pass, which
> tells an up-to-date user to update the app. Dropping it loses no data: a
> record absent from a manifest is never a deletion (§4.5), so the older peer
> keeps its own value. A later build that makes a withdrawn key `shareable`
> again MUST remove it from the list in the same change. The detach clean-up
> (§3.3) judges this device's own manifest without them too, since no upgraded
> peer carries them. The maintainer chose dropping on 2026-10-29, answering a
> question raised while this change was built (recorded in its pull request).
> The alternatives were keeping the record but suppressing the notice, and
> leaving the notice standing.
>
> **Amended 2026-10-30, by the maintainer's decision.** The drop has a cost on
> the *older* device, which the first version of this amendment did not state.
> A device on an older build that has set one of these keys keeps publishing
> it. No upgraded peer carries it, so once an upgraded peer has published
> twice, the older device raises `unreflectedPublication` against that peer
> (§6.9). The user sees a "needs you" notice saying the upgraded device isn't
> taking some changes and may need an app update. The peer's waiting count
> under *Other devices* stays above zero too. Both are false, and an older
> build cannot be changed to stop them. They clear once the older device is
> updated, because its own copy is then `deviceLocal` and no longer
> published. The user guide says so. Keeping the record whole would have
> avoided this notice. The maintainer kept the drop anyway, because it is
> temporary and clears itself. Keeping the record would have had every
> upgraded device republish, indefinitely, values the registry classifies
> `deviceLocal`.
>
> **Amended 2026-10-30, by the maintainer's decision (closing a gap).** A
> conflict choice (§6.3) for a withdrawn setting may already be queued, because
> an older build raised it before the upgrade. This build can neither offer it
> nor resolve it, since no peer's copy of the key is read. A client MUST
> therefore drop every queued conflict choice for a withdrawn setting when it
> refreshes the queue after a pass, including one whose record the pass did not
> evaluate (`refreshConflictReviews`). It MUST NOT queue one. Conflict choices
> for every other record are unchanged.

A record this device shares none of has no body to put kept parts back into. A
custom-field definition made private (`shareable: false`) projects to an empty
body (§6.6), so what was kept for it MUST NOT be merged into one and published;
the kept parts are discarded, as for a record that no longer exists. Making the
definition shareable again publishes it as this device holds it, without the
parts a newer version had added, at a newer `updatedAt`, so devices running that
newer version lose them as well. Holding the parts while the definition is
private would not avoid that: newer copies from peers are not applied while it
is private, so the held parts would go stale and re-sharing would overwrite the
peers' current ones with them.

A part is kept where it can be put back exactly: a key at the top level, a key
inside a nested object (`formation`, `provenance`), or a key inside an item of
a list whose items carry a stable id (`links` and `slots` by `id`,
`customFields` by `fieldId`, `sourceCitations` by `sourceId`). A part with no
such place — a key inside a dance's `figures` (or a container's
`params.figures`), a `customOrigin` or figure `schemaVersion` this build does
not know, a tune that is not a string, a kept part on a list item with no usable
id — MUST instead **refuse the whole record**: one record skipped, batch
intact, local state unchanged, reported as in §6.9. Figure decoding drops
unknown keys silently, so applying such a dance would store a truncated copy.

**A kept part this build later syncs moves into the record.** After an
upgrade that starts syncing a field a device kept, the kept copy MUST NOT be put
back over the record — it would overwrite what the device now holds, including
the user's own edit, on every share. A conforming client MUST move such values
into the record before anyone can edit it after the upgrade (this one does it
at open, rewriting the record as the version it held, so its timestamps and
wire hash are unchanged), keep only what it still does not sync, and drop
already-synced paths from kept parts wherever it puts them back. A setting
kept whole is applied the same way once its key is synced, unless the device
already holds a newer copy of it, which wins. A kept part that this build now
syncs but cannot decode (a value its decoder refuses) is not moved: it is
dropped like a refused inbound body (§6.9), what the build still does not sync
stays kept, and opening the app MUST NOT fail over it. No body or hash this
device builds changes by it, since the part was already dropped from every body
once the build synced its field.

**A deleted record is not promoted.** The move above skips a soft-deleted
record. Its kept row stays, and is pruned from every body this device builds
like any already-synced part, so it cannot win over the record. Two costs
follow and are not fixed: while such a row exists, every open builds
a full snapshot to look at it; and a record restored from the trash after the
upgrade holds the field empty until the next open, because the kept value was
never stored in it. Nothing in a trash restore touches the kept row, so that
open then writes the kept value into the record, over any edit made to that
field in between. A restore from a backup does the same when it writes such a
record live (either mode, or an archive import), because it clears no kept row
(§3.2): the kept value then replaces the backup's value for that field.
Writing the tombstone through the ordinary record writer is
not a remedy: for a dance whose choreographer or source is also deleted it
drops the dance's links to them, and a deleted record that a live one still
cites would become a pending deletion.

For `kind: "setting"`, a key this build does not classify `shareable` is kept
**whole**: the peer's blob is stored as it came, published back as this
device's copy of that record, and never written to `settings`. The two
transport keys (`sync_id`, `sync_device_id`) are the exception and MUST still
be refused; republishing either would repoint a store.

Keeping rather than dropping is what keeps the hash meaningful. Dropping a part
changes the content before it is stored, so this device's serialisation no
longer hashes to the blob the peer advertises and §6.3 step 9 never advances
the baseline for that record; worse, the device's next edit would share the
record without the part, and last-writer-wins would erase it everywhere.
Putting it back exactly makes this device's rebuilt blob byte-identical to the
peer's. The receiver still cannot tell a newer peer's field from a defective
one's: it keeps either, applies neither, and shares back only what it was given.

**Admission and ordering**, before merge planning and within the apply
transaction:

0. Before merge planning, the coordinator MUST admit each downloaded peer
   candidate. The apply engine MUST admit those candidates again before
   reconciliation, then admit each resulting candidate once more inside the
   apply transaction after reconciliation rewrites its address. Reject any
   `nonCanonicalWireBody` candidate before it can enter merge winner selection,
   `prepared`, natural-key reconciliation, reference validation, parent/join
   processing, or tombstone context. The accepted candidate includes the
   complete canonical source blob.
1. Reconcile `UNIQUE`-key collisions, building the remap.
2. Apply the remap to every inbound record in the batch.
3. Apply parent records by UUID.
4. Apply join rows last.

A record whose reference cannot be resolved MUST be skipped and reported.
**Exception:** `Programs.venueId` is not a database foreign key — integrity is
enforced at the app layer, not by the schema (§6.9 exempts it from FK
withholding for the same reason) — so a dangling value MUST be persisted
**verbatim**, never nulled or otherwise altered, and reported as an
unresolved reference. Nulling it would not qualify for I1's one
content-derived exception (§6.5): venue liveness is not a pure function of the
record being written, so the change is not content-derived, and republishing
the nulled body under the peer's unchanged `updatedAt` presents a different
body at that timestamp — an equal-`updatedAt`, differing-hash pair §6.3 cannot
resolve, reported forever with no user action able to clear it, because a
tombstoned program cannot be edited. The receiver's rebuilt wire hash for the
record MUST equal the peer's. `ProgramRepository`'s live-venue guard exists to
protect interactive `create`/`update`; the inbound sync write paths
(`writeFromSync`, `writeFromSyncParent`, `writeFromSyncRelations`) MUST NOT run
it — they persist the peer's `venueId` as given, live or not.

**Derived indexes.** The batch MUST leave `dance_fts`, `dance_substring_fts` and
`dance_figures` exactly as `DanceRepository.rebuildAllDerived` would write them
for the post-apply state (the same rows; FTS rowids may differ), and MUST do so
inside the apply transaction, so a crash cannot commit records beside stale
index rows. It SHOULD rewrite only the dances whose rows can have changed: that
transaction holds the database's write lock, and a whole-library rebuild there
stalled every app write for seconds on a large library (#1920). Which dances
those are is read off what `_insertDerivedRows` reads, not off the FTS schema
(the principle of #1346 and #1370 in §4.1): an applied dance, or one whose
parent row the batch wrote before it dropped out for a failed same-group
dependency; every dance, in the Trash or not, crediting an applied
choreographer, citing an applied published source, holding a value for an
applied custom-field definition, or using an applied glossary entry as a figure
of your own; and every dance whose references reconciliation rewrote. A batch of
only tags, difficulty levels, venues, programs, settings or figure notes
rewrites no derived row. A pending tombstone released outside any batch (§6.8,
when its last live citation goes) MUST be followed in the same transaction by
the same reindex of the dances that read it. Dances in the Trash keep their
rows, filtered at query time, because the full rebuild indexes them too.

**Hostile input.** Per-record decode MUST catch `Error` as well as `Exception`;
`PartialDate.parse` throws `ArgumentError` for a well-shaped invalid date. Text
from a peer that is not already in the stored form §4.6 defines MUST be refused,
not repaired (§6.9).

### 6.8 Deletion and pending tombstones

Absence never deletes. A deletion travels only as a tombstone.

The referential guards are kept, so a tombstone for a still-cited entity cannot
be applied. Such a device MUST:

- record the deletion as **pending** in `pending_deletions`;
- keep the row live locally;
- **advertise the entity as a tombstone**, never as live;
- **not** advance its baseline entry for that record;
- apply the deletion when its last citation goes.

Every kind counts live owners only. A dance or program in Recently deleted
holds nothing back, exactly as the local delete guards do not count it.

> **Amended 2026-10-30, by the maintainer's decision.** This paragraph made
> difficulty levels the exception: their citation count included
> **tombstoned** dances, because a deleted dance can be restored, matching a
> `DifficultyLevelRepository.delete` that refused while any dance, live or in
> Recently Deleted, used the level. On 2026-10-29 the maintainer decided that
> the trash does not protect what its records use (trash-policy, option b). On
> 2026-10-30 they chose to amend the documents to match rather than reverse
> that decision (R2-trash-docs, option a). They are recorded in
> `docs/dev/audits/2026-10-behavior/maintainer-decisions-2026-10-29.md` and
> `maintainer-decisions-2026-10-30.md` respectively. The local guard and
> this count changed together, so an inbound level tombstone is still held
> pending exactly when a local delete would be refused.
>
> A dance in Recently Deleted keeps its `level_id`, which then names a
> tombstoned level; the tombstone is applied as a tombstone, never an erasure,
> so the reference stays valid. A peer on an older build still counts its
> tombstoned dances, so it may hold pending a level tombstone that this build
> applies. That is the ordinary pending state above: it advertises the
> tombstone, and it converges once that peer's trashed dance is purged or
> stops citing the level.
>
> *Further amended 2026-10-30 (B9), by the same two decisions ("restore must
> then cope with missing venues and fields").* Restoring a dance from Recently
> Deleted revives, in the same transaction, the tombstoned difficulty level and
> custom-field definitions it names; restoring a program revives the
> tombstoned venue it links to. Each revival is that record's own existence
> transition under §6.4, so it outranks the tombstone and every peer revives
> the record too, whichever device deleted it. It is not one of the
> cancellations below: the revival is derived from another record's restore,
> so it passes `clearPending: false` and leaves any hold in place. A tombstoned
> record can still carry one, because holds are revalidated lazily: a peer's
> tombstone held while a live dance cited the record survives a local delete
> made after that dance was trashed. Restoring the dance then revives the
> record locally, but this device goes on advertising it as a tombstone, so
> peers keep it deleted, until the hold resolves by the rules of this section.
> A permanently deleted record (the
> epoch `deletedAt` of §3.2) is not in Recently Deleted, and restoring it
> neither revives it nor anything it names. An archive merge, which
> overwrites the restored row straight away, revives nothing; nor does the
> Caller's Companion import, whose undo would not re-tombstone a revived venue,
> so a program it restores keeps a link to a venue deleted meanwhile, as
> before.

A pending tombstone is cancelled by exactly two things, and by nothing else.

**A deliberate local user edit**, gated on `existenceAt` per §6.4 — never on a
newer `updatedAt`, since several sync mechanisms advance that without user
involvement. This includes editing a row that is live *because* it is held: a
held row never reaches Recently deleted, so an explicit restore can never be
the cancellation for it, and without this the deferred deletion later overlays
the retained tombstone body onto the edited row and discards the user's work.
The cancellation is an existence decision and MUST stamp under §6.4's held-hold
floor above.

Because "deliberate" is a property of the write's **provenance** and not of its
result, an implementation MUST NOT infer it. A record write that reaches the
same code path from an import, an archive restore, reconciliation, a reference
rewrite, a normalisation pass, or automatic derivation of one record from
another MUST NOT cancel a hold, however recent the `updatedAt` it produces.

Provenance is decided by where the written **content** comes from, not by which
gesture triggered the write. A user-initiated action that replaces a record's
fields from an external source — re-importing one record's choreography, say —
is an import for this purpose and MUST NOT cancel, even though a person asked
for it. Reading it the other way round would let any deletion be reversed by
content the user never authored, which is the asymmetry this rule exists to
prevent; the user's own edit afterwards still cancels, because that write is
authored.

**An inbound revival that outranks it.** Where a peer's live copy wins the
§6.4 existence comparison against the pending tombstone, the deferred deletion
has been overtaken and MUST be discarded with it. Retaining the row would let
the deletion land anyway the moment the last citation clears, silently undoing
a revival that had already won — and the pending row is invisible to the user,
so nothing would explain the record disappearing a second time. The comparison
is the ordinary one: equal stamps resolve to the tombstone, so the revival's
`existenceAt` must be strictly greater. That is not a narrow case, because
§6.4 makes a revival stamp above the tombstone it revives by construction.

An earlier draft gave only the first of these, which read as though an inbound
revival could never cancel a deferral. That left the two rules in conflict —
§6.4 decides existence "on any path", while a surviving pending row would
re-apply the deletion afterwards — and the merge was decided in favour of
§6.4.

An inbound live dance MUST NOT be applied, on a fresh attach or in steady state,
when it cites a tag, choreographer, published source, custom field definition,
difficulty level or related dance that is tombstoned on this device or arrives as
a tombstone in the same batch. The same holds for a live program and the dances
it cites; a program's venue is not such a reference (§6.7). The record is left
out and reported as `unresolvedReference`, and a later pass applies it once the
cited record is live again. Where this device holds the deletion pending, the
cited row is still live, so the dance applies. Sync therefore never applies a
live dance whose body cites a tombstone.

*Amended 2026-12-22: this rule used to say a fresh attach revives the cited
record. No client ever did. The maintainer chose to keep what the app does
(documentation audit, question 6).*

### 6.9 Quarantine and repair

**Inbound rejection.** A blob whose `existenceAt` **or** `updatedAt` exceeds
`localNow + 24h` MUST be refused as malformed and reported: one record skipped,
batch intact, local state unchanged. Values MUST NOT be clamped. A rejected hash
is reported once per session (in memory). *As shipped (2026-12-22), the report's
code is `quarantinedRecord`, not `malformedRecord`.*

A body that is not canonical under the receiver's shareable JSON normalizer
MUST likewise be refused before reconciliation, except for the bounded
`dance`/`program` timestamp projection in §§4.1 and 6.5. It MUST be reported
with code `nonCanonicalWireBody` and a message telling the user to update the
sending device before retrying. The report is non-blocking, skips only that
record, includes the peer identity when the coordinator knows it, and is
coalesced by code, kind, record, and peer for the pass. The receiver MUST NOT
silently repair arbitrary text or keys under the peer's timestamp and hash.

**A newer envelope is not a malformed one.** A blob or manifest whose `v` is
greater than the receiver's MUST be refused (§4.3) and reported with code
`newerWireVersion` rather than `malformedRecord`, because the remedy differs:
nothing is wrong with the record, and the only fix is updating the app on the
*receiving* device. A blob's report carries its kind and id; a manifest's
carries only the peer, since a manifest the receiver cannot read does not say
what it lists. The status surface shows it as a needs-you notice naming how
many records of each kind are waiting, when every report in the notice names a
record; a manifest names none, so a notice that includes one gives no count
and says only that the other device's changes wait on an update. A blob reaches an older
client through any server (§7.2 accepts an unknown blob `v`); a newer manifest
reaches it only once the server has been updated first.

**A newer version's record kind is reported the same way.** A peer manifest
listing a kind this build does not know is read without it (§4.5) and reported
with code `newerRecordKind`, naming only the peer: the kind is not one this
build can name in a report. It joins the same needs-you notice, with the same
remedy.

**A newer version's record this build cannot keep is reported the same way.**
A blob whose envelope `v` is current but whose body carries a part this build
can neither apply nor keep (§6.7) is refused whole and reported with code
`newerRecordFields`, or `newerFigures` when the part is inside a dance's
figures, rather than `malformedRecord`. Both are what a newer build looks like
to an older one, and the remedy is the same as a newer envelope's, so the
status surface shows them, with `newerRecordKind` (§4.5), in one needs-you
notice. When it can count (see above),
the notice says how many records of each kind are waiting — "2 programs, 1
setting" rather than a bare item count — and lists only those records, apart from records skipped for
any other reason; a dance refused for its figures is marked as having figures
only a newer version can read, so the user learns what this build does not
understand rather than only that it is behind.

The receiver cannot tell a newer sender from a defective one, and this rule
names the newer sender. Decided by Isaac (maintainer) in review of #1728: the
app's releases are under the maintainer's control, so a version difference is
the case worth naming. A body that is structurally wrong — a setting with no
`value`, an id that does not match its envelope — stays `malformedRecord`, and
so does a shareable field whose value no longer has the type this build
expects: a newer build MUST NOT change a synced field's type without a `v`
bump.

**Kept parts are information, not a problem.** Every snapshot reports each
record this device publishes with kept parts (`keptNewerFields`, `kind` and
`recordId`, no peer), and the status surface shows them as one informational
notice: the records sync, and updating the app shows the details.

**A tie this build cannot judge is left to one that can.** When versions with
the same `updatedAt` differ in a kept part, this build can neither show the
difference nor tell which copy to keep. Unless a field it does show also
differs — then the tie is a review as in §6.6, and the user's choice carries
its kept parts with it — it MUST NOT settle the tie, even where everything it
syncs is identical (§6.3's settlement of a tie in nothing the user is shown
could keep the copy without the newer field, on every device), and MUST NOT
ask, since its user would see no difference. It keeps its own copy, writes
nothing, and reports `newerRecordFields`; a device that understands the field
settles or asks, and that outcome then arrives here as a newer version.
Comparing what a user is shown draws only on the part this build syncs. Decided
by Isaac (maintainer) in planning this change.

The same holds when two records collide on a natural key (§6.6) and tie on
`updatedAt` while differing only in a part this build keeps (two tags with one
name, one copy carrying a kept part the other lacks). The collision path compares
whole bodies, kept parts included, so it does not settle the tie: it queues a
review, `natural-key collision has different bodies at the same updatedAt`,
that this build does not offer the user to resolve
(`SyncReviewQueueItem.isActionable` is false for it, kept part or not),
reports nothing, and does not apply the peer's copy. Comparing only the
parts this build knows would pick the inbound copy on every device, so two
devices holding different kept parts would each take the other's copy and stay
different at one `updatedAt`, which this section forbids. Accepted by Isaac
(maintainer) on review, 2026-10-16; the alternative of comparing known parts only was rejected for that
reason. The test is `sync_retained_fields_storage_test.dart`, "two tags with one
name, the same updatedAt, and a kept part on only one side".

Rejecting both fields is what makes a poisoned value always **local**.

**Quarantine.** A record whose own `existenceAt` or `updatedAt` exceeds
`localNow + 24h` is quarantined. This is a derived predicate; it needs no
schema.

A quarantined record MUST NOT be uploaded, MUST be excluded from the merge table
and from a fresh attach's union with its local row retained, and its manifest
entry MUST fall back to the last agreed **wire** hash. A quarantined record with
no agreed hash is omitted, and every record citing it MUST be withheld with it.
When an agreed fallback hash is advertised, database-enforced dependents MAY
publish against that fallback because the referenced address remains in the
manifest; the quarantined root's current blob is still never uploaded. The
withholding case is computed as a **fixpoint over the publish set**, scoped to
references that are database-enforced foreign keys. `Programs.venueId` is
exempt (§6.7). Before publishing a fallback, the client MUST negotiate that
wire hash through `POST /v1/blobs/missing`. If the store reports the fallback
missing and the client has no body for that hash, the client MUST treat the
root as having no usable fallback for this pass, omit it, and recompute the
same foreign-key withholding fixpoint. If the body is locally available, the
client uploads it before publishing the manifest.

**A record a device holds but cannot read is a third publication state, and it
is not quarantine.** Quarantine is a derived predicate over timestamps, it has
a fallback hash, and repair clears it. A dance whose stored transcription
or tune list cannot be decoded (§4.3) has none of those: the row is live, it is not deleted, no
clock is involved, and nothing a later pass does will make the device able to
read it. It is simply never offered to a peer, because the device cannot speak
for a record it cannot read.

The withhold MUST cover **every** path that would publish or match the record.
Publishing is not funnelled through a single chokepoint: the fresh-attach
snapshot builds bodies and wire hashes directly from model objects, and so do
the dedupe plan and the merge-candidate build, so a guard on any one of them
leaves the others live. Two consequences follow and are accepted rather than
worked around: such a dance is **not offered as a fresh-attach dedupe match**,
and is **not considered as a merge candidate**.

Earlier text here counted a fourth publish path, the record-body read, and
described the three above as the ones a guard on it would miss. That was wrong
about which direction the body read serves. Its only caller fetches the current
local body so that an arriving peer record can be overlaid onto it, which makes
it an **inbound** path: it withholds nothing from a peer, and a guard there
never protected any of the three. It MUST still return nothing for a record this
device cannot read — an overlay base carrying the transcription as an empty
array is the same hazard one hop later — but it is not a publish path and it
raises no withheld report.

The wire hash folds the whole body, so this was never a display concern — an
unwithheld record would reach dedupe and merge identity. The withhold removes
that question rather than answering it; if it is ever relaxed, the hash question
returns with it.

A device MUST report a record withheld this way, so the gap is visible to the
user rather than silent (#1347). A dance that is simply absent from every peer,
with nothing said about it, is indistinguishable from one that synced, and the
absence is permanent: no later pass clears this state.

**Only a live row is reported.** The state defined above is a live, non-deleted
row; a soft-deleted record is not in it and MUST raise no report, even though
the withhold itself still applies to it. A record held under a **pending
deletion** (§6.8) MUST likewise raise no report: its live row is retained only
until an inbound tombstone can apply, so it is on its way out and the remedy
below does not apply to it either. This is stated here rather than left to
the contrast with quarantine above, which lists "the row is live, it is not
deleted" as a property of the state and not as a scope on reporting — an
implementation read it the second way and reported deleted rows. The remedy the
notice gives is what makes this more than bookkeeping: it tells the reader
nothing has been deleted and to open the dance and enter its figures or tunes
again, and for a record they deleted deliberately every clause of that is wrong.

Each withholding path raises one report per record, carrying the record's kind
and id and **no peer id** — the null peer id is what says the fault is a row on
this device. Reports coalesce on that tuple, so a pass that reaches several
withholding paths for the same record still raises one notice. The notice MUST
be distinct from the one used for an unusable record received from a peer: that
copy sends the user to check another device, which is the wrong device and the
wrong remedy here. It MUST also be distinct from the quarantine notice, which
sends the user to this device's clock — no clock is involved in this state.

The report is **not** a per-record prompt, per the sizing rule in
design/sync-implementation.md: the surface groups reports into conditions, and
this is one condition however many records raise it.

**A record larger than a store accepts is held back, not sent (amended
2026-12-24).** A record whose blob is over §5.4's blob size MUST NOT be
uploaded, and MUST be published as a quarantined one is: its manifest entry
falls back to the last agreed wire hash, and with no usable fallback the record
is omitted and the same foreign-key withholding fixpoint applies. Every other
record publishes as usual. Before this, its `413` failed every pass, so one
long note stopped the device sharing anything.

It is also excluded from the merge table (§6.3 step 4), so no peer copy replaces
it. Peers cannot see this device's version and go on editing the one they hold,
so in the merge any edit there would win and erase the text the user is being
asked to shorten. Once it fits, it merges as any record does. A peer's deletion
would then win on existence and discard the shortened text, so while the record
is live and held back, and a peer's in-window tombstone carries an `existenceAt`
no earlier than its own, this device MUST restamp its `existenceAt` to the
greatest such value plus one tick, leaving `updatedAt`. A deletion first seen
after the record fits merges as any other does. The restamp does not extend to
records this one cites: a peer that also deleted one of those refuses it as an
unresolved reference (§6.7). A conflict choice (§6.6)
queued for the record is dropped; the merge raises it again if it still applies.
Same-name reconciliation (§6.6) is not part of the merge table and still
applies. Unlike a pass that refuses a peer's record, one that only holds its own
back does not republish an unchanged manifest (§6.3 step 8).

**So is a record with text over a limit, or text that looks like encoded data
(amended 2026-12-24).** A store is for a caller's dances and programs, and must
not carry a picture or a file written out as text. Every wire path that holds
text has a limit, in UTF-16 code units, listed in `syncTextLimits`: 500 for a
name, title or other short field, 512 for a dance's other titles, 2,048 for a
web link, and 20,000 for notes and other long text, for each string inside a
JSON value, and for a path this build does not know. A glossary entry's payload
and a setting kept as a JSON string are read as the JSON they hold. Text MUST
also not hold a link of more than 2,048 characters, or, outside a link, a run of
more than 200 base64 or base64url characters with nothing between them. A line
break does not end a run after an unbroken line of 60 characters or more, since
encoders wrap their output; nor do empty lines, or spaces and `>` around such a
line. A run counts only if somewhere in it at least seven in eight of 201
characters in a row are letters or digits: a drawn line, a table border or
tablature is mostly marks, and is not data. Only ASCII counts, so prose written
without spaces, such as Japanese, is unaffected. This finds what encoders
usually write; it does not stop someone who splits data up to get past it.

Such a record is held back by every rule above for one that is too large, and is
reported with its own code (`withheldOverLimitText`), and only that one when it
is also too large. Two rules apply to both kinds:

- **One another device has exactly as it stands is not left out of the merge.**
  Libraries from before the limits hold long text on every device. Were each to
  sit it out, shortening it on one would never reach the rest. A device whose
  version is the agreed one, or one a peer publishes now, has nothing unsent to
  lose, so the record merges as any other, a deletion included, and its manifest
  goes on naming that version, once the store confirms it still holds the blob.
  The device still reports it.
- **A deleted record of a kind that Recently deleted does not hold is sent with
  the text cut.** Nothing in the app opens a deleted venue, author, tag or
  source to shorten it, so holding it back would keep it on every other device
  for good. Each text over a limit is cut to its first 200 code units in the
  blob this device builds, dated one tick after the record's own `updatedAt`:
  with the same date, a device holding the full text would find two versions and
  choose neither. Where cutting a field of this device's own copy gives what the
  deletion it receives has there, it MUST keep its own text in that field,
  whatever the other fields hold, and store the deletion's date less that tick,
  since restoring a program or dance can bring the venue, level or field it uses
  back; it then publishes the same blob either way. "Its own text" is what it
  stores, also when the record is already deleted there. A device from before
  the limits, or one that first saw the record deleted, has only the cut text;
  if it brings the record back, the cut text is then the newest and replaces the
  full one. A deleted dance or program can be restored, so it is held back
  instead until it is deleted permanently.

After an epoch change nothing is agreed and no device can send its copy, so one
that all of them hold counts as unsent on each. Nothing then tells text every
device had from an edit made here since, so the record sits out of the merge,
and a shortened copy or a deletion made on another device does not reach it.
Shortening the text here then keeps the record and undoes a deletion made
elsewhere, by the restamp above, and of two shortened copies the newest wins.
The alternative, taking a deletion whose cut text matches, would delete an
unsent edit past the cut.

A client does not refuse a peer's record for its text: an older version of the
app does not know the limits. No server checks them yet.

A fallback hash MUST be one agreed for the record's own id. One agreed for an id
since merged into it (§6.6) names a blob that carries the old id, which a peer
refuses; it counts as no fallback. Every withheld record, a dependent included,
MUST be recorded as published (§3.2) although no manifest names it: a peer may
hold a version never agreed here, and a deletion that left no tombstone would
bring that version back.

It MUST be reported with a code of its own, carrying its kind and id and no peer
id, and the notice MUST say that shortening it is the remedy. Its tombstone
carries its body (§4.3) and so is held back too; a deleted record is reported
only while a peer still publishes it live. Permanently deleting it empties the
body, and the tombstone then publishes.

**Repair** runs during a sync pass, not on a user gesture, and reads no clock.
For each out-of-window field, gather peer copies, discard any whose value **for
that field** is outside the local window, and take the greatest of what remains:

| Field | Verbatim when | Otherwise |
| --- | --- | --- |
| `existenceAt` | peers agree with local live-or-deleted state | `peer + 1 tick` |
| `updatedAt` | local comparison body matches this device's own **baseline comparison hash** | with no baseline, `peer + 1 tick`; with a non-null baseline but no agreeing in-window peer, remain quarantined |

The adopted timestamp MUST come from the peer whose body matched, not the global
maximum. Repair MUST NOT leave a record at equal `updatedAt` with content
differing from the peer that supplied that timestamp. A field inside the window
MUST be left untouched. A rebuilt value is re-checked against the local window
before the record is considered repaired; one that still fails leaves the record
quarantined. The `peer + 1 tick` branch for `updatedAt` therefore applies only
when no baseline exists; a baseline without an agreeing peer is evidence that
the local content cannot be safely classified and MUST remain quarantined.

**Missing baseline entry**, by cause:

| Cause | Rule |
| --- | --- |
| No entry at all | Never agreed; compare local body to peers' |
| Wire hash, no body hash | Agreed pre-upgrade; verbatim if body matches a peer, else stays quarantined |
| Legacy full-body hash | Drop the old epoch-scoped baseline and force a fresh attach before repair; never interpret it as a comparison hash |
| Wholesale wipe | Only the legacy compatibility transition may clear the baseline; fresh attach repairs against the empty baseline, before its union, so the "No entry at all" rule applies, and persists the new baseline once its manifest is published |

On upgrade, the client cannot backfill comparison hashes. It recognizes the
unmarked pre-upgrade full-body values, clears the old epoch-scoped baseline, and
performs a fresh attach; that attach repopulates comparison hashes only after a
peer's agreement is observed. There is no safe backfill.

**Clock-suspect** is a derived per-pass diagnostic: it holds when at least one
peer value was observed and every value observed in that pass fell outside the
local window. Zero observed peers is NOT clock-suspect. It gates nothing and
MUST NOT restrict user writes. A device MUST also judge, **per observed peer**,
whether the records it publishes are reaching that peer, from the peer
manifest's `writtenAt`:

- **Asleep** — the peer has not published since this device published the
  record. This is the ordinary state of a device that is not running, and MUST
  NOT be reported. A client SHOULD show it as a status line instead (the
  reference client's *Other devices* list counts the changes waiting for each
  peer).
- **Refusing** — the peer has published at least twice since, with distinct
  `writtenAt` values, and its manifest still does not carry the record's hash.
  A peer that refuses or cannot take a record publishes on every pass that
  does so, unchanged or not (§6.3 step 8), so this judgement is unaffected by
  peers skipping publications that carry nothing new.
  This MUST be reported, once per record and peer, and the report MUST carry
  the peer's id. Twice, not once: a pass that was already running when this
  device published can finish afterwards without having read its manifest.

"Since" MUST be judged by the order in which this device observed the peer's
`writtenAt` values — first seen on a later pass than the one that published the
record — and not by comparing that `writtenAt` with this device's clock: this
signal exists for the device whose own clock runs fast, whose records its peers
refuse as future-dated, and that device's publication time is later than any
`writtenAt` a peer will write. A peer that holds a version of the record no
older than this device's — content at least as new, or a strictly newer
existence transition (an equal `existenceAt` is not newer: an ordinary edit
leaves it unchanged) — is not refusing it, whatever its hash; that
disagreement is reported, if at all, by the conditions that own it. A record
with a conflict choice queued (§6.6) is judged neither asleep nor refusing and
is not counted as waiting. The evidence is
session-scoped and restarts on an epoch change. Zero observed peers is not
evidence, for the same reason it is not evidence of a slow clock: with no peer
observed, no peer can be refusing anything.

*Amended 2026-10-02 (@ibanner56's ruling, from a planning session): this
paragraph required a report when published records went unreflected by every
observed peer across three consecutive passes. That fired chiefly because
another device had not been opened, named no device, and could not tell the two
cases apart.*

A solo install has no repair path. A never-corrected clock does not self-heal.

### 6.10 Fresh-attach dedupe

Union matches on record id. Silent merge only where both hold an exact
normalized-title match **and** the shared `choreographyFingerprint` contract
from `packages/compendium_core/lib/src/imports/dedupe.dart`. Tombstones MUST
NOT be dedupe candidates.

That contract compares a dance's figures as a save stores them: a borrowed
figure that a twin in the dance's own form maps fully counts as that twin
(ADR-010 §4.6, step 5), and a legacy move ID as the ID a save normalises it
to, so a copy that still holds either matches one the save or the upgrade
rewrote. Each build compares with its own taxonomies and twin tables, so two
builds whose tables differ — a build before step 5 and one after, or two
after it with different twin entries — can disagree about which pairs are
duplicates: at fresh attach one leaves as two dances a pair the other merges.
That ends once every device runs the same version. *Amended 2026-12-13
(ADR-010 step 5); the disagreement is accepted, the maintainer's decision of
that day ("Accept, document").*

**Normalized title** means the transformation implemented by `normalizeTitle`
in `packages/compendium_core/lib/src/imports/dedupe.dart`, applied in this
order: lowercase using the Unicode default, locale-independent mapping; fold
diacritics via the precomposed-character table; replace every character outside
`[a-z0-9]` and whitespace with a space; collapse each internal run of whitespace
to one space and trim; remove a single leading article (`the`, `a`, or `an`)
with its following space. Inputs are already NFC, because §4.1 requires
normalisation on **every write path**, including the local edit and import
paths that produce the library this section compares.

That NFC precondition is load-bearing here and not merely inherited. The
diacritic fold is a lookup keyed on **precomposed** characters, so a combining
mark never matches it; an NFD combining mark instead falls through to the
punctuation rule and becomes a *space*. `résumé` in NFC normalizes to `resume`
and in NFD to `re sume`. A trailing mark happens to survive this — the injected
space is then trimmed — so the divergence appears on internal accents only,
which makes it intermittent and hard to attribute. Normalising on write is what
makes the two forms agree; the fold table is not going to. **The scope matters
at exactly this section**: an ingest-only rule would leave both sides of a
fresh-attach comparison un-normalised, because at fresh attach neither library
has been through a sync path. This divergence was live in shipped import dedupe
independently of sync — filed as #1021, fixed by #1024, which normalises inside
the fold. That repair is on the **comparison** only; stored values
are §4.1's one-time pass's to normalise, which has since shipped.

The definition is normative, and given by reference to real code rather than as
a restatement, because an earlier draft of this paragraph *did* restate it — as
NFC, trim, collapse, lowercase — and silently dropped the diacritic fold, the
punctuation rule and the article rule. A conforming implementation built from
that restatement would disagree with the shipped client on `The Nice
Combination` versus `Nice Combination`, which is exactly the pair dedupe exists
to catch. A spec that paraphrases an algorithm it also names is offering two
definitions and guaranteeing only that one of them is checked.

The comparison decides whether two dances **merge silently**, with no review
queue entry and no user prompt: two clients disagreeing about it disagree about
whether a record exists. The locale-independent clause is what stops a
Turkish-locale device lowercasing `I` to `ı` and declining a merge every peer
performs.

On silent merge the survivor is the lexicographically smaller UUID; id
collections outside the choreography fingerprint are unioned;
`program_slots.dance_id` MUST be rewired to the survivor; scalars outside the
fingerprint (`walkthrough`, `rating`, `status`, `composedOn`, `revisedOn`)
resolve by last-writer-wins. The dance fields added after v0.10.0-beta do too,
from a copy that can speak for them (§6.7, *Which copy speaks for them*). Dance merges write `id_aliases` entries.

Where `updatedAt` is **equal** and such a scalar differs, the survivor's value
MUST be taken. This is the one place the survivor's values win, and it does not
reopen the rule above: at a tie there is no more-recently-edited copy to
prefer, so nothing is lost by falling back to the ordering the merge already
uses, while "keep local" and "take remote" are the same non-convergent pair
§6.3 rejects. **Unlike §6.3 this path cannot queue the tie and leave both
bodies in place**, because the merge has already collapsed two rows into one;
declining to choose here would leave two devices holding different bodies under
a single surviving id, which is the divergence §6.3's conflict choice exists to
prevent rather than an instance of it. One tick is one second (§2), so the tie
is reachable in ordinary use: two devices that separately entered or imported
the same dance carry different UUIDs, and their last edits need only land in
the same second.

**Fresh-attach dedupe is the exact-normalized-title tier, and only that
tier.** Live dances are grouped by exact `normalizeTitle`; within a group,
equal `choreographyFingerprint` merges silently under the rules above, and a
group whose choreography differs is deferred to `review_queue` as a
same-title ambiguity. Pairs whose titles are merely *similar* are not compared
and not queued: after attach they simply remain two dances, visible in the
collection and mergeable by hand.

Rows this section does queue MUST be idempotent under the canonical tie-break
ordering, MUST carry the candidate blob and hash the resolution will be checked
against, and actionable rows MUST carry the queue-time local wire hash. A queued
pair MUST NOT be re-resolved while pending. Both baseline-tombstone and
dance-ambiguity rows follow §6.6's refresh rule: re-observing an unchanged pair
is a no-op that keeps `queued_at`, and a pair whose candidate blob, candidate
hash or current local wire hash has moved replaces the row atomically. The
explicit dance reconciliation path may additionally delete and reinsert derived
pairs. The queue MUST NOT denormalise contact fields.

#### Why there is no fuzzy tier (amended 2026-09-22)

Until this amendment this section read "Everything else `DedupeIndex` flags is
deferred to `review_queue`", and ADR-004 said fresh attach runs `DedupeIndex`'s
fuzzy title-and-author matching. No implementation ever did. The requirement
was implemented against #1355, measured, and **removed by decision** — recorded
here rather than dropped, so a later reader does not restore it believing it
was merely forgotten.

The motivating case in ADR-004 is the same source imported separately on two
devices before pairing. That produces **identical** titles, which the
exact-title tier above already handles: identical content merges silently,
divergent content goes to review. A fuzzy tier adds only independently-arising
near-title variants, which is a narrow slice of real duplicates.

Its cost was not narrow. Comparing every pair is quadratic in the library size,
and the obvious sound prefilter — skipping pairs whose normalized titles differ
too much in length to reach the threshold — prunes almost nothing here, because
dance titles cluster in length. Measured over a synthetic corpus of generated
`<adjective> <noun>` titles, at `DedupeIndex.defaultThreshold`, counting
distinct unordered pairs and excluding equal normalized titles:

| library size | pairs offered to the scorer | pairs flagged | wall time |
| --- | --- | --- | --- |
| 1 000 | 476 028 of 499 500 (95.3%) | 660 | 4.9 s |
| 4 000 | 7 630 165 of 7 998 000 (95.4%) | 3 642 | 102.2 s |
| 11 500 | 62 452 828 of 66 119 250 (94.5%) | 17 112 | 912.8 s |

Fifteen minutes inside the fresh-attach transaction at the 11 500-dance figure
ADR-004 itself uses. Roughly 93% of that is `DedupeIndex.fuzzyMatches`
re-normalizing every indexed title and author set on every call — n² times
across a sweep rather than n — so removing that repetition would bring 11 500
dances to about 70 seconds. Still quadratic, still inside the transaction.
(#1559 has since removed it, on 2026-10-03: `DedupeIndex` normalizes each entry
once, at construction. The times above are those of the code as measured.)

The queue volume is the other half. **The 17 112 figure above overstates a real
library and should not be quoted as a prediction**: the corpus generator
exhausts its 60×60 vocabulary grid at 3 600 titles and then emits
deliberately self-similar variants, so every measurement above 3 600 is
inflated by titles manufactured to be near-duplicates. The defensible figure is
the ~0.64 rows per dance measured inside the base grid, which still puts a
3 000-dance library at roughly 1 900 review rows — the "wall" ADR-004 warns
against, against a review surface with no pagination.

Raising the threshold to control that volume was rejected: it silently narrows
a stated guarantee. Deferring above a library-size cutoff was rejected: it
makes the guarantee stop applying on exactly the libraries it was written for,
without saying so.

### 6.11 Restore

A restore MUST drop the sync baseline, forcing a fresh attach. `id_aliases` and
`review_queue` clear with it; `pending_deletions` does not, and is revalidated
afterwards.

A restore MUST also clear the §4.1 normalisation completion marker and
`normalisation_skips`. Neither is reached by dropping the baseline, and the
distinction is easy to miss in both directions: the marker is a local
one-time-sweep flag rather than sync state at all, and `normalisation_skips`
deliberately *survives* baseline drops (§3.2), so an implementer who clears
"everything that goes with the baseline" clears neither. Clearing both re-runs
the pass over the restored library, which is the only way rows the pass never
judged are repaired; §4.1 states why revalidating entry by entry is not an
adequate substitute.

**"Restore" here means every path that writes a library the running pass has not
judged, in either mode.** The codebase has three such entry points —
`BackupService.restoreFromJson`, `ArchiveRestorer.restore` and
`CompendiumArchiveImporter` — and `RestoreMode` offers `merge` alongside
`replace`. Today the shipped UI path uses `replace`, so the merge case is
latent; but a merge writes rows the pass never saw exactly as a replace does, so
the rule is stated over the event and not over the mode, and holds unchanged
when merge-mode sharing ships. The one clearing this does not extend to is
`retained_sync_fields` (§3.2), whose rows are record content: no restore of
either mode and no archive import clears them.

Restore converges on a deletion only while some peer still advertises the
tombstone.

> **Amended 2026-11-11 (SYNC-1).** This section said nothing about the stamps
> a restore writes, and §3.2 assumed they were the restore's own time. The
> client stamped every record whose backed-up form carries no timestamp, every
> setting, glossary entry and figure note, and every deletion the restore
> made, at restore time; the fresh attach above then resolved each
> `changed`/`changed` pair in the restore's favour, so restoring an old backup
> on one device silently undid, on every device, the renames, deletions and
> edits made elsewhere after the backup. Dances and programs were unaffected,
> because they carry their own `updatedAt`. The maintainer, judging the
> blind-spot audit finding, chose to stamp a restore's writes with the
> backup's creation time instead (the finding's option (b)). The rules below
> are that decision; their wording is the implementing session's.

**A backup restore MUST stamp what it writes at the backup's creation time**,
not at the time of the restore. Call that time *T*.

- Every record the restore writes whose backed-up form carries no `updatedAt`
  — the reference kinds, settings, glossary entries, figure notes and event
  rules — MUST take *T* as its `updatedAt`. A record whose backed-up form carries its own
  (a dance, a program) keeps it.
- A record the restore creates, revives or deletes MUST take *T* as its
  `existenceAt` (and, for a deletion, its `deletedAt`), including a setting,
  glossary entry or figure note that the backup does not hold and the restore
  therefore deletes. So MUST an event rule a replace restore deletes: when the
  backup's rules section was read whole, every live rule it does not hold;
  when that section is absent or incomplete, each rule whose saved search the
  restore removes. This stamp is **not** causal: it MAY be lower than the
  value the row held before, which is what lets a peer's later deletion or
  revival win. Two exceptions keep the causal floor. A tombstoned tag the
  restore writes and then deletes takes *T* plus one tick. A merge restore's
  revival or deletion of a dance, program or reference-kind record the device
  already holds takes the ordinary causal stamp above that row's own
  `existenceAt`, which can be well above *T*, so it can outrank a peer's
  transition made after the backup; that is a known gap, not the intended
  behaviour. The shipped restore is a replace, which clears those kinds
  first, so neither the UI nor its retry reaches it.

Anything changed on any device after the backup therefore wins at the next
sync and comes back to the restoring device, and the backup wins over
anything older. *T* MUST be clamped to the restoring device's clock, so a
future-dated backup can neither outrank edits made after the restore nor be
refused by peers under §6.9. A backup that records no creation time is
stamped at the Unix epoch, so every peer's copy wins. A part of the restore
that runs again on its own afterwards (the reference client's retry of the
settings, glossary, figure-note and event-rule step) MUST drop the baseline again and be
serialized with Device Sync as the restore is: a pass may have run in between,
and against its baseline the backup-dated writes would read as local changes
that every peer refuses. A client that offers a
restore while paired SHOULD say that records changed on a synced device since
the backup will come back from it.

These rules bind backup restore only. A sample-library seed is not a restore
of earlier state and stamps as an ordinary write; a shared-archive import is
not a restore and is unchanged.

At the currently shipped backup UI boundary, the client MUST serialize the
restore operation with Device Sync: before `BackupService.restoreFromJson`
begins any write, it MUST prevent new sync work and await the active
coordinator pass; no pre-restore pass may apply, publish, or advance the
baseline after the restore begins. Once the restore operation completes, the
client MUST recreate the coordinator from the current settings, including
integrity/incomplete refusal, settings-apply failure after a committed core
restore, and thrown-error paths. This lifecycle clause protects the
`BackupService.restoreFromJson` writer without changing the event-wide
definition above.

The event-wide requirement includes `CompendiumArchiveImporter` as well as
`BackupService.restoreFromJson`. The app's general sync-writer lifecycle
surface supplies the same quiesce/await/recreate boundary to both entry points,
so neither writer can race a pass that captured the old dataset.

### 6.12 Failure, offline and triggers

Sync is best-effort and MUST NOT block the UI. A failure MUST retry on the next
trigger.

**What a failure guarantees, stated precisely, because the obvious wording is
false.** The guarantee is that no pass leaves a *partial* apply: §6.7's apply is
one transaction, so it either commits whole or not at all. It is **not** that a
failed pass leaves local data untouched. §6.3 applies and commits that
transaction at step 6, uploads blobs missing from the post-apply final
manifest at step 7, and publishes at step 8, so a network error or an epoch
`409` between them leaves local data legitimately changed by a pass that then
failed — as does a pass whose record downloads stopped at step 5, which
applies what it fetched and then fails without steps 7–9. That is correct behaviour and MUST NOT be undone: the applied content
was validly merged, and rolling it back would discard a peer's record on a
transport error.
What the failure leaves unadvanced is the **published manifest and the
baseline** — step 9 runs only after step 8 — so the next pass republishes and
converges. The ordering cannot be reversed to make the two atomic, because
publishing a manifest before applying would advertise content this device has
not stored.

Triggers: app start, the app returning to the foreground, a debounced interval
after a change, a manual "Sync now" (the same pass as an automatic trigger), and the automatic retry
below. *Sync only on Wi-Fi* defaults to on; on a metered connection automatic
sync does not run, and a manual attempt sends nothing and names the setting
(only the one made in Settings ▸ Device Sync also moves to it). Every trigger
passes the same connection gate, and a pass the gate suppresses runs at the next
trigger.

The "change" that arms the debounce is a change to something sync carries. A
write to a `settings` key the privacy registry classifies as anything but
`shareable` (a window frame, an update-check marker) is not one and schedules no
pass; a `shareable` key, an unclassified key, and a batch that also touches any
other table sync carries still do (the sync engine's own bookkeeping tables do
not count). The decision comes from `classifySettingsKey`, not a key
list, so a key changes sides by changing its registry entry.

> **Amended 2026-10-02.** This section said only that "a failure MUST retry on
> the next trigger", and the client did exactly that: a pass that failed on a
> dropped connection waited for the next app start, edit or manual Sync now.
> Isaac (maintainer) decided in planning that a failure which clears by itself
> should also be retried by itself, and that returning to the app should sync.
> The two rules below are that decision.

**A transient failure is retried by itself.** A failure is *transient* when
the server could not be reached, a request timed out, the server answered
`5xx` other than `507`, or it answered `429`. After a transient failure the
client MUST schedule one automatic retry, waiting 1, 2, 4, 8 and 16 minutes for
successive failures and 30 minutes for every one after that. A `Retry-After`
on the response is a floor on that wait, never a ceiling; the reference client
holds the floor to at most one day, so one answer cannot park retries
indefinitely while every other trigger still runs. A completed pass resets the
sequence, and so does a pass whose record downloads stopped (§6.3 step 5) after
it had fetched at least one record, or whose uploads (§6.3 step 7) stopped after
the store had accepted at least one blob; any other result cancels a pending
retry without resetting it. The exception exists because a large first
upload or download, against a server without the batch routes (§5.2) or too
large for one pass's tokens even in batches, meets the per-IP
limit (§5.4) on every pass until it is done: each such pass moved it on — the store keeps an accepted blob, so the
next pass's `POST /v1/blobs/missing` no longer names it — and doubling the
wait through them would stretch minutes of transfer over hours: a few minutes
for a thousand records at §5.4's rates, a quarter of an hour at the 60 a minute
they replaced or on a server an operator configures as low. The download half, like the step 5 paragraph it
rests on, was decided by the change's author, not the maintainer; the upload
half the maintainer asked for (2026-10-12, in the session that wrote both).
Disabling sync, detaching, wiping, pairing and shutting down cancel it. A retry
the connection gate suppresses is not rescheduled: it waits, as any suppressed
pass does, for the next trigger. Every other failure is *needs-you*, and is not
retried by itself: §5.3 forbids that for `507` and `422`, and nothing else
that fails clears by waiting. A failed replacement confirmation (§6.3 step 1)
is not retried either, since confirming creates a store and that stays the
user's decision.

**Returning to the foreground is a trigger, at most once per five minutes.**
It starts a pass unless any pass started in the last five minutes; a resume
the connection gate suppresses started nothing, and does not count. Both new
triggers are automatic, so neither lifts the pause a declined replacement
leaves (§6.3 step 1).

**How the status surface speaks about a failure.** A transient failure is shown
as a calm status — the user's changes are saved on this device and the client
is retrying — with no error styling; a long-running one is escalated only by the
§6.14 item 4 expiry warning. A needs-you failure keeps its warning, always with
text and never colour alone, its cause and the one thing to do. When the server
refuses an upload (`400`, `415`, `422`) the advice names the side that has to
act: on the default server the app is ahead of it (ADR-004's release-ordering
consequence), so the user's changes wait safely until the server is updated;
on a server the user chose, the user is asked to update it.

**At most one sync pass MUST be in flight per installation.** A trigger that
fires while a pass is running MUST be coalesced into at most one queued
follow-up pass, never started concurrently. This is a client obligation because
§7 gives the server no compare-and-swap: `PUT /v1/manifests/{self}` is
last-write-wins by arrival, so two overlapping passes can complete out of order
and the older one then republishes stale hashes over the newer manifest *and*
overwrites the newer baseline at §6.3 step 9 — leaving this device advertising
content it no longer holds, with a baseline that says the peers already agree.
The triggers above make this reachable without adversarial timing: a debounced
pass and a user's "Sync now" are the ordinary case.

An attach and the §6.3 pass its step 7 requires are **one** operation for this
purpose. Counting them as two makes attach either deadlock against its own
single-flight lock or publish nothing — which is the defect §6.2 step 7 exists
to fix.

### 6.13 The partial-venue hint

Venues sync partially and always will: name, website, event name, schedule,
time, price, sponsor and notes are `shareable`, while the address block and both
contact blocks are `deviceLocal` and there is no device-to-device channel to
carry them. A venue therefore arrives on a second device with those fields
blank, which is indistinguishable from data loss to the person looking at it.

A client MUST therefore show a **persistent hint** on a venue whose
`deviceLocal` fields are empty while Device Sync is enabled. Requirements:

1. **Persistent, not transient.** A snackbar or toast is non-conforming: the
   condition is permanent, so the explanation MUST remain visible for as long as
   it holds, on the surface where the blank fields are.
2. **Derived, never stored.** The condition is "sync enabled ∧ this venue's
   `deviceLocal` fields are empty". It needs no column, no marker and no record
   of provenance — and MUST NOT acquire one, because a stored flag would then
   need its own classification, lifecycle and epoch behaviour to answer a
   question two live reads already answer.
3. **It MUST name the fields that stay on the device, and MUST NOT promise that
   contact details do not travel.** `venues.notes` is `shareable` — ruled so
   deliberately, because it is the user's own words — and the classification it
   carries (`_freeformNote` in `field_registry.dart`) records the interaction
   as knowingly accepted residual risk: *"a user who wrote 'ask for Bob,
   555-1234' into a venue note will have that text travel with the note."* A
   hint saying "contact details stay on this device" would be a false assurance
   about precisely the field most likely to falsify it. Naming the address and
   contact *fields* is true regardless of what the user typed elsewhere.

Requirement 3 is why this is normative rather than a UI detail. The wrong
wording here is not a worse hint; it is a privacy claim the app cannot keep.

### 6.14 Pairing-time disclosures

Six consequences of this design are user-visible, irreversible, and cannot be
inferred from the interface. Each is recorded in ADR-004 as knowingly accepted,
and each names a moment the user must be told. They are specified here because
an obligation that lives only in the ADR is owned by no unit: the ownership
matrix maps **spec sections** to units, so an ADR promise that never reached
this document is invisible to it by construction.

1. **Sharing is not collaboration, and MUST be said at pairing time.** Two
   people on one sync ID is permitted and falls out of the layout, but merging
   is last-writer-wins with no attribution and no prompt (§6.3), so one of two
   concurrent edits to the same record disappears with no trace. The client
   MUST state this where a second person could be added, not in help text.
2. **The sync ID has no recovery and no revocation, and the pairing flow MUST
   say so.** Whoever holds it can read everything the store syncs, change or
   delete any of it on every connected device, and delete the store from the
   server — holding it is all that is required (§8). Losing it makes the store
   unreachable; once someone else has it, it cannot be taken back, so
   continuing to sync without them means moving every device to a new ID —
   which on its own leaves the old store readable and writable by whoever still
   has the old ID, making wipe (§5.3) the only remedy that acts at once. The two are
   complementary and the disclosure MUST NOT present either as the whole answer.
   This follows from there being no accounts (§8) and is not otherwise visible.

   *Amended 2026-09-23: this item used to classify the sync ID as a bearer
   credential. The capability and the irreversibility are unchanged — they are
   now stated outright rather than carried by that word, which §2 and §5.1
   reserve for the `Authorization` header encoding — §3.3 classifies the value
   itself as `storeAddress`. Nothing the pairing flow must disclose is narrower
   than before; it is wider, because the capability is now spelled out instead
   of implied.*

   *Amended 2026-11-11: this item said the ID could be "leaked" and that the old
   store stays writable by "whoever holds the leaked one". Those words framed the
   ID as a secret, and the maintainer decided on 2026-11-11 that "the wording
   should be changed to remove any implication that the store id is
   authentication material of any kind." It now says what happens when someone
   else has the ID: it cannot be taken back, and whoever still has the old ID
   keeps access to the old store until wipe removes it.
   Handing it to someone to sync with is a supported case (§3.3), not an
   incident. The 2026-09-23 note's remark that §2 and §5.1 reserve
   "credential" for the header encoding no longer holds: neither uses the word
   for it now. Nothing
   the pairing flow must disclose has changed: no recovery, no revocation, the
   full capability of whoever holds the ID, and that moving devices to a new ID
   and wipe are complementary.*
3. **Sync is not backup, and the UI MUST say so wherever it reports success.**
   A store is reaped after 30 days of disuse (§7.3), which makes it a relay
   with a grace period. The file backup remains the recovery path. A green
   "last synced" line is exactly what a user reads as "my data is safe", so the
   disclosure belongs on the status surface and not only at pairing.
4. **The client SHOULD warn as the disuse expiry approaches.** Reaching it is
   recoverable but disruptive — the next previously connected device must ask
   before creating a replacement and fresh-attaching (§6.3 step 1), which may
   lead to a dedupe review for a user who simply did not open the app for five
   weeks.
5. **The pairing surface MUST ask whether the user is creating a new store or
   connecting to an existing one, and MUST NOT infer it.** §5.2 splits creation
   onto its own endpoint, so the client necessarily issues one call or the
   other; inferring from a `404` is what reintroduces the silent-typo failure
   that split removed. The two errors MUST be reported distinctly: "no store has
   that ID" when connecting, and "that ID is already in use" when creating. The
   second matters more, because a user who asked to create and was quietly
   attached instead has joined a stranger's library, and last-writer-wins gives
   them no signal that anything is wrong.
6. **A previously used collection that no longer exists MUST be explained and
   MUST NOT be replaced without confirmation.** The server retains no deletion
   reason, so the client MUST say it may have expired through inactivity or been
   removed rather than claiming either cause as fact. Confirmation creates once
   and begins fresh attach; cancellation makes no network call and leaves the
   choice available for later.

Requirements 1 to 3, 5 and 6 are MUSTs because each states something the user
cannot discover before the harm: a silently discarded edit, an address that can
be neither recovered nor taken back, a backup that is not one, and a store that
is not the one they meant, or replacement of a collection without consent.
Requirement 4 is a SHOULD because what it prevents is surprise, not loss.

### 6.15 Capability gate

Added in #709. A new record kind, or a new shareable settings key, may be data
an older build cannot hold. Publishing it breaks a peer on such a build: a
manifest naming a kind it does not know is unreadable to a build without the
client half of §4.5, and a setting it does not sync shows as kept for a newer
version. So data of that kind waits, per store, until every attached device
says it can read it.

**Capabilities.** A capability is a name (`glossary.v1`) for a set of record
kinds and settings keys (exact keys, or every key under a prefix such as
`program_template:`, an exact key winning over a prefix and a longer prefix
over a shorter one; #2337), and of `glossaryEntry` records by the entry's `kind`
(#1023): an entry of a kind gated on a capability of its own waits for that
one, and any other entry for its record kind's. A settings key may also wait
for a second capability while its value holds a given top-level field
(#2342): the record then waits for both, and is held back while either is
closed; the same key without the field waits for its key's capability alone. A build advertises the
capabilities it fully supports, sync included. Named rather than numbered, so
features may ship or be backported in any order.

**Advertising.** Each device writes one settings record,
`sync_capabilities:<deviceId>`, whose value is
`{"capabilities": [<sorted names>]}`. It is an ordinary `shareable` setting,
classified by prefix, and it is never itself gated. A device writes only its
own, before the snapshot of each pass, and only when the stored one is missing
or lists something else, so an unchanged record is never re-stamped. A
rewrite is stamped strictly after the stored record's `updatedAt` (the later of
the clock and that stamp plus one second, the stored precision), because a peer
that holds the old record and finds the new one at an equal `updatedAt` takes
neither and queues a conflict for the user (§6.3), and the capability stays
closed meanwhile (#2528). A stored stamp beyond the quarantine window (§6.9)
is not stepped past: the rewrite takes the clock, as every device holds such a
record out anyway. A build
that advertises nothing writes none. The prefix is excluded from backups: only
its own device may write the record, and a restore would delete the others' or
re-stamp them over their owners'. A build since v0.7.0 that does not know the
key keeps it whole (§6.7) and shows the informational kept-for-a-newer-version
notice; an older build reports it as a malformed record. Decided by Isaac
(maintainer) as an accepted consequence of advertising this way (#709
consolidated spec, decision 13).
On detach every capability record is erased, not tombstoned: each names a
device of the store being left, and a tombstone would carry those device IDs
to the next store, as keeping this device's own ID would (§3.3). Removing a
device under *Other devices* (§3.3) is the one write of another device's
record: once the server has deleted that device's manifest, the device that
removed it tombstones the removed device's record if it holds one, and the
tombstone syncs, so every device that holds it drops it. A removed device that
is still attached, or that pairs again under the same ID, finds its record
missing on the pass after the tombstone reaches it (its record is written
before the pull) and writes it afresh; until then its peers hold back the data
it gates and name it in the held-back notice, and nothing is lost. Decided by Isaac
(maintainer), 2026-10-15. Nothing else removes a capability record: the record
of an old device ID after a detach and re-attach stays and is republished by
the devices that hold it, counting for nothing in the gate.

**The gate.** A capability is open on a device, for a pass, only when its own
build advertises it **and** every other device in that pass's store device
list (§7.1) has a capability record listing it. A device with no record, or a
malformed one, holds every capability closed. A record of a device the list no
longer names counts for nothing. The records read are the synced settings as
they stand after the pass's pull.

**Holding back.** While a capability is closed, every record of a kind, key or
entry kind gated on it, tombstones included, is left out of the device's
**publication** only: set to no candidate, as the import filter does, so it is
not in the manifest and its blob is not uploaded. Absence from a manifest is
never a deletion (§4.5). The rows, and the merge's view of them, are untouched:
a local edit stays the newer copy, nothing is downloaded over it, and it
publishes on the first pass after the capability opens. The filter MUST be
applied where publications are built and MUST NOT be applied inside the
store's snapshot, because a fresh attach merges against the snapshot's
publication (§6.2). A row
hidden from the merge looks absent, so a peer's older copy is chosen for
download; in the reference client only the apply step's concurrency check
(§6.7) then stops it, as a deferred change raised again on every pass, so the
merge's view is the wrong place to filter even where it loses nothing. A row
held back is still recorded as published with the manifest's own records (a
fresh attach records it before its blob upload, so a failed upload cannot
leave it unprotected), so that a deletion made while it waits keeps its
tombstone: a row never named by a publication may be hard-deleted without one,
which would lose a deletion the gate is only postponing. It follows that a
gated row created and deleted while the gate is closed, never having left the
device, is still published as a tombstone once the gate opens, and a tombstone
blob carries its body (§4.3): over-marking, as §3.1 and §6.3 step 8 accept
elsewhere, within the data's own `shareable` class. Receiving is never gated: a
device applies a gated kind whenever a peer publishes it. The gate is evaluated
on every pass, so it closes again when a device without the capability
attaches.

**Self-contained data.** No record of an ungated kind or key may hold a
*hard* reference to a record of a gated one, because the referring record
publishes while what it refers to is held back, and a peer would receive a
dangling reference. A capability's records may refer to each other and to
ungated records. #709's data meets this: a compound expands into ordinary
figures when a dance is saved, and the expanded figures record no origin.

A *soft* reference is permitted (#1023; decided by Isaac, maintainer, in
planning). The referring data carries everything needed to show it without
the referent: its own fallback. A device that lacks the referent, or holds it
only as a tombstone, shows the fallback, and never refuses, drops or rewrites
the referring data for want of it. A soft reference is not a citation in
§6.8's sense: the referent's deletion never waits on it.

**Reporting.** A device holding data back raises `withheldAwaitingDevices` once
per device holding a capability closed, naming that device as the peer and
every such capability that held something back this pass. It is
shown per device, by its tag, as information: nothing is lost, and the remedy
is updating or removing that device. A capability that is closed only because
this build does not advertise it has no device to name and raises no report,
however much it holds back: the user is told of nothing, and the data stays
on the device without a notice until the build advertises the capability.

**What it cannot see.** The store's device list names only devices that have
published a manifest (§7.1), and a build without §4.5's client half cannot
finish a fresh attach to a store whose peers publish a kind it does not know
(§6.2: every peer manifest must be readable). So a device on such a build
cannot join a store once the gate has opened, and the gate never sees it.
Decided by Isaac (maintainer) in planning as accepted, with a warning in the
pairing screens (#709 consolidated spec, decision 13): the pairing screen says so, on
both its paths, while the build advertises any capability. There is no
timeout: a device that never updates keeps the gate closed until it is
removed.

**Rollout.** The first pass of a build that advertises a capability finds
every other device without it: on a build from before the capability gate it
has written no capability record, and on a later build its record does not list
this capability. Either reads as closed (*The gate*), and the device is named in
a held-back notice, when the pass holds something back, until it updates. That
is the expected state of every existing store, not a fault, and it is the case
a build that advertises a capability is most likely to get wrong: a gate tested
only with its peers' records already seeded can hold everything back for ever,
or release it too early, and pass every test. So a change that first advertises
a capability should ship a test of this case against
`SyncCapabilityPolicy.build` itself, not a hand-built policy, which would go on
passing if the shipped one changed. With every other device in the store
lacking a record, or holding one that does not list the capability, it should
show that the capability's records are left out of the manifest and their blobs
not uploaded, that the rows are recorded as published, that each such device is
named once, and that the records publish once every device lists the
capability. This requirement and its wording are a proposal of the change that
added it; the maintainer approved the documentation and the test, not the
rule. The reference client's test is `rollout: beside peers that have not
written a capability record yet…` in the `the capability gate (#709)` group of
`app/test/sync/sync_coordinator_test.dart`, with the group `the shipped policy`
in `packages/compendium_core/test/sync/sync_capabilities_test.dart`.

**`glossary.v1`.** The first capability. It gates the `glossaryEntry` and
`figureNote` kinds and the `show_custom_figures` and `compound_shorthands`
settings (#709). The reference client advertises it from the change that
syncs the two kinds (#1776); before that change it gated the two settings
without advertising the capability, so they stayed on their device, with no
notice, as `glossary.v2`'s did until #1023 was complete.

**`glossary.v2`.** Gates `glossaryEntry` records whose entry kind is `term` or
`customFigure`, the user's own terms and figures (#1023), tombstones included:
a tombstone blob carries its body, so its kind. An entry of any other kind,
`compound` and kinds the build does not know included, stays on `glossary.v1`.
A build that knows only `glossary.v1` would read such an entry as one it cannot
use. It also gates the `user_figure_shorthands` setting, the shorthands for
those figures, which a peer that cannot read the figures has no use for. The
reference client advertises it from the change that completes #1023; before
that change it gated them without advertising the capability, so they were
held back on every pass with no notice. That change is subject to *Rollout*:
a device on a build that lists only `glossary.v1` holds `glossary.v2` closed and
is named for it, while what `glossary.v1` gates publishes past it.

**`programTemplates.v1`.** Gates the program templates (#2337): every
settings key under the `program_template:` prefix (one key per template), and
the exact keys `program_template_order` and `program_template_default`,
tombstones included. A build without it knows only the single
`default_starting_program` setting, which stays ungated and is no longer
written. The reference client advertises it from the change that adds
templates, so it is subject to *Rollout*: a device on a build that lists only
the glossary capabilities holds it closed and is named for it. The server
validates the prefix and both exact keys through the registry it is built
from, so it MUST be deployed before the first client build that advertises
`programTemplates.v1` (§7.2).
Until a device's first change to its templates, it shows the legacy Starting
program as the first template without writing anything, and copies it into
`program_template:starting_program` (with the default and order keys) at that
change, stamped like the change. A device that has not yet synced therefore
writes nothing merely by opening a screen that could overwrite, or bring back,
what a peer already did with the copy.

A template that carries event rules (#2342: a non-empty `eventRuleIds` in its
value, which is then template version 3) also waits for `eventRules.v1`,
tombstones included while their body carries such a value. Its rule ids name
`eventRule` records, which a peer without event rules could not hold, and a
build without them reads a version 3 value as unreadable: it skips the
template, and would drop it from a backup it restores. So such a peer keeps
the template's previous value until it updates, and is named for
`eventRules.v1` in the held-back notice, while templates without rules publish
past it. The cost: if such a peer edits its older copy of the template
meanwhile, that edit is the newer one and wins, as any settings edit does, so
the rules are lost on every device, as an edit to the template's name or
slots made on the device holding them back would be. The rule ids joined
templates before either capability shipped, so the capability is not bumped
for them (one capability per feature); that holds only while no release
carries `eventRules.v1` without them.

**`savedSearches.v1`.** Gates every settings key that starts with
`saved_search:`, tombstones included: one saved search is one setting record
(#2325, amended 2026-11-23). A build that does not know the prefix keeps such a
record whole (ADR-004) but cannot read its search, so they wait for every device
to advertise the capability. Like `programTemplates.v1`, it gates a settings **prefix**: a gated key that is
not an exact entry matches the longest gated prefix it starts with, as the
registry's classification does, and an exact key still wins. The reference client gated the prefix from the change that added
storage for saved searches, before anything could create one, and advertises
the capability from the change that completes the feature, saving and using
them in the Collection
(amended 2026-11-24), as `glossary.v2` was gated before #1023 was complete. So
it is subject to *Rollout*: a device on a build that lists every other
capability but this one holds it closed and is named for it, while what the
others gate publishes past it. Because the server validates the prefix through
the registry it is built from, the server MUST be deployed before the first
client build that advertises `savedSearches.v1` (see **Server**, below, and
§7.2). Saved searches reach a peer on a build that predates the prefix as unknown,
retained records, which is why the gate exists. Deleting one is a tombstone that
keeps its value until the record is purged, so a held-back deletion is published
once the gate opens, as any gated tombstone is.

**`suggestions.v1`.** Gates the Suggestions settings (#2343): the exact keys
`suggestions_enabled`, `suggestion_settings` and, from #2348,
`suggestions_in_perform_swap`, tombstones included. A build without it has
none of these settings and nothing that reads them. A peer on a build that
advertises `suggestions.v1` from before #2348 keeps
`suggestions_in_perform_swap` as an unknown, retained setting that changes
nothing there: the capability is not bumped for a key whose only reader is an
optional ordering. The reference
client advertises it from the change that adds them, so it is subject to
*Rollout*: a device on a build that lists only the glossary capabilities and
`programTemplates.v1` holds it closed and is named for it, while what those
gate publishes past it. `suggestion_settings` carries its own `version`; a
build that reads a newer one keeps it unchanged (see
[suggestions.md](suggestions.md#stored-settings)), so the capability is not
bumped for a change the version field covers. The server validates the three
keys through the registry it is built from, so it MUST be deployed before the
first client build that advertises `suggestions.v1` (§7.2).

**`performSwap.v1`.** Gates Perform's **Swap a dance** defaults (#2346): the
exact key `perform_swap_defaults`, tombstones included. A build without it has
no swap sheet and nothing that reads the key. The reference client advertises
it from the change that adds the swap sheet, so it is subject to *Rollout*: a
device on a build that lists the glossary capabilities, `programTemplates.v1`
and `suggestions.v1` but not this one holds it closed and is named for it,
while what those gate publishes past it. The value carries its own `version`;
a build that reads a newer one keeps it unchanged and its settings editor does
not overwrite it, so the capability is not bumped for a change the version
field covers. The server validates the key through the registry it is built
from, so it MUST be deployed before the first client build that advertises
`performSwap.v1` (§7.2).

**`eventRules.v1`.** Gates every `eventRule` record, tombstones included, and
the exact settings keys `event_rules_enabled`, the Experimental toggle (#2340),
`event_rule_order`, the rule picker's **Rule order** (`manual` or
`mostUsed`, #2341), and `event_rules_check_perform_swap`, whether Perform's
swap sheet checks the rules (#2347). Neither of the last two took a capability of its
own: each joined this one while it was unreleased (one capability per
feature; #2347 asks for its key to be gated with #2340's capability), and a
build without event rules has no picker to order and no rules to check.
**Most used** is derived from the programs' `eventRuleIds` on each device and
never sent.
A build without it has no `event_rules` table, so it could only keep such a
record whole, without a manager to edit it or a builder to check it. A
program's `eventRuleIds` are not gated: they are a top-level field of the
`program` record, which a build that does not know it keeps verbatim (§6.7).
A program template that carries rules waits for this capability as well as
`programTemplates.v1` (#2342; see that capability, above).
The reference client advertises it from the change that adds event rules, so
it is subject to *Rollout*: a device on a build that lists every other
capability but this one holds it closed and is named for it, while what the
others gate publishes past it. Because the server validates record kinds
through the registry it is built from, the server MUST be deployed before the
first client build that advertises `eventRules.v1` (§7.2). A rule's quantifier
and scope are stored names, so a new quantifier or scope is kept by a build
that does not know it (see §4.3) and does not bump the capability.

**`weekendsAndSeries.v1`.** Gates the exact settings key
`weekends_and_series_enabled`, the Experimental **Weekends and series** toggle
(#2349), tombstones included. A build without it has no combined view of
several programs and nothing that reads the key. Nothing else of the feature
is stored or synced: the programs a caller selects and the combined view are
session state. The reference client advertises it from the change that adds
the combined view, so it is subject to *Rollout*: a device on a build that
lists every other capability but this one holds it closed and is named for it,
while what the others gate publishes past it. The server validates settings
keys through the registry it is built from, so it MUST be deployed before the
first client build that advertises `weekendsAndSeries.v1` (§7.2).

**`wordingLessons.v1`.** Gates every settings key that starts with
`wording_lesson:`, tombstones included: one lesson, a line the user explained to
the app and the figures it means, is one setting record
([ADR-015](../adr/015-learning-a-callers-wordings.md) §6, added 2026-12-30). It
also gates `keep_bracketed_remarks` (added 2026-12-31), whether the user keeps the
words in brackets that end a line as a note, which only matters with lessons, and
every key that starts with `wording_lesson_used:` (added 2026-12-31): the date a
lesson last read a line, one record per lesson, which a client writes at most once a
week. It is apart from the lesson so that a use on one device can't win over a
correction made on another. A
build that does not know the prefix keeps such a record whole (ADR-004) but
reads no line with it, so they wait for every device to advertise the
capability. Two devices that each explain the same line while offline hold two
records, each with its own id. The one explained later is used on every device,
as its value says when that was; the other goes when the line is explained again
or the later one is deleted. The reference client gated the prefix from the
change that added storage for lessons, before anything could make one, and
advertises the capability from the change that lets a user explain a line, so it
is subject to *Rollout*: a device on a build that lists every other capability
but this one holds it closed and is named for it, while what the others gate
publishes past it. The server validates the prefix through the registry it is
built from, so it MUST be deployed, with both prefixes and `keep_bracketed_remarks`,
before the first client build that advertises `wordingLessons.v1` and has them
(§7.2). A server that was deployed with the first prefix alone refuses the
other records.

**Server.** The server needs no code for the gate. It validates settings keys
and record kinds through the registry it is built from, so it MUST be deployed
before any client emits the capability prefix, a gated key or a gated kind
(§7.2, "Deployment ordering"). The gate does not protect an older server: it
waits for devices, and the server is not one, so a gated key or kind is sent
to an older server as soon as every device advertises the capability. Nor is the rule limited to
gated keys. A new shareable settings key that no capability gates (for
example `last_used_dance_form`, `undo_prompt_seconds`, `show_program_pay` or
`custom_dialects_ecd`), and a new field on an existing record kind (a dance's
`meter` or a program's `startMinute`), are sent from the first pass that
writes them, and an older server refuses them the same way. So the server
MUST be deployed before the first client build whose registry adds any
shareable key, key prefix, field or record kind, or that writes an existing
field as another JSON type.

## 7. Server conformance

### 7.1 Storage

```
data/
  athenaeum.sqlite      stores, devices, blob refcounts, quota, activity
  athenaeum-break-glass.sqlite
                        separately retained break-glass access records
  athenaeum-diagnostics.sqlite
                        bounded operational diagnostic events
  blobs/<id_key>/<epoch>/<aa>/<bb>/<hash>
```

The `<epoch>` segment is required, for the reason given under *Epoch* below: it
is what stops a late deletion of a reaped or wiped store removing blobs
uploaded into its successor.

`{deviceId}` MUST match `^[A-Za-z0-9_-]{1,64}$`, validated before it is used as
a database key or any part of a filesystem path, on `GET`, `PUT` and `DELETE
/v1/manifests/{deviceId}`. §7.1 stores manifests as rows, where an unvalidated
segment is contained by parameter binding — but the ADR sketches the same data
as `<idKey>/devices/<deviceId>.json`, and under that shape an unvalidated
segment gives any holder of a sync ID an arbitrary file write. The rule is
stated here so that it does not depend on which storage shape an implementation
chooses.

Every path that turns a **caller-supplied** hash into a filesystem path MUST
validate it against `^[0-9a-f]{64}$` before touching the filesystem: `GET`,
`PUT`, and every hash in a `POST /v1/blobs/missing` body. Blobs have no `DELETE`
endpoint — removal is GC (§7.3) — but the sweep MUST apply the same check to
values read back from the database, so a row written before this rule cannot
escape it.

```sql
CREATE TABLE stores (
  id_key      TEXT PRIMARY KEY,
  epoch       TEXT NOT NULL,
  created_at  INTEGER NOT NULL,
  last_seen   INTEGER NOT NULL,
  bytes_used  INTEGER NOT NULL
);
CREATE TABLE manifests (
  id_key TEXT NOT NULL, epoch TEXT NOT NULL, device_id TEXT NOT NULL,
  etag TEXT NOT NULL, written_at INTEGER NOT NULL, body BLOB NOT NULL,
  PRIMARY KEY (id_key, epoch, device_id)
);
CREATE TABLE blob_refs (
  id_key TEXT NOT NULL, epoch TEXT NOT NULL, hash TEXT NOT NULL,
  size INTEGER NOT NULL, uploaded_at INTEGER NOT NULL,
  PRIMARY KEY (id_key, epoch, hash)
);
-- The blob hashes each stored manifest names, and the manifest etag they
-- were read from (§7.3).
CREATE TABLE manifest_refs (
  id_key TEXT NOT NULL, epoch TEXT NOT NULL, device_id TEXT NOT NULL,
  hash TEXT NOT NULL,
  PRIMARY KEY (id_key, epoch, device_id, hash)
);
CREATE INDEX manifest_refs_hash_idx ON manifest_refs (id_key, epoch, hash);
CREATE TABLE indexed_manifests (
  id_key TEXT NOT NULL, epoch TEXT NOT NULL, device_id TEXT NOT NULL,
  etag TEXT NOT NULL,
  PRIMARY KEY (id_key, epoch, device_id)
);
-- Sync IDs the operator has suspended (§7.6).
CREATE TABLE suspended_stores (
  number       INTEGER PRIMARY KEY AUTOINCREMENT,
  id_key       TEXT NOT NULL UNIQUE,
  suspended_at INTEGER NOT NULL
);
```

Blobs MUST be namespaced per store **and per epoch**, on disk as well as in
`blob_refs`; the `epoch` columns above are that namespacing in the database, and
the rule below states why the epoch half is load-bearing. Cross-store
deduplication is a privacy leak and MUST NOT be implemented. The `<id_key>`
segment in the layout above is what makes that true physically: without it, two
stores holding a byte-identical blob — trivially common for a shared program, a
tag name, or the same distributed dance — resolve to one file, which *is*
cross-store deduplication however the database is keyed. GC and `DELETE
/v1/store` (§7.3) MUST operate strictly within one store's own subtree, and with
a shared file they cannot: collecting when the first store's reference goes
destroys bytes another store still references, and collecting only when no store
references the hash is the forbidden deduplication and leaves a wiped store's
content on disk, against the promise §7.3 makes for `DELETE`. The cost of
namespacing is one copy per store of a blob that would otherwise be shared,
which the 250 MB per-store cap already bounds.

The server MUST NOT merge, lock, or interpret record content beyond §7.2.

**Epoch.** The epoch is **minted by the server** and by nothing else; a client
MUST NOT supply one on store creation. Only the server can mint it, because two
devices creating the same store concurrently would otherwise choose different
values and each treat the other as a reset.

The server MUST mint a **fresh** 128-bit random epoch on every store creation —
that is, on every `POST /v1/store` returning `201`: the first for an unknown
`id_key`, the next after `DELETE /v1/store`, and the next after the store was
reaped by the sweep (§7.3). A `POST` answered `409` MUST NOT mint one, because
the store it names already has an epoch its devices are holding. A fresh one
MUST NOT be derived from the sync ID, the `id_key` or a counter, and an epoch
MUST NOT be reused across incarnations of a store. This is the whole of the
reset-detection mechanism: a device compares the epoch at §6.3 step 1 and
fresh-attaches when it differs, so an implementation that reproduces an old
epoch after a wipe leaves every peer believing its baseline still describes the
store, and no device ever detects the reset.

Store creation MUST be atomic on the `stores` primary key. Exactly one
concurrent creator receives `201`, and every other receives `409` (§5.2)
**without minting an epoch**. All of them then observe the winner's epoch
through `GET /v1/store`.

*Amended 2026-09-22: this rule used to have the losing creator receive the
winning row instead of minting one, which predates §5.2's `GET`/`POST` split.
Handing the loser a row would stop `409` counting as a failed resolution under
§5.4 and reopen the store-existence oracle that split closes. The property that
mattered — concurrent creators MUST all end up on one epoch, never two — is
unchanged; only the mechanism was wrong.*

**Stored content MUST be namespaced by epoch, not by `id_key` alone.** The
`id_key` is `HMAC-SHA256(pepper, syncID)` of an unchanging sync ID, so it is
identical across every incarnation of a store, and a layout that keys blobs and
manifests on it alone **reuses the same physical paths after every reset**.
Atomic creation of the `stores` row does not make the destruction of that
content atomic with it. A `DELETE /v1/store`, or a sweep reaping the store
(§7.3), can still be removing blobs when a concurrent `POST /v1/store` mints the next epoch
and a device begins uploading into it — and the removal, walking paths it
enumerated before the reset, deletes blobs belonging to the new incarnation. The
interleaving needs no adversarial timing: the two creation cases named above are
precisely "the next `POST` after `DELETE`" and "the next `POST` after the
sweep", so the specification already lists the sequence as ordinary.

Namespacing by epoch removes the race by construction rather than by ordering,
which is what keeps §7's central property intact — the server takes no locks
and serialises nothing. Nothing is shared across incarnations in any case: a
reset forces every device to fresh-attach and re-upload, so a blob under the
old epoch has no reader. Reclaiming a superseded epoch's subtree is therefore
an unordered background job that can never touch live content. Requiring
per-store serialisation across deletion and recreation instead would answer the
same defect by introducing the locking the ADR names as a property it does not
have.

`409` has exactly two sources and they do not mean the same thing. `PUT
/v1/manifests/{deviceId}` returns it where the manifest body's `epoch` (§4.5)
does not equal the store's current epoch; the server MUST reject that request
and MUST NOT store the manifest. `POST /v1/store` returns it against an `id_key`
that already has a store (§5.2), and that one MUST NOT mint an epoch or disturb
the existing store. Only the first means *the store was reset under you*, and
only the first is a fresh-attach trigger (§6.2 step 3). No other endpoint emits
`409`: blob uploads are content-addressed and store-scoped, so a blob written
under a stale epoch is left unreferenced and is collected by §7.3 once its grace
period lapses, rather than being rejected.

### 7.2 Allow-list validation

The server MUST reject (`422`) any blob carrying a key not classified
`shareable` for its kind. The allow-list MUST be **generated** from the registry
and §3.3's name mapping, and proven by test — an untested hand-written list
drifts and is worse than useless.

This is a second line of defence. The client serialiser is the control, and
neither is sufficient alone.

**Only whole records are stored (amended 2026-12-23).** The server MUST reject
(`422`), on both upload routes, any blob that is not one whole record. A record
is a JSON object with exactly the envelope keys of §4.3, where:

- `v` is an integer of 1 or more, `kind` is one the server knows, and `id` is
  non-empty text;
- `updatedAt` and `existenceAt`, and `deletedAt` unless null, are UTC times to
  the second, spelled as §4.3 shows;
- `body` is an object whose `id` is the envelope's or, for a setting, one with
  a `value`;
- every value in `body`, which may leave out keys an older client does not
  write, is null or of the JSON type its path is declared with
  in the wire mapping (`SyncWireType` in `wire_mapping.dart`).

Before this, a blob that did not look like a record was stored unread, so a
store could hold any file. The maintainer asked for the change to keep unlawful
or malicious content off the server. What it does not do is judge text: a free
text field still holds whatever its author typed, encoded data included, up to
the blob cap (§5.4). Nor does it require canonical bytes (§4.1), so spacing
between keys and a number's digits can carry data too: a `v` bump changes the
canonical form, and a server must not refuse a blob for its `v`. Nor are types
checked inside a dance's `figures`,
`formation.fields` or a setting's `value`, whose shape the mapping does not
describe. A blob stored before the server enforced this is still served and is
collected under §7.3 like any other.

**Deployment ordering.** Because that allow-list is generated from the client's
registry and lives on the server, **the server MUST be deployed before any
client emits a new `shareable` field, settings key or key prefix, or a new
record kind, or writes an existing field as another JSON type** (§6.15,
"Server"). Adding any of them does not bump `v` (§4.1 bumps only for a canonicalisation change), so nothing in the
wire format signals the difference: a client shipping ahead of the server gets
`422` on every affected blob, and `422` MUST be surfaced to the user and MUST
NOT be retried (§5.3). This ordering constraint is load-bearing for every
future vocabulary change and is the one part of the design a client-side
revision cannot absorb on its own.

**Unknown envelope `v`.** The server MUST apply the checks above regardless of
the value of `v`, and MUST NOT reject a blob solely because `v` is unknown to it —
`v` is for the client, which refuses an unknown value rather than guessing
(§4.3). Rejecting it server-side would force a server-first rollout for every
wire bump, including bumps that do not touch the key vocabulary. A future `v`
that changes the envelope or body *structure* enough that those checks no longer
apply is the exception, and MUST be deployed server-first for the same reason a
new field is.

**Manifests are the exception, and a manifest change is always server-first.**
The blob tolerance above MUST NOT be extended to manifests. The server MUST
reject (`400`) a manifest whose `v` it does not know, and MUST reject (`400`) a
manifest carrying any top-level key outside `v`, `deviceId`, `epoch`,
`writtenAt` and `records` (§4.5). Consequently **any** change to the manifest
envelope — a `v` bump, an added key, a removed key — MUST be deployed to the
server before any client emits it, exactly as a new `shareable` field must be.

The asymmetry is not an inconsistency: the server checks a blob's shape and
types but acts on nothing in it, while it *acts on* a manifest. §7.3 reads `records` to decide which blobs are
reachable, so a tolerant server accepting a manifest whose `records` shape it
does not understand would find no references in it and would collect live blobs
once the grace window elapsed. Tolerating an unknown `v` loses nothing on a
blob the server only checks and stores; on a manifest it is silent data loss on
the server's own schedule.
Clients refuse an unknown manifest `v` too, so a manifest change is a
coordinated break in both directions either way, and nothing is bought by
loosening one end of it.

**An unreleased `v`.** A wire-version bump that no release carries yet is
amended rather than bumped again: a further envelope or canonicalisation change
joins it. A server image built after the bump already enforces it (the server
validates manifests with the client's codec), so a server deployed in between
is redeployed before any client emits the amended form, under the rule above.
Blobs and manifests written from source at the earlier form of an unreleased
`v` are development data. A store holding them is recreated, never
interpreted. (Contributor process: the maintainer's direction of 2026-10-13,
recorded in the description of #1752; CONTRIBUTING.md, "Versioned
formats".)

### 7.3 TTL and garbage collection

A sweeper runs hourly:

```sql
DELETE FROM stores WHERE last_seen < (now - 30 days);
```

then cascades manifests, blob refs and blob files. A suspended store is exempt
from the sweep and from every collection below (§7.6). `last_seen` is refreshed by
any request that resolves the store, making this a rolling TTL on activity.
*Amended 2026-11-11: wording only ("any authenticated request"), following the
maintainer's decision quoted at §6.14 item 2; the rule is unchanged.*

A blob is reachable while any manifest for its store references it. After each
manifest `PUT`, and during the sweep, unreferenced blobs for that store are
deleted — **except** that a blob whose `uploaded_at` is within the last **24
hours** MUST NOT be collected, whether or not any manifest references it. A
recent upload is a temporary GC root.

A manifest references a blob when its hash appears as a value under
`records.<kind>.<id>`. The server reads those values once, when the manifest is
written, into `manifest_refs` (§7.1), in the same transaction as the manifest
row, and deletes them with it. GC is then one indexed query for stale
`blob_refs` rows that no `manifest_refs` row names, and decodes no manifest
body the index covers. GC holds the database write lock on a single-isolate server, so decoding
every body (up to 250 MB per store) on every `PUT` let one store stall every
other (#1910). `indexed_manifests` records which etag each device's rows were
read from. A manifest without a current row — stored before the index existed,
or written by an earlier server image after a rollback — is indexed at startup,
and until then GC reads its body as before. A body that does not decode stays
unindexed; GC reading it fails without collecting anything in that epoch, as it
did before the index existed.

Without that exemption the specified GC deletes live data, because every upload
passes through a window in which no manifest names it: the client applies inbound
records, uploads the final manifest's blobs at §6.3 step 7, and publishes its
manifest at step 8. Device A `PUT`s a blob; before A's manifest
lands, device B `PUT`s its own manifest, which triggers store-scoped GC; A's
blob is unreferenced and is deleted, and A then publishes a manifest naming a
blob the store no longer holds. The hourly sweep firing in the same window
reproduces it with a single device.

24 hours is chosen against the window it protects, not tuned: steps 5 through 8
are one pass, bounded by request timeouts, so the exposure is seconds to
minutes and the margin is three orders of magnitude. The cost of being generous
is bounded twice over — by the 250 MB store cap, and by the fact that an
abandoned upload is *reused* rather than duplicated, since step 7's
`POST /v1/blobs/missing` reports it present. An age bound is preferred to an
upload session or a client-declared intent because it keeps the server free of
per-client state and needs no new endpoint, which is the property §7's
architecture is built on.

A pass that stalls for longer than the grace period and then publishes will
name a collected blob. That is not silently wrong: peers skip and report the
record (§6.7), and the origin re-uploads it on the first pass that asks
`blobs/missing` about it again — the next pass that publishes a changed
manifest without relying on its last one, and at the latest the first after
§6.3 step 8's refresh interval. The server is deliberately **not** required to reject a
manifest naming a blob it lacks — that would make manifest `PUT` referentially
interpret its own body, which §7.1 forbids, to catch a case the client already
self-heals.

**`DELETE /v1/store` is the one exception, and MUST delete unconditionally,
unless the ID is suspended, when it is refused (§7.6).** It
removes the store's blobs, manifests and rows immediately, grace window or not.
The window exists to protect a blob whose manifest has not landed *yet*; a wiped
store has no manifest coming, so retaining bytes there protects nothing and
breaks a promise the user was given explicitly. §5.3 tells the client that
`DELETE` is the one remedy that acts at once, which is only true if this says
so — the grace rule above is scoped to the manifest `PUT` and the sweep, and a
server reading it as universal would leave a wiped store's contents on disk for
a day while reporting success.

On startup, the server MUST reconcile final blob files and temporary upload
artifacts in the prescribed
`blobs/<id_key>/<epoch>/<aa>/<bb>/<hash>` layout into the durable blob-deletion
queue before retrying cleanup. Final files are queued when they have no matching
`blob_refs` row; temporary artifacts are queued regardless, because no upload is
active during startup. This covers process crashes before or after a blob rename,
so an orphan cannot escape later TTL or wipe cleanup.

**Ordinary logs are in scope for both retention promises.** The server, and any
proxy in front of it, MUST NOT log blob bodies, manifest bodies, or decoded
record content, at any level, including debug. Error paths — `400`, `422`, and
any handler that reports a rejected body — MUST log the `id_key` and the blob
hash only, never the offending body. Any diagnostic log that can contain
store-derived data MUST carry a stated bounded retention, and that retention
MUST be disclosed alongside §7.4's.

**A request path contains a device identifier, and ordinary access logs record
request paths.** `GET`, `PUT` and `DELETE /v1/manifests/{deviceId}` therefore
put a `protocolIdentifier` (§3.3) into the default log line of every common
server and proxy, without anyone deciding to log it. That identifier is
linkable: it correlates every request one attachment ever makes, alongside
whatever else the format records. So either the `{deviceId}` segment MUST be
redacted before the line is written, or the log MUST carry a bounded retention
stated and disclosed on the same terms as §7.4's. An operator who does neither
holds an indefinite per-attachment request history while passing every other
test in §9.

The sync ID is governed more strictly and separately: §7.5 requirement 4 forbids
writing it to any log at all, and §5.1 keeps it out of URLs precisely so that
this paragraph's hazard cannot apply to it.

This is stated because logs sit outside every mechanism the rest of this section
builds. They are not in `blob_refs`, so the sweep never reaps them; they are not
under the store, so `DELETE /v1/store` does not remove them. A single debug
statement or a proxy configured to capture bodies therefore defeats both
"nothing we host survives 30 days of disuse" and "a wipe removes everything
under the sync ID" — silently, with the server passing every other conformance
test in §9. An operator cannot infer the rule from the promises, because the
promises are stated over the store and the log is not part of it.

### 7.4 Break-glass access log

Break-glass access MUST write to a **separate database** holding exactly two
tables. `break_glass_access` has one row per access:

| Column | Retention |
| --- | --- |
| `id_key` | Derived sync storage path: `HMAC-SHA256(pepper, syncID)`, never plaintext. Nulled after 30 days. |
| `accessed_at` | Retained. |

`break_glass_reads` names what that access requested, one row per item: one
device's manifest or one blob. It is written before the lookup, so a request
for a store or item that does not exist is recorded too. It never holds the
item's content.

| Column | Retention |
| --- | --- |
| `kind` | `manifest` or `blob`. Retained. |
| `id_key` | As above. Nulled after 30 days. |
| `epoch` | The store epoch requested; when none is, the current epoch, recorded after the lookup and before any read (null if the store is not found). Nulled with `id_key`. |
| `device_id` | The device whose manifest was read; null for a blob. Nulled with `id_key`. |
| `hash` | The blob read; null for a manifest. Nulled with `id_key`, because a content hash can confirm a guessed record. |
| `accessed_at` | Retained. |

Both rows MUST be written, in one transaction, before the store is looked up
or any byte is read, and a failure to write them MUST abort the access. All
content reads go through this command; there is no other audited path to a
manifest or a blob.

Separate so that reaping a store cannot destroy evidence of access to it. Its
retention is therefore not the 30-day disuse TTL and MUST be stated in the
privacy policy.

The break-glass command is a read, run as a second process against the live
volume. It opens the store database read-only and performs none of the startup
work of §7.3 (schema and index creation, manifest indexing, orphan-blob
reconcile, pending-deletion retry), which assume no other process is writing;
only the break-glass log database is opened for writing. When no epoch is
requested, the command records the store's current epoch on the read row after
the lookup and before reading, and aborts if it cannot. The server's own
connection waits a short, bounded time (250 ms) for a competing writer rather
than failing at once, and no longer, because a wait stalls every request on a
single-isolate server (#1917).

### 7.5 Deployment

The server MAY terminate TLS itself, but the reference deployment does not: TLS
terminates at a reverse proxy and the server binds a loopback address only. See
ADR-004, *TLS and deployment*, for why — the reason is certificate renewal, not
issuance.

Where a proxy is used, it is part of the conforming implementation and MUST
satisfy all six of the following. Each has been chosen because the default
behaviour of at least one common proxy violates it.

| # | Requirement | Why it is not automatic |
| --- | --- | --- |
| 1 | The `Authorization` request header MUST reach the server unmodified. | It carries the sync ID (§5.1). A proxy that consumes it makes every request `401`. Apache needs `CGIPassAuth On` if the server is ever fronted by CGI/FPM. |
| 2 | Request bodies MUST be permitted to at least the manifest limit in §5.4 (16 MB). | Defaults are wrong in opposite directions: nginx's `client_max_body_size` is 1 MB and rejects valid manifests; Apache's `LimitRequestBody` defaults to 1 GiB (unlimited before 2.4.54), far above any limit here. Set it explicitly. |
| 3 | The proxy MUST NOT decompress request bodies. | §4 puts the decompression limit on the receiver, enforced streaming-abort style. Inflating at the proxy moves a security control to a component that does not implement it. |
| 4 | The sync ID MUST NOT be written to any log. | Common log formats omit headers, so this holds by default and is lost the moment someone adds `%{Authorization}i` or `$http_authorization` to a debug format. §5.1 keeps the ID out of URLs for the same reason. |
| 5 | The public listener MUST NOT serve `/v1` over plaintext HTTP. A plaintext request to `/v1` MUST be **refused**, never proxied and never redirected; other paths MAY redirect. The `https` origin SHOULD send `Strict-Transport-Security` with a `max-age` of at least six months, as browser-only defence in depth. | A vhost that owns `:80` for ACME HTTP-01 (which the reference deployment does — see ADR-004) will serve whatever its configuration reaches, and a `ProxyPass` written outside a vhost, or copied into both, silently exposes the API on both ports. Nothing in the response distinguishes the two. |
| 6 | The **per-IP** rate limit MUST be enforced against the real client address (for IPv6, its /64; §5.4) — either by the proxy itself, or by the server reading a client-IP header the proxy is required to set. If the header route is taken, the proxy MUST **overwrite** any inbound value rather than append to it, and the server MUST accept the header only when the socket peer is loopback and MUST ignore it otherwise. | The server binds loopback, so its socket peer is the proxy on every request. A server that rate-limits by socket peer puts every user on earth in one bucket, and one active device can exhaust the limit for everybody. A server that trusts a forwarding header without the two conditions above is strictly worse than having no limit: an attacker sets a different value on every request and buys unlimited guesses against the small space §8 permits a user-chosen ID to occupy, while an honest shared-NAT user is still throttled. Keyed on the full IPv6 address, the limit would likewise bind nothing, since one client holds a /64 of them. |

A server behind a proxy that violates (1) or (2) is **not conforming**: it will
reject valid requests. Violations of (3), (4), (5) or (6) are not visible in
behaviour at all, which is why they are stated rather than left to deployment
taste.

**(6) is the one that silently deletes a working control.** The per-ID-hash
limit never engages against a guesser, who presents a different hash each time,
so the per-IP limit is the only one that sees a guessing campaign at all — and a
per-IP limit that degenerates to a single global bucket throttles honest users
while leaving a distributed attacker untouched. It does not weaken §8's bound,
which rests on identifier entropy alone and never rested on this limit; what it
costs is capacity and the visibility of an attack in progress. Nothing about
that failure is observable: the limiter is present, configured and firing, and
it is simply counting the wrong thing. The reverse error is equally quiet, and
worse: trusting an attacker-supplied `X-Forwarded-For` turns the limiter into a
no-op for exactly the party it exists to stop, while continuing to throttle
ordinary users.

**(5) is the one this specification cannot rely on the client to cover.** Every
other transport rule here is enforced twice — §8 already requires a conforming
client to refuse a plaintext endpoint and to refuse a plaintext redirect hop —
but a server that answers on `:80` is reachable by things that are not
conforming clients: an older build, a `curl` in a support thread, a user who
typed the endpoint without a scheme into something that defaulted to `http`, or
a redirect from an unrelated site. The cost of one such request is not
proportionate to its likelihood. The sync ID is sent on every
request, and §8 records that it is simultaneously the store address and
the entire read, write and `DELETE` capability, with no accounts, no rotation
and no revocation — so a single plaintext request discloses it in full to
anything on the path, permanently and unrecoverably.

**What refusal buys is not the first disclosure, which is already unrecoverable
by the time the listener can respond at all.** The sync ID is on the wire in
the request; no status code recalls it. What refusal prevents is a *working*
plaintext sync — every subsequent request, on every subsequent run — and that
is the whole of the justification. This is also why `/v1` MUST be refused
rather than redirected, and the two are not interchangeable here — but not
because the redirect itself carries the sync ID onward. Scheme is part of an
origin, so an `http`→`https` redirect is a *cross-origin* hop, and both clients
named below strip `Authorization` across it: `dart:io`'s `HttpClient` copies no
sensitive header unless scheme, host and port all match (`_isSameOrigin`,
consulted from `shouldCopyHeaderOnRedirect` in `sdk/lib/_http/http_impl.dart`),
and `curl` extended its same-host check to cover port and protocol in 7.83.0,
the fix for CVE-2022-27776. Both facts are stated from those primary sources;
earlier drafts of this paragraph asserted the opposite of each, on secondary
ones.

The reason a redirect is unacceptable is that **whether it is harmless depends
on a client policy the operator cannot see.** A client that strips gets a `401`
on the retry and fails visibly. A client that retains — bespoke tooling and
non-app callers, since those fixes shipped in Dart 2.16 on 2022-02-03 and curl
7.83.0 on 2022-04-27, and no build of this app carrying sync predates either —
gets a sync that *works*, over a redirect, which is the outcome this
requirement exists to deny: nothing then surfaces the misconfiguration, so it
is never corrected, and every subsequent run repeats the plaintext request that
discloses the sync ID in full. Refusal produces the same visible failure for
every client whatever its header policy, and that uniformity is the point. A
deployment MUST NOT have to reason about which clients will reach it in order
to be safe. A redirect remains the right answer for other paths, which carry no
sync ID.

`Strict-Transport-Security` is listed as a SHOULD, and separately from the
refusal, because it protects a different population than the one above: HSTS is
a browser mechanism, and this app has no web target. `package:http` resolves to
`dart:io`'s `HttpClient` on all five supported platforms, which maintains no
HSTS store and performs no `http`→`https` upgrade, and `curl` honours HSTS only
when given an explicit `--hsts` file. So of the non-conforming callers
enumerated above, the header reaches none of them; it is worth sending for the
human who pastes the origin into a browser, and it MUST NOT be counted as part
of the guarantee that the MUSTs above provide.

This binds the deployment this project operates. It cannot bind a self-hoster
who reconfigures their own proxy, and no client-side rule can detect that they
did: a plaintext endpoint is refused by §8's entry validation, but an `https`
endpoint terminating at a proxy that *also* answers on `:80` looks identical
from the client. What protects a user of a third-party server is therefore §8's
client-side refusal, not this requirement, which is why both exist.

Beyond these, deployment is unconstrained. `localhost`/`127.0.0.1` waives TLS
(§8), which a self-hoster needs for **testing on one machine** and which does
not extend to a working self-hosted sync, and a non-default port is permitted
on a user-configured endpoint — though redirects are followed only to the
default port, so a server behind a non-default port MUST NOT rely on
redirects.

### 7.6 Suspension

The operator can suspend one sync ID, for content that must stop travelling but
must not be destroyed yet. `suspended_stores` holds the ID's `id_key`, the time,
and a number that names the row, and nothing else. The number is a counter that
is never reused, so the operator can lift a suspension or delete its store
without keeping the ID, and an old number cannot act on another store. An ID may be suspended whether or not it has a store.

While an ID is suspended:

- **Every request for it is refused with `403`**, before the store is looked up:
  `GET`, `POST` and `DELETE /v1/store` included, so nobody but the operator can
  change, delete or recreate the store. The body is the one a malformed ID gets.
  `403` is reused, rather than a new status added, because every released client
  already stops on it and tells the user. Refusals are charged to the client
  address's failure budget (§5.4), and do not refresh `last_seen`.
- **Every write MUST check again inside its own transaction, and every other
  request with a body once it has read it.** The operator's command is a second
  process, so a request authenticated before the suspension can still be waiting
  for its body. The sweep and the deletion retries check again in the same way.
  A response already being sent is not cut off.
- **Nothing the store holds is removed**: not by the 30-day sweep, not as an
  unreferenced blob, and not by a deletion queued earlier. It is kept until the
  operator lifts the suspension or deletes the store.

**Deleting a suspended store does not lift the suspension.** Its rows go at
once and its files through the ordinary cleanup, and the row in
`suspended_stores` stays until the operator lifts it, so the store cannot be
recreated from a device that still has its own copy.

Lifting restores ordinary service. It sets a kept store's `last_seen` to the
current time, because no request could refresh it meanwhile.

The command runs beside the server against the live volume, with none of the
startup work of §7.3, takes the sync ID on standard input or the suspension's
number as an option, and MUST NOT print the ID, the `id_key`, or any content. One
action lists the suspensions by number and date, so that an operator can see
whether any exist before rolling back to a server that ignores them. Reading
content is still a break-glass read (§7.4).

## 8. Security

**Sync ID.** Format is four hyphen-separated words, enforced. A generated ID
uses the EFF long wordlist. A user-chosen ID is **scored** against a reference
strength of ~2⁴⁰, and a client MUST warn when it falls below — but the score is
**advisory everywhere and MUST NOT block**, on the client or the server. The
score MUST be computed over the **normalised** ID of the rule below, not the
string as typed: normalisation lowercases and applies NFC before the ID is
hashed, so an estimator run on the raw string credits case and Unicode-form
distinctions that collapse to the same sync ID, and reports a strength the
user does not have.

**Scoring is provenance-independent, and MUST be.** The estimator is a function
of the phrase alone — it cannot tell a generated word from a typed one, and MUST
NOT be given a parameter that claims to. Every word is scored the same way, in
this order: a word on the common-credential rank table scores by its ranked
guess position; otherwise a word on the EFF long list receives the uniform
7,776-word score; anything else receives a conservative lower estimate from its
shape.

The rank table is consulted **first**, and that ordering is the point rather
than an accident. Five words are on both lists — `password`, `football`,
`freedom`, `computer` and `secret` — and they score by rank wherever they
appear. Checking the EFF list first would credit a *typed* `password` with
log₂(7776) ≈ 12.93 bits, which is exactly the false-strength report this
paragraph exists to prevent: someone who types `password-…` should be told it is
weak, and the estimator has no way to know they typed it.

**A generator MAY discard and re-draw a phrase that falls below the warning
floor.** Because the rank table outranks the EFF score, a four-word draw
containing `password` estimates 3 × 12.93 + 0 = 38.78 bits and a draw containing
two of the five estimates at most 38.61 — both under the advisory floor — so a
generator that re-rolls anything it would itself have to warn about will
sometimes discard a structurally valid draw. This is accepted. Each of the five
is drawn with probability ≈ 1/7776 per word. A draw that repeats a word is
discarded too, because a repeat scores nothing and three distinct words estimate
38.78 bits. Together that is about 0.13% of draws, and the alternative is a
generator that hands the user a phrase and immediately warns about it. The
advisory floor applies to generated and typed phrases alike, which is what makes
the re-roll coherent rather than a special case.

*Amended 2026-09-22 (maintainer ruling): this paragraph used to promise one
score for words the generator drew and another for words the user typed. The
estimator sees only the phrase and has no provenance to consult, so the promise
was unkeepable by construction; the code is right and the sentence was what
changed.*

**Nothing rejects an ID for weakness.** The server enforces only the
*structural* rule and returns `403` for a violation of it:

| Rule | Value |
| --- | --- |
| Separator | exactly three `U+002D HYPHEN-MINUS`, yielding four words |
| Word length | 1–32 Unicode code points, after the normalisation below |
| Total length | ≤ 131 code points (implied by the two rules above) |
| Forbidden in a word | whitespace, control characters, and `U+002D` itself |

Those bounds are deliberately far looser than any ID the client will produce:
the EFF long wordlist is 7,776 words of 3 to 9 characters, so a generated ID
runs 15 to 39 characters and sits well inside them. That slack is the point. A
minimum of **1** rejects an empty word — `a--b-c` — and nothing else, because a
one-character word is a *strength* judgement and strength is not the server's to
make; a server that raised the minimum to something more sensible-looking would
be re-implementing the estimator this section forbids. The maximum bounds memory
per request, not quality.

**The sync ID MUST be normalised identically by client and server** before the
HMAC of §5.1 and before this structural check: strip leading and trailing
whitespace, apply Unicode NFC, then lowercase using the Unicode default,
locale-independent mapping. This is stated because the failure it prevents is
silent rather than loud. `id_key` is `HMAC-SHA256(pepper, syncID)`, so two
implementations that disagree about whether to trim or normalise route the same
ID the user typed to two different storage keys. Since §5.2 split creation from
lookup, the second device connecting with the divergent key gets a `404` rather
than a *different, empty store* that looks exactly like a sync with nothing to
say — so this failure is now loud where it used to be silent. The normalisation
rule is still required: `404` tells the user the ID is not found, not that two
implementations disagree about trimming, and a user who then chooses "create"
would split their own library across two stores. Every other disagreement in
this section surfaces as a `403`.

**No implementation blocks on the score, and the reason is not the one this
section used to give.** The earlier rule put the floor on the client "at the
point of choice", on the grounds that a *server* running a second, marginally
stricter estimator would reject an ID the user had already adopted and lock
them out of a store their own ID addresses. That asymmetry does not exist. A
second device must **type** an existing ID, so a newer client with a stricter
estimator rejects it before any request is made — the identical lockout, between
client versions rather than between client and server. Since a heuristic with no
canonical definition cannot be made to agree with itself across versions, and
since the ID *is* the store address, the only placement that cannot lock a user
out of their own data is none. A weak self-chosen ID is therefore possible; its
residual risk is **not** bounded by the rate limits — see the enumeration
subsection below, which retired that claim — and is borne by the person who
chose it, having been warned in those terms.

**One leg of that argument has since been removed, and the ruling was
re-affirmed without it.** The original also held that the server *cannot*
arbitrate, because `GET /v1/store` created the store if absent and so creating
and joining were one indistinguishable call, leaving "the point of choice"
nowhere an implementation could locate. §5.2 has since split creation onto its
own endpoint for the enumeration reason recorded there, and that leg is
therefore simply false now: `POST /v1/store` *is* the point of choice, and a
server could refuse a weak ID there while never scoring an ID at join.

The maintainer re-affirmed the advisory rule anyway, and the re-derivation is
mine. It stands on two grounds. The surviving legs are sufficient on their own:
a cross-version estimator disagreement still locks a user out at the client,
which is where the harm was located, and no server-side placement repairs that.
The re-affirmation did rest on one claim that has since failed: that §5.4's
budget, unreachable by an enumerating attacker before the split, bounded the
residual risk after it. It does not — a throttled guess is an answered guess —
so "bounded by the rate limits" was never true, before the split or after. The
ruling was put a third time on the corrected arithmetic and **kept**: the floor
stays advisory, §8 rests the enumeration argument on entropy, and the cost of
overriding the generated identifier is stated in expected-findings-per-year
rather than as a warning a user can read as cosmetic. Blocking at creation would
buy a refusal path for a risk that is disclosed, quantified and voluntary, at
the price of a lockout with no recovery. The alternatives considered, in all
three rounds, are in [sync.md](sync.md).

**Transport.** TLS required except `localhost`/`127.0.0.1`, matched exactly as
§5 specifies, with certificate chain and hostname verification mandatory and not
disableable — the per-hop table below constrains what a URL may *say*, and only
that verification constrains who is on the other end of it. Redirects MUST be
followed manually with per-hop validation and `package:http`'s
`followRedirects = true` MUST NOT be used. Every hop MUST be checked, before the
request is issued, against all of:

| Per-hop rule | |
| --- | --- |
| Scheme | https (or `localhost`/`127.0.0.1` under the same exemption as above) |
| Origin | **identical to the configured endpoint's** scheme, host and port |
| Userinfo | absent |
| Port | the scheme default |
| Hop count | capped |

A hop failing any of these MUST be refused rather than followed, and the
`Authorization` header of §5.1 MUST NOT be sent to any origin other than the
configured endpoint's. A client MAY instead refuse cross-origin redirects
outright; it MUST NOT follow one while still carrying the `Authorization`
header.

Each request MUST have a **30-second** cancellable deadline covering both the
response-header wait and body consumption. A deadline expiry is a transient
transport failure, not an HTTP response.

**The origin rule is the load-bearing one.** The other four bound what a hop may
look like; only this one bounds *where the sync ID can go*. A redirect chain
that satisfies every cosmetic check and terminates at an attacker-controlled
https host on port 443 with no userinfo is exactly the case that matters, and it
is not exotic: §7.5 treats a reverse proxy as the reference deployment, so a
misconfigured proxy, an open redirect, or a stale `Location` target reaches this
path without anyone doing anything unusual. The sync ID is the store address,
and holding it is the entire read, write and `DELETE` capability, with no
accounts, no rotation and no revocation — so a single request that carries it
to a foreign origin cannot be taken back and hands over everything. Bounding
the shape of a hop while leaving its destination unbounded protects nothing.

Scheme and Port are formally **subsumed** by Origin, which already fixes scheme,
host and port together. They are listed separately anyway, and the redundancy is
deliberate: an implementer working down the table must not be able to satisfy
four rows, feel finished, and have implemented none of the protection. Read the
table as one rule with four corollaries rather than five independent checks —
the version of §8 that stood until round 31 listed the corollaries and omitted
the rule.

The user-configured endpoint is validated on entry: https or an exactly-matched
`localhost`/`127.0.0.1`, no userinfo, no fragment, no query. A custom endpoint
MUST be shown prominently and a change MUST warn.

**Threat model.** Anyone holding the sync ID has full read and write access,
including `DELETE /v1/store`. This is inherent to there being no accounts —
holding the ID is all that is required — and MUST be disclosed. A peer can
write any `shareable` record; it cannot write `deviceLocal` or `deviceScoped`
fields, because the receiver filters independently of the server.

*Amended 2026-11-11: wording only, following the maintainer's decision quoted
at §6.14 item 2. The threat model said "inherent to the bearer model", and the
redirect rule above said "while still carrying the credential" where it now
says "the `Authorization` header". Both requirements are unchanged.*

**What these protections are for.** The enumeration bound below, the strength
warning for a chosen ID, and keeping the ID out of logs, URLs and the status
surface all make a store's address hard to *discover*, the way an unlisted
link is hard to find. None of them makes the ID a password or a credential:
whoever has the address may use it (§3.3), and there is nothing to sign in to.
The failure budget (§5.4) is not one of them: it bounds load and gives
visibility, not guessing.

*Amended 2026-11-11: paragraph added. The maintainer chose on 2026-11-11 to
keep these protections exactly as specified and to describe them as making
store addresses hard to discover ("Hard-to-guess address"), not as protecting
a secret; the decision is recorded in the description of #2164. No
requirement changed.*

**Enumeration.** Guessing is bounded by the ID's own strength — guaranteed for a
generated ID, warned about but not guaranteed for a chosen one — and by the
**identifier entropy**. No rate limit carries it. An attacker enumerating sync
IDs distributes the attempt and chooses how many addresses to distribute it
across, so any per-IP figure multiplies by a number the defender does not
control; and the server-wide failure budget, which an earlier version of this
section named as the bound, throttles only the *label* on the answer — a `429`
and a `404` are equally informative to a guesser. What remains is the size of
the space, which is why the default identifier is generated and why 2⁵² is the
number that matters. The

**per-ID-hash** limit is not part of this either: a guesser submits a different
ID on every attempt, so it never sees the same `id_key` twice and that limiter
never engages. It bounds abuse of a store the attacker already has the ID for,
which is a different thing.

**This bound requires that a guess be able to fail, and §5.2's endpoint split is
what makes it able to.** The arithmetic above is unchanged from the first draft,
but for one revision it was arithmetic about a counter the attack could not
touch. A guessed ID is well-formed and structurally valid, so it draws neither
`401` nor `403`; while `GET /v1/store` created the store if absent, it drew
`200`. Every wrong guess was a successful creation, told apart from a hit by an
empty `devices` list, and a second oracle sat beside it — `404` from any
within-store endpoint answered the same question without creating anything at
all. The limit was configured, fired on malformed clients, and bounded nothing
an attacker did. §5.4 now counts all four resolution outcomes, including the
`409` that would otherwise make `POST` the next oracle in the sequence, and the
global creation cap that this section used to cite is specified rather than
merely named.

The conclusion is unchanged at 2⁴⁰–2⁵². What has changed three times is *which
control does the work*: first from the per-IP limit to the server-wide one, then
from a counter of `401` responses to a counter of store-resolution
failures, and finally away from counting altogether. Each correction exists so
that weakening the wrong control later cannot read as safe. The check a reviewer
should run before any other is **not** whether the enumerating request produces
a counted outcome — it does, and that turned out to be insufficient. It is
whether a refused guess is still an *answered* guess: a limit that sheds a
request while still distinguishing it from a hit has throttled the attacker's
rate and told them what they asked.

**2⁴⁰ is the bottom of the *warned* range, not a guaranteed floor**, and the
arithmetic must be read accordingly. Nothing bounds the attacker's *rate*: what
the ruling above leaves in place is the size of the space the guessing runs
against, and for the subset of users who chose their own ID and dismissed the
warning that space is small enough for a distributed guesser to cover. Their
exposure is worse than a generated ID's by the full ratio of the two spaces —
2⁵²/2⁴⁰, a factor of 4,096, or about 3.6 decimal orders of magnitude at the
reference — which is why this section
states their odds in expected findings per year rather than as a factor. The
position is unchanged for every generated ID, which is the default and the
overwhelming majority, and for any user-chosen ID that clears the warning.

**The failure budget does not bound guessing, and an earlier version of this
section rested the whole argument on it.** §5.4 requires that while the
server-wide failure limit is saturated the server keeps serving requests that
resolve an existing store, refusing only those that would have failed anyway.
That rule is correct — the alternative is a total outage any attacker can buy
for a thousand requests a minute — but it means a throttled response is *itself*
an answer. A `429` tells the sender "this would have failed", which is exactly
what a `404` tells them; a `200` still says "found". The budget throttles the
**label** and not the **information**, so saturating it costs an attacker
nothing.

What survives as a bound is the per-IP request rate, and §5.4 already says in
the next paragraph that an attacker defeats a per-IP limit by distributing. At
5 requests a second per address, `M` addresses answer `1.58 × 10⁸ × M` guesses
a year — `2³³·⁹` at a hundred addresses, `2³⁷·²` at a thousand, and rising
linearly with a number the attacker chooses rather than one the operator sets.
The figure this section used to publish, `2²⁹`, is not a ceiling on guessing;
it is the annual throughput of §5.4's server-wide budget of a thousand failed
resolutions a minute — the number this subsection has just finished retiring as
a bound. A single client at the per-IP limit reaches `2²⁷·²`, about a third of
it, so the retired figure never described one.

**So the enumeration bound rests on entropy, and on nothing else.** That is
sufficient, and it is worth being precise about why. Against a generated
identifier the expected number of stores found in a year is `N × 1.58 × 10⁸ × M
/ 2⁵²`: for five hundred stores and ten thousand attacking addresses — two
orders of magnitude more than is needed to saturate the failure budget — that is
about **0.18**, and every further order of magnitude of attacker costs the
defender nothing, because 2⁵² is not a number a distributed guesser reaches. The
default is safe by construction rather than by throttling.

**A user who overrides the pre-filled identifier gives that up, and the same
arithmetic says so plainly.** At the ~2⁴⁰ reference the strength meter warns
about, the same five hundred stores and a hundred attacking addresses give
roughly **7** expected findings a year, and a thousand addresses give **72**.
There is no rate limit standing behind that number and this specification does
not pretend there is one.

**Those two figures assume uniform draws from a 2⁴⁰ space, which is the
optimistic case.** The strength meter scores a guess-rank estimate, not an
entropy distribution, and human-chosen identifiers are skewed: a guesser who
orders candidates by likelihood finds the early ones sooner than uniform
sampling predicts. So 7 and 72 are a **floor** on the cost of overriding, not
a forecast of it, and they describe an identifier at the reference rather than
the population of everyone who dismissed the warning. Modelling that population
would not change what the design owes the user, which is why this section
states the reference case and labels it.

The strength score remains advisory (§8's ruling), so
this is a cost a user can choose to accept; what the design owes them is that
the choice is stated in those terms rather than as a warning they can read as
cosmetic.

**The rate limits keep their other jobs.** The request-rate rows bound load. The
failure rows raise the cost of casual probing, keep a single client from
consuming the service, and make an enumeration attempt visible in the operator's
metrics rather than silent — which is worth having, and is why §5.4 kept
them. What they must not do is carry a security bound they cannot support:
this section made that mistake once, and the correction is recorded here rather
than in the commit log because the wrong version was specific, quantified, and
read as rigorous.

The per-IP limit still has a job, and §7.5 requirement 6 still exists for it: it
stops a single actor consuming the whole server-wide failure budget, and so
keeps that budget a usable load and visibility control rather than one an
attacker can hold saturated at will. It does not make the budget a bound on
guessing; nothing does.

The reference deployment terminates TLS at a proxy and binds the server to
loopback, so the server's socket peer is `127.0.0.1` on every request from every
user in the world. A limiter keyed on it is a single global bucket, and the
per-IP half of this section's argument would be resting on a control that has no
per-client meaning at all — while still appearing configured, firing and
correct. The deployment topology deletes the control silently, so the control
must be specified against the topology rather than against the socket.

**Operator visibility.** The operator can see all store content: choreography,
programs, tags, shareable settings. Not venue addresses or contacts. The privacy
policy MUST say this plainly rather than implying the store is opaque.

## 9. Conformance tests

A conforming implementation MUST cover at least the following. Most entries are
stated with the mutation they must catch, and where one is, a test that cannot
fail against that mutation does not satisfy the requirement. Where no mutation
is given the entry is a bare assertion, and the bar is the same: the test MUST
fail when the assertion is false. Those entries are the weaker ones — a mutation
names the implementation that would otherwise pass — so adding the missing
mutations is an improvement to this section, not a change to it.

This list is scoped to the rules **this document** states normatively, and it is
the completion bar for an implementation built from this document alone.
[sync.md §Testing](sync.md) overlaps it: it annotates many of these tests with
the reasoning behind each, and adds cases that follow from the rationale rather
than from a MUST here. It is not kept in step, and vectors added here since are
not all there. An implementer who satisfies §9 is conforming. Where the two ever
disagree, this section is what conformance is measured against.

**Wire format.** Canonical-JSON goldens (two devices, byte-identical);
integer/float form; absent-versus-null; recursive key order. RFC 8785
conformance vectors. A fractional `shareable` value round-trips to identical
bytes on two independent encoders (mutation: emit `double.toString()` instead
of the shortest round-tripping form). The same title in NFC and NFD hashes
identically after ingest (mutation: skip normalisation, and watch two devices
hold one record as a permanent `changed`/`changed`). **A title created locally
in NFD and never synced is NFC in storage, and serialises as NFC on its first
upload** — asserted over the **stored** value, not the uploaded bytes alone
(mutations: scope normalisation to inbound values only — the device then
uploads NFD forever from its own unchanged storage, and no test exercising both
forms *through* the sync path can catch it; normalise in the serialiser instead
of at the write path — the upload half passes against a broken write path while
the row stays NFD, so §6.10's dedupe forks the library at fresh attach and the
vector, asserted on the wire alone, cannot fail). A record requiring NaN or
±Infinity is rejected rather than coerced, and so is a `shareable` string
carrying an unpaired UTF-16 surrogate (mutation: substitute `U+FFFD`, which
converges only while every implementation picks the same repair). **The
surrogate rejection is asserted on the string, before encoding** (mutation:
check after `utf8.encode` — the platform has already substituted by then, no
error is raised, and two devices agree on the hash of the repaired bytes while
holding different strings). **A row written before the normalising build is NFC
after upgrade** (mutation: normalise only on write — a library that is never
edited again is never repaired, and §6.2 step 4 uploads it verbatim), **and the
pass leaves `updated_at` unchanged** (mutation: bump it — every normalised row
is then handed to whichever device upgraded last). **A pass over a local pair
whose names normalise to the same `UNIQUE` value leaves both rows untouched,
reports the pair, and completes** (mutations: merge them — two devices
resolving the pair differently then diverge, and the pass no longer qualifies
for I1's exception; abort the pass — the row throws on every launch and the
device never normalises anything; **detect the collision by catching the
`UNIQUE` violation instead of grouping before writing** — the first row of the
pair writes successfully because nothing holds the target yet, so exactly one
member is normalised and which one depends on row order). **A retry applies
both halves of the grouping test — recorded-row grouping and live occupancy —
and a mutually-colliding recorded pair survives re-open unchanged** (mutations:
test live occupancy alone — neither member occupies the target, so whichever
the client reaches first is written and the pair the initial pass left whole is
split along an unspecified iteration order, so two devices can normalise
opposite members; test recorded-row grouping alone — record a skipped pair,
create a third row already holding the target in NFC, rename one member, then
re-open: the survivor is a singleton by grouping and the retry raises against
the third row, breaking totality at retry time). **An entry whose row is
hard-deleted is retired, and one whose row is soft-deleted is not** (mutations:
read existence through an accessor that filters `deleted_at`, as all four
in-scope repositories' `getById` do — a tombstone is then indistinguishable
from a deleted row, so an owed and still-blocked repair is dropped; retire on
neither — retry has no stored value to re-derive from, and the entry
accumulates forever behind an ordinary import undo). **Recording the same row
twice leaves it repairable** (mutation: insert rather than upsert, then
interrupt and re-run the pass — the duplicate satisfies condition (a) against
its own twin and the row blocks itself forever). **Widening the in-scope column
set re-runs the pass** (mutations: reclassify a column to `shareable` and leave
the completion marker standing — its rows are never judged, never recorded, and
are repaired only if a user happens to rewrite each one; gate the re-run on a
migration rather than on comparing the recorded column set against the live one
— a reclassification runs no migration, so the guard never fires for the
trigger it was written for). **A crash between the pass's commit and its
derived rebuild still leaves search matching the repaired rows** — interrupt
after the transaction commits and re-open (mutations: write the completion
marker inside the mutation transaction — the marker asserts the scan is done,
later passes write nothing so the rebuild is forbidden, and the indexes hold
pre-normalisation text permanently; omit the durable rebuild-owed flag — the
re-run's own rescan finds nothing left to rewrite and concludes no rebuild is
owed; use a flag private to the pass rather than `derivedRebuildRequiredKey` —
nothing else reads it, so the generic pre-check never performs the owed
rebuild). **A crash between a *retry* write and its rebuild leaves search
matching that row** (mutation: set the rebuild-owed flag only on the one-time
pass — retry writes the repaired row, dies before the rebuild, and its next
rescan finds nothing to write and is forbidden from rebuilding). **A sync ID
containing non-ASCII code points produces a request that is actually issued, and
its `Authorization` header value is the base64url of the normalised UTF-8 bytes**
(mutations: send the raw ID — on `dart:io` the client throws
`FormatException` before the socket is touched, so the test must assert a
request was *issued*, not merely that sync failed; encode only when a character
requires it, then assert an all-ASCII ID and the base64url of that same ID
resolve to two different stores, which is the ambiguity the unconditional rule
exists to remove).
**Reclassifying a column out of `shareable` and back in re-runs the pass**
(mutation: test the live set for containment in the recorded set rather than
inequality — the removal contracts nothing, so the re-entry is contained and
silent, and rows that accrued NFD while out of scope are never scanned and
never recorded). **Reclassifying a settings *key* to `shareable` re-runs the
pass, and its existing decoded values are backfilled** (mutation: fingerprint
the marker over columns alone — `settings.value_json` is `deviceLocal` at the
column level, so no column changes, the comparison never differs, and that
key's values are never scanned; the inverse mutation, comparing a column-only
marker against a live set that includes settings values, differs on every open
and re-runs the pass at every launch). **A newly `shareable` column enters the
live in-scope set without anyone editing a list** (mutation: hand-enumerate the
string columns — a column added to the registry but not the list never enters
the live set, the comparison never differs, and the widening trigger is
disabled at its input). **No primary key enters the live in-scope set**
(mutation: derive the set as string ∩ `shareable` without excluding identity by
reflection — `_key` is `shareable`, so every id column joins the scan and
`settings.key` is renamed rather than repaired; a ratchet checking only
classification coverage passes this mutation unchanged, so the vector must
assert the derived set itself). **A retry that rebuilds does not leave a
rebuild owed** (mutation: clear the flag only alongside the completion marker —
retry never writes one, so the next open performs a second whole-library
rebuild it did not owe). **A pass that skips the rebuild sets no flag**
(mutation: take the permission on its rebuild only, still committing the flag
in step 1 — nothing clears it, and the next open performs the whole-library
rebuild the skip was taken to avoid). **The column-to-index mapping is checked
against the rebuild's behaviour, not the FTS schema** (mutation: join one more
column into an existing indexed value without altering `CREATE VIRTUAL TABLE` —
a schema-derived mapping is unchanged, and a skip covering that column becomes
silently wrong). **Both writers of `normalisation_skips` spell `(table,
column)` identically** (mutation: have the write-path carve-out use the Dart
accessor name while the pass uses the registry's snake_case form — entries for
the same column never group, condition (a) stops correlating them, and no error
is raised anywhere). **A tag and a choreographer with the same name are both
normalised** (mutation: group by target value alone rather than by `(table,
column, target)` — both are skipped forever, and retry cannot repair it because
a cross-table collision never stops colliding). **A restore re-runs the pass**
— restore a library containing an un-normalised row after the pass has
completed, and assert it is NFC (mutation: keep the completion marker across
restore — the row is never scanned and stays un-normalised for the life of the
install; mutation: revalidate the recorded entries instead of clearing the
marker — the restored row is in no entry, so nothing discovers it).
**`normalisation_skips` survives an epoch reset and a detach** (mutation: clear
it with the baseline, as `id_aliases` and `review_queue` do — every owed repair
is dropped on the next `409` while the marker still asserts the scan
completed). **A live row whose only colliding partner is a tombstone is also
skipped, and is normalised on a later run once that tombstone is purged**
(mutations: ignore soft-deleted rows when grouping — the write then fails
against an index that does not filter `deleted_at`; treat a skip as final — the
live row is blocked forever by a record the user cannot see or list). **An
ordinary edit to a blocked row succeeds when it leaves the value unchanged, and
a rename onto a value another row holds is refused visibly and records no skip**
(mutations: apply the write-path normalisation rule unconditionally — the
unchanged re-save is rejected to satisfy an internal invariant; take the
carve-out for every collision — the row's **old** value is written back and a
skip is recorded for an edit that never happened, which is the bounded retry
carrying an entry nothing can discharge). **`settings.key` is not rewritten by
the pass** (mutation: include every `shareable` string column without excluding
record identity — the settings record is renamed rather than repaired).
**Re-running the pass changes nothing** (mutation: make any step non-idempotent
— a pass interrupted after
its last write then repeats it). **A row whose text changed is still found by
search afterwards** (mutation: skip the derived rebuild — the index keeps the
pre-normalisation text and matches nothing).

**Cross-kind identity.** A manifest carrying a `dance` and a `program` that
share one id round-trips both, and both survive a full pass on a second device
(mutation: key `records` by bare record id — every single-kind test still
passes, because the collision needs two kinds and the fixtures generate distinct
UUIDs; build the fixture by restoring an archive that sets the two ids equal,
which `ArchiveRestorer.restore` permits). The baseline keeps the two apart on
the same terms. **A blob whose envelope declares a different `(kind, id)` than
the manifest entry it was fetched under is skipped and reported, never applied
under either identity** (mutation: verify the hash and apply — the hash still
matches, because it is the hash of the bytes that were uploaded and says nothing
about which record the manifest filed them under, so every content-addressing
test passes while one record's body lands under another's id).

**Merge.** Every row of the table, both directions. A stale peer does not roll
back newer data (mutation: remove the `updatedAt` comparison). Equal `updatedAt`
with differing live bodies is queued for the user's choice from both sides,
rather than producing a silent winner (mutations: break the tie by keeping
local; break it by taking remote; break it by any convergent rule). A
whole-collection setting changed on both sides is queued even when one edit is
newer (mutation: drop the whole-collection rule). A decision converges every
device on the kept version (mutation: stamp the decision at the tie instead of
one tick past it). After a whole-collection decision, the deciding device's
next pass raises nothing. That holds while a peer still publishes the version
chosen against, and while a leftover manifest re-offers it on every pass
(mutation: stop dropping recorded versions in the whole-collection rule). A
peer that also changed the set is asked exactly once (this pins the documented
limit of a local record).
≥3-device convergence with interleaved edits. A record absent from the baseline
and present on **both** sides converges — two devices independently setting the
same shareable settings key, whose id is the key itself, is the cheapest fixture
(mutations: resolve it as unconditional upload; resolve it as unconditional
download — each is one of the two one-sided rows read in isolation, and each
leaves the two devices permanently disagreeing while both look correct in a
single-device test). A record **present in the baseline** and absent from a
peer's manifest is left alone rather than deleted, and one absent locally while
its baseline entry stands is downloaded back (mutations: treat the peer's
absence as a tombstone, which deletes on every device that syncs with a peer
whose manifest was removed; treat the local absence as authoritative, which
silently swallows the record on the next pass). Both mutations pass every
two-device steady-state test, because both require a record that *reached* the
baseline before one side stopped listing it.

**Existence.** A bystander does not resurrect a tombstone (mutation: drop the
existence rule from the `same`/`changed` row). A **fresh attach** applies a
peer's tombstone whose `existenceAt` exceeds the local live record's, and keeps
a record the peer merely lacks (mutation: implement §6.2 step 5 as "no deletion
occurs during a fresh attach", the wording this specification used to carry —
every steady-state existence test still passes, and the only symptom is that
attaching a device resurrects everything its peers deleted). A live record never
out-ranks an applied tombstone. Only a deliberate edit resurrects. A
sync-initiated write never cancels a tombstone. `existenceAt` crosses a device
boundary. A later sync write does not erase a revival (mutation: carry the
signal as a boolean). **The existence winner's body is not persisted on the
strength of its having won existence** — three peers where the greatest
`existenceAt` and the greatest `updatedAt` come from *different* peers; assert
the persisted body is the `updatedAt` winner's (mutation: adopt the existence
winner's body, which §6.4 notes is the ordinary case rather than the exotic one
once there are three or more peers, and so silently discards the newer edit).
**A locally-created record that no peer has observed is not resolved out of
existence silently, on the §6.4 path as well as the §6.6 one** — build it with a
**settings key**, whose id *is* its natural key, so §6.6 routes it to §6.4 and
no UUID collision is involved: a device whose clock is behind sets a shareable
key for the first time while a correctly-clocked peer holds a tombstone for it
stamped later in real time but greater in value, both inside §6.9's window.
Assert the resolution is reported and the local row survives (mutation: place
the guard only in §6.6 step 2 — every natural-key test still passes, and the
settings case, which is the easiest of the four to hit, reverts silently).
**At a fresh attach the guard does not fire: a peer tombstone with the greater
`existenceAt` is applied even though no baseline exists** (mutation: let the
guard run at attach — with no baseline every record satisfies its condition, so
nothing is ever deleted and the device resurrects everything its peers removed,
which the existing fresh-attach vector above catches only for the records it
happens to seed).

**Soft-delete join coverage.** §3.1's rule that every read joining through to a
soft-deletable parent filters `parent.deleted_at IS NULL` MUST be enforced by a
test that enumerates such reads, not left as prose. Stated as a property it has
no failure signal: a new read path that omits the filter compiles, passes, and
is caught only when a screen misbehaves. It has already decayed once — issue
#1016, where `VenueRepository.externalIdToVenueId` resolved an archive re-import
onto a tombstoned venue while the sibling `listAllIds` on the same class
filtered correctly, so a program was written referencing a tombstone with no
error. #1018 fixed that read, and `tools/ci/check_sync_invariants.py` (#1118)
fails the build on another, in the join shapes it recognises, for every table
with a `deleted_at` column (its own tests compare its table list with the
schema). It does not see the parent on the `FROM` side or in a comma join, a
quoted or interpolated table name, or Drift's `crossJoin`, `rightOuterJoin` and
`fullOuterJoin`, and in a raw join without an alias it accepts any table's
`deleted_at IS NULL`. Under sync that
program publishes while its venue publishes as deleted. The mutation the test
must catch is dropping the `deleted_at` predicate from any one such read.

**Write-path invariants.** A `shareable` settings key whose value contains an
NFD string anywhere in its decoded JSON, at any depth, is stored NFC by every
write path (mutation: scope the normalisation pass to columns classified
`shareable`, which excludes `settings.value_json` because that column is
`deviceLocal` — every column-level test still passes, and the divergence appears
only between two devices whose users typed the same custom dialect name on
different platforms). §6.5's **I1** and **I2** MUST be enforced by a test over
write paths, not left as prose, for the same reason and with the same decay mode
as the join rule above: a new write path that violates either compiles and
passes. I1's test must catch a write that changes a record's serialised content
through a **join-hydrated** field without touching the record's own row and
without advancing `updatedAt` — the direct single-row case is the one every
implementer already gets right. I2's test must catch a metadata-only re-stamp
that advances `updatedAt` while `body` and the existence state are unchanged,
which is invisible to §6.9's repair classifier. The enforcement MUST be
structural over write paths rather than a maintained list of known ones; a list
relocates the omission it is meant to catch.

I1's test MUST also pin the **exception** in §6.5, not just the rule, and it
MUST cover both of the exception's conditions **for each operation the exception
names** — the one-time normalisation pass and its retry are two operations and
MUST each be proved, since a proof of the one-time pass says nothing about a
writer that runs again after it. For the content-derived condition, an operation
claiming the exemption is shown to produce identical output on two independent
runs over the same database while leaving all three stamps unchanged (mutation:
let the exemption be claimed by declaration — an operation that consults the
clock, the device id or a random source then passes, and its output diverges
between devices with no stamp to order it). For the divergence-surfacing
condition, the operation is run over **two databases that contain the same row**
and differ only in whether its enumerated cross-row dependency fires, and the
row's output is either identical in both or shown to surface as a §6.3 tie
(mutation: assert only the same-database property — it is satisfied by any
deterministic operation, including one that reads every other row in the table,
so a deterministic sibling read whose result differs between devices passes it
unchanged; this is the exact hole through which §4.1's collision skip entered
the specification while its justifying sentence claimed the pass consulted
nothing outside the row). The structural scan MUST cover repository write paths;
a migration-path operation is in scope only through this proof, never through an
exemption list.

Separately, and gating the normalisation pass rather than I1: **every write path
that populates a `shareable` string column routes through the normalising choke
point**, asserted structurally over the write paths themselves rather than over
a list of importers (mutation: add a writer that bypasses the choke point — the
row is stored NFD, and because nothing recorded it in `normalisation_skips` it
is never retried and is uploaded verbatim for the life of the install).

The **sanitiser** (§4.6) is asserted on the same terms and by the same routing
scan, because it is the same choke point and the same failure: a title
containing `U+200B` typed into the editor is stored clean, and the record's hash
therefore matches the one a peer computes over the same visible text (mutation:
sanitise on the inbound apply path *instead* of on write, which is the reading
the archive decoder already models — every single-device test passes, both
devices then hold one record id and two byte strings, and the resulting
`changed`/`changed` has an equal `updatedAt`, so §6.3 queues it for a choice
that no choice can settle, because both devices then re-derive the divergence
from their own sanitisation). A second vector asserts the transform
is a **no-op on the inbound path against conforming input**, which is what makes
"the hash identifies the content" true; a receiver whose sanitiser can alter a
conforming peer's bytes has broken it regardless of what the write path does.
The one-time pass covers both transforms and is proved on a row that needs each
independently and on a row that needs both. The row that needs both MUST pin
the **order**: `e` + `U+200B` + `U+0301` stores as `U+00E9` (mutation: apply NFC
before the sanitiser — the row stores as `e` + `U+0301`, every single-transform
vector still passes, and the stored text is left decomposed by the pass whose
job was to compose it). A settings value whose decoded JSON holds two object
keys differing only in Unicode form is **skipped whole** and recorded in
`normalisation_skips`, not written with one key missing (mutation: normalise the
map key by key — the later key overwrites the earlier, the blob is written with
one entry fewer, nothing is recorded, and the loss is invisible to any test that
only counts rows).

The ratchet is stated over **routing**, not over stored bytes, and that
distinction is now load-bearing rather than stylistic. §4.1's carve-out means a
legitimately routed write can also leave a row stored NFD, so a test asserting
"every `shareable` string in the database is NFC" would fail against sanctioned
behaviour, and a test written to the outcome could not tell a bypassing writer
from a recorded skip. What separates them is that the sanctioned path passed
through the choke point and left a `normalisation_skips` entry behind; the bug
did neither.

**Configuration egress.** A backup taken on a syncing device restores with sync
off, no adopted `sync_device_id` and no stored `sync_id` (mutation: drop the
sync keys from `kBackupSettingsDenylist`, which silently opts the restoring
device into the sender's store and gives two devices one manifest).

**Classification.** Allow-list bijection over real `encodeArchive`-shaped
output, never a hand-written key string. `deviceLocal` never serialised —
property test over the registry, and it MUST NOT be allowed to become vacuous.
Inbound apply preserves device-local columns. Inbound apply never applies a
present non-shareable key, matched by its **wire** spelling; it is kept aside
(§6.7), except that `sync_id` and `sync_device_id` settings are refused and
settings withdrawn from sync are dropped. A peer cannot push a `deviceScoped` setting. **A `protocolIdentifier` value is never adopted**: a
manifest or settings record naming a `sync_device_id` other than this device's
leaves the local identifier unchanged, asserted by reading it back after apply
(mutation: treat `protocolIdentifier` as `shareable` on the inbound side, which
every serialisation test still passes because the send side never emits it — the
adoption bug is receive-only). A `protocolIdentifier` value is also never
serialised into a blob, on the same terms as the other non-`shareable` classes.
**A `storeAddress` value is never adopted, never serialised and never
logged**: a received envelope naming a `sync_id` leaves the local address
untouched (mutation: apply it, which locks the device out of its own store on
the next request and is receive-only in the same way); no blob carries it
(mutation: classify it `shareable`, caught by the send-side fail-closed list
over `SyncSettingsRecord.toBlob`); a manifest and an archive export cannot carry
it at all, so both are pinned structurally rather than by that mutation — a
manifest's entries are record id to SHA-256 hash, its only free-form strings
being the `protocolIdentifier` device id and the server-minted epoch, and an
archive carries entity rows with no settings representation of any kind (the
backup document, the one export that carries settings at all, excludes
`sync_id` by name rather than by class — see *Configuration egress* above); and
no server or proxy log line contains it, checked against the response to a
request answered `401` as well as one that succeeds (mutation: log the
request line verbatim — the failing case is the one a naive implementation
logs, because it is the one an operator wants to debug).

**Reconciliation.** Converges from both sides (mutation: keep the local row).
Inbound references to the losing UUID are remapped. `deviceLocal` fields
preserved. Recency respected. Existence respected. Rename into an existing
name. Two devices derive the **same** renamed custom-field key from the same
collision (mutation: derive the suffix from a counter). Three devices carrying
three types yield three **distinct** keys (mutation: derive the suffix from the
surviving UUID rather than the losing one — two devices agree on the survivor,
so a two-device fixture cannot distinguish the two derivations). A collided
derived key lengthens to the full UUID in one step (mutation: lengthen
progressively). A record created on a device whose clock is behind, colliding
on the natural key with a tombstone a correctly-clocked peer stamped later in
real time, is **queued for review and left in place**, never silently erased
(mutation: apply the greater `existenceAt` without the baseline-absence check —
the tombstone wins and the just-created record vanishes with no report). Both
stamps MUST sit inside the acceptable window, so that the fixture proves the
rule rather than §6.9's quarantine. **The same collision at a fresh attach
queues too, and the queue is what makes it terminate** — run the pass twice and
assert one entry and no second raising (mutations: give this guard §6.4's
attach exclusion, which deletes the locally created row on the one pass where
every row is baseline-absent; or report instead of queueing, which re-raises
the pair on every pass, because the live row holds the name the tombstone needs
and §6.3 step 9 never advances the baseline for a record this device did not
store). **Resolving "keep both" renames the live row before the tombstone is
applied** (mutation: apply the tombstone without renaming — the `UNIQUE` index
is not filtered on `deleted_at`, so the write fails and the resolution is
lost). Custom-field type mismatch does not crash
on read. Alias chains resolve transitively. Alias retention is content-bounded.
Rewriting a reference bumps the referring record's `updated_at` and re-uploads
it (mutation: rewrite in place — the content changed but no row did, so peers
never learn of it and the reference stays broken on every device but this one).

**Dedupe.** A tombstone is never a dedupe candidate (mutation: include
tombstones, which silently resurrects a deleted dance by merging a live one onto
it). `program_slots.dance_id` is rewired to the survivor (mutation: leave it
pointing at the merged-away id). The uncompared scalars — `walkthrough`,
`rating`, `status`, `composedOn`, `revisedOn` — resolve by last-writer-wins
rather than following the tie-break survivor (mutation: take the survivor's
values, which loses whichever copy was edited more recently), and an equal
`updatedAt` takes the survivor's after all (mutation: keep the local value,
which leaves two devices holding different bodies under one surviving id). Two
clients agree
on a normalized-title match across NFC/NFD, case, internal whitespace,
punctuation, folded diacritics and a leading article (mutation: compare raw
titles; and separately, implement the four-step paraphrase this spec used to
carry, which passes every ASCII-lowercase fixture and fails on `The …`).
Review-queue insertion is idempotent under the canonical ordering, and
re-running a pass does not enqueue a pair twice
(mutation: key the queue on the unordered pair).

**Quarantine and repair.** Repairs against circulation without a user gesture
(mutations: keep the `max`; reset from the local clock; require a gesture). A
slow clock does not rewrite the collection downward. Repair adopts the matching
peer's timestamp, not the greatest. Repair does not push stale content. A local
edit made while poisoned survives. An in-window field is never touched. An
out-of-window `updatedAt` is rebuilt. A poisoned `updatedAt` never enters
circulation. A quarantined record probes its last agreed hash before advertising it; an
unavailable fallback omits the root and withholds its dependents. No-fallback
withholding reaches the second hop. A record over the blob size is held back
the same way, while everything not citing it publishes (mutation: upload it —
its `413` fails every pass). A peer's edit does not replace it (mutation: leave
it in the merge), and a peer's deletion seen while it is held back does not take
it once it is shortened (mutation: do not restamp `existenceAt`). Permanently deleting it leaves a tombstone, though this device
never agreed on a version (mutation: mark only what the manifest names). A
program citing a quarantined venue still
publishes.

**Deletion.** Absence never deletes (mutation: make absence delete). A pending
tombstone is never republished. A pending-held row is never advertised as live.
An entity referenced by a **live** owner cannot be tombstoned away; one whose
only surviving references are held by tombstoned owners is tombstoned rather
than erased, so the cascade cannot destroy the owner's data (§3.1). Purge
refuses to cascade off live records. An epoch reset does not discard a pending deletion. A published record
tombstones instead of hard-deleting (mutation: evaluate forfeiture against the
baseline, which answers "never published" for a record `PUT` in the pass that no
peer has confirmed yet). A detach-and-re-attach does not reverse a completed
deletion (mutation: clear `published_records` on detach — the hard delete then
proceeds without a tombstone and the peer's live copy is downloaded back).
Reconciliation carries the publication marker onto the survivor (mutation:
remap without it, then hard-delete the survivor while a peer still advertises
the losing id).

**Per-peer reflection (§6.9).** A peer that has not published since raises no
report however many passes run (mutation: report after three passes unreflected
by every peer, the rule this replaced). A peer that has published twice since
without the record is reported, naming it; after once, it is not (mutation:
accept one publication). A manifest first seen on the publishing pass is not
evidence (mutation: drop the pass-order test, with a peer clock running fast).
A device whose own clock runs fast is still reported against (mutation: compare
the peer's `writtenAt` with this device's clock). A peer holding a newer version
is not refusing it (mutation: judge on hash inequality alone). Zero observed
peers judges nothing.

**Kept peer manifests (§5.2).** A restart asks with the kept `ETag` and takes
the `304` (mutation: consult only the session cache). A full answer is kept
(mutation: don't write it) and a `304` leaves it as it was — unless it lists a
record kind this build does not know, which is kept neither in the session nor
on disk, so the next pass asks without an `ETag` (mutation: keep it). A kept copy that does
not decode is dropped, even when the refetch fails (mutation: keep it); one from
another epoch, or naming another device, is not used (mutation: drop either
check); one for a device the store no longer lists, or whose manifest turns out
malformed or stops carrying a validator, is forgotten (mutation: skip the
forget). After a restore clears the kept copies, a `304` puts each back
(mutation: keep trusting the session's view of what is kept).

**Unchanged publication (§6.3 steps 7–8).** A second pass over an unchanged
library sends neither `POST /v1/blobs/missing` nor the manifest `PUT` (mutation:
always publish). A changed record asks only about its own new hash (mutation:
ask about every hash) and keeps the earlier confirmation time (mutation: stamp
it now). The interval passing, the clock going back, and the store no longer
listing this device each publish in full (mutation: drop the check). A failed
`PUT` — refused, stale-epoch or thrown — leaves nothing recorded (mutation:
clear only after it). A pass that cannot take a peer's record still publishes
(mutation: skip it anyway). A fresh attach records its continuation's
publication after the baseline it starts (mutation: record it before). A new session
relies on the stored record and checks every blob when the manifest changed.
A blob this device holds locally but does not publish — an import
`sync_exclude_imports` keeps back, the live row behind a pending tombstone — is
not downloaded (mutation: take only the publication's hashes as held).

**Detach clean-up (§3.3).** Removes this device's manifest when every entry
(settings withdrawn from sync aside) is carried with the identical hash by some peer written later; keeps it when the
only carrier was written earlier, such as this device's own leftover manifest
(mutation: drop the `writtenAt` floor), and when it was written in the same
second (mutation: accept an equal `writtenAt`); keeps it when one entry is carried
only at another hash (mutation: drop the per-entry check), when a peer manifest
cannot be read (mutation: skip it) or lists a record kind this build does not
know (mutation: decode peers tolerantly), when a peer manifest is in another epoch
(mutation: drop the epoch check), and when no other device is listed (mutation:
drop that check — the per-entry check then refuses it anyway, so the test asserts
no manifest was read). Sends nothing offline or on a metered connection with
*Sync only on Wi-Fi* on, and does not route the user to that setting (mutation:
reuse the manual-sync gate). Detach returns before the first request, which
finds the phrase already gone from disk. The device ID is read before the clear
(mutation: read it after — the clear has erased it, and nothing is ever sent). A new pairing cancels it (mutation: drop the
cancel). It gives up at its deadline.

**Attach and restore.** Epoch mismatch → fresh attach, never deletion. Union and
silent merge. An equal-`updatedAt` fresh-attach tie is queued for the user's
choice rather than swallowed, and stays queued across the next steady pass
(mutation: apply the remote body and skip the queue — a mutation that merely
keeps local is indistinguishable from the rule). Fresh attach stays referentially closed across
a pending hold. Three-peer fresh attach (deleter, pending holder, stale peer). A
restore converges rather than diverging. **An attach publishes**: after
attaching to an empty store, this device appears in §5.2's `devices` list and a
second device attaching afterwards receives its records (mutation: end attach at
step 6 — every merge, union and dedupe test still passes, because each of them
inspects local state and the defect is that nothing was ever exposed). The pass
attach runs **does not re-enter attach** when the epoch changed underneath it:
it stops without publishing and the next trigger performs the fresh attach
(mutation: recurse, and assert boundedness against a store re-created on every
`POST /v1/store`).
**A *pairing* create answered `409` reports and stops**: the client neither
joins the existing store nor discards a baseline it does not hold (mutation:
treat a pairing `409` as a join — every epoch-mismatch test still passes,
because all of them arrive through the manifest `PUT`, and the damage needs a
*create* against an ID already in use, which is exactly the silent join §6.2
step 2 exists to prevent). The rule is about *whose* store it would be, not
about the status code: on the §6.3 step 1 replacement path the only possible
creator is another holder of this device's own sync ID, so there a `409` is
adopted and fresh-attached. A stale-epoch `409` from `PUT
/v1/manifests/{deviceId}` remains the only `409` that triggers fresh attach on
the steady-state path.
**A previously used store answered `404` does not auto-create**: before
confirmation there is no `POST`, manifest or blob request; declining preserves
the baseline and server state; accepting creates exactly once and then runs
fresh attach. Concurrent triggers coalesce behind the one pending decision
(mutation: restore the former automatic `POST` and assert that the guard fails).

**Server.** Each cap rejected at the boundary, not after allocation. A sync ID
one code point over the word bound is rejected `403`, and one at the bound is
accepted. Client and server derive the same `id_key` from the same typed ID
under differing whitespace and Unicode form (mutation: normalise on one side
only — the second device silently gets an empty store rather than an error,
which no status-code test can catch). A manifest `GET` returns a quoted strong
`ETag` equal to the manifest content hash, and honours `If-None-Match` with
`304`. A `Content-Type` carrying `; charset=utf-8` is accepted. **A manifest
whose `v` is unknown, a `v: 1` manifest carrying one extra top-level key, and
one naming a record kind the server does not know are each rejected `400`, while a blob whose `v` is unknown is accepted `201`**
(mutation: route the manifest through the same tolerant path as the blob — every
blob test still passes, and a manifest whose `records` shape the server cannot
read then reports success while §7.3 finds no references in it and reaps the
live blobs it should have protected). **`DELETE /v1/manifests/{deviceId}`
returns `204` both when a manifest exists and when it never did, and `404` only
when no store exists for the `id_key`** (mutation: `404` on an absent manifest,
copying the `DELETE /v1/store` precedent — a retry after a lost response then
reports a failure that did not happen). `DELETE
/v1/store` removes grace-window blobs immediately (mutation: apply the 24-hour
exemption to `DELETE` as well, and the wipe silently leaves the data on disk).
Two stores upload a byte-identical blob and one is wiped; the survivor can still
`GET` it (mutation: drop the `<id_key>` segment from the blob path — every other
server test passes, because the damage is only observable from the second
store). A store is wiped by `DELETE /v1/store` and, after user confirmation,
recreated by `POST /v1/store`; a blob is uploaded into the new incarnation, and
the wipe's deferred filesystem cleanup is then allowed to run to completion:
the new blob is still `GET`-able (mutation: drop the `<epoch>` segment from the blob path, or
the `epoch` column from the `blob_refs` and `manifests` keys, so both
incarnations share one subtree — every steady-state blob test passes, because
the damage needs a reset, and the sweep's own reap path reproduces it without
any client action at all). The same two stores hold **two** copies of those
bytes, and a blob uploaded under one `id_key` is **not** served under the other
— `GET /v1/blobs/{hash}` authorised for store B returns `404` for a hash only
store A has uploaded, and `POST /v1/blobs/missing` reports it missing (mutation:
serve any blob whose hash exists anywhere, which is the natural read of a
content-addressed store and is the forbidden cross-store deduplication — it also
lets any sync-ID holder confirm whether a given record exists in someone else's
store). A `{deviceId}` segment that is not `^[A-Za-z0-9_-]{1,64}$` is rejected
on `GET`, `PUT` and `DELETE /v1/manifests/{deviceId}` (mutation: validate
`{hash}` and not `{deviceId}` — under §7.1's row storage nothing observable
changes, which is why the gap survives review, and under the ADR's
file-per-device sketch the same server takes an arbitrary file write from any
sync-ID holder). A `{hash}` path segment that is not `^[0-9a-f]{64}$` —
containing `../`, a `/`, or any non-hex character — is rejected before any
filesystem path is constructed, on `GET`, on `PUT`, and for every hash inside a
`POST /v1/blobs/missing` body, and the same check is applied to values read back
from the database by the sweep (mutation: rely on the `PUT` path's hash
verification, which computes the hash from the body and so is not a check on the
caller-supplied segment at all; §9's existing hash test covers §5.2 body
verification, which is a different check and passes unchanged). No log written
on any path — including a `400` and a `422` over a malformed body, and a debug
level — contains a blob body, a manifest body or decoded record content
(mutation: log the offending body in the `422` handler, which survives both the
sweep and `DELETE /v1/store`). **A plaintext request to `/v1` on the public
listener is refused, never proxied and never redirected** (mutation: place the
`ProxyPass` outside a vhost, or in both the `:80` and `:443` vhosts — the API
answers identically on each, and the sync ID is disclosed on every
plaintext call. Second mutation: answer `301` to the `https` origin instead of
refusing — the sync ID is already disclosed by the plaintext request itself,
and what the redirect adds is that a client which follows it *and retains*
`Authorization` across the hop gets a sync that **works**, so nothing ever
surfaces the misconfiguration and every run repeats the disclosure. A client
that strips instead follows the redirect and gets a `401`, which fails visibly —
but which of the two reaches a given deployment is not the operator's to know
(§7.5), and refusal is the only answer that fails visibly for both. This is a
deployment test against the running configuration, since no unit test of the
server process can observe which port a proxy accepted the request on). **The
per-IP rate limit is enforced against the real client address**, per §7.5
requirement 6: two clients presenting different forwarded addresses (distinct
IPv4 addresses, or IPv6 addresses in different /64s, §5.4) through the loopback
proxy are limited separately, and a client-IP header arriving from a
**non**-loopback socket peer is ignored (mutation: trust the header
unconditionally, then assert that 1,000 guesses bearing 1,000 distinct forwarded
addresses are still throttled — the socket-peer mutation is the complementary
one, and is caught by asserting two honest clients are *not* throttled
together). **No log line contains a raw `{deviceId}`, and any log that records
one carries a stated retention bound** (mutation: log the request path verbatim
— the body-logging vector above still passes, because the identifier is in the
path and never in a body, and §7.3's own reaping never reaches it). **A
`Bearer` value that is not valid base64url, or whose bytes are not well-formed
UTF-8, is rejected `401`** (mutation: decode with `U+FFFD` substitution, then
assert two distinct sync IDs differing only in an invalid byte do not resolve to
one store). **While the server-wide failure limit is saturated, a request that
resolves an existing store still succeeds** (mutation: apply the limit to all
requests,
which converts a nuisance control into a total outage any attacker can trigger).
This vector protects availability, not secrecy: a `429` and a `404` are equally
informative to a guesser, which is why §8 rests its enumeration argument on
identifier entropy rather than on this budget.

**Creation is separable from lookup, and both halves of the enumeration
oracle are closed**
`GET /v1/store` for an unknown `id_key` returns `404` and **creates nothing** —
asserted by re-issuing the same `GET` and requiring a second `404`, then
requiring the store list to be unchanged (mutation: create on absence and return
`200`; a test that only checks the status code passes, because the second `GET`
then legitimately returns `200` for a store the first call made). `POST
/v1/store` against an existing `id_key` returns `409`, leaves the epoch
byte-identical and does not touch `devices` (mutation: re-mint on `POST`, which
presents every attached device with a spurious reset and is invisible to any
test that only reads the status code).

**All four store-resolution outcomes increment the §5.4 budget, and success does
not.** Asserted by driving each of `401`, `403`, `404`-on-store-scoped and
`409`-on-create to saturation independently, and by driving a long run of
*successful* resolutions and a successful creation against a budget that must
not move (mutation: count only `401`, which is what an earlier draft did and
which leaves the enumerating request — well-formed, structurally valid,
resolving to some `id_key` — costing an attacker nothing at all; the mutation
passes every test that exercises malformed `Bearer` values). The complementary
mutation is to count successful resolutions too, which throttles an honest
device's ordinary polling and is caught by the success run.

**The creation cap bounds store rows independently of the failure budget**: a
run of successful creations is refused at the §5.4 rate while an unrelated
existing store still resolves (mutation: fold creation into the failure budget,
so a single honest first pairing consumes the guessing allowance, or drop the
cap entirely, so an attacker converts an unbounded creation right into stored
rows the sweep only reaches 30 days later).

**One address cannot spend the creations every address shares**: an address
past its per-client-IP share is refused while another address still creates,
an IPv6 address shares its /64's share, a refusal by the per-IP row leaves the
server-wide row unspent, and a creation that fails gives the address its token
back (mutations: drop the per-IP row, which lets one address hold every honest
first pairing out for the rest of the minute; charge the server-wide row before
the per-IP one; drop the refund).

**Large-body requests in flight are bounded per address and server-wide**:
with a request of each counted route held open mid-body, one more from the same
address is `429` with `Retry-After` while another address is served, a lookup
from the first address is not refused, one past the server-wide cap is `503`
with `Retry-After`, and a slot is free again once its request ends, by
completing, by failing part-way, or by a body that does not arrive within the
deadline, whether it trickles in or stops arriving altogether, plain or gzip
(mutations: count nothing, which is the server these rows were added to; read a
body without a deadline, which lets one trickling client keep its slot; count
the body's bytes in an `async*` generator, whose cancel waits on a client that
has fallen silent). A manifest `GET` reads the manifest a bounded chunk
at a time as the response is consumed, and a manifest replaced, or a read that
fails, part-way through is a response cut short that the client fails rather
than a body spliced from two manifests or ended cleanly (mutations: answer from
one whole read; end the stream without an error). A blob `GET` likewise
streams its file, and a file gone part-way fails the stream with an error that
names no path (mutations: read the file whole; let the file error escape).

**The free-space floor refuses writes and nothing else**: below the floor a
blob `PUT`, a manifest `PUT` and every checked blob of a batch upload are
`507` and store nothing, while lookups, blob and manifest `GET`s,
`POST /v1/blobs/missing` and deletes succeed; a manifest `PUT` no larger than
the device's stored manifest is admitted and a larger one is not; a floor of
zero is never read, and a reading that fails admits the write (mutations: never
refuse, the server before the floor; refuse every manifest `PUT`, which leaves
a user only deletes to free space with; admit a larger replacement).

**User-visible sync obligations.** With `sync_exclude_imports` on, an imported
dance that no published record cites is absent from this device's manifest,
while an imported dance a published program cites is still published — asserted
over a library holding both (mutation: withhold every imported dance, which
passes any test that only checks the uncited one and silently drags the citing
programs out of sync by the §6.9 closure). The setting filters **upload only**:
with it on, a peer's imported dance still applies, and a second pass makes no
further request for it — the mutation that also filters the download side does
not converge and is detected by asserting the pass count, not the local state.
Turning it on removes nothing from a peer. The **partial-venue hint** appears on
a venue whose `deviceLocal` fields are empty while sync is enabled, is derived
rather than stored, and **names the local-only fields** rather than promising
that contact details do not travel (mutation: assert the hint text does not
claim contact details stay on the device — `venues.notes` is `shareable`, so
that claim is false and the hint is where a user would read it). The six
**§6.14 user-visible obligations** are present: sharing is not collaboration,
shown where a second person can be added; no recovery and no revocation, shown
in the pairing flow; sync is not backup, shown wherever success is reported;
the approaching-expiry warning; the explicit create-or-connect choice; and the
explanation and confirmation required before replacing a previously used
missing collection. The first-time `404` vector separately proves that a newly
entered ID reports missing rather than presenting the replacement flow. The
mutation for the first three is to move
the text into help or onboarding — every screenshot test still passes, and the
user who needed it at the moment of the decision never sees it. The mutation
for the third specifically is to show it only at pairing: the status line
reporting a successful sync is what a user reads as "my data is safe". The
replacement mutation is to issue `POST` before confirmation; cancellation MUST
leave that mutation observably red.

**Client isolate and robustness.** Hostile peer blob: a malformed date rejects
one record without aborting the batch or escaping the isolate. **An undecodable
local transcription is withheld on every publish path** — asserted separately
against the fresh-attach snapshot, the dedupe plan and the merge-candidate
build, because publishing is not funnelled through one chokepoint (mutation:
guard only one of them — the others still build blobs straight from model
objects, and the record goes out with an empty `figures` array that overwrites a
peer's readable copy). Earlier text listed the record-body read as a fourth
publish path and made it the mutation target; it is an inbound overlay read, and
a guard there protects none of the three. **And the withhold says so**: each of
the three raises a report the pass surfaces as a notice, asserted per path and
per stored column, each path driven by its own entry point rather than through a
delegation to another (mutation: emit the report for the figures column only —
an undecodable tune list satisfies every figure-shaped assertion while going
unreported, which is how four earlier guards passed over it). The complementary
vector is that a **healthy** library is unaffected: no new key appears in its
blobs, it raises no withheld report, and its archive stamps the same envelope
version as before (mutation: emit the key, report unconditionally, or bump the
version unconditionally — each is invisible to any test that only exercises the
undecodable row). **An interrupted
pass leaves no partial apply** — kill the isolate mid-apply and assert the
library is exactly pre-pass or exactly post-apply, never between. The
complementary assertion is that a pass killed *after* step 7 and before step 8
leaves the applied content in place and the baseline unadvanced, and the next
pass publishes it (mutation: roll the apply back on any pass failure, which
reads as the safer behaviour and discards a peer's record on a transport
error). **At most one pass is in flight**: a trigger firing mid-pass is
coalesced into at most one queued follow-up, asserted by holding a pass open and
firing every §6.12 trigger at it (mutation: start the second pass concurrently
and let the slower, older one finish last — assert the published manifest and
the stored baseline are the newer pass's, since the server has no
compare-and-swap to catch it). **An app with no sync ID configured makes no
sync-related network call of any kind**, asserted over a full app lifecycle
including every §6.12 trigger — launch, the debounced post-change interval, and
a manual "Sync now" (mutation: have the client `GET /v1/store` to discover
whether a store exists before checking whether one is configured — every
functional test still passes, because a configured app behaves identically, and
the only symptom is that an app the user never opted in with is talking to
Athenaeum). **A `Content-Encoding: gzip` body inflating past §5.4's limits
aborts mid-stream**, asserted by feeding a body that expands beyond 10× or 32 MB
and observing that the abort happens before the full inflation is allocated
(mutation: inflate to completion and then compare the size — the limit is still
enforced and the cap still reported, so every size-rejection test passes, while
the memory the cap exists to bound has already been committed. This applies
identically to the client and the server, since §4 puts the limit on the
receiver). **A server presenting an untrusted, expired or wrong-host certificate
is refused, and no request carrying `Authorization` is issued to it** (mutation:
install a `badCertificateCallback` returning `true` — the endpoint is still
`https`, the per-hop table still passes in full, and the sync ID is readable by
anyone able to present a certificate; a test asserting only on the URL scheme
cannot fail here). **No certificate-validation escape hatch exists in the client
source at all** (mutation: add a `badCertificateCallback` behind a debug flag
defaulting to off — the behavioural vector above still passes, because the test
build takes the default; only a source scan sees it. This is why the property is
owned by a standing ratchet and not by the unit that builds the client). **A
`localhost`-prefixed public host is refused** (mutation: test the loopback
exemption with `startsWith` or `contains` rather than an exact host match —
`http://localhost.example.com/v1` is then accepted as exempt and the sync ID
goes out in plaintext to a registrable domain). **`http://[::1]` and
`http://127.0.0.2` are refused** (mutation: implement the exemption as a
loopback-*range* test, such as `InternetAddress.tryParse(host)?.isLoopback` —
this is a distinct implementation from the one above and neither test catches
the other, since a range test rejects `localhost.example.com` correctly while
admitting every address §5 excludes). **A `302` to a foreign https host is
refused, and no request carrying `Authorization` is issued to it** (mutation:
validate only scheme, userinfo and port — every cosmetic check still passes and
the sync ID, and with it the whole read, write and `DELETE` capability, leaves
for an attacker-controlled origin on the first hop). **§6.12's triggers behave
as specified**: *Sync only on Wi-Fi* defaults to on; on a metered connection no automatic pass runs and a
manual attempt names the setting rather than failing; and a pass suppressed
for either reason runs at the next trigger without user action (mutation: treat
a suppressed pass as a completed one — nothing reports an error, and the device
simply stops syncing on any connection it considers metered, which the user
experiences as sync having quietly stopped working). **A transient failure is
retried by itself and a needs-you one is not**: an unreachable server, a
timeout, a `5xx` other than `507` or a `429` schedules one retry on the §6.12
backoff, never sooner than `Retry-After`, while a `507` or `422` schedules
none (mutation: drop the transient test — every retry test still passes, and a
store that is full is hammered every few minutes against §5.3's rule). **A
`429` part-way through record downloads stops them and reports nothing**: what
was fetched is applied, nothing else is baselined, the pass fails as
transient, and the next pass fetches only the rest (mutation: treat it as any
other non-success response — every record after the limit is reported as
skipped and the pass completes). **The same holds for a batch, which also
keeps what arrived**: a `429` on the second `POST /v1/blobs/batch` stops
downloads with nothing reported and the next pass asks only for the rest
(mutation: report the batch's records as refused), and a connection dropped
part-way through a batch keeps and applies the blobs that arrived whole
(mutation: discard a batch's blobs when its stream breaks). **A missing frame is
a `404`** (mutation: drop the frame — the record is silently not fetched and
never reported). **A server without the batch route is asked once per
session**: `400`, `404`, `405`, `413` and `501` each fall back to single
requests with nothing reported, as does a malformed batch, which keeps the
blobs that arrived (mutation: do not remember the fallback — the next record
asks for a batch again). **Uploads go in batches of at most 50, and a refusal
inside one is its single `PUT`'s**: a `507` or `422` result stops the upload as
that blob's `PUT` would, counting every blob the batch stored as progress
(mutations: ignore the refused result — the pass publishes a manifest naming a
blob the store refused; or count no stored blob — a full store reads as no
progress). A `429` or `503` answering a batch stops the upload, and `400`,
`404`, `405`, `413` and `501` fall back to single `PUT`s for the session
(mutations: fall back on `429` — the next request meets the same limit; do not
remember the fallback). A blob over the blob cap is not sent at all (§6.9; mutation: batch it —
its `413` refuses every blob beside it). **Text every device already had over a
limit is cleared by shortening it on one** (§6.9; mutation: leave every
held-back record out of the merge — the other device keeps its long copy). **A
deletion sent with cut text settles on every device, and leaves the full text
with a device that has it** (§6.9; mutations: keep the record's own date — each
device reports two versions and the record stays; or apply the cut text —
restoring a program brings its venue back without its notes; or compare the text
an already deleted record publishes instead of the text it stores — the second
deletion it receives cuts it; or compare whole bodies — a deletion after an edit
to another field cuts it; or leave out a deletion that waits for a citing
program, or the clock repair of one). The fallback is forgotten on a new
store epoch and carried into the sync isolate. **A
newer envelope is reported as `newerWireVersion`, a newer one that also adds
a key included** (mutation: run the exact-key check before the version check —
the plain `v` bump still passes, and the newer envelope that adds a key is
reported as malformed). **A peer manifest naming a record kind this build
does not know still delivers its known records and reports `newerRecordKind`**
(mutation: decode it strictly — every record that peer holds is skipped). **A
body field this build does not sync is kept and shared back byte for byte** — top level, nested object and id-keyed list item;
unknown or known but private — so the device's rebuilt wire hash equals the
peer's, and it survives the device's own edit (mutation: drop the kept parts
from the snapshot — the record publishes without the field, and its hash
differs from the peer's at the same `updatedAt`). **A part it cannot keep
refuses the record as `newerRecordFields` or `newerFigures`** (mutation: let
figure decoding drop the key — the dance applies, truncated). **A tie in kept
parts is left to a device that understands them** (mutation: settle it as a tie
in nothing the user is shown — the copy without the newer field can win
everywhere; on a natural-key collision, compare the known parts only — the
inbound copy wins on every device). **A restore of either mode or an archive import
keeps the parts kept for every record, those it writes included** (mutation:
clear the rows of the records a restore writes, or the whole table after a
replace — the restored copy is stamped newer, `SyncMergeEngine.plan` uploads a
body without the field, and it is stripped from the peer everywhere; a test
pins both modes, and that the row of a record a replace left out is dropped by
the next snapshot). **After an upgrade that starts syncing a kept field, the record
holds it and the kept copy no longer wins** (mutation: keep putting the kept
copy back — the user's edit to the now-synced field is shared with the old
value). These are client-side and
are grouped here rather than under **Server** because the server never parses
record content beyond §7.2's checks — a server suite written from a list that
included them would be testing rules its implementation is forbidden to have.

**Server, `POST /v1/blobs/batch`.** Every requested hash is answered once, in
request order; a hash with no reference in the current epoch, or whose file is
gone, is *missing* (mutation: emit *not sent* for it — the client asks again
forever). The byte cap ends the response's blobs at a prefix and lists the rest
as *not sent* (mutation: drop the cap). The response is streamed: a blob deleted
after the first frame has been read comes back *missing* (mutation: build the
whole body before returning it). A request naming more than 200 hashes is
`413`, and a store that does not resolve is a failed resolution under §5.4
(mutation: answer its `404` without counting it). `gzip` is used when accepted
and not when refused with `q=0`. A batch costs 1 + ⌈*n*/20⌉ on both request-rate
rows and one that overdraws either is refused whole, with a `Retry-After` that
covers the same batch sent again (mutations: charge one token — a full batch
then costs what a single `GET` does; skip the per-store row; trim instead of
refusing); a batch for a store that does not resolve costs only its request
token (mutation: charge before the lookup).

**Server, only whole records.** A blob that is not JSON, is JSON but not a
record, lacks any envelope key, or carries a mistyped envelope or body value is
`422` and is not stored, on both upload routes; the same record without the
fault is `201`, at a known and at an unknown `v` (mutations: return early for a
blob without `kind`, `id` and `body`; skip the type check; run it only for a
known `v`). Every wire path admits the JSON type the codec writes there and
refuses the others (mutation: declare a number field as text).

**Server, suspension (§7.6).** Every route answers `403` for a suspended ID and
leaves its store as it was (mutation: check only store creation). An upload
authenticated before the suspension whose body arrives after it stores nothing,
for a blob, a batch and a manifest, and a `POST /v1/blobs/batch` or
`POST /v1/blobs/missing` is refused (mutation: check only at authentication). A
sweep long past the disuse TTL, and a restart, remove no store, blob or queued
file (mutations: drop each exemption in turn). Nor does a sweep that had already
listed them when the suspension came (mutation: drop the check in each
deletion's transaction). A lifted suspension's number names
no later one (mutation: number rows without `AUTOINCREMENT`). After the operator deletes the
store its files are removed and `POST /v1/store` is still `403`; after a lift it
is `201`. A lifted store survives the next sweep (mutation: keep its old
`last_seen`).

**Server, `PUT /v1/blobs/batch`.** Each blob is answered in request order with
the status its own `PUT` would get — `201`, `200` for a held hash, `422` for the
allow-list and `400` for a body that does not hash to its frame (mutations:
skip the hash check, or the record check of §7.2 — the batch then stores what a single
`PUT` refuses), and a held hash whose file was lost is written back. Once a new
blob would pass the quota, it and every later new blob is `507` and the earlier
ones are stored and charged (mutations: let a later, smaller blob in; stop
counting stored blobs against the quota). A blob whose deletion is pending in
the current epoch is not charged twice when uploaded again. More than 50 blobs
or a blob over the cap is `413`; a duplicate hash, a cut frame or a frame of
another status is `400`; none of them stores anything. A store that does not
resolve is a failed resolution. A `gzip` body compressed past 10× is accepted.
A batch upload costs 1 + ⌈*n*/10⌉ on both request-rate rows, held blobs
included, and one that overdraws either is refused whole, storing nothing, with
a `Retry-After` that covers the same batch sent again (mutations: charge one
token; charge one per 20 blobs, the read's rate; round down); a batch for a
store that does not resolve costs only its request token.

A blob uploaded but not yet manifested survives a concurrent peer's manifest
`PUT` and survives the sweep (mutation: collect every unreferenced blob
regardless of age — the two-device interleave of §7.3 then deletes it, which is
the whole defect). Every store (re)creation mints an epoch no peer has seen
before (mutation: derive the epoch from the `id_key`, so a `DELETE /v1/store`
and recreate reproduces it and no peer ever fresh-attaches). Concurrent
creators of the same store observe the same epoch. A manifest `PUT` carrying a
stale epoch is rejected `409` and does not land. A blob `PUT` whose body does
not hash to its path segment is rejected, and a `PUT` to an existing hash does
not replace the stored bytes or refresh `uploaded_at` (mutation: touch
`uploaded_at` on the no-op — a client that re-uploads the same never-manifested
blob each pass then holds it past every grace window, indefinitely). A
structurally valid but weak user-chosen ID is
**accepted** by the server (mutation: re-run the client's strength estimator
server-side — the test fails as soon as the two implementations disagree, which
is the lockout). A blob `GET` returning `404` skips and reports the record and
leaves the baseline unadvanced, rather than deleting it.

## 10. Deferred

The following are recorded as known and are not specified here:

- Dance dedupe runs only at fresh attach, so a dance can fork permanently.
- **A user-chosen sync ID may be weaker than the ~2⁴⁰ reference** (§8). The
  strength score warns and blocks nowhere, so nothing enforces a lower bound on
  a chosen ID. Client-side placement was worse: any component that refuses an ID
  refuses access to the store it addresses, and a cross-version estimator
  disagreement locks a user out of data their own ID names. Server-side
  placement is now *possible* — §5.2's `POST /v1/store` is a locatable point of
  choice, which it was not when this limitation was written — and was declined
  on re-affirmation rather than being unavailable; §8 records the re-derivation.
  The residual risk rests on identifier entropy alone and is borne by the user
  who dismissed the warning; §5.4's limits do not bound it, because a refused
  guess remains an answered one. At the ~2⁴⁰ bottom of the warned range that is
  about seven expected findings per year against 500 stores from a
  hundred attacking addresses, and about seventy from a thousand (§8). Generated
  IDs, which is the default, are unaffected at ~2⁵².
- Equal `updatedAt` with differing bodies does not converge on its own on the
  paths that compare one record against its own counterpart (§6.2 step 5,
  §6.3). It is queued for the user's choice on every device that sees it, and
  converges once anyone decides; until then the devices differ. No automatic
  rule decides it: the non-convergent ones disagree forever, and a convergent
  one discards an edit without asking (@ibanner56's ruling, 2026-10-02). The
  one exception is a tie in which nothing the user is shown differs, which a
  convergent rule settles (§6.3).
  §6.10's dance merge is not an exception: having already collapsed two rows
  into one, it has the surviving UUID to order by, and takes that row's value.
  These paths differ in what they can still decline to do, not in how they read
  a clock.
- **The baseline-absence guard diverges by design** (§6.4). Where §6.4's copy
  fires, the creating device reports and keeps its row while the deleting
  device applies its own tombstone and reports nothing, so the two hold
  different states permanently until a human acts. That is the intended trade —
  a reported divergence in place of a silent loss. **§6.6 step 2's copy
  is deliberately not listed here.** It routes to `review_queue` instead of
  reporting, so its divergence lasts until the user answers a question they
  were actually asked, rather than until a human happens to notice a report.
- **The guard's window can close before the competing tombstone arrives.** Its
  condition is absence from *this device's* baseline, and the baseline advances
  as soon as any peer is observed carrying the record's hash (§6.3 step 9). A
  third device that merely holds the record *live* therefore discharges the
  condition while establishing nothing about the deletion, and a peer holding
  the competing tombstone that syncs afterwards is resolved silently — the
  original defect, one pass later, in a three-or-more-device topology. The
  narrower conditions that would close it are not available from the structures
  this design has: the baseline stores a content hash, not whether the peer
  carrying it held the record live or deleted. Closing it properly means
  flooring creation against a per-device monotonic high-water mark — a hybrid
  logical clock in all but name, which is a larger change than this deferral
  and belongs to whoever revisits §6.4's stamping table. Recorded rather than
  quietly scoped around: the guard covers the two-device case and the first pass
  of the general one, and does not cover this.
- Pepper rotation is impossible for inactive stores as specified.
- The `T₀` backfill is per-device and can resurrect some pre-migration
  deletions; accepted for beta.
- Alerting, retention proof, break-glass authorisation and lost-ID support were
  operational prerequisites of shipping, not of implementation. The procedures
  are in `docs/dev/athenaeum-operations.md`, and W16 exercised each of them
  (`.github/tracking/adr-004/evidence/W16.md`).
- A privacy-policy amendment was a blocking prerequisite of shipping, and is
  done (#1115, #1330).
- **Pinning a self-hosted server's certificate on first use.** Self-hosting
  requires a publicly-trusted certificate on a routable name whenever the sync
  set contains a phone (§5), which is most of them, and that is a real cost
  against the ADR's hard constraint 4. Two desktops can use a private CA in the
  OS trust store instead, at the blast radius §5 sets out. A sanctioned
  pin-on-first-use — the user records one specific server certificate
  fingerprint, which is not a general trust anchor and does not reopen the hole
  §5 closes — would remove that cost. It is not specified here because it needs
  a rotation story and a change-of-fingerprint UX that this design has not
  worked through, and because the DNS-01 path exists today. The maintainer
  reviewed this trade and accepted it on those terms, keeping pinning available
  as the way to remove the cost later; it is deferred rather than rejected.

## Wire version history

`syncWireVersion` (`sync_codec.dart`) is the envelope version `v` that every
record blob and manifest carries (§4.3, §4.5). Every bump appends its entry
here, in the same PR; `tools/ci/check_version_history.py` fails a PR that moves
the constant without the matching entry. A wire change that no release carries
yet joins the current version and amends its entry instead (§7.2, "An
unreleased `v`"); the gate cannot see that case, because the constant does not
move.

- v1: the envelope this document specifies. A client refuses a record blob or
  manifest written at a higher `v` and reports it as written by a newer build
  (§4.3, §6.9). The server rejects a manifest whose `v` it does not know, and
  does not reject a blob solely for an unknown `v` (§7.2). Carried by every
  release since v0.3.1-beta.
