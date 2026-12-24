# ADR-004: Device Sync, and the Athenaeum sync store

- **Status**: Accepted
- **Erratum (2026-10-28)**: the `deviceScoped` bullet in "Decision" gives
  "per-device text scale" as an example. The registry classifies
  `perform_text_scale` as `deviceLocal`, not `deviceScoped`
  (`packages/compendium_core/lib/src/privacy/settings_registry.dart`), and the
  registry is authoritative: its entry states the reason (the scale is tuned to
  one screen, yet it may travel in a user-controlled local backup, which
  `deviceScoped` forbids). The accepted text below is left as written; read
  that example as illustrative only. Window position remains a true
  `deviceScoped` example.
- **Erratum (2026-10-29)**: "Scope of what syncs" says everything classified
  `shareable` travels, "**settings included**". Not every setting is
  `shareable`. By the maintainer's decision on settings-sync-scope
  (`docs/dev/audits/2026-10-behavior/maintainer-decisions-2026-10-29.md`),
  the screen-bound settings stay on each device: app
  language (`app_locale`), Reduce motion (`reduce_motion`), Auto-size Perform
  cards (`auto_size_perform_cards`) and the Perform stage theme
  (`perform_stage_mode`) are `deviceLocal`, beside `perform_text_scale`. The
  app theme keeps syncing. These keys are `deviceLocal` and not `deviceScoped`
  so that the user's own backup still restores them. A value for one of them
  from a device on an older build is dropped, not kept for that device
  (sync-spec §6.7, amended the same day). The registry is authoritative, and
  each entry there gives its reason. The accepted text
  below is left as written. Read "settings included" as "the `shareable`
  settings".
- **Amended (2026-11-11)**: wording only, by the maintainer's decision that
  the wording "should be changed to remove any implication that the store id
  is authentication material of any kind", following #1380's
  reclassification of the sync ID as `storeAddress`. Sentences in this record
  that called the sync ID a credential or bearer token, or spoke of it leaking
  or being disclosed, are reworded in place to describe it as the store's
  address: whoever has it can reach the store, it cannot be taken back once
  someone else has it, and to stop using it a user sets up a new phrase on each
  device (and deletes the store to remove its contents at once). No decision,
  requirement or described behaviour changed. The decision was relayed for
  #2164, whose description records it.
- **Erratum (2026-11-12)**: the section on the privacy policy records the
  first beta's effective date, **September 21, 2026**, and says the policy
  copies must be deployed with "that date". That is history: the policy's
  §9 says the effective date moves whenever the policy changes, and after
  #2164 and #2173 changed its text, the maintainer moved it to **November
  12, 2026**. Read the requirement as: the deployed policy carries a current
  effective date before any real user's content leaves a device. The same
  section calls `site/privacy/index.html` the markdown's mirror; it is the
  other way round: the published page is authoritative, and
  `docs/dev/store-submission/privacy-policy.md` is its hand-kept mirror.
- **Roadmap item**: Amends the v1 non-goals list in `docs/ROADMAP.md` (removing
  "cloud sync") and supersedes the Later-milestones item "Optional
  device-to-device sync, beyond Apple-native AirDrop support". Referenced by
  text rather than line number: both moved when this PR edited that file.
- **Deciders**: @ibanner56
- **Specification**: [docs/design/sync-spec.md](../design/sync-spec.md) — the
  normative contract: wire format, HTTP endpoints, client and server
  conformance requirements. Build from this.
- **Design rationale**: [docs/design/sync.md](../design/sync.md) — why each rule
  is the way it is, the alternatives rejected, and the threat model.
- **Execution plan**:
  [docs/design/sync-implementation.md](../design/sync-implementation.md) — the
  work broken into units, their dependency order, and the checkpoints between.
  A schedule, not a contract; it binds nothing a conforming implementation does.
  Nothing in it may start before this ADR is accepted, **with one recorded
  exception**: W0, the v25 schema migration, shipped deliberately ahead of
  acceptance because its soft-delete columns must hydrate across a user's
  devices before any sync code depends on them. *Implementation status* below
  records that, the three repairs that landed since, and what has shipped since
  acceptance.

## Implementation status

**The schema migration shipped before this ADR was accepted. That was
deliberate. Three prerequisite repairs followed it, and the engine, the client
and the Athenaeum server have since shipped behind an experimental setting. The
remaining gates are the checkpoints, not the code.**

