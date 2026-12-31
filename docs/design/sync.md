# Design: Device Sync and the Athenaeum protocol

> **Decision record:** [ADR-004](../adr/004-device-sync-and-athenaeum.md).
> **Normative specification:** [sync-spec.md](sync-spec.md).
> **Execution plan:** [sync-implementation.md](sync-implementation.md).
>
> Four documents, four jobs. The ADR decides *what* we build and why. The
> specification states *what a conforming implementation must do*, without
> argument. The implementation plan sequences the work — units, dependencies,
> checkpoints — and carries no behaviour of its own. This document holds the
> *reasoning* — the alternatives considered, the defect each rule prevents, and
> the drafts that were wrong. Build from the specification; come here to find
> out why a rule is the way it is.
>
> If the ADR and this document disagree, the ADR wins. If the specification and
> this document disagree, that is a defect in one of them.

**Status: design rationale. ADR-004 is `Accepted`; the protocol is
implemented.** Every work unit W0–W18 has landed: the engine, the client
(`app/lib/src/sync/`) and the Athenaeum server (`server/lib/src/`) merged via
PR #1328 and the per-unit PRs behind it, and Device Sync is reachable from
Settings ▸ Device Sync. The beta (C6) and ship-gate (C7) checkpoints are still
outstanding. Earlier groundwork includes the v25 schema migration (shipped
early so its soft-delete columns hydrate across devices before sync code
depends on them), the privacy-policy
amendment (#1115), the standing-invariant ratchets (#1118), and shareable-text
normalisation on every write path at schema v29 (#1119). ADR-004's
*Implementation status* is the authoritative list; if this line and that section
disagree, that section wins.

## Vocabulary

| Term | Meaning |
| --- | --- |
| **Device Sync** | The user-facing feature. |
| **Athenaeum** | The store Device Sync talks to. Default `https://athenaeum.callerscompendium.com/`; user-editable. |
| **sync ID** | Diceware passphrase naming one store — its address on the server. Classified `storeAddress`; not a credential or a secret. |
| **device ID** | Random opaque base64url identifier minted per attachment: on opt-in, and again on every later attach, because detach erases it, and on a library restored from a device backup, which erases the copied one at start-up (spec §3.3). Classified `protocolIdentifier`: it travels in manifest envelopes and request paths as an opaque routing key, and is **never adopted from a peer**. Not `deviceScoped`, which means never transmitted by any route. See "what `EgressClass` actually governs". |
| **epoch** | Opaque 128-bit random value the server stamps on a sync ID at creation. |
| **record** | One syncable row — a dance, program, tag, choreographer, published source, custom field def, difficulty level, venue, settings key, glossary entry, figure note, or event rule (the twelve kinds under *Record kinds*). |
| **blob** | One record, serialised and content-addressed. |
| **manifest** | One device's map of kind → record id → content hash. |
| **baseline** | The manifest a device last successfully synced, held locally. The merge base. |

## What travels

Device Sync holds no allow-list. It reads `EgressClass` from
[`field_registry.dart`][registry] and
[`settings_registry.dart`][settings], the same source of truth the CI ratchets
enforce and [data-classification.md](../dev/data-classification.md) renders.

[registry]: ../../packages/compendium_core/lib/src/privacy/field_registry.dart
[settings]: ../../packages/compendium_core/lib/src/privacy/settings_registry.dart

| Class | Behaviour |
| --- | --- |
| `shareable` | Serialised into blobs and uploaded. |
| `deviceLocal` | **Never serialised.** Omitted from the blob entirely — not nulled, not emptied: absent. |
| `deviceScoped` | Never serialised. |
| `derived` | Never serialised; rebuilt locally on arrival. |

A *column* with no classification cannot exist: that half of the coverage
ratchet reflects over the drift schema, so it sees every column and CI fails on
a gap.

**Settings keys are different, and the serialiser must handle it.** Their half
of the ratchet walks the source for `const String …Key = '…';` declarations
(originally only `k…Key`; widened after the 2026 audit found core's un-prefixed
migration markers escaping it, and again in the pre-release audit to untyped,
`final` and `static` member declarations and to the keys passed to calls on
a `settings` / `_settings` receiver and to `persistSetting`), so it covers
only keys that exist as declared constants. The editor drafts do not:
they are built at runtime from a prefix (`editor_draft:<id>`,
`program_editor_draft:<id>`) whose constants are named `…KeyPrefix` and are not
matched by that pattern.

This design found that gap while checking an earlier review round and filed it
as #923; the maintainer ruled both prefixes `deviceScoped`, and #973 closed it.
`settings_registry.dart` now carries `settingsPrefixClassifications` alongside
the exact map, and `classifySettingsKey` resolves a runtime key against both —
exact first, longest matching prefix second. Both keys that motivated this
paragraph are classified today, and being `deviceScoped` they are excluded from
sync by the ordinary allow-list, not by the fallback.

Two obligations survive that fix. The serialiser MUST resolve through
`classifySettingsKey` rather than reading the exact map directly, because a
prefix classified `shareable` — `program_template:`, `saved_search:`,
`wording_lesson:`, `wording_lesson_used:` and `sync_capabilities:` are — would otherwise resolve to nothing and be
dropped from sync. That failure is safe but invisible — fail-closed produces
exactly the outcome a correct lookup produces for a `deviceScoped` prefix, so
the bug is indistinguishable from the rule working, and the coverage ratchet
cannot see it because the registry entry exists and it is the *lookup* that is
wrong. And `classifySettingsKey` still returns null for a key in neither map,
so a genuinely unclassified key remains possible; fail-closed is what makes
that safe. `sync-spec.md` §3.3 states both rules, and filtering is expressed as
an allow-list of `shareable` keys precisely so that an unclassified key is
excluded by default rather than admitted by default.

**A record whose every field is `deviceLocal` produces no blob at all.** No
current record is in that position; venues are the closest, and their identity
fields are `shareable`.

### Record kinds

Twelve kinds produce blobs:

`dance` · `program` · `choreographer` · `tag` · `publishedSource` ·
`customFieldDef` · `difficultyLevel` · `venue` · `setting` · `glossaryEntry` ·
`figureNote` · `eventRule`

`eventRule` (#2340) is one of the caller's event rules (Experimental); it has
a codec of its own and waits behind the `eventRules.v1` capability (spec §4.3,
§6.15).

`glossaryEntry` and `figureNote` (#709) are the user's own glossary entries and their notes on
built-in figures. The archive does not carry them, so their bodies have a codec
of their own rather than the archive's shape; they are published only once
every attached device can read them (spec §6.15; the user's own terms and
figures, #1023, wait for `glossary.v2` rather than `glossary.v1`), and a
glossary entry's kind and payload travel as stored text so sync carries an
entry a build cannot read byte for byte (spec §4.3).

Join rows are **not** separate records. They ride inline with their parent
exactly as the archive codec already models them — a dance carries its
`authorIds`, `tagIds`, links, citations and custom-field values; a program
carries its slots. This keeps the merge unit equal to the thing a user edits.

Per-record blobs mirror the codec's existing shape rather than fighting it:
`archiveToJson` already emits choreographers, tags, published sources and venues
as **top-level arrays**, siblings of `dances`.

### Identity and collision reconciliation

Records sync under their existing UUID, so identity survives a rename — the name
is a field, not the key.

Four kinds carry `UNIQUE` natural keys — `choreographers.name`, `tags.name`,
`custom_field_defs.key`, `difficulty_levels.label` — so two devices that
independently created "Bob Smith"
hold one entity under two UUIDs. Inserting the second violates the constraint and
fails the entire apply transaction. Applying a record of those kinds therefore:

1. **UUID known locally** → update, last-writer-wins on `updatedAt`. If the
   update would move the record's natural key onto a name another local row
   already holds, it collides exactly as an insert would. It does **not** merge
   silently: two local rows are involved and they may be two different people, so
   it routes to the review queue (see *`deviceLocal` fields must be coalesced*).
2. **UUID unknown, natural key matches a local row** → same entity, created
   independently. Reconcile silently: pick the survivor by the canonical
   tie-break, merge field values by recency, coalesce `deviceLocal` fields, remap
   every reference, drop the loser.
3. **Neither** → insert.

Difficulty levels use fixed IDs for the three shipped entries. A shipped ID is
the canonical identity when present, even if its label was renamed locally;
unknown custom IDs with the same normalized label reconcile to the existing
entry, and all affected dance references follow the surviving ID.

Step 2 is **silent in the common case** — no prompt, no review queue. At beta
scale the collision is routine and per-entity prompts would be noise.

It is not silent where the reconciliation would resolve a local row **out of
existence** and no peer manifest was ever observed to carry it. That pair routes
to the review queue instead (spec §6.6). A report would not do: the live local
row still holds the `UNIQUE` name the peer's tombstone needs, so the tombstone
has nowhere to be stored, and the baseline never advances for a record this
device did not store — so the identical pair would be raised again on every pass
for the life of the install, offering a choice the report cannot carry. The
choice is a real one and only the user holds it: whether the name they created
here is the record they deleted on the other device.

#### The canonical tie-break

**The lexicographically smaller UUID always wins.** One rule, used by every
"which record survives" decision in this design — entity reconciliation here and
the fresh-attach dance merge alike.

The rule has to be *symmetric*: both devices must independently compute the same
survivor from the same pair. The natural implementation — "keep my local row, map
the incoming id onto it" — is not, and does not converge. A keeps X and maps
Y→X; B keeps Y and maps X→Y; neither manifest ever advertises the id the other
kept, so neither side can even detect the standoff, and the pair reconciles
forever. A third device attaching later picks a third outcome. Comparing UUIDs
costs nothing, needs no extra state, and gives every device the same answer.

Identity and content are chosen by **separate rules**, and both are needed:

| Decision | Rule |
| --- | --- |
| Which UUID survives | Lexicographically smaller — never `updatedAt` |
| Whether the survivor exists | Greater `existenceAt` — never `updatedAt` |
| Which field values survive | Last-writer-wins on `updatedAt` |
| Which `deviceLocal` values survive | Coalesce — see below |

**Existence has to be restated here for the same reason recency does.** This path
never reaches the merge table, so a rule that lives only there does not apply to
it — the argument this section already makes for recency, and the reason
*Reconciliation respects recency* is a test. Without the second row, a natural-key
collision resurrects deletions: device A creates choreographer "Bob Smith" and
deletes it; device B, offline, independently creates its own "Bob Smith", still
live and with a newer `updatedAt`. The names match and neither UUID is known to
the other, so this is step 2 — and "merge field values by recency" alone would
carry B's live state onto the survivor and silently undo A's deletion. Comparing
`existenceAt` gives the tombstone precedence, exactly as it does everywhere else.

Choosing *identity* by `updatedAt` would be unstable: `updatedAt` moves, so the
survivor could change on a later pass and the remap would never settle. Choosing
*content* by the tie-break rather than by recency would reintroduce the exact
defect the merge table exists to prevent — an older duplicate silently clobbering
a just-edited record. Device A edits a choreographer's `website` at 17:00; stale
device B holds an independently created row with the same name and a far older
`updatedAt`. That pair is handled **here, not by the merge table**, so the
recency rule has to be restated on this path or it does not apply at all.

##### Resolution rules must be symmetric

> **Every rule that decides which of two records survives, or how a conflict is
> broken, must be a pure symmetric function of the two records — never a
> function of "local" versus "incoming".**

Stated normatively for the same reason as the `updatedAt` invariant, and from the
same history: the device-relative rule has now been written three times, most
recently as a custom-field suffix rule introduced in the very revision that fixed
the other two. It is not obvious at the point of writing, because "keep mine,
file theirs under a new name" reads like a decision when it is really the same
non-decision taken twice — each device keeps its own and neither converges.

**A rule that has to say "local" or "incoming" to express which side wins is
wrong by construction.** Symmetry is checkable by inspection: swap the two
arguments and the answer must not change.

It implies a test shape too. **Every convergence test runs from both sides.** A
one-sided test passes against a non-convergent rule — which is exactly how the
custom-field suffix rule arrived with a test already written for it.

#### `deviceLocal` fields must be coalesced — but only for independent duplicates

`choreographers.email`, `choreographers.location` and `choreographers.deceased`
are `deviceLocal`. They are **never serialised**, so the peer's blob cannot carry
them and no copy exists anywhere else — not on the peer, not on the server.
Dropping the losing row destroys them outright.

This is not a corner case once the tie-break lands: a symmetric rule means the
incoming UUID wins about half the time, and those are exactly the cases where the
row holding the local `deviceLocal` values is the one dropped.

So **copy the loser's non-null `deviceLocal` fields onto the survivor before
dropping it**, preferring the survivor's value where both are non-null. The
values stay on the device that already held them; nothing new travels.

**This is safe in step 2 and only in step 2**, and the difference is structural
rather than a matter of likelihood:

- **Step 2 cannot blend two people's data.** The incoming blob carries no
  `deviceLocal` fields at all, so the only such values in play belong to the one
  local row. Coalescing preserves them onto whichever UUID survives; there is no
  second set to confuse them with.
- **Step 1 can.** A rename that collides involves **two local rows** — this
  device's synced copy of the renamed entity, on which its own user may have
  entered an email, and the pre-existing row it now collides with. Both may hold
  contact data, for what may well be two different real people.

Coalescing there would silently attach one non-consenting third party's email and
location to a row representing someone else — the precise data class this feature
exists to protect. **Step 1 therefore does not coalesce and does not merge
silently**: it routes to the existing review queue and asks. A rename that
happens to collide is rare, so this asks the user roughly never, and it never
fuses two people's contact details on a guess.

#### The remap is global, and durable

Reconciliation produces an **id remap** (`losing UUID → surviving UUID`) that
must be applied to more than the local join rows:

- **Local references** — `dance_authors`, `dance_interpreters`, `dance_tags`,
  `custom_field_values`, `dance_sources`, `dances.level_id`, and the saved
  searches that name the losing id (spec §6.6).
- **Every inbound record in the same batch.** The peer's dances and programs
  reference the reconciled entity by whichever UUID *it* used, which is the
  losing one whenever the local id wins. Applying them unremapped writes a
  dangling `choreographer_id` — and `dance_authors` → `choreographers` is a hard
  FK with `onDelete: cascade`, so under `defer_foreign_keys` the violation
  surfaces at COMMIT, outside any per-record guard, **discarding the entire
  batch**.

The remap is **persisted** in an `id_aliases` table (`losing_id`,
`surviving_id`, `kind`), not re-derived each pass. Without it, a later blob still
referencing the losing id — from a device that has not yet reconciled, or from an
older manifest — reads as an unknown UUID and re-inserts the row the previous
pass just removed.

**Dance merges write aliases too.** The fresh-attach dance merge uses the same
tie-break and the same drop-the-loser pattern, so it inherits the same hazard:
`dance_links.target_dance_id` is a real FK to `Dances` (`DanceLinks.targetDanceId` in `tables.dart`), and a
third device holding a link to the merged-away dance would otherwise hit exactly
the dangling reference this table exists to prevent. Every "surviving record"
decision in the design writes its alias.

**Lookups chase the chain to a fixed point.** Aliases compose, and a single-hop
lookup is not enough:

1. B holds Y and C holds Z (Y < Z). They sync while A is offline → alias `Z→Y`.
2. A (holding X, X < Y) comes online and syncs with B → alias `Y→X`.
3. A stale blob referencing Z now needs `Z→Y→X` to reach a live row.

Resolving Z one hop yields Y — a UUID with no local row — which reproduces the
dangling-reference batch discard the table was added to prevent. Resolution
therefore follows the chain until it reaches an id with a live row, and
**superseded entries are rewritten in place** (`Z→Y` becomes `Z→X` when `Y→X` is
recorded) so chains stay short and cycles cannot form. Rewriting on insert also
makes the fixed point reachable in one hop in the steady state, leaving the chase
as a correctness guarantee rather than a per-lookup cost.

**The table is bounded by pruning, and the bound is content-based.** An alias is
needed only while some peer might still publish a record referencing the losing
id, so it is retired once **no current peer manifest lists that id**. Every pass
already fetches every peer manifest and re-evaluates reconciliation against all
of them, so the check costs nothing extra and self-heals: a peer that has not yet
reconciled still lists the losing id and keeps the alias alive; once the last one
drops it, the alias goes.

This is deliberately *not* time-based. An earlier draft bounded retention by "the
oldest attached device's last-sync watermark, which `GET /v1/store` already
returns" — and every clause of that was wrong. The endpoint returns epoch, device
list and quota usage, and nothing per-device. The server holds
`stores.last_seen`, refreshed by *any* device, and `manifests.written_at`, which
is when a device last *published* rather than when it last caught up — a device
can `PUT` hourly while never downloading the merge. And the quantity actually
wanted, "has this device reconciled past this merge", is a function of that
device's baseline, which is `deviceScoped` and never leaves it. The server cannot
know it, so no endpoint could return it.

The same draft claimed a stale peer "eventually ages out of the store itself".
There is no per-device aging: the only reaping is `DELETE FROM stores` on the
whole store, and any device's request refreshes the clock that drives it. Two
active devices keep a store alive indefinitely, so one peer that syncs once and
vanishes would have pinned every alias forever — reintroducing the unbounded
growth pruning was added to prevent.

The content-based rule has none of those problems because it reads only what the
client already holds: the peer manifests it just downloaded, whose `records` map
lists every id each device knows, tombstones included.

The residual case is a peer that has dropped the losing *record* while some blob
of its own still references it — impossible under correct behaviour, since
reconciliation remaps its own references in the same transaction, but not
impossible from a buggy or much older client. That degrades gracefully rather
than dangerously: an unresolvable reference is skipped and reported, never
applied with a dangling id, so the cost is one skipped record rather than a
discarded batch.

**Boundedness still has one operational dependency, and it is disclosed rather
than solved.** A device that stops syncing without being removed keeps listing
the losing id in its last-published manifest, and so keeps that alias alive
indefinitely — there is no per-device aging, and `stores.last_seen` is refreshed
by any device, so the store never expires while others use it. A client-side
detach helps only sometimes: it forgets the sync ID locally, and its best-effort
clean-up removes the manifest only when every entry is already carried by a
peer (spec §3.3) — a device that stopped syncing out of step keeps its manifest
in place. Pruning is therefore bounded in practice by someone removing the
devices that are genuinely gone — which Settings ▸ Device Sync ▸ *Other
devices* does, issuing `DELETE /v1/manifests/{deviceId}` for the peer the user
picks (issue #1360).

The failure mode is bounded and slow — one row per merge per abandoned device, in
a `deviceScoped` table of ids — so it is a housekeeping cost rather than a
correctness problem. The converse is the sharper case: removing a manifest for a
device that is merely *dormant* retires an alias it still needs. That self-heals,
because the device re-reconciles from the natural key on its next pass and any
reference it cannot resolve is skipped and reported rather than aborting the
batch; but it is the one path that can retire an alias while a live device still
holds the losing id, so it gets a test.

`id_aliases` is **`deviceScoped`** — a local remap of local row identity,
meaningless on another device and never serialised. Like the baseline manifest it
is a schema change **beyond the sync migration**, belonging to the sync
implementation rather
than the migration, and it must be classified in the PR that creates it or the
coverage ratchet fails.

#### Rewriting a reference must advance `updatedAt`

A dance's `authorIds`, `tagIds` and `customFields` are **not columns on
`dances`**; they are hydrated from the join tables on read
(`DanceRepository.listAll`, via `_authorsForMany` / `_tagsForMany`). Rewriting `dance_authors` therefore changes
the dance's serialised content while `dances.updated_at` stands still.

At equal `updatedAt` a peer **discards** the rewritten dance, and the two devices
stay diverged with no discriminator left to move. So **any reconciliation that
rewrites a referencing row must bump that record's `updated_at` and re-upload its
blob** — the general rule stated under *Content changes must move the
discriminator*, applied here.

#### Renames collide too

The constraint risk is not only an insert problem. A and B have both synced
choreographer X ("Bob Jones"); B separately holds Y ("Bob Smith" — a different
person). A renames X → "Bob Smith". On B this is step 1, because the UUID *is*
known, so a naive LWW update writes a name Y already holds and violates `UNIQUE`.

The apply transaction fails, and *Failure and offline* covers network and HTTP
faults only — so a retry fails identically forever and the device pair deadlocks
until a human renames one side. Step 1 must therefore test the incoming natural
key against other local rows **before** attempting the update.

**On collision it does not reconcile.** "Reconcile" throughout this document
means the silent step-2 mechanism — tie-break survivor, merge by recency,
coalesce `deviceLocal`, drop the loser — and that is exactly what must not happen
here, because two *pre-existing local* rows are involved and both may hold
contact data for different real people. The collision is queued for review
instead, per *`deviceLocal` fields must be coalesced*. The rename is not applied
and neither row is touched until a human rules.

#### Natural-key equality is an approximation, and it is the app's own

Reconciliation treats an equal natural key as an equal entity, so two different
real people named "Bob Smith" merge silently with no review path.

This is accepted because **it is the assumption the schema already makes**:
`choreographers.name` is `UNIQUE` (`Choreographers.name` in `tables.dart`), so one device cannot hold
two same-named choreographers today. Sync is not introducing the approximation,
only applying it across devices, and a review queue here would contradict what
the app already enforces locally. The failure mode is named rather than fixed.

**Custom-field definitions are the exception**, because merging them corrupts
data rather than merely conflating it. `decodeCustomFieldValue` does
`value = valueNum!` for a `number` field (`decodeCustomFieldValue`), so
repointing a value stored as `valueText` at a def of type `number` throws **when
the dance is loaded** — a crash on read, far from the sync that caused it.

Defs therefore reconcile **only when `type` matches**. On a mismatch both defs
survive, and the **tie-break decides which keeps the bare key**: the
lexicographically smaller UUID keeps `skill_level`; the larger is renamed. "Keep
mine, file theirs under a suffix" would not converge — each device would keep its
own type under the bare key and file the peer's under the suffix, leaving the two
permanently swapped and every dance showing its values under the opposite key
from its peer.

The new key is **derived from the losing UUID**, not from a counter —
`skill_level_7f3a9c2b`, taking the loser's first eight hex digits. The suffix is
a pure function of the losing UUID, so every device derives the same key without
coordinating, and a third device carrying a third type yields a third distinct
key instead of contending for the same one. A
counter would not be collision-safe: `custom_field_defs.key` is `UNIQUE`
(`CustomFieldDefs.key` in `tables.dart`), so minting a `skill_level_2` that already exists — created
by the user, or by an earlier reconciliation — violates the constraint, fails the
apply transaction, and fails every retry identically. That is precisely the
deadlock *Renames collide too* exists to prevent, and it would be reintroduced by
the mechanism meant to avoid a crash. Should a derived key collide even so — two
distinct losing UUIDs sharing a 32-bit prefix — the suffix becomes the losing
UUID in full, in a single step, rather than routing back through reconciliation,
which is what produced the collision and would simply produce it again.
Progressive lengthening was rejected for the same reason a counter was: each
intermediate length is a state two devices could disagree about, whereas one
jump to the full UUID gives every device the same second candidate and cannot
collide again, since distinct losers differ somewhere in their 32 digits.

That second candidate is coordination-free in the same sense the first is: every
device that escalates reaches the same key. But *whether* to escalate is not.
"Already taken" can only be asked of local state, and reconciliation runs against
whatever peer manifests a device has actually observed, so a device that has seen
the conflicting def escalates while one that has not keeps the short form. The
two are not forked — both rows carry the same losing UUID, so the first pass in
which those devices meet resolves them by the ordinary UUID-known-locally path,
and a residual name clash routes to the review queue. Worth separating out
because the coordination-free property is the thing an implementer will lean on,
and it is weaker in the escalation branch than in the derivation above it.

`sync-spec.md` §6.6 states the derivation normatively.

`venues` and `published_sources` have **no** `UNIQUE` natural key, so their UUIDs
cannot collide destructively. They insert without reconciliation, and the same
hall created on two devices arrives twice.

Reconciliation runs **inside the apply transaction, before** any record that
references the reconciled row, so no write ever lands against an id that is about
to be rewritten. It is re-evaluated against **every current peer manifest on
every pass**, the same way the content rule evaluates against all peers rather
than one — the alias table's self-healing depends on it, since a device that
learns of a merge late must still reconcile against it rather than treating the
losing id as unknown.

### The serialiser must filter — the codec does not

**This is the highest-risk detail in the design.**

The archive codec emits `deviceLocal` fields today, and it is right to:
`archiveChoreographerToJson` writes `email` and `location`, and the venue serialiser
writes the address block and both contact blocks. A local backup *should*
contain them.

So a sync implementation that reaches for `encodeArchive` and uploads the result
would ship precisely the data this feature exists to keep off our
infrastructure — and it would look completely reasonable in review.

Device Sync therefore serialises through a **classification-filtered** path that
consults `EgressClass` per field, and the property test named under Testing
exists specifically to catch a regression here. The server's generated
allow-list is the second line; neither is sufficient alone, because the client
knows about new fields first while the server fails closed on anything it does
not recognise.

### The device ID, and what `EgressClass` actually governs

An earlier draft called the device ID `deviceScoped`; a review pointed out that
this contradicts the term, since the ID plainly travels. Over-correcting to
`shareable` would have been worse, and would have caused a real bug: settings
sync would then carry `device_id` into a settings blob, and the receiving device
would adopt the sender's ID — two devices writing the same manifest.

A first attempt at a resolution amended the enum's own doc comment so that
`EgressClass` governed record *content* only, letting `device_id` be
`deviceScoped` and still travel in a manifest envelope. **The maintainer
rejected that**, and was right to: it makes egress depend on which part of a
request a value lands in rather than on the classification, and the ruling on
#923 turns on the absolute reading — it rejected `deviceLocal` for editor
drafts *because* `deviceScoped` means never transmitted by any route. Weakening
the term here would have silently weakened that ruling, in a file it does not
mention.

The ruling instead: **protocol identifiers get a class of their own.** The enum
gains a fifth member, `EgressClass.protocolIdentifier`, and `deviceScoped`
returns to the wording it had before this design touched it. A later round added
a sixth, `storeAddress`, for the sync ID itself — recorded below the table.

| | `deviceScoped` | `protocolIdentifier` | `storeAddress` |
| --- | --- | --- | --- |
| In a record blob | Never | Never | Never |
| In a request path or envelope | Never | Yes, to the configured endpoint only | Yes, in `Authorization`, to that origin only |
| Adopted from a peer | N/A | Never taken as this device's own | Never — entered or generated locally |
| Content | Any local value | Opaque, no user data by construction: random bytes a device minted, or a server-issued hash of data that server already holds | May be user-chosen, so may carry personal content |
| Retention | Local only | Stated, bounded, and disclosed | By server/proxy: never retained recoverably; never logged. Local persistence follows the settings classification. |

> **Amended 2026-10-14, by the maintainer's decision.** `protocolIdentifier` was
> defined for this device's own id: "opaque random bytes, derived from nothing",
> each installation minting its own, sent "for routing". Keeping peer manifests
> across restarts (#1757) filed two more values under it, because each is sent
> back to the store and `deviceScoped`'s "any route" is absolute:
> `peer_manifests.peer_id`, an id another device minted, and
> `peer_manifests.etag`, the server's content hash of a manifest, returned in
> `If-None-Match`. The definition was widened to describe what the class holds
> rather than to list them as exceptions. The guarantee it exists for is
> unchanged: no user data by construction, never adopted as this device's own,
> and sent only to the store it came from. A new class for server-issued
> validators was the alternative not taken.

A later Copilot round found that `sync_id` had the same defect the device ID
had, one row down in the same table: it was `deviceScoped` while travelling on
every request. The sentence that made it undeniable was one
written *in this design*, to close the previous finding — the egress table's new
"a value a transport must carry to function is **not** this class and does not
get an exception from it".

Neither existing class fitted. `protocolIdentifier` requires the value carry no
user data by construction, and a sync ID may be **user-chosen** — so filing it
there would have weakened the guarantee for `sync_device_id`, the value that
class was created for. Narrowing `EgressClass` to govern only values serialised
into documents was the tempting alternative, and had a clean line available: the
device ID rides inside the manifest envelope, the sync ID only in a header. It
was rejected because it is the same *shape* as the scope carve-out the previous
ruling had just removed, restored under a different name and for a different
value.

**The maintainer's ruling: a sixth class.** It earns its place on a property no
other class expresses. Every other member answers whether a value may **move**;
this one also constrains what the recipient may do with a value that has
already arrived — never stored recoverably, never logged. No egress class had a
way to say that. In practice the class *collects* five rules this specification
already contained, each attached to `sync_id` individually across four
sections, with nothing naming what made them one set.

**The class was first named `accessControlData`, and that name was wrong.** A
later ruling settled what the value actually is: the sync ID is the *location*
of a shared file store — think of it as a path on the sync server, because that
is how the server handles it — and it is Other User Content. It is not a
credential, a key, a password or a secret. A user is allowed and expected to
hand it to another person so the two can sync together, and this design
supports that case explicitly; the bearer mechanics are an implementation
detail of how the server addresses a store, not a security classification. The
member is therefore `EgressClass.storeAddress`.

**The two recipient rules survive that reclassification, on their own reasons.**
They were originally justified under the withdrawn access-control framing, by
saying the harm was not that the ID travelled but that it was kept. That
justification is gone; the
rules are not. A store address is still user-chosen text that may carry
personal content, it still names where one person's library lives, and the
operator has no use for the plaintext because §5.1 addresses the store by an
irreversible derivation. Retaining or printing it is retention without a
purpose. A share location is not secret, but it is also not something to
scatter through logs.

Two properties of that table are the reason it is a class and not a footnote.
The first is that a protocol identifier is **linkable** — it correlates every
request one installation ever makes — so "carries no user data by construction"
is a claim about its *content*, not about its effect, and it is exactly the kind
of claim this project does not let itself make without a retention rule
attached. Spec §7.3 now carries one, because `{deviceId}` sits in a **request
path** and therefore lands in ordinary access logs by default, where no
mechanism in §7 reaches it: it is not in `blob_refs`, so the sweep never reaps
it, and it is not under the store, so `DELETE /v1/store` does not remove it.
That hole is the concrete cost of the carve-out we nearly took, and nothing in
the "envelopes are not records" framing would have surfaced it.

The second is that **the class has to forbid adoption**, which no existing class
does as a rule of its own. `shareable` permits it — that is the bug in the
paragraph above — and `deviceScoped` forbids it only as a side effect of
forbidding all movement, which is no help once movement is permitted. A class
that allows a value to travel and forbids the receiver from applying it is a
shape the registry did not previously have, and it is the whole of what
`sync_device_id` needs.

So `device_id` never appears in a blob, appears in manifest envelopes and
request paths as an opaque routing key with a stated retention, and is never
adopted from a peer. Each clause is now carried by the classification rather
than by prose around it.

### Device Sync's own configuration never syncs

Every setting that configures Device Sync on a device is `deviceScoped`, with two
exceptions — the two values the protocol itself puts on the wire.
`sync_device_id` is `protocolIdentifier` for the reasons above: it must travel,
and it must never be adopted. `sync_id` is `storeAddress`, because it names
*where* the shared store lives and the protocol must present it to reach one:

| Key | Why it must not travel |
| --- | --- |
| `sync_enabled` | Each installation opts in for itself. |
| `sync_endpoint` | Syncing it would let one device silently redirect another. |
| `sync_id` (`storeAddress`) | The address of the shared store, not a credential. It travels in an `Authorization` header on every request, but the server/proxy never stores it recoverably, logs it, or adopts it — the operator has no use for the plaintext, and it names where a user keeps their library. Local persistence follows the settings classification, and it is never sent to any origin but the configured endpoint's — including across a redirect, which §8 permits only within that origin. Syncing it would be circular in any case: it is the address the sync is addressed to. |
| `sync_device_id` (`protocolIdentifier`) | Travels as a routing key, but is never *adopted*: two devices sharing an ID collide in the manifest namespace. |
| `sync_wifi_only` | A per-device network policy; a laptop and a phone want different answers. |
| `sync_exclude_imports` | Governs what *this* device uploads. |
| `sync_last_success_at` | Local state. |
| `sync_last_used_fingerprint` | Salted, slow verifiers used only to distinguish a previously used sync ID after detach. Salted and slow so the marker cannot be turned back into the address it stands for. Device-scoped, never transmitted or adopted, and excluded from backups. |

The rule is simple enough to state as one: **sync configuration is never itself
synced** — `sync_device_id` included, which travels as a routing key without
ever being applied to the receiving device. Anything else is a bootstrapping
paradox at best and a redirection vector at worst.

One Device Sync key does sync, because it is not configuration:
`sync_capabilities:<deviceId>` (#709, spec §6.15) says what a device's build can
read. It is `shareable`, and no device takes another's as its own.

**Device Sync also introduces persisted state that is not a settings key**, and the
repository requires everything persisted to be classified in the PR that adds
it:

| State | Where | Classification |
| --- | --- | --- |
| The baseline manifest (~1.4 MB at 11,500 records) | Its own table, not `settings` — too large for a key/value row | `deviceScoped` |
| The store epoch | Alongside the baseline | `deviceScoped` |
| Per-record last-seen hashes — wire and `body`-scoped | Baseline table | `deviceScoped` |
| Id aliases (`losing_id`, `surviving_id`, `kind`) | `id_aliases` | `deviceScoped` |
| Pending deletions — markers (`kind`, `record_id`, `tombstoned_at`, `tombstone_hash`) | `pending_deletions` | `deviceScoped` |
| Pending deletions — retained tombstone bytes (`tombstone_blob`) | `pending_deletions` | `shareable` |
| Deferred review items (`kind`, `record_id`, `counterpart_id`, `reason`, `candidate_blob`, `candidate_hash`, nullable `local_hash`, `queued_at`) | `review_queue` | `deviceScoped` |
| Records this device has selected for publication (`kind`, `record_id`) | `published_records` | `deviceScoped` |
| Rows the normalisation pass could not repair (`table`, `column`, `record_id`) | `normalisation_skips` | `deviceScoped` |
| This device's last published manifest — its hash and confirmation time | Baseline table | `deviceScoped` |
| Each peer's last verified manifest — `epoch`, `body` | `peer_manifests` | `deviceScoped` |
| Each peer's device id (`peer_id`) and the `ETag` its kept manifest was served with (`etag`), both sent back to the store | `peer_manifests` | `protocolIdentifier` |
| Parts of a peer's record this build does not sync — which record (`kind`, `record_id`, `whole_record`) | `retained_sync_fields` | `deviceScoped` |
| Parts of a peer's record this build does not sync — the parts themselves (`payload`) | `retained_sync_fields` | `shareable` |

Writes to the sync bookkeeping tables above (`baseline_state`, `baseline_entries`, `id_aliases`, `pending_deletions`, `review_queue`, `published_records`, `retained_sync_fields`, `peer_manifests`) never schedule a sync pass: they are the engine's own state, not user edits. The app derives that set from the registry (`syncBookkeepingTables`).

**`id_aliases`, `review_queue`, `peer_manifests` and `pending_deletions` are
scoped to the store identity**, and the first three are additionally scoped to
the epoch and cleared with the
baseline. Each records something *about a particular store* — that two
ids were merged, that a pair needs adjudicating, what a peer last published. Only a pending deletion outlives a re-seeding of the
same store, as below. `retained_sync_fields` is record content
and follows its record: it survives an epoch reset, a detach and a restore (spec
§3.2). `published_records` is another exception, for
reasons given below: it records an event rather than a conclusion, and events do
not stop having happened when the store changes.

`normalisation_skips` is the third, and the oddest, because it is
not store state in any sense. It records, most often, that two rows in **this
library** hold
values that collapse onto the same `UNIQUE` string — a fact that is true before
the device ever attaches, stays true while it is attached, and is still true
after it detaches. Nothing about a store makes it true or false, so neither an
epoch reset nor a detach may clear it. The trap is that its nearest visible
neighbours do clear, and an implementer reaching for the obvious precedent
drops owed repairs on every `409` while the completion marker goes on asserting
the scan is finished. Restore is the one event that clears it wholesale,
because a restore brings in rows the scan never saw — and that holds for a
merge-mode restore as much as a full replace, since both write rows the pass has
not judged.

Individual entries retire on one further event: the row they name being
**hard-deleted**, which an ordinary import undo already does. An entry that
outlives its row can never be written, so it would never clear, and retry would
have no stored value to re-derive from. That retirement belongs in the retry
loop rather than in the delete paths — a polymorphic `record_id` spanning several
tables cannot carry `ON DELETE CASCADE`, and a self-healing consumer beats an
obligation on every delete path anyone adds later. A *soft*-deleted row is not
retired: its tombstone still occupies the key, so the repair is still owed.
Telling those two apart needs a read that ignores `deleted_at`. The
repositories' own `getById` is not it: it filters,
so both states return `null` and the natural implementation retires both.
`_retireMissingNormalisationSkips` in `repositories.dart` reads the rows
directly instead.

The table carries a primary key on `(table, column, record_id)` and recording is
an upsert, because a duplicate entry would make a row block itself: the retry
test asks whether any *other* recorded row derives the same target, and a twin
answers yes forever.

**`pending_deletions` survives an epoch reset, deliberately.** Scoping it to the
epoch as well would be wrong in a way that silently discards user intent. Fresh
attach fires on a `409` epoch mismatch, not only on detach, and a pending-held
entity still has a **live** local row — it was never soft-deleted, because the
device still cites it. So clearing the table on that path and then running "upload
every local record" republishes the entity as live, and the deletion the user
performed on another device is gone. The `tombstone_hash` mitigation cannot save
it, because it operates in steady state and the table is by then empty.

Retaining it across the reset closes that, and the round-six advertisement rule
makes it safe: a pending-held record is uploaded **as a tombstone** on fresh
attach exactly as it is advertised as one in steady state, so the deletion is
re-published rather than reversed and the entity remains addressable for anything
still citing it. On **detach** `pending_deletions` clears along with the baseline
and the aliases, because the user has left the store entirely.

Leaving *those* unscoped is wrong in the other direction, which is why the
scoping is stated rather than left to the implementation: retained across a
*detach*, a stale `pending_deletions` row would suppress an entity from the
manifest of an unrelated store indefinitely, and a stale alias would silently
redirect ids that mean nothing there. `published_records` is the deliberate
exception and is argued for separately below — the distinction is whether the
row means anything once the store is gone.

**`published_records` does not take that lifecycle, and the reason is worth
spelling out, because the intuitive reading is wrong.** The hard-delete
forfeiture rule asks a question the baseline cannot answer. A baseline entry
advances only where a peer was observed carrying this device's hash, so it
records *agreement*; forfeiture turns on *exposure*, which begins one step
earlier, when the manifest is `PUT`. Using the baseline would leave a one-pass
window in which a record is fetchable by every peer while the check still says
"never published" — and a hard delete inside that window is the resurrection
loop the rule exists to prevent, since the peer that downloaded it keeps
republishing a row this device can no longer tombstone.

So it is its own marker, written before blob negotiation rather than after the
`PUT`: a crash or upload failure over-marks instead of under-marking. Those are
not equivalent mistakes, and the asymmetry is the whole design of this table.
An under-mark loses the guarantee silently; an over-mark leaves a tombstone
where an undone import should have left nothing, which is a real cost — it is
precisely what `VenueRepository.hardDelete`'s exemption exists to avoid — but a
visible and recoverable one.

**The first draft cleared it on detach, and that was wrong.** The reasoning was
that re-attach is a union which deletes nothing, so a hard delete made while
detached "loses to the union rather than looping". That is true about the *loop*
and silent about the *outcome*. Walk it: A publishes R and marks it; A detaches,
clearing the marker; A's import undo hard-deletes R, which the check now permits
because R reads as never published, so **no tombstone is written**; A re-attaches
and unions against peer B, which still holds R live. R is downloaded back. The
user's deletion is reversed, with nothing to report it — the shape of #903,
reached through the detach path rather than the undo path.

What makes it wrong is not that the rule was insufficiently cautious. It is that
**detach does not un-publish anything.** Detach forgets the sync ID locally. Its
clean-up may then `DELETE /v1/manifests/{self}`, but only when every entry of
that manifest is carried, at the identical hash, by a peer's manifest (spec
§3.3, amended 2026-10-02; before that, detach sent nothing at all) — so a
successful publication stays reachable while any manifest for its store
references it, and the clean-up never removes the last one that does. The marker is retained because a failed
attempt cannot later be distinguished from a publication that peers may have
fetched. Clearing it would discard the conservative protection and every
consequence follows from that one error.

The correction is that `published_records` is **not store-scoped state at all**,
which is why the analogy to `pending_deletions` misled. The other three tables
hold conclusions *about a store*: which ids were merged there, which pairs need
adjudicating there, which deletions are owed there. All of those stop meaning
anything when the store does. This one holds a conservative
publication-attempt decision rather than a physical event, and that decision
does not become safe to forget when an attempt fails. It is monotonic: written
once, never cleared by an epoch reset, a detach or a restore.

That also settles retirement, which `id_aliases` gets and this deliberately does
not. An alias retires once no current peer manifest lists the losing id; that
bound is unavailable here, because *this device's own manifest* is one of the
manifests keeping the record reachable and it outlives the detach, unless a
peer's manifest already carries everything it lists. The failure
modes decide the rest: a wrongly-retired alias skips one record and reports it,
whereas a wrongly-retired marker silently resurrects a deletion. Permanence is
therefore required rather than merely tolerated, and the cost is small — though
not by the comparison that first suggested itself. Each row is smaller than the
baseline entry for the same record: a `(kind, record_id)` pair against a pair
plus a hash. But that compares row size, not trajectory. The baseline is rebuilt
on an epoch reset and drops records that are purged; this table is rebuilt by
nothing, which is the whole point of it. So on a device with churn the marker
table will hold *more* rows than the baseline, and "smaller than the baseline"
is a bound that quietly stops holding at exactly the moment anyone would want to
lean on it. The figure that actually bounds it is absolute: tens of bytes per
pair, one per record selected for publication, so a device that has selected
100,000 records over its lifetime carries a few megabytes. An entry is kept even
after its record is tombstoned and purged.

Stale entries after a restore are inert and need no revalidation for the same
reason they need no clearing: the marker is consulted only when deleting the
record it names, so one naming a record the restore removed is never read, and
one naming a record the restore brought back is still correct.

Every row is per-installation protocol state, meaningless on another device, and
adding them means a schema change **beyond the sync migration** — which the
implementation issue
must account for rather than discover. The settings ratchet's declaration scans
read `app/lib/src` and every `packages/*/lib/src`; its call checks read all of
`app/lib` and `packages/*/lib`. A sync client outside those trees would need the
ratchet's scope widened.

## Wire format

All payloads are UTF-8 JSON. All requests and responses may use
`Content-Encoding: gzip`.

**A sender writes a gzip body as one member, and a receiver may refuse more or
read only the first.** RFC 1952 lets a gzip body hold several members, read as
their contents run together, but the app and the server each write one, and no
sender needs more.
Before Dart 3.15, `dart:io`'s gzip decoder mishandles a member that ends with no
output while more input follows it: it can throw or lose data
(dart-lang/sdk#64218). So the server and the app's sync client read gzip with
`strictGzipDecoder` instead, which reads one member and refuses what follows
it, unless what follows ends with the first member's own checksum and length;
then it reads only the first member, as §4 allows. Accepting several members,
as RFC 1952 allows, would need a decoder that handles that case correctly, for
bodies no implementation of this protocol sends.

**Timestamps are emitted at one-tick precision, and rejected on ingest if they
are not.** The receiver does not trust the sender — but it also does not repair
it. A blob or manifest carrying a stray fractional second is refused as
malformed, before storing and before hashing.

Rejecting rather than repairing matters, because the failure it prevents is
remotely triggerable and permanent. The content hash is computed over each
device's **own** re-serialisation of a record, not over the bytes it received.
So a peer emitting a sub-tick value the local column cannot represent would get
it stored truncated, re-serialised differently, and advertised under a hash that
disagrees with the sender's — on every subsequent pass. The merge table reads
that as `changed`/`changed` in perpetuity and the record never converges. One
value with a stray fractional second is enough, from a buggy peer or a hostile
store, and nothing downstream would ever repair it because both sides are
behaving correctly by their own lights.

A truncating receiver is what creates that state, so the rule cannot be
truncation. It is the same trade this design makes for NaN, for `±Infinity` and
for a lone surrogate: a value the storage representation cannot hold is refused
and the sender is told to update, never quietly rewritten into something the
sender never sent. The sending device is the only side that can fix it, and a
rejection is what tells it so; a silent truncation tells nobody anything and
leaves the pair diverged forever.

This is still the same class of defect as the `+ 1ms` no-op — an assumption
about timestamp precision that was never checked against what the database
actually stores — and it is why the canonicalisation rules now state precision
explicitly instead of leaving it to whatever `toIso8601String` happens to emit.

*Amended 2026-09-22 (maintainer ruling): this section said the receiver
truncates on ingest. The codec rejects, and rejection is the contract. Everything
above about why the round trip must be a fixed point is unchanged; what was wrong
was the conclusion drawn from it.*

### Record blob

A blob is the record as the existing archive codec emits it, restricted to
`shareable` fields, plus a small envelope:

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

- `v` — blob envelope version. Unknown values are refused by the client, not
  guessed at.
- `kind` — which repository owns the record.
- `updatedAt` — the conflict discriminator. UTC, one-tick precision.
- `deletedAt` — non-null means a **tombstone**: the record is deleted, and this
  blob is how that fact travels.
- `existenceAt` — orders the record's live↔deleted transitions causally.
  Always present, advanced on every such transition and — apart from quarantine
  repair — by nothing else, and it alone decides an existence disagreement; see
  below.
- `body` — archive-codec output for the record, `shareable` fields only.

#### `existenceAt`, and why existence needs its own clock

The provenance gate — *a live record never out-ranks a tombstone unless the write
carrying it was user-initiated* — was written when it only had to hold for the
device performing the deletion, which knows the provenance of its own writes.
Extending it to applied tombstones made it a **cross-device** rule: a receiver
must now decide, from a downloaded blob, whether some peer's write was a
deliberate human act. Nothing in the envelope carried that, so the rule read data
that was not reachable on the path where it runs. `existenceAt` is that data.

**It must be a timestamp, not a flag.** A boolean "this write was user-initiated"
describes only the *most recent* write, and the content invariant guarantees
there will be later ones: a user revives X at T1, publishing `userInitiated:
true`; the device later reconciles an unrelated collision that rewrites one of
X's references, which *must* bump `updatedAt` and re-upload — now publishing
`userInitiated: false`. The revival becomes invisible and the tombstone wins, so
the flag destroys the very signal it exists to carry. A timestamp is monotone: a
later sync write advances `updatedAt` and leaves `existenceAt` untouched.

**The rule is a comparison, evaluable by any receiver with both blobs:**

> When two copies of a record disagree about whether it exists, **the greater
> `existenceAt` wins**, and its `deletedAt` says which state that is. Equal
> values go to the tombstone.

That works with no local history *beyond the two blobs*, which is what the
fresh-attach case demands — an attaching device has no baseline and no prior
relationship with any peer, and still gets the right answer from what is in front
of it. Ties resolve to the tombstone because deletions are sticky here, and
because both devices must reach the same answer without coordinating.

**`existenceAt` is a third timestamp, deliberately separate from the other two.**
Each of the three answers a different question, and an earlier version of this
design collapsed the first two, which broke both:

| Field | Question | Clock |
| --- | --- | --- |
| `updatedAt` | when did this record's content last change? | plain local clock |
| `deletedAt` | when did the user delete this, in real time? | plain local clock |
| `existenceAt` | which existence transition is later, causally? | causally stamped |

`deletedAt` cannot serve as the ordering value because it is a **retention**
timestamp with two real consumers: `purgeDeleted` hard-deletes on
`deletedAt <= now - retention`, and the Recently deleted screen renders a
countdown from `deletedAt.add(retention)`. An earlier draft claimed these fields
were "never displayed or used for retention" — that was simply false, and the
consequence was severe: causally stamping `deletedAt` forward could pin it in the
future, after which the purge never fires and the record sits in Recently deleted
for ever, showing a nonsense countdown. Since a tombstoned choreographer still
carries a name, that also quietly defeats the retention the privacy posture
leans on.

`updatedAt` cannot serve either, because it answers a content question and is
compared for every record whether or not deletion is involved.

**`existenceAt` is stamped causally, not read from a bare clock.** The comparison
is between values written by two different devices, so on independent clocks it
is only as good as the skew between them. Thirty seconds between two phones is
unremarkable, and a revival is *causally* after the deletion it supersedes — the
device had to receive the tombstone to revive from it — so a slow clock would
rank a deliberate un-delete as earlier and silently revert it. This design
elsewhere treats clocks as untrustworthy: it rejected timestamp epochs partly
because they depend on a server clock never stepping backwards.

So **every** live↔deleted transition stamps

```
existenceAt = max(localNow, currentExistenceAt + 1 tick)
```

reading the value already on the record, which the device has necessarily
observed in order to act on it. A revival therefore outranks the deletion it
supersedes by construction, and a deletion outranks the revival it supersedes by
construction, whatever the clocks say. Both directions need it: an earlier
version stamped only the revival, which left a device with a *slow* clock unable
to delete a previously revived record at all — its value would land below the
existing one, peers would keep the live copy, and the deleting device would
download its own deletion back.

One field rather than a pair also removes a failure this mechanism had while it
was two: with `revivedAt` and `deletedAt` as separate comparands, a device could
advance one while the other stood still. A single monotone value per record
cannot disagree with itself.

**Every path that decides existence.** The comparison above is consulted from
several places, and a change to it must be traced to all of them:

| Path | Rule |
| --- | --- |
| Steady-state merge | Decided by `existenceAt` before the merge table |
| Fresh attach | Same, with no baseline to consult |
| Collision reconciliation | Second row of its decision table |
| Fresh-attach dance dedupe | Tombstones excluded from candidacy; no cross-UUID effect |
| Record creation | Seeds the field |
| Migration backfill | `T₀` for live rows, `deleted_at` for deleted ones — see the accepted consequence |
| Inbound validation | Out-of-range `existenceAt` *or* `updatedAt` rejected, never clamped |
| Quarantine repair | Rebuilds only out-of-window fields, from peers sound in that same field; keyed on the baseline for `updatedAt` |
| Repair's missing-baseline branch | Never-agreed only; upgraded and wiped entries take other paths |
| Quarantined records | Excluded from merge table and union; manifest probes each fallback hash before advertising it; unavailable fallbacks are omitted and records citing them are withheld to a fixpoint over database-FK references, `venueId` exempt |

#### The increment is one *tick*, and that is not a detail

This rule said `+ 1ms` for most of its life, and at this storage precision that
was a **silent no-op**. Drift persists a `DateTimeColumn` as a unix *second*
count — there is no `build.yaml` in this repository, so the default applies, and
the v23 fixture, since retired, confirmed it empirically: `dances.updated_at` for
2026-01-01T00:00:00Z was the integer `1767225600`, not `1767225600000`. A
millisecond added to a value that is about to be truncated to a second does not
survive the write, so `max(localNow, current + 1ms)` returned a value equal to
the one it was supposed to exceed.

The consequence was not theoretical. Deleting a record and undoing that deletion
within the same second stamped the revival *equal* to the tombstone, and the
standing rule resolves a tie to deleted — so the undo silently lost. An Undo
snackbar is exactly that interaction.

So the increment is defined as **one tick: the smallest interval the storage
representation can distinguish**, currently one second. Every argument in this
document that turns on the increment is quantised rather than metric and holds
unchanged under that definition — the clamp analysis above, for instance,
concludes that `peer + 1 tick` exceeds the ceiling only at `peer == ceiling`,
which follows from values being multiples of a tick and is true whatever the
tick's magnitude. Writing the rule in terms of a fixed millisecond is what tied
it to a precision the database does not have.

The lesson generalises past this rule: **an arithmetic constant in a stamping
rule is a claim about the storage representation**, and this one was never
checked against it. The migration should pin the two together with a comment, so
that a later reader looking at `+ 1s` beside a millisecond-precision `DateTime`
API does not "tighten" it back into a no-op.

`updatedAt` and `deletedAt` are at that same one-second precision, and always
have been — the specification claimed millisecond precision for `updatedAt`,
which was simply false about the schema it describes. Nothing is being *changed*
there; it is being *documented*.

**A future-dated `existenceAt` is contained, and hostile values are rejected
rather than clamped.** Nothing outside the existence decision reads it — not
retention, not display, not `updatedAt` recency — so a `max` landing slightly
ahead of local time has no side effect, which is the property the old wording
wrongly claimed for fields that *did* have other readers. It is emphatically not
true that "nothing reads it": it is the existence discriminator, and being read
for that decision is its entire purpose.

That is exactly why an out-of-range inbound value must be **rejected, not
clamped**. Clamping a causal comparand corrupts the comparison it feeds: capping
a value downward can drop a legitimate later revival below the true value another
device still holds, silently reverting the un-delete this field exists to
protect — and if `localNow` were sampled once per pass rather than per record,
two correctly-ordered values could clamp to the *same* ceiling, turning a strict
inequality into a tie that the tie rule then resolves to the tombstone. Capping
also does not even stop the attack it was meant to: a peer pinned at the ceiling
still wins every comparison, and can refresh it.

(That tie hazard is an argument against clamping specifically. Under rejection
nothing derived from `localNow` is stored, so whether it is sampled per record or
once per pass makes no difference to final state — an earlier draft mandated
per-record sampling on the strength of the clamping argument, which does not
carry over to the mechanism actually chosen.)

So a blob whose `existenceAt` **or `updatedAt`** exceeds `localNow + 24h` is
**refused and reported**, as a record that fails to decode is
— one record skipped, the batch intact, local state unchanged — though the report
calls it quarantined rather than malformed. The archive codec
does not do this: `_dtOrNull` validates only ISO-8601
parseability and calls `.toUtc()`, and the codec's clamping is all string and
list length. The check is Device Sync's own, `SyncQuarantineClassifier` in
`sync_quarantine.dart`.

**An honestly skewed value needs a repair path, because monotonicity makes it
permanent.** The reasoning above is about a hostile peer; the likelier case is
a device with a badly wrong clock — a dead RTC defaulting to a future build
date, a mis-set year — which stamps a transition at, say, 2036. Every honest
peer rejects that blob on every pass, so the originating device believes the
record deleted while every peer holds the opposite. And correcting the clock
does not fix it: `max(2026, 2036 + 1 tick)` is still 2036, so every later
legitimate transition on that record stays above the rejection threshold.
Without a repair path the record drops out of sync until wall-clock time
catches up, which is not a bounded divergence in the way the restore case is.

Three rules close it, and the repair happens **during a sync pass rather than on
a user gesture** — because that is the only moment the device can see what the
other copies actually hold:

- **A record is quarantined when `existenceAt` *or* `updatedAt` exceeds
  `localNow + 24h`, and an inbound blob is refused on the same test.** Both are
  stamped by the same clock — `softDelete` writes one timestamp into `deletedAt`
  and `updatedAt` together — so a broken clock poisons both, and a predicate
  watching only one of them leaves the other uncatchable. This is a derived
  predicate over existing columns, not new state, so it needs no schema.

  **Rejecting inbound on both fields is what makes the rest of this work.** An
  earlier draft rejected on `existenceAt` alone, reasoning that a bad existence
  value silently reverses a deletion while a bad `updatedAt` costs one
  recoverable edit. That is true about the *severity* of each, and it is not an
  argument for letting one in. Accepting a poisoned `updatedAt` puts it into
  circulation, and repair sources values only from peers — so once two devices
  hold it, 2036 is the only `updatedAt` in circulation for that record, there is
  nothing honest left to adopt, and the poison becomes stable consensus instead
  of a transient. Clock-suspect never fires either, because the device *does*
  observe an in-window value: the record's untouched `existenceAt`.

  With both fields refused at the door, **a poisoned value can only ever be
  local** — a device's own write is the only way one arrives. That is the
  property that already made the `existenceAt` rebuild sound, and extending the
  rejection extends the property.
- **Repair rebuilds only the out-of-window fields, and adopts observed values for
  them.** For each field being rebuilt, the device gathers the peers' copies of
  that record and **discards any whose value *for that field* falls outside its
  own acceptance window**, then takes the greatest of what remains. The filter is
  per-field because the poisoning paths are: an ordinary edit stamps `updatedAt`
  and leaves `existenceAt` untouched, so a peer can be perfectly sound on one
  field and poisoned on the other. Filtering both rebuilds on `existenceAt`
  alone would let such a peer be selected, and the device would adopt a value
  still outside its own window — re-quarantining the record immediately, for as
  long as that peer's clock stayed broken. **A rebuilt value is re-checked
  against the local window before the record is considered repaired**, and one
  that still falls outside it leaves the record quarantined — loud, contained,
  and honest about having failed.

  A draft softened that, clamping a value back to the ceiling when it failed
  "only because `+ 1 tick` crossed the boundary", so as not to fail on
  arithmetic at the last tick. Work out when that can fire: peers are
  pre-filtered to the window, so `peer ≤ ceiling`, and `peer + 1 tick` exceeds
  the ceiling only when `peer ≥ ceiling`. Both hold only at `peer == ceiling` —
  so the clamp activates **exclusively** in the case where it sets the rebuilt
  value equal to the peer's, and can never produce a strictly winning value. On
  the `existenceAt` branch that ties the peer's tombstone and the standing rule
  resolves a tie to deleted, so a user's un-delete is silently reverted,
  unreported, in the one situation the `+ 1 tick` exists to prevent.

  This document had already reached both halves of that conclusion, in two
  separate sections: that clamping a comparand into a comparison manufactures
  ties, and that a tie here loses to the tombstone. The convenience simply did
  not consult them.

  Then, per field:
  - `existenceAt`: adopt the peer value **verbatim** when the peers agree with
    the local live-or-deleted state; stamp `peer + 1 tick` when the local state
    differs, since only a local transition can have poisoned it, so a difference
    means the user made one and their intent must outrank the peers.
  - `updatedAt`: adopt the peer value **verbatim** when the local content matches
    **this device's own baseline** for the record; stamp `peer + 1 tick` when it
    does not, since only a local write can have poisoned it, so a difference from
    the baseline means this device edited and that edit must survive.

    *Amended 2026-12-22: spec §6.9 and the code are narrower. With a baseline
    entry, `updatedAt` is rebuilt only when an in-window peer still carries the
    baseline's content and so does this device. Otherwise — this device edited,
    or the peer moved on — the record stays quarantined and reported until a
    fresh in-window local write. `peer + 1 tick` applies to `updatedAt` only
    where there is no baseline entry.*

  A field that is **inside** the window is left exactly as it is, and a record
  with neither a baseline entry nor any peer copy — a new record on a
  clock-broken device — simply stays quarantined, since there is nothing to
  reconcile it against.

  **A missing baseline entry is resolved by what the entry's absence actually
  proves**, which depends on *why* it is absent. The three cases are
  distinguishable from state the design already keeps:

  - **No entry at all.** This device has never observed agreement on this record,
    so a peer's copy cannot have moved past an agreement that never happened.
    Compare local content to the peers': matching means nothing was edited since,
    and the verbatim branch is right — adopting **that peer's** `updatedAt`, per
    the pairing rule below; differing from every peer means this device holds
    content no one else has, which it can only have written itself, and the
    differs-branch is right.
  - **An entry with a wire hash but no body hash** — a record agreed under the
    previous scheme, whose body hash could not be migrated. Agreement *did*
    happen here, so the never-agreed comparison is unsound, and the wire hash
    cannot substitute for the missing body hash either: under the previous scheme
    it was written **on upload**, not on observed agreement, so its meaning
    changed at the upgrade boundary and "matches the stored wire hash" now proves
    only "nothing changed since I published", which is not the question.

    Where the local **body equals a peer's**, repair proceeds on the verbatim
    branch, adopting **that peer's** `updatedAt` — not the greatest across the
    peer set. Content demonstrably never diverged from *that* peer, so there is
    no local edit to protect and nothing to decide; this is the
    `softDelete`-poisoned case, where the clock moved the timestamps and left the
    body untouched, and it is the common one.

    **The timestamp must come from the peer whose body matched.** Taking the
    global maximum instead pairs one peer's body with another's clock and
    produces a `(body, updatedAt)` combination that exists on no device: if peer
    B holds the pre-poison body and peer C genuinely edited it at a later
    in-window time, the local record would keep B's content while claiming C's
    recency. Against C that is `changed`/`changed` at **equal `updatedAt`**,
    which the strict-`>` gate moves in neither direction, so C's real edit could
    never displace stale content that now falsely claims C's timestamp — a
    breach of *content changes must move the discriminator* manufactured by the
    repair itself. **Repair must never leave a record at equal `updatedAt` with
    content differing from the peer that supplied that timestamp.**

    Where the body matches no peer at all, the record stays **quarantined and
    reported** until a fresh in-window local write replaces the poisoned stamp.
    A draft inserted a "wholesale adopt the greatest peer's record" rule here,
    reasoning that a body matching nobody means this device is stale rather than
    poisoned. That conclusion cannot be drawn on this branch, and drawing it
    loses data: a device whose clock broke and whose user then made a genuine,
    never-synced edit also matches no peer, and wholesale adoption silently
    overwrites that edit with older content. Quarantine's premise is that the
    device cannot trust its own clock, so it equally cannot conclude "I must be
    behind" over "I edited before anyone saw it" — the same reasoning stated two
    paragraphs above for the never-agreed case and three below for the union.
    Pulling a genuinely stale record forward is the download path's job once
    repair has cleared the timestamp, not repair's.

    **That second case does not resolve on its own, and an earlier draft said it
    would.** It claimed the record waits "a pass of delay" for agreement to
    populate a body hash; agreement is defined as a peer advertising this
    device's *current* hash, the wire hash covers the timestamps, and a
    quarantined record is never uploaded — so no peer can ever come to carry it,
    the body hash never populates, and the wait is indefinite rather than one
    pass. Three rules of this design formed a closed cycle, and the exit was
    asserted rather than traced. It is a narrow population — a record poisoned in
    the window between the schema upgrade and the first post-upgrade pass — but
    the honest statement is that a user write is what clears it.
  - **A wholesale-wiped baseline** — restore, fresh attach, epoch reset. Every
    one of them routes through fresh attach, and there **quarantine and repair
    run before the union**, against an empty baseline. A wiped record is
    therefore treated as one never agreed: where its body matches no peer, it is
    stamped one tick above the greatest in-window peer and wins the union, even
    if this device was only out of date. That can happen only to a record whose
    own timestamp is impossible. *(Corrected 2026-12-22: this used to say repair
    runs after the attach, so a wipe never reaches this rule. The maintainer
    chose the client's order; documentation audit, question 8.)*

  **Why the local-versus-peer comparison is sound in the first case only.**
  Rejected earlier as a general classifier, it conflated "I edited" with "I am
  stale", because a peer's newer content also reads as a difference. Staleness
  needs an agreement for the peers to have moved past; where no agreement exists,
  there is nothing to be stale relative to. That is the precondition, and it is
  worth separating from its observable: an earlier draft argued from "there is no
  baseline entry to have moved after", which reads as the same statement and is
  not — *five* paths produce a missing entry and only the first carries the
  precondition. The upgrade path that violates it was described seventy lines
  below the argument assuming it could not happen.

  Narrow the input enough and a rejected signal becomes sound; what is not sound
  is keying that narrowing on something merely correlated with it.

  **A quarantined record is never uploaded, and its manifest entry falls back to
  the last agreed hash.** A device does not publish a value it has itself judged
  impossible. But withholding a blob is not the same act as withholding a
  manifest entry, and the two have to be decided separately — the same
  distinction the pending-tombstone rule turns on:

  - **The blob is withheld.** Nothing publishes a poisoned value.
  - **The manifest advertises the record's last agreed hash** only after the
    client negotiates that **wire** hash through `POST /v1/blobs/missing`.
    Peers normally hold that blob, and this is the hash a manifest carries and
    peers fetch by — it survives the body-hash migration since it was never
    dropped. If the server reports the fallback missing and this device has no
    body for it, the fallback is not usable for this pass: the record is
    omitted and its database-FK dependents are withheld through the same
    fixpoint. If the body is available locally, it is uploaded before the
    manifest is published. Advertising the *current* hash would name a blob
    nobody can fetch, and omitting a usable fallback would break referential
    closure — a fresh-attaching peer that downloads a dance citing the omitted
    entity fails at COMMIT on the cascading foreign key and discards its whole
    batch, which is the failure the pending-tombstone rule exists to prevent.

    Advertising a hash older than what this device holds means peers may offer it
    their newer content, which is correct and harmless: this device is genuinely
    behind on that record until repair completes, and downloading a peer's record
    is how it stops being behind. What it must not do is *publish* its own
    poisoned value, and it does not.
  - **A quarantined record with no agreed hash** — created locally while the
    clock was already broken, so no peer ever held it — is omitted, **and any
    record citing it is withheld with it.** Omission alone is not safe, and the
    proof an earlier draft offered ("nothing on any peer can cite a record no
    peer has ever seen") is true of peers and false of this device. Quarantine is
    per-record: correcting the clock does not clear it without a fresh write to
    *that* record. So a device can create choreographer `C` while broken —
    quarantined, omitted — then correct its clock and create dance `D` citing
    `C`, where `D` is freshly stamped, in-window, not quarantined, and uploads
    normally. `D` is then in every manifest citing a record in none, and a peer
    downloading it fails at COMMIT on the cascading foreign key and discards its
    whole batch: the failure the pending-tombstone rule exists to prevent,
    reached through the door omission left open.

    Withholding is a **fixpoint over the publish set**, not a single-hop test.
    "Is what I cite quarantined?" answers *no* for a dance that is merely
    withheld rather than quarantined, so a program citing that dance would
    publish and a peer would fail at COMMIT on the same class of foreign key.
    `ProgramSlots.danceId` and `DanceLinks.targetDanceId` are real record-to-record
    edges, so Program → Dance → Choreographer chains exist. The rule is therefore:
    withhold any record referencing something **not in the manifest actually
    being published**, iterated until nothing more is removed — the same chase to
    a fixpoint the alias rule performs, and for the same reason. The evolving
    publish set is per-pass working state and outlives nothing, so it adds no
    schema.

    **`Programs.venueId` is exempt**, because the justification does not reach it:
    it is deliberately not a database foreign key, so a dangling value never
    fails a peer's COMMIT — integrity is enforced at the app layer instead. Two
    paths can encounter a dangling `venueId` and handle it differently: the
    archive restorer's import paths resolve-or-null it before persisting, so a
    restored program never actually carries one, while the inbound sync apply
    MUST NOT — it persists the peer's `venueId` verbatim and reports it
    (sync-spec.md §6.7), because nulling a peer's content without advancing its
    `updatedAt` is not I1's one content-derived exception (sync-spec.md §6.5)
    and would leave the record at an unresolvable equal-`updatedAt` conflict on
    every later pass. The test for withholding is simply **whether the
    reference is a database-enforced foreign key**: `ProgramSlots.danceId` and
    `DanceLinks.targetDanceId` are, `Programs.venueId` is not.

    A draft narrowed that to FKs "with cascade or restrict semantics", which is
    wrong twice. `KeyAction.restrict` appears nowhere in this schema, and both
    edges the fixpoint exists for are `setNull` — so the clause excluded exactly
    what it was written to cover, and the second-hop test could not have passed
    against its own prose. The premise was wrong too: `ON DELETE` governs what
    happens when a *parent* is deleted, and says nothing about inserting a child
    whose parent is absent. That insert fails at COMMIT on a `setNull` FK exactly
    as on a `cascade` one, and that failure is the whole hazard here.

    **It does not self-clear on the same pass, and a draft claimed it would.**
    Dependents clear when the cited entity becomes publishable — which for the
    population that triggers this rule means never, by any pass: an entity
    created locally while the clock was broken has no peer copy and no baseline,
    and this document states elsewhere that such a record "simply stays
    quarantined, since there is nothing to reconcile it against." Only a fresh
    in-window local write to that entity clears it. So one quarantined
    choreographer can silently withhold every dance crediting them, indefinitely.
    That is a real cost of choosing correctness over availability here, and it is
    why quarantined records are **reported**: the count of records held back by
    each one belongs in that report, since the user is the only party who can
    resolve it and the only visible symptom otherwise is a collection that
    quietly stops syncing.

  In the union, a locally quarantined value is **excluded from arbitration and
  the local row is retained**, pending repair afterwards. It is not replaced by
  the peer's: a device holding a poisoned timestamp may still hold genuinely
  newer content, and discarding it before the classifier runs would lose a real
  edit — the round-20 defect reached one step earlier.

  A draft read a missing entry as agreement outright, reasoning that a record
  never agreed cannot have been edited *since* agreement. That does not follow —
  "never agreed" and "never edited" are different facts — and the round-18 change
  is what made them come apart: because nothing is written on upload, a device
  that creates a record, has it accepted, and then edits it before the next pass
  observes agreement holds **no** baseline entry and content no peer has. Read as
  agreement, repair would adopt the peers' older `updatedAt` while keeping the
  newer local content, stranding it at an equal timestamp behind a strict-`>`
  gate that moves nothing in either direction — the exact failure the round-18 fix
  was written to close, reached through a door that fix opened.

  **Agreement keys on the hash a peer actually advertises matching this device's
  current local hash.** That is stated because it is the choice the rule turns on
  and it was previously left implicit: a device does not remember what it
  uploaded, so it can only recognise agreement it can still see. The consequence
  is that agreement reached on content this device has since edited away from is
  never recorded — correctly, since by then the device *has* edited, and the
  content comparison above reaches the same answer without needing the memory.

  **A quarantined record never advances its baseline, whatever its manifest
  says.** Those two facts pull apart for exactly these records: the manifest
  advertises the last agreed hash while the device holds a poisoned current one,
  so a peer echoing the usable advertised hash would look like agreement on every pass
  under a rule keyed to "the hash it published". It is not agreement — it is this
  device's own fallback coming back to it — and treating it as such would
  populate a null body hash from the poisoned body and land the edited sub-case
  on the verbatim branch next pass, reopening the stranding defect. It would also
  falsify the deadlock analysis above, which holds precisely because agreement is
  keyed to the current hash and a quarantined record never publishes one.

  This is the same two-hashes-on-one-device split the pending-tombstone rule
  settled, and it is settled the same way: the merge and the baseline read the
  live row's hash, and the fallback substitutes only when the manifest is
  serialised.

  **The classifier must answer "did *I* edit", and only the baseline does.** A
  draft keyed the `updatedAt` rebuild on local content differing from *the
  peer's*, justified as "a genuine local edit must outrank the peer's copy". That
  substitutes an available signal for the needed one. Content can differ because
  the local copy is **stale**, and a forward-poisoned `updatedAt` *manufactures*
  staleness: a 2036 discriminator wins every content merge, so the poisoned
  device stops accepting its peers' newer content. On exactly the records repair
  handles, "differs" more often means "I am behind" than "I edited" — and the
  rule would then stamp the stale copy above the peer and push it fleet-wide,
  silently reverting a rename or an edit made elsewhere. The design's own test
  *"repair does not push stale content"* was unsatisfiable under it, because both
  branches yielded `updatedAt ≥ peer`.

  The baseline is the signal that answers the question, and this document already
  uses it for exactly this distinction — it is what the merge table calls the
  thing that separates "changed" from "not caught up". Local-versus-baseline is
  "did I write since we last agreed"; local-versus-peer is "are we the same right
  now", and only the first is what the rebuild needs to know.

  The comparison is **hash equality over the record's `body` alone**, against a
  body-scoped comparison hash stored alongside the wire hash in the baseline
  table. It uses the same canonicalisation as the wire hash so that `8` and
  `8.0`, or absent and null, cannot read as a difference. For dances and
  programs, the comparison removes only the body's redundant top-level
  `updatedAt` and `deletedAt` projections; every other body field remains part
  of the hash.

  **It has to exclude redundant body timestamp projections, or it answers a
  different question.**
  The wire hash covers the whole blob — `v`, `kind`, `id`, `updatedAt`,
  `deletedAt`, `existenceAt` and `body` — so comparing it asks "is my record
  byte-identical to my last synced snapshot", not "did I edit the content". Those
  diverge in exactly the situation repair exists for: poisoning changes a
  timestamp and nothing else, so a whole-blob comparison reports "differs"
  unconditionally, and the classifier degenerates to "I edited" for every
  quarantined record. A device that soft-deleted while its clock was broken —
  `softDelete` writes `deletedAt` and `updatedAt`; archive-shaped dance and
  program bodies repeat those timestamps. That record would be classified as
  having edited, and would stamp its possibly-stale content above the peers.
  That is the round-17 defect returning by another route, and it is the same
  whole-blob comparator that caused it: there it could never report *equal*,
  here it can never report *differs* falsely — the tell in both cases being an
  answer that goes constant precisely where the classifier is needed.

  **The baseline entry must record agreement, not merely upload.** A record's
  baseline entry advances only once a peer's manifest is observed to carry that
  record's current wire hash; an upload this device has not yet seen reflected
  stays out of it. The stored body hash is the comparison hash described above.

  **Existing baselines cannot be migrated, and are dropped.** A legacy baseline
  stores a full-body hash, not the projection-neutral comparison hash required
  by W9. Because the hash is one-way, a device already attached under the
  previous scheme cannot derive the new comparison hash from the legacy value;
  the content covered by that hash was never retained in the baseline. Both
  obvious backfills reintroduce bugs this design has already closed: taking the
  *current local content* records an unconfirmed edit as agreed, which is the
  advance-on-upload defect applied to every record with an edit in flight at
  upgrade; and inventing any other value is a guess about content.

  So the client **drops the old epoch-scoped baseline on upgrade and performs
  a fresh attach**. The persisted representation marks comparison hashes
  written by W9, so an unmarked pre-W9 full-body hash is never reinterpreted as
  a comparison hash or handed to repair. Fresh attach repopulates comparison
  hashes only after a peer's agreement is observed. There is no safe backfill
  to write, which is worth saying outright rather than leaving an implementer
  to discover it:
  unlike the `existence_at` migration, where the wrong choice is available and
  tempting, here every choice that invents a value is wrong, and the only correct
  one is to admit the value is not recoverable.

  This was harmless while every well-formed upload was accepted, and stopped
  being harmless in the same revision that widened inbound rejection — the two
  changes landed together, which is what made "I uploaded" and "we agreed" come
  apart. With per-receiver rejection there is no failure signal back to the
  sender, so a device whose clock was fast could publish a poisoned blob, store
  it as its own baseline, have every peer refuse it, and then — once its clock
  was corrected — compare the poisoned record against a baseline set by the very
  write being repaired, match, and take the verbatim branch. It would adopt the
  peers' older `updatedAt` while keeping its own newer content: identical
  timestamps, different content, on a merge gate that requires strict `>`, so
  nothing uploads and nothing downloads and a genuine edit is silently invisible
  for ever. It would also move `updatedAt` *backwards* past content it now
  describes, breaking *content changes must move the discriminator*.

  A baseline named for what two devices last agreed on has to be advanced by
  evidence of agreement.

  The record's content and its live-or-deleted state are never changed by repair;
  only impossible ordering values are. The two copies end bit-identical exactly
  when both fields were adopted verbatim.

  **The window is the classifier for *which* values to rebuild, and that is the
  whole point.** `updatedAt`
  carries no signal separating "poisoned by a broken clock" from "genuinely newer
  local edit" — both are simply a large local value — so no comparison of
  *magnitude against the peer* can tell them apart. What does tell them apart is
  plausibility: a value the local clock says cannot exist yet is impossible and
  must be rebuilt, and a value inside the window is ordinary and must be kept.

  A draft of this rule keyed both fields on live-or-deleted agreement instead,
  which is orthogonal to the question and so resolved it oppositely in each
  branch. The differs-branch took `max(local, peer + 1 tick)`, which
  *preserves* a
  forward-poisoned `updatedAt` — 2036 dominates the max — while claiming to clean
  it; and because existence is decided first, the record's clean tombstone would
  then win and carry that 2036 fleet-wide, where nothing would ever catch it,
  since `updatedAt` had no window. Meanwhile the agree-branch adopted the peer's
  `updatedAt` verbatim even when the local *content* was a genuine newer edit,
  leaving content newer than the stamp claiming to describe it — a direct breach
  of *content changes must move the discriminator*, with the edit then discarded
  by every peer. The design asserted both "cleans the poison" and "preserves
  genuine edits" while its two branches each did one and broke the other.

  The tell was in this document's own test list, where two entries demanded
  opposite outcomes from the same input.

  **Both classifiers earn their place, and they answer different questions.** The
  window says *which* values are impossible and must be rebuilt; the baseline
  says *how* to rebuild `updatedAt`, by telling this device whether it wrote the
  record since it last agreed with its peers. Neither substitutes for the other,
  and the two failures of earlier drafts were each a case of one signal being
  asked a question only the other could answer.
- **A rejected hash is reported once per session**, held in memory. The blob
  stays in the peer's manifest and would otherwise be re-fetched and re-rejected
  for ever, turning one bad record into an endless stream of identical warnings.
  Per-session is deliberate: repair now happens automatically on the next pass,
  so the window in which a rejection recurs is short, and suppressing it across
  restarts would mean persisting a set of a peer's content hashes — new state,
  needing a classification, to solve a problem that no longer lasts long enough
  to warrant it.

**Repair reads no clock, and that is the point.** A draft of this rule ended "if
no acceptable peer copy exists, `localNow` alone is used" — reinstating, in the
fallback, exactly the trust the primary path had just withdrawn. Quarantine and
acceptance are both **one-sided upper bounds**, which is right for a fast clock
and inverts completely for a slow one, and the motivating hardware fails in both
directions.

A device whose RTC dies to 2000 finds every healthy record at 2026 above
`localNow + 24h`, so it quarantines **all** of them; every peer value is likewise
outside its window, so "no acceptable peer copy exists" fires everywhere and it
rewrites its whole collection *downward* to 2000. A subsequent deletion stamps
`max(2000, 2026 + 1 tick)`, quarantines again, repairs down again — and the
peers'
live copies at 2026 outrank it, so the deletion is silently reverted. That is the
cardinal failure, reached through the one branch that still trusted the clock.

**When every observed peer value is outside the local window, the local clock is
the outlier, not the peers.** One device disagreeing with the fleet is the device
that is wrong. In that state it declares itself **clock-suspect**: it does not
repair and does not rebuild existence values, and it reports — because a device
that cannot tell what time it is cannot safely *reorder* what other devices
already agreed on. Records stay quarantined and diverged, which is stable and
loud, rather than silently wrong.

**Clock-suspect is defined precisely, because a state with no exit and no scope
is not a mechanism.**

- **It is derived, not stored.** It holds when, **across the pass as a whole**,
  at least one peer value was observed for some quarantined record and *every*
  value observed in that pass fell outside the local window. Set and clear are
  deliberately stated over the same aggregate: phrasing the set condition
  per-record and the clear condition over any value lets both fire in one mixed
  pass, which is harmless — the worst case is a deferred repair — but is the kind
  of quantifier mismatch this document has been bitten by before. Like quarantine
  itself it is recomputed each pass from data already present, so it needs no
  schema and no classification.
- **It exits by being recomputed.** The next pass in which any observed value
  falls inside the window clears it, with no explicit transition to store. A
  corrected clock therefore recovers on the following pass.
- **It reports; it no longer gates anything.** Once the `localNow` fallback was
  removed, per-record repair already could not proceed without an in-window peer
  value, so there is no remaining branch for clock-suspect to block. It is
  honestly a **diagnostic**: the name for the pattern "every value I can see
  looks impossible to me", surfaced to the user because that pattern has one
  overwhelmingly likely cause and the user is the only party who can fix it. It
  is described here as a state rather than a gate to avoid implying it changes
  behaviour that would otherwise occur.
- **Zero observed peer values is not clock-suspect.** "Every observed value is
  out of range" is vacuously true of the empty set, and concluding from no
  evidence that this device is the outlier would condemn a solo install, or any
  device syncing while its peers happen to be offline, on the strength of a fleet
  that was never consulted. With nothing observed there is no fleet to be an
  outlier against: the record stays quarantined and reported, and repair waits
  for a pass that can see something.
- **It does not restrict the app.** A clock-suspect device continues to create,
  edit, delete and revive records normally, stamping from its own clock as ever.
  Those writes may be poisoned and will quarantine, which is the loud containable
  failure this section is built around; the alternative — refusing user writes on
  a device with a bad RTC — would make the app read-only over a fault the user
  cannot see and did not cause, and local-first means the local user keeps
  working. The one operation whose correctness depends on the clock being right
  — rebuilding ordering values — is already unavailable to such a device for want
  of an in-window peer value to rebuild from.

A single-device install therefore has no repair path at all, and that is stated
rather than hidden: with no peers there is nothing to adopt, so a poisoned record
stays quarantined until another device attaches. It is also the case with the
least at stake, since a record that syncs with nobody cannot lose a conflict to
anybody.

**A persistently fast clock is the silent mirror, and widening inbound rejection
created it.** Clock-suspect detects only the *slow* direction: a device seeing
every peer value as impossibly far off. A device running persistently fast beyond
the bar sees the opposite of trouble — its own records are never future relative
to itself, so nothing quarantines, and every peer value sits comfortably *below*
its inflated ceiling, so it is never clock-suspect. Meanwhile every ordinary edit
it makes now stamps an `updatedAt` that honest peers refuse outright, where under
the narrower rule those blobs were accepted and cleaned downstream.

It re-uploads and is re-rejected every pass, and learns nothing: peers' manifests
still advertise the old hash, which reads as "remote unchanged" rather than
"remote refused me". So the one user who can fix the clock is told nothing, while
the warning surfaces on peers whose users cannot.

**A device also reports when its own values sit far above every peer's** — the
symmetric counterpart, computed from the same per-pass observation and equally
free of new state. Detecting only the direction that inconveniences *other*
devices, and staying quiet on the one that inconveniences the device that can
act, would put the signal where it is least useful.

It needs the same guards clock-suspect was given, and cannot borrow either its
scoping or its shape. Clock-suspect looks only at quarantined records, which is
meaningless here: a fast device's own records are never future *relative to
itself*, so none of them quarantines and the set would always be empty.

**The signal is uploads that peers never reflect, not values that peers trail.**
A device already learns, per record, whether a peer's manifest came to carry the
hash it published — that is how baseline entries advance. A device whose blobs
are being refused sees its own uploads never reflected by **any** peer, pass
after pass, while peers' own records continue to move. That is close to direct
evidence of rejection, and it covers the records that matter most: a record this
device *created* is stored by no peer at all when its blob is refused, so there
is no peer value to compare against — the case a trailing-value test cannot see,
and exactly the case a user seeding a library on a fast device would hit.

The report is judged **per peer**, from the manifest `writtenAt` a pass already
fetches. A peer missing one of this device's hashes is in one of two states, and
only one is a fault:

- **asleep** — it has not published since this device published the record.
  Its app is not running. That is the app's central usage pattern (a phone used
  daily, a tablet opened before a dance), so it is never reported; the *Other
  devices* list shows how many changes are waiting for it instead.
- **refusing** — it has published at least twice since, with distinct
  `writtenAt` values, and still lacks the hash. It is running and not taking
  the record. That is reported, once per record and peer, naming the peer.

Twice rather than once because one publication since can come from a pass that
was already under way when this device published, and that read its manifest
first. "Since" is judged by **the order this device observed the values**, never
by comparing the peer's `writtenAt` with this device's clock — and that is the
choice this signal depends on most. A device whose own clock is fast publishes
"later" than any `writtenAt` its peers will write; a clock comparison would
classify every peer as asleep for exactly the device this section exists to
warn. Ordering alone has one narrow false positive, a peer completing two whole
passes while this device is between its manifest reads and its `PUT`, which
reads as refusing until this device's next pass clears it. A peer that holds a
version of the record no older than this device's (content at least as new, or
a strictly newer existence transition) is not judged refusing: that
is a disagreement owned by the tie, skip and quarantine notices, not a refusal.
Zero observed peers is not evidence, as before.

The evidence is session-scoped, and that remains a stated limitation rather
than a solved one: a restart between passes discards it, so a device restarted
before a peer has published twice since may need another session to report.
Persisting it would mean new `deviceScoped` state, a migration and a
classification for a warning message.

*Amended 2026-10-02 (@ibanner56's ruling, from a planning session): this section
used to fire when **every** record published in a pass went unreflected by
every observed peer across **three consecutive passes**, from an in-memory
streak counter. In practice that fired chiefly because another device had not
been opened, which is the staleness this section argues against below; it named
no device; and a restart reset its streak. The per-peer judgement replaces it.
Its notice names both causes the user can act on — the other device's app
version, and this device's date and time.*

A draft instead required peer values to *trail* this device's by more than the
acceptance window, across three records. That does not distinguish the fault from
the thing it was written to exclude: a healthy phone paired with a tablet used
monthly has every record it has touched since trailing that tablet's month-old
manifest by far more than a day, and importing one program touches three dances
easily. The justification offered — that a wrong clock offsets everything this
device writes while ordinary staleness does not — was simply false, since an
inactive peer is stale on everything the active device has touched since.

An earlier version of this section claimed both clock-failure directions "stay
loud and contained". Containment held; loudness did not, once inbound rejection
widened — the fast direction was contained *and silent on the originating
device*, which is the half that matters for getting it fixed.

**A clock that is never corrected is a worse case than a solo install, and looks
identical to the user.** The discussion above assumes a clock that glitches and
is then fixed. A dead RTC that simply stays wrong — the commonest form of the
fault — sees every honest peer value as impossibly far off for ever. Such a
device is permanently clock-suspect, repairs nothing, and quarantines *more*
records over time as its peers legitimately transition things, while continuing
to accept its user's writes and accumulating divergence it will never resolve.
"Wait for a peer" is no remedy here, because peers are not what is missing.

A device wrong in the *behind* direction meets this before it has any local state
at all: on first attach every honest value is above its ceiling, so it rejects
the fleet's records outright rather than quarantining its own, which is outside
the quarantine-and-repair machinery entirely and presents as a device that simply
cannot sync.

All three directions are bounded the same way — contained to the affected
device, never silently reversing another device's work, and each surfaced **on
the device whose clock is wrong**, which the fast case only became once its own
detector was added. None self-heals, and the only real fix is the user's clock.
That is what the reports are for. The
design does not attempt more than surfacing it, because a device that cannot tell
the time has no sound basis for ordering anything, and inventing one would be the
guess this whole section exists to refuse.

With no clock in the repair path there is also no fallback branch to contradict,
and the earlier draft had one: it promised `localNow` when no acceptable peer
copy existed while the residual below promised the opposite, and a single
out-of-window peer satisfied both triggers at once. An unacceptable peer value is
**excluded from the maximum, not a veto** — ten honest peers still repair the
record when an eleventh is broken.

**Why the repair reads peer values rather than trusting the local clock.** An
earlier version reset from the local clock alone, arguing it was safe "precisely
because the poisoned value was rejected everywhere, so every peer still holds a
value older than the local clock". That inference is invalid, and the sentence
contained both halves of its own refutation: rejection fires only above
`localNow + 24h`, **evaluated by each receiver against its own clock**, so
"rejected" is one receiver's local opinion and never a global fact.

Three routes defeat it. A device whose clock is *mildly* fast — eighteen hours,
under the bar — has its values **accepted** by every peer; if that device later
poisons the record, corrects its clock, and deletes, a reset from the corrected
clock lands *below* the accepted live value and the deletion loses. A peer whose
own clock is equally wrong — a shared firmware defect is the motivating case —
accepts the poisoned blob as ordinary and holds it permanently, rejecting
nothing. And a gradually drifting clock emits a chain of values each inside every
peer's window at the moment it is sent, so nothing is ever rejected while the
absolute value climbs. In all three the repaired record loses to something still
in circulation, silently reverting a deliberate deletion — the exact failure this
field exists to prevent, reintroduced by its repair path.

Reading the peers' values makes the guarantee match the check: the repaired value
outranks what is observably there, rather than what an argument assumed was there.

**Repairing on a pass rather than on a gesture also closes two gaps the earlier
version had.** It never triggered in its own motivating case: a device that
poisoned a record while reviving it already displays that record exactly as its
user intended, so the user has no reason to perform another transition, and the
divergence is invisible from the device causing it. And a record poisoned while
*live* was worse than stranded — content edits do not touch `existenceAt`, while
rejection is whole-blob, so every later edit to that record went unsyncable with
nothing to signal it and no gesture that would fix it. Automatic repair needs
neither the user to notice nor the user to guess the remedy.

**The residual is stated rather than argued away.** Where a peer's value falls
outside this device's window but the device is not clock-suspect — the peers
disagree with each other, not with it — that peer is excluded from the maximum
and the record repairs against the rest. The divergence from *that* peer remains,
and is reported.

An earlier draft said it "resolves when that device's own quarantine fires",
which is an unenforced *always* of exactly the shape the habit below was written
to catch. It resolves only if that peer's value is out of range **by its own
window** too. When two individually-honest devices simply sit a long way apart —
neither broken enough to quarantine itself, neither able to raise its value
without exceeding its own ceiling — nothing fires and the divergence is
open-ended. It is bilateral and reported rather than silent, and the honest
statement is that the design bounds it no further than that.

The guarantee is also over **observable** peers: the consulted set is whatever
the current manifests advertise, so a peer that is offline holding an unpublished
later transition can outrank a repair when it returns. That is the design's
standing behaviour for any deletion rather than something repair introduces, but
it belongs in the statement of what repair guarantees.

A repaired value that ties a peer's loses to a tombstone under the standing tie
rule, so the `+ 1 tick` is load-bearing rather than decorative. Two devices
repairing the same record concurrently converge **when their content agrees** —
both adopt the same observed values verbatim, both land bit-identical, and there
is nothing left to reconcile. When their content differs they do **not**:
repairing concurrently means observing the same peer set, and no rebuild formula
reads a local *timestamp* — the baseline only selects a branch — so two devices
that take the same branch compute the same value and tie at equal `updatedAt`,
`changed`/`changed` on a row the merge table does not resolve on its own. That
divergence is queued for the user's choice (spec §6.3).

Two repairers that take **different** branches do not tie. With a baseline, the
one whose content diverges from it edited the record and stays quarantined, so
nothing it holds is published until the user writes to it again, while the other
adopts the peer value verbatim, and only if that peer still carries the
baseline's content. Without a baseline, the one whose content differs from every
peer stamps `peer + 1 tick` and wins over the one that adopted.

The independence from local timestamps is what makes that analysis hold. An
intermediate draft took `max(local updatedAt, peer + 1 tick)` in one branch,
which
would have made the outcome depend on each device's own value: two concurrent
repairers would then *not* tie, and whichever held the larger local value would
win silently rather than surfacing the divergence. An earlier draft still claimed
convergence outright, reasoning that "each stamps above the greatest it
observed" — which orders each repairer against the *peers* it observed rather
than against the *other repairer*, an unenforced *always* of exactly the shape
the habits below were adopted to catch, written in the commit that adopted them.

One skew does compound mildly: a peer honestly near its own ceiling plus a
repairer whose clock is moderately fast can produce a value a third,
correctly-clocked device rejects. It is bounded by one hop's worth of window and
self-corrects through that device's own repair, so it is recorded rather than
engineered against.

Keeping the plain `max` instead was considered and rejected: it leaves the record
diverged but *stable*, which is genuinely safer than a silent wrong winner, and
that is exactly why the naive reset could not ship. Repairing against observed
values recovers the record without making that trade.

**Which writes set it.** Every write that changes whether the record exists, in
both directions:

- **Creation** seeds it, from a plain clock. A new record is `∅→live` rather than
  a live↔deleted transition, so it needs its own rule or the field would have no
  value for the first deletion's `max` to read.
- **Deletion** — every user-initiated soft delete, including the deferred one
  applied when a pending hold's last citation goes.
- **Revival** — cancelling a pending tombstone by editing the record, and an
  explicit restore from Recently deleted.
- **Quarantine repair** — the one writer that is not a transition. It rebuilds a
  poisoned ordering value from observed peer values without changing whether the
  record exists, and it is listed here because this is the section an implementer
  reads to find out which writes set the field. A draft of this enumeration
  omitted it while two absolutes elsewhere said the field moved on transitions
  and nothing else, which is the same stale-enumeration failure this document
  records one field earlier.

**Every other sync-apply path leaves it alone**, including reference rewriting,
merge-by-recency, reconciliation and the dance merge's scalar recency. Applying a
peer's blob copies that peer's value rather than stamping a new one — the field
records where a record sits in its own existence history, not when this device
last heard about it.

An earlier draft enumerated only the revival cases here, carried over verbatim
from a predecessor field that covered one direction. It contradicted the causal
rule two paragraphs above, and it was the more dangerous of the two to follow:
"which writes set it" is the section an implementer reads to find out which
writes set it, so a deletion would have gone unstamped and the slow-clock
deletion failure would have returned intact.

A device that never learned of a deletion still cannot revive one, because
reviving means acting on a tombstone it can see. An ordinary edit on a stale
device is not a decision about a deletion it never saw, and does not outrank one.

The cost of that choice is stated plainly: such an edit is swept up when the
deletion arrives. It is not destroyed — the record soft-deletes into Recently
Deleted with the edit intact — but the user is not told it happened. Deletions
staying sticky is the deliberate trade, since a deletion silently reversed on
every device is the failure this whole mechanism exists to prevent, and it is
also the harder of the two to notice.

`existenceAt` is `shareable`: it is a bare timestamp with no subject, it must
travel for the rule to work, and it is stored per record on every syncable
kind (see the sync-migration scope; the tables added since were created with it).

Because nothing had shipped when it was added, this landed in envelope `v: 1`
rather than bumping
the version — there was no deployed client that could receive a blob without it.
That reason has expired: a later envelope change bumps `v` (CONTRIBUTING.md,
*Versioned formats*).

Reusing the archive codec matters: it is already hardened (bounded, clamping,
parse-never-fails) and already round-trip tested. Device Sync must not grow a second
serialiser.

### Settings records

Each settings key is its own blob, `kind: "setting"`, with the key as the record
id. Per-key rather than one settings document, so two devices changing different
preferences never collide.

**The per-key registry overrides the column classification, and that precedence
is normative here rather than implied.** `settings.value_json` is classified
`deviceLocal` at the column level — deliberately, so a blanket sync of the
settings table cannot happen by accident. Read literally against the "What
travels" table, the only `shareable` column on a setting is `key`, and a
`custom_dialects` blob would ship as `{"key":"custom_dialects"}` with no value,
silently breaking the promise that dialects and themes travel.

So: for `kind: "setting"`, the **per-key classification in
`settings_registry.dart` governs**, and `settings.value_json`'s column-level
`deviceLocal` is what stops the *table* being synced wholesale. A key classified
`shareable` ships its value; a `deviceScoped` key is not serialised at all.

Note also that settings whose value is an entire collection —
`compound_shorthands`, `custom_dialects`, `custom_dialects_ecd`,
`custom_dialects_square`, `custom_themes`,
`shorthand_mappings`, `user_figure_shorthands`, `walkthrough_snippets` —
collide as a unit, so a
changed/changed conflict on one of them goes to the user, who keeps one device's
set or combines them, rather than to last-writer-wins (spec §6.3 and §6.6,
*Conflict choices*; ADR-004 consequences).

A pass that applies settings records also has to reach the running app, which
caches most preferences in memory: when a pass reports `setting` among its
applied kinds, the app reloads its preferences and settings-backed controllers
(#1828), as a backup restore does. Without that, the change would show only after
a relaunch, and the next local edit of one of the collections above would write
the stale collection back over the one the pass applied. That holds for a pass
that throws after its apply has committed, too (a manifest `PUT` dropped on a
flaky link): the worker isolate reports the kinds it had committed with its
failure, and a worker that dies without reporting is taken to have applied every
kind, at the cost of one spurious reload (#1913). Leaving either to the next pass
does not work, because the rows already match the peers, so that pass applies
nothing and reports nothing. The update and Device
Sync controllers are left out, because none of their keys is a `shareable`
setting.

This requires a schema change: `settings` is `(key, value_json)` with **no
timestamp and no tombstone**, so neither the conflict rule nor deletion can reach
it. **The sync migration** adds `updated_at` *and* `deleted_at`, stamping existing rows
at migration time. Both need classifying like any other column, and the coverage
ratchet will require it.

`deleted_at` is not optional, and this is the part of the migration that has
already shipped: `settings` carries the column and `SettingsRepository.remove`
tombstones by default as of #901 (schema v25). Before that it was a hard
delete, and without a tombstone a removed setting cannot be expressed on the
wire — the peer still holds it, "absence never deletes" preserves it, and the
next sync **downloads it back**. The deletion would reverse every time,
permanently.

#### The real scope of the sync migration

**This design does not name a schema version, deliberately.** Two earlier drafts
did, and both were wrong before review finished. The first called it v22; #748
landed `dance_figures.group_idx` as v22 while the design was being written. The
second called it v23; `main` reached 24 before the ADR was accepted. The number
is whatever the next unreleased schema version is on the day the migration lands
(head itself if head has not shipped, else head + 1), and that is the only form
of the statement that cannot go stale — a design under
review for weeks has no business pinning a counter that other work increments.

Whoever implements it reads the constant rather than this document. Nothing about
the intervening migrations interacts with this one: they touch `dance_figures`
and tables this design does not migrate.

An earlier draft also called it "one column on `settings`". Under first-class
records, and with the provenance gate needing `existence_at` on every kind that can
be tombstoned, it is **eight tables and twenty columns**:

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

`dances` and `programs` already carry `updated_at` and `deleted_at`, so they join
the migration only for `existence_at` — but join it they must, since both can be
deleted and both can be deliberately restored, and the rule has to be able to
tell those apart on every kind rather than most of them.

The syncable tables added since were created with all three columns:
`difficulty_levels` in v34 (#1221), the glossary's two in v40 (#709) and
`event_rules` in v42 (#2340).

Every write that deletes or restores a record must stamp it as
`max(localNow, currentExistenceAt + 1 tick)` — **not** from a bare clock, which
is
the whole point of the column and the easiest part of it to get wrong when
working from a migration checklist. `updated_at` and `deleted_at` are stamped
from a plain clock as they are today: the existing `softDelete` writes one shared
value into `deletedAt` and `updatedAt`, and that stays correct precisely because
nothing causal flows into either of them.

**The backfill rule matters, and the obvious choice is wrong.** Reusing the
adjacent `updated_at` would be the natural thing to reach for and would
reintroduce, through the migration, the exact coupling this column exists to
break: a device that edited a live record after another device deleted it would
carry `existence_at = updated_at` greater than the tombstone's, so its live copy
would win and the record would resurrect on first sync. The corpus at launch is
entirely pre-migration rows, so this would not be an edge case.

Backfill instead from the row's **existence history, not its content history**:

| Row state at migration | `existence_at` |
| --- | --- |
| live | a single constant `T₀`, identical for every live row |
| already soft-deleted | `deleted_at` |

`T₀` is one timestamp chosen at migration time and written to every live row, so
no live row outranks another and the first real transition on any device
establishes the ordering. An already-deleted row takes `deleted_at`, which is
when its existence actually last changed — the one case where a pre-existing
column carries the right meaning.

**`T₀` is per-device, and that resurrects some pre-migration deletions.** A
draft of this section also required `T₀` to be older than every `deleted_at` in
the table, which cannot be satisfied: a value sampled when the migration runs is
necessarily later than deletions already in the past. The two sentences could not
both be implemented, so one had to go.

The constraint is the one dropped, on the maintainer's decision, because at beta
scale every install reaches the sync-capable contract before the first stable
release and the migration's edge cases were judged acceptable. The consequence is
recorded here rather than left implicit:

> Device A deleted record R before migrating, so R carries `existence_at =
> deleted_at`. Device B never deleted R and migrates later, so R carries
> `existence_at = T₀`, which is greater. On first sync the live copy outranks the
> tombstone and **R comes back**.

Two honest qualifications. This is an ordinary situation rather than an exotic
one — two phones set up from the same backup, one of which has deleted something
— and it is **not bounded by the migration window**: `T₀` remains a record's
operative existence value until that record has another live↔deleted transition,
so neither the passage of time nor universal migration retires it. The
alternative, had it been wanted, is one line: make `T₀` a hardcoded pre-release
constant rather than a sampled clock, which satisfies both original sentences and
removes the vector.

`existence_at` is classified `dpv:NonPersonalData` / `shareable`: a bare timestamp
with no data subject, which has to travel for the gate to be evaluable by a
receiver.

Plus **six `_db.delete(` call sites** converted from hard to soft delete across
**six** repositories, and the **`restore()` paths on every kind** — the two that
exist (`DanceRepository`, `ProgramRepository`) plus the six added by this
migration — updated to stamp `existence_at`. Restore is the write that *sets* the
provenance signal, so it is as much a part of this migration's surface as the
deletes are; listing one without the other would leave the gate with no writer.

**Six across six, and the count took two corrections to get right.** An earlier
draft said "across five", reaching that number through two errors that happened
to cancel: it counted `VenueRepository.hardDelete` as a conversion and omitted
`settings` entirely. Both are wrong. `settings` converts — the wire cannot
express a removed setting without a tombstone, which this document's own
settings-record section already said — and `hardDelete` must **not** convert.
It exists solely to revert a just-committed import batch, and turning it into a
soft delete would leave an undone import lingering as tombstones.
`DanceRepository` and `ProgramRepository` both keep exactly such a hard-delete
path on a kind that already soft-deletes, so the precedent is unambiguous.

Worth stating plainly because the arithmetic hid it: a total that matches by
coincidence is not evidence, and neither of the two counts that produced "six"
had the right set behind it.

`Dances` and `Programs` already have `updated_at` and `deleted_at`; they need
only `existence_at`.

##### `DanceRepository` is not the pattern to copy

An earlier draft said to copy `DanceRepository`. That is wrong, and the
difference is not cosmetic: dances are the **parent** in every one of these
cascades, and the five kinds converting here are on the other side of them. Each
needs a per-kind decision, and two of them carry an app-behaviour regression if
converted naively.

**`TagRepository.delete` relied on the FK cascade** to clear `dance_tags` before
the migration. A soft delete is an `UPDATE`, so
**the cascade never fires**: the join rows survive, and because `dance_tags`
gained no `deleted_at` in the sync migration, only the parent's can filter them.
Without that filter the tag would
vanish from the
tag manager while staying silently attached to every dance. The same applies to
`custom_field_values` and `dance_sources`.

> **Every read that joins through to a soft-deletable parent must filter
> `parent.deleted_at IS NULL`.** This is a change to existing query paths, not
> only to the sync code, and it is the part of the migration most likely to be
> missed —
> the migration passes, the tests pass, and the defect only shows on a screen.

**Deletes that are referential guards must keep guarding.**
`ChoreographerRepository.delete` throws while the entity is still credited
(`ChoreographerRepository.delete`); `VenueRepository` and
`PublishedSourceRepository` mirror it. Tombstone propagation appears to require
relaxing them — but relaxing them means a dance can credit a tombstoned
choreographer, with no defined UI treatment.

Instead, **the referential guard is kept and the tombstone is held pending.** A
tombstone applies immediately where the entity is unreferenced. Where it is still
cited, the receiving device **records the deletion as pending, keeps the row live
locally, and does not republish it**; it applies the deletion once its last
citation goes away.

The "keeps it live and republishes it" formulation an earlier draft used is
wrong, and wrong in a way that silently reverses user intent. Republishing
bumps `updatedAt` under *Content changes must move the discriminator*, so the
still-citing device would out-rank the deleting device's tombstone; the
deleting device downloads its own deletion back, and since the user has already
deleted the entity once, nothing re-tombstones it. The entity would be live
everywhere, permanently, with no signal that the deletion had been undone.

Holding the tombstone pending instead means the deletion is never out-ranked and
never republished. The two devices are legitimately divergent — one still needs
the row, and says so only to itself — and they converge as soon as the last
citation is removed. In the inverse ordering, a device that has tombstoned a tag
and then receives a dance citing it leaves the dance out and reports it, rather
than writing a join row against a tombstoned parent. A later pass applies the
dance once the tag is live again. *(Corrected 2026-12-22: this used to say the
device revives the tag, which was never built. The maintainer chose to keep what
the app does; documentation audit, question 6.)*

Every kind counts live owners only, difficulty levels included: a dance in
Recently deleted holds nothing back, so a level tombstone is held pending only
while a live dance uses it. Levels used to be the exception, counting tombstoned
dances too; the maintainer's trash-policy decision (2026-10-29, option b) removed
it, and sync-spec §6.8 was amended on 2026-10-30 to match.

This preserves the property the guard exists for — no dance ever credits a
tombstone — without achieving it by resurrecting deleted data. The cost is real
and is disclosed rather than hidden: a deletion can sit unapplied on another
device indefinitely, and the user is not told why. See the Consequences section of
[ADR-004](../adr/004-device-sync-and-athenaeum.md#consequences).

**A local edit cancels the pending tombstone.** If the user on the holding
device edits the entity while a deletion is pending, that is a deliberate act on
a record they can see, and it revives the entity: the tombstone is discarded and
the row is republished as live.

The hole this closes is the opposite of the one an earlier draft of this
paragraph described. That draft said the edit "would be published anyway,
advance `updatedAt`, out-rank the tombstone and resurrect the entity through
the back door" — but a pending-held record is advertised *as the tombstone*
(see below), so the edit is never published at all. What actually happens
without the rule is that the deferred deletion lands when the last citation
goes and overlays the retained tombstone body onto the edited row: the user's
work is destroyed, silently, and the record is deleted. Issue #1356 reported
exactly that. The rule is therefore about not discarding a deliberate edit, not
about preventing an accidental resurrection.

Because the held tombstone is never written to the local row, the cancelling
stamp must be floored against the *tombstone's* `existenceAt` and not only
against the row's own. Flooring against the row alone yields the bare clock,
and a device whose clock is behind the deleting peer's would stamp at or below
the tombstone it is cancelling — which the equal-`existenceAt` rule resolves in
the tombstone's favour, undoing the cancellation on the next pass. The same
floor applies to an explicit restore of a record that was locally deleted while
a hold was in place.

The gate is the **provenance** of the write, so the deliberate edit has to be
declared by the caller rather than inferred: the same repository entry points
serve imports, archive restore and automatic writes such as reverse-link
back-population, and any of those cancelling a hold would silently reverse
another device's deletion of a record the user never opened.

**An inbound revival that out-ranks it cancels it too.** Where a peer's live
copy wins the `existenceAt` comparison against the held tombstone, the deferred
deletion has been overtaken and is discarded with it. This paragraph previously
read "and nothing else does", which put it in conflict with the existence rule:
the revival had already won, yet the held row survived and re-applied the
deletion the moment the last citation cleared — undoing the revival, with
nothing shown to the user, because a pending deletion is not a surface they can
see. Maintainer-decided; the reasoning below about provenance is unaffected,
since the discriminator is still `existenceAt` and a revival stamps above the
tombstone it revives by construction.

**The gate is the provenance of the write, not the resulting timestamp.**
Phrasing the rule as "a newer `updatedAt` out-ranks the tombstone" would make
every mechanism that bumps `updatedAt` a cancellation path, and the design
requires several: reference rewriting after reconciliation, merge-by-recency, and
the dance merge's scalar recency all advance the discriminator without a user
touching anything. A third device silently reconciling a same-named duplicate
would otherwise reverse another device's deletion, with nobody having edited the
record on any device. Cancellation therefore keys off **`existenceAt`** — the
timestamp a deliberate un-delete sets and no sync-apply path ever writes —
however new the resulting `updatedAt`.

**The same gate governs an *applied* tombstone, not only a pending one.** On the
device that actually performed the deletion the tombstone is applied, and there
the ordinary merge rule — `changed`/`changed` → higher `updatedAt` wins — would
otherwise let any live copy with a newer timestamp win. Since reconciliation,
reference rewriting and the dance merge all advance `updatedAt` without a user
edit, a third device could manufacture a live record newer than an applied
tombstone and the deleting device would download it. So the rule is stated once,
generally: **when two copies disagree about existence, the greater
`existenceAt` wins.** Pending and applied tombstones are the same rule seen
at two moments, not two rules — and because the test is a comparison of two
fields both blobs carry — each stamped strictly after the transition it
supersedes, so the comparison does not rest on the two devices' clocks
agreeing — a receiver can apply it with no local history at all.

**A pending-held row is advertised as a tombstone, not withheld.** The holding
device publishes the deletion it has not yet applied: its manifest carries the
entity as a **tombstone**, while the row stays live locally until its last
citation goes. It never publishes the entity as *live*, which is the property
that stops the deleting device downloading its own deletion back.

An earlier draft omitted the entity from the manifest entirely. That stopped the
resurrection but broke **referential closure**, because the device goes on
advertising the dances that cite the entity. `dance_authors.choreographer_id` is
a hard FK with `onDelete: cascade`, so a fresh-attaching device that downloads
one of those dances and can find no record for its author fails at COMMIT and
**discards the entire batch** — and if the deleting device has since purged the
tombstone, the blob is unreachable from any manifest and garbage-collected, so
there is nothing to fetch at all. Publishing the tombstone keeps the FK target
addressable while carrying exactly the same "this is deleted" claim.

**Fresh attach refuses such a dance too.** A device attaching for the first time
can download a tombstoned entity and a dance citing it in the same batch, and it
has no baseline, so none of the steady-state deletion logic applies to it.
Applying both would leave it holding a dance that credits a tombstone — the state
the whole mechanism exists to prevent, reached on a clean device. Fresh attach
therefore applies the tombstone, leaves the dance out and reports it, exactly as
the steady-state path does. The cost is that while a peer holds a deletion
pending, an attaching device does not get the dances that still cite the record.

**The baseline is not advanced for a pending-held record, and the merge table
does not see it.** A pending-held record has **two hashes on one device**: the
published manifest carries the tombstone's, while the baseline keeps the live
row's. The steady-state algorithm computes "the local manifest" once and then
compares local against baseline, so read literally those two differ, the record
reads as `changed`, and the merge table routes it to upload or conflict — the
opposite of a stable hold.

So the two are decoupled explicitly: **the merge comparison uses the live row's
hash, and the tombstone hash substitutes only when the published manifest is
serialised.** A pending-held record is owned by `pending_deletions` alone and is
excluded from the local-versus-baseline comparison entirely; the deferred state
is not something the merge table can express. Advancing the baseline instead
would leave the local row permanently differing from it, so `changed`/`same`
would fire every pass and the device would republish its stale live blob forever
— the same resurrection reached through upload rather than download.

**`tombstone_blob` is `shareable`, not `deviceScoped`, and that split is
deliberate.** The other columns in `pending_deletions` are per-device
bookkeeping — which record, when, which tombstone — and are meaningless
elsewhere. The blob is not: it is the record's own serialised content,
`deviceLocal` fields already omitted, and the **entire reason** for keeping it is
so the holder can re-`PUT` it to project infrastructure. `deviceScoped` asserts a
value is never transmitted **by any route at all**; these bytes are transmitted
verbatim, so that label would have been false. Nor is this
`protocolIdentifier`, which permits transmission precisely because the value is
a routing token rather than content — these bytes are the content.

The distinction matters against `review_queue.candidate_blob`, which *is*
`deviceScoped` and correctly so: that candidate is a local adjudication artifact
that is never uploaded. Retention is what separates them from transmission.

Classifying it honestly also keeps the registry's accounting intact. A tombstoned
choreographer still carries its name, so these bytes hold third-party personal
data at rest in a second location. Folding them into an opaque `deviceScoped`
row would have told a future audit both that they never leave the device — they
do — and nothing about whose data they hold.

**Why the bytes are retained at all.** The holder may need to re-`PUT` the blob:
garbage collection is reference-counting over current manifests, and the holder's
own manifest only begins referencing the tombstone hash once it publishes. In the
window before that, if the original deleter has already purged its local
tombstone and a sweep fires, the blob can be collected — leaving the holder
advertising a hash with nothing behind it, which is precisely the "target still
addressable" property the advertisement rule exists to provide. Keeping the bytes
lets the holder restore it.

The cost is bounded by the per-kind blob cap rather than being small in absolute
terms. An earlier draft called a tombstone "a few hundred bytes"; that
understates it, because soft delete only stamps `deletedAt` and `updatedAt` and
leaves every other column intact — which this design depends on elsewhere, since
it is the same soft delete that backs the Recently deleted screen. A tombstoned
choreographer or venue therefore still carries its full notes, URL and address
content. The retention decision is unchanged, since the count is bounded by
currently-pending items and each entry by the existing cap, but the justification
should not lean on a size claim that is not true.

**Only dances and programs have a retention sweep.** It runs after 30 days by
default (90 days or never can be chosen). It erases a row Device Sync never
published; a published one is blanked and its tombstone stays (sync-spec §3.2).
Tombstones of the other kinds (tags, choreographers, venues and the rest) have no
sweep and are kept for good; they are small. The maintainer chose to keep them on
22 December 2026 (documentation audit, question 15).

**A purge must not cascade off live records.** `DanceRepository.purgeDeleted`
guards its hard delete with `_cleanupDanglingReferences` and a GC that never
weakens the delete-guards. A choreographer or tag purged by its own repository
*without* such a guard would cascade `dance_authors` / `dance_tags` /
`dance_sources` / `custom_field_values` off **live** dances
(the `DanceAuthors`, `DanceTags`, `DanceSources` and `CustomFieldValues` FKs in `tables.dart`) — silent loss of authorship, tags, citations
and custom values. Every purge added here must refuse to hard-delete an entity
still referenced by a live record.

That requirement is now enforced in each repository rather than assumed: the
tag hatch was the last one running no check at all, and gained one in issue
#1357. The same issue extended the rule past live owners — an erasure is also
refused, and downgraded to a tombstone, when the only surviving join rows
belong to *tombstoned* dances, because the cascade destroys their data just as
thoroughly and a restore cannot bring it back.

#### Land the migration first, before any other sync work

**The sync migration should ship ahead of every other piece of this programme**, on its
own, before the protocol, the client or the server exist.

Three reasons, and the third is the one that matters most:

1. **It is the only change in the programme to tables that had already shipped**
   (the sync-local tables are new and start empty). Getting it out of the
   way leaves the rest as pure feature work with no migration risk, and lets the
   migration be reviewed as what it is — a small, independently testable change
   with its own fixture and red-run proof — rather than as one commit inside a
   large feature.
2. **It is independently sensible.** A modification timestamp on settings is
   defensible on its own terms; nothing about it presumes Device Sync ships, so nothing
   is wasted if the programme stalls.
3. **It defuses the one-time ordering effect.** The known wart is that each
   device stamps `updated_at` at *its own* migration time, so the device that
   upgrades last wins every settings conflict on first sync. That is only true
   while the stamps still reflect *migration order*. Ship it early and users
   spend the intervening releases actually changing settings — and every real
   change overwrites the migration stamp with a genuine one. By the time Device Sync
   arrives, `updated_at` largely reflects real recency, which is what the
   conflict rule assumes. Ship it *with* Device Sync and every device syncs for the
   first time carrying stamps that mean nothing but "when I upgraded".

The gap between the two releases is doing the work here, so earlier is strictly
better and there is no reason to wait.

### Content hash

`hash = lowercase-hex(SHA-256(canonical-json(blob)))`

Canonical JSON means keys sorted lexicographically, no insignificant whitespace,
and a pinned number form. Two devices that hold an identical record **must**
produce an identical hash, or delta sync degrades to full sync.

**The rules are RFC 8785 (JCS), adopted by reference, plus NFC.** That decision
was made late and it corrects a real gap rather than tidying one. For a long
time this section said "pick one form and pin it" about numbers and left the
rest — string escaping, `-0.0`, exponent form, trailing zeros, and what
"lexicographic" sorts by — to the encoder. Inside one Dart codebase that is
invisible: one shared encoder makes every unstated rule agree with itself. It
bites the *second* implementation, which is the entire premise of a document
that carries a `v` version and a conformance section.

The concrete case is not hypothetical. `custom_field_values.value_num` is a
`RealColumn` classified `shareable`, and those join rows ride inline in the
`dance` blob, so a fractional user value really is hashed. A shortest-round-trip
encoder and a `double.toString()` encoder disagree on it, and the record then
reads `changed`/`changed` on every pass forever.

Adopting a standard beats writing our own three paragraphs here, because float
formatting is exactly the kind of rule that looks simple and has been got wrong
for decades; RFC 8785 has test vectors and existing implementations, and §9 can
just cite them. Two things it does *not* settle we state ourselves: Unicode
normalisation, which JCS explicitly puts out of scope, and the JSON-inexpressible
floats. NFC matters because titles are arbitrary user text — the same title
pasted from a macOS filename (NFD) and typed on Android (NFC) displays
identically and hashes differently, which is the same permanent non-convergence
the sub-tick timestamp rule exists to close, arriving by a different door. NaN and
±Infinity matter because SQLite `REAL` admits both and JSON encodes neither; the
tempting coercion to `null` or `0` would silently alter a user's data *and*
still not converge, so rejection is the only answer that is honest.

**Where NFC applies was wrong for thirty rounds, in a way the analogy caused.**
The rule was originally written as "normalised on ingest as timestamps are", and
the comparison is what hid the defect: for timestamps, an ingest-scoped rule
really is enough, because a `DateTimeColumn` persists as unix seconds and
sub-tick precision cannot survive *any* write, local or remote. The
representation enforces the invariant — which is also why an inbound sub-tick
value is now refused outright rather than normalised; there is nothing left for
a later pass to find. A TEXT column enforces nothing, so the same scoping
applied to strings leaves the largest population of strings in the app — the
user's pre-existing library, which never arrived through a sync path — never
normalised at all. §6.2 step 4 uploads it verbatim; the device re-serialises
from the same unchanged rows every pass afterwards, so it emits NFD forever
while every peer that ingests it stores NFC. One record id, two byte strings,
permanently. It also quietly broke §6.10, which assumes its inputs are already
NFC on the strength of this very rule, while at fresh attach one side of every
dedupe comparison is exactly that never-ingested local library. The rule now
covers every write path that can populate a `shareable` string.

**The claim that grounded this needed narrowing, not deleting.** When it was
written it said there is no Unicode normalisation anywhere in the app, and by
round 33 that was false as literally worded: #1024 added `nfc()` calls in
`dedupe.dart` and `import_pipeline.dart`, and `unorm_dart` is a dependency of
`compendium_core`. It remains true in the only sense the argument uses. Both
call sites normalise a value being **compared** — a fold table and a
choreographer matching key — and neither writes a normalised value back.

**That narrowed claim has since expired too, and the rule survives a second
narrowing.** #1119 added `normalizeShareableText` in the storage layer and
routed every repository write through it, so stored values are normalised today
and the write-path half of this argument is satisfied. Two things it did not do
kept §4.1 alive: it composed NFC and sanitisation in the order §4.6 rules out,
and it repaired a row only when that row was next written — so the rows §4.1's
one-time pass exists for, the ones never edited since import, were untouched by
it. Both are done: #1137 corrected the order, and the one-time pass ships as
`_normaliseShareableTextIfNeeded`.

**Correcting the rule was not the same as assigning the work, and I did only
the first.** Round 31 fixed §4.1 and left the implementation plan saying "NFC
normalisation applied on ingest" — the exact scoping the spec now spends four
paragraphs rejecting — while the local-edit and import work the corrected rule
creates appeared in no unit at all. The plan is the document an implementer
builds from, so an unpropagated fix builds the defect it was meant to remove.
This is the same shape as the paraphrase pattern one level up: the fix got the
scrutiny, the scaffolding around it did not. W18 exists to own that work.

**"Normalise on write" misses precisely the rows the rule was written for.** A
title imported two years ago and never edited is never written again, so no
write-path rule reaches it — and the pre-existing library is exactly the
population §4.1's own justification names, because §6.2 step 4 uploads it
verbatim at first attach. A rule that repairs everything except its motivating
case is not a rule that works. Hence the one-time backfill.

The backfill must **not** touch `updated_at`. Two devices upgrading at different
times then normalise the same NFD row into identical bytes with identical
stamps, so it presents as `same` and no conflict arises. Bumping the stamp
instead would hand every normalised row to whichever device upgraded last — a
mass, direction-arbitrary resolution over rows nobody edited. That is the same
hazard as the migration-stamp wart, and it would be self-inflicted.

**But "must not touch `updated_at`" collided head-on with invariant I1**, which
requires any change to serialised content to advance it — and the collision was
introduced by the same round that wrote both rules, in two documents, with a
conformance test codifying each side. The two clauses were written a page apart
and neither mentioned the other. §4.1 half-conceded the problem with a phrase —
"content did not meaningfully change" — that quietly appealed to an exception I1
does not contain. A hedge in prose is where a specification records that it
knows it is contradicting itself.

The resolution is worth stating in general form, because the tempting fix is
worse than the problem. **Name the property, not the operation.** The obvious
repair is to list §4.1's pass as I1's sanctioned exception, and that is a
whitelist — the exact "maintained enumeration relocates the forgetting" that
W17's own ratchet argument rejects three sections later. The next such pass gets
added by whoever remembers, which is how the first omission happened. So I1 now
carries a *condition* that a claimant proves by test rather than a name it
cites.

That reframing then did work I did not anticipate, which is the usual sign it is
the right one. It settles the collision rule too: the pass must skip a `UNIQUE`
collision rather than merge it, and the decisive argument is not "merging is
rude" but that a *user* resolving the same pair differently on two devices is
precisely the divergence I1 orders — so a pass that could merge would forfeit
the exemption it depends on. Two blocking findings turned out to be one
question.

**And then the property I named was false, which is the more useful half of the
story.** The condition I wrote was "pure, idempotent, **row-local**, computed
identically by every device" — and the collision rule I derived from it in the
same commit *reads sibling rows by construction*. Whether a row is normalised
depends on whether some other row normalises to the same `UNIQUE` value, so a
device holding a colliding pair skips while a device holding only one of them
does not. The pass is not row-local, and the sentence authorising it said it
was.

The lesson is not "check your work". It is that **a fix and the justification
written to support it are two artefacts, and only one of them gets reviewed.**
The collision rule was scrutinised hard — it is the part with the failure modes.
The clause it hangs from was treated as settled because it was the thing being
applied. Generalising: when a round produces both a rule and the principle the
rule is justified by, the principle is the newer of the two even when it reads
as the older, and it inherits none of the scrutiny the rule attracts.

**The mandated proof could not have caught it, and that is the part worth
keeping.** I had required a claimant to show that "two independent runs over the
same input produce identical output". That test is aimed at nondeterminism —
clocks, device ids, randomness — and a cross-row read is *perfectly
deterministic* given a fixed database, so the collision pass sails through it
while doing the exact thing the property forbids. A proof obligation that cannot
fail against the defect it was written for is worse than none, because it
converts an unexamined assumption into a discharged one. The condition is now
two-part — content-derived **and** divergence-surfacing — and the second half is
proved by running the operation over *two databases containing the same row*,
which is the only shape that can see a sibling read at all.

The repaired property is also the more honest one, and it was already in the
document: the pass does not guarantee that no divergence occurs, it guarantees
that **any divergence it can produce is reported and never silently resolved**.
That is what a stamp would have bought, obtained without inventing an order over
rows nobody edited. I had this argument in hand and wrote the exception on a
stronger claim instead, because the stronger claim sounded cleaner.

**Skipping is not free, and my description of the cost was itself too kind.** A
skipped pair stays un-normalised, so if a peer holds only one of the two rows,
that peer normalises its copy and this device does not. I wrote that the
resulting `changed`/`changed` tie "resolves and is reported". §6.3, ten
paragraphs away, says the opposite in as many words: neither side wins, neither
body is applied, and it is re-reported on **every** subsequent pass until a human
edits one side. It is a standing non-convergent state, not a resolution — and
"resolved and reported" is the exact hedge-shaped phrasing this design already
identified as how a specification records that it knows it is contradicting
itself. The design still prefers it to a silent merge. It is a residual, and it
had to be written as one.

*Amended 2026-12-22: the tie rule has since changed (spec §6.3, 2026-10-02 and
#1729). Such a tie is now queued for the user's choice, or settled by rule where
nothing the user is shown differs; between tombstones it is still reported.*

**A skip recorded as final is a defect with two faces.** Nothing re-ran the pass
after the completion marker was written, so a skipped row stayed un-normalised
permanently — and separately, tombstones occupy their natural keys, because soft
delete is an `UPDATE` and none of the four `UNIQUE` indexes filters on
`deleted_at`. Compose those and a **live** row is blocked forever by a **dead**
one the user cannot see, cannot list and cannot act on. I had reached for a
special case for tombstones. The better fix was one rule that dissolves both:
record each skipped row and retry it on each open. Then every blocking
condition — a rename, a delete, a purge, a reconciliation — resolves itself at
the next launch with no rule naming any of them. Two findings, one root, and the
narrower fix would have left the other half live.

**The obvious implementation of "detect a collision" violates the rule it
implements.** Try the write, catch the `UNIQUE` violation. But when two rows sit
in different decompositions, the first write *succeeds* — nothing holds the
target value yet, because the second row is still in its own un-normalised form
— so exactly one member of a pair the rule says to leave alone gets normalised,
and which member depends on row order. The spec had a MUST ("leave **both**
un-normalised") and no mechanism that could deliver it. The fix is to group by
target value before writing anything, which removes the ordering question rather
than answering it. **Specifying an outcome is not specifying a procedure**, and
where the natural procedure quietly fails the outcome, the spec owes the
procedure.

**A pass defined over a classification will reach columns the classification
does not know about.** "Every `shareable` string column" includes `settings.key`
— which is `shareable`, and is also the settings record's *identity*, so
normalising it renames the record instead of repairing it. It is inert today
because settings keys are ASCII app constants and NFC is the identity function
over them, which is precisely why nobody would find it. A rule scoped by a tag
inherits everything the tag was drawn around, and the registry was drawn around
egress, not identity.

**A bulk write is not a loop, and the codebase already knew that.** Two further
constraints came from reading how the existing one-time sweeps behave rather
than from reasoning about sync. They write their completion marker only after
the whole pass succeeds, so a single throwing row is retried from scratch on
every launch and the sweep never completes — skip-on-collision is what makes
that idiom safe here, since nothing raises. And `dance_fts` /
`dance_substring_fts` hold literal text maintained by the *repository layer* on
each write, so a bulk `UPDATE` that bypasses that layer leaves search matching
the pre-normalisation text. `runDerivedRebuild()` fixes it and, conveniently,
touches none of the three stamps, so it composes with the rule above. Both are
the kind of defect that is invisible from inside the specification and obvious
from inside the repository.

**Reading the precedent is not the same as citing it.** The plan told an
implementer to call `runDerivedRebuild()` "unconditionally, as
`_normaliseInversePairMoveIdsIfNeeded` already does". It does not: it gates the
rebuild on `!alreadyRebuilt || rewroteAny`, and a second call site in the same
file gates on a rewrite count alone, with a comment written specifically to
contrast the two forms. So the plan cited a precedent that says the opposite of
the instruction it was supporting — and the instruction was *also* wrong once
skips became retryable, because a retry pass in which every group still collides
writes nothing and has no index to rebuild. The citation was doing the work of
an argument. This is the same class as the paraphrase failures of rounds 30–31,
one step removed: there the spec restated an algorithm it named, here the plan
characterised a function it named. **A named function in a normative sentence is
a claim about code, and it is checkable in one `grep`** — which is exactly why
leaving it unchecked is expensive.

**A fix that mandates new persisted state must classify it in the same breath.**
The retry that answered the tombstone problem quietly introduced a table — and
it appeared in neither the spec's storage inventory nor this document's, under
each inventory's own rule that everything persisted is classified in the PR that
adds it. This document had *already catalogued itself* doing this exact thing:
"introduced as behaviour with no storage; so was `id_aliases`; so was the
pending tombstone." The rule was written, the instances were listed, and the
next instance still walked past it one page later. **A rule about a class of
mistake does not fire on the mistake; only a mechanism does** — which is the
argument the coverage ratchet already rests on, applied to a design document
that has no ratchet of its own.

**The lifecycle question is the one that actually loses data, and the obvious
precedent is wrong.** `normalisation_skips` is the first thing this design
persists that is not store state in any sense. A `UNIQUE` collision between two
Unicode forms is a fact about *this library* — true before the device attaches,
while it is attached, and after it detaches. Its nearest visible neighbours,
`id_aliases` and `review_queue`, clear with the baseline, so an implementer
reaching for the obvious precedent drops every owed repair on the next `409`
while the completion marker goes on asserting the scan is finished. Silent, and
invisible in support. **New state inherits a lifecycle by proximity unless the
design states one**, so the statement is the whole of the work.

**Two findings dissolved into one design move, again.** The retry's "no longer
collides" test was under-specified, and the reading that comes naturally —
judge the recorded group — raises: a row created *after* the skip was recorded
can take the target value legitimately, and a later rename then leaves a
one-member group that "no longer collides" straight into it. Re-deriving from
the **live column** fixes that, and it also makes the recorded target value and
group membership unnecessary, which collapses the entry to `(table, column,
record_id)`. That in turn answers the classification question the same round
raised: the table stores no name, only the address of a row, so nothing in it is
`shareable` and nothing is ever re-transmitted. **Storing a snapshot of a
condition invites acting on the snapshot**; storing an address forces the
re-derivation that was correct anyway.

**Scoping a rule to "the target value" forgot which table the value lives in.**
Four `UNIQUE` indexes on four tables, and grouping by target alone treats a
tag and a choreographer sharing a name as a collision — skipping both
*permanently*, because a cross-table collision never stops colliding and the
retry can never clear it. The bug is worse than the one it emerges from: the
real collisions it was written for do resolve.

**A mutation description can be invalidated by a carve-out added elsewhere in
the same round.** §9's write-path ratchet was mutation-proved by "add a writer
that skips normalisation — the row is stored NFD and is uploaded verbatim". The
ordinary-edit carve-out made that outcome *legitimate*, so a test written to the
description could no longer distinguish the bug from sanctioned behaviour. The
ratchet was fine — it asserts **routing** through the choke point, not stored
bytes — but the mutation had to be restated in the same terms. **When a
conformance clause is expressed as an outcome and the spec later sanctions that
outcome, the clause rots silently**, because nothing links the carve-out to the
test that assumed it impossible.

**Round 36: a rule restricted to a subset must be shown equivalent over that
subset, not merely cheaper.** The round-35 fix replaced retry's stale-membership
test with a live-column test, which was right about the case it was written for
and wrong in the opposite direction. A mutually-colliding pair occupies nothing
— each member still holds its own un-normalised bytes — so a live-occupancy test
sees a free target for whichever member it reaches first, writes it, and blocks
the other. The pass's whole purpose is that such a pair is left whole, and retry
undid it along an iteration order nothing specified. The fix is both halves: the
grouping test *and* the occupancy test. **When a rule is re-expressed over a
narrower input set, the question is not whether the new test is sound but
whether it agrees with the original on every member of that set** — and here the
answer depended on an invariant (every un-normalised row is recorded) that was
true but unstated, which is why nothing flagged the gap.

**A guarantee stated in one section is not implemented by the section that owns
the event.** §4.1 said a restore clears the marker and `normalisation_skips`;
§6.11, the normative restore procedure, and W9, the unit that builds restore,
both said only that the baseline drops. An implementer builds restore from
§6.11 and W9. This is the same shape as round 35's inventory gap and round 32's
ownership gap, and it is the most repeated defect in this review series:
**the place a rule is written is rarely the place it will be read.** Every
cross-cutting rule needs a second home in the section that owns the trigger.

**"Cleared when it succeeds" is not a lifecycle — it omits the row going away.**
`normalisation_skips` entries cleared on being written, and on a wholesale
restore, and by nothing else; a hard delete left an entry naming a row that
could never be written and never cleared. The path was already shipped
(`ImportPipeline.undo`), and the obvious remedy was structurally unavailable,
because a polymorphic `record_id` spanning three tables cannot carry
`ON DELETE CASCADE`. **State what retires a record, not just what satisfies
it**, and prefer putting the retirement where it is self-healing — in the
consumer that already visits every entry — over spreading it across every
present and future delete path.

**A coverage matrix drifts when a section gains an obligation owned elsewhere.**
§3.2's row named W4 + W14, but the new table's lifecycle is built and tested by
W18, which serves §4.1. The matrix was not wrong when written; it was made wrong
by an addition somewhere else, and nothing links the two.

**Round 37: a rule is not implementable because it is stated precisely — it is
implementable when the operation it names exists.** §4.1 said to retire an
entry whose row no longer exists and, four lines later, never to retire one
whose row is soft-deleted. Both sentences are right; together they require a
read that ignores `deleted_at`, and no such read exists in any of the three
in-scope repositories — every `getById` there filters, and none takes an
`includeDeleted`. Both states come back `null`, so the *natural* implementation
retires exactly the entries the second rule forbids and drops owed repairs
silently. `DanceRepository` does take `includeDeleted`, which makes the pattern
look uniform when it is not. **When a rule turns on a distinction, name the
query that draws it and say whether it exists** — a correct rule resting on an
absent accessor fails in whichever direction the nearest available accessor
happens to point.

**Ask what a duplicate row does before deciding a key is bookkeeping.** Nothing
said recording a skip was an upsert, and every other table in the storage
inventory states columns without keys too — so the omission was consistent, and
consistently harmless everywhere else. Here a second entry for the same row
satisfies the retry test's "another recorded row deriving this target" against
its own twin, so the row blocks itself forever for a collision that does not
exist. **The question is never whether a table needs a key in general, but what
its own consumers do when a row appears twice.**

**An enumeration offered as a completeness proof needs the same scrutiny as the
rule it justifies.** The two-condition retry test rests on "every un-normalised
in-scope row is recorded", supported by three sources with restore called *"the
one event that introduces rows no pass has judged"*. It isn't: widening the set
of `shareable` columns brings unjudged rows into scope while the completion
marker asserts the scan is finished — and the server-readiness rule already
treats adding a `shareable` field as an anticipated, recurring event, so the
design planned for the trigger without connecting it to the claim. A
justification written to close a gap is the least-reviewed artefact in the
document, because it reads as the premise rather than as new work.

**Say which condition carries which guarantee.** The review's systematic pass
established something the document had not claimed for itself: raise-safety
rests on the live-occupancy condition *alone*, independent of the completeness
argument, while the grouping condition is what prevents divergence. That is a
stronger foundation, and it means a flaw in the completeness enumeration cannot
cause a crash — only a missed repair. **A two-part test whose parts protect
different properties should say so**, or every future reviewer re-derives it and
every future editor risks weakening the half that was load-bearing.

**Round 38: citing a codebase convention is not the same as reproducing the part
that makes it safe.** The pass was told to write its skips and its completion
marker in one transaction, "on the convention `repositories.dart` already uses
for one-time sweeps". That convention exists, but it has two shapes, and the one
that applies to a sweep needing a derived rebuild has **three** steps rather
than two: the rewrites commit alongside a durable *rebuild owed* flag, the
rebuild runs outside the transaction, and the done-marker is written only after
it succeeds. Taking the two-step shape leaves a crash window in which the marker
says the scan finished while the search indexes still hold pre-normalisation
text — permanently, because later passes write nothing and the design forbids
rebuilding when nothing was written. **When a rule leans on an existing pattern,
name the steps, not the pattern**, and check whether the pattern has variants
that differ in exactly the property being relied on.

**An obligation should be stated over the condition, not over the event you
expect to cause it.** The rule said a *migration* widening the in-scope column
set must clear the completion marker — but one of the two triggers the same
paragraph names, reclassifying a column to `shareable`, is an edit to a plain
map entry with no schema change, no version bump and no migration at all. The
emphatic half of the rule was therefore inert for half the cases it was written
for, and an implementer building exactly what it said would satisfy it
vacuously. Restating it as a comparison — re-run whenever the live in-scope set
is not a subset of the recorded one — catches both triggers with one mechanism.
**A rule keyed to a mechanism silently excludes every path that reaches the same
state by another route.**

**Two outcomes, not one: the carve-out cannot absorb a genuine duplicate
(#1348).** §4.1 used to state this as one rule: store the value un-normalised,
and never reject the edit. Read that way it is unimplementable, and the first
implementation showed what happens when you try: three repositories wrote the
row's **old** value back, recorded a skip and raised nothing, so the editor went
on showing a rename the database had not taken. The remedy §4.1 names is only
available while the user's own bytes differ from the incumbent's; when the user
types the incumbent's exact name there is no un-normalised form left to store,
because storing it is the `UNIQUE` violation. So the collision splits into two
questions — *did the value change?* and *would the deferred form still
collide?* — and the answers are a visible refusal with **no** skip recorded, or
§4.1's carve-out unchanged. Recording a skip for the refusal would be the worse
half of the old behaviour surviving the fix: nothing was left un-normalised, so
the bounded retry would carry an entry it can never discharge on the strength of
a collision that ends the moment the user picks another name. Merging the two
records was rejected on §6.6 step 1's grounds — whether two similarly named
records are one entity is a judgement this design keeps out of automatic paths,
and a merge touches every citing dance.

**The deferral is of composition only, never of sanitisation.** The carve-out
stores the user's value with NFC deferred; it does **not** store the raw string.
§4.6 binds the sanitiser to every write path with no carve-out at all, on the
grounds that a record's hash must identify its visible text, so a write that
skipped it would let a normalisation collision smuggle a `U+200B` past a rule
that has nothing to do with normalisation. Expressing the composing transform
over the sanitising one, rather than beside it, is what makes that structural:
the deferred form is by construction a value that derives the same target, which
is also what lets the pass re-attempt it from the stored bytes alone.

**Two writers of one table need a pinned spelling, not just a pinned shape.**
The primary key's *columns* were specified exactly; the *strings* that go in
them were not, and the table has two independent writers whose entries retry
correlates by grouping on those strings. Two reasonable conventions exist in
this codebase and it reaches for both. A mismatch produces no error, no
exception and no failing test — collision detection simply stops correlating.
**Where two producers must agree on a value, generate it from one source**, the
standard the design already sets elsewhere for the identical
registry-versus-code mismatch.

**The conformance vector and the normative prose can drift apart, and the vector
is sometimes the stricter of the two.** The §9 mutation for the widening rule
tested the reclassification case, which the prose's migration-gated obligation
would not have caught — so a conforming implementation could fail a test it was
never told to pass. Worth checking in both directions: the usual drift is a test
that has gone slack, but a test that has stayed strict while the prose narrowed
is the same defect wearing different clothes.

**Round 39: a convention's safety is often not local to the code that
demonstrates it, and citing that code does not import it.** Round 38 fixed a
rule that had cited a sweep convention while omitting its durable rebuild-owed
flag. Round 39 found that the repair had reproduced the flag while omitting what
makes the flag work: the rebuild is not performed by the sweep that sets the
flag, but by an unconditional, pass-independent check at the top of the
migration path that runs *before any sweep*, reads that one specific key, and
clears it. A "durable rebuild owed flag" read as a private flag the pass owns
and clears is inert — after a crash the resumed pass rescans, finds nothing left
to rewrite, and never fires the rebuild. The lesson generalises past this
instance: **when a rule points at working code, trace where the guarantee is
actually enforced**, because the mechanism is frequently one layer out from the
example, and the example is what gets copied.

**Scope an obligation by the action that causes the hazard, not by the actor you
were thinking about.** The three-step commit rule was written for the one-time
pass and phrased around its completion marker — but retry also writes rows, and
retry never writes that marker, so the rule silently excluded the path that runs
forever rather than once. The hazard is created by *writing a row before the
rebuild*, and that is what the obligation should have named. The cited
implementation had already made this choice, keying its flag off "did this
rewrite anything" rather than off a pass lifecycle; the spec imported the shape
and re-narrowed the scope the source had deliberately made general. **Ask which
paths reach the hazardous state, then check the rule names all of them.**

**A containment test is directional, and the direction it ignores can come
back.** The widening comparison was stated as "re-run when the live column set
is not a subset of the recorded one", which is correct for every addition and
correct for a removal — but it means the recorded set never contracts, so it
becomes a high-water mark, and a column reclassified out and later back in is
still contained and never re-runs. Meanwhile the interval out of scope is
exactly when its rows can accrue un-normalised text unrecorded. Inequality costs
one no-op scan on a rare event and has no direction to ignore. **When a
predicate compares two evolving sets, walk all four directions rather than the
one that motivated it.**

**A derived input can disable the mechanism built on top of it.** The re-run
trigger depends on computing "the live in-scope set", and the obvious
implementation — hand-listing the `shareable` string columns — cannot be read
off the registry, because the classification carries no column type. A stale
hand-list means a newly `shareable` column never enters the live set, the
comparison never differs, and the safety net added to catch exactly that change
is silently disabled through its own input. **A rule that consumes a computed
set is only as strong as the derivation of that set**, so the derivation belongs
in the rule.

**Round 40: when a rule is re-scoped, re-scope every step of the operation, not
the one the finding named.** Round 39 correctly moved the rebuild-owed flag from
"the one-time pass" to "any pass that rewrites a row" — and left the *clearing*
of that flag bundled into step 3, the completion marker, which retry never
writes. So retry would set the flag, rebuild, and leave it set for the next open
to honour with a second whole-library recomputation. The set moved and the clear
did not. An operation described as a sequence of steps has a scope per step, and
a finding that names one step will get one step fixed unless the others are
re-read against the new scope.

**Mechanising two of three criteria can be worse than mechanising none.** The
scope of the normalisation pass is *`shareable` string columns that are not
record identity*, and the derivation rule automated `shareable` and `string`
while leaving *not identity* in prose. That is not a partial improvement, it is
an inversion: `_key` — the opaque surrogate identifier — is classified
`shareable`, so a literal string ∩ `shareable` set contains every primary key in
the schema, and `settings.key` is both `shareable` and its record's identity. An
implementer following the mechanised rule would normalise identity columns,
renaming records rather than repairing them. **When automating a predicate, list
its conjuncts and check each one made the trip**, because the automated part
reads as authoritative and the leftover prose reads as commentary.

**A ratchet that resembles an existing one is not thereby the right ratchet.**
The rule pointed at the classification coverage test as the family to imitate.
That test compares `table.column` names for presence and staleness; it inspects
neither column type nor primary-key membership, so it would pass unchanged if
the derivation leaked every id column into the scan. Naming a family is a
convenient shorthand that quietly transfers credibility. **Say what the test
must assert, not which test it should look like.**

**A repair's cost can be dominated by machinery it does not control.** The only
rebuild routine in the codebase is a whole-library clear-and-repopulate of the
dance indexes, and two of the three tables this pass exists to repair — tags and
custom-field keys — feed neither index. The likeliest repair therefore pays the
largest cost for indexes whose content did not change. The design now permits
skipping the rebuild under proof rather than requiring the skip, because the two
errors are not symmetric: a redundant rebuild is slow, while a missing one is
the permanent silent staleness three rounds have gone into closing.

**An optimisation must remove the bookkeeping along with the work.** Round 40's
skip permission removed the rebuild and left the durable *rebuild owed* flag
being set on any rewrite, with the clear bound to a rebuild that no longer
happened. Taking the permission was therefore strictly worse than declining it:
the flag survived, so the next app open performed the whole-library rebuild
anyway — the same work, deferred to startup, with the targeting lost. The
reference implementation does not have this problem because its flag is written
under the same condition that triggers the rebuild; the permission split the two
apart without re-joining them. Where a mechanism has a set and a clear, they are
one condition wearing two hats, and narrowing one alone does not partly achieve
the optimisation — it inverts it.

**"Derive it rather than assert it" is an instruction only if the thing is
derivable.** The same paragraph required an implementation to derive the mapping
from source columns to search-index columns rather than hard-code it, by analogy
with the rules just above it, which derive column types and record identity by
reflection over the schema. But nothing in the schema records that the index's
`authors` column comes from `choreographers.name`: the index is declared as a
raw `fts5(...)` string carrying names and no provenance, and its rows are a
positional list assembled by hand across joins. Reflection recovers the column
*names*, which is exactly the half a skip does not depend on. An implementer
facing that rule can only hard-code a map and call it derived, or leave the
permission unused.

The repair is to say which kind of fact each one is. Where a fact is
schema-shaped — a column's type, a table's primary key — reflect it. Where it
lives in imperative code, declare it once and check it by **observing the
behaviour**: seed a distinct marker in every in-scope column, run the rebuild,
and see which markers land in indexed columns. Observation also catches the
drift a schema-watching rule structurally cannot, which is the likeliest drift
here — the index's `sources` value reaches two columns only because a loop
appends both, and a third would be an ordinary code edit touching no schema.
Watching the wrong artifact is worse than watching none, because the check
reports success.

**A rule can be right while the sentence justifying it is false, and the false
sentence is what gets audited.** Two of round 42's findings were this. Refusing
plaintext at the listener was said to turn a plaintext send into a failed
connection — but the sync ID is on the wire before the listener can respond
at all, so nothing recalls the first one; what refusal actually buys is that
there is no *second*. And `Strict-Transport-Security` was grouped with rules
"chosen because some common proxy violates the default", as though it protected
the callers the paragraph had just enumerated. HSTS is a browser mechanism,
this app has no web target, and `curl` ignores it without an explicit flag — so
it reaches none of them. Both rules survived the correction; both
justifications had to go. A false rationale is worse than a missing one,
because it is the thing a later reader checks the rule against, and it will
retire the rule when it fails.

**Naming two wrong implementations and testing one leaves the other
recommended.** The loopback exemption ruled out both a substring test and a
loopback-*range* test, and only the substring case got a conformance vector.
The two are not variants of one mistake: a range test rejects
`localhost.example.com` correctly, and admits `[::1]` and `127.0.0.2` — so it
passes the test that exists and fails the property. Enumerating hazards in
prose creates an obligation per hazard, not one for the set.

**An absence is not a behaviour, and cannot be owned by the unit that builds
the behaviour.** "The client verifies certificates" is testable and finishes.
"No affordance to skip verification exists anywhere in the client, ever" is
maintained against every future PR — the same distinction that created the
standing-invariant unit for the soft-delete join rule. A behavioural test is
satisfied by a debug flag that defaults to off, which is the exact shape the
rule was written to prevent, so the rule needed a source scan and a permanent
owner rather than a build-time assertion.

**Tightening one path can invalidate a promise resting on it that lives
elsewhere.** Forbidding a user-supplied trust anchor removed the last route by
which a self-hoster could use a certificate the client would accept — while two
documents went on saying the loopback waiver means a self-hoster "needs no
certificate". That was never true for sync, which is at least two devices and
therefore never `localhost` from the second, and the rationale document one
directory over had the accurate version all along ("which self-hosters need
*for testing*"). When a fix narrows what is possible, the claims to re-check
are not the ones near the edit; they are the ones that promised the thing just
removed.

**Where a justification rests on someone else's behaviour, the source is the
check — and official documentation is not the source.** Round 42 asserted that
`dart:io` trusts a compiled-in Mozilla root list on Windows and Linux rather
than the OS store, which would mean a private CA fails even when the operating
system trusts it. That is what Dart's published API documentation for
`SecurityContext.defaultContext` says, and it has been wrong since Dart 2.14.
The SDK source says the opposite: Windows enumerates the `CURRENT_USER` and
`LOCAL_MACHINE` stores and installs an *empty* store if that fails, with no
compiled-in fallback at all; Linux probes the standard bundle locations and
reaches the compiled-in list only if none exist. The claim was not careless —
it was the documented behaviour, arrived at by ordinary diligence — and it was
still false. Reading the documentation tells you what a maintainer once
intended; reading the source tells you what will happen.

**Getting the mechanism backwards inverted the conclusion that rested on it.**
The clause existed to show that even OS-level trust fails, which is what forced
the DNS-01 recommendation. Because the opposite is true, a self-hoster on two
desktops can install a private root into the OS store and the shipping client
accepts it — and the in-app trust-anchor ban cannot reach that, because it
governs trust the *app* extends and this is trust the *operating system*
extends. The recommendation survived, but for a different reason than the one
given: Android reads only the system cacerts directory, so any sync set
containing a phone still needs a publicly-trusted name. A conclusion that
survives its false premise is the dangerous kind, because nothing fails when
the premise is corrected — and the next reader audits the premise.

**Moving ownership in prose does not move it in the mechanism that decides when
work is done.** The certificate rule was reassigned from the unit that builds
the client to the standing-invariant unit, in that unit's *Serves* and
*Produces* lines. Its *Done when* still named two buckets, neither containing
the new clause, and the ownership matrix still routed that bucket to three
other units. So the unit could be marked complete with both named buckets green
and the scan never written. The matrix exists *precisely* to prevent unowned
clauses — its own preamble cites this same bucket as the historical instance —
which is the point: a mechanism that has caught a defect once does not maintain
itself, and a fix landed in normative text has to be walked into every gate
that decides whether the work happened.

The review-methodology entries that stood here have moved to
[design-review.md](../dev/design-review.md), under **Findings from the Device
Sync design review**. The two that follow are kept because they carry design
rationale rather than review method.

**The requirement was right for a reason better than the one given, and finding
that out made it stronger.** Both stated justifications for refusing rather
than redirecting were false, and the rule survived unchanged, because the real
argument never depended on them: whether a redirect is harmless depends on the
redirected client's header policy, which the operator cannot see, and a client
that retains gets a *working* plaintext-then-TLS sync in which nothing ever
surfaces the misconfiguration. Refusal produces the same visible failure for
every client. A justification that rests on how one named client behaves today
expires; one that rests on the operator not having to know expires never. When
a justification is found false, the question is not what to substitute for it
but why the rule felt right anyway.

**Refusing a smaller risk on principle while presenting a larger one neutrally
is not neutrality.** The specification forbids an in-app trust-anchor
affordance, which would compromise this app, and in the next breath described
installing a private root into the operating system's trust store — which lets
its keyholder forge every TLS connection that machine makes — as a real path,
noting approvingly that it needs no administrator rights. The asymmetry was
visible in the same section, where the smaller DNS-01 risk beside it carried an
explicit caveat. The section is also the source for user-facing self-hosting
documentation, so the omission would have propagated to the people least
equipped to supply it themselves.

The remaining review-methodology entries that stood here have moved to
[design-review.md](../dev/design-review.md), under **Findings from the Device
Sync design review**.

**Normalise at the choke point, not in every writer.** The plan originally said
"every import adapter", which is an enumeration — and enumerations are exactly
what the same document argues against for the join ratchet and for I1. Every
dance write in this codebase, local or imported, already funnels through
`DanceRepository._upsert`. Requiring the property at that single point means a
new adapter inherits it instead of restating it. Missing the choke point while
arguing against enumerations elsewhere in the same file is the failure this
design keeps rediscovering: a principle held in one section and not applied in
the next.

**Unpaired surrogates are the string-shaped version of NaN.** Dart strings are
UTF-16, so one can hold a lone surrogate; UTF-8 cannot encode it and therefore
neither can JCS. Implementations diverge on what to do — `U+FFFD`, WTF-8, or
throw — and any two that choose differently give one record two hashes, which
is the identical failure the NaN rule closes. Rejection rather than repair, for
the same reason: substituting `U+FFFD` converges only for as long as every
implementation picks the same substitution, and it alters user data whenever it
is wrong. Rejecting is loud, and loud is recoverable.

**The platform commits the forbidden repair for you, with no flag and no
error.** This is what makes the rule hard to implement correctly rather than
merely hard to remember. Measured against this repository's toolchain:
`utf8.encode('ab\uD800cd')` returns the bytes of `ab\uFFFDcd` and throws
nothing, and `jsonEncode` emits a `"\ud800"` escape without complaint. So the
natural implementation — canonicalise to a string, encode, hash — hashes the
*repaired* bytes and never sees an error.

Trace what that does, because it is worse than a rejected record. The sender
keeps its surrogate and hashes `U+FFFD`; the receiver stores `U+FFFD` and
hashes `U+FFFD`; both re-serialise to the same bytes on every subsequent pass.
The two devices agree on the hash forever while holding different strings, so
the record never presents as `changed` and nothing ever repairs it. The rule
exists to prevent one record having two byte strings, and the naive
implementation produces one hash over two *different* records instead — which
is strictly harder to detect. The check therefore has to run on the string,
before encoding, because encoding is where the evidence is destroyed.

The reviewer who raised this pointed at `utf8.decode(bytes, allowMalformed:
true)` on the receiving side, which is real but opt-in. The encode side is the
dangerous one precisely because there is nothing to opt into.

`sanitizeImportedText` did not catch it either, so a malformed import could put
one in the database where it sat invisibly until sync gave it consequences —
filed as [#1063](https://github.com/ibanner56/CallersCompendium/issues/1063) and
fixed by #1065, which strips and flags a lone surrogate of either half while
leaving valid pairs alone.

**The fix narrows this section without retiring it, and the reason is the same
one §4.1 spends four paragraphs on.** #1065 is a write-path repair, so it does
not reach a row imported before it — the identical population the NFC pass
exists for. And it changes nothing about the platform: `utf8.encode` still
substitutes silently, so a canonicaliser that checks after encoding is still
wrong no matter how clean its inputs were. Deleting this section on the strength
of "the sanitiser handles it now" would have removed a rule about the encoder
because a different component was fixed.

**This was entirely new code.** The archive codec emits keys in *insertion* order,
not lexicographic, and there was no SHA-256 anywhere in `packages/`. "Reuse the
archive codec" applies to the record *body*; the canonicalisation and hashing
layer (`packages/compendium_core/lib/src/sync/canonical_json.dart`) is built for
sync.

Three concrete divergences the golden tests must pin, each of which silently
degrades delta sync to full sync by giving two devices different hashes for the
same record:

- **Numbers.** `encodeCustomFieldValue` forces `.toDouble()`, so an integer `8`
  reaches the wire as `8.0`. An RFC 8785 canonicaliser rewrites that back to `8`
  — which is now the rule rather than one candidate.
- **Absent versus null.** The codec *omits* `deletedAt` when null; the blob
  envelope above shows `"deletedAt": null` present. Same record, two hashes.
  Policy: the envelope's fields are always present, `null` where empty; the
  body follows the sender rule in "Applying a record" — explicit `null` for
  empty `shareable` fields, omission only for `deviceLocal`.
- **Key order.** Lexicographic, applied recursively, regardless of what the
  codec produced — and "lexicographic" now means JCS's UTF-16 code unit order,
  which for our ASCII camelCase keys is the same order it always was, and for a
  future non-ASCII key is a rule rather than an assumption.

A change to canonicalisation is a wire-format break and needs a `v` bump.

### Manifest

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
      "walkthrough_font_scale": "a1c2f3d4..."
    }
  }
}
```

`records` includes tombstones. A record absent from a manifest was never known
to that device — it is **not** a deletion. See "Absence never deletes".

## HTTP contract

Base path `/v1`. TLS required; the client refuses a non-`https` endpoint except
`http://localhost` and `http://127.0.0.1`, which self-hosters need for testing.

### Carrying the sync ID

The sync ID travels in the standard HTTP `Authorization` request header using
the `Bearer` scheme, carrying the sync ID — **never in a URL**.

> Written as prose rather than as a literal header line on purpose: credential
> scanners in review tooling and terminals redact anything shaped like an auth
> header, which made an earlier draft of this section display as `******` and
> drew a review comment asking what the scheme was. The scheme is `Bearer`.

Anything in a URL is copied into server logs, proxy logs, browser history and
`Referer` headers (CWE-598), and the sync ID names where a user keeps their
library. Paths are therefore scoped implicitly by the sync ID in the header and
never contain it.

The server does not "look up an account". The sync ID *is* the namespace: it is
derived into a storage key with **`HMAC-SHA256(pepper, syncID)`**, so the
plaintext ID is never written to disk.

**Why HMAC rather than a bare hash.** The sync ID is deliberately low-entropy —
memorable by design, and a user-chosen one may sit at or below the ~2⁴⁰ the
strength score merely warns about. Exhausting 2⁴⁰
SHA-256 candidates is minutes on a commodity GPU, so a bare hash would let anyone
with a stolen database recover the sync IDs themselves, and with them every
store. The pepper lives in server
configuration, never in the database, so the database alone is useless — but
only if the pepper is itself unguessable, which is why the specification
requires it to be generated per deployment and forbids a shipped default. A
constant baked into a server anyone can self-host is not a secret, and a
database stolen from such a deployment is exactly as useful as one keyed by a
bare hash.

This is **server-side only**. The client sends the sync ID over TLS and computes
no MAC; it neither needs nor should hold the pepper, since the entire value of
the scheme is that the key lives somewhere a stolen database does not. The
scheme therefore adds no cryptography to the client. (Separately, the client
keeps a PBKDF2 verifier of each sync ID it has used.)

### Endpoints

| Method | Path | Purpose |
| --- | --- | --- |
| `GET` | `/v1/store` | Store metadata: epoch, device list, quota usage. `404` if none exists; creates nothing. |
| `POST` | `/v1/store` | Creates the store and mints its epoch. `409` if one already exists. |
| `DELETE` | `/v1/store` | Wipe store (destructive). Not what detach does. |
| `GET` | `/v1/manifests/{deviceId}` | Fetch one device's manifest. `ETag` / `If-None-Match`. |
| `PUT` | `/v1/manifests/{deviceId}` | Publish this device's manifest. |
| `GET` | `/v1/blobs/{hash}` | Fetch one blob. Immutable; long `Cache-Control`. |
| `PUT` | `/v1/blobs/{hash}` | Upload one blob. Idempotent. |
| `POST` | `/v1/blobs/missing` | Given a list of hashes, return the subset the store lacks. |
| `POST` | `/v1/blobs/batch` | Given up to 200 hashes, return their blobs in one streamed response. |
| `PUT` | `/v1/blobs/batch` | Upload up to 50 blobs in one request; each is answered as its own `PUT` would be. |
| `DELETE` | `/v1/manifests/{deviceId}` | Remove a device's manifest — for a lost or reinstalled device. Without it a dead device holds one of 32 slots forever and its unique blobs never GC, with a whole-store wipe the only remedy. |

`POST /v1/blobs/missing` was the first non-REST-shaped call and it earns its
place: without it, a device with 11,500 records issues 11,500 `HEAD` requests to
find out what to upload.

`POST /v1/blobs/batch` earns its place the same way, on the download side. With
one `GET` per record, every request costs a token from the per-IP bucket (60 a
minute, burst 120, when the route was added; spec §5.4 has the current rate), so
a device's first connection to a 1,000-record
library met the limit, stopped, and resumed a minute later — about 17 passes
and 16 minutes, and for 5,000 records about 85. The records are small (a median
dance is 1.7 KB of canonical JSON) and the request around them is not: measured
in-process on the reference server, a single-blob `GET` spent 0.45–0.65 ms of
handler time, nearly all of it paid once per request whatever it carries —
request and response handling, resolving the sync ID to its key, the store lookup and its
`last_seen` write (0.1–0.2 ms on its own) — against 35–55 µs for each further
blob in a batch, or 50–75 µs with gzip. Two hundred hashes a request makes that first download
five requests. The wire format, the caps and the fallback for a server without
the route are in spec §5.2 and §5.4, with the case for a frame stream over JSON
or multipart beside the rule. A batch of *n* hashes costs 1 + ⌈*n*/20⌉
request tokens (spec §5.4, with the comparison that chose it): at that rate one
token would have let a single address pull 12,000 records a minute and doubled the bytes a
token buys, and exempting batches from the per-IP limit would have left nothing
bounding one address.

`PUT /v1/blobs/batch` is the same change on the upload side, where one `PUT`
per record had the same effect on a device publishing a large library of its
own. It reuses the read's frames, and answers each blob with the status its
own `PUT` would get, so a client handles a refusal inside a batch exactly as it
handled one before. An upload costs the server far more than a read — a single
`PUT` measured 4–13 ms of handler time, most of it a quota check that scans the
store's blob rows and a commit — and a batch shares one of each, but the
reference server answers every request on one thread and stores a batch in one
transaction, so a batch of 200 held every other user up for about a quarter of
a second. Uploads therefore go 50 at a time (spec §5.4), and a batch of *n*
costs 1 + ⌈*n*/10⌉ request tokens rather than the read's 1 + ⌈*n*/20⌉: per
blob, storing costs far more than reading does (1.2–2.9 ms against 35–75 µs in
a batch), and at 10 a token one
address can spend no more of the server's one thread than single `PUT`s let it
in the worst case. A 5,000-record first publish measured about 2.5 minutes,
where one `PUT` a record took about 26.

**The endpoints that are not content-addressed carry a schema, and the first
two did not always.** The blob and the manifest are specified to the byte because
they are *hashed* — canonicalisation is a correctness requirement there, so the
document had no choice. `GET /v1/store` and `POST /v1/blobs/missing` are
ordinary JSON, nothing forced their shape, and for several rounds they were
described only in prose: "epoch, device list, quota usage". Two servers
emitting `devices` and `deviceIds` would both have satisfied that sentence and
only one would work with any given client. `POST /v1/blobs/batch` came later and
was specified to the byte from the start (spec §5.2).

The pattern is worth naming because it is not laziness and will recur: rigour
had accumulated wherever some other mechanism *demanded* it, and the places
nothing demanded it were invisible precisely because the surrounding document
looked so precise. `GET /v1/store` is also the endpoint that has already caused
a shipped defect of exactly this kind — alias pruning was once bounded on a
per-device watermark "that `GET /v1/store` already returns", which it does not
and cannot — and it was still, rounds later, the endpoint with no schema. The
fourth invariant says to check that the data a rule names is reachable on the
path where the rule runs; a reader can only do that where the path's shape is
written down.

Both request and response are objects rather than bare arrays, so either can
gain a field later without a version bump. A top-level array is the classic
shape that cannot be extended.

**`Content-Type` and `ETag` are pinned rather than left to convention**, and
this is the same gap as the schema one, one layer down: the payloads were
specified exactly, and the headers carrying them were never mentioned at all —
`Content-Type` appeared nowhere in the normative spec, and `ETag` appeared twice
without a definition, in a protocol that depends on `If-None-Match` for its
delta behaviour. Two implementations agreeing perfectly on bytes can still fail
to talk.

`ETag` on a manifest `GET` is the manifest's own content hash, as an RFC 7232
strong validator. Strong matters: a weak validator is defined as "equivalent for
practical purposes", which is exactly the judgement the merge algorithm must not
make. The value already exists and is already canonical, so the alternative —
an opaque server-chosen token — would have added a second identity for a thing
that has one, and made `304` mean something the client could not verify.

For `Content-Type`, servers must accept a `; charset=utf-8` parameter rather
than string-comparing the header, and must **not** treat a missing
`Content-Type` as an error, since the body's interpretation is fixed by the path
in every case. Rejecting an unsupported one with `415` is permitted but not
required. This is deliberately the most permissive rule in the contract: no
correctness property rests on the header, so every additional strictness here
buys nothing and creates one more way for a conforming client to be turned away.

### Status codes

| Code | Meaning |
| --- | --- |
| `200` | OK. |
| `201` | Blob or manifest created. |
| `204` | Deleted. |
| `304` | Manifest unchanged (`If-None-Match` matched). |
| `400` | Malformed request. |
| `401` | Missing or malformed `Authorization`. |
| `403` | Sync ID fails the structural rule — four hyphen-separated words (see Security) — or, since 2026-12-24, the operator has suspended it (sync-spec §7.6). |
| `404` | No such blob, manifest or device. |
| `409` | **Epoch mismatch** on a manifest `PUT`, *or* `POST /v1/store` against an ID that already has one. The first is always a fresh-attach trigger; the second is one only on the replacement path (§6.3 step 1), where the store can only be this device's own sync ID recreated — from pairing it is reported, never joined. |
| `413` | Payload exceeds a cap. |
| `415` | Unsupported `Content-Type` (optional; see below). |
| `422` | **Payload rejected by the allow-list** — a key not classified `shareable` for that kind was present — or, since 2026-12-23, not a whole, correctly typed record (sync-spec §7.2). |
| `429` | Rate limited — or, since 2026-11-11, a client holding its share of large-body requests in flight (sync-spec §5.4). `Retry-After` set. |
| `503` | Since 2026-11-11, the server is handling as many large-body requests as it allows at once (sync-spec §5.4). `Retry-After` set; transient. |
| `507` | Store quota exhausted — or, since 2026-11-11, the server's free-space floor (sync-spec §5.4). |

There is deliberately **no distinct "expired" status.** An earlier draft had a
`410` for it. The decisive objection is unchanged: for the server to tell
"expired" from "never existed" it would have to **remember reaped sync IDs**,
which is the exact persistent-metadata-past-expiry problem used to rule out
monotonic epochs. The same objection applies to both, and it was missed here
first time. (Since 2026-12-24 the server does keep the key of an ID the operator
**suspends**, until the suspension is lifted; sync-spec §7.6. That is a deliberate
act on one reported ID, not a record of every expired one.)

The *second* reason given here has since expired, and is worth recording because
it shows how an argument can survive losing a leg. It said a client would never
observe a `410` anyway, since `GET /v1/store` created the store when absent.
After the §5.2 split that is false — a missing store now answers `404`, and the
client does observe it. The observation remains deliberately
undifferentiated: `404` means only "nothing is here". What changed is the client
response. Durable prior success lets the client distinguish first-time pairing
from disappearance, but not inactivity expiry from operator removal, so it
explains both possibilities and requests confirmation before replacement.
That buys informed consent without costing the server the persistent record the
first objection rules out.

So: the other endpoints return `404` when either the store or the requested
resource is absent, and the client recovers by calling `GET /v1/store` to
distinguish those cases. If that GET also returns `404`, the pairing path
reports the missing store; a steady-state client pauses, explains that the
previously used collection may have expired or been removed, and creates a
fresh epoch only after confirmation.

`422` means the client and server allow-lists disagree. In practice the app is
newer than the server; the case it exists for is a client bug that
would otherwise put a venue address on our infrastructure. Either way it is a
**loud** failure: surfaced to the user, logged, never silently retried.

## Client algorithm

### Off by default

**Device Sync is disabled on every installation until the user turns it on.** No sync
setting is populated, no endpoint is contacted, no device ID is minted. An app
that has never been configured for Device Sync makes no sync-related network call of any
kind, which keeps "the app works fully offline and phones home to nobody" true by
construction for every user who does not opt in — not merely true by policy.

Device Sync gets its **own top-level blade in Settings**, not a row buried under
General. It is the one feature that sends a user's collection off the device, so
it is surfaced at the same level as the decision it represents, showing the
endpoint URL, the sync ID, the last-sync status and a way to the other devices in
one place.

Turning it off again stops all network activity but does **not** detach: the
sync ID, endpoint and attachment are kept, so re-enabling resumes syncing the
same store. Detaching is the separate *Disconnect this device* action, which
forgets the sync ID entirely, so the next pairing is a fresh attach.

*Amended 2026-10-02: this paragraph said turning sync off detaches. It never
has: `SyncController.setEnabled` leaves the attachment in place, and only
`SyncController.detach` and `wipeStore` clear it.*

### Attach

1. User chooses **create a new store** or **connect to an existing one**, then
   enters or accepts a sync ID and confirms the endpoint. The choice is
   explicit: after the §5.2 split the client issues one call or the other and
   MUST NOT infer which from a `404`.
2. Create → `POST /v1/store`; `409` means the ID is already in use and is
   reported, never silently joined. Connect → `GET /v1/store`; `404` means no
   store has that ID — almost always a typo — and is reported, never silently
   created. This is not the steady-state replacement flow: a device with durable
   prior success can explain disappearance and offer replacement, but it still
   cannot create without confirmation.
3. **Fresh attach**, always, on first attach for this ID, on re-attach after
   detach, and on `409`. Detaching **forgets the sync ID entirely**: no
   recoverable list of previously-attached IDs is kept. A salted, slow local
   verifier set remains only to distinguish prior use of an ID from a first
   attach when the collection has disappeared; it cannot reconstruct the
   ID and is not backed up or transmitted.
4. Upload every local record; download every remote record. **Inbound rejection
   applies here as in steady state** — a blob whose `existenceAt` or `updatedAt`
   is out of window is refused and reported, rather than admitted because this is
   an attach. The case is worth naming: a restore-triggered fresh attach drops
   the whole baseline, and the power loss that prompted a restore is also a
   common cause of a wrong clock, so the two arrive together more often than
   independently.
5. **Union**, then dedupe (below). No deletion occurs during a fresh attach —
   there is no baseline to justify one. Where two peers advertise the **same id
   with different content**, there is likewise no baseline to compare against, so
   the higher `updatedAt` wins — the same rule as a steady-state conflict, minus
   the baseline that normally distinguishes "changed" from "not caught up".

   Pending tombstones make that conflict routine rather than rare, and they
   resolve through it rather than around it. A device holding a deletion pending
   **advertises the entity as a tombstone**, so an attaching device sees the same
   id carrying a tombstone from the holder and the deleter, and possibly a live
   copy from a third device that has not caught up. Recency decides, and a
   tombstone written after the last live edit therefore wins: the attaching
   device applies the deletion. That is the correct outcome — it is what every
   caught-up device already believes — and it is reached by the ordinary conflict
   rule rather than a special case.

   The stale live copy is not a reason to keep the entity. It is exactly the
   "peer that has not caught up" the recency rule exists to distinguish from a
   peer that edited, and the provenance gate applies here too: a live record
   loses to a tombstone with a greater `existenceAt`. A device whose user
   genuinely un-deleted the entity stamped a later value and wins; one that
   merely never learned of the deletion never advanced it, and does not.

   An earlier draft said the holder "advertises nothing for that record", making
   this the ordinary union case and yielding the live entity. That premise is
   superseded — withholding broke referential closure — and so is the outcome it
   produced.
6. Build the new baseline from the resulting manifest. It and the epoch are
   persisted together once this device's own manifest is published, so an attach
   that fails part-way starts again as a fresh attach. **Quarantine and repair
   run before the union**: a locally quarantined record — which is not uploaded —
   is left out of it, so it cannot win with a value this device already knows is
   impossible, and a repaired record enters it with its repaired stamp.
   *(Corrected 2026-12-22: this step used to persist first, and to repair after
   the union. The maintainer chose the client's order for both; documentation
   audit, questions 7 and 8.)* A **pending-held** record keeps the carve-out it
   has in steady state: its baseline entry records the live hash it holds
   locally, not the tombstone it advertises. That covers rows carried over in
   `pending_deletions` from before the reset, because the baseline is rebuilt
   from scratch here.

### Fresh-attach dedupe

Union matches on record id. Two devices that imported the same dance separately
hold different ids for it, so union alone yields duplicates.

**Silent merge** where both hold:

1. exact normalized-title match (`normalizeTitle`), and
2. the shared `choreographyFingerprint` contract — the fields
   `_choreographyFields` in
   `packages/compendium_core/lib/src/imports/dedupe.dart` lists, among them
   form, formation, progression, phrase structure, figures *including params*,
   calling notes and tunes.

**Tombstones do not participate.** A deleted dance is not a duplicate candidate.
Merging a live copy with a tombstoned one would decide existence by title and
choreography — content questions — and the deletion would vanish whenever the
surviving record happened to be the live one. So a tombstoned dance leaves
dedupe candidacy entirely: it is not matched, not merged, and persists as a
tombstone until its own purge.

A draft of this paragraph also said such a pair is "settled by `existenceAt` and
only then considered for dedupe". That step cannot run. Dedupe pairs records
holding **different UUIDs**, and the only thing that pairs them is the title and
shared choreography match — so excluding tombstones from the match means no
pair ever exists for `existenceAt` to settle. The claim was harmless in effect,
since the safe reading is the implemented one, but it described a mechanism that
does not exist.

It also implied something false about a neighbouring case. Because dances have
**no `UNIQUE` natural key**, one device deleting its content-duplicate does *not*
suppress another device's independently created live copy: the two are different
records under different UUIDs, and existence is a per-record property. That is
the opposite of the `UNIQUE`-key kinds, where collision reconciliation makes two
UUIDs into one record and existence therefore has to be settled between them.

A pair with the same normalized title but different choreography is **deferred for
review**. There is no fuzzy tier: spec §6.10 records its removal (#1355).

**`normalizeTitle` is specified by reference, not paraphrase**, and the reason
is a defect caught in round 30 rather than a stylistic preference. The normative
spec had restated the rule in four steps — NFC, trim, collapse whitespace,
lowercase — which is a fair description of what a title normaliser *usually*
does and is not what this one does. The shipped function also folds diacritics,
replaces punctuation with spaces, and strips a single leading `the`/`a`/`an`.
A second implementation built faithfully from that restatement would agree with
the client on every lowercase ASCII fixture anyone would think to write, and
disagree on `The Nice Combination` — which is *precisely* the case dedupe is for.

Because this comparison merges records **silently**, a disagreement here is not
a missed merge that a user could notice and repeat: it is two devices holding
different opinions about how many dances exist, with no prompt and no queue
entry on either. So the paraphrase is gone. Where a document names real code and
then also describes it, it has published two definitions and only one of them is
under test.

The NFD hazard is worth calling out because it is not obvious even with the
implementation in front of you. The diacritic fold is a lookup table keyed on
*precomposed* characters, so on its own a combining mark misses it entirely and is
then
caught by the punctuation rule, which turns it into a **space**. `résumé` folded
to `resume` in NFC and to `re sume` in NFD. A *trailing* accent was harmless, as
the injected space gets trimmed — so the failure showed up only on interior
accents, which is exactly the distribution that makes a bug get filed as
"sometimes duplicates my French dance titles" and never reproduced. Extending the
fold table would not have fixed it,
since the combining sequence has no single character to key on. #1024 normalises
inside the fold, and #1119 normalises stored values on write.

#### The review queue has durable storage of its own

An earlier draft said these go "to the review queue, through the import
pipeline's plan → review → commit flow." That overstates what exists, in the same
way an earlier draft overstated `_resolveAuthors`, and the claim is worth
correcting precisely because it reads as reuse of proven machinery.

The review *UI* does exist and is not the problem:
`app/lib/src/screens/import_review_screen.dart` shipped as the adapter-agnostic
import review-queue UI. What is missing is **storage**. It is a synchronous
screen driven by a user who has just started an import, and the batch it works
from is `ImportSession`, whose own doc comment says it is "Deliberately NOT a
persisted table … a durable cross-session undo log's shape depends on the
review-queue UX". There was no `review_queue` table when this was written. The
table and the review surface described below have both since shipped.

That is the mismatch, and it is not small. Sync runs non-interactively — on app
start, and debounced after a change — with nobody watching, so there is no
in-progress import to attach a decision to and no session to scope it to. Fresh
attach is the worst case rather than an edge one: pairing two independently built
collections can flag a large number of ambiguous pairs at once, none of which can
block the sync that found them.

Device Sync therefore **specifies the durable queue** rather than assuming it:
a `review_queue` table (`kind`, `record_id`, `counterpart_id`, `reason`,
`candidate_blob`, `candidate_hash`, nullable `local_hash`, `queued_at`), classified `deviceScoped`, a
schema change beyond the sync migration alongside `id_aliases`. Deferring an
item is a write,
not a prompt; the user is shown a count and works through it whenever they
choose.

**It needs a new review surface, and an earlier draft understated that.** Having
correctly established that the review *UI* exists, that draft went on to say the
work was "storage plus a way in, not a new UI". It is not.
`import_review_screen.dart` is built on `ImportRecordPlan`, figure diffs and
`DanceEditorScreen`; its only choreographer references are repository arguments
to `ImportPipeline`. It reviews **dances**, and cannot review a choreographer,
tag or custom-field collision.

What these kinds need is much smaller than the dance screen, because their
collisions are name-level rather than content-level: a generic list — *these two
records look like the same choreographer; keep both, or merge* — with no per-kind
editors. That is genuinely new UI, and it is named as such rather than folded
into "storage".

**A queued item carries the candidate itself, not just a pair of ids.** The
rename case cannot otherwise be represented: incoming X renamed to "Bob" collides
with local Y "Bob", and X *cannot* be written locally because of the `UNIQUE`
constraint — so the version the user is being asked to judge exists nowhere. The
queue would show local "Alice" against local "Bob" and never show the incoming
change at all. Storing the candidate blob and its hash also stops queued rows
rotting when the underlying record is later deleted, reconciled away, aliased or
its blob garbage-collected; an item whose counterpart has since vanished is
invalidated and dropped rather than shown against a missing row.

Two further properties, both of which follow from sync being repeated rather than
one-shot:

- **Queuing is idempotent, under a canonical key.** An item is keyed by the pair
  it concerns, **ordered by the same tie-break the rest of the design uses** —
  lexicographically smaller UUID first. Without a canonical order the same
  collision discovered with the roles swapped inserts a second row, which is
  precisely the duplication the idempotency exists to prevent. With it, an
  unresolved collision updates its existing row on every later pass — refreshing
  the stored candidate and local hashes when they have moved, and touching
  nothing when they have not, so the row stays answerable rather than pinned to
  a version of the pair that no longer exists.
- **A queued pair is not re-resolved behind the user's back.** While an item is
  pending, neither record is silently merged or dropped by a later pass; the
  deferral holds until it is answered.

**The queue must not denormalise contact fields.** Its `deviceScoped`
classification holds because every column is an id, kind, reason, hash or
timestamp — and the candidate blob carries only what the wire format carries,
which excludes `deviceLocal` fields by construction. A review surface hydrates
display values from the live rows by id. Copying an email or location into the
queue for convenience would break the classification the table was granted.

This is a genuine addition to the programme's scope and is named as one. It is
not new work *caused* by Device Sync, though — the dance dedupe path has depended
on it since the first draft, which no earlier round caught, and the same gap
would have surfaced on the first fresh attach.

Device Sync and import use the shared `choreographyFingerprint` contract rather
than maintaining separate field lists. Two definitions of "the same dance"
would drift, and the drift would be silent.

Deliberately stricter than import: import treats title + author-overlap as
confident even when choreography differs, which is right for re-importing a
source record and wrong here — that case is a dance edited differently on each
device, and merging it silently would discard one side.

On silent merge the surviving record is chosen by the **canonical tie-break** —
the lexicographically smaller UUID, the same rule entity reconciliation uses, so
both devices independently pick the same survivor. The id-collections the
shared choreography contract ignores — tags, custom fields, links, citations — are
**unioned**, since they are additive and neither side is more correct.

**The scalars the shared choreography contract does not compare are resolved by
recency, not taken from the survivor.** `walkthrough`, `rating`, `status`,
`composedOn` and `revisedOn`, among others, fall outside both
the equality test and the union. Taking them from the tie-break survivor would
discard a caller's own walkthrough notes and their rating on an arbitrary UUID
comparison, with no prompt and no recovery. The merge is silent precisely because
the *choreography* matched, which says nothing about these. They follow the same
rule as every other field value: last-writer-wins on `updatedAt`.

**`program_slots.dance_id` must be rewired to the survivor.** It is
`onDelete: KeyAction.setNull` (`ProgramSlots.danceId` in `tables.dart`), so removing the losing
duplicate silently nulls every local program slot pointing at it: a caller's
program loses its link to a dance that still exists under the surviving id, with
no error and no prompt. This is the common case rather than an exotic one —
import the same source on two devices, build programs on both, then pair. The
merge therefore rewires `program_slots.dance_id` exactly as the entity path
rewires its join rows, and bumps the affected programs' `updated_at` per
*Content changes must move the discriminator*.

The user is told the count afterwards ("merged 412 duplicates"), not asked.

### Steady-state sync

1. `GET /v1/store`. **Epoch differs → fresh attach.** Stop. If the store is
   missing for an ID this device previously used successfully, stop without
   creating, explain that it may have expired through inactivity or been
   removed, and wait for confirmation. Confirmation creates once and
   fresh-attaches; declining makes no network call.
2. Compute the local manifest.
3. `GET /v1/manifests/{peer}` for each peer, with `If-None-Match`.
4. Per record, compare local / remote / baseline hashes **and `updatedAt`**:

   | Local vs baseline | Remote vs baseline | Action |
   | --- | --- | --- |
   | same | same | nothing |
   | changed | same | upload |
   | same | changed | download **only if `remote.updatedAt > local.updatedAt`** |
   | changed | changed | **conflict** → higher `updatedAt` wins |
   | absent from baseline, present locally | absent remotely | upload (new here) |
   | absent locally | absent from baseline, present remotely | download (new elsewhere) |
   | absent from baseline, present locally | absent from baseline, present remotely | resolve as `changed`/`changed` |
   | `same` or `changed` | absent remotely | treat as `same` — never a deletion |
   | absent locally | `same` or `changed` | download (purge forfeited the tombstone) |
   | absent locally | absent remotely | nothing; drop the baseline entry |

   **The last row was missing for twenty-nine review rounds**, and its absence
   is the most consequential defect this design has carried: the two rows above
   it were each written one-sided, with a `—` that reads as "not applicable"
   but functions as "anything". A record absent from the baseline and present on
   *both* sides matched both, so the table said "upload" **and** "download" for
   a single case. Two engineers implementing it faithfully would pick different
   halves and their devices would disagree forever — in the one table whose
   entire purpose is convergence, and with nothing in either implementation
   looking wrong.

   What makes it worse than a typo is that the case is ordinary. Settings
   records are keyed by the settings key itself rather than a UUID, so two
   devices that each set `theme_mode` create the same id independently, and
   so does any other `shareable` key. Records
   with UUID ids get there too, since archive import preserves ids.

   The fix invents nothing. `changed`/`changed` already means "both sides moved
   away from a common reference", which is exactly this — the reference is just
   absence rather than a hash. And the correct rule was already written down in
   the fresh-attach union above, which specifies precisely this collision; it
   had simply never been lifted into steady state. That is the recurring shape:
   not an unanswered question, but an answer living in only one of the two
   places that need it.

   **A quarantined record is excluded from this table entirely**, in steady state
   exactly as in a fresh attach's union: its local row is retained, nothing is
   uploaded, and repair is its only route back. Leaving it in would be worse than
   inert — `local.updatedAt` has no source but the live local row, which for a
   quarantined record is the poisoned value, so no honest peer could ever exceed
   it and the record would sit permanently frozen while appearing to participate.
   The exclusion was first written for the union, where the wrong outcome was
   easiest to see; it governs both, and the merge table is where an implementer
   looks.

   **Existence disagreements are decided before this table is consulted, and by
   `existenceAt` alone.** If one side is a tombstone and the other is live, the
   greater `existenceAt` wins outright; `updatedAt` does not participate, on any
   row. The table above then governs only the ordinary case where both sides
   agree the record exists.

   It has to cover `same`/`changed` and not just the `changed`/`changed`
   collision, because the *bystander* is the mainline for any tombstone that
   travels more than one hop. A deletes X while it is unreferenced, so the
   deletion applies at once; C downloads the tombstone and it becomes C's
   baseline. D never learned of the deletion, still holds X live, and later
   reconciles an unrelated duplicate that rewrites a reference into X — which,
   per *Content changes must move the discriminator*, **must** bump X's
   `updatedAt` past the tombstone. C then sees local `same`, remote `changed`,
   and on plain recency downloads a live X: a resurrection with nobody having
   revived anything, which neither A nor D is in a position to prevent.

   The ordering matters, and getting it wrong is subtle. An earlier draft added
   the existence check to the `same`/`changed` row as a **second condition ANDed
   with recency** — which leaves the hole open, because the recency term can
   block the download before the existence term is ever reached:

   1. D, with a correct clock, deletes X at real time `T`. Its `updatedAt` and
      `deletedAt` are both `T`. Bystander C applies the tombstone; it becomes C's
      baseline.
   2. R's clock is thirty seconds slow. Its user watches the deletion arrive and
      taps Restore ten seconds later. `restore()` stamps `updatedAt = T − 20s`
      from that bare clock. Causal stamping sets `existenceAt` above the
      deletion's, so the existence test passes.
   3. C hits `same`/`changed` and asks first whether
      `remote.updatedAt (T − 20s) > local.updatedAt (T)`. It is not. **The
      download is blocked before the existence test is consulted**, and a
      deliberate un-delete is silently reverted.

   Hardening one term of a conjunction hardens nothing. Deciding existence first,
   on its own field, removes the conjunction rather than strengthening half of
   it — and it is why `existenceAt` is separate from `updatedAt` in the first
   place: a record's content recency and its existence are different questions,
   and answering the second with the first is what created the hole.

   **`updatedAt` is load-bearing, not a tiebreak.** An earlier draft compared
   hashes alone and downloaded whenever the remote differed from the baseline.
   That is wrong in a way that silently destroys work: a peer which has *not
   caught up* is indistinguishable from a peer which *edited*, so a stale
   manifest deterministically rolls a newer local record backwards. Requiring
   `remote.updatedAt > local.updatedAt` distinguishes them.

   With **N peers**, evaluate against all of them and take the newest
   `updatedAt`; the baseline is per-device and one baseline against several peers
   is otherwise undefined.

   This rule is only universally applicable because of the record model: all
   syncable kinds carry `updatedAt` — the five that lacked it, plus
   `settings`, gained it in the sync migration, and the
   tables added since were created with it. A kind without a modification timestamp
   cannot participate in this rule at all, which is why the migration is a prerequisite
   rather than a convenience.

#### Content changes must move the discriminator

Because the download gate is `remote.updatedAt > local.updatedAt`, the whole
merge rests on one invariant:

> **Any operation that changes a record's serialised content must also advance
> its `updatedAt`.**

An operation that violates it produces a record whose hash differs from its
peers' while the discriminator says nothing changed — so peers discard the new
content, the divergence is permanent, and no later pass can repair it because
there is nothing left to compare.

This is stated normatively because the design has already broken it twice, by two
unrelated mechanisms: once through an inline-entity model where renaming a nested
entity moved the parent's hash but not its timestamp, and once through
reconciliation rewriting join rows that a dance's `authorIds` are derived from.
Neither was obvious from the mechanism itself. **Any new write path must be
checked against this invariant before it ships**, and the derived-content case is
the one to check hardest: a record's serialised form includes fields hydrated
from other tables, so a write that never touches the record's own row can still
change what it publishes.

It has since been broken a third time, by **quarantine repair**, and the check
above is what should have caught it: `existenceAt` is a top-level field of the
blob, the hash covers the whole blob, so rebuilding it changes the record's
serialised content. The draft that introduced repair did not advance `updatedAt`,
so a repaired record would have differed from its peers by hash while the
discriminator said nothing had changed — peers discarding the repair, and the
divergence outliving the fix.

The compounding case is worse and is the reason repair now rebuilds `updatedAt`
too. A broken clock poisons **both** values, because `softDelete` writes one
timestamp into `deletedAt` and `updatedAt` together. Whole-blob rejection had
kept that poison contained to one device; a repair that cleaned only
`existenceAt` would have let the blob win an existence disagreement and then be
applied wholesale — poisoned `updatedAt` included, since `updatedAt` takes no
part in that decision — spreading it fleet-wide and making every honestly-stamped
later edit lose every content conflict until wall-clock time caught up. The loud,
contained failure would have become a silent, general one.

#### No write may stamp a timestamp and change nothing else

> **Every write that advances `updatedAt` must also change the record's `body`
> or its existence state.**

The converse of the invariant above, and load-bearing for the *repair*
classifier rather than the merge. Repair decides whether this device edited by
comparing body hashes; a write that moved a timestamp while leaving both the body
and the existence state untouched would be invisible to that comparison, and the
record would be classified as unedited and have its timestamp adopted from a
peer.

Today no such write exists — every `updatedAt`-poisoning path either changes the
body, where the comparison is correct, or changes existence, where content is
moot. That is currently a **coincidence of the write paths**, not a guarantee,
and it is written down here so it stops being one: a "touch", a favourite flag, a
sync-envelope field held outside the body hash, or any metadata-only re-stamp
would break repair silently and without resembling a sync change at the point it
was added. Any new write is checked against this the way new write paths are
checked against the discriminator rule above.

5. `POST /v1/blobs/batch` for each needed hash, up to 200 at a time
   (`GET /v1/blobs/{hash}` against a server without the route). **Verify the
   hash before applying.**
6. Apply in one transaction, **read-modify-write** (below). Inside it,
   reindex the dances the batch can have changed (sync-spec §6.7, *Derived
   indexes*).
7. Recompute the local manifest from the post-apply state. Before any
   publication network request, record every address named by that final
   manifest in `published_records`; then `POST /v1/blobs/missing` and `PUT`
   only what is missing from the final manifest, 50 at a time with
   `PUT /v1/blobs/batch` (one `PUT /v1/blobs/{hash}` per blob against a server
   without the route). Attach-only blobs are not
   marked because attach writes no manifest and those blobs remain unreachable
   until this continuation pass. Hashes the last published manifest already
   names are not asked about again for 12 hours (spec §6.3 step 7).
8. `PUT /v1/manifests/{self}`. The pre-blob marker is retained before this
   request, so a failure between the marker and the request over-marks rather
   than allowing a later hard delete to erase publication evidence. Skipped,
   with step 7's requests, when the manifest is the one last published and that
   publication is current (spec §6.3 step 8): an unchanged manifest rewritten
   only for its `writtenAt` gets a new `ETag`, and every peer downloads it again.
9. Store the new baseline. A record's entry advances only where a peer's
   manifest was observed to carry **this device's current content hash** — an
   upload not yet reflected by any peer is not agreement, and quarantine repair
   reads this table to decide whether *this* device edited. Keyed to the current
   hash rather than to whatever was last published, so that a quarantined
   record's advertised fallback cannot echo back and read as agreement.

### Backup restore invalidates the baseline

Restore is a **local, direct-to-repository path that bypasses the merge engine
entirely.** Before this design `ArchiveRestorer` wrote every entity through
unconditional
`upsert`/`create`, with no awareness of `updatedAt`, `deletedAt`,
`existenceAt`, the sync baseline or `pending_deletions`. That
was right for what restore is: putting a device back to a known state. It now
stamps what it writes and clears the baseline in the same transaction, for the
reasons below.

Left alone, the two features contradict each other. A user restores a backup
taken before X was deleted and synced away. X returns as a live row whose stamps
are no later than the backup (see *What a restore stamps* below), while the
sync baseline — a separate table — still records X as a
tombstone. The next pass reads local as `changed`, remote as `same`, and the
table says **upload**, unconditionally. Peers correctly refuse it, since the
restored `updatedAt` and `existenceAt` both predate the deletion, so it does not
reverse network-wide. But
the restoring device now shows X alive **permanently, diverged from every peer,
with no error and no path back**.

**So a restore drops the sync baseline**, which forces a fresh attach on the next
pass. The baseline is a claim about what this device last agreed with its peers,
and a wholesale replacement of local state makes that claim false — dropping it
is not a workaround but the accurate response to state it no longer describes.
Fresh attach is already the specified path for "no valid baseline", and it
resolves this case correctly **while any peer still advertises the tombstone**:
X uploads, that tombstone carries the greater `existenceAt`, and the device
converges on the deletion instead of diverging from it for ever.

The app's general sync-writer lifecycle makes the baseline drop a writer-order
boundary for both backup restore and shared archive import: it stops new
coordinator work and awaits the active pass before the writer starts, then
recreates the coordinator after the operation finishes. Without that boundary,
a pass that captured the pre-write snapshot could apply, publish, or advance
the old baseline after the writer and overwrite the restored library. Refusal
and failure paths still recreate the coordinator so a partially closed runtime
is not left unusable. Shared-import Undo uses the same boundary.

**That bound is real and is not a formality.** A published record's tombstone is
kept, with a dance's or program's content blanked (spec §3.2, LIFE-2), so it goes on out-ranking
the backup for as long as some attached device holds it. Once none does, a user
restoring a
pre-deletion backup uploads X as live against nothing, and **X returns on
every device.** This is the tombstone-retention tradeoff already disclosed for a
long-absent peer reattaching — but restore is an ordinary action a user takes
deliberately, which moves the case from exotic to reachable, so the convergence
claim is stated with its precondition rather than flatly.

`id_aliases` and `review_queue` clear with the baseline. **`pending_deletions`
does not** — for the same reason it survives an epoch reset: those rows record
deletions the user performed that are owed but not yet applied, and a restore is
no more evidence against them than a re-seeded store is. `published_records`
does not clear either, and unlike `pending_deletions` it needs no revalidation:
its rows are read only when the record they name is about to be hard-deleted, so
one left pointing at a record the restore removed is simply never consulted.

The analogy is not exact, though, and the difference has to be handled rather
than waved at: an epoch reset never touches local rows, whereas
`RestoreMode.replace` wipes and reloads them. A pending row can therefore end up
pointing at a record the backup predates, or at one whose citations were replaced
wholesale, so the "last citation goes away" event that would discharge it may
never fire. **After a restore, pending rows are revalidated against the restored
data**: one whose record no longer exists is dropped, and one whose record is now
uncited applies immediately rather than waiting for an event that has already
happened.

#### What a restore stamps

The paragraphs above lean on one property: a restored record's stamps are no
later than the backup. Until SYNC-1 that held only for dances and programs,
whose archived form carries its own `updatedAt`. Every other kind's archived
form carries no timestamp, so restore stamped those rows **now**: the reference
kinds (tags, authors, venues, published sources, custom fields, difficulty
levels), every setting it set or removed, and every glossary entry and figure
note it wrote or deleted. The fresh attach then resolved each
`changed`/`changed` pair by the higher stamp, and the restore's always won.
Restoring a month-old backup on one device undid, on every device, the tag and
venue renames and deletions, the glossary edits and the settings changes made
elsewhere in that month, with nothing queued for review and nothing shown.

The maintainer chose to stamp a restore's writes with **the backup's creation
time** instead (spec §6.11, amended 2026-11-11). That gives every kind the
property dances already had: anything changed on any device after the backup
wins at the next sync and comes back, and the backup wins over anything older.
It works for backups already written, because the app has always recorded when
a backup was made (`createdAt`, and the same instant in the core archive's
`exportedAt`), so the backup format did not change.

Four details carry the weight:

- **The existence stamp is not causal.** Everywhere else a transition must stamp
  above the value it supersedes, so a revival outranks the deletion before it.
  A restore is not a transition on this device's timeline; it puts back what
  the backup vouches for at the time it was made. A causal floor would lift a
  restored revival above a peer's later deletion — exactly the defect.
  `applyRestoredExistence` therefore writes the backup's time even when that is
  below the row's previous `existenceAt`. A replace restore clears the library
  kinds first, so for them there is no previous value; it matters for settings,
  glossary entries and figure notes, whose rows a restore overwrites in place.
- **A future-dated backup is clamped to now.** A fast clock or a hand-edited
  file could otherwise outrank every edit made after the restore, and a stamp
  more than a day ahead is refused by peers outright (§6.9).
- **A backup with no readable creation time stamps at the epoch**, so every
  peer's copy wins — the safe direction when nothing says how old it is.
- **The settings retry drops the baseline again.** When the settings step
  fails after the core commits, the app offers a retry that can come long
  after a sync pass has run. That pass's baseline already holds the peers'
  newer values, so backup-dated writes over it read as local changes, peers
  refuse them, and the device would stay diverged with nothing reported. The
  retry therefore drops the baseline and runs under the same sync-writer
  lifecycle as the restore.

The cost is the one the restore dialog now states when the device is paired:
with sync on, a restore cannot take back a change that another device holds,
including a change made on this device and already synced. It returns this
device to the backup, then sync returns everything newer.

A user who genuinely wants the restored version to win can delete and re-enter
the record, or restore it from Recently deleted once the deletion applies — both
of which stamp `existenceAt` and carry the intent explicitly. That is the same
sticky-deletion trade made everywhere else here, applied consistently rather than
re-litigated at the restore boundary.

### Absence never deletes

A record present in the baseline and absent from a peer's manifest means that
peer never had it, or has not synced since. It is **never** a deletion.

Deletions travel only as tombstones — a blob with `deletedAt` set. The schema
already carries `deletedAt` and the Recently deleted screen already surfaces it,
so this reuses the existing soft-delete rather than inventing a parallel one.

The invariant, stated so it can be tested: **a device honours a deletion only
when it can trace it to a tombstone within the same epoch.**

### Applying a record must not erase what it omits

**This is the symmetric twin of the serialiser hazard, and it is the more
dangerous of the two.** The serialiser leaking a device-local field exposes data;
the deserialiser *dropping* one destroys it, on the device that owns it, silently.

A blob correctly omits `deviceLocal` fields. The repositories' `upsert` methods
write **every** column — `VenueRepository.upsert` uses `insertOnConflictUpdate`
with `address1`, `city`, the contact blocks and the rest — and the archive
decoder maps an absent key to `null`. Composed naively, a remote edit to a
venue's *website* nulls its address and both contact blocks locally.

So sync does **not** use the repository `upsert` path. Apply is
**read-modify-write, inside the apply transaction**:

1. read the local record;
2. overlay only the fields the blob actually carries;
3. write the merged result.

Both halves of that matter:

**Inside the transaction.** SQLite serialises writers, so a user edit landing
mid-apply blocks rather than interleaving. Outside a transaction the read and the
write straddle a window in which the user can edit, and the write silently
reverts them.

**The concurrent-edit guard reads only the records the batch touches.** The
coordinator merges against a snapshot taken before the apply, so a user edit
can still land in between. The apply transaction therefore first re-reads each
record it is about to overwrite and compares its wire hash with the one the
merge saw; a record that changed is skipped and reported as a
`concurrentLocalChange`, and the rest of the batch applies. drift opens the
transaction with `BEGIN IMMEDIATE`, so it holds the write lock from its first
statement and every app write waits for everything inside it. That re-read
(`SyncApplyConcurrencyStorage.currentCandidates`) is therefore per record and
MUST NOT become a whole-library snapshot: it once was, and on a large library it
held every app write for seconds, long enough on the largest to approach the
30-second busy timeout after which the user's edit fails outright (#1909). The
transaction still does whole-table work of its own — reconciliation reads the
natural-key, alias and baseline tables, and the derived-index step reads the
four tables a dance's index rows draw on besides the dance and, for a batch
with a glossary entry, scans the dances' figures once — so an app write can
still wait on a large library; narrowing those is separate work. The derived
step itself reindexes only the dances the batch affected, and a batch of none
of their inputs writes no index row (#1920; sync-spec §6.7, *Derived
indexes*).

**The snapshot scans outside the write lock.** `snapshot()` reads the whole
library, and hashes all of it the first time in a pass, and the coordinator
takes several per pass, idle ones included.
It therefore runs in three phases (#1915). A short write transaction revalidates
pending deletions. The scan runs in `CompendiumRepositories.readTransaction`, a
deferred SQLite transaction opened through a `SAVEPOINT` under `PRAGMA
query_only`. drift has no read-only transaction of its own. Under WAL the scan
reads one consistent view and takes no lock an app write waits for, so the write
commits mid-scan and is not seen by it. Only when the scan found kept fields
(§6.7) with no record left to carry them does a second short write transaction
delete them. It first re-checks each one against the library as it stands then:
still kept, not pending, not a record the snapshot would publish
(`currentCandidates`), not an unreadable dance it withholds. So an edit that
lands between the scan and the sweep (a private custom field made shareable
again, say) keeps what it needs. Called inside an open transaction, all three
phases run in that transaction, scan included, and hold the write lock for its
length. Two callers do that: conflict resolution (`resolveConflicts`,
`reconsiderConflicts`), and the publication build below, in the rare pass that
has to redo it.

**The publication build scans outside the write lock too.** Every pass, idle
ones included, builds what it will publish from a fresh snapshot and records
each address that manifest names in `published_records` before any publication
request (step 7). The build and the markers once shared one transaction, so the
pass held the write lock for a whole-library scan whatever `snapshot()` did on
its own. The build now runs first, outside any transaction, and a short one
writes the markers after checking that the build is still safe to mark:

- every address it would mark for the first time still has a row, live or
  tombstoned, read by id alone (`existingRecords`). Until its marker is
  written a record reads as never published and may be hard-deleted with no
  tombstone (sync-spec §3.2); one that went that way after the scan would be
  named by the manifest with nothing local to answer it, and the next pass
  would download it back. A record already marked needs no check: a marker is
  never removed, so a hard delete reads it whenever it lands.
- no alias was recorded or rewritten since the build began: the alias table is
  read before the scan and again under the lock. The build resolves aliases
  against a later view than the scan's, and `remapIdentity` carries a marker
  onto the surviving id only if the losing one already had it.

When either check fails, the build is redone inside the marking transaction,
scan and all, as every pass once did. That pass keeps the old wait, and only a
hard delete or an alias change inside the window causes it. On an idle pass
every address is already marked, so the lock covers the alias table and a keyed
read of the markers, not the library. A pass that publishes records for the
first time, the first after an attach above all, also reads those records' ids
under it, but not their contents.

**A pass's later snapshots reuse what did not change.** The scan still hydrates
every record, but a `CompendiumSyncStorage` built with `memoizeSnapshots`
remembers, for each entity record of its latest scan, the blob and wire hash it built and every input it built them
from, and a later scan reuses them when all of those inputs are unchanged
(#1931). The inputs are the record's address, its unprojected archive body
(`syncArchiveBodyForEntity`), its three timestamps, the set of shareable
custom-field ids, and its kept parts (§6.7). Nothing else reaches the blob but
this build's wire registry, which is constant for the process. The key is the
archive body, not the entity, because model equality is written by hand per class
and can leave a field out: `Dance.==` does not compare `provenance`, which is on
the wire. What a record shows of another one, such as a dance's authors, is
already in its archive body, so no dependency tracking is needed. The memo is in
memory only: each scan builds its own, which replaces the last one when the scan
finishes, and the scan still writes nothing. It is never persisted and lives as
long as its storage instance, which is why it is opt-in: only the sync worker's
per-pass store (`syncPassStore`) turns it on, so it lives for one pass, and the
saving is on the second and later snapshots of a pass, not the first. Every
other storage, the review screen's and the main isolate's coordinator's among
them, keeps no memo, and its snapshots are built in full as before. Settings and records kept
whole are few, and still rebuilt every scan. The guard is
`sync_snapshot_blob_memo_test.dart`, whose last group compares a memoised
snapshot with a fresh instance's, byte for byte, after random edits.

**"Carries" must be unambiguous.** The codec omits null fields today
(`if (v.website != null)`), so on the wire *absent* means either "device-local,
preserve the local value" or "shareable but empty, clear the local value".
Read-modify-write cannot act on an ambiguous signal, so both ends are pinned:

- the **sender** emits an explicit `null` for a `shareable` field that is empty,
  and omits **only** `deviceLocal` fields;
- the **receiver** independently consults the registry to decide which absences
  mean *preserve*, rather than trusting the sender to have been careful.

Two mechanisms that cross-check. A sender bug that wrongly omits a shareable
field does not silently clear it, because the receiver knows that field was
supposed to be there.

#### The receiver must also reject keys that are *present*

Absence is only half of it. Nothing above stops a blob that **includes** a key it
should not — an inline choreographer `email`, a venue `contact1Email` — and since
apply overlays whatever the blob carries, those values would be written straight
onto the victim's record. That plants or overwrites exactly the private contact
data the classification exists to keep off the wire.

Relying on the server to catch it is not enough, and the design says so itself:
the client serialiser is the control and "neither is sufficient alone". A
self-hosted server, a `localhost` endpoint with TLS waived, an older server, or a
hostile operator all leave no client-side gate at all.

So **before overlaying, the receiver sets aside any inbound key not classified
`shareable`** for its record kind and nesting context: it is never applied, and
that is enforced client-side. Since 2026-10-12 the value is kept in
`retained_sync_fields` and shared back rather than dropped (spec §6.7).

**Settings need a second check, on the key rather than the field.** For
`kind: "setting"` the egress decision is per settings key, but every setting blob
has the same field shape (`key`, `value`, `updatedAt`), so a field-level
allow-list cannot tell a `shareable` setting from a non-shareable one. Without a
key-level check, a peer holding the shared sync ID can push
`update_auto_check`, `update_beta_channel` or `update_dismissed_version` — all
non-shareable — and have the victim apply them, **suppressing update checks or
pinning a dismissed version**. That is a patch-suppression primitive, and it
sits outside the disclosed trust boundary, which covers a second person writing
*shareable records* rather than altering another device's update policy.

On applying a `setting`, therefore, look the record id up in
`settingsClassifications` and **never apply anything not `shareable`**,
independently of the server. Such a record is kept whole and shared back (spec
§6.7), except the sync ID and device ID, which are refused outright, and settings
withdrawn from sync, which are dropped.

### Apply ordering

Records carry references to rows that must exist first. `dance_authors` has a
hard foreign key to `choreographers` with `onDelete: cascade`, and violations
under `defer_foreign_keys` surface at COMMIT — outside any per-record guard —
discarding the entire batch.

Apply therefore proceeds in dependency order within the transaction:

1. **Reconcile `UNIQUE`-key collisions first**, building the global id remap
   described under *The remap is global, and durable*.
2. **Apply the remap to every inbound record in the batch**, so no record is
   inserted holding a reference to a UUID that reconciliation just retired.
3. **Apply parent records by UUID** — entities before the dances and programs
   that cite them.
4. **Apply join rows last.**

A record whose reference cannot be resolved is skipped and reported, never
applied with a dangling id.

**`Programs.venueId` is the one exception, and it is persisted verbatim rather
than skipped or resolved.** It is a soft reference — no database foreign key,
integrity enforced at the app layer only for interactive writes — so a
dangling value cannot corrupt the batch, and skipping the program would
withhold a caller's whole set list because one venue has not arrived. Apply
therefore writes the program with the peer's `venueId` exactly as received,
dangling or not, and reports it as an unresolved reference; the program
arrives complete, including a venue link this device cannot yet resolve, and a
later pass carrying the venue needs no repair step because the link was never
broken.

This step is required rather than optional, for the opposite reason a null or
a skip would be: I1 forbids changing a peer's serialised content — including
silently nulling a field it set — without advancing that peer's `updatedAt`
(§6.5). Nulling a dangling `venueId` here would fabricate a body the peer never
sent and republish it under the peer's unchanged `updatedAt`, producing a
permanent equal-`updatedAt`, differing-hash conflict the origin device could
never resolve by re-syncing. `ProgramRepository`'s live-venue guard therefore
does not run on the inbound sync write path (`writeFromSync` and its two-phase
siblings; see sync-spec.md §6.7). This is unlike `ArchiveRestorer`, which still
resolves-or-nulls a dangling `venueId` before writing a program from an
untrusted bundle: a restored bundle carries no peer `updatedAt` to preserve, so
nulling there orphans nothing sync would need to reconcile.

### Failure and offline

Device Sync is best-effort and never blocks the UI. A failure before apply
leaves local data untouched. The inbound apply itself is one transaction, so it
either commits whole or not at all; it never leaves a partial local apply. A
failure after that transaction commits can therefore leave local data changed
while the published manifest and baseline remain old, so the next attempt
republishes and converges.

- Network unreachable, DNS failure, TLS failure, a timeout, `5xx` other than
  `507`, `429` → *transient*: shown as a calm "waiting to sync" status, and
  retried by itself after 1, 2, 4, 8, 16 and then every 30 minutes, never
  sooner than `Retry-After` (sync-spec.md §6.12). This list used to say
  "exponential backoff and jitter, cap 6 hours"; the shipped schedule is
  Isaac's (maintainer) decision of 2026-10-02 — a 30-minute cap, because a
  phone user waiting half a day for a dropped connection to heal reads as sync
  being broken. It has no jitter yet.
- `401` / `403` → stop, surface to the user. Do not retry.
- `400` / `415` / `422` → **stop and surface; never retried.** In practice this
  is the app being newer than the server (ADR-004's release-ordering
  consequence), so on the default server the user is told their changes are
  safe and will sync once the server is updated, and on a self-hosted one they
  are asked to update it.
- `507` → surface it as needing the user, with the *Skip unused imported
  dances* toggle described in the advice, since imports are usually the bulk and that
  setting is the lever. Before it gets that far, the store's `quota` (§5.2)
  raises an "almost full" warning at 80% that offers the toggle directly. The
  size breakdown by category once planned here is not built.
- Partial upload → harmless. Blobs are content-addressed and immutable; the
  manifest is written last, so a half-finished sync publishes no new manifest
  or baseline, while any already-committed local apply remains.

**The manifest is written last, always.** That single ordering rule is what
makes an interrupted sync publish no partial state. It does not roll back a
transaction that already committed locally.

### Triggers

- On app start, once, after any pending migration completes.
- When the app returns to the foreground, unless any pass started in the last
  five minutes.
- Debounced 30s after a local change.
- After a transient failure, the automatic retry above.
- Manually via "Sync now" — from Settings, or from the sync glyph on the
  Collection, Programs and Glossary toolbars (shown only while sync is on and paired) —
  the same pass as an automatic trigger. Every pass computes the wire hashes of
  the whole library, and publication of an unchanged manifest is skipped (see
  §6.3 step 8 in the specification) when all of these hold: the store still
  lists this device; the store last confirmed the manifest's blobs less than
  `kSyncPublicationRefreshInterval` (12 hours) ago, measured from that
  confirmation, not from the publish; no peer record was refused or could not
  be taken in this pass; and the manifest hash equals the last published one.
  A separate **full re-verify** (rehash every local record,
  reconcile against every peer) behind a long-press or a Settings action was
  designed but is **not built** (#1432).

**Metered connections.** A setting, *Sync only on Wi-Fi*, defaults to **on**, in
the manner of any app with downloadable content. While it is on and the
connection is metered, automatic sync does not run — and a manual "Sync now"
does not silently override it. Instead a message explains why and names the
setting, so the data-usage decision is made once and stays made rather than being
re-decided per press. In Settings ▸ Device Sync the attempt also moves to the
setting; the toolbar button's message has no link. *(Corrected 2026-12-22: this
used to promise a link everywhere. The maintainer chose to leave the app as it
is; documentation audit, question 13.)*

The first sync of a large library is ~17 MB; every subsequent one is kilobytes.

## Server implementation

**Dart + `shelf`**, one container, SQLite plus a blob directory, in a new
top-level `server/` package with a path dependency on `compendium_core`.

The path dependency is the point: the server reads the **same** classification
registry as the client, so the allow-list is generated from one definition.

### Storage layout

```
data/
  athenaeum.sqlite      stores, devices, blob refcounts, quota, activity
  athenaeum-break-glass.sqlite
                        separately retained break-glass access records
  athenaeum-diagnostics.sqlite
                        bounded operational diagnostic events
  blobs/<id_key>/<epoch>/<aa>/<bb>/<hash>
```

Blobs are fanned out two levels to keep directory sizes sane. The `<id_key>`
segment is not decoration: without it two stores holding a byte-identical blob
resolve to one file, which is cross-store deduplication physically even though
`blob_refs` is keyed per store — and it makes store-scoped GC impossible to
implement correctly, since collecting on the first store's reference destroys
another store's bytes. The spec states the consequence; this is why the segment
exists. The `<epoch>` segment beneath it was added later and for a different
reason: without it a store's paths are reused after a wipe or a reap, and a
deletion still walking the old subtree can remove blobs uploaded into the
successor.

**Every path that turns a caller-supplied hash into a filesystem path validates
it against `^[0-9a-f]{64}$` first.** An earlier draft argued traversal-safety
from the hash being "verified" — but verification happens on `PUT`, where the
body is hashed. Everywhere else the hash is attacker-controlled path input
fanned into `blobs/<id_key>/<epoch>/<aa>/<bb>/<hash>` with nothing checking
it. The
guard belongs on every path, not on the one that happens to compute a hash.

At startup, the server reconciles final files that lack a matching `blob_refs`
row and temporary upload artifacts in this layout into the durable blob-deletion
queue before retrying cleanup. This covers crashes before or after a blob rename,
so an orphan cannot escape later TTL or store-wipe cleanup.

**Stating that as a list of methods got it wrong twice**, which is the argument
for stating it as a property. The draft said "on `GET` and `DELETE` as well as
`PUT`" — but blobs have no `DELETE` endpoint at all (removal is GC), so a third
of the enumeration guarded nothing, while `POST /v1/blobs/missing` takes a
caller-supplied list of hashes and was not named despite being the one endpoint
that accepts them in bulk. The property "caller-supplied hash becomes a path"
selects the right set without needing the contract re-read each time it changes.

The GC sweep reads hashes from the database rather than from a caller, so it is
not covered by that property, and it applies the check anyway: a row written
before this rule existed would otherwise escape it.

The tables are defined in [sync-spec.md](sync-spec.md) §7.1. A store is keyed by
`HMAC-SHA256(pepper, syncID)`, never the plaintext, and every row that names
content carries its `epoch`.

Blobs are namespaced per store. Cross-store deduplication would be a privacy
leak: an attacker could probe whether *anyone* holds a given dance by uploading
it and watching whether storage grew.

### TTL

A sweeper runs hourly:

```sql
DELETE FROM stores WHERE last_seen < (now - 30 days);
```

then cascades manifests, blob refs and blob files.

`last_seen` is updated by **any** request that resolves the store, so this
is a rolling TTL on activity rather than an absolute age cap: a store synced
weekly persists indefinitely, and that is intended.

Retention obligations are covered by two paths rather than by the sweeper alone
— abandoned stores reap themselves, and an owner can wipe an active store at any
time with `DELETE /v1/store`. Neither requires an operator to act on a request.
Since 2026-12-24 a store the operator has suspended is the exception to both: it
is not reaped, and only the operator can delete it (sync-spec §7.6).

### Garbage collection

A blob is reachable while any manifest for its store references it. After each
manifest `PUT`, and during the sweep, unreferenced blobs for that store are
deleted. Mark-and-sweep scoped to one store is cheap; no global scan.

**Reachability alone is not a safe collection rule, and the first draft of this
section used it as one.** The client downloads records at step 5, applies them
in one transaction at step 6, uploads blobs missing from the post-apply final
manifest at step 7, and publishes its manifest at step 8, so every upload
spends a window referenced by no manifest at all. A concurrent peer's manifest
`PUT` during that window triggers store-scoped GC and deletes a blob that is
about to be published; the hourly sweep does the same thing with one device.
Implemented literally, the rule deletes live user data under ordinary
two-device concurrency — not under a race that needs arranging.

The mistake is worth naming precisely, because it is not a missing case: the
rule was written from the steady state, where "referenced by a manifest" and
"live" coincide, and it silently assumed publication was atomic with upload.
The protocol is deliberately *not* atomic there — the whole point of uploading
before publishing is that a manifest never names a blob a peer cannot fetch.
So the safety property that makes step 8 correct is exactly what makes the GC
rule wrong, and reading either half alone reads as sound.

A recent upload is therefore a temporary root: unreferenced blobs younger than
24 hours are never collected. The alternatives — an upload session, or a
client-declared set of intended hashes — both give the server per-client state
and a new endpoint to manage it, which is precisely the interpretation-free
posture the rest of §7 buys its testability with. An age bound needs one column
and no protocol.

The number is chosen against the window it protects rather than tuned: steps 5
to 8 are a single pass bounded by request timeouts, so the exposure is seconds
to minutes and 24 hours is three orders of magnitude of margin. Being generous
is close to free, because unreferenced blobs are already bounded by the 250 MB
store cap, and because an abandoned upload is *reused* rather than duplicated —
the next pass's `POST /v1/blobs/missing` reports it present.

The residual case is a pass that stalls past the grace period and then
publishes, naming a blob that was collected. That resolves without a new rule:
a peer that cannot fetch a blob treats it as an unresolved reference and skips
and reports the record, and the origin device re-uploads on the first pass
that asks `blobs/missing` about it again (within 12 hours, spec §6.3 step 7). That downstream behaviour had
to be written down too — the spec said what a client does when a *record*
reference cannot be resolved and said nothing about a failed blob fetch, and
the dangerous default reading is that an unfetchable record has gone away.
Absence never deletes, on this path as on every other.

Being generous is close to free in *space*, but it is not free in *time*, and
that is a second residual worth stating because §5.3 quietly assumes otherwise.
`507` is documented as something only user action clears — which is true of the
cause and false of the timing. Grace-protected blobs are immune for 24 hours, so
a user who hits the quota, deletes records and detaches a device can do
everything right and still see `507` on the next pass. The bound on *space* says
nothing about the duration of denial. The only in-band remedy that acts at once
is `DELETE /v1/store`, which is destructive and must not be the first thing
offered. So the client's obligation is presentational rather than protocol-level:
report the quota error as temporary and not as a failure of what the user just
did. Making the grace window shorter would trade this against the correctness
margin above, which is the wrong direction — a confusing error beats a deleted
blob.

**That sentence was, strictly, not yet true when it was written.** "The only
in-band remedy that acts at once is `DELETE /v1/store`" presumes the wipe
ignores the grace window, and the grace rule was scoped to "after each manifest
`PUT`, and during the sweep" — it never named `DELETE`, so a server author
following the letter had every reason to apply the age bound there too and leave
recently-uploaded blobs behind. The user's escape hatch from a quota error would
then not clear the quota, and the one remedy offered as immediate would be the
one that visibly did nothing. `DELETE /v1/store` now deletes unconditionally.

The recurring shape is worth naming, because this is two rounds running: a fix
and the rule it depends on land in the same commit, each correct, and their
*interaction* goes unstated. Last round it was a no-op blob `PUT` refreshing
`uploaded_at`, which the no-op rule did not cover because it spoke only of
*bytes*. The grace window and the wipe were written a few paragraphs apart in
one sitting. Reading either one alone raises nothing.

### Who mints the epoch

Only the server, and this needs saying because the client-facing half of the
mechanism reads as complete without it: the manifest carries an `epoch`, a
client compares it every pass and fresh-attaches when it differs, and the
status table lists `409 Epoch mismatch`. None of that says who produces the
value, and an implementer building strictly from the server section would ship
a server that never emits `409` at all.

Two facts belong to the server alone. A client cannot mint an epoch, because
two devices creating the same store concurrently would choose different values
and each would read the other as a reset; the atomic creation that resolves the
race must leave *both* callers on the same epoch. Exactly one receives `201`;
the other receives `409` and mints nothing, then reads the winner's epoch back
with `GET /v1/store`. What must not happen is two epochs, not two response
codes. And every re-creation must
mint a **fresh** value — first contact, after `DELETE /v1/store`, and after a
TTL reap — never derived from the sync ID and never reused.

That last rule is the load-bearing one, and its failure mode is silent in the
worst way. Reset detection is the *only* mechanism by which a peer learns the
store was wiped. An implementation that derives the epoch from the `id_key`, or
restores it with a backup, looks correct in every test that does not wipe a
store: peers keep syncing, their baselines still describe a store that no
longer exists, and each one believes every record the store now lacks was
deleted by someone. Nothing reports an error. Deriving the epoch is the obvious
convenience — it removes a random value from a schema — which is why it is
prohibited explicitly rather than left to judgement.

### The break-glass access log

Athenaeum is opaque in normal operation: the operator sees store sizes, device
counts and activity timestamps, never content. Content is plaintext, so this is
policy rather than capability — and the policy is enforced by making access
leave a record.

Break-glass access for abuse investigation writes to a **separate database**,
not the store's. Each access writes one row holding exactly two things:

| Column | |
| --- | --- |
| `id_key` | Derived sync storage path: `HMAC-SHA256(pepper, syncID)` — **the same derivation the store uses**, never the plaintext. **Nulled after 30 days.** |
| `accessed_at` | Timestamp. Retained. |

The derived storage path is recorded rather than the plaintext for a specific
reason: the sync ID names a user's store, and the store already avoids holding
it in the clear so that a stolen copy yields nothing usable. A plaintext access
log would undo exactly that, and would be worse than the store, because the log
is meant to outlive the stores it describes. Correlation is unaffected — to find
entries for a store under investigation, derive its path and match.

**The storage path expires; the fact of access does not.** Even a peppered path
can link entries for one store, so it cannot be held indefinitely under the same
reasoning that bounds everything else here. After 30 days `id_key` is nulled,
leaving a timestamp-only row.

Each access also records **what** it is about to read, before reading it (so a
request for something that does not exist is recorded too): one device's
manifest, by device ID, or one blob, by hash, with the epoch (spec §7.4,
`break_glass_reads`). The content itself is never recorded. Those identifiers
are as linkable as the path, and a blob hash can confirm a guessed record, so
they are nulled with it after 30 days, leaving only the time and whether a
manifest or a blob was read.

The split is deliberate, because the audit value is two different things:

- *"Did the operator open store X?"* — store-linked, and expires on schedule.
- *"How often is break-glass used at all?"* — an aggregate about our own conduct,
  with no data subject, which survives.

The second is what matters for accountability over time, and it is the one that
costs nothing to keep.

The log is deliberately minimal: it records **that** access happened, to
which store, and which items were read, not why. Justification lives in whatever incident process wraps it,
not in a field nobody validates.

It is a **separate database** so that reaping a store cannot destroy the evidence
of access to it. Its retention is therefore not the 30-day disuse TTL — an audit
log that expires with its subject is not an audit log — and needs its own stated
period in the privacy policy.

### Allow-list validation

On `PUT /v1/blobs/{hash}` the server:

1. rejects any `{hash}` not matching `^[0-9a-f]{64}$` **before touching the
   filesystem** — see Security;
2. checks the size cap **before** reading the body;
3. streams and hashes, aborting if the running total exceeds the cap;
4. rejects with `400` if the computed hash differs from the path;
5. parses as JSON with a depth cap (a server-side bound — the codec's
   `kMaxContainerDepth` (2) guards structural figure nesting, not parse depth);
6. **validates every key against a per-kind allow-list, rejecting anything not
   on it** with `422`. Since 2026-12-23 the same step refuses anything that is
   not a whole record, or that holds a value of the wrong JSON type (sync-spec
   §7.2).

`PUT /v1/blobs/batch` applies steps 4–6 to each blob once the whole batch has
been read within its caps, and answers each blob with the status these steps
give it.

#### Why an allow-list, and why the first attempt was worse than useless

An earlier draft specified a **deny-list** of known-forbidden keys, chosen for
forward-compatibility: unknown keys pass, so a server one release behind does not
reject a newer client. That design failed **open**, and did so in a way no amount
of care in the handler would have caught — because the two key spaces do not
intersect.

The registry is keyed `table.column` in **SQL** names, and says so explicitly:
`venues.contact1_email`. The codec emits **bare camelCase** field names:
`contact1Email`. A deny-list built from registry keys, applied to codec output,
matches **nothing**. A blob carrying a venue's complete address book would have
returned `200 OK`.

The spec's own test fixture used `contact1_email` — a string the codec **cannot
emit** — so the single test proving the backstop worked was **vacuous by
construction**, which is precisely the failure mode this repository's guide warns
about.

The allow-list inverts the failure: an unrecognised key is **rejected**, so a
mapping error becomes a loud `422` instead of a silent pass. The cost is real and
accepted — a server older than its clients rejects valid uploads until it is
updated — and it is the right way round, because the alternative failure is
silent and permanent.

#### The allow-list must be generated, and the mapping proven

The allow-list is **generated**, not hand-written, from the registry and a
SQL-name-to-wire-name mapping declared once by hand. A hand-maintained list would drift
from the codec exactly as the deny-list did.

Two CI tests, neither of which can be satisfied by a fixture someone invented:

1. **Mapping completeness.** The registry-to-wire mapping is a **declared,
   reviewed artifact**, not a name transform, because the relationship is
   structural: `dances.figures_json` → `figures`; `formation_shape` +
   `formation_detail` → one nested `formation`; `value_text` + `value_num` → one
   `value`; join tables → bare `authorIds`/`tagIds`. The join tables' `position` keys are
   **never emitted at all** — `dance_authors`, `dance_interpreters` and
   `dance_sources` — because their ordering rides implicitly in the array order.

   So the test is not "every key round-trips" — that is unsatisfiable and an
   earlier draft was wrong to specify it. It is: **every `shareable` registry key
   has an entry in the mapping, either to a wire key or to an explicit,
   commented exception; and every wire key the codec emits maps back to a
   classified registry key.** An unmapped key on either side fails the build.

   The exception list is small, security-relevant, and reviewed like code — which
   is the honest version of "generated". Pretending the mapping is mechanical is
   what produced the original defect.
2. **No device-local field reaches the wire.** Build a record with **every**
   field populated, including every `deviceLocal` one, run it through the real
   sync serialiser, and assert that none of those values appears anywhere in the
   output. Driven off the registry, so a newly classified field is covered
   automatically.

Both operate on **real `encodeArchive`-shaped output**. Neither takes a
hand-written key string, because that is how the first attempt convinced itself
it worked.

The server check remains a backstop; the client's classification-filtered
serialiser is the control.

## Security

Threat model, following OWASP. The store holds plaintext choreography by design
(ADR-004: no confidentiality crypto), so who can read a store comes down
entirely to who has its sync ID.

### Anyone who has a sync ID

...can read, modify and delete the whole collection. That is inherent to a
single store address that is all a request needs, with no accounts, and
ADR-004 accepts it. What the design does is make an address hard to find by
guessing, not limit what holding one allows — like an unlisted link, which
anyone who has it can open, but which is hard to come across. The protections
below keep the address hard to discover; none of them turns it into a password
(maintainer decision, 2026-11-11, recorded in the description of #2164):

- Generated IDs are four EFF-wordlist words, ~2⁵². At 1,000 guesses/second an
  exhaustive search is ~10⁵ years. The bound rests on this entropy alone: rate
  limits bound load, not guessing (sync-spec §8, *Enumeration*).
- **Two checks, not one, and they are enforced in different places.** The
  **format** is fixed at four hyphen-separated words, which rejects
  `isaac-banner-dances` structurally, and is enforced on **both** sides — the
  server returns `403` for it, because it is a mechanical rule two
  implementations cannot disagree about. That last clause was aspirational
  until round 30: the rule also required each word to fall "within the length
  bounds", and no section defined them, so the one check described as
  disagreement-proof was the one carrying an undefined constant. The bounds are
  now stated as numbers — 1 to 32 code points per word — and chosen to be far
  looser than anything the client emits, since generated IDs run 15 to 39
  characters against an EFF wordlist whose words are 3 to 9 long. The minimum
  of 1 exists to reject an *empty* word and nothing else: a one-character word
  is weak, but weakness is the client's business, and a server tightening the
  minimum to look sensible would be re-implementing the estimator the next
  paragraph forbids. Normalisation is pinned for the same reason — trim, NFC,
  locale-independent lowercase, applied identically on both sides before the
  HMAC — because a disagreement there does not produce a `403`, it produces a
  second, empty store and a sync that reports success.

  A **strength score against a reference ~2⁴⁰**, computed over the *normalised*
  ID, then **warns** about four *weak* words that satisfy the pattern. It
  blocks nowhere — client, server or otherwise. Estimating the strength of an
  arbitrary string is a heuristic with no canonical definition, so any
  component even slightly stricter than the one that accepted the ID rejects an
  ID already adopted; and because the ID *is* the store address, that is a
  lockout from the user's own data, indistinguishable from an outage. Scoring
  the raw string rather than the normalised one is the same bug in miniature —
  it credits case and Unicode differences that normalisation collapses before
  the HMAC, and so reports strength the ID does not have. Maintainer's
  ruling; the structural rule is what stops `isaac-banner-dances`.
- The ID never appears in a URL, so it does not reach logs or `Referer`.
- The server stores only `HMAC-SHA256(pepper, syncID)`, with the pepper in
  configuration rather than the database, so a stolen database yields no IDs. A
  **bare** hash would not achieve this: at ~2⁴⁰ — which a chosen ID may sit
  below, since the score only warns — exhausting the space is minutes of GPU
  time.

### What a peer can do to another peer

The one-address model has a consequence beyond read access, and it is worth
stating as plainly as the read case. `PUT /v1/manifests/{deviceId}` accepts a
**caller-chosen** device id, and the same shared sync ID is all that
`DELETE /v1/store` asks for. So anyone holding the sync ID can publish a manifest as
another device, or destroy the entire store.

This is inherent to "one address, no accounts", which ADR-004 chose knowingly.
It is not mitigated here; it is disclosed, because the write case destroys data
while the read case only exposes it. A user sharing a sync ID with a second
person is granting exactly this.

### Enumeration

A probe **can** distinguish "exists" from "does not exist": `GET /v1/store`
answers `404` for an unknown ID. That is deliberate, and it is the direct
consequence of the §5.2 split. The earlier design hid the distinction by having
`GET` create the store on absence, which looked like a defence and was not — the
`200` it returned carried an empty device list and zero quota, a shape this
document names elsewhere, so the oracle survived in the body while the status
code concealed it. Worse, a second oracle sat beside it untouched: any
store-scoped path answered `404` for an unknown store while consuming no storage
at all.

That accounting is not the bound, though an earlier version of this section said
it was. Every outcome that fails to resolve a store — `401`, `403`, `404` on a
store-scoped path, and `409` on a creation attempt — increments one
**server-wide** counter, and the guesser's request necessarily produces one of
them; what that buys is visibility and load control. Per-IP limits cannot carry
a bound, because an attacker chooses how many IPs to use and the reference
deployment terminates TLS at a proxy, so the socket peer is loopback for
everyone. The server-wide counter cannot carry one either, for a different
reason found later: it must keep serving requests that resolve while it is
saturated, or a thousand requests a minute buys a total outage — so a shed guess
is refused and *answered* in the same breath, and a `429` tells a guesser
exactly what a `404` would. The bound is identifier entropy alone. A separate
server-wide cap on store creations bounds stored rows rather than guessing; the
two must not share a budget, or one honest first pairing spends the guessing
allowance.

### Input validation

Every limit is enforced **before** allocation, streaming-abort style, following
`update_fetcher.dart` and `artifact_downloader.dart`:

| Limit | Value | Why |
| --- | --- | --- |
| Blob size | 1 MB | A dance is ~1.5 KB; a large program with notes is far under. |
| Manifest size | 16 MB | 11,500 records ≈ 1.4 MB uncompressed. |
| Blobs per store | 100,000 | ~8x the largest known corpus. |
| Bytes per store | 250 MB | ~15x a full Caller's Box import. Counts blobs and device manifests. |
| Devices per store | 32 | Generous for a person; bounds manifest fan-out. |
| JSON parse depth | 32 | **New bound.** The codec has no general depth cap; `kMaxContainerDepth` (2) bounds *figure* nesting only, so the server needs its own guard against deeply-nested JSON. |
| Decompressed size | 10x compressed, cap 32 MB | Decompression bomb. |
| Encoded gzip size | Per route: decoded limit plus gzip framing slack, cap 32 MB | A stream of empty gzip members decodes to zero chunks and evades the decoded-size checks. |
| Request rate | per-IP and per-store | Load. It does not bound guessing (spec §8). |

Text arriving from a peer must already be in the stored form, as sanitising and
then NFC would leave it. A record whose text would change is refused and reported,
never cleaned on receipt (spec §6.9). A peer is not more trusted than an import
source: a shared sync ID means a second person can write to the store.

**"Parse never fails" does not hold for peer input, and this was verified rather
than assumed.** At the time, `decodeArchive` caught only `Exception` and
deliberately let Dart
`Error`s escape, on the reasoning that an `Error` signals a bug. But
`PartialDate.parse` throws **`ArgumentError`** — an `Error`, not an `Exception` —
for a well-shaped but invalid date. A blob containing `"composedOn":
"0000-13-99"` escaped the decoder uncaught. Confirmed by direct execution against
a valid archive: five such inputs (`0000-13-99`, `2026-13-01`, `2026-02-30`,
`0000`, `2026-04-31`) all escaped as `ArgumentError` while the same archive
decoded cleanly without them — a remotely triggerable crash from a peer blob.

The sync apply path therefore catches `Error` as well as `Exception` around
per-record decode, and reports the record as rejected rather than letting it
abort the batch. The archive path has since been fixed for this case too: #1300
records an `ArgumentError` from a malformed entry as a skipped entry, while other
`Error`s still escape it.

### Transport

- TLS required, except `localhost`/`127.0.0.1` for self-hosters.
- **Redirects are followed manually with per-hop validation**, taking the
  pattern from `_sendFollowingHttpsRedirects` in `artifact_downloader.dart`, and
  `package:http`'s default `followRedirects = true` is not used. This is a
  **recurring** defect class in this codebase — found and fixed in the
  ContraDB search path (#765) and then in the update-manifest fetcher (#784)
  — so the sync client adopts the hardened pattern from the start rather than
  becoming the third instance.
- **Every hop must match the configured endpoint's origin, and the sync ID
  must never be sent to one that does not.** This was missing until round 31, and how
  it went missing is the more useful part. The spec cited the precedent and then
  paraphrased it as "https only, no userinfo, default port, hop cap" — an
  accurate list of that helper's *incidental* checks and a complete omission of
  its actual safety property, the `isAllowedArtifactHost` call re-run on every
  hop (`_sendFollowingHttpsRedirects` in `artifact_downloader.dart`), which its own doc comment names as what
  closes "the downgrade/exfil hole". Every rule that survived the paraphrase
  constrains what a hop looks like; the one that was dropped constrains where it
  can go.
- **The precedent is also weaker than what sync needs, which the citation
  concealed.** The artifact downloader sends no `Authorization` at all, so for
  it a followed redirect leaks nothing but the fact of a download. The sync
  client puts the sync ID in `Authorization` on every request, and that ID is
  the store address: holding it is all a request needs to read, write or
  `DELETE` the store, there are no accounts, and an address cannot be taken
  back once someone else has it. One hop to a foreign origin that carries it
  hands that origin everything the user has ever synced, for good — the only
  way to stop using the address is a new phrase on every device, and deleting
  the store is the only way to remove its contents at once. Inheriting a precedent's rules is only
  safe when the new caller's exposure is no greater than the old one's, and here
  it is strictly greater.
- The user-configured endpoint is validated on entry: https (or localhost), no
  userinfo, no fragment, no query.
- A custom endpoint is a **deliberate trust decision** by the user, so the
  client must show the host prominently when one is set, and warn on change.

### What the server operator can see

Everything in the store: plaintext choreography, programs, tags, settings. Not
venue addresses or contacts — those never leave the device. The privacy policy
must say this plainly rather than implying sync is opaque to us.

## Testing

- **Canonical-JSON goldens.** Two devices must agree on a hash byte-for-byte.
- **Merge table**, every row, both directions.
- **A record new on both devices at once converges** — the row that was missing
  until round 30. Two devices each set the same shareable settings key (whose id
  *is* the key, so they collide without coordination), then sync. Assert they
  agree afterwards. Mutation-proved twice, and it must be both: resolve the case
  as unconditional upload, then as unconditional download. Each mutation is one
  of the two one-sided rows applied in isolation, each passes every
  single-device test, and each leaves two devices permanently divergent — which
  is why the fixture has to be two-device to mean anything.
- **Absence never deletes** — a peer manifest missing records must not delete
  them locally. Mutation-proved by making absence delete and watching it go red.
- **Epoch mismatch → fresh attach, never deletion.** The catastrophic case; it
  gets an explicit test that a stale-baseline device reconnecting to a re-seeded
  store loses nothing.
- **`deviceLocal` never serialised** — property test over the registry: for
  every field classified `deviceLocal`, a record carrying a value there produces
  a blob not containing it. This is the test that must never be allowed to
  become vacuous.
- **Interrupted sync has no partial apply or publication** — kill after blob
  upload, before manifest `PUT`; assert peers see no new manifest, the baseline
  remains old, and the next pass republishes. Local state is wholly pre-apply
  or post-apply, never a partial apply; a committed post-apply state remains.
- **Fresh-attach union and silent merge** — `{B,C}` joining `{A,B}` yields
  `{A,B,C}`; identical-choreography duplicates merge without a prompt;
  same-title-same-author-different-figures reaches the review queue.
- **A fresh-attach tie is queued, not swallowed** — two devices attach holding
  the same id with different bodies and identical `updatedAt`; assert neither
  body is applied over the other, that both devices queue the versions for the
  user's choice, and that the choice reaches the other device as a newer edit
  (spec §6.3; §6.6, *Conflict choices*). Mutation-proved by dropping the queued
  row, **not** by changing which body survives: keeping local until the user
  chooses *is* the
  specified behaviour, so a mutation that picks local is indistinguishable from
  the rule and the test would pass against it. A tie between tombstones is only
  reported, and a tie in nothing the user is shown is settled by rule. A
  divergence nobody is told about is the one
  outcome the rule excludes. Fresh attach is also the case the tie rule's own
  justification cites as a same-second-edit generator, so leaving it unspecified
  would have manufactured exactly the state the rule exists to surface.
- **Server caps** — each limit rejected at the boundary, not after allocation.
- **A gzip body of several members is refused, or read as its first member**
  — a member that holds data, followed by a run of empty members, is refused
  as malformed (the server answers `400`); a run of empty members alone reads
  as an empty body. Mutation: read gzip with `dart:io`'s decoder, which before
  Dart 3.15 mishandles such a run (dart-lang/sdk#64218). Covered on the
  server's body reader and both of the sync client's.
- **≥3-device convergence** — three devices, interleaved edits, all reach the
  same state. Two devices cannot exercise the max-`updatedAt`-across-N rule.
- **A stale peer does not roll back newer data** — the B2 case: peer publishes an
  old manifest, local record is newer, local wins. Mutation-proved by removing
  the `updatedAt` comparison and watching it go red.
- **Inbound apply preserves device-local columns** — apply a venue blob that
  changes only `website`; assert the address block and both contact blocks are
  untouched. This is the data-loss guard.
- **Inbound apply never writes a non-shareable key** — a hand-built blob
  carrying `contact1Email` (the **wire** spelling, which is the point) leaves this
  device's contact column untouched. The value is kept aside and shared back
  (spec §6.7).
- **A peer cannot push a non-shareable setting** — a `setting` blob for
  `update_auto_check` is kept aside and never applied. Guards the
  update-suppression primitive.
- **Collision reconciliation** — two devices create the same choreographer name
  under different UUIDs; after sync there is one row, references are rewritten,
  and no `UNIQUE` violation aborts the batch.
- **Reconciliation converges from both sides.** Run reconciliation on device A
  *and* on device B from the same pair and assert they select the **same
  survivor**. Mutation-proved by replacing the tie-break with "keep the local
  row" — the naive implementation — and watching both devices keep their own id.
  This is the guard that would have caught the non-convergent tie-break before
  it reached review; a one-sided test passes happily
  against the non-convergent implementation.
- **Inbound references to the losing UUID are remapped** — apply a batch
  containing a dance whose `authorIds` cite the *losing* choreographer id, in
  both tie-break directions. Assert the batch commits and the credit survives.
  Without the global remap this fails at COMMIT and discards everything.
- **Reconciliation preserves `deviceLocal` fields** — the losing row carries
  `email` and `location`; assert both are present on the survivor afterwards.
  Run it in the direction where the **incoming** UUID wins, which is the
  direction that destroys them if the coalesce is missing.
- **Reconciliation respects recency** — a stale peer's independently created
  duplicate must not overwrite a just-edited local `website`. This is the merge
  table's rule applied on the reconciliation path, and it needs its own test
  because the merge table never sees this pair.
- **Rewriting a reference advances `updatedAt`** — after reconciliation rewrites
  `dance_authors`, assert the affected dance's `updated_at` moved and its blob
  was re-uploaded. Mutation-proved by removing the bump: a peer at equal
  `updatedAt` then discards the rewritten dance.
- **Rename into an existing name** — device A renames a synced choreographer onto
  a name device B already holds under a different UUID. Assert B reconciles
  rather than throwing, and that a retry is never needed. Guards the deadlock.
- **Custom-field type mismatch does not crash on read** — same key, `text` on one
  device and `number` on the other; assert both defs survive, that the
  lexicographically smaller UUID keeps the bare key, and that loading every
  affected dance succeeds. **Run from both sides** and assert the two devices
  agree on which def keeps the bare key — the one-sided version of this test
  passes against the non-convergent "keep mine, suffix theirs" rule, which is how
  that rule reached review with a test already written for it. Mutation-proved by
  reconciling mismatched types anyway and watching `decodeCustomFieldValue` throw.
- **A minted suffix never collides** — reconcile a type mismatch on a device that
  already holds the key the suffix would produce; assert the apply commits and
  that the escalation lands on the full 32-digit form, not an intermediate
  length. Mutation-proved three ways, since each leaves the others passing:
  switch the derivation to a `_2` counter, which violates `UNIQUE` and fails
  every retry identically; derive the suffix from the **surviving** UUID instead
  of the losing one, which hands two distinct losers the same key and so needs a
  three-device fixture to catch — two devices agree on the survivor, so a
  two-device test passes against both derivations; and lengthen progressively,
  which makes the second candidate depend on how many keys a device happens to
  hold rather than on the collision itself.
- **Alias chains resolve transitively** — build `Z→Y` then `Y→X` across three
  devices, then apply a blob referencing Z; assert it reaches X's live row.
  Mutation-proved by resolving a single hop, which lands on a UUID with no row
  and discards the batch.
- **A pending tombstone is never republished** — device B still cites a
  choreographer A deleted; assert B holds the deletion pending, does **not**
  re-upload the entity as live, and applies the deletion once its last citation
  goes. Mutation-proved by republishing instead: A then downloads its own
  deletion back and the entity is live everywhere, permanently.
- **A published record tombstones instead of hard-deleting** — publish a record
  in one pass, then trigger a hard-delete path (an import undo) before any peer
  has echoed the hash; assert a tombstone is written and the row is not removed.
  Mutation-proved by testing forfeiture against the baseline instead of the
  publication marker: the baseline advances only once a peer carries the hash, so
  the record reads as "never published" for a full pass after its bytes went up,
  the hard delete goes through, and the peer that already downloaded it
  republishes it on every pass afterwards. The window is narrow, which is the
  point — it is a one-pass version of the hole the forfeiture rule exists to
  close, and it reopens without anyone misreading the rule.
- **Detach and re-attach does not reverse a completed deletion** — publish a
  record, detach, hard-delete it locally, then re-attach against a peer that
  still holds it live; assert the deletion stands. Mutation-proved by clearing
  `published_records` on detach, which is what the first draft of this rule
  specified: the forfeiture check then reads "never published", the row is
  removed with no tombstone, and the re-attach union — having nothing local to
  compare against — downloads the peer's live copy back. Worth its own test
  rather than folding into the bullet above, because that one exercises the
  crash-timing window and passes happily against a detach that clears.
- **Reconciliation carries the publication marker onto the survivor** — mark a
  pre-existing record as published, reconcile a just-imported record onto it
  such that the *imported* id survives, then hard-delete the survivor via the
  import's undo while a peer still advertises the losing id. Assert a tombstone
  is written. Mutation-proved by remapping `id_aliases` without remapping the
  marker: the survivor reads as never published, the hard delete proceeds, and
  the peer's next manifest reintroduces the record through the alias. The union
  direction matters — a marker on *either* id must mark the survivor.
- **Only a deliberate edit resurrects** — editing an entity while its tombstone
  is pending cancels the tombstone and republishes; merely continuing to
  reference it does not. Both halves asserted, since the mechanism is only sound
  if the second never happens.
- **A sync-initiated write never cancels a tombstone** — a third device
  reconciles a same-named duplicate onto a record another device holds pending,
  advancing its `updatedAt` past the tombstone. Assert the tombstone stands.
  Mutation-proved by gating cancellation on `updatedAt` rather than on
  `existenceAt`, which resurrects the record with nobody having edited it.
- **A bystander does not resurrect a tombstone** — A deletes X and it applies
  immediately; C downloads and applies the tombstone, so it is C's baseline. D,
  which never learned of the deletion, reconciles an unrelated duplicate that
  rewrites a reference into X, bumping its `updatedAt` past the tombstone. Assert
  C keeps X deleted. Mutation-proved by dropping the gate from the `same`/`changed`
  row, which resurrects it. This is the mainline path for a tombstone travelling
  more than one hop, and it is not the case the pending-holder test covers.
- **Reconciliation respects existence** — device A creates a choreographer and
  deletes it; device B independently creates the same name, still live and with a
  newer `updatedAt`. Assert the reconciled survivor stays deleted. Mutation-proved
  by dropping the existence row from the reconciliation decision table, which lets
  merge-by-recency carry B's live state across and undo the deletion. Mirrors
  *Reconciliation respects recency*, and exists for the same reason: this path
  never reaches the merge table.
- **Title normalisation agrees across both implementations on the cases the
  paraphrase missed** — a leading article, interior punctuation, folded
  diacritics, and NFC versus NFD. Mutation-proved by implementing the four-step
  paraphrase (NFC, trim, collapse, lowercase), which passes every lowercase
  ASCII fixture and fails on `The Nice Combination`. Assert against
  `normalizeTitle` directly rather than a copy, or the test re-creates the
  second definition it exists to prevent.
- **A tombstoned dance is not a dedupe candidate** — same title and identical
  choreography, one copy deleted; assert they are not silently merged and the
  deletion stands. Mutation-proved by letting tombstones into dedupe candidacy,
  which decides existence by choreography.
- **Creation seeds `existenceAt`, and the migration backfills it safely** — assert
  a newly created record carries a value, and that after backfill every live row
  shares `T₀` while each already-deleted row carries its `deleted_at`.
  Mutation-proved by backfilling from `updated_at`, which is the natural
  implementer choice: a pre-migration bystander that edited a live record after
  another device deleted it then outranks the tombstone and resurrects the record
  on first sync.
- **An out-of-range `existenceAt` is rejected, not clamped** — a blob dated far in
  the future is refused and reported, the batch commits, and local state is
  unchanged. Mutation-proved by clamping to the ceiling instead, which lets the
  hostile value win every existence comparison and, when two out-of-range values
  clamp to one ceiling, converts a strict ordering into a tie.
- **A clock-poisoned record repairs itself against what is in circulation** —
  poison a record from a badly wrong clock, correct the clock, and run a sync
  pass **without any user gesture**; assert the record syncs again and the local
  live-or-deleted state is preserved. Mutation-proved three ways, each of which
  the others leave passing: keep the `max` (the record stays unsyncable long
  after the clock is right — the failure is not that a bad value was written but
  that nothing can supersede it); reset from the local clock alone (a peer that
  accepted an eighteen-hour-fast value still outranks the repair, and a
  deliberate deletion bounces back); and require a user transition to trigger it
  (the repair never fires, because the poisoned device already displays the state
  its user intended).
- **A slow clock does not rewrite the collection downward** — set a device's
  clock to 2000 with peers holding healthy 2026 values; assert it declares itself
  clock-suspect, rebuilds nothing, and reverts no deletions. Mutation-proved by
  restoring the `localNow` fallback, which quarantines every record, repairs them
  all downward, and lets the peers' live copies outrank a subsequent deletion.
  This is the direction the one-sided bounds invert on, and no other test covers
  it.
- **Repair does not push stale content** — a peer legitimately edits a record
  while the poisoned device is offline holding older content; repair the poisoned
  device and assert the peer's edit survives. The poisoned device never edited,
  so its content still matches its own baseline, but the peer no longer carries
  that content, so the record stays quarantined rather than being restamped (spec
  §6.9). Mutation-proved two ways, both of which make the stale copy outrank
  the peer and lose its edit fleet-wide: restamp `peer + 1 tick`
  unconditionally, or
  classify on local content differing from **the peer's** rather than from the
  baseline — the latter is the subtler mutation, because a poisoned discriminator
  causes exactly the staleness that makes those two comparisons disagree.
- **A timestamp-only change is not read as an edit** — soft-delete a record on a
  clock-broken device without touching its content, then repair; assert the
  verbatim branch is taken. Mutation-proved by comparing the **whole-blob** hash
  instead of the canonical comparison hash: `softDelete` moves `deletedAt` and
  `updatedAt`, and archive-shaped dance/program bodies repeat them, so the blob
  hash always differs and every quarantined record is misclassified as edited —
  the comparator answering constantly in the one case it exists for.
- **An unconfirmed upload is not agreement** — a device with a fast clock uploads
  a poisoned blob that every peer refuses; assert its baseline does **not**
  advance, so a later repair still classifies the record as locally edited.
  Mutation-proved by advancing the baseline on upload, after which repair
  compares the record against a baseline set by the very write being repaired,
  matches, adopts the peers' older `updatedAt`, and strands newer content at an
  equal timestamp where the strict-`>` gate moves nothing in either direction.
- **A local edit made while poisoned survives repair** — the mirror case: the
  device's content diverges from its own
  baseline; assert repair leaves the out-of-window `updatedAt` alone, the record
  stays quarantined with the edit intact, and the edit propagates once a fresh
  in-window write replaces the stamp. This and the test above are the pair that must *both* pass, which
  is what the baseline classifier buys and what no local-versus-peer rule could
  provide.
- **An in-window `updatedAt` is never touched by repair** — edit a quarantined
  record locally so its `updatedAt` is recent and plausible, then repair; assert
  it survives untouched while the out-of-window `existenceAt` is rebuilt.
  Mutation-proved by rebuilding every field rather than only out-of-window ones,
  which back-dates the genuine edit to the peer's timestamp and loses it to an
  older edit elsewhere. This and the poisoned-`updatedAt` test below are the pair
  an earlier draft could not satisfy at once; they are compatible now because the
  window classifies the value, not its magnitude against the peer's.
- **A solo device is not clock-suspect** — quarantine a record with no peers
  observable at all; assert the device does *not* declare itself the outlier,
  the record stays quarantined and reported, and repair resumes when a peer
  attaches. Mutation-proved by treating the empty set as "every observed value is
  out of range", which condemns every single-device install on no evidence.
- **Clock-suspect clears itself and does not stop the app** — assert it is
  recomputed per pass rather than stored, that a corrected clock recovers on the
  following pass with no explicit transition, and that user creates, edits and
  deletes still succeed while it holds.
- **Concurrent repairers with differing content tie rather than converging** —
  two devices repair the same record in the same window against the same peers;
  assert the documented outcome, which is a conflict queued on both devices, not a
  silent winner. This asserts a limitation rather than a guarantee, and exists
  because an earlier draft claimed convergence here.
- **An out-of-window `updatedAt` is rebuilt, even when only it is poisoned** —
  a record whose `existenceAt` is fine but whose `updatedAt` is far future;
  assert it quarantines and repairs. Mutation-proved by quarantining on
  `existenceAt` alone, which leaves the poison uncatchable for ever, since
  `updatedAt` has no inbound rejection to stop it either.
- **The fast-clock report fires on rejection, not on staleness** — a healthy
  device paired with a peer that has not synced in a month; assert it does *not*
  report. Then have the peer publish twice without this device's records and
  assert it does, naming that peer — with this device's clock days ahead of the
  peer's. Mutation-proved three ways: by testing whether peer values trail this
  device's by more than the window, which fires on the healthy pairing — the
  app's central usage pattern — and stays silent for a create-dominant device
  whose refused records no peer stores at all; by the three-pass streak this
  replaced, which fires on the month-old peer; and by comparing the peer's
  `writtenAt` with this device's clock, which never fires for the fast device.
- **A poisoned `updatedAt` never enters circulation** — a device with a dead RTC
  makes an ordinary content edit, so its `existenceAt` is untouched and only its
  `updatedAt` is poisoned; assert peers refuse the blob rather than accepting it.
  Mutation-proved by rejecting inbound on `existenceAt` alone, after which the
  poison spreads, becomes the only value in circulation for that record, and
  repair — which reads no clock and sources only from peers — has nothing honest
  left to adopt.
- **A peer poisoned in one field is excluded only for that field** — a peer with
  a sound `existenceAt` and a poisoned `updatedAt`; assert it is still eligible
  when rebuilding `existenceAt` and excluded when rebuilding `updatedAt`.
  Mutation-proved by filtering both rebuilds on `existenceAt`, which adopts a
  value outside the local window and re-quarantines the record immediately.
- **A rebuilt value is re-checked before the record is called repaired** —
  assert a rebuild that would still land outside the local window leaves the
  record quarantined rather than reported as fixed. Include the
  peer-exactly-at-the-ceiling case, and assert the record stays quarantined
  there too. Mutation-proved by clamping to the ceiling instead: that is the
  *only* case the clamp can fire in, it ties the peer it was meant to outrank,
  and on `existenceAt` the standing tie rule then silently reverts a user's
  un-delete.
- **An upgraded record is not treated as never-agreed** — a device attached
  under the wire-hash-only scheme holds a record its peers have since edited
  past; poison its clock and repair. Assert the record is **quarantined**, not
  classified as locally edited. Mutation-proved by routing a wire-hash-only entry
  through the never-agreed comparison, which reads the device's stale content as
  its own edit and pushes it over the peers' genuine one.
- **An upgraded record poisoned *and* edited does not resolve on its own** — the
  sub-case the trivial upgrade test misses: local body differs from every peer's,
  so the record stays quarantined; assert that running passes does **not** clear
  it, and that a fresh in-window local write does. Mutation-proved by asserting
  it clears after one pass, which is what an earlier draft promised — agreement
  needs a peer to advertise this device's current hash, the wire hash covers the
  timestamps, and a quarantined record is never uploaded, so the three rules
  close a cycle and the record waits for ever.
- **An upgraded record poisoned but unedited repairs immediately** — local body
  equals a peer's, so content never diverged; assert the verbatim branch runs
  without waiting. This is the `softDelete`-poisoned case and the common one.
- **Repair adopts the matching peer's timestamp, not the greatest** — peer B
  holds the pre-poison body, peer C edited it later and in-window; assert the
  repaired record takes B's `updatedAt` alongside B's body. Mutation-proved by
  taking the global maximum, which pairs B's content with C's clock, leaves the
  pair at equal `updatedAt` against C, and permanently blocks C's genuine edit
  behind a strict-`>` gate.
- **A no-fallback quarantined record's dependents are withheld too** — create an
  entity on a broken clock with no agreed hash, correct the clock, create a
  record citing it, and sync; assert the citing record is withheld until the
  entity is publishable. Mutation-proved by publishing it, after which a
  peer's batch fails at COMMIT on the cascading foreign key — the citing record
  is freshly stamped and not itself quarantined, so nothing else stops it.
- **No-fallback withholding reaches the second hop** — a program citing a dance
  citing a quarantined choreographer with no agreed hash; assert the program is
  withheld too. Mutation-proved by testing only direct citations, where the
  dance is withheld but not quarantined, so the program publishes and its peer's
  batch fails on the same foreign key the rule exists to protect.
- **A program citing a quarantined venue still publishes** — assert the venue
  exemption holds, that the receiving peer persists the dangling `venueId`
  verbatim (never nulls it) and reports it, and that the program applies with
  the rest of its content intact and its rebuilt wire hash equal to the peer's.
  Mutation-proved two ways: withhold the program, which costs a caller their set
  list because one venue has not arrived; or null the dangling reference on
  apply, which republishes a different body under the peer's unchanged
  `updatedAt` and produces a permanent equal-`updatedAt` conflict.
- **Withholding is scoped by whether the reference is a database FK** — assert
  `ProgramSlots.danceId` and `DanceLinks.targetDanceId` trigger withholding and
  `Programs.venueId` does not. Mutation-proved by scoping on `onDelete`
  semantics, which exempts both real edges, since every FK in this schema is
  `cascade` or `setNull` and none is `restrict`.
- **A never-agreed quarantined entity does not clear by syncing** — assert that
  repeated passes leave it and its dependents withheld, that only a fresh
  in-window local write clears it, and that the report names how many records it
  is holding back. Mutation-proved by asserting it self-clears on the pass after
  repair, which is what a draft claimed and which no pass can deliver for a
  record with no peer copy and no baseline.
- **A quarantined record is excluded from the steady-state merge table** — assert
  it is neither uploaded nor treated as a conflict while quarantined, and that
  repair is its only route back. Mutation-proved by leaving it in the table,
  where its poisoned `local.updatedAt` cannot be exceeded by any honest peer and
  the record freezes while appearing to participate.
- **An advertised fallback does not read as agreement** — a quarantined record
  whose manifest advertises the last agreed hash; assert the baseline does not
  advance when a peer echoes it. Mutation-proved by keying agreement on "the hash
  it published", which records this device's own fallback as agreement, populates
  a null body hash from the poisoned body, and lands the edited sub-case on the
  verbatim branch.
- **A quarantined record advertises its last agreed hash** — assert the manifest
  probes a hash peers can actually fetch before advertising it, that the
  poisoned blob is not uploaded, and that a fresh-attaching peer downloading a
  dance citing that entity commits successfully. If the fallback is missing at
  the store and locally, assert the root and its dependents are omitted and
  reported. Mutation-proved two ways: advertise the current hash, and the entry
  names a blob nobody holds; omit a usable fallback, and the peer's batch fails
  at COMMIT on the cascading foreign key.
- **A locally quarantined value is excluded from the union, not overwritten** —
  assert the local row survives arbitration and is handed to repair afterwards.
  Mutation-proved by letting the peer's value replace it, which discards a
  genuine local edit before any classifier runs.
- **A fresh attach quarantines and repairs before its union** — give a device an
  impossible timestamp and no baseline, and attach it; assert the record enters
  the union repaired, or is left out of it while quarantined. *(Replaced
  2026-12-22: this vector used to require repair after the baseline is written;
  documentation audit, question 8.)*
- **A quarantined record is not uploaded** — assert a locally quarantined record
  is absent from what the device publishes, including during a fresh attach.
  Mutation-proved by publishing it, after which "higher `updatedAt` wins" lets a
  value the device already knows is impossible beat a peer's genuine edit.
- **A create-then-edit before agreement is classified as edited** — create a
  record with a good clock, let peers accept it, then edit it while the clock is
  broken, all before a pass observes agreement; assert repair takes the
  differs-branch and the edit propagates. Mutation-proved by reading a missing
  baseline entry as agreement, which adopts the peers' older `updatedAt` and
  strands the newer content at an equal timestamp for ever.
- **An upgraded device recovers without inventing a baseline** — start from a
  device attached under the wire-hash-only scheme; assert the body hash is null
  after upgrade, that the missing-entry rule carries it, and that it populates on
  the first pass observing agreement. Mutation-proved by backfilling from current
  local content, which records every in-flight edit as agreed.
- **A poisoned `updatedAt` does not travel** — poison both fields on a deleting
  device, repair, and assert the blob peers receive carries neither.
  Mutation-proved by taking `max(local, peer + 1 tick)`: the poisoned value
  dominates the max, the record's clean tombstone then wins the existence
  decision, and the blob is applied wholesale — carrying the poison fleet-wide,
  where every honestly-stamped later edit loses until wall-clock time catches
  up.
- **One unacceptable peer does not veto a repair** — ten peers with acceptable
  values and one without; assert the record repairs against the ten.
- **A quarantined record cannot outrank an unacceptable peer value** — a peer
  whose own clock is wrong holds a value this device would reject; assert the
  repair excludes it rather than exceeding its own ceiling, and that the
  remaining divergence is reported. This is the stated residual, asserted rather
  than assumed away.
- **A repeated rejection is reported once per session** — run three passes
  against a peer still advertising the bad blob; assert one report, not three.
- **A tombstoned dance neither merges nor suppresses** — same title and identical
  choreography, one copy deleted: assert no silent merge, the deletion stands,
  and a *different* device's independently created live duplicate is untouched.
  The second half guards the property that dances have no `UNIQUE` key, so
  existence does not travel across UUIDs the way it does for choreographers.
- **The rule survives clock skew in both directions, end to end** — run the
  revival with the reviving device's clock set behind the deleting device's, and
  the deletion with the deleting device's clock behind a prior revival's. Assert
  the revival wins in the first and the deletion wins in the second, **through a
  full sync pass on a bystander device**, not by calling the comparison directly.
  Mutation-proved three ways, because each leaves the others passing: stamp
  `existenceAt` from a bare clock (fails one direction); stamp it causally on
  only one of the two transitions (fails the other); and re-add the existence
  test as a condition ANDed with `updatedAt` recency on the `same`/`changed` row
  rather than deciding before it — which passes a direct comparison test and
  still reverts the revival end to end. That last mutation is the one an
  implementer is most likely to write, and a test scoped to the comparison alone
  certifies it as correct.
- **A restore converges rather than diverging** — restore a backup taken before a
  record was deleted and synced away; assert the device fresh-attaches and ends
  agreeing with its peers that the record is deleted, rather than republishing it
  forever. Mutation-proved by leaving the baseline in place, which produces a
  permanent one-device divergence with no error.
- **`existenceAt` crosses a device boundary** — A un-deletes a record B tombstoned;
  assert the blob A publishes carries `existenceAt`, and that B, reading only that
  blob, revives its own copy. The gate is a cross-device rule, so it needs a test
  that actually crosses devices rather than asserting the outcome locally.
- **A later sync write does not erase a revival** — after A revives a record,
  reconcile an unrelated collision that rewrites one of its references, forcing
  `updatedAt` to advance and the blob to be re-uploaded. Assert `existenceAt` is
  unchanged and the record still out-ranks the tombstone. Mutation-proved by
  carrying the signal as a boolean `userInitiated` on the write, which the
  re-upload flips to false and the revival is lost — this is why the field is a
  timestamp.
- **A stale device's ordinary edit does not revive** — D edits a record it never
  learned was deleted; assert `existenceAt` is not advanced and the deletion applies
  on D. This is the sticky-deletion trade asserted rather than assumed, and its
  counterpart is the deliberate-revival test above.
- **Queuing a review item is idempotent** — run three passes over the same
  unresolved collision; assert one row, not three. Guards the unattended device
  that syncs for a week before anyone looks.
- **A queued pair is not resolved behind the user** — assert neither record is
  merged or dropped by a later pass while the item is pending.
- **Alias retention is content-bounded** — merge on A, let the store stay alive
  through A and B for longer than the TTL, then return C from a long absence
  still holding the losing id. Assert C's records resolve and no duplicate is
  re-inserted, because C's own manifest still listed the losing id and so kept
  the alias alive. Mutation-proved by pruning on the store's clock instead, which
  drops the alias while C still needs it. An earlier draft asserted a per-device
  watermark rule that no endpoint could satisfy; this asserts the rule that can
  actually be computed from the manifests each pass already fetches.
- **A pending-held row is advertised as a tombstone, never as live** — assert the
  holder's manifest carries the tombstone and its baseline entry is not advanced.
  Mutation-proved twice: publishing it live lets the deleting device download its
  own deletion back, and omitting it entirely breaks the fresh-attach case below.
- **Fresh attach stays referentially closed across a pending hold** — A holds a
  deletion pending and still advertises a dance citing the entity; a clean device
  F attaches. Assert F's batch commits and F does not land with a dance crediting
  a tombstone. This is the case that fails if the entity is withheld from the
  manifest, and the one fresh attach's own "no deletion processing" rule would
  otherwise skip.
- **Fresh attach resolves one id carrying conflicting content** — two peers
  advertise the same id with different hashes; assert the higher `updatedAt`
  wins. There is no baseline at fresh attach, so this rule has nothing else to
  fall back on.
- **Fresh attach against a deleter, a pending holder and a stale peer** — F
  attaches while B advertises a tombstone, A advertises the same tombstone from
  its pending hold, and D still advertises the entity live. Assert F applies the
  deletion, and that D's stale live copy does not revive it because its
  `existenceAt` still predates the tombstone's. The three-peer combination is the
  one the two other fresh-attach tests miss, and it is where the superseded
  "advertise nothing" model produced the opposite outcome. F has no baseline and
  no prior relationship with any peer, so this is also the test that proves the
  rule is evaluable from the blobs alone.
- **An epoch reset does not discard a pending deletion** — hold a deletion
  pending, force a `409`, and assert that after the fresh attach the entity is
  still deleted rather than republished live. Mutation-proved by clearing
  `pending_deletions` with the baseline, which resurrects it via "upload every
  local record".
- **A pending-held record is excluded from the merge table** — assert it is
  neither uploaded nor treated as a conflict while held, despite its published
  manifest hash differing from its baseline hash. Mutation-proved by feeding the
  published manifest hash into the merge comparison, which routes a stable hold
  to upload every pass.
- **A removed-then-returning device does not resurrect a merged row** — call
  `DELETE /v1/manifests/{deviceId}` for a dormant device, let the alias prune,
  then bring it back. Assert its unresolvable references are skipped and reported
  rather than re-inserting the merged-away duplicate or discarding the batch.
- **A live record never out-ranks an applied tombstone** — the same provenance
  gate as the pending case, asserted on the device that performed the deletion.
  Mutation-proved by letting the merge table's plain `updatedAt` comparison
  decide, which lets a third device's reconciliation undo the deletion.
- **Review items are keyed canonically** — queue the same collision from both
  sides, with the roles swapped; assert one row. Mutation-proved by keying on
  (local, incoming) order, which yields two.
- **A rename collision is not silently merged** — assert it reaches the review
  queue and that no `deviceLocal` field from either row is copied onto the other.
  This is the guard against blending two people's contact data.
- **The dance merge preserves uncompared scalars by recency** — two copies of a
  dance with identical choreography but different `walkthrough` and `rating`;
  assert the newer values survive rather than the tie-break survivor's.
- **Dance merge rewires `program_slots`** — build a program on the device whose
  duplicate loses the merge; assert the slot points at the survivor rather than
  `NULL`.
- **Soft delete does not leave live join rows** — soft-delete a tag, then assert
  it no longer appears on any dance. Mutation-proved by omitting the
  `deleted_at IS NULL` filter on the join read, which is the regression the
  cascade previously prevented.
- **Every read that resolves a soft-deletable parent id is enumerated** — the
  bullet above tests one join; this tests the *class*. The rule is stated in
  §3.1 as a property, and a property with no enumeration has no failure signal:
  a new read path that omits the filter compiles and passes. It has already
  decayed once, in shipped code — issue #1016, where
  `VenueRepository.externalIdToVenueId` resolved an archive re-import onto a
  tombstoned venue, so a program was written referencing a tombstone with no
  error, while `listAllIds` on the same class filtered correctly. #1018 fixed
  that read and changed nothing about the class, which
  `tools/ci/check_sync_invariants.py` (#1118) now checks, in the join shapes it
  recognises, for every table with a `deleted_at` column (sync-spec.md §9 names
  the shapes it does not see). Two things make
  that instructive: the correct behaviour was already present *in the sibling
  method*, and the write-time guard that would have caught it exists but is
  bypassed on the `knownVenueIds` fast path. Neither a reviewer reading the
  class nor one reading the guard would see it. Mutation-proved by dropping the
  predicate from any one enumerated read.
- **An entity a LIVE owner references cannot be tombstoned away** — a device
  still crediting a choreographer from a live dance keeps it live and
  re-publishes; assert no live dance is left citing a tombstone. Where the only
  surviving references are held by *tombstoned* owners the entity is tombstoned
  rather than erased (§3.1 retention, issue #1357), so a tombstoned dance
  legitimately cites a tombstoned choreographer — that pair is what makes the
  dance's restore able to recover the credit, and asserting it away would
  re-introduce the erasure.
- **Purge refuses to cascade off live records** — purge a tombstoned
  choreographer still credited by a live dance; assert the purge declines and the
  authorship survives.
- **Identity survives a rename** — renaming a choreographer on one device
  propagates as a field change rather than creating a second entity.
- **Tombstone purge versus resurrection** — delete, purge the tombstone, reattach
  a stale peer; assert the documented behaviour rather than an accident.
- **Allow-list bijection and no-device-local-on-the-wire**, both over real
  `encodeArchive`-shaped output. Never a hand-written key string.
- **Canonical JSON determinism** — integer/float form, absent-versus-null, key
  order. Two independently constructed identical records hash identically.
- **RFC 8785 conformance vectors**, run directly. Adopting a standard by
  reference is only worth anything if the test suite comes with it.
- **A fractional shareable value hashes identically on two encoders** — set
  `custom_field_values.value_num` to a value whose shortest round-trip form and
  naive `toString()` differ, and assert one hash. Mutation-proved by emitting
  `double.toString()`. This is the case that makes JCS load-bearing rather than
  decorative: a real, shareable, user-entered `double` that rides inline in the
  `dance` blob.
- **NFC/NFD titles converge** — ingest the same title in both forms and assert
  one hash and one record. Mutation-proved by skipping normalisation on ingest,
  which reproduces a permanent `changed`/`changed` between two devices whose
  screens show the identical string.
- **A locally-created NFD title uploads as NFC** — create it through the app's
  own edit path, never through sync, and assert the first upload's bytes.
  Mutation-proved by scoping normalisation to inbound values, which is what the
  spec said until round 31. This one is worth writing even though the bullet
  above looks like it covers it: that test ingests *both* forms through the sync
  path, so it passes against the mutation. Only a string that never crossed the
  wire distinguishes the two scopes.
- **A `shareable` string carrying an unpaired surrogate is rejected** — not
  repaired. Mutation-proved by substituting `U+FFFD`: the record then syncs and
  converges against any implementation that made the same choice, and diverges
  silently against one that threw or emitted WTF-8.
- **The surrogate check runs before encoding** — assert the rejection happens
  on the string. Mutation-proved by moving the check after `utf8.encode`, which
  passes against a naive assertion because the encode *succeeds*: Dart has
  already substituted `U+FFFD` by then. Assert the specific failure, not merely
  that something failed. This is the case where two devices agree on a hash
  while holding different strings, so no later pass repairs it.
- **A row written before the normalising build is NFC afterwards** — seed a row
  in NFD, run the upgrade, assert it is NFC. Mutation-proved by normalising only
  on write: a library nobody has edited since is untouched, and §6.2 step 4
  uploads it verbatim. Neither NFC/NFD test above catches this, because both
  create their fixture through a path the fix already covers.
- **The backfill does not move `updated_at`** — capture the stamp before and
  after. Mutation-proved by bumping it: every normalised row is then won by
  whichever device upgraded last, which is a conflict storm over rows nobody
  touched.
- **A colliding pair is detected before any write, not by catching the
  violation** — seed two rows whose names normalise to the same `UNIQUE` value
  and assert **both** are left in their stored form. Mutation-proved by
  try-and-catch: the first row writes successfully, because the second still
  holds its own un-normalised value and nothing occupies the target yet, so
  exactly one member is normalised and which one depends on row order.
- **A tombstone blocks, and the block is temporary** — seed a live row whose
  only colliding partner is soft-deleted, assert the live row is skipped, purge
  the tombstone, re-open, assert the live row is now NFC. Mutation-proved twice:
  by excluding soft-deleted rows from the grouping, which makes the write fail
  against an index that does not filter `deleted_at`; and by treating the skip
  as final, which leaves a live row blocked forever by a record the user cannot
  see, list or act on.
- **Editing a blocked row succeeds when the value is unchanged, and a rename
  onto a value another row holds is refused where the user can see it** — see
  "Two outcomes, not one" above. Mutation-proved twice: by applying the
  write-path normalisation rule unconditionally, which rejects the unchanged
  re-save to satisfy an internal invariant; and by taking the carve-out for
  every collision, which writes the row's **old** value back and records a skip
  for an edit that never happened.
- **A retry is judged against the live column, not the recorded group** — record
  a skipped pair, create a third row holding the target in NFC, rename one
  member, re-open. Mutation-proved by judging membership: the group is down to
  one, the retry writes, and it raises against the third row — reintroducing at
  retry time the failure the initial pass forbids.
- **A tag and a choreographer sharing a name are both normalised** —
  mutation-proved by grouping on the target value alone rather than `(table,
  column, target)`. Worse than the collision it emerges from: a cross-table
  collision never stops colliding, so retry can never repair it.
- **A restore re-runs the pass** — restore a library holding an un-normalised
  row after the pass completed. Mutation-proved twice: keep the marker across
  restore, and the row is never scanned; or revalidate the recorded entries
  instead of clearing the marker, and nothing discovers a row that is in no
  entry.
- **A recorded mutually-colliding pair survives re-open still whole** —
  mutation-proved in both directions, because the two halves of the retry test
  fail oppositely: test live occupancy alone and neither member occupies the
  target, so the first row reached is written and the pair is split along an
  unspecified iteration order; test recorded-row grouping alone and a pair whose
  survivor was later renamed reads as a singleton, so the retry writes it into a
  third row that took the target in the meantime.
- **A crash between the pass's commit and its derived rebuild still leaves
  search matching the repaired rows** — mutation-proved twice: write the
  completion marker inside the mutation transaction, and the indexes hold
  pre-normalisation text forever, because every later pass writes nothing and
  a pass that wrote nothing must not rebuild; or omit the durable rebuild-owed
  flag, and the re-run's own rescan finds nothing left to rewrite and concludes
  no rebuild is owed.
- **No primary key enters the live in-scope set** — mutation-proved by deriving
  it as string ∩ `shareable` with no identity exclusion: `_key` is `shareable`,
  so every id column joins the scan and `settings.key` is renamed rather than
  repaired. The vector must assert the derived set, because a ratchet shaped
  like the classification coverage test passes this mutation unchanged.
- **A retry that rebuilds leaves no rebuild owed** — mutation-proved by clearing
  the flag alongside the completion marker, which retry never writes, so the
  next open performs a second whole-library rebuild nobody owed.
- **A crash between a *retry* write and its rebuild leaves search matching that
  row** — mutation-proved by setting the rebuild-owed flag only on the one-time
  pass: retry repairs a row, dies before the rebuild, and its next rescan finds
  nothing left to write and is forbidden from rebuilding.
- **The rebuild-owed flag is the key the generic pre-check reads** —
  mutation-proved by using a flag private to the pass, which nothing else
  consults, so the owed rebuild is never performed by anyone.
- **A column reclassified out of `shareable` and back in re-runs the pass** —
  mutation-proved by testing containment rather than inequality: the removal
  contracts nothing, the re-entry is contained, and rows that accrued NFD while
  out of scope are never scanned.
- **A newly `shareable` column enters the live in-scope set with no list
  edited** — mutation-proved by hand-enumerating the string columns, which
  disables the widening comparison at its input rather than at its logic.
- **A reclassified column re-runs the pass, with no migration involved** —
  mutation-proved by gating the re-run on a migration hook, which never fires,
  because changing a field's egress class is an edit to a map entry rather than
  a schema change.
- **Both writers of `normalisation_skips` spell `(table, column)` identically**
  — mutation-proved by giving the write-path carve-out the Dart accessor name
  while the pass uses the registry's snake_case form: entries for one column
  never group, the retry test stops correlating them, and nothing anywhere
  raises.
- **The retirement check reads through a lookup unfiltered by `deleted_at`** —
  mutation-proved by using the existing `getById` in any of the three
  repositories, which filters, so a tombstoned row is indistinguishable from a
  deleted one and an owed repair is dropped with no error raised anywhere.
- **A row recorded twice across an interrupted pass is still repairable** —
  mutation-proved by inserting rather than upserting: the duplicate satisfies
  the retry test against its own twin and the row is blocked forever for a
  collision that never existed.
- **Widening the set of `shareable` columns re-runs the pass** —
  mutation-proved by reclassifying a column and leaving the completion marker
  standing, after which its rows are never judged, never recorded, and repaired
  only if a user happens to rewrite each one by hand.
- **An entry whose row was hard-deleted is retired; one whose row was
  soft-deleted is not** — mutation-proved by retiring on soft delete, which
  drops a repair that is still owed because the tombstone still occupies the
  key, and by retiring on neither, which leaves entries accumulating behind an
  ordinary import undo with nothing for retry to recompute from.
- **`normalisation_skips` survives an epoch reset and a detach** —
  mutation-proved by clearing it with the baseline as `id_aliases` and
  `review_queue` do, which drops every owed repair on the next `409` while the
  marker still asserts the scan completed.
- **The pass does not rewrite `settings.key`** — mutation-proved by taking
  "every `shareable` string column" literally: the settings record is renamed
  rather than repaired. Inert today, since settings keys are ASCII constants,
  which is why the test matters more than the current behaviour.
- **An operation claiming I1's exception is proved over two databases, not two
  runs** — run it against a database where its cross-row dependency fires and
  one where it does not. Mutation-proved by asserting only the same-database
  property: it is satisfied by any deterministic operation, including one that
  reads every other row, so a deterministic sibling read whose result differs
  between devices passes unchanged. This is the hole §4.1's collision skip went
  through while its justifying sentence claimed the pass read nothing outside
  the row.
- **A record that would need NaN or ±Infinity is rejected** — not coerced to
  `null` or `0`. Mutation-proved by coercing: the record then syncs, silently
  carrying a value the user never entered, and still fails to converge.
- **A redirect to a foreign origin is refused and never sent the sync ID** — assert
  both halves: the request fails, *and* no request bearing `Authorization` was
  issued to the other host. Mutation-proved by validating only scheme, userinfo
  and port, which is what the spec required until round 31: an https `302` to an
  attacker's host on port 443 with no userinfo passes every one of those checks
  and takes the sync ID with it. Asserting only that the download failed would
  pass against the mutation, because the ID is sent before the failure.
- **Hostile peer blob** — the `ArgumentError` case; a malformed date rejects one
  record and does not abort the batch or escape the isolate.
- **An unmanifested blob survives collection** — upload a blob, have a *second*
  device `PUT` its manifest before the first publishes, then assert the blob is
  still fetchable. Mutation-proved by collecting every unreferenced blob
  regardless of age. A single-device version of this test cannot fail, because
  nothing triggers GC in the window.
- **`DELETE /v1/store` removes grace-protected blobs** — upload a blob, do not
  manifest it, wipe the store, assert nothing remains and the quota reads zero.
  Mutation-proved by applying the age bound to the wipe, which leaves the user's
  only immediate quota remedy silently ineffective.
- **A repeat blob `PUT` does not renew the grace window** — `PUT` an
  unreferenced blob, advance past 24 hours while re-`PUT`ting it each pass, and
  assert it is collected. Mutation-proved by refreshing `uploaded_at` on the
  no-op path, which makes the grace window bound nothing: a client that
  re-uploads the same never-manifested blob every pass keeps it forever. The
  no-op rule says the server must not overwrite the stored *bytes*, and
  `uploaded_at` is not bytes — the fix and the column it depends on landed in
  the same pass, and their interaction went unstated.
- **A wiped store is detected as wiped** — `DELETE /v1/store`, recreate, and
  assert a peer holding the old baseline fresh-attaches. Mutation-proved by
  deriving the epoch from the `id_key` so re-creation reproduces it; the peer
  then syncs happily against a store with no content and treats the absence as
  deletions.
- **A blob `GET` that 404s does not delete** — serve a manifest naming a hash
  the store lacks; assert the record is skipped and reported, the baseline does
  not advance, and nothing local is removed.
- **A weak-but-structurally-valid sync ID is accepted by the server** — the
  guard against re-implementing the strength estimator server-side, where a
  disagreement with the client is a lockout rather than a rejection.
- **Client and server derive one `id_key` from one typed ID** — feed the same ID
  with differing leading whitespace and in NFD, and assert a single store.
  Mutation-proved by normalising on the client only. This is the nastiest
  failure in the HTTP contract because it produces *no error*: the second device
  is accepted, gets a real store that happens to be empty, and reports a
  successful sync of nothing. Every other ID disagreement surfaces as a `403`.

## Resolved since first draft

Recorded so the reasoning is not re-litigated.

| Question | Ruling |
| --- | --- |
| Settings merge granularity | Per-key blobs, plus an `updated_at` column on `settings` in **the sync migration**, stamping existing rows at migration time. |
| Entropy floor | Format fixed at **four hyphen-separated words**, enforced on both sides; strength scored against a reference **~2⁴⁰** over the *normalised* ID, **advisory everywhere — it warns and never blocks**. |
| Imported dances | **Full sync.** Reference-and-refetch demoted to a revisit trigger. *Exclude imported dances* ships in v1. |
| Operator visibility | Opaque by design, with a **logged break-glass path** for abuse, disclosed in the privacy policy. |
| `programs.venue` label | Stays `shareable` — a label the user typed, and a program is meaningless without it. |
| "Sync now" | The same pass as an automatic trigger. (A separate full re-verify behind a long-press or Settings action was designed but is not built, #1432.) |
| Metered connections | *Sync only on Wi-Fi*, default on; a manual attempt sends nothing and names the setting. |
| Quota exhaustion | An "almost full" warning from the store's `quota` at 80%, with the exclude-imports toggle inline; a `507` is surfaced with the toggle in its advice. (The size breakdown by category first decided here is not built.) |
| Naming | **Athenaeum** — the earlier "Athanaeum" was a typo; DNS corrected and verified. |
| Default state | **Off on every installation.** Opt-in only; an unconfigured app makes no sync network call at all. Device Sync gets its own top-level Settings blade. |
| Access log | **Separate database**, holding a derived sync-ID key and a timestamp. Separate so reaping a store cannot destroy evidence of access to it. |
| Identifier derivation | **`HMAC-SHA256(pepper, syncID)`**, server-side only — a bare hash is brute-forceable at ~2⁴⁰, and a chosen ID may sit below it. It needs no client-side change. |
| Access-log retention | Derived storage path **nulled at 30 days**, timestamp retained — the store-linked part expires, the aggregate survives. |

### The settings migration has a one-time ordering effect

Each device stamps `updated_at` at *its own* migration time, so the device that
upgrades last carries the newest settings and wins every settings conflict on the
first sync afterwards. Deterministic, one-time, and recoverable by re-setting a
preference — but it is a real effect and should not be discovered in the field.

An alternative was considered and rejected: stamping a fixed sentinel so all
devices agree. That makes every settings row tie, leaving the conflict rule with
no discriminator at all, which is worse.

## Recorded limitations and operational prerequisites

Held here rather than in issues while the design was under review. **ADR-004 is
now `Accepted`**, so the bar these were held behind is gone and they become
issues as the implementation units that own them are filed. The operational
prerequisites say which of them have since been met.

### Dance dedupe runs only at fresh attach, so a dance can fork permanently

Content-based dance dedupe is an attach-time pass. Steady-state sync has no
per-record dedupe: it only revalidates already-queued ambiguity pairs, so two
dances that become identical *after* attach — or a device attaching later that
merges a pair a third device already merged differently — stay forked with no
mechanism to reconcile them afterwards. That targeted refresh does not discover
new pairs or scan the full library.

This is materially worse than the disclosed venue and published-source
duplication, and the difference is worth stating: those two kinds never had an
identity claim, so two rows are simply two rows. Dances do have one, but only
sometimes — the tie-break gives a *deterministic* survivor for any pair that is
compared, and nothing guarantees every pair is compared. The gap is in coverage,
not in the rule.

Not fixed here because a steady-state content dedupe pass is a different piece of
machinery from the merge, with its own cost at 11,500 records, and inventing it
inside a design that cannot yet be tested would be speculative. Recorded so it is
a known limitation rather than a surprise.

### Simultaneous rename into the same name does not deadlock — checked

Recorded because it looks like it should, and the question keeps recurring.

If A renames X → "Bob" while B simultaneously renames Y → "Bob", one of two
things is true. If both devices already know both entities, the **local** `UNIQUE`
constraint rejects the second rename before sync is involved at all — the app
will not let a user create the collision in the first place. If they do not
both know both entities, the rename arrives as an ordinary reconciliation and
the tie-break settles it symmetrically.

There is no third case, so no deadlock. Stated here as answered rather than
left for each reader to re-derive.

### Pepper rotation is impossible for inactive stores, as specified

Storage keys are `HMAC-SHA256(pepper, syncID)` and the server retains **only the
derived key** — plaintext sync IDs are deliberately not stored. So re-deriving a
key under a new pepper needs an input the server does not have:

- **Active stores** can be re-keyed lazily: the next request supplies the
  plaintext, so the new key can be computed then.
- **Inactive stores can never be re-keyed.** There is no input until a client
  returns, and if none does the entry is orphaned.

That leaves a bad choice at rotation: keep the old pepper and preserve whatever
exposure prompted the rotation, or drop it and make those stores permanently
unreachable.

Proposed resolution — **versioned peppers with lazy re-keying**: store a pepper
version beside each derived key; hold predecessors while still referenced;
re-derive on the store's next request; drop a version once unreferenced. Orphans are
bounded by the ordinary 30-day disuse TTL rather than being indefinite, though a
forced-reset path is still needed for a pepper that must be retired faster than
that.

Rejected: never rotating (not a plan — a secret leaks eventually); storing
plaintext IDs so any pepper can re-derive (defeats the purpose); forcing every
store to re-attach (correct but user-hostile — every device does a fresh attach
with a dedupe review, for an operational event they did not cause).

### Operational prerequisites — real before shipping, not before deciding

- **`422` has nowhere to be loud.** The design calls it a loud failure; on the
  client it surfaces, on the server nothing pages anyone. If a client bug starts
  pushing venue addresses, that is the event we most want to know about within
  minutes. Also worth alerting: `409` rate (clients re-attaching means something
  reset), sweeper failure (the retention promise silently stops being kept),
  quota exhaustion, and a `422` rate hitting *everything at once* — the signature
  of a codec change breaking the allow-list mapping. **Partly met:** the server
  alerts on quota exhaustion, capacity exhaustion and sweeper failure, but not on
  a `422` or `409` rate. The maintainer accepted going without an alert for
  refused uploads on 22 December 2026 (documentation audit, question 14).
- **The retention guarantee has no proof.** "Nothing survives 30 days of disuse"
  is prose, and this repository's position is that prose does not hold. It needs
  a test that the sweeper reaps and an assertion that it ran. **Met:**
  `server/test/athenaeum_store_test.dart` tests the reap, and W16 showed it on the
  running server (`.github/tracking/adr-004/evidence/W16.md`). A sweep that fails
  raises an alert; one that never runs does not.
- **Break-glass authorisation is undefined**, and the log is bypassable: content
  sits in ordinary SQLite and filesystem storage, so an operator can read a store
  without the instrumented path and can then edit the log. Append-only or
  independently-administered storage would make the record meaningful rather than
  advisory. **Partly met:** the authorisation process is in
  `docs/dev/athenaeum-operations.md`; the log can still be bypassed.
- **Boot invariants.** A server started with no pepper must **refuse to boot**,
  not default to empty — an empty pepper reduces every derived key to a bare
  hash, which is the weakness the pepper exists to remove. Version skew should
  also be detectable, since a server older than its clients now rejects valid
  uploads by design and would otherwise present as mysterious `422`s. **Met** for
  the pepper: the server refuses to start with one missing or shorter than 32
  bytes. Skew is reduced by order instead: the release workflow holds the mobile
  uploads, the published release and the update manifest until the hosted server
  is deployed. Self-hosters upgrade themselves.
- **Lost-ID support has no answer.** "No recovery, no revocation" is honestly
  stated, but *"I lost my ID"* and *"my dances vanished after five weeks"* are
  predictable inbound. The second is not a fault at all — it is the disuse TTL
  working — and it will read as data loss. **Met:**
  `docs/dev/athenaeum-operations.md` has the operator's answer and the user guide's
  FAQ and Device Sync page have the user's.

### Sanitising on write, and the transform that must never run on receive

A Copilot review found that the archive decoder sanitises text on the way in
while the archive encoder and every local write path do not, so the same
characters that are stripped from an imported dance survive when typed into the
editor. That was verified against the tree at the time: `sanitizeImportedText`
had no caller under `storage/` or `app/lib/`, and `DanceRepository._upsert` did
not invoke it.

**That gap is now closed in `main`, and #1137 corrected the composition order
used by the closure.** `normalizeShareableText` (`storage/shareable_text.dart`)
now applies `NFC(sanitizeImportedText(value))`. The regression vector `e` +
`U+200B` + `U+0301` therefore becomes `U+00E9`, rather than the decomposed
`U+0065 U+0301` produced by the former NFC-first implementation. The repair
backfill is algorithm-versioned so rows written by the former implementation
are scanned again.

Under sync that inconsistency stops being cosmetic. A zero-width space pasted
from a web page produces a record whose hash differs from the one a peer
computes over the same *visible* text; §6.3 step 9 advances a baseline only
where a peer's manifest carries this device's current hash, so **neither**
baseline advances, and the resulting `changed`/`changed` carries an equal
`updatedAt` because the receiver copies the envelope stamp. §6.3 does not resolve
such a tie on its own: both devices ask the user to choose between two versions
that look identical.

**Maintainer's ruling: run the sanitiser on all shareable text**, on write, not
only on the columns sync serialises. The alternative — reject on send and skip
on receive — matches this design's skip-and-report stance elsewhere, but the
report it produces is unactionable, because the offending characters are
invisible and the message would name a title that looks entirely normal.

Two things fell out of specifying it that the ruling did not have to state.

The first is that **no per-column line-break policy is needed**, which is what
made the wide scope cheap. `allowLineBreaks` gates exactly three code points —
tab, LF and CR — and every other class the sanitiser removes is stripped
unconditionally. Running it with line breaks permitted therefore removes
precisely the characters that threaten hash stability and touches no legitimate
structure, so the rule needs no notes-versus-title distinction, no new registry
axis, and no maintained enumeration of multi-line columns. A registry axis was
the tempting move and would have been wrong twice over: it overloads a privacy
classification with an editor concern, and it churns a generated document to
answer a question the privacy boundary does not ask.

The second is that **the receiver must not be where this is fixed**, and the
receiver is exactly where the existing code does it. The archive decoder is
sound precisely because an archive has no manifest and no baseline; port that
shape to the sync apply path and it becomes the bug. What keeps the inbound call
harmless is not a carve-out but the write path plus the one-time pass: a
conforming sender has already sanitised, so the transform returns its input
unchanged. That is the same argument §4.1 makes for NFC, and it is why the two
transforms share one unit, one choke point and one backfill rather than being
specified twice.

**Sharing one backfill made their order load-bearing, and the first draft never
said what it was.** A later review round found the two do not commute. `e` +
`U+200B` + `U+0301` is already NFC — the zero-width space keeps the combining
acute from composing — so normalising first and sanitising second leaves `e` +
`U+0301`: decomposed text produced *by* the pass whose purpose was to compose
it. Sanitising first yields `U+00E9`. The spec now fixes the composition as
`NFC(sanitizeImportedText(s))` and derives collision targets from it. The lesson
outlives the pair: two transforms specified as "the same rule, applied together"
need their order pinned where they are composed, because each is correct alone
and the defect exists only in the composition — so no single-transform test can
see it.

**The same round found the settings half has a collision after all.** The
previous round had reasoned that it could not: a settings value is JSON inside
one column under no `UNIQUE` constraint, so normalising a string inside it
cannot collide with a sibling row. True, and beside the point. Because object
keys are normalised along with values, a map holding both `é` and `e` + `U+0301`
— two keys a user can type as a custom dialect, theme or shorthand name — has
one key afterwards, and the losing entry is gone with nothing recorded. The
correction was to ask what a collision *is* in each half rather than whether the
row half's mechanism reaches: the unit of collision is the row on one side and
the object key on the other, and only the second question exposes the gap.

**The import path's decode-side sanitisation stays.** It guards untrusted
external input, which is #444's and #611's concern and a different path from
sync apply; removing it because a write-path rule now exists would retire a
protection on the strength of an unrelated fix.

#### The dependency-graph checker has now been blind three times

The plan states that a unit's **Inherits** and **Unblocks** fields *together*
are the authoritative dependency graph, and the mermaid picture is a reading
aid. Three defect classes have hidden in that arrangement, and each was
invisible to the check written after the previous one:

1. **A drawn edge nobody declared.** The first check computed this, so it
   caught the first instance.
2. **A declared edge nobody drew.** The check was one-directional, so it was
   *structurally incapable* of seeing this — which is how a `W6 --> W8` arrow
   survived beside a card that said `W7 --> W8`. Writing the reverse direction
   found three more instances immediately, two of them created by my own fixes
   in the rounds between.
3. **The two authoritative fields disagreeing with each other.** The check
   unions them into one declared-edge set before comparing against the picture,
   so `W5 Unblocks: W6, W8, W13` and `W10 Inherits: … W5` are consistent with
   the drawing and contradict each other. A review found this; the checker
   reported PASS.

The general shape is that a consistency check is written from the picture the
author already has of the artefact, so it inherits that picture's blind spots.
The fix for each round's defect was a new *direction* of comparison, never a
stricter version of the existing one — and each direction had to be proved by
mutation, because a direction that is merely absent looks exactly like a
direction that is clean.

Two wrinkles are worth recording because they are where a naive extractor goes
wrong. `Unblocks everything` (W0) and `Unblocks nothing` (W17) are wildcards,
not omissions, so a symmetry check that does not special-case them reports
three false positives on a correct document. And W17's field originally carried
its justifying prose inside the bullet, naming W6 while *denying* that W6
depends on it — so the extractor manufactured the exact edge the sentence
existed to disclaim. That is the same rule this design already recorded for W1
and W10: **a field that is authoritative for a machine-checked property must
contain only the property**, with the reasoning in the paragraph beneath it.

The picture carries one arrow that is deliberately not a dependency,
`W17 -.constrains.-> W6`. A ratchet binds what W6 may do without gating when
W6 starts, and the legend now says so; the previous round's description of
dotted arrows as narrow *dependencies* was written without checking all three
against it.

#### A fix and the clause that places it are two different artefacts

The baseline-absence guard added in this round was correct, and the reasoning
printed beside it was correct. What was wrong was the sentence justifying
**where** it went. §6.6 introduced it with "this is the one existence decision
that needs it, because creation is the one existence write exempt from the
causal floor". The second half is true of every record kind. The first half is
false, and false *because* §6.6 opens by excluding settings from its own scope
— so the clause contained its own refutation two sentences apart.

Settings existence therefore routed to §6.4, which had no guard at all. That is
not an exotic corner: §4.4 makes a settings key its own record id, so reaching
it needs no UUID collision, no third device and no clock skew. It is the
*easiest* path to the defect, not the hardest.

This design has already recorded that an elaboration can be wrong where the
decision is right. A scoping clause is the sharper case, because it is not
elaboration: it decides which callers the rule reaches, which makes it
executable text. It gets written last, in the register of a summary, and it is
read as a restatement of the fix rather than as new work. The check is to take
the scoping sentence alone, enumerate the paths that reach the rule, and
confirm each is either covered or deliberately excluded.

#### The fix for one finding created the next one, one section away

Placing that guard on §6.4 was right, and it would have broken fresh attach.
§6.2 step 5 routes attach-time existence decisions through §6.4, and an
attaching device has **no baseline** — so the guard's condition holds for every
record and the rule degenerates into *never apply a tombstone*. That is
precisely the resurrection defect §6.2 step 5 had already been rewritten to
remove.

No review said so. It surfaced from the only question that finds this class:
**which callers reach the rule I just changed, and what is true of them that
was not true of the caller I had in mind?** The answer named the one caller for
which the guard's premise is vacuous.

Both halves are now explicit — the exclusion in §6.4 and the matching clause in
§6.2 step 5 — with the trade stated rather than implied: unbounded resurrection
is refused, bounded loss is accepted.

#### A scan that counts a name cannot fail in the state it detects

The plan's contract-6 scan asserted that `normalizeTitle` "has exactly one
definition". The drift it exists to catch arrives as a **second implementation
under a different name** — `_normalizeTitleForSync` — at which point the number
of definitions called `normalizeTitle` is still one and the scan is still
green. It is green in exactly the state it was written to detect.

The contract-5 scan beside it does not have this defect: it binds the *call
path*, asserting every sync call site reaches the shared definition by import.
The two were written in the same commit and only one got the property, which is
the useful detail — proximity to a correct example is not inheritance of it.

The scan now asserts that `normalizeTitle` is the only title-normalising
definition **and** that every sync call site reaches it, and it forbids the
name-counting form explicitly. The repository-wide rule is already *prove a
guard test can fail*; the specific trap is that a name is the easiest thing to
count and almost never the property being relied on.

#### "Encode only when necessary" makes the receiver guess

§8 permits sync IDs containing code points that cannot travel in the `Bearer`
scheme: RFC 6750's `b64token` grammar is ASCII-only, and `dart:io` raises
before the socket is touched rather than sending them. The ruling was to keep
non-ASCII IDs and encode the ID as base64url of the normalised UTF-8
bytes.

The part the ruling did not have to state, and the part that makes it work, is
that the encoding is **unconditional**. A server receiving `Y2FmZQ` under a
conditional rule cannot distinguish the encoding of `cafe` from the literal
ASCII ID `Y2FmZQ`, and both are legal under §8. Either guess makes some pair of
users share a store or splits one user across two — the one-typed-ID-two-stores
failure §5.1 already exists to warn about.

The general form: a transform applied "only when needed" moves the question of
whether it was applied onto the receiver, who has strictly less information
than the sender. Where the receiver cannot recover that bit, the transform must
be total. The cost is one wire format nobody can read by eye; the alternative
is a silent, permanent partition of two users' data.

The entry **A grep that finds nothing is an exclusion, and needs its
population** has moved to [design-review.md](../dev/design-review.md), under
**Findings from the Device Sync design review**.

#### The strength floor is advisory, and my asymmetry argument was half-right

**Maintainer's ruling: the sync-ID strength score warns and never blocks.** The
structural four-word rule still rejects `isaac-banner-dances` on both sides;
strength is the chooser's risk, and it is bounded by the size of the space
alone. §5.4's limits do not bound it — that premise was corrected later, and the
ruling was put a third time on the corrected arithmetic and kept.

The interesting part is *why* the earlier design was wrong, because I had
already reasoned about this and reached half the answer. The server-readiness
round moved the floor from the server to the client, on the argument that a
server marginally stricter than the client locks a user out of a store their own
ID addresses. That argument is correct and **applies unchanged to the client**:
joining a store means typing an ID that already exists, so a newer client with a
stricter estimator locks the user out exactly as the server would. I corrected
one half of an asymmetry and left the other half standing *and now
load-bearing* — the round-44 lesson about checking the survivor, recurring
against my own call rather than a reviewer's.

Two alternatives were considered and rejected, both recorded here because each
looks reasonable until one detail is checked:

- **Block at creation, warn at join.** When this was ruled there was no creation
  endpoint to hang it on: `GET /v1/store` created the store if absent, so
  "joining" a never-used weak ID *was* creating it and the server could not tell
  the two apart. **That objection has since expired.** The §5.2 split gives
  creation its own call, so the point of choice now exists and a server-side
  floor is buildable. The question was put to the maintainer again on that basis
  and the advisory score was re-affirmed, so this alternative is now declined
  rather than unavailable — a distinction worth keeping, because the next reader
  will find the original reason false and should not read that as the ruling
  having lapsed.
- **Block everywhere, plus a compatibility rule pinning the estimator and its
  version.** This buys a version-negotiation mechanism the design does not have,
  and closes the lockout only until either side upgrades.

**The consequence that must not be lost is the enumeration bound.** §8's
arithmetic previously rested on every ID clearing ~2⁴⁰, and then on §5.4's
failure budget bounding an attacker at ~2²⁹ guesses a year. **Both premises
failed, in that order**, and the second failure is the instructive one: the
budget must keep serving requests that resolve while it is saturated, or any
attacker buys a total outage for a thousand requests a minute — and that rule
makes a `429` as informative as a `404`. A refused guess is an answered guess.
The bound now rests on entropy alone, which is sufficient for the generated
identifier by a factor of 2¹² — 4,096, about 3.6 decimal orders of magnitude —
and insufficient for a self-chosen one,
and the design says so in expected findings per year. The HMAC-versus-bare-hash
argument moves the
other way and is now *stronger*: a chosen ID may sit below 2⁴⁰, which makes the
derived identifier the only thing between a leaked database and a working
sync ID.

The score is also now computed over the **normalised** ID. Scoring the raw
string was the same bug in miniature — it credits case and Unicode distinctions
that normalisation collapses before the HMAC, so it reports a strength the
ID does not have, and the section defining the normalisation sat four
paragraphs below the sentence ignoring it.

#### Reusing a path across incarnations is a race a database cannot close

Blobs were addressed as `<idKey>/blobs/<hash>`, and `idKey` is
`HMAC-SHA256(pepper, syncID)` over an ID that never changes — so every
incarnation of a store reused the same physical paths. Store creation was
specified as an atomic upsert, which is atomic *in the database* and says
nothing about the filesystem: a wipe or a sweep still walking the old subtree
can delete blobs uploaded into the successor it never knew was created.

The interleaving needed no invention. The specification already listed "the next
`GET` after `DELETE /v1/store`" and "the next `GET` after the sweep reaped the
store" as ordinary epoch-minting triggers, so the sequence was anticipated and
only the overlap was not.

Namespacing content by epoch removes the race by construction instead of by
ordering, which is what preserves the server's central claim of taking no locks
and serialising nothing. Per-store serialisation was the alternative and it
contradicts that claim directly. Nothing is lost: an epoch reset forces every
device to fresh-attach and re-upload, so a blob under a superseded epoch has no
reader, and reclaiming that subtree is an unordered job that cannot touch live
content. **The general form is that atomicity in one store does not extend to a
second store the same operation touches** — the same shape as this design's
earlier GC defect, where publication was non-atomic by deliberate design and the
collector was written as though it were not.

#### An ADR promise that never reached the spec is owned by nobody

The user-visible obligations now cover sharing not being collaboration, no
recovery or revocation, sync not being backup, an approaching-expiry warning,
the explicit create-or-connect choice, and confirmation before replacing a
previously used missing collection. Earlier review found the first group only in
ADR-004, where no implementation unit owned them; they now live in normative
§6.14 and W13.

This is the third instance of one structural fact: **the ownership ratchet maps
specification sections to units**, so an ADR promise with no specification
section is invisible to it by construction, and the plan's claim that every
implementable section is owned stays true while meaning less than it appears to.
The two previous instances were ruled and fixed individually; recording it a
third time is the point at which it stops being three incidents and becomes the
known cost of that ratchet's shape. Until the ADR is itself walked, the check is
manual: enumerate the ADR's user-visible promises and confirm each has a
section.

#### A design document goes stale in the direction nobody is watching

Three of this design's own repair issues were implemented and merged while the
design was still in review — #1115, #1118 and #1119, closing #1109, #1110 and
#1111. Every status statement in the ADR, the roadmap and the plan still said
that nothing beyond the schema migration had shipped, and each was written by
someone watching the *design* change, not the tree.

The failure mode is specific and worth naming: a plan that under-reports what
exists schedules the creation of artefacts that are already there, and the
error surfaces as a merge conflict months later rather than as a review
comment. W18's card asked for a `createTable` for a table that ships in schema
v29.

**And the shipped table had a column the spec forbids.** §3.2 holds that
`normalisation_skips` stores "no name, only the address of a row", because
retry re-derives the target from the live column. Schema v29 added
`target_value`, and `choreographer_repository.dart` populated it with
`targetValue: name` — a value the registry classifies elsewhere as
`DpvTerm.name` / `DataSubject.thirdParty`. In `normalisation_skips` the same
value was classified `nonPersonal` / `none`, noted as "local collision-repair
bookkeeping". Filed as #1123 and **fixed on `main` by #1124**, which dropped
the column in schema v30 rather than reclassifying it, resolving the contract
violation and the misclassification together. The account is kept in the past
tense because the lesson below is about how it went unnoticed, which the repair
does not change.

**The classification ratchet was green throughout, and correctly so.** It
asserts every persisted field *has* an entry, not that the entry is *right*.
Presence is mechanisable; the subject axis is a judgement. This is the
strongest argument yet for the standing instruction to record *why* in the
`note` — the note here describes the table the value sits in rather than the
value itself, and that substitution is the visible tell of a classification
derived from context instead of from content. A third party's name does not
stop being a third party's name because it was copied into a bookkeeping table.

Both defects landed in the same PR, and both are of the same family as the
composition-order defect recorded above: **the implementation was merged
against a contract that was still being written**, so nothing was available to
check it against. The plan now records the corrective delta explicitly rather
than absorbing it, because a reconciliation described as a build is a
reconciliation that will be estimated as one.

##### The tenth review round: a bound that named a counter nothing reached

> **A rate limit bounds an attack only if the attacker's request is one the
> limit counts.** Name the exact outcome a hostile request produces, and check
> that outcome is on the counter. §8 rested its enumeration arithmetic on the
> server-wide *failed-authentication* limit for twenty-odd rounds. But `401`
> was defined, in this same document's status table, as *malformed or missing
> credential* — a structural check. A guesser sends a perfectly well-formed
> four-word ID. It never produced a `401`, so it was never counted, and the
> figure the section published was arithmetic over a counter the attack did
> not touch.

The review found one half of this. Verifying it found two more, and the pair
is what makes it worth recording. `GET /v1/store` **created the store when
absent**, so a wrong guess returned `200` — distinguishable from a hit only by
an empty device list and zero quota, a shape named in three other places in
the specification. And every store-scoped path answered `404` for an unknown
store, so `GET /v1/manifests/{anything}` probed for free: no store created, no
storage consumed, no counter touched. The section also cited “the global cap
on store creation” as a second bound; that cap was specified nowhere, and the
sentence citing it was its only mention in the document.

**The structural point is that this was not a typo.** The property the round-8
strength ruling rested on — the server cannot distinguish creating from
joining — is the *same* property that made guessing free. One fact was
load-bearing in two places, cited as a reason in one and never examined as a
risk in the other. A fact used as a justification tends to be read only in the
direction that supports the conclusion it was recruited for.

The maintainer chose to split creation onto `POST /v1/store` rather than add
an unknown-store budget preserving the old arithmetic, or accept and document
the exposure. I had recommended the budget, on the grounds that it changed no
client behaviour; the split is the better answer because it removes the oracle
instead of pricing it, and because it makes every failure to resolve a store a
*counted* event, which is the property the bound needed all along.

**The split then destroyed a leg of an earlier ruling, and the second-order
lesson is there.** Round 8 declined a server-side strength floor partly
because “the point of choice” was not locatable; `POST /v1/store` is exactly
that point. The maintainer re-affirmed the advisory score anyway, so the rule
is unchanged — but the *reason* recorded beside it had become false, and a
rejected alternative whose stated objection has expired reads to the next
person as a ruling that has lapsed. Both the specification and this document
now say that the objection expired and the ruling was re-affirmed regardless.
**When a change removes a premise, the rulings that cited that premise need
re-derivation even when their conclusions survive intact** — a conclusion that
outlives its argument is the kind nobody re-checks.

Four of the round's other findings were the previous round's shape recurring:
a status correction that reached §1 and not the checkpoint table or the four
unit cards restating the same fact. That is the seventh time in this series.
The durable form remains **a fix is not landed until it is landed in every
document, and every section of every document, that states the claim** — and
the sections that restate a fact are rarely the ones that cite it, so grepping
the citation finds the wrong set.

##### A sweep reporting "each judged in context" is an exclusion claim

> A sweep that ends "I found N sites and judged each in context" asserts that
> there is no N+1. That is an exclusion, and an exclusion is only checkable
> against its population — which is every occurrence of the property, not the
> occurrences the sweep happened to reach.

The enumeration bound was retired one round and the retirement was swept for.
The commit message said seven sites, each judged in context. The next review
found ten more, and a sweep run afterwards for the *property* rather than the
sentence found two beyond those — one of them a paragraph whose first sentence
asserted the retired claim and whose third sentence was the correction, written
into it by that same sweep.

The habit that would have caught it was already written down two rounds earlier,
for scans over line breaks: an assertion of absence has to be run against a
population, and a positive control has to fire before the zero means anything.
It did not transfer, because a prose sweep does not look like a scan. There is
no `grep` to write a positive control for, so the count reads as an observation
rather than as a claim — and the check that does the work is enumerating the
property first, then asking which occurrences the search terms could not have
reached.

**The specific trap is that a retired claim survives in paraphrase.** The seven
found sites all contained the phrase the retirement replaced. The twelve missed
ones said the same thing in the vocabulary of wherever they sat: a checkpoint
gate calling the counter "what §8's bound rests on", a conformance rationale
calling a proxy requirement "a control §8 depends on", a unit card explaining
which of two limits the bound "actually rests on". Grepping the retired wording
finds the places that quote it; only grepping the *property* finds the places
that assert it.


##### A rate limit that refuses a guess has still answered it

> Throttling the **label** on a response does not throttle the **information**
> in it. If a saturated limiter returns `429` where it would have returned
> `404`, a guesser reads both as "not mine" and continues at full speed; the
> only thing the budget bounds is how many of the misses are spelled
> correctly.

This design published a quantified enumeration bound — ~2²⁹ guesses a year —
resting on a server-wide limit on *failed* store resolutions. The limit is
scoped to failures on purpose, because a limiter that refuses everything while
saturated hands any attacker a total outage for a thousand requests a minute.
That scoping is right and is kept. It also means the attacker's own saturation
costs them nothing, so the real guess rate is the per-IP request rate times a
number of addresses the attacker chooses: `2³¹·⁶` at a hundred addresses,
`2³⁴·⁹` at a thousand, against a published ceiling of `2²⁹` that turns out to
describe the failure budget's own throughput — a thousand a minute — rather
than any bound on the attacker. A single well-behaved client reaches `2²⁴·⁹`.

**The bound now rests on entropy, which is the control that was doing the work
all along.** A generated 2⁵² identifier survives ten thousand attacking
addresses with about 0.035 expected findings a year across five hundred stores;
the ~2⁴⁰ reference a self-chosen identifier may sit at gives roughly 1.4 a year
from a hundred addresses. The maintainer kept the strength floor advisory on
those corrected numbers, so what the design owes the user who overrides the
default is the cost in those terms rather than a warning they can read as
cosmetic.

> **Since 2026-10-12** the per-IP request rate is 5 a second rather than 60 a
> minute (spec §5.4), so every guess rate above is five times larger: `2³³·⁹` at
> a hundred addresses, `2³⁷·²` at a thousand, `2²⁷·²` for a single client, and
> about 0.18 and 7 expected findings a year for the two cases. Spec §8 carries
> the current figures; the figures above are those the ruling was made on.

**The lesson is one step past round ten's, and the two together are the general
form.** Round ten found that a rate limit bounds an attack only if the
attacker's request is one the limit *counts* — the enumerating `GET` was
producing a `200` and incrementing nothing. This round found that counting is
not sufficient either: the limit must also **deny the attacker the answer** when
it fires. Both times the arithmetic was specific, quantified, and read as
rigorous, and both times the defect was in whether the counter stood between the
attacker and what they came for — which is not a question the arithmetic can
raise about itself.

It is also the second time a control has been credited with a job it could not
do because the sentence naming it was never read against the rule three sections
away that governs how it behaves under load. The failure-scoping rule and the
enumeration bound were both correct in isolation and were written to different
audiences: one to an operator worried about availability, one to a reviewer
worried about guessing. Neither cited the other.

## Review habits this design produced

These have moved to [design-review.md](../dev/design-review.md), under **Review
habits this design produced**. They came out of reviewing this design rather
than out of the sync mechanism itself, and they generalise beyond Device Sync.

## Open questions

None outstanding at the design level.
