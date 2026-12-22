# ADR-011: Published items on Athenaeum, and import by phrase

- **Status**: Proposed (22 December 2026). Nothing here is decided. Every
  choice in it is the author's proposal, and §8 lists the questions the
  maintainer has to answer before any of it is built. No implementation
  exists.
- **Roadmap item**: none yet. Proposed for
  [issue 1423](https://github.com/ibanner56/CallersCompendium/issues/1423)
  ("Publish a dance or program to Athenaeum and import one by phrase").
- **Deciders**: @ibanner56
- **Relates to**: [ADR-004](004-device-sync-and-athenaeum.md) (Device Sync
  and Athenaeum) and [the sync specification](../design/sync-spec.md). If
  accepted, both need the additions §6 and §7 list.

## Context

### The problem

A caller who wants to hand another caller one dance, or one evening's
program, has these routes today:

- **A share file** (`.ccshare`, or the same bytes as `.json`), built by
  `buildDanceShareBundle` and `buildProgramShareBundle` in
  `app/lib/src/export/` and moved by the system share sheet. The recipient
  opens the file and meets import review.
- **A dance code**: the dance's share file, compressed, as a `ccdance://`
  link drawn as a QR code (`app/lib/src/export/dance_code.dart`). No
  network. Dances only, and only those short enough to fit.
- **Handing over a sync ID.** That gives the other person the whole library
  with full read, write and delete (ADR-004, "The sync ID is the address of
  a shared store"). It is the wrong tool for one dance.

Issue 1423 asks for a fourth: publish one dance or one program to Athenaeum,
tell the other caller a phrase, and let them import it by typing the phrase,
without pairing.

### The maintainer's two requirements

Stated on 22 December 2026 when this proposal was commissioned:

1. It must avoid sprawling feature creep: the smallest design that lets one
   caller hand another a dance or a program.
2. It must be protected against malicious use, both in the content pushed
   and in intentional or unintentional overuse that impacts or disrupts the
   service.

### What the code does today

The issue and ADR-004 make claims this design depends on. Each was checked
against the code at commit `b9ceae698`; the ones that change the design are
recorded here.

| Claim | What the code does |
| --- | --- |
| "Publish carries only `shareable` fields, enforced by the generated allow-list and the server" (issue 1423) | Partly. The server runs the allow-list only on a blob shaped like a record envelope (a JSON object with `kind`, `id` and `body`). Any other blob is stored unchecked: `_validateBlobAllowList` in `server/lib/src/athenaeum_app.dart` returns early, and `server/test/athenaeum_app_test.dart` pins four arbitrary bytes being accepted. The spec permits this (§7.2, "Record-like envelope detection"). So a store can already hold 250 MB of arbitrary bytes. |
| "Publish writes the selected records as ordinary … blobs" (issue 1423, suggested shape) | That would publish more than a share file does. The registry flags 13 synced entries as deliberately withheld from share files (`notInShareFiles` in `packages/compendium_core/lib/src/privacy/field_registry.dart`): a program's pay (amount and currency), Perform dialect, archived state, five calendar stamps and applied event rules, a placeholder slot's saved search, a dance's star rating, and the notes on the caller's own figures. A sync record carries them. `sanitizeDanceForShare` and `sanitizeProgramForShare` (`app/lib/src/export/share_sanitization.dart`) are what strip them from a share file, and the sync codec does not call those. |
| A store unused for 30 days is removed (ADR-004, constraint 5) | True, and "used" includes reads: `_authenticate` calls `store.touch` for every request that resolves the store, `GET` included. A store that anyone keeps reading never expires. |
| Anyone holding the sync ID can write (ADR-004; issue 1423, "read-only is client behaviour") | True. Any holder can replace any device's manifest, add manifests, or `DELETE /v1/store`. Manifests are overwritten in place with no version or history. |
| The operator can act on abuse (ADR-004, "A break-glass path for abuse investigation exists") | The only operator command is the audited break-glass *read* of one manifest or one blob, and it needs the sync ID (`server/bin/athenaeum.dart`). There is no command to remove a store, and no takedown procedure in `docs/dev/athenaeum-operations.md`. |
| "Pulled records go through the existing import review" (issue 1423) | The review and its importer (`CompendiumArchiveImporter`) take an archive, not sync records. Eight record kinds have archive-shaped bodies; the caller's own figures do not (they sync as `glossaryEntry` records and travel in a share file as `userFigures`). A bridge would be new code. |
| A share file cannot carry private fields | The *sender* strips them. The *importer* copies whatever the file holds: `buildArchivePrograms` copies pay and Perform dialect, and `_venueWithId` copies the address and both contact blocks (`packages/compendium_core/lib/src/imports/compendium_archive_import.dart`). A hand-made file can set them. |
| Import never overwrites without a choice | True for dances, programs and venues. One exception: a difficulty level in the file whose id the recipient already has is upserted without a choice, so its label and position are replaced (`_commitDifficultyLevels`, same file). Undo restores it. The three shipped levels have fixed ids, so any file can reach them. |

Three constraints from ADR-004 bound every option and are not reopened
here: no confidentiality encryption (constraint 1), so anything Athenaeum
holds is readable by its operator; no accounts and no sign-in (constraint
6); and whatever we run must be self-hostable and optional (constraint 4).

## Decision

*Proposed.* Add one new thing to Athenaeum, a **published item**, and two
actions to the app, **publish** and **import by phrase**. A published item
is a copy of one share file, held under a phrase, that cannot be changed
after it is stored and is removed 30 days after it was published.

It is deliberately *not* a sync store, and importing one is deliberately
*not* a sync pass.

### 1. The smallest design

**What is published.** Exactly the bytes **Share dance file** or **Share
program and dances** would produce for that dance or program
(`ArchiveSerializationMode.share`), with one difference: a venue's contact
people are never included, and the app does not ask. Nothing else is new:
no new file format, no new record kind, no change to the sync wire format.

**Publish.** From the dance or program export menu:

1. The app builds the share bundle and shows what is about to be published
   and who will be able to read it (§7).
2. On confirmation it generates a phrase and sends one request,
   `POST /v1/published`, carrying the bundle.
3. It shows the phrase, with **Copy**. The app does not keep it.

**Import.** From **Import…**, **From a phrase…**:

1. The user types the phrase. The app sends one request,
   `GET /v1/published`.
2. The bytes go through the same checks as a share file the user opened
   (§4), then to the existing import review. Nothing is added until the
   user confirms, and the result offers **Undo** as it does today.

**Unpublish.** The same screen, after the phrase has found an item, offers
**Remove from Athenaeum**, which sends `DELETE /v1/published`. An item
nobody removes is deleted by the server 30 days after it was published.

**The phrase.** Five words from the same list the sync ID uses, always
generated, never chosen. Five rather than four so that it cannot be
mistaken for a sync ID in either direction (the server rejects a
four-word phrase here and a five-word one on every store route), and
because the number of live items may grow well past the number of stores
(§2, "A phrase guessed").

**The endpoints.** Three, on the server Device Sync is configured to use
(the default Athenaeum unless the user changed it), shown on both screens:

| Method | Path | Purpose |
| --- | --- | --- |
| `POST` | `/v1/published` | Store one item under the phrase. `201`; `409` if the phrase has ever held an item that has not yet reached its expiry time. |
| `GET` | `/v1/published` | Return the item. `404` if there is none. |
| `DELETE` | `/v1/published` | Remove the item's content now. `204`; `404` if there is none. |

The phrase travels as the sync ID does: in the `Authorization` header, never
in a URL, and the server keeps only an HMAC of it. The key is derived with a
different label from a store's, so a published phrase names no store and a
sync ID names no published item.

**What the app does not do.** It keeps no list of published or imported
phrases, adds no setting and no database column, runs nothing in the
background, and never retries a request by itself.

### What is explicitly out

Each of these is tempting and each is refused. A later ADR may reopen one;
this design must not grow into it.

| Extension | Why it is refused |
| --- | --- |
| Browsing, search, a directory, "recent items" | An item reachable only by its phrase is an unlisted handover between two people. A listing makes Athenaeum a public host, which needs moderation, identity and a takedown operation that a one-maintainer project cannot staff. |
| Comments, ratings, likes, download counts | Each is a second kind of user content with its own abuse cases, and none helps hand over a dance. |
| Accounts, publisher names, "published by" | ADR-004 constraint 6. A typed name is unverifiable and is personal data. |
| Updating a published item | Write-once is what lets a recipient trust that the phrase they were told still names the same content (§2). To change something, publish again and send the new phrase. |
| Subscribing to an item, or refreshing an imported one | Import is a one-time copy. A subscription is sync between strangers, with every merge problem ADR-004 solved only for one person's own devices. |
| A shelf: many items under one phrase | One item per phrase. A shelf needs listing, per-item removal and a growing quota. A program already carries its dances. |
| Publishing a whole collection, or several programs at once | That is backup or sync. The size limit (§3) excludes it. |
| Importing from someone's sync store by its sync ID | It requires the other caller to hand over the address of their whole library, which is the thing this feature exists to avoid. It also needs the read-only sync mode issue 1423 describes (§5). |
| Choosing your own phrase | A chosen phrase is guessable. ADR-004 allows it for a sync ID because refusing one locks a user out of their own data; nothing here needs that. |
| A link, QR code or web page for a published item | A web page is public hosting. A link or code is plausible later, but the dance code already covers the in-person case with no server. |
| Renewing or extending an item | A fixed life bounds what the server holds and removes the "kept alive by reads" problem. Publish again. |
| Ticking venue contacts into a published item | `venues.contact*` is `deviceLocal`: its registry note allows a ticked share file and says the field "still never reaches Device Sync or other project-operated infrastructure". |
| Read-once items | A program often goes to several callers, and a failed import would burn it. |
| End-to-end encryption under the phrase | ADR-004 constraint 1. |
| Telling the publisher who imported | It needs publisher identity and a return channel. |
| An in-app "report this item" button | Reports go to the contact address the privacy policy already gives (§3). A button needs a queue someone watches. |
| Publishing glossary entries, saved searches, dialects or settings by themselves | Only what a share file already carries. |

### 2. Threat model, as abuse cases

For each: what the design does, what that costs, and what risk is left.

**Hostile or illegal content pushed.**
*Does:* the server accepts only a body that parses as a share archive whose
keys are all on the published allow-list (§3), no larger than the size
limit; it is plain text in known fields, reachable only by phrase, never
listed, and gone in 30 days. The operator can remove an item by its phrase,
and can remove all of them (§3).
*Costs:* server-side parsing of every published body; an operator procedure
for reports, which does not exist today for stores either.
*Left:* the free-text fields hold whatever is typed, so an item can carry
abusive text, a link to a harmful site, or encoded data, for up to 30 days,
readable by anyone given the phrase. The operator cannot find such an item
without being told its phrase. This is smaller than what a sync store
already allows (250 MB, unchecked, for as long as it is read).

**Copyrighted choreography or text.**
*Does:* nothing beyond the above. ADR-004 states the maintainer's position
that choreography is not copyrightable. This proposal did not check that
claim and does not rely on it: a walkthrough or calling notes copied from a
book are prose whatever the figures are.
*Costs:* a published contact route and the removal command.
*Left:* a caller can pass on a dance its author did not want passed on,
exactly as a share file does. The difference is that the copy sits on a
server the project runs. How takedown requests are received and answered is
the maintainer's decision (§8, question 9).

**Third parties' personal data.**
*Does:* carries what a share file carries and no more. Venue addresses, a
choreographer's email, location and deceased mark are `deviceLocal` and are
stripped by the sender. Venue contact people are never included (above).
The server's allow-list refuses those keys, so a modified client cannot
publish them in their own fields either.
*Costs:* a published program arrives without contact people, where a share
file could carry them with a tick.
*Left:* three things, all true of a share file today. Names travel:
choreographers (`thirdParty`, `shareable`, by the registry's stated
reasoning about published authorship) and a program's caller, band and
guest callers (the registry marks that classification "CONTESTED").
Free-text notes travel as typed, so a phone number in a venue note travels.
And none of those people know. What is new is who can read it: the
operator, and anyone who has the phrase, for up to 30 days.

**A phrase guessed or enumerated.**
*Does:* five generated words, about 2⁶⁴·⁶. By the sync spec's own
arithmetic (§8, *Enumeration*: 1.58 × 10⁸ guesses a year per address at the
per-IP rate), 10,000 addresses guessing for a year against 50,000 live
items expect about 0.003 finds. At four words (about 2⁵²) the same attack
expects about 18. Wrong guesses count against the existing failed-resolution
limits.
*Costs:* one more word to say or type.
*Left:* effectively none for a generated phrase. A finder could read and
remove one item.

**A phrase leaked, forwarded or posted.**
*Does:* nothing prevents it; a phrase is meant to be told. Whoever has it
can read the item and can remove it. They cannot change it.
*Costs:* none.
*Left:* a phrase posted to a mailing list makes the item readable by the
list, and any one reader can remove it. The publisher still has the
original and can publish again.

**A published item altered after the recipient was told.**
*Does:* an item is write-once. `POST` to a phrase that holds an item is
`409`. After `DELETE`, the phrase stays reserved until the time the item
would have expired, so nobody can remove an item and store different
content under the same phrase.
*Costs:* no editing; a reserved key row (an HMAC and two times, no content)
kept for up to 30 days.
*Left:* after the 30 days the phrase is free, and someone who knows it
could publish something else there. A recipient importing a month late
would see that content in import review. A hostile *server* can serve
anything (below).

**Storage exhaustion, by one client or by many.**
*Does:* an item is at most 256 KiB. One address may publish 5 items, then
5 an hour. The server accepts at most 20 a minute in total, and holds at
most 1 GiB of published items; past that, publishing answers `507` and
alerts the operator. The existing free-space floor still applies. Published
items have their own budgets, so none of this spends a sync store's.
*Costs:* a caller publishing a sixth item within the hour waits; callers
behind one shared address share the five.
*Left:* an attacker with many addresses (one IPv6 /48 holds 65,536 of the
/64 networks the limits are keyed by) can fill the 1 GiB in about three and
a half hours at the server-wide rate, and then nobody can publish until
items expire or the operator purges them. Sync is unaffected, and every
published item is a copy whose loss costs its publisher nothing, so purging
is always safe.

**Bandwidth exhaustion.**
*Does:* reads are bounded by the existing per-IP request rate (5 a second)
and a new per-item rate (1 a second, burst 60). A read returns at most
256 KiB, a quarter of what a blob `GET` returns today.
*Costs:* a phrase read out to a hall of more than 60 callers at once makes
some wait a few seconds.
*Left:* a many-address attacker can pull one item at 256 KiB a second,
indefinitely. That is less than the same attacker can already pull from a
store they created.

**A buggy client in a retry loop.**
*Does:* the reference client sends one request per tap and never retries by
itself. A repeated `POST` to the same phrase is `409`, stores nothing and
counts as a failed resolution (10 a minute per address, then `429`). A loop
of new phrases meets the per-address publish limit after five.
*Costs:* a lost response means the user taps again. The client answers its
own `409` by reading the item back and comparing it with what it sent.
*Left:* a third-party client can still spend its own address's budgets, and
with them those of anyone sharing that address.

**Amplification through import.**
*Does:* import fetches one item from one server and nothing else. Nothing
in an imported record is fetched automatically: links are stored as text
and open only when tapped, and only for `http` and `https`
(`tryParseHttpUrl`). An item is bounded in size and in number of records
(§4), so one phrase cannot make a device do unbounded work.
*Costs:* none.
*Left:* imported records sync to the importer's own devices like any other
import, so accepted junk reaches their own store, and only theirs.

**A hostile item aimed at the importing device.** See §4.

**A hostile or compromised server.**
*Does:* the importing device trusts the server for nothing but delivery. It
applies every check in §4 itself. The phrase is sent only to the configured
endpoint, under the transport rules sync already has (TLS, certificate
verification, same-origin redirects only; sync spec §8).
*Costs:* none.
*Left:* a server can serve different content from what was published, and
can read every item. Both are disclosed.

**A sync ID mistaken for a published phrase, or the reverse.**
*Does:* different word counts and separate keys. A sync ID typed into
**From a phrase…** is rejected by shape before any request. A published
phrase typed into Device Sync's **Connect** is rejected the same way, so
nobody can attach their library to a published item.
*Costs:* none.
*Left:* a user can still tell someone their sync ID by mistake. The
screens name the two things differently (§8, question 14).

### 3. Service protection in concrete terms

Every value below is this proposal's choice, not a ruling, and the operator
may tune each as it may the limits in sync spec §5.4. The "today" column is
what `server/` enforces now, for comparison.

| Limit | Proposed for published items | A sync store today |
| --- | --- | --- |
| Size | 256 KiB decoded, one request | 1 MB a blob, 16 MB a manifest, 250 MB and 100,000 blobs a store |
| Content check | Must parse as a share archive; every key on the published allow-list; at most 1 program, 100 dances and 500 records | Allow-list on record-shaped blobs only; other blobs unchecked |
| Lifetime | 30 days from publishing, fixed; reads do not extend it | 30 days from the last request, reads included |
| Change after storing | None (write-once); removal only | Any holder may overwrite or delete |
| Creation rate, per client address | 5, refilled at 5 an hour | The same, for store creation |
| Creation rate, server-wide | 20 a minute | 60 a minute |
| Total held, server-wide | 1 GiB; `507` beyond | No total; the 1 GiB free-space floor only |
| Read rate | Existing per-address row (5 a second, burst 300), plus 1 a second, burst 60, per item | Per-address row, plus 15 a second, burst 600, per store |
| Wrong phrase | Counts against the existing failed-resolution rows (10 a minute per address; 1,000 a minute server-wide) | The same |
| Uploads in flight | `POST` counts as a large-body request (4 per address, 16 server-wide, 60-second body deadline) | The same |

All of it is enforced in the server process, where the existing limits
are, behind the same proxy rule that gives the server the real client
address (sync spec §7.5, requirement 6). The 256 KiB figure is an estimate:
the spec measured a median dance at 1.7 KB and a program at 4 KB on the
wire, which puts a twenty-dance program near 40 KB, but share bundles were
not measured for this proposal and must be before the number is fixed.

**The published allow-list** is generated from the registry, as the sync
allow-list is: every `shareable` field that is not `notInShareFiles`, for
the eight record kinds a share file carries, plus the share-only
`userFigures` shape. It lives in `compendium_core`, so the server and the
importing client read one definition.

**What the operator can see.** The number of live published items and
their total size, and alerts when the total or the server-wide rate
refuses a publish. Not who published what: the server stores no address,
and the reference access log records no request target.

**What the operator can do.** Three commands, each audited in the
break-glass log as reads are today (sync spec §7.4):

- read one published item, given its phrase (the existing break-glass read,
  extended);
- remove one published item, given its phrase;
- remove every published item.

The last is the blunt remedy for a flood. It is safe because an item is
always a copy.

**Reports.** Someone who wants an item removed sends its phrase to the
contact address in the privacy policy. Without the phrase the operator
cannot find an item, and this proposal adds no way to search content.

**What an honest user meets at a limit.** Every refusal names the fallback
that already exists.

| Situation | What the app says, in substance |
| --- | --- |
| The bundle is over the size or count limit | This is too large to publish. Share it as a file instead. (Offers **Share file**.) |
| Sixth publish in an hour from one address | Too many items were published from this network recently. Try again in *n* minutes, or share a file. |
| The server is full, or refusing publishes | Athenaeum can't take published items right now. Share a file instead. |
| Nothing under the phrase | Nothing is published under that phrase. It may have been mistyped, removed, or have expired; published items last 30 days. |
| The server does not offer the feature | This server can't hold published items. |

The last row is how an older self-hosted server answers a `POST`. For a
`GET` it answers `404`, which the client cannot tell from "nothing under
that phrase"; that is accepted.

### 4. What the importing device trusts

Nothing, beyond that the bytes came from the configured server over TLS.
Before anything touches the collection:

1. **Size.** The response is read with a hard cap at the item limit, so an
   oversized or endless body is abandoned, not buffered.
2. **Intake.** The bytes go through `ArchiveIntakeService.validateBytes`,
   the check a shared file gets: UTF-8, a JSON object, at least one dance or
   program, not a backup. It writes nothing.
3. **Decoding.** `decodeArchive` sanitises every string
   (`sanitizeImportedText`), bounds figure nesting, and skips a malformed
   record instead of failing.
4. **Counts.** More than 1 program, 100 dances or 500 records is refused.
   A file has only a warning at 500 (`kSharedBundleSoftCapEntities`); for
   content pulled from a server this is a refusal.
5. **Withheld fields are dropped again.** The receiver runs the decoded
   archive through the sender's own strip (`sanitizeDanceForShare`,
   `sanitizeProgramForShare`, the venue address and contact strip, the
   choreographer strip). So pay, a star rating, an address or a contact
   person placed in a hand-made item never reaches the plan. This is new:
   the file path does not do it today (Context, and §8 question 13).
6. **Import review.** The existing screen and importer, unchanged. Nothing
   is written until the user confirms. A dance that is new defaults to
   **Add**; one the importer recognises defaults to **Skip**; a program is
   always a new copy; a venue is matched or added, never overwritten; every
   record gets a fresh id; nothing is ever deleted; and the result offers
   **Undo**.
7. **The item says nothing about who sent it.** A share file carries no
   sender, and the import screen must not imply one.

Existing dedupe applies as it does to a file. Two points follow from that
and are stated so they are not discovered later:

- The importer recognises a re-import by a key the *file* supplies. A
  hostile item can therefore make one of its dances appear as a re-import
  of one the recipient has. The default for that row is **Skip**, and
  replacing the local dance needs the user to choose **Re-import** or
  **Link** on it.
- **The difficulty-level overwrite** (Context) applies to this path as to a
  file: an item can replace the label and position of a level the recipient
  already has, with no choice offered. For content from a stranger's phrase
  that is not acceptable, and issue 1423's own acceptance criteria rule it
  out ("never delete or silently overwrite an existing local record"). The
  importer should stop relabelling an existing level on any import path
  before this ships (§8, question 12).

A harmful link in an imported dance is opened only if the user taps it.
That is the same exposure as a file and is left as it is.

### 5. The read-only pull, and the sync invariants

Issue 1423 says import needs a read-only sync path: a pass that issues
only `GET`s, attaches nothing and applies nothing without consent. **In
this design there is no such path, because import does not touch a store.**
It is one `GET` of a different resource, and what comes back goes to the
importer, not to the merge.

What the issue's acceptance criteria become:

- A recording HTTP client proves that import sends exactly one
  `GET /v1/published` and nothing else, and that publish sends exactly one
  `POST /v1/published`.
- A missing item is reported and no creation request follows.
- Import and publish write no sync ID, device ID, epoch, baseline or any
  other setting, and behave the same with Device Sync on, off or never
  configured.
- The single-flight rule (sync spec §6.12) is untouched: these requests
  use their own client and are not passes.

Effect on the spec's standing invariants:

- **I1 and I2** (§6.5) govern writes. Import writes through
  `CompendiumArchiveImporter`, which already exists and is already inside
  the ratchets. There is no new write path.
- **Absence never deletes; tombstones; last-writer-wins; the epoch.** None
  is reachable: no manifest is read and nothing is merged.
- **`tools/ci/check_sync_invariants.py`** checks source shapes, not
  behaviour. Two of its rules reach the new code. A new client file in a
  sync unit must import and call the one shared `normalizeSyncId`, which the
  published phrase should use anyway (trim, NFC, lowercase), with its own
  five-word structural check beside it. And the certificate-hatch scan
  covers it like everything else. Its other rules (soft-delete joins, raw
  and typed I1/I2, the single `normalizeTitle`, no interactive upsert under
  `sync/`) are not touched, provided the importer bridge lives outside
  `packages/compendium_core/lib/src/sync/`.
- **Enablement** (§6.1: "An unconfigured app MUST make no sync-related
  network call") needs one sentence added. Publishing and importing are
  requests the user starts, like the imports the app already makes, and
  they are not Device Sync.

### 6. Server and specification changes

This design changes the server, which issue 1423 hoped to avoid. The
changes are additions; nothing about stores, blobs or manifests moves.

- Three routes, a `published` table (key, expiry time, size, body) in the
  existing database, a row in the hourly sweep, and the generated
  allow-list.
- Sync spec: the endpoints in §5.2, the limits in §5.4, storage and
  expiry in §7, the allow-list in §7.2, the operator commands in §7.4, the
  enumeration arithmetic in §8, and conformance vectors in §9. The record
  wire version does not change.
- The server must be deployed before a client that offers the feature, and
  again before any client adds a field to what a share file carries, as it
  must for sync (§7.2, "Deployment ordering").

### 7. Privacy wording and disclosures that would change

All of it is the maintainer's wording to decide. This lists what becomes
untrue or incomplete, not replacement text.

**The privacy policy** (`site/privacy/index.html` and its mirror
`docs/dev/store-submission/privacy-policy.md`; the effective date moves):

- §5 says a share "does not pass through us". A published item does.
- §5 says there is "no public feed, messaging, or social component". That
  stays true, and is why browsing is refused, but a reader should not have
  to work that out.
- §3's list of network connections needs an entry for publishing and for
  importing by phrase, including that both contact the sync service even
  when Device Sync is off.
- §2 and §7 describe what the service holds and for how long only for
  Device Sync. Published items have a different rule: 30 days from
  publishing, removable at once by anyone with the phrase, readable by the
  operator.
- §1's paragraph on names of other people covers them by its reasoning but
  speaks only of sync.
- If a takedown route is offered (§8, question 9), it belongs in §10 of
  the policy.

**The registry and its documents.** No new persisted field, so no new
entry. Three texts need widening: the `notInShareFiles` doc comment
("share files a caller sends to another caller") to say a published item
is one; `_venueContactConsentNote`, to say publishing never offers the
tick; and `app/test/privacy/share_bundle_egress_test.dart`, to cover the
published bundle. `docs/dev/data-classification.md` is generated and
follows.

**New disclosures in the app.** Before publishing: that anyone who has the
phrase, and whoever runs the server, can read the item; that it cannot be
edited; that anyone with the phrase can remove it; that it is removed after
30 days; what is included and what is left out; and that notes travel as
typed and credited names travel. Before importing: that the content is
whatever was published under that phrase, by someone the app cannot name.

**Existing wording that must not be reused.** Device Sync's
`settingsSyncPairingBearerBody` ("There is no version of a phrase that
does less") and `settingsSyncIdCopied` ("paste it only on a device you
own") are true of a sync ID and false of a published phrase. The two need
different nouns.

**Other documents:** `docs/user/sharing.md`, `docs/user/imports.md`,
`docs/user/device-sync.md` (a pointer saying this is not sync), an ADR-004
addendum (Athenaeum holds a second kind of thing; the operator gains
removal commands), `docs/dev/athenaeum-operations.md`, `docs/ROADMAP.md`,
and the store data-safety answers under `docs/dev/store-submission/`,
which this proposal did not review.

## Rationale

The design follows from one observation: **the thing to hand over already
exists.** The share file is the project's reviewed answer to "what may one
caller give another": the maintainer has ruled field by field on what it
leaves out, a registry-derived test enforces it, and the recipient's side
has a review screen, dedupe and undo. Publishing that file's bytes inherits
all of it. Publishing sync records inherits none of it.

The second observation is that requirement 2 cannot be met by client
behaviour alone. On a sync store, any holder of the phrase can write and
any read extends the lifetime; those are properties of the server. A
published item needs the opposite properties, so it needs to be a different
thing on the server.

### Alternatives considered

**A. A sync store per published item, read with a client-side read-only
pull** (issue 1423's suggested shape). Its real advantage is that it needs
no server change and works against servers already deployed. It loses on
facts checked above:

- Any recipient can replace or delete the item, so "altered after the
  recipient was told" has no defence but disclosure.
- Reads keep the store alive, so an item in use never expires.
- Each item is a full store: 250 MB and 100,000 blobs of quota, with
  non-record blobs unchecked.
- It publishes the 13 withheld entries unless a third projection (sync ∩
  share) is written and kept in step with two others.
- Import needs a new bridge from sync records to an archive, and a mapping
  for the caller's own figures, which sync and share files model
  differently.
- A recipient who types the phrase into Device Sync's **Connect** instead
  of import attaches to the item's store, and the attach uploads their
  whole library into it (sync spec §6.2 step 4), readable by every other
  recipient.
- It needs the read-only mode, whose correctness rests on not running
  several parts of a pass, each of which the issue lists as a hazard.

**B. The share file as one unchecked blob in a sync store.** No server
change and no bridge, but it rests on the server not checking non-record
blobs, needs a manifest entry claiming the blob is a record of some kind,
and keeps every write and lifetime problem of A.

**C. Share the sync ID, or publish into one's own store.** What exists. It
hands over everything.

**D. A server-enforced read-only credential for sync stores.** Solves
writes for A, at the cost of a second credential on every store and
changes through spec §5, §7 and §8. Far larger than three routes, and it
still leaves A's other problems.

**E. Check words: append a few words derived from the content's hash, so
the recipient's app detects a changed item without server support.** Two
words are about 26 bits, and a second bundle matching 26 bits of a hash is
found offline in seconds. Enough words to resist that are too many to say.

**F. Encrypt the item under a key derived from the phrase,** so the
operator cannot read it. ADR-004 constraint 1.

**G. A general paste or file host, or the user's own cloud storage.** It
sends callers' content to a third party under its terms, cannot check what
is stored, and is not self-hostable in ADR-004's sense.

**H. Keep share files, links and codes, and do nothing.** This is the
strongest alternative and should be weighed honestly. What publishing adds
is narrow: a handover when no file channel is convenient, for example read
over the phone, written on a card, or sent through a channel that drops
attachments; and a way to move a *program* without a file, which the code
cannot do. Against that, most channels that can carry a phrase can carry a
file; the project takes on a second kind of hosted content, a removal
procedure, and a privacy-policy change; and it is new server code. If the
maintainer has not seen callers struggle with files, doing nothing is a
sound choice, and §8 asks it first.

## Consequences

**Easier.** One caller can give another a dance or a program by saying
five words. The recipient needs no file handling and no pairing. Nobody
hands over a sync ID to share one dance.

**Harder, and accepted if this is accepted.**

- Athenaeum holds a second kind of content, readable by the operator, that
  is meant to be read by someone other than the person who put it there.
  That is a different kind of hosting from a relay for one person's
  devices, however small.
- The operator needs a way to receive and act on removal requests, and the
  commands to do it. Neither exists today.
- The privacy policy changes, and its promise that shares do not pass
  through us gains an exception.
- A published program cannot carry venue contact people. A share file
  still can.
- No editing, no renewal, no list of what you published. A caller who
  loses the phrase cannot remove the item; it expires.
- Anyone given the phrase can remove the item for everyone.
- Publishing can be denied to everyone by an attacker with many addresses,
  until the operator purges.
- Server-first deployment, for the feature and for every later change to
  what a share file carries. Self-hosters must upgrade to use it.
- The receiving-side strip and the count refusal make the phrase path
  stricter than the file path, until the file path is brought level.

## Revisit triggers

- Callers ask to update what they published, or to keep it longer than 30
  days, often enough that "publish again" stops being an acceptable answer.
- Reports of abusive or unwanted items arrive at all. One is enough to
  test whether removal by phrase is adequate.
- The published total or the server-wide publish rate refuses honest users
  outside an attack.
- Published items become a meaningful share of Athenaeum's storage or
  traffic.
- A caller tells someone their sync ID believing it was a published
  phrase, or the reverse.
- The share file's contents change in a way a server check cannot follow
  from the registry.
- ADR-004's constraint 1 is lifted, which would make encrypted items
  possible and change who can read one.

## 8. Questions for the maintainer

Each is open. The recommendation is the author's.

1. **Build this at all?** The alternative is to keep share files, links
   and codes only. *Recommendation:* build it, in exactly this small form,
   if you have seen callers held up by file sharing; otherwise close issue
   1423 as not planned. The cost is a second kind of hosted content and a
   removal procedure.
2. **A published item on the server, or a sync store per item?** The first
   changes the server; the second (issue 1423's shape) does not, and loses
   write-once, fixed expiry and the share file's field rules.
   *Recommendation:* the published item.
3. **Five words, or four like a sync ID?** *Recommendation:* five.
4. **How long does an item last?** Options: 30 days from publishing, fixed;
   something shorter (7 or 14 days); or 30 days from the last read, as
   stores work. *Recommendation:* 30 days, fixed.
5. **How big may an item be?** Proposed: 256 KiB, one program, 100 dances.
   *Recommendation:* those, after measuring real share bundles.
6. **Who may remove an item?** Options: anyone with the phrase; nobody (it
   only expires); or a separate removal code given to the publisher.
   *Recommendation:* anyone with the phrase. It keeps one thing to
   remember, and removal can only deny, never alter.
7. **Should the app remember what you published,** so you can remove it
   later without having kept the phrase? It would be a new stored value to
   classify. *Recommendation:* no. Show the phrase once.
8. **Should a published item carry exactly what a share file carries**
   (venue name, website, schedule, price, sponsor and notes; program and
   dance notes; credited names), minus contact people? Or less, for example
   no venue record? *Recommendation:* exactly the share file, so there is
   one rule to explain.
9. **How are removal and copyright requests handled?** Proposed: by email
   to the address already in the privacy policy, with the phrase; the
   operator removes by phrase. Whether to publish terms for what may be
   published is yours. *Recommendation:* the email route and the three
   operator commands; no terms page unless you want one.
10. **A 1 GiB total for published items?** For stores you chose a
    free-space floor over a total (sync spec §5.4, amended 2026-11-11).
    *Recommendation:* a total here, because a refused publish loses nothing
    and a full disk stops sync.
11. **The rates:** 5 publishes then 5 an hour per address; 20 a minute
    server-wide; 1 read a second per item, burst 60. *Recommendation:* as
    stated, tunable by the operator.
12. **Stop imports relabelling a difficulty level the recipient already
    has?** Today a share file can do this without asking.
    *Recommendation:* yes, on every import path, before this ships.
13. **Should the receiving device drop withheld fields** (pay, rating,
    address, contact people) from what it pulls? And should opening a
    *file* do the same, which it does not today? *Recommendation:* yes for
    the phrase path as part of this; decide the file path separately.
14. **What is it called?** "Publish" may suggest a public listing, and
    "phrase" is already Device Sync's word. *Recommendation:* "Share by
    phrase" and "Get by phrase", and a noun other than "sync phrase" for
    the five words.
15. **Which server?** Proposed: the one Device Sync is set to use, which is
    the default Athenaeum unless changed, even when Device Sync is off, and
    shown on both screens. *Recommendation:* that.
16. **The privacy-policy changes in §7.** *Recommendation:* accept the
    direction; the wording is yours.