Schema **v25** is on `main` — the sync timestamp triple across eight tables,
twenty columns, six entity-level hard deletes converted to tombstones, and every
new column classified. Delivered by [#901] and [#903], closing [#898].

Landed next, each closing a repair issue this design filed: the
**privacy-policy amendment** ([#1115], closing [#1109]) — both policy files now
carry the operator-visibility and logged break-glass disclosures §8 requires;
the **standing-invariant ratchets** ([#1118], closing [#1110]) — the
soft-delete join rule, I1/I2 over raw and typed writes, and the
certificate-hatch scan; and **shareable-text normalisation on every write
path** with schema **v29** ([#1119], closing [#1111]).

The third landed with two defects against this design. Both have since been
fixed: [#1124] removed `normalisation_skips.target_value` in schema v30, and
[#1137] corrected the reversed sanitisation/NFC composition to
`NFC(sanitizeImportedText(s))`, bumping the repair pass's algorithm version to 2
so that rows written in the former order are revisited rather than skipped as
done. W18 is closed on that evidence.

**The implementation has shipped.** The sync engine, the client
(`app/lib/src/sync/`) and the Athenaeum server (`server/lib/src/`) merged onto
`main` via [#1328] and the per-unit PRs behind it. Every work unit W0–W18
records `complete: true` in `.github/tracking/adr-004/units/`, which is the
per-unit record; this section is deliberately not a second copy of it. Device
Sync is reachable from Settings ▸ Device Sync, so any behaviour this document
describes is live for a user who has paired a device — it is not gated by build
flavour.

What is **not** done is the acceptance side: **C6** (beta) and **C7** (the ship
gate) are both outstanding, and C7 requires the server to be deployed ahead of
the client release. Their contents are in the execution plan's checkpoint table;
that table, and not this paragraph, is the authority on what they require. The
maintainer confirmed on 22 December 2026, after 1.0.0 shipped Device Sync as an
experimental option, that both are still open and that it stays experimental
until they pass
([decisions record](../dev/audits/2026-12-docs/maintainer-decisions.md), question 5).

> **Amended 2026-09-23 (#1345).** This section used to state that none of the
> sync client, the server or the network code had shipped, and carried a
> qualified claim that nothing read `existence_at` for a merge decision. Both
> were true when written and are false
> against `main`: the client and server merged in #1328, and
> `sync/sync_merge.dart` orders existence by `existenceAt` when it picks an
> existence winner. The header above still points readers here as the record of
> what shipped, so a stale answer here is worse than none.

**Why it went first, ahead of acceptance.** Several kinds had to move from hard
delete to soft delete, and that change needs a **hydration buffer**: time for
the new columns to be populated and exercised across every test device before
any sync code depends on them. Waiting for acceptance would have pushed that
buffer into the sync work itself, where a migration defect and a protocol
defect would be indistinguishable. Landing it early separates the two.

**The judgement, stated as a judgement** (@ibanner56's call): the migration was
taken as high-confidence on the estimate that **any further schema change this
design needs will not depend on the same buffer** — later changes are expected
to be additive columns read only by code shipping alongside them, not a
semantic change to how existing rows are deleted. If that estimate turns out
wrong, the cost is a second migration with its own hydration wait, not a
correctness problem.

If this ADR were rejected or substantially changed, v25 would stand on its own
terms regardless: deletions became observable, which is defensible without sync.

### What implementing it found

Two defects surfaced during the migration that the design had not considered.
Both are fixed; both are recorded because they are evidence about the design,
not merely about the code.

- **Import undo left an adopted record resurrected.** Importing an author name
  that a tombstone still held revived that row; undo correctly declined to
  hard-delete it (the row predates the import and the user may still restore it)
  and nothing put it back. Worse, the revival had stamped `existence_at`
  *strictly past* the user's deletion — the value existence is ordered by — so a
  rolled-back import would have published a **durable resurrection outranking
  that deletion on every peer** once a client exists. Fixed in [#903] by
  tracking revived ids separately from created ones and re-tombstoning them on
  undo, with a fresh causal stamp that outranks the revival. This is the
  causal-stamping rule working exactly as intended, on a path nothing in this
  ADR anticipated: the resurrection would have been *correct* under the merge
  rules and wrong for the user.

- **Soft-deleting settings made editor autosave drafts accumulate without
  bound.** Drafts are cleared on every save and every discard, and their value
  is the whole draft blob; tombstoning them left ~352 KB after 200 edit cycles,
  invisible to `all()` and to backup export with no sweep to reclaim it. Fixed
  by a `permanent` flag on removal. The rule adopted — *a tombstone is only
  worth its storage when there is somebody to inform* — is the general form, and
  it applies to any future device-scoped scratch value this design adds.

[#898]: https://github.com/ibanner56/CallersCompendium/issues/898
[#901]: https://github.com/ibanner56/CallersCompendium/pull/901
[#903]: https://github.com/ibanner56/CallersCompendium/pull/903
[#1109]: https://github.com/ibanner56/CallersCompendium/issues/1109
[#1110]: https://github.com/ibanner56/CallersCompendium/issues/1110
[#1111]: https://github.com/ibanner56/CallersCompendium/issues/1111
[#1115]: https://github.com/ibanner56/CallersCompendium/pull/1115
[#1118]: https://github.com/ibanner56/CallersCompendium/pull/1118
[#1119]: https://github.com/ibanner56/CallersCompendium/pull/1119
[#1124]: https://github.com/ibanner56/CallersCompendium/pull/1124
[#1137]: https://github.com/ibanner56/CallersCompendium/pull/1137
[#1328]: https://github.com/ibanner56/CallersCompendium/pull/1328

## Context

Caller's Compendium is built on a promise: **the app collects nothing about
you, has no accounts, and stores your data only on your own device.** That
promise is published, linked from both app stores, and mirrored in
`site/privacy/index.html`.

Users keep asking for their collection to appear on more than one device. The
app already exports a complete backup to a single JSON file that can be restored
elsewhere, and that satisfies technically-confident users. For everyone else it
is a chore they get wrong: it is a manual, whole-collection, point-in-time
operation, and a caller who edits a dance on a laptop the night before a gig has
no way to get it onto the phone in their pocket without thinking about files.

So the problem is not "can data move between devices" — it can. It is that the
only mechanism we offer demands the user understand and drive it.

### What we may and may not carry

The maintainer's position is that **dance choreography and programs are not user
data**. A dance is a sequence of figures; a program is a list of dances. Neither
describes the person using the app, and both may travel unscrubbed.

But the app stores more than figures and dance lists. It stores venue postal
addresses, venue contact names, phone numbers and email addresses, and
choreographer contact details — data about **people who have never used this
app and cannot consent to a transfer they do not know about**.

Until recently that boundary was prose. A doc comment on `Choreographer` said
its `email` and `location` "MUST NOT be emitted in any shareable export";
nothing enforced it, and the same question had no answer at all for the 22
columns of `venues`. That was fixed first, deliberately, before any of this was
designed. The classification registry in `packages/compendium_core/lib/src/privacy/` now
records, for every persisted field, what kind of data it is, whose data it is,
and whether it may leave the device — enforced by CI ratchets and rendered to
[data-classification.md](../dev/data-classification.md).

**That registry is the precondition for this design.** Device Sync does not get its own
allow-list; it reads `EgressClass`, and nothing outside `shareable` is
serialised into a blob. A field added without classification fails CI, so it
can never reach the network by omission. Protocol metadata is separate and
travels under two classes this ADR adds below: `protocolIdentifier` for the
device ID and `storeAddress` for the sync ID.

### Constraints

These bound every option below.

1. **No encryption that carries operational overhead.** An earlier beta shipped
   a passphrase-encrypted backup (Argon2id + XChaCha20-Poly1305) and it was
   removed in #536 to return the app to export-compliance-exempt status — no
   encryption declaration, no annual BIS self-classification report. Any design
   that reintroduces confidentiality crypto reopens that, and is out.
2. **Asynchronous.** Devices are rarely awake at the same time. "Put both
   devices on the same wifi and press sync" does not solve the problem.
3. **All platforms.** iOS, Android, macOS, Windows, Linux. No mechanism that
   serves Apple users and strands the rest.
4. **Self-hostable, and optional.** Whatever we run, a user must be able to run
   their own, and the app must work fully when it is unreachable or gone.
5. **No sync-store content we host survives 30 days of disuse.** Retention is
   a rolling TTL on activity, not an absolute age cap: an actively-synced store
   persists as long as it is used. The promise is over store *content*; the
   break-glass access log and any diagnostic log follow their own disclosed
   retention, stated below and in spec §7.3–§7.4, because a record of access
   that a reap could destroy is not evidence. See Retention.
   *Amended 2026-12-24, one exception, chosen by the maintainer: a store the
   operator suspends (spec §7.6) is kept until the operator lifts the suspension
   or deletes the store, and its sync ID stays refused after deletion. Content
   that has to be reported must not expire first.*
6. **No user accounts and no sign-in**, per the published policy.

## Decision

Ship **Device Sync**, backed by a store called **Athenaeum**.

**Device Sync is off by default on every installation.** Nothing is configured, no
endpoint is contacted and no device ID is minted until a user opts in. The app
that has not opted in makes no sync-related network call at all — so "works fully
offline, phones home to nobody" stays true by construction for everyone who never
turns it on, rather than being a promise about our conduct. Device Sync gets its **own
top-level Settings blade**, because it is the one feature that sends a
collection off the device and should be surfaced at the level of that decision.

*Device Sync* is the feature; *Athenaeum* is the service it talks to. The default
endpoint is `https://athenaeum.callerscompendium.com/`, shown **un-abstracted as
a URL in Settings** and editable, so pointing at your own server is a visible
first-class option rather than a hidden one.

### Identity

A sync ID is a **diceware passphrase** (`correct-horse-battery-staple`),
pre-filled with a randomly generated one. The user may replace it with their own,
behind a clear warning that it must not contain personal information.

**The format is fixed: four words, hyphen-separated.** Generated or chosen, the
shape is the same, which makes it recognisable, speakable and typeable.

A generated four-word ID from the EFF long wordlist carries ~2⁵² of entropy and
is not guessable at any realistic online rate. A user-chosen one is a different
matter, so two checks apply rather than one, and they differ in force. The
**format** (four words) is enforced on both the client and the server, and
rejects `isaac-banner-dances` structurally. A **strength score** against a
reference ~2⁴⁰, computed over the *normalised* ID, warns about four weak words
that satisfy the pattern — but it is **advisory everywhere and blocks nowhere**.

Blocking has no safe home. The ID *is* the store address, so any component that
refuses one refuses access to data. A server refusing is the obvious hazard,
but a *client* is no better: joining a store means typing an existing ID, so a
newer client with a marginally stricter estimator locks a user out of an ID an
older client accepted. A strength heuristic has no canonical definition and
cannot be made to agree with itself across versions, so the only placement that
never locks a user out is none. A weak self-chosen ID is possible, warned about,
and borne by the person who chose it. It is **not** bounded by the rate limits:
a saturated failure budget refuses a wrong guess with a `429`, which tells the
guesser the same thing a `404` would, so the budget throttles the label and not
the information. Spec §8 rests the enumeration argument on identifier entropy
instead, and states the override's cost as expected findings per year — about
1.4 a year against five hundred stores at the warned 2⁴⁰ reference from a
hundred attacking addresses, against 0.035 at the generated 2⁵² from ten
thousand. Maintainer's ruling, put a third time on those corrected numbers and
kept: the floor stays advisory and the cost is disclosed. Those figures assume
the per-IP request rate of 60 a minute. On 2026-10-12 the maintainer raised it
to 5 a second (spec §5.4), which makes them about 7 and 0.18, choosing that
rate with those figures in front of them; the advisory ruling itself was not
put again.

This argument originally carried a third leg: that the server could not tell
creating from joining, because `GET /v1/store` created the store when absent, so
there was no point of choice at which to refuse. That is no longer true — spec
§5.2 splits creation onto `POST /v1/store` to close an enumeration oracle, and
that endpoint is exactly the locatable point of choice the leg said did not
exist. The ruling was put to the maintainer again on the narrower argument and
re-affirmed. The re-derivation is mine: the surviving legs carry it alone, and
the residual risk clause is true today in a way it was not when first written,
because the budget that bounds it is now reachable at all.

**The sync ID is the address of a shared store, not a credential.** Think of it
as a path on the sync server, because that is how the server handles it: anyone
holding it has full read and write access to the collection, and holding it is
all that is required. This is deliberate: it is what makes the design work with
no accounts and no sign-in, and it is what allows two people to share a
collection if they choose (below) — a user is *expected* to hand the phrase to
someone they want to sync with. It is therefore not a secret, and must not be
described as one. It also means there is no recovery if it is lost, and it
cannot be taken back once someone else has it: to stop using it, set up a new
phrase on each device.

> **Amended 2026-10-02.** **A device ID belongs to one attachment, not to one
> installation** (@ibanner56's ruling, recorded with the change that implements
> it). It was minted once and kept across detach, so it followed a device into
> every store it ever joined and to every server, self-hosted ones included.
> That defeated this design's own remedy for a phrase someone else has: moving
> every device to a new sync ID left their device IDs unchanged, so anyone able to
> read the server could link the abandoned store to its replacement. Detach and
> wipe now erase the device ID with the sync ID, pairing erases any value an
> earlier attachment left behind, and every attach mints a new one (spec §3.3).
>
> Two paths keep the identifier, and that exemption is a judgement I proposed
> and @ibanner56 approved: confirming a replacement store, and the automatic
> rejoin on a changed epoch. Both re-use the same sync ID, and its `id_key`
> already links them, so a new device ID there would buy no unlinkability while
> requiring the coordinator — which holds the pending-replacement state — to be
> rebuilt mid-decision.
>
> The store key alone does not identify a person: the server cannot tell one
> caller with three devices from three callers sharing a phrase. What a stable
> device ID added was the link *across* stores and servers, and that is what
> this removes. It removes the identifier as a link, not every link: the
> operator can still read synced content, and identical records hash to
> identical blobs, so two stores holding the same library remain matchable by
> what they contain.

> **Amended 2026-10-02.** **Devices are shown to the user only by a short tag
> of their random identifier and a "last shared changes" day** (@ibanner56's
> ruling, from a planning session). *Other devices* shows the first six
> characters of each device ID, lengthened only where two would otherwise be
> equal, and this device's own tag so the user can match entries across
> devices; beside each, the day that device last published its manifest
> (rounded to the day, never a time — data minimisation) and how many of this
> device's changes are waiting for it. Both come from manifests a pass already
> fetches, so nothing extra is requested or stored. There are deliberately no
> names, nicknames, platforms or device types: two people can share a store, so
> a name one of them typed could be the other's personal data, and the server
> would learn it.

### What the server holds

```
<idKey>/epoch                             opaque 128-bit random value
<idKey>/<epoch>/blobs/<content-hash>      one copy per distinct record, shared
<idKey>/<epoch>/devices/<deviceId>.json   one manifest per device
```

`<idKey>` is `HMAC-SHA256(pepper, syncID)`, never the sync ID itself — see
*Security* below, which requires that the plaintext sync ID is never
retained. The namespace is written as the derived key here so that a layout
read in isolation cannot lead an implementer to persist the address it is
resolving.

A **manifest** maps **kind, then record id**, to content hashes. The two levels
are normative (spec §4.5): record ids are unique only within their kind, so a
flat map lets two records of different kinds sharing an id displace one
another. A device writes only its own
manifest and reads every sibling. Records are stored as **content-addressed
blobs**, so two devices holding the same dance store it once: N devices cost N
small manifests plus one copy of each distinct record, not N copies of the
collection.

The server performs no merging, no locking and no compare-and-swap. It is a
key-value store with a TTL and a generated allow-list.

### Merging

**The manifest is the merge base.** For each record a device has three hashes —
its own, the sibling's, and the baseline it last synced — which detects *what
changed* without vector clocks or wall-clock ordering. Clocks re-enter only to
**resolve** the one case hashes cannot, `changed`/`changed`, where the rule is
last-writer-wins on `updatedAt` — a plain local wall clock (spec §4.3). So the
design removes clocks from change detection, not from conflict resolution:

| Local | Remote | Result |
| --- | --- | --- |
| changed | unchanged | upload |
| unchanged | changed | download |
| changed | changed | **direct conflict** → last-writer-wins on `updatedAt` |
| absent, not in baseline | present | download (new elsewhere) |
| present | absent, not in baseline | upload (new here) |
| in baseline | absent from the peer's manifest | treat as unchanged — never a deletion |
| absent locally, in baseline | present | download (the local purge forfeited its tombstone) |

A remote version is accepted only when its `updatedAt` is **newer than the
local record's**, not merely different from the baseline. Comparing hashes alone
cannot distinguish "the peer edited this" from "the peer has not caught up yet",
and the latter would roll a newer local record backwards. With N peers, the
newest `updatedAt` wins.

> **Amended 2026-10-02.** **When the newest `updatedAt` is shared by differing
> live bodies, the user chooses** (@ibanner56's ruling). Timestamps have
> one-second precision, so this is ordinary — two devices that each change the
> same setting before syncing reach it. It used to be reported on every pass
> and left unresolved, with the advice to edit one side, which the user could
> not act on: the report named no setting and the devices stayed different.
> A convergent automatic rule — keep whichever body hashes lower — was
> considered and rejected: it would settle the tie, but by discarding one
> device's edit without asking, which may undo something the user meant.
> Instead every distinct version is queued in `review_queue` and offered to the
> user; the kept version is re-stamped one tick past the tie and reaches every
> other device as an ordinary newer edit (spec §6.3, §6.6 *Conflict choices*).
> Keeping this device's own version re-stamps an unchanged body, the one write
> spec invariant I2 now permits for that reason (§6.5).
>
> *Amended 2026-10-11:* a tie in which nothing the user is shown differs —
> the same record under a merged-away id, say, or differing only in import
> details — is no longer offered: choosing there is arbitrary, so the
> lower-hash rule settles it (spec §6.3). The ruling above still holds
> wherever the user could tell the versions apart. Requested in
> [PR #1729](https://github.com/ibanner56/CallersCompendium/pull/1729); not
> part of the ruling.

**Absence never means deletion.** Deletions travel as `deletedAt` tombstones.
`Dances` and `Programs` carry `deletedAt` today; the sync migration adds it to the other
seven kinds and converts their repositories from hard to soft delete, because a
kind that cannot express deletion cannot propagate it — the record would simply
reappear from any peer that still held it. A device that has not synced for a
month must never conclude that records missing from a sibling's manifest were
deleted.

> **Amended 2026-12-22 (#1221).** The sync migration (schema v25) converted
> six kinds, not seven: settings, choreographers, tags, published sources,
> custom-field definitions and venues. Difficulty levels were added later, in
> v34, with `deletedAt` already in place (sync-spec §3.1).

### Record model: nine first-class kinds

Every persisted entity is a **first-class synced record** with its own blob:
`dance`, `program`, `choreographer`, `tag`, `publishedSource`, `difficultyLevel`,
`customFieldDef`, `venue`, `setting`. Join rows ride inline with their parent —
a dance carries its `authorIds`, `tagIds`, citations and custom-field values; a
program carries its slots — exactly as the archive codec already models them.

This mirrors the codec's existing shape rather than fighting it: `archiveToJson`
already emits choreographers, tags, published sources and venues as **top-level
arrays**, siblings of `dances`. Per-record blobs are that shape, one entity at a
time.

> **Amended 2026-10-15 (#709).** Two kinds join them, making eleven:
> `glossaryEntry`, the user's own glossary entries, and `figureNote`, their
> notes on built-in figures, keyed by the figure's id. The maintainer decided in
> #709 that both sync, behind the capability gate (*Consequences*, "New kinds
> of data wait for every device"). The archive does not carry them, so their
> bodies have a codec of their own rather than the archive's shape; an entry's
> kind and payload travel as the stored text, so sync keeps and shares back
> unchanged an entry a build cannot read (sync-spec §4.3).
>
> **Amended 2026-12-22 (#2340).** A twelfth kind joined on 2026-11-24:
> `eventRule`, the caller's event rules. The archive does not carry it either,
> so it too has its own body codec, and it waits behind the `eventRules.v1`
> capability (sync-spec §4.3, §6.15).

An earlier revision of this ADR narrowed sync to three kinds and had the other
five ride inline as content. That was withdrawn, and the reasoning is recorded
because the failure is instructive:

- The analogy it rested on was **backwards**. `authorIds` and `tagIds` are flat
  arrays of **UUID references**, not inline content — precisely the
  surrogate-identity mechanism that cannot survive a cross-device transfer. Only
  `figures` is genuinely inline. Inline would therefore have required
  sub-archive assembly and a reference-rewriting layer, neither of which existed.
- It **cancelled this ADR's own conflict rule**. Editing a choreographer calls
  `ChoreographerRepository.upsert` and touches nothing else — by design, since
  contact data sits outside the dance's draft/undo stack. Inlined, that rename
  changes the blob's hash while leaving the referencing dance's `updatedAt`
  untouched, so the `remote.updatedAt > local.updatedAt` gate would discard it
  permanently.
- It **silently dropped standalone entities**. Venues are created and edited
  through their own manager screen with no program involved; inline, such a venue
  never syncs at all — not even its creation.

First-class costs a larger migration and buys all of that back.

### Identity: sync the UUID, reconcile the collision once

Records sync under their existing UUID. Identity is therefore stable across
renames — the name is a field, not the key.

Four kinds carry `UNIQUE` natural keys (`choreographers.name`, `tags.name`,
`custom_field_defs.key`, and `difficulty_levels.label`), so two devices that
independently created "Bob Smith" hold one person under two UUIDs. Inserting the
second violates the constraint and fails the whole apply transaction, so
applying a record of those kinds reconciles:

1. **UUID known locally** → update, last-writer-wins on `updatedAt` — unless the
   update would move the natural key onto a name another local row already holds.
   That collides exactly as an insert does, and a plain LWW update would violate
   `UNIQUE`, fail the transaction, and fail every retry identically, deadlocking
   that device pair until a human renamed one side. It is **not** merged
   silently: two pre-existing local rows are involved, they may be two different
   people, and it goes to the review queue.
2. **UUID unknown, natural key matches an existing local row** → the same entity,
   created independently on both devices. Reconcile silently to one UUID, remap
   every reference, drop the loser. One-time; the two devices agree from then on.
3. **Neither** → insert.

**Difficulty levels have one wrinkle the other three do not.** The three shipped
levels carry fixed ids, and a shipped id is the canonical identity when present
even if its label was renamed locally — so reconciliation by label reaches only
custom levels (spec §6.6).

> **Amended 2026-09-23 (#1345).** This section's opening paragraph named three
> kinds (`choreographers.name`, `tags.name`, `custom_field_defs.key`). Difficulty
> levels gained a `UNIQUE` label in
> [ADR-005](005-custom-dance-difficulty-vocabulary.md), after this section was
> written, and the identity discussion here was never revisited. The spec lists
> four and the implementation reconciles four; this was the stale side.

**The survivor is the lexicographically smaller UUID** — one canonical rule, used
by every "which record survives" decision in the design, including the
fresh-attach dance merge. This generalises to a rule the design now states
normatively: **any rule deciding which of two records survives must be a pure
symmetric function of the two, never a function of "local" versus "incoming".**
A device-relative rule does not converge — each device keeps its own, advertises
it to a peer that has already discarded it, and reconciles the same pair forever
without either side able to detect the standoff. That mistake has been made three
times in this design's history, most recently in the same revision that fixed the
previous two, so it is written down rather than left to judgement. It also fixes
a test shape: every convergence test runs from both sides, because a one-sided
test passes against a non-convergent rule.

Identity and content are decided **separately**: identity by the tie-break,
content by last-writer-wins on `updatedAt`. Deciding identity by `updatedAt`
would be unstable, since the survivor could change on a later pass; deciding
content by the tie-break would let a stale duplicate clobber a just-edited
record, which is the exact defect the merge rule exists to prevent.

Because a dance's authorship and tags are **derived from join rows** rather than
stored on the dance, remapping a reference changes what the dance publishes
without moving its `updated_at` — so reconciliation must bump the referencing
record's timestamp and re-upload it. This is a specific case of an invariant the
design now states normatively: *any operation that changes a record's serialised
content must advance its `updatedAt`.* Two separate mechanisms have broken it, so
it is written down rather than left to be rediscovered.

Natural-key reconciliation is silent **in the common case** — no prompt, no
review queue, and the carve-outs where it is not silent are below. At beta
scale the collision is common (any two devices that both typed "Cary Ravitz")
and a prompt per entity would be noise. Silence is defensible here because **the
schema already makes the same assumption**: `choreographers.name` is `UNIQUE`,
so a single device cannot hold two same-named choreographers today. Sync
applies that existing approximation across devices rather than introducing a
new one. Two
genuinely different people sharing a name do merge, and that is named as a known
failure mode rather than fixed.

**Custom-field definitions are the exception.** Merging two defs that share a key
but differ in `type` repoints values at a decoder that will throw when the dance
is next loaded — a crash on read, far from the sync that caused it. Those
reconcile only when the type matches; otherwise both survive, and the tie-break —
not "incoming" — decides which keeps the bare key, with the other renamed using a
suffix derived from the losing UUID so that both devices compute the same result
and a mint can never collide with an existing key.

**Where the silence stops is normative, and §6.6 fixes it.** A matching UUID
whose natural keys differ MUST NOT merge silently; a step-2 resolution to
non-existence that no peer manifest ever observed MUST route to the review queue
(§6.6), so that a record cannot vanish from a user's device unannounced; and a
renamed key that still collides after its suffix MUST route to the review queue
rather than rename again. The claim above is that the *common* case is silent,
not that this design never prompts — a reader who took it for the latter would
build a merge path with no review queue in it at all.

> **Amended 2026-09-23 (#1345).** The middle clause originally said such a
> resolution "MUST be reported". The spec is the normative contract, and §6.6
> requires the review queue instead, for a reason a report cannot meet: none of
> the four natural keys is filtered on `deleted_at`, so the live local row holds
> the name the peer's tombstone would need, and §6.3 step 9 never advances the
> baseline for a record this device did not store. A report would therefore
> re-raise the identical pair on every pass for the life of the install, over a
> choice no report offers. Routing to the queue is what makes the outcome
> terminate; the obligation not to let a record vanish unannounced is unchanged.

`venues` and `published_sources` have **no** `UNIQUE` natural key —
`venues.name` and `published_sources.title` are plain `text()`, unlike the four
above — so their UUIDs cannot collide destructively; two records simply coexist.
They are therefore inserted without reconciliation, and a user who created the
same hall, or cited the same book, on two devices will see it twice. Choosing a
resolution key for them (`title`? `title` + `author` + `year`?) is deferred with
the fuzzy dedupe that would use it.

### Fresh attach

When a device has no baseline for a sync ID, the merge is **additive**: a device
holding `{B, C}` joining a store holding `{A, B}` produces `{A, B, C}`. Only
genuine record-id collisions fall through to last-writer-wins.

Fresh attach also **deduplicates the union on exact normalized title**. Without
it, a caller who imported "Rory O'More" separately on a laptop and a phone
before pairing gets two of everything, which is precisely the user we are
building for — and that case produces two *identical* titles, which this tier
catches.

> **Amended 2026-09-22 (#1355).** This paragraph originally said fresh attach
> runs "`DedupeIndex`, fuzzy title-and-author matching, and the confident-match
> rule from #685", and §6.10 of the spec deferred "everything else `DedupeIndex`
> flags" to the review queue. No implementation ever did. The fuzzy tier was
> built against #1355, measured, and **removed by decision** rather than
> deferred or forgotten.
>
> It caught only independently-arising near-title variants — the motivating case
> above is already covered by exact-title matching — and cost a measured 912.8
> seconds over an 11,500-dance library inside the fresh-attach transaction,
> because comparing every pair is quadratic and dance titles cluster too tightly
> in length for a sound length bound to prune more than ~5% of pairs. Removing
> the repeated normalization inside `fuzzyMatches` would bring that to roughly
> 70 seconds, still quadratic and still inside the transaction. It also produced
> roughly 0.64 review rows per dance on a synthetic corpus — about 1,900 rows
> for a 3,000-dance library — against a review surface with no pagination, which
> is exactly the wall the next paragraph warns about. Raising the threshold or
> skipping large libraries were both rejected as silent narrowings of a stated
> guarantee.
>
> Near-title pairs now simply remain two dances after attach: visible in the
> collection, harmless, and mergeable by hand. The measurement and its counting
> rule are recorded in spec §6.10.

**Obvious duplicates merge silently. Only genuine ambiguity is surfaced.**
Asking a user to review 11,500 dances is not a review, it is a wall, and the
common case — the same source imported on both devices — produces records that
are identical in everything that matters.

The silent-merge test reuses the rule already in the import pipeline:

1. **Exact normalized-title match** (plain `normalizeTitle`, as the import
   gate in `autoResolveAmbiguous` was written). A fuzzy-but-inexact title is
   never confident; that is the "two different dances share a title" trap.
   Since #1976 the import gate also accepts a match once a trailing article is
   fronted (`dedupeTitleKeys`: "Bastringue, La" against "La Bastringue");
   fresh-attach keeps plain `normalizeTitle`, so it does not (see the
   divergences below).
2. **the shared `choreographyFingerprint` contract** — form, formation,
   progression, phrase structure, **figures including their params**, hook,
   calling notes, level, mixed level and tunes. It deliberately ignores
   identity, provenance, timestamps and
   device-local id collections, so, in the words of its own doc comment, "a
   bundle received on another device still matches by its intrinsic content".

Two deliberate divergences from the import rule. The first is the title key,
above. The second: import treats exact title plus
**author overlap** as confident *even when the choreography differs*, which is
right when re-importing a source record. **Fresh attach must not**: same title,
same author, different figures is exactly a dance the user edited differently on
each device, and merging it silently would discard one side's work. So sync
requires content equality as well, and sends title-and-author matches whose
content diverges to review.

That leaves the review queue holding only real divergence, which is the small
set a human can actually adjudicate.

**That queue needs storage it does not have.** The design said these items go "to
the review queue" from its first draft, which read as reuse of the import
pipeline's plan → review → commit flow. The review *screen* does exist — the
adapter-agnostic import review-queue UI shipped — but the batch behind it is an
explicitly non-persisted, session-scoped `ImportSession`, and there is no
`review_queue` table. It is a surface for a user who has just started an import,
and Device Sync runs unattended, with no import in progress to attach a decision
to.

Device Sync therefore adds a `review_queue` table — `deviceScoped`, beyond the
sync migration,
alongside `id_aliases` — carrying an immutable candidate blob as well as the pair
of ids, because a rejected rename cannot be written locally under the `UNIQUE`
constraint and so exists nowhere else to show the user. Queuing is idempotent
under the canonical tie-break ordering, so an unattended device does not
accumulate a duplicate item per pass.

It also needs a **new review surface**. An earlier draft said the existing screen
would serve, so the work was storage and a way in; that was wrong.
`import_review_screen.dart` reviews dances — it is built on `ImportRecordPlan`
and `DanceEditorScreen` — and cannot review a choreographer, tag or
custom-field collision. What those need is far smaller than the dance screen,
since their collisions are name-level rather than content-level: a generic
keep-both-or-merge list with no per-kind editors. Small, but new.

The queue is a real addition to the programme's scope, and it is not work Device
Sync creates: the dance dedupe path has needed it since the first draft and would
have hit the gap on the first fresh attach.

On a silent merge the survivor is chosen by the same canonical tie-break — the
lexicographically smaller UUID — so both devices agree without coordinating, and
the id-collection fields the equality test ignores — tags, custom fields, links,
citations — are **unioned** rather than taken from a winner, since they are
additive by nature and neither side is more correct. Local `program_slots`
pointing at the losing duplicate are rewired to the survivor; the column is
`onDelete: setNull`, so leaving them would silently strip a caller's program of a
dance that still exists.

The comparison contract is shared in the imports dedupe layer: import compares
model fingerprints and sync hashes the same ordered wire fingerprint. Keeping
that field list in one place prevents the two definitions of "the same dance"
from drifting.

**Three distinct events produce a fresh attach, and all three use the same
union, dedupe and baseline algorithm once any required user decision has been
made:**

1. A device attaches to a sync ID for the first time.
2. A device that had detached re-attaches. **Detaching forgets the sync ID
   entirely** — there is no recoverable list of previously-attached IDs. A
   salted, slow verifier set remains only to distinguish prior use of an ID
   from a first attach when the collection has disappeared; it cannot
   reconstruct the ID and is not backed up or transmitted.
3. A previously used sync ID no longer exists server-side and the user confirms
   creation of a replacement.

The third event is not automatic. The server deliberately cannot distinguish a
store reaped after inactivity from one removed by an operator, so the client
explains both possibilities and asks before it issues `POST /v1/store`.

### The epoch

Case (3) is a data-loss hazard, and the epoch exists to close it.

A device offline for 31 days reconnects holding a baseline that says "records X,
Y, Z at these hashes". The server has since expired that sync ID, and another
device has re-seeded it. That baseline is now a lie: it claims to record what
this device and the store last agreed on, and the store it agreed with no longer
exists.

**The hazard is not mass deletion.** An earlier draft of this section said a
three-way merge would read "in my baseline, absent from the server" as deletions
and remove the records locally. It would not: the merge table above resolves *in
baseline, absent from the peer* as **unchanged, never a deletion**, and absence
never means deletion anywhere in this design. Crediting the epoch with that
outcome credited it with the absence rule's work, and left two independent
controls each appearing to justify the other — the failure mode where weakening
the wrong one later reads as safe.

What the stale baseline actually corrupts is **classification**. Every merge
decision is a comparison against a common ancestor, and a baseline from a
previous incarnation is not an ancestor of anything now on the server. Records
the user genuinely edited read as unchanged and are never uploaded; records
untouched since the reset read as changed and are pushed over newer content; and
conflict arbitration runs on pairs it has mis-sorted. The result is not one
catastrophic event but a merge whose every branch was chosen from a false
premise, which is harder to notice and impossible to unpick afterwards.

So the server stamps an **opaque 128-bit random epoch** on a sync ID when it is
created, regenerated whenever the user creates a replacement after the previous
store disappeared. Devices
store it alongside their baseline. **Epoch mismatch means the store was reset:
the device discards its baseline and performs a fresh attach.**

The invariant, stated so it can be tested: *a device honours a deletion only
when it can trace it to a tombstone within the same epoch. Absence never
deletes, and a changed epoch is never mistaken for mass deletion.*

The epoch is **random, not monotonic, and compared only for equality** — see
Rationale.

### Retention

**A sync ID that no device has used for 30 days is dropped in its entirety** —
epoch, manifests and blobs. The next previously connected device explains that
the store no longer exists and may have expired through inactivity or been
removed, then asks whether to create a replacement. Only confirmation issues the
`POST` and begins a fresh attach. The first confirming device seeds the store —
which works only because an attach ends by running one steady-state pass (spec
§6.2 step 7). Attach itself publishes no manifest, so without that step the
seeding device would be invisible to peers and the blobs it uploaded would be
collected as unreferenced.

Two paths, together covering every case without us processing a request by hand:

- **Abandoned stores reap themselves** after 30 days of disuse. No action by
  anyone.
- **Active stores are wiped by their owner**, at any time unless the operator
  has suspended the store (constraint 5), via wipe — which
  issues `DELETE /v1/store` and removes everything under the sync ID. This is
  distinct from detach, which only makes one device forget the sync ID and
  leaves every other device's data untouched.

Stated precisely because the looser phrasing is tempting and wrong: this is a
rolling TTL on *activity*, not an absolute age cap. A store synced weekly
persists indefinitely. What holds, except for a store the operator has suspended
(constraint 5), is that nothing survives disuse and nothing
requires us to act on a deletion request — not that no byte outlives 30 days.

### Scope of what syncs

Everything classified `shareable`, **settings included** — a paired device
should feel like the same app, and custom dialects, themes, shorthand mappings
and walkthrough snippets represent real work a user would hate to redo.

- `shareable` → travels
- `deviceLocal` → **never reaches Athenaeum**
- `deviceScoped` → never travels **by any route** (window position, per-device
  text scale). A draft of this design read the class as governing record content
  only, so that the device ID could be `deviceScoped` and still ride in a
  request path; the maintainer rejected that, because the ruling on #923 depends
  on the absolute reading and weakening the term here would have weakened that
  ruling in a file it does not mention.
- `protocolIdentifier` → **a fifth class this programme adds.** It covers a
  value the protocol must put on the wire to function and which carries no user
  data by construction — here, only the sync device ID. It is the one class that
  permits transmission and forbids *adoption*: a device mints its own and MUST
  never take a peer's, or two devices write one manifest. It is also the one
  that obliges a stated retention wherever the server records it, logs included,
  because `{deviceId}` sits in a request path and lands in ordinary access logs
  by default. Spec §3.3 and §7.3.

  > **Amended 2026-10-14, by the maintainer's decision.** No longer only the
  > sync device ID: keeping peer manifests across restarts (#1757) adds a
  > peer's device id as the store lists it and the `ETag` a peer manifest was
  > served with, both sent back only to that store. The class definition was
  > widened to "random bytes a device minted, or a server-issued hash of data
  > that server already holds", never taken as this device's own. Its guarantee
  > — no user data by construction — is unchanged. See the class table in
  > `docs/design/sync.md`.
- `storeAddress` → **a sixth class this programme adds**, for the sync ID
  itself. The sync ID names *where* a shared store lives — in effect a path on
  the sync server, which is how the server handles it — and it is Other User
  Content. **It is not a credential, a key, a password or a secret**, and a user
  is expected to hand it to another person so the two can sync together; the
  bearer mechanics are an implementation detail of how the server addresses a
  store. It is not `deviceScoped` for the same reason the device ID is not — it
  travels on every request — and it is not a protocol identifier, because that
  class requires the value carry no user data by construction while a sync ID
  may be user-chosen. Nor is it `shareable`: that class is the switch every
  serialiser reads, so filing an address there would put it in a record blob and
  let a peer's value overwrite the local one. It is the one class that
  constrains the **recipient** rather than only the movement: never stored
  recoverably (only `HMAC-SHA256(pepper, syncID)`), never logged, never adopted,
  never sent to any origin but the configured endpoint's — not because the
  address is confidential, but because the operator has no use for the plaintext
  and it names where a user keeps their library. Spec §3.3.
- `derived` → never transmitted; rebuilt on arrival

**There is no device-to-device channel.** `deviceLocal` data moves only by the
existing manual JSON backup export and import, or by AirDrop of that file
between Apple devices. We are not building local network discovery.

The visible consequence is that **venues sync partially**: name, website, event
name, schedule, time, price, sponsor and notes arrive; the address block and both
contact blocks stay blank. This is correct and required, and it looks exactly
like data loss, so affected venue records carry a **persistent hint**.
Specified at spec §6.13 and owned by W13.

The hint must **name the fields that stay local** rather than promise that
contact details do not travel. `venues.notes` is `shareable` — ruled so
deliberately, as the user's own words — and the classification it carries
(`_freeformNote` in `field_registry.dart`) records the interaction as
knowingly accepted residual risk: *"a user who wrote 'ask for Bob, 555-1234'
into a venue note will have that text travel with the note."* A hint saying
"contact details stay on this device" would therefore be a false assurance about
the one field most likely to break it.

### Imported dances

**Imported dances sync in full**, like any other dance. The manifest does not
care where a record came from, and there is no pristine-tracking, no re-fetch
path and no special case.

A user setting to **exclude imported dances from sync** ships in v1, for people
who want a lean sync — and it is the lever offered when a store hits its quota.
Specified at spec §6.1 and owned by W13. Two properties there are not obvious
from this sentence: it governs **upload only**, because filtering the download
side never converges; and it withholds only imported dances **no published
record cites**, because withholding them outright would drag every program
citing them out of sync along the §6.9 closure — saving space by removing the
user's programs.

The reference-and-refetch alternative is recorded under Rationale and as a
revisit trigger, not as an open choice.

### The server

**Dart + `shelf`, a single container, SQLite or the filesystem for storage**, in
a new top-level `server/` package in this repository with a path dependency on
`compendium_core`.

Sharing the package is the point. The server reads the **same classification
registries** as the client and **rejects any upload containing a device-local
field**, from one source of truth with no second list to drift. There are two
registries and the server needs both: `fieldClassifications` covers table
columns, while settings — one of the synced record kinds — are resolved by
`classifySettingsKey` against `settingsClassifications` and
`settingsPrefixClassifications`, because a settings key can be constructed at
runtime and cannot always be named exactly. A server allow-list generated from
the column registry alone would have no verdict for any settings record, and the
natural failure is to pass them all. "We never store venue addresses" stops
being an intention the client is trusted to honour and becomes something both
ends enforce.

The check is an **allow-list generated from the registry**, rejecting any key not
classified `shareable` for that kind. An earlier draft used a deny-list of
forbidden keys, for forward-compatibility — and it failed **open**, because the
registry is keyed in SQL names (`venues.contact1_email`) while the codec emits
camelCase (`contact1Email`), so the two key spaces did not intersect at all and a
full address book would have been accepted. An allow-list makes a mapping error a
loud rejection instead of a silent pass. It remains a backstop; the client's
classification-filtered serialiser is the primary control.

### TLS and deployment

**TLS terminates at a reverse proxy; Athenaeum binds loopback only and never
holds a certificate.**

```
internet ──https──> :443 proxy ──http──> 127.0.0.1:33333 Athenaeum
```

The reference deployment is **Apache** on the maintainer's existing VM, which
already serves other sites and already owns `:80` and `:443`. Athenaeum is
proxied at `/v1/` and is unreachable except through that proxy.

**Why terminate at the proxy rather than in the service.** The alternative —
Athenaeum binding `:443` itself — fails at *renewal*, not at issuance. ACME
challenges bind ports: HTTP-01 needs 80, TLS-ALPN-01 needs 443. A certificate
obtained while nothing else is listening keeps renewing only while that stays
true, so the first deployment silently breaks renewal roughly sixty days later,
in a timer, with no user-visible symptom until the certificate expires. A proxy
that owns those ports permanently has no such window. It also means the service
runs unprivileged, never restarts for a renewal, and needs no certificate paths
in its configuration.

**Six requirements on whatever proxy is used.** These are conformance
requirements, not deployment taste, and each has a concrete failure mode:

- **`Authorization` must reach the backend unmodified.** The sync ID travels in
  that header under the `Bearer` scheme (spec §5.1). A proxy that consumes or
  strips it makes every request `401` with no obvious cause. Apache's
  `mod_proxy_http` forwards it; the hazard is adding an auth directive to
  that vhost later, or fronting the service with CGI/FPM, which needs
  `CGIPassAuth On`.

- **Request bodies must be allowed to at least 16 MB.** Manifests reach that
  size (spec §5.4). Defaults differ in *opposite* directions and both are
  wrong here: nginx's `client_max_body_size` is 1 MB and would reject valid
  manifests, while Apache's `LimitRequestBody` is unlimited and would enforce
  nothing. Set it explicitly either way.

  > **Amended 2026-12-22.** Apache's default has been 1 GiB since 2.4.54 and
  > was unlimited before that. Either is far above the cap, so the instruction
  > stands.

- **The proxy must not decompress request bodies.** The decompression-bomb
  limit — 10× compressed, 32 MB cap, enforced streaming-abort style — lives
  on the receiver by design. Inflating at the proxy moves a security control
  to a component that does not implement it.

- **The sync ID must never be logged.** Common log formats record the
  request line and status, not headers, so this holds by default; the risk is
  someone adding `%{Authorization}i` (or nginx's `$http_authorization`) to a
  debug format and writing live sync IDs to disk. The vhost should carry a
  comment saying so, because the omission is invisible.

- **`/v1` must not be served over plaintext.** A plaintext request to `/v1` is
  refused outright — not redirected. The sync ID has already crossed the
  network in the clear in the plaintext request itself; what a redirect adds
  is that a client which follows it *and retains* the sync ID across the hop
  syncs successfully, so the misconfiguration never surfaces and every run
  sends it in the clear again.
  One that strips gets a `401` instead, and which of the two reaches a
  deployment is not something its operator can see. Refusal fails visibly for
  both. The `https` origin also sends `Strict-Transport-Security`, which is
  browser-only defence in depth: this app has no web target, so no client it
  ships honours it. This one needs stating precisely *because* of the decision
  above: terminating at a proxy that permanently owns `:80` for ACME is what
  makes renewal reliable, and it is also what puts a live listener on the
  plaintext port. A `ProxyPass` written outside a vhost, or pasted into both,
  exposes the API on both and nothing in either response says so. The client
  already refuses a plaintext endpoint (spec §8), but the things that reach a
  public port are not all conforming clients, and the sync ID travels on
  every request and cannot be taken back once someone else has it — so one
  plaintext call puts the store's address in the clear for good: moving every
  device to a new phrase stops using it, and only deleting the store removes
  what it holds.

- **The per-IP rate limit must see the real client address.** The server binds
  loopback, so its socket peer is the proxy on *every* request. A server that
  limits by socket peer therefore puts every user on earth in one bucket, where
  one active device can exhaust the limit for everybody. This requirement
  protects capacity and the visibility of an attack in progress; it does **not**
  carry §8's enumeration bound, which rests on identifier entropy alone, because
  a limit that sheds a guess has still answered it. Either the proxy enforces
  the limit itself, or the server reads a client-IP header the proxy is required
  to set. If the header route is taken the proxy MUST **overwrite** any inbound
  value rather than append, and the server MUST accept the header only when the
  socket peer is loopback: trusting a spoofable forwarding header is strictly
  worse than having no limit at all, because an attacker sets a fresh value per
  request and buys unlimited guesses while an honest shared-NAT user is still
  throttled. Both failure directions are silent. As defence in depth the server
  reads only the rightmost entry of the header, so a client-supplied prefix
  cannot choose the key. That is all it defends against: whatever the proxy
  itself appends is trusted, so a proxy that appends an address it resolved
  from another client-supplied header (Apache's default `ProxyAddHeaders On`
  after `mod_remoteip`, for one) still lets the client choose. See spec §7.5,
  requirement 6.

**On the backend port.** `127.0.0.1:33333` sits inside Linux's default ephemeral
range (`32768–60999`), so the kernel may transiently assign it as an outbound
source port while the service is stopped and block it from rebinding —
intermittent, self-clearing, and painful to diagnose. Reserve it
(`net.ipv4.ip_local_reserved_ports`) or choose a port below the range.

**Self-hosters are not held to the Apache specifics**, only to the six
requirements above — and the fifth is one this project can only guarantee for
the deployment it runs. A self-hoster who serves plaintext cannot be detected
from the client: an `https` endpoint whose proxy *also* answers on `:80` is
indistinguishable from one that does not. What protects that user is the
client's own refusal to use a plaintext endpoint or follow a plaintext hop,
which is why the guarantee is stated on both sides rather than either. The
client waives TLS for `localhost`/`127.0.0.1` (spec §8), which lets a
self-hoster test on one machine without a certificate — it does not extend to a
working self-hosted sync, since a second device does not see the first as
`localhost`. Self-hosting real sync therefore needs a certificate the client
will accept. The recommended cross-platform route is a name the self-hoster
controls with a certificate issued over the DNS-01 challenge, which works for
a name resolving to a private address provided the local resolver's rebinding
protection permits it. A private CA installed into the OS trust store is a
genuine alternative on Windows, macOS and Linux — `dart:io` honours the
platform store there, and the in-app trust-anchor ban does not reach trust the
operating system extends — but it does not work on Android, where only
`/system/etc/security/cacerts` is read, and needs a hand-trusted configuration
profile on iOS. It is also available rather than recommended even where it
works: a private root lets whoever holds its key forge any TLS connection that
machine makes, not just this app's, which is a larger exposure than the in-app
affordance spec §5 refuses. So the cost falls on sync sets containing a phone,
which is most of them. That cost against hard constraint 4 was put to the
maintainer and accepted, with certificate pinning recorded in spec §10 as the
way to remove it later.
A non-default port is permitted on a
configured endpoint, though the redirect rules only follow default-port hops,
which is harmless for an API that never redirects.

## Rationale

### Why not end-to-end encryption

It would let us hold venue addresses and contacts as ciphertext we cannot read,
which would solve the hardest constraint outright. It is out because of
constraint 1: reintroducing confidentiality crypto reverses #536, makes the
honest answer to "does your app use encryption?" *yes*, and may owe an annual
BIS self-classification report. The cost is that private fields do not sync at
all. We accept the cost.

### Why not a change log, or a version control system underneath

A change log is the textbook answer and it is more machinery than it looks. It
requires ordering across devices with no trustworthy shared clock (Lamport or
vector clocks), compaction — the log grows without bound, so you build snapshots
*as well* — replay determinism across app versions, and versioning of the
operations themselves alongside the schema. Conflicts stop being rare because
you have built the apparatus to reason about them.

Using git as the substrate was considered seriously. It solves distributed
asynchronous merge, deduplicates by content address, deltas efficiently, and is
trivially self-hostable. It loses on two points:

- **Git is designed never to forget, and this feature's entire purpose is a hard
  privacy boundary.** If a device-local field ever reaches the store — a
  classification bug, a bad merge — snapshots recover, because the next upload
  simply does not contain it and the offending blob becomes unreferenced. That
  recovery is not automatic in every topology: a blob is reachable while *any*
  manifest for its store references it (spec §7.3), and a manifest has no
  lifetime of its own inside an active store, so a device that syncs once and is
  never used again pins the blob it named until the whole store reaches its
  30-day disuse TTL or the user wipes it. Bounded and operator-clearable, then,
  rather than self-healing. In git it is permanent in the object store of
  every clone, and removing it means rewriting history everywhere — one server
  the operator controls against every clone anyone ever made is still the
  decisive difference, and it is the reason this point survives its own
  correction. Building our strictest privacy guarantee on a substrate engineered
  to make deletion hard is the wrong foundation.
- **Git merges text line-by-line.** Our records are structured. A three-way merge
  of two edited JSON documents produces conflict markers, which is a corrupt
  document; avoiding that means a custom merge driver that implements per-record
  last-writer-wins — at which point git supplies transport and history, not
  conflict resolution.

Dependency weight is a secondary concern: the only pure-Dart implementation is
`git_on_dart` (v0.1.4, single maintainer, MIT); the alternative is libgit2 via
FFI, which means native builds on five platforms.

**Content-addressed blobs keep the good part** — deduplication and cheap deltas
— without the merge machinery or the permanent history.

### Why per-device manifests rather than one shared snapshot

A single shared snapshot halves storage but needs optimistic concurrency:
uploads rejected when the store changed underneath, clients re-merging and
retrying. Per-device manifests remove the possibility of clobbering entirely and
keep the server a dumb key-value store. Because blobs are content-addressed, the
storage saving of a shared snapshot largely disappears anyway.

### Why a diceware ID rather than a system-minted opaque one

A purely system-minted ID (`k7m2-9xqp-4wnf`) removes the "is this user data?"
question by construction. A purely user-supplied one is memorable but guessable
and can contain personal data.

Diceware is not a compromise between them — it is both properties at once:
generated, it is high-entropy *and* memorable *and* speakable over the phone,
which matters for a user pairing a device with no camera. Allowing an override
respects users who want a memorable ID, and the structural four-word rule stops
the override from being an obvious foot-gun. It cannot stop a determined one:
the strength score warns and does not block, so a user who insists on four weak
words gets them.

### Why the epoch is random rather than monotonic

Two arguments, either sufficient.

**Self-hosting makes counters meaningless.** Two independent servers can both
hold a sync ID named `correct-horse-battery-staple`. A device holding "epoch 3
from server A" that meets "epoch 3 from server B" concludes nothing changed and
three-way merges against an unrelated store — the data-loss bug in a different
guise. Counters are comparable only within one authority; this design has no
single authority. 128-bit random values collide negligibly across any number of
servers, and re-pointing the endpoint correctly becomes a fresh attach.

**A counter contradicts the retention rule.** To increment, the server must
remember the previous value for a sync ID *after* that ID has expired —
retaining `syncId → lastEpoch` indefinitely. That is persistent data about a
user beyond 30 days, specifically about IDs we promised to forget.

Timestamp-based monotonicity avoids the persistence problem but leaks store
creation time, depends on the server clock never stepping backwards, and at
second granularity two re-creations within one second produce identical epochs —
collision on exactly the axis where collision causes data loss.

What ordering would buy is rollback detection. With union semantics and
locally-held tombstones a rollback is largely self-healing, so it buys little. If
it is ever wanted, add an advisory creation timestamp as a separate field rather
than overloading the epoch.

### Why full sync of imported dances

The case for carrying public-source dances as references was bandwidth. Measured
rather than assumed: an archive-format dance is ~1.5 KB, so 11,500 dances is
~17 MB uncompressed and 3–4 MB gzipped — and under delta sync that is a
**one-time** cost, with subsequent syncs moving only what changed. At 500 users
that is ~8.5 GB, which is pennies a month.

Against that, reference-passing costs per-dance "is this still pristine?"
tracking, a failure mode where a dance silently does not arrive because the
source is slow or gone, and — decisively — **it breaks the app's offline
promise**. A caller in a hall with no signal opening a dance that is not there
is a worse outcome than 17 MB.

Licensing was considered and is not a driver: choreography is not copyrightable,
and The Caller's Box's permission tiers are a social convention rather than a
legal constraint. Separately, the app already imports non-`full`-tier dances as
metadata-only stubs because the source serves no figures for them.

The reference-passing variant is recorded here and as a revisit trigger, not as
an open choice: it returns only if hosting cost stops being trivial.

### Why Dart for the server

Go produces the nicest artefact to self-host — a single static binary — and Rust
is a defensible choice. Both lose the property that decided it: the allow-list of
shareable fields would have to be maintained by hand in a second language,
which is exactly the drift the classification registry exists to eliminate. A
Dart server imports the registry.

Managed object storage plus a small function would mean nothing to patch, but
makes self-hosting materially harder, which constraint 4 forbids.

## Consequences

### Easier

- A caller edits on a laptop and finds it on their phone, with no files.
- Adding a device is nearly free: one small manifest, and blobs are shared.
- The privacy boundary is enforced at both ends from one registry.
- Self-hosting is a first-class, visible option rather than a hidden flag.
- The server is small enough to reason about: no merge logic, no locking.

### Harder, and knowingly accepted

- **Sharing is not collaboration.** Two people on one sync ID works — it falls
  out of the layout, and blocking it would be more complex than allowing it —
  but merging is last-writer-wins with no attribution and no prompt. If two
  people edit the same dance, one edit disappears silently. This must be said at
  pairing time, not discovered.
- **The sync ID has no recovery and cannot be taken back.** Lose the ID and the
  store is unreachable; once someone else has it there is no way to take the ID
  back, so to stop using that address, set up a new phrase on every device.
  That alone does not remove what the store holds, because it leaves the old
  store readable by whoever has the phrase — wipe is what removes the content, and it is the only remedy that
  acts at once (§5.3). The two are complementary, not alternatives.
- **Device Sync is not backup.** With a 30-day-of-disuse TTL the store is a relay with
  a grace period, not an archive. The file backup remains the recovery path and the UI
  must say so.
- **30 days of disuse is a liveness requirement on the user.** A caller who does
  not open the app for five weeks is told that the store no longer exists and
  may have expired or been removed, and chooses whether to create a replacement.
  Confirmation leads to a fresh attach and possibly a dedupe review; declining
  makes no creation request. The UI should also warn as expiry approaches.
- **Venues sync partially**, and correct behaviour looks like data loss.
  Mitigated by a persistent hint, not eliminated.
- **We now operate infrastructure**, with the uptime, abuse and cost that
  implies — mitigated by the app working fully without it.
- **The server must be deployed before any client that adds a `shareable` field,
  settings key or key prefix, or a record kind, or writes an existing field as
  another JSON type** (sync-spec.md §7.2). The server
  validates blobs against an allow-list generated from the same registry, and
  none of these bumps the wire version, so a client released ahead of the server has every affected blob
  rejected — visibly, since that rejection is surfaced to the user and not
  retried. This binds release ordering for every future schema change, and it
  applies to self-hosters too: their upgrade has to lead the app's, which is a
  real obligation to document rather than a deployment detail.

  > **Amended 2026-10-02.** The rejection is still surfaced and never retried,
  > but it now says which side has to act, because the client knows whether it
  > is on the default server. On the default server it tells the user this
  > version of the app is newer than the server, that their changes are saved
  > on the device, and that they will sync once the server is updated; on a
  > self-hosted server it asks the user to update that server. Previously both
  > got one generic "different versions" message that told the user to update
  > the app, which on the default server is the side already ahead. Decided by
  > Isaac (maintainer) in planning; the wording is in sync-spec.md §6.12.
  > Separately, a peer whose envelope `v` is newer than this device's is now
  > reported as its own condition, `newerWireVersion`, asking the user to update
  > *this* device (sync-spec.md §6.9).
  > **Amended 2026-10-12.** An older build no longer refuses a record because a
  > newer one added a field: it keeps the fields it does not sync beside the
  > record and shares them back unchanged, so they survive its own edits
  > (sync-spec.md §6.7, schema v39 `retained_sync_fields`). It still refuses a
  > record it could not put back exactly — new keys inside a dance's figures —
  > and leaves to a newer device any tie it cannot judge. Decided by Isaac
  > (maintainer) in planning the change: kept parts are classified the most
  > cautious way that can still travel, a known-but-private field is kept like
  > an unknown one, and a setting this build does not sync is kept whole.
- **Settings sync requires a schema migration, and it should ship first.**
  `settings` is `(key, value_json)` with no timestamp, so the `updatedAt`
  conflict rule cannot reach it. The sync migration adds `updated_at`, stamping existing
  rows at migration time.

  **Sequencing is deliberate: the migration lands before any other sync work**,
  on its own. Its real scope, stated honestly after an earlier draft understated
  it: `settings` gains `updated_at` **and `deleted_at`**, and the five kinds
  that lack them — choreographers, tags, published sources, custom-field defs,
  venues — gain both, with their repositories converted from hard delete to
  soft. All eight syncable kinds additionally gain `existence_at` for the
  provenance gate, which brings `dances` and `programs` into the migration for
  that one column. That is eight tables and twenty columns, plus six
  `_db.delete(` call sites, not one column. It remains the only change to the
  schema of tables that have **already shipped**, which is the property that
  makes isolating it worthwhile — the rest of the programme adds §3.2's six
  sync-local tables, which are new and empty at creation, and W18 rewrites
  values in existing rows without altering their schema. Those are real work and
  W18 is a genuine data migration, but neither carries the risk this one does,
  of altering a table users already have rows in; it is defensible on its own
  terms, so nothing is wasted if the programme stalls; and — the real reason —
  it defuses the one-time ordering wart. Because each device stamps at *its own*
  migration time, the device that upgrades last would otherwise win every
  settings conflict on first sync. That only holds while the stamps still encode
  migration order. Shipping it early means users spend the intervening releases
  changing settings for real, and every real change overwrites a migration stamp
  with a meaningful one. The gap between releases is what fixes it, so earlier
  is strictly better.

  **It is also not a mechanical conversion**, which an earlier draft implied by
  naming `DanceRepository` as the pattern to copy. Dances are the *parent* in
  these cascades and the five converting kinds are on the other side of them, so
  each needs its own decision. Two consequences are load-bearing: soft-deleting a
  tag no longer fires the FK cascade that cleared `dance_tags`, so every read
  joining through to a soft-deletable parent must filter on `deleted_at` or a
  deleted tag stays silently attached to every dance; and the existing referential
  guards, which refuse to delete a still-credited choreographer, are **kept**
  rather than relaxed — a tombstone applies at once where the entity is
  unreferenced, and where it is still cited the receiving device holds the
  deletion **pending**, keeping the row live locally without republishing it,
  and applies it when the last citation goes.

  The obvious alternative — let the still-citing device republish the entity as
  live — reverses the user's deletion permanently: republishing advances
  `updatedAt`, so it out-ranks the tombstone, the deleting device downloads its
  own deletion back, and nothing ever re-tombstones because the user already
  deleted it once. Holding the deletion pending keeps the guarantee that no dance
  credits a tombstone without buying it by resurrecting deleted data.

  A held deletion is cancelled by a **deliberate user edit**, and — by a later
  maintainer decision — by an **inbound revival that out-ranks it**. Both are
  ordered by the same `existenceAt` timestamp that travels in the blob envelope:
  when two copies disagree about whether a record exists, the greater
  `existenceAt` decides, and its `deletedAt` says which state that is. This
  paragraph originally named only the local edit, which conflicted with that
  comparison — a peer's revival could win it and still be undone, because the
  held row survived and re-applied the deletion once the last citation cleared. Several sync mechanisms advance
  `updatedAt` without a user touching anything — reference rewriting,
  merge-by-recency, the dance merge's scalar recency — so a plain recency rule
  would let a third device silently reverse another's deletion.

  Three properties of that field are load-bearing. It **travels**, because
  extending the rule to *applied* tombstones made it cross-device: a receiver
  must judge a peer's write, and a fresh-attaching device has no local history to
  judge it from. It is a **timestamp rather than a flag**, because the content
  invariant guarantees later sync writes to the same record, each of which would
  overwrite a boolean and erase the revival it recorded. And it **decides alone**
  rather than qualifying the recency comparison: a first attempt added it as a
  second condition ANDed with `updatedAt` recency, where the recency term could
  block the outcome before the hardened term was ever reached, so a deliberate
  un-delete from a slow-clocked device was still silently reverted. Hardening one
  term of a conjunction hardens nothing.

  It is *stamped* only by a local existence **decision** and by no sync-apply
  path — applying a peer's blob copies that peer's value rather than minting one
  — which makes deletions sticky: an edit made on a device that never learned of the
  deletion is swept up when it arrives — recoverable from Recently Deleted, but
  not announced. Chosen because a deletion silently reversed on every device is
  both worse and harder to notice than an edit that follows its record into the
  bin. It costs an `existence_at` column on all eight syncable kinds, which is
  why the migration is eight tables rather than six.

  A local live↔deleted transition is the usual such decision, but not the only
  one: cancelling a **held** tombstone by editing the record is an existence
  decision made while the row stays live throughout, and it stamps for the same
  reason a revival does — the record must outrank the tombstone on the peer that
  still holds it (#1356).

  It is stamped **causally rather than from a bare clock** — every transition
  lands strictly after the value already on the record,
  `max(now, currentExistenceAt + 1 tick)`, in **both** directions, where a tick
  is the smallest interval the timestamp column can represent (one second, since
  drift persists these as unix seconds). A revival is
  necessarily *after* the deletion it supersedes, since the device had to receive
  the tombstone to revive from it, but on independent clocks a slow device would
  stamp it earlier and silently revert a deliberate un-delete; the reverse skew
  would stop a device deleting a previously revived record at all.

  Because it decides a question several code paths reach independently, it is
  restated on each of them rather than in one place: the steady-state merge,
  fresh attach, collision reconciliation, dance dedupe, record creation, the
  migration backfill, and inbound validation. The design carries that list as a
  table, since the alternative — found by experience — is discovering the paths
  one at a time. The backfill in particular must not inherit `updated_at`, which
  would reintroduce the content-versus-existence coupling this column exists to
  break, through the migration itself.

  **One migration consequence is accepted rather than fixed.** Live rows are
  backfilled with a per-device constant sampled when the migration runs, so a
  device that deleted a record before migrating carries a tombstone dated earlier
  than a peer's untouched live row — and on first sync the live copy wins and the
  record returns. The maintainer accepted this on the grounds that beta installs
  all reach the sync-capable contract before the first stable release. Recorded
  here because it is not confined to the migration window: the constant remains a
  record's operative existence value until that record next changes state. A
  hardcoded pre-release constant instead of a sampled clock would remove it.

  **A badly wrong clock is repaired rather than tolerated.** Because the field is
  monotone, a device that stamps a record from a broken clock poisons it
  permanently — correcting the clock does not help, since the `max` preserves the
  bad value. Such a record is quarantined and **restamped on the next sync pass
  above the greatest value its peers actually hold**, preserving the local
  live-or-deleted state and needing no user gesture.

  Repairing against observed peer values rather than the local clock is the
  load-bearing part. An earlier version reset from the clock and justified it by
  the poisoned value having been "rejected everywhere" — which does not follow,
  because rejection is a per-receiver test against a per-receiver clock. A value
  merely *ahead* of local time, but under the threshold, is accepted by every
  peer, so a clock-based reset could land below one still in circulation and
  silently revert a deliberate deletion: the failure this field exists to
  prevent, reintroduced by its own repair path.

  **Repair therefore reads no clock at all**, and rebuilds **only the fields the
  local clock says are impossible** — a record is quarantined, and an inbound
  blob refused, when `existenceAt` *or* `updatedAt` exceeds `localNow + 24h`.
  Refusing both fields at the door is load-bearing rather than tidy: repair
  sources values only from peers, so a poison allowed into circulation becomes
  the only value there is for that record and turns into stable consensus with
  nothing honest left to adopt. With both refused, a poisoned value can only ever
  be **local**, which is the property that makes the rebuild decidable at all.

  Each field is then rebuilt from peers that are sound **in that same field** —
  an ordinary edit poisons `updatedAt` while leaving `existenceAt` untouched, so
  a single filter would select a peer that is sound in one and poisoned in the
  other — and each is keyed on the signal that answers its own question:
  `existenceAt` on live-or-deleted agreement, because only a local existence
  decision can poison it; `updatedAt` on whether local content still matches **this device's
  own baseline**, because only a local write can poison it, and the baseline is
  what tells a device whether it wrote.

  ("Ordinary edit" here means one that decides nothing about existence. The one
  edit that does — cancelling a held tombstone, #1356 — writes `existenceAt`
  from the local clock like any other local decision, so it can poison that
  field too. It is still a *local* write, which is all this rebuild depends on.)

  Two further details of that comparison are load-bearing rather than
  incidental. It is scoped to the record's **`body`**, not the whole blob: the wire hash covers the
  timestamps, and poisoning *is* a timestamp-only change, so a whole-blob
  comparison reports "differs" for every quarantined record and the classifier
  collapses to "I edited" — the same comparator that, pointed at a peer a round
  earlier, could never report "equal". And a baseline entry advances only once a
  peer is observed to carry that hash, because "what I last uploaded" and "what
  we last agreed" came apart the moment inbound rejection widened: with no
  failure signal back to a sender, a device could baseline a blob every peer
  refused, then later compare a poisoned record against a baseline written by the
  very write being repaired — matching, adopting an older timestamp, and
  stranding newer content where the strict-`>` gate moves nothing either way.

  A record with **no** baseline entry is resolved by comparing local content to
  the peers' — sound only where this device has *never agreed*, since staleness
  needs an agreement for the peers to have moved past. That precondition is
  stated as itself rather than as "there is no entry", because five paths clear
  an entry and only one carries it: a record agreed under the previous scheme has
  a wire hash and no body hash, and takes the wire-hash path or stays
  quarantined; a wholesale-wiped baseline routes through fresh attach, where
  quarantine and repair run before the union against an empty baseline, so a
  wiped record is treated as never agreed (amended 2026-12-22, when the
  maintainer chose the client's order; this used to say the baseline is
  repersisted first). A legacy full-body
  baseline is different: its body was never retained, so it cannot be migrated
  by clearing only the body hash or inventing a replacement. The client drops
  that old epoch-scoped baseline and routes through fresh attach; W9 comparison
  hashes then start absent and fill only after a peer's agreement is observed.

  A quarantined record is also never uploaded: a device does not publish a value
  it has judged impossible. Its **manifest entry falls back to the last agreed
  hash**, though — withholding a blob and withholding a manifest entry are
  separate acts, and advertising a hash no peer can fetch or omitting the record
  outright would each break something the pending-tombstone rule already settled.
  Its value is excluded from arbitration and the local row retained, never
  replaced, since a poisoned timestamp can accompany genuinely newer content —
  in a fresh attach's union and in the steady-state merge table alike, since
  otherwise a poisoned `local.updatedAt` no honest peer can exceed would freeze
  the record while appearing to participate. A record citing a quarantined
  entity with no agreed fallback is withheld with it, or a peer's batch fails at
  COMMIT on the cascading foreign key. When an agreed fallback is advertised,
  the referenced address remains in the manifest, so database-enforced
  dependents may publish while the quarantined root's current blob remains
  withheld. Before publishing a fallback, the client probes its wire hash
  through `POST /v1/blobs/missing`; if the store reports it missing and this
  device has no body for that hash, this pass treats the root as having no
  usable fallback, omits it, and recomputes the same closure. If the body is
  locally available, it is uploaded before the manifest is published.
  No-fallback withholding is computed as a fixpoint over the publish set, since
  the citation graph is multi-hop, and excludes `Programs.venueId`, which is not
  a database foreign key. A dangling value is handled differently depending on
  how a program reaches this device: the archive restorer's import paths
  resolve-or-null it before persisting, so a restored program never actually
  carries one, while the inbound sync apply persists it verbatim and reports
  it, since nulling a peer's content without advancing its `updatedAt` is not
  I1's one content-derived exception and would leave the record at an
  unresolvable equal-`updatedAt` conflict on every later pass (sync-spec.md
  §6.5, §6.7). That withholding does not
  resolve itself: an entity created while a clock was broken has no peer copy
  to repair against, so it and everything citing it stay unsynced until the
  user writes to it again. The report says how many records each one holds
  back, because otherwise the only symptom is a collection that quietly stops
  syncing. And an advertised fallback never counts as agreement: it is this
  device's own hash coming back to it, and treating it otherwise would populate
  a baseline from the poisoned content it exists to repair.

  **Choosing those classifiers was the substance of the decision.** Neither
  field carries a signal separating a value poisoned by a broken clock from a
  genuine one, so no comparison of magnitude can tell them apart; plausibility
  against the local window can, and that is what selects the fields to rebuild.
  Two earlier drafts then reached for the nearest observable to decide *how* to
  rebuild: live-or-deleted agreement, which is orthogonal to
  poisoned-versus-genuine, and content differing from the peer's, which is
  orthogonal to edited-versus-stale — and worse, anti-correlated with it, since
  a poisoned discriminator wins every content merge and so manufactures the
  staleness that inverts the signal. The baseline was already in the design,
  already distinguishing "I changed this" from "I haven't caught up", and is
  the signal the question actually turns on.

  A successor draft kept a `localNow` fallback for the case with no acceptable
  peer copy, and that single branch reinstated the whole failure for a clock
  wrong in the *past* direction: quarantine and acceptance are one-sided upper
  bounds, so a device stuck in 2000 finds every healthy record and every peer
  value out of range, rewrites its collection downward, and loses every
  subsequent deletion to a peer's live copy.

  When every value observed in a pass lies outside the local window, the device
  is the outlier rather than the fleet, and it says so: **clock-suspect** is a
  derived, per-pass **diagnostic**, needing no schema and clearing itself as soon
  as an acceptable value is seen. It gates nothing — once the `localNow` fallback
  was removed, repair already could not proceed without an in-window peer value —
  and it restricts nothing: the device goes on creating and editing normally,
  because refusing user writes over a fault the user cannot see would trade a
  contained, loud problem for an unusable app. Its purpose is to name the one
  pattern the user can actually fix. And **zero** observed peers is not
  clock-suspect: with no fleet there is nothing to be an outlier against, so a
  solo install simply has no repair path and its records stay quarantined until a
  peer attaches.

  A clock that is never corrected is the worse case and does not self-heal: such
  a device stays clock-suspect indefinitely, quarantines more records as its
  peers legitimately transition things, and — if it is wrong in the *behind*
  direction — rejects the fleet's honest values on first attach before it has any
  local state to quarantine at all. A persistently *fast* clock is the third
  direction and needed its own detector: it never quarantines its own records and
  never sees a peer above its inflated ceiling, so widening inbound rejection
  made its blobs refused everywhere while the device itself was told nothing. A
  device therefore also reports when its own values sit far above every peer's.

  > **Amended 2026-12-22.** The detector is not a comparison of values
  > (sync-spec §6.9, as amended 2026-10-02). A device reports, peer by peer, a
  > peer that has published at least twice since a record was published here and
  > still does not carry it.

  All three stay contained to the affected device, none can silently reverse
  another device's work, and each is now surfaced on the device whose clock is
  wrong rather than on the peers that cannot fix it. The only real remedy is the
  user's clock; the design surfaces it rather than guessing around it.

  It is a **separate column** rather than a reuse of `deletedAt` because that
  field is a retention timestamp with real consumers — the purge sweep and the
  Recently Deleted countdown both read it — so stamping it forward could pin a
  record in the future, never purge it, and defeat the retention this design's
  privacy posture depends on. `updatedAt` and `deletedAt` keep ordinary clock
  semantics; only existence ordering is causal, because a wrong winner there
  reverses a deletion everywhere rather than costing one recoverable edit.

  **Restoring a backup drops the sync baseline**, forcing a fresh attach. Restore
  writes straight to the repositories, outside the merge engine and with no
  knowledge of tombstones or the baseline, so after one the baseline's claim
  about what this device agreed with its peers is simply false. Left in place it
  produced a device that republished a restored-but-deleted record forever,
  diverged from every peer with no error and no way back.

  The pending marker, the id aliases and the review queue are each persisted,
  classified `deviceScoped`, scoped to the store, and land beyond the sync
  migration — except
  the retained tombstone bytes, which are `shareable`, since they are record
  content that is re-uploaded rather than device bookkeeping.
  `pending_deletions` deliberately survives an epoch
  reset — a pending-held row is still *live* locally, so clearing it and then
  re-uploading every local record would republish the entity and discard the
  user's deletion — and is uploaded as a tombstone on fresh attach, exactly as it
  is advertised as one in steady state.

  A fourth table, `published_records`, records which records this device has
  published, so that the surviving hard-delete paths can fall back to a
  tombstone rather than removing a row a peer still holds live. It is
  `deviceScoped` and beyond the sync migration like the others, but it is
  **not** scoped to the store and is never cleared: it records that bytes left
  this device, which a detach does not undo — detach forgets the sync ID
  locally, and every record this device published stays downloadable by every
  peer. Its manifest stays on the server unless the detach clean-up removes it,
  which it does only when every entry is already carried, at the identical
  hash, by another device's manifest (spec §3.3) — so either way some manifest
  still names the record.

  > **Amended 2026-12-22.** What it records is that a record was selected for
  > publication, not that bytes left this device. It is written before any
  > upload, so a pass that then fails can mark a record no peer can fetch; that
  > over-mark is deliberate (sync-spec §3.2).

  A device holding a deletion pending advertises the entity as a **tombstone**
  rather than omitting it. Omitting it stops the resurrection but leaves the
  manifest referentially incomplete — the device still advertises the dances that
  cite the entity, and a fresh-attaching device that cannot resolve the author
  fails its whole batch on the cascading foreign key. Publishing the tombstone
  makes the same claim while keeping the target addressable.
- **Id aliases are pruned on content, not on a clock — a reversal.** An earlier
  version of this design bounded alias retention by the oldest attached device's
  last-sync watermark, said to be returned by `GET /v1/store`. It is not: that
  endpoint returns epoch, device list and quota usage, the server's only
  timestamps are an aggregate `last_seen` refreshed by any device and a
  per-manifest `written_at` recording when a device last *published* rather than
  last caught up, and the quantity actually wanted is a function of the peer's
  baseline, which is `deviceScoped` and never leaves it. No endpoint could return
  it.

  An alias is now retired once **no current peer manifest lists the losing id**,
  which reads only the manifests every pass already fetches. Recorded here as a
  reversal rather than silently corrected, because the superseded rule was stated
  with equal confidence and a reader deserves to see which way the decision went.
  Its one residue is operational and disclosed: a device that stops syncing
  without being removed pins its aliases indefinitely, so pruning depends in
  practice on dead devices being removed. Settings ▸ Device Sync ▸
  *Other devices* is where a user does that, issuing `DELETE /v1/manifests/{deviceId}`
  for the peer they pick (issue #1360).
- **Applying an inbound record must not erase what it omits.** A blob correctly
  omits `deviceLocal` fields — and the repositories' `upsert` methods write
  *every* column, which is right for a local restore and destructive here. A
  remote edit to a venue's website would otherwise null its address and both
  contact blocks on the device that owns them. Apply is therefore
  read-modify-write inside the apply transaction, overlaying only the fields the
  blob carries. The serialiser hazard and this deserialiser hazard are
  symmetric, and the second is the more dangerous: it destroys the user's own
  data rather than exposing it.
- **Settings whose value is a whole collection collide as a unit.**
  `custom_dialects`, `custom_themes`, `shorthand_mappings` and
  `walkthrough_snippets` each hold an entire set behind one key, so
  last-writer-wins on a changed/changed conflict would discard one device's
  complete set.

  > **Amended 2026-10-02.** This was accepted with no review queue. It is now
  > routed to the user's choice whatever the two timestamps
  > (@ibanner56's ruling; spec §6.3), because the first pairing of two
  > long-established devices is exactly the case that would lose work. What
  > remains accepted is that the choice is between whole sets: the user
  > keeps one device's dialects, say, not a merge of both.
  >
  > **Amended 2026-10-05.** That remaining limitation is withdrawn
  > (@ibanner56's ruling): the user may also **combine both**, keeping every
  > entry from each device's set and choosing a version only of entries both
  > changed (spec §6.6, *Conflict choices*). A combination longer than the
  > library keeps is refused rather than truncated. Any choice can also be
  > undone by reconsidering it between the same earlier versions, held in
  > memory only; because a written choice is already the newest version
  > everywhere, undo cannot restore "undecided", so it reopens the choice and
  > writes only when the user chooses again.
  >
  > **Amended 2026-10-15.** A fifth key joins them: `compound_shorthands`,
  > the user's shorthands for their own compound figures (#709), compared and
  > combined token by token like `shorthand_mappings`.
  >
  > **Amended 2026-10-16.** A sixth joins them: `user_figure_shorthands`, the
  > user's shorthands for their own new figures (#1023), compared and combined
  > the same way.
  >
  > **Amended 2026-12-22 (#2248).** Two more joined on 2026-11-19, making
  > eight: `custom_dialects_ecd` and `custom_dialects_square`, the dialect
  > libraries for English country dance and for squares.
- **Re-attaching to the same store can leave the previous attachment behind
  as an inactive device.** Because each attachment has its own device ID, an
  old manifest left on the server stays under the old identifier. It shows
  under *Other devices*, occupies one of the store's 32 device slots, keeps its
  blobs reachable, and — since it lists this device's own hashes — counts as a
  peer that already carries them in the baseline advance. It lasts until a user
  removes it there or the store is reaped. Recognising it as this device's
  would need the very link between attachments the per-attachment identifier
  removes, so it is mitigated rather than fixed.

  > **Amended 2026-10-02.** Mitigated by the detach clean-up (@ibanner56's
  > ruling, from a planning session): after the local clear has committed,
  > detach makes one best-effort, background attempt to
  > `DELETE /v1/manifests/{self}`, and only when every entry of that manifest
  > is carried, at the identical hash, by another device's manifest (spec
  > §3.3). This changes a guarantee this ADR used to state — that detach sends
  > no request — and it is safe because of that condition: the removal makes no
  > publication unreachable, since another manifest still names every one, so
  > nothing a peer could still fetch is lost. When the condition does not hold,
  > when the device is offline or on mobile data with *Sync only on Wi-Fi* on, or
  > when the attempt fails, the old entry remains as described above and is
  > removed under *Other devices*. A new pairing cancels the attempt, so the old
  > and new identifiers are never used side by side, as does turning Device
  > Sync off, and it is never retried.
  >
  > A leftover manifest reads as *asleep* in the per-peer judgement (spec §6.9),
  > so it no longer hides a warning: the warning is now raised per device that
  > is publishing but not taking changes. What it still does is under-count the
  > *Other devices* "waiting" line for itself, by every record unchanged since
  > it was left behind.
  >
  > **Amended 2026-10-02, later the same day** (@ibanner56's ruling). A
  > carrier must also have been written strictly later than this device's own
  > manifest (spec §3.3, condition 5). The ruling was "no earlier than";
  > strictly later is my narrowing of it, made in review, because
  > `writtenAt` is stored to the whole second and a leftover from an
  > attachment replaced within one second would otherwise read as equal and
  > still count. Without that, this device's own
  > leftover from an earlier attachment — the same hashes, written earlier —
  > could be the only carrier, and removing the current manifest would leave
  > those records only there, one *Other devices* removal away from existing
  > nowhere but this detached device. The floor compares two devices' clocks,
  > so a live peer with a slow clock, or one that published in the same
  > second, can also fail it; the clean-up then skips, which costs one
  > leftover entry, never data.
- **Any holder of the sync ID can impersonate a device or wipe the store.**
  Manifest `PUT` accepts a caller-chosen device id, and the same sync ID is
  all `DELETE /v1/store` asks for. This is inherent to the one-address model
  rather than an oversight, and it is stated here as explicitly as the read-access case
  because the write-access case is the one that destroys data.
- **A deletion can sit unapplied on another device indefinitely.** Because the
  referential guards are kept, a device that still cites a deleted choreographer,
  tag or source holds the tombstone pending rather than applying it — and the
  user is not told why. Two devices then legitimately disagree about whether the
  entity exists, until the last citation is removed.

  This is the deliberate trade against the alternative, which is worse and less
  visible: letting the still-citing device republish the entity would reverse the
  deletion everywhere and permanently, because a republish out-ranks the tombstone
  and nothing re-tombstones afterwards. A deletion that is *late* is recoverable;
  a deletion that is silently *undone* is not. Revisit if beta users report
  deletions that appear not to take.
- **Collision reconciliation merges silently, and one class of field is
  destroyed.** When two devices independently created the same choreographer, tag
  or custom-field definition, applying the peer's copy keeps one UUID and drops
  the other row. Chosen deliberately for beta: the collision is common and a
  prompt per entity would be noise.

  The `shareable` fields on the losing row — `name`, `website`, `notes` — are
  clobbered but not lost, because they travel: a copy survives on the peer that
  published them. The **irrecoverable** fields are the `deviceLocal` ones —
  `choreographers.email`, `choreographers.location` and `deceased`. Those are
  never serialised, so no copy exists on any peer or on the server, and dropping
  the row holding them destroys them outright. That is third-party contact data,
  the precise category this whole feature exists to protect, so reconciliation
  **coalesces the loser's `deviceLocal` fields onto the survivor** before
  dropping it rather than accepting the loss.

  This was stated backwards in an earlier draft, which named `website` and
  `notes` as the vanishing data — the two fields that are in fact recoverable —
  and omitted the three that are not. The correction matters beyond accuracy: a
  symmetric tie-break means the incoming UUID wins about half the time, and those
  are exactly the passes in which the row holding the local contact data is the
  one dropped.

  Coalescing is confined to **independently created duplicates**, and the reason
  is structural rather than a judgement about likelihood. In that case only one
  row can hold `deviceLocal` values at all — the incoming blob never carries
  them — so coalescing preserves data and cannot blend it. A *rename* that
  collides is the opposite: two pre-existing local rows, each possibly holding
  contact details for a different real person, so merging them would attach one
  non-consenting third party's email and location to a row representing someone
  else. That path is therefore not silent and not coalesced; it goes to the
  review queue. A rename that happens to collide is rare enough that this asks
  the user close to never.
- **Venues and published sources can duplicate.** Neither has a `UNIQUE` natural
  key, so there is nothing to reconcile against: the same hall created on two
  devices arrives twice. Deduplicating them would need the fuzzy matching the
  import pipeline uses, which is deferred.
- **A deletion can still resurrect across a long absence.** Tombstone retention
  is floored at the sync window while Device Sync is enabled, which covers the ordinary
  case. A device offline for longer than that returns to a fresh attach, where
  union is additive and no tombstone survives anywhere to contradict it. There is
  no fix inside this design that does not amount to unbounded tombstone
  retention.

  > **Amended 2026-12-22 (#2053, #2061).** No longer true of a record that has
  > been published: its tombstone is kept. For a dance or program, the content
  > is blanked when the user deletes it permanently (maintainer, 2026-10-29) or
  > when it expires (maintainer, 2026-10-30), and the tombstone stays published
  > (sync-spec §3.2). A device returning after a long absence meets that tombstone at its fresh
  > attach. A deletion can now come back only if no device still attached holds
  > its tombstone.
- **The operator can read a store if they choose to.** The design exposes only
  sizes, device counts and activity timestamps, but content is plaintext, so
  access is a matter of policy rather than capability. A break-glass path for
  abuse investigation exists, is logged, and is disclosed in the privacy policy.
  The log lives in a **separate database** — so reaping a store cannot destroy
  the record of access to it — and holds, per access, the derived sync-ID key
  and a timestamp, and, per item the access is about to read, its kind
  (manifest or blob), the epoch, and the device ID or blob hash, never its
  content (spec §7.4). Never the plaintext ID: the store deliberately avoids
  holding the sync ID in the clear, and a plaintext log would undo that while outliving
  the stores it describes.
- **Identifiers are derived with HMAC, not a bare hash.** A bare SHA-256 of a
  sync ID is weak *because the ID is deliberately low-entropy*: at the ~2⁴⁰
  reference strength for user-chosen IDs, exhausting the space is minutes of
  commodity GPU time, so a stolen database would yield the sync IDs
  themselves. The ruling that the strength score only warns strengthens this
  argument rather than weakening it — a user-chosen ID may sit *below* 2⁴⁰, so the derived
  identifier is the only thing standing between a database leak and a working
  sync ID. Keys are therefore
  `HMAC-SHA256(pepper, syncID)` with the pepper held in server configuration and
  never in the database. This is server-side only — the client computes no MAC
  and never holds the pepper. **Rotation is a store migration, not a config
  change, and is impossible for inactive stores as specified** (only the derived
  key is retained, so there is nothing to re-derive from until a client returns).
  Versioned peppers with lazy re-keying are the proposed resolution; see
  [sync.md](../design/sync.md) → Recorded limitations.
- **Even a derived identifier is linkable, so the log expires too.** The access
  log keeps its identifiers for 30 days and then **degrades to timestamp-only
  access rows** (each read row keeping only its time and kind), preserving "an
  access occurred on this date" as a non-linkable aggregate while the linkable
  part expires on the same schedule as everything else.
- **Export compliance is unchanged, and was checked rather than assumed.** Device Sync
  adds no new cryptographic *category*: TLS is OS-provided, SHA-256 content
  addressing is hashing, and the binary already ships both plus Ed25519 for
  update-signature verification. `ITSAppUsesNonExemptEncryption = false` remains
  accurate on the analysis already recorded in
  [store-submission/README.md](../dev/store-submission/README.md) §2, which names
  the trigger that would change it — reintroducing *confidentiality* crypto. The
  server-side pepper does not enter into it: it is not in the distributed binary,
  and export declarations attach to that artifact. The tripwire is close to us,
  which is why it is written down: encrypting payloads before upload — the E2EE
  option rejected under constraint 1 — would flip the answer to yes.

  > **Corrected 2026-12-23.** TLS is not OS-provided: the app connects through
  > Dart's own networking, whose TLS library is the copy of BoringSSL built into
  > Flutter, on iOS too. Device Sync also added a PBKDF2 (HMAC-SHA256) verifier of
  > the sync IDs a device has used. The declaration is unchanged while the
  > maintainer takes advice;
  > [store-submission/README.md](../dev/store-submission/README.md) §2 has the
  > full list.
- **Silent merge is irreversible from the user's point of view.** Two records
  that pass the title-plus-choreography test become one without being shown. The
  test is strict — identical figures *and* params — so a false positive means two
  genuinely identical dances, but the user is not told it happened. Reporting a
  count afterwards ("merged 412 duplicates") is the mitigation, not a prompt.
- **New kinds of data wait for every device (added 2026-10-14, #709).** A
  record kind or shareable settings key an older build cannot hold is gated on
  a named capability: each device advertises what its build understands in a
  synced `sync_capabilities:<deviceId>` setting, and a device publishes gated
  data only while every attached device advertises it (sync-spec §6.15). So a
  store syncs new data as soon as all its devices can read it, without a
  second release to switch it on. Accepted with it, by the maintainer: a device
  that never updates holds the data back until it is removed; older peers show
  a notice about the capability record (informational on v0.7.0, a malformed
  record before that); and a device on a build without the client half of
  sync-spec §4.5 cannot join a store once the gate has opened, which the gate
  cannot see because the store lists only devices that have published.
  The first capability, `glossary.v1`, covers the user's glossary entries,
  their notes on built-in figures, the Custom Figures setting and compound
  shorthands; the build that syncs the two glossary kinds advertises it
  (2026-10-15, #709).

### Blocking prerequisite — satisfied by [#1115]

**The published privacy policy contradicted this design, and no longer does.**
`docs/dev/store-submission/privacy-policy.md` and its mirror
`site/privacy/index.html` both stated that "the current release has no cloud
sync", and both undertook to update the policy "before it ships". Both app
store listings link to them, and "before it ships" was the same too-late gate
the execution plan rejects as rule S7: a beta tester's dances would have
reached the server under a policy saying no server holds them.

Neither claim survives in either file — neither now contains the string "cloud
sync" at all — and both carry the operator-visibility and logged break-glass
disclosures §8 requires, with the 30-day linkability bound and the
structured-venue-field carve-out stated plainly.

The first Device Sync beta is now ratified as **v0.5.0-beta**, with an effective
date of **September 21, 2026**. The policy copies must be deployed with that
date **before any real user's content leaves a device** — which is the beta,
not the public release. The deployed-page check is the execution plan's
**C6** gate, the checkpoint that defines the beta. It is a prerequisite of
shipping, not of this ADR, and the remaining work is release ordering rather
than a contradiction in the published wording.

## Revisit triggers

- **Users ask for venue addresses on their second device often enough that the
  answer "re-enter them" stops being acceptable.** The options are a
  device-to-device channel (rejected here) or encryption (rejected by
  constraint 1); either would reopen this ADR.
- **Two-person sharing becomes common in practice.** Last-writer-wins without
  attribution is defensible for one person's devices and indefensible for a
  couple sharing a library; observing real use would justify per-field merge or
  conflict surfacing.
- **Storage or bandwidth on the hosted instance stops being trivial**, at which
  point the reference-passing variant for imported dances becomes worth its
  complexity. This is the decided-against alternative most likely to return.
- **The 30-day disuse window proves too short** — evidenced by users repeatedly hitting
  fresh attach after ordinary gaps in use.
- **Export-compliance rules change**, or a platform provides encryption we can
  use without a declaration, making E2EE cheap enough to reconsider.
- **A pure-Dart or well-maintained cross-platform sync primitive appears** that
  would let us delete our own merge implementation.
- **Silent collision reconciliation loses work people notice.** If beta users
  report a choreographer's `shareable` fields — website, notes — being replaced
  by a peer's version after pairing, the clobber is too aggressive and
  reconciliation needs to merge fields, or ask. A report of a *`deviceLocal`*
  field vanishing (email, location) is a stronger signal: those are coalesced
  rather than clobbered, so losing one means the coalesce is broken, not merely
  aggressive.
- **Venue and published-source duplication becomes a nuisance** rather than a
  curiosity, justifying fuzzy dedupe for the two kinds with no natural key.
- **Silent merge is observed collapsing dances users considered distinct** — for
  instance two arrangements that differ only in fields the shared choreography
  contract ignores. That would mean the equality test is too loose for sync even
  though it is right for import, and the two should stop sharing one definition.
