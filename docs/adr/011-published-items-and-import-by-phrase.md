# ADR-011: Published items on Athenaeum, and import by phrase

- **Status**: Rejected (22 December 2026), the day it was proposed. The
  maintainer answered §8 question 1, "Build this at all?", with no: the
  proposal seemed shaky given the numerous other share options, and the
  potential for abuse is significant. None of it was implemented. The rest
  is the proposal, kept as the record of what was weighed. Apart from the
  notes that record this decision and the erratum below, it is as first
  written: where it says what the design does or would change, nothing was
  built and nothing is planned.
- **Erratum (2026-12-23)**: Context, Decision §4 and §8 question 13 say a
  share file can rename or move a difficulty level the recipient has, and add
  one when every dance is skipped. That was true when this was written. It no
  longer is: issue #3231 fixed it for shared files, on its own account and not
  as part of this proposal (`docs/design/imports.md`, "Difficulty levels in a
  shared file"). The same issue made an import leave out the pay, currency,
  Perform dialect, dance rating and venue address a file holds, so the Context
  row on private fields and question 14 describe the code before it too; the
  contact people a file carries are still kept. The text below is left as
  written.
- **Roadmap item**: none. Proposed for
  [issue 1423](https://github.com/ibanner56/CallersCompendium/issues/1423)
  ("[Feature]: Publish a dance or program to Athenaeum and import one by
  phrase (read-only pull)").
- **Deciders**: @ibanner56
- **Relates to**: [ADR-004](004-device-sync-and-athenaeum.md) (Device Sync
  and Athenaeum) and [the sync specification](../design/sync-spec.md). Neither
  changes.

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

The maintainer set two requirements in the brief that commissioned this
proposal, on 22 December 2026. They are not recorded on the issue, so they
are restated here as the author received them:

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
| Publish carries only `shareable` fields, enforced by the generated allow-list and the server (issue 1423, design notes) | Partly. The server runs the allow-list only on a blob shaped like a record envelope (a JSON object with `kind`, `id` and `body`). Any other blob is stored unchecked: `_validateBlobAllowList` in `server/lib/src/athenaeum_app.dart` returns early, and `server/test/athenaeum_app_test.dart` pins four arbitrary bytes being accepted. The spec permits this (§7.2, "Record-like envelope detection"). So a store can already hold 250 MB of arbitrary bytes. |
| Publish writes the selected records as ordinary content-addressed blobs (issue 1423, suggested shape) | That would publish more than a share file does. The registry flags 13 synced entries as deliberately withheld from share files (`notInShareFiles` in `packages/compendium_core/lib/src/privacy/field_registry.dart`): a program's pay (amount and currency), Perform dialect, archived state, five calendar stamps and applied event rules, a placeholder slot's saved search, a dance's star rating, and the notes on the caller's own figures. A sync record carries them. `sanitizeDanceForShare` and `sanitizeProgramForShare` (`app/lib/src/export/share_sanitization.dart`) strip the dance and program fields from a share file, and the share-only figure writer (`archiveUserFigureToJson`) leaves the notes out. The sync codec uses neither. |
| A store unused for 30 days is removed (ADR-004, constraint 5) | True, and "used" includes reads: `_authenticate` calls `store.touch` for every request that resolves the store, `GET` included. A store that anyone keeps reading never expires. |
| Anyone holding the sync ID can write (ADR-004; issue 1423, "read-only is client behaviour") | True. Any holder can replace any device's manifest, add manifests, or `DELETE /v1/store`. Manifests are overwritten in place with no version or history. |
| The operator can act on abuse (ADR-004, "A break-glass path for abuse investigation exists") | The only operator command is the audited break-glass *read* of one manifest or one blob, and it needs the sync ID (`server/bin/athenaeum.dart`). There is no command to remove a store, and no takedown procedure in `docs/dev/athenaeum-operations.md`. |
| Pulled records are handed to the existing import review and commit path (issue 1423, suggested shape) | The review and its importer (`CompendiumArchiveImporter`) take an archive, not sync records. Eight record kinds have archive-shaped bodies; the caller's own figures do not (they sync as `glossaryEntry` records and travel in a share file as `userFigures`). A bridge would be new code. |
| A share file cannot carry private fields | The *sender* strips them. The *importer* copies whatever the file holds: `buildArchivePrograms` copies pay and Perform dialect, and `_venueWithId` copies the address and both contact blocks (`packages/compendium_core/lib/src/imports/compendium_archive_import.dart`). A hand-made file can set them. |
| Import never overwrites without a choice | True for dances and programs. Two exceptions, both in the same file. Difficulty levels keep the file's ids and are written before the user's row choices are applied (`_commitDifficultyLevels`, called first in `commit`): a level whose id the recipient already has is upserted, replacing its label and position, and a level they lack is added even if every dance is then skipped. The three shipped levels have fixed ids, so any file can reach them. And a venue in the file that exactly matches the import provenance of a venue the recipient deleted restores that venue. Undo reverses both. |

Three constraints from ADR-004 bound every option and are not reopened
here: no confidentiality encryption (constraint 1), so anything Athenaeum
holds is readable by its operator; no accounts and no sign-in (constraint
6); and whatever we run must be self-hostable and optional (constraint 4).

## Decision

*Rejected; see Status.* The decision is alternative H: keep share files,
links and codes, and do nothing.

What was proposed: add one new thing to Athenaeum, a **published item**, and
two actions to the app, **publish** and **import by phrase**. A published
item is a copy of one share file, held under a phrase, that cannot be changed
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
3. It shows the phrase, with **Copy**. The app holds the phrase in memory
   while that screen is open, so a failed request can be sent again, and
   stores it nowhere.

**Import.** From **Import…**, **From a phrase…**:

1. The user types the phrase. The app sends one request,
   `GET /v1/published`.
2. The bytes go through the same checks as a share file the user opened
   (§4), then to the existing import review. Nothing is added until the
   user confirms, and the result offers **Undo** as it does today.

**Unpublish.** The same screen, after the phrase has found an item, offers
**Remove from Athenaeum**, which sends `DELETE /v1/published`. An item
nobody removes is deleted by the server 30 days after it was published.

**The phrase.** Five words from the same list the sync ID uses, drawn by
the same generator (which skips hyphenated words and redraws a weak
result). The app always generates it and offers no way to type one when
publishing. That is the app's behaviour: the server can check only the
shape, so a modified client could publish under a weak phrase and would
expose only its own item. Five words rather than four so that it cannot be
mistaken for a sync ID in either direction (the server rejects a four-word
phrase here, and already rejects a five-word one on every store route),
and because the number of live items may grow well past the number of
stores (§2, "A phrase guessed").

**The endpoints.** Three, on the server Device Sync is configured to use
(the default Athenaeum unless the user changed it), shown on both screens:

| Method | Path | Purpose |
| --- | --- | --- |
| `POST` | `/v1/published` | Store one item under the phrase. `201`. If the phrase is in use or reserved: `200` when the body is byte-for-byte what is stored (a repeat of a request whose answer was lost), otherwise `409`. `413` over the size or count limit, `422` for a key outside the allow-list. |
| `GET` | `/v1/published` | Return the item and when it was published. `404` if there is none. |
| `DELETE` | `/v1/published` | Remove the item's content now. `204`; `404` if there is none. |

The phrase travels as the sync ID does: in the `Authorization` header, never
in a URL, and the server keeps only `HMAC-SHA256(pepper, phrase)` of it, as
it does for a sync ID. Published items live in their own table, and the
two shapes cannot collide (four words against five), so a published phrase
names no store and a sync ID names no published item.

**What the app does not do.** It stores no list of published or imported
phrases, adds no setting and no database column, runs nothing in the
background, and sends nothing the user did not just ask for: one request
per tap, and no automatic retry.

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
listed, and gone in 30 days. The operator can remove an item given its phrase,
and can remove all of them (§3).
*Costs:* server-side parsing of every published body; an operator procedure
for reports, which does not exist today for stores either.
*Left:* the free-text fields hold whatever is typed, so an item can carry
abusive text, a link to a harmful site, or encoded data, for up to 30 days,
readable by anyone given the phrase. The design gives the operator no
audited way to find such an item without its phrase, and gives someone who
objects to an item but was never told its phrase no route at all. (The
bodies are plaintext on the operator's disk, as store content is; ADR-004
calls access to that "a matter of policy rather than capability".) This is
smaller than what a sync store already allows (250 MB, unchecked, for as
long as it is read).

**Copyrighted choreography or text.**
*Does:* nothing beyond the above. ADR-004 says, under "Why full sync of
imported dances", that choreography is not copyrightable. This proposal did
not check that claim and does not rely on it: a walkthrough or calling
notes copied from a book are prose whatever the figures are.
*Costs:* a published contact route and the removal command.
*Left:* a caller can pass on a dance its author did not want passed on,
exactly as a share file does. The difference is that the copy sits on a
server the project runs. How takedown requests are received and answered is
the maintainer's decision (§8, question 10).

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
guest callers (the registry marked that classification "CONTESTED" until 22
December 2026; the maintainer had already ruled those names shareable).
Free-text notes travel as typed, so a phone number in a venue note travels.
And none of those people know. What is new is who can read it: the
operator, and anyone who has the phrase, for up to 30 days.

**A phrase guessed or enumerated.**
*Does:* five generated words, about 2⁶⁴·⁶. By the sync spec's own
arithmetic (sync spec §8, *Enumeration*: 1.58 × 10⁸ guesses a year per
address at the per-IP rate), 10,000 addresses guessing for a year against 50,000 live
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
*Does:* an item is write-once. `POST` of different content to a phrase
that holds an item is `409`. After `DELETE`, the phrase stays reserved
until the time the item would have expired, so nobody can remove an item
and store different content under the same phrase. Import shows when the
item was published.
*Costs:* no editing; a reserved key row (an HMAC and two times, no content)
kept for up to 30 days.
*Left:* after the 30 days the phrase is free, and someone who knows it
could publish something else there. A recipient importing a month late
would see that content, with a recent publish date, in import review.
Keeping the reservation longer would close this at the cost of keeping a
derived identifier longer than anything else the server holds (§8,
question 7). A hostile *server* can serve anything (below).

**Storage exhaustion, by one client or by many.**
*Does:* an item is at most 256 KiB. One address may publish 5 items, then
5 an hour. The server accepts at most 20 a minute in total, and holds at
most 1 GiB of published items; past that, publishing answers `507` and
alerts the operator. Only a `201` is charged to the publish limits; a
refused request is not. Publishing is also refused while free space is
below **twice** the existing free-space floor, so published items stop
being accepted before they can be what takes the disk to the point where
sync writes are refused.
*Costs:* a caller publishing a sixth item within the hour waits; callers
behind one shared address share the five. The operator must provision the
disk for the 1 GiB as well as for stores.
*Left:* two ways to deny publishing to everyone, both needing many
addresses (one IPv6 /48 holds 65,536 of the /64 networks the limits are
keyed by). Filling the 1 GiB takes about three and a half hours at the
server-wide rate; the operator can purge, which is always safe because
every item is a copy. Holding the 20-a-minute window with tiny items takes
about 240 addresses at 5 an hour each, never fills anything, and has no
remedy in this design, because the server keeps no address to act on.
Callers fall back to share files while it lasts. Published items are not
isolated from sync in every respect: they share the disk, the per-address
request rate, the failed-resolution limits and the large-body slots (§3).
An attacker holding all 16 large-body slots with slow uploads delays sync
uploads too, as the same attacker can today with manifest uploads.

**Bandwidth exhaustion.**
*Does:* reads are bounded by the existing per-IP request rate (5 a second)
and a new per-item rate (1 a second, burst 60). A read returns at most
256 KiB, a quarter of what a blob `GET` returns today.
*Costs:* a phrase read out to a hall makes the callers past the sixtieth
wait: the hundredth is told to try again in about 40 seconds.
*Left:* a many-address attacker can pull one item at 256 KiB a second,
indefinitely. That is less than the same attacker can already pull from a
store they created.

**A buggy client in a retry loop.**
*Does:* the reference client sends one request per tap and never retries by
itself. A repeated `POST` of the same bytes to the same phrase is answered
`200` and stores nothing; different bytes are `409`, which counts as a
failed resolution (10 a minute per address after a burst of 20, then
`429`). A loop of new phrases meets the per-address publish limit after
five.
*Costs:* a lost response means the user taps again.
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

**A recipient whose app points at a different server.**
*Does:* both screens name the server, and a server other than the default
carries the warning Device Sync already gives for one.
*Costs:* none.
*Left:* typing the phrase sends it to whatever server that app is set to
use. If that is not where the item is, the import fails with the same
"nothing under that phrase" a typing mistake gets, and that server's
operator now has a phrase they can use against the real one to read or
remove the item.

**A sync ID mistaken for a published phrase, or the reverse.**
*Does:* different word counts and separate keys. A sync ID typed into
**From a phrase…** is rejected by shape before any request. A published
phrase typed into Device Sync's **Connect** is rejected the same way, so
nobody can attach their library to a published item.
*Costs:* none.
*Left:* a user can still tell someone their sync ID by mistake. The
screens name the two things differently (§8, question 15).

### 3. Service protection in concrete terms

Every value below is this proposal's choice, not a ruling, and the operator
may tune each as it may the limits in sync spec §5.4. The "today" column is
what `server/` enforces now, for comparison.

| Limit | Proposed for published items | A sync store today |
| --- | --- | --- |
| Size | 256 KiB decoded, one request | 1 MB a blob, 16 MB a manifest, 250 MB and 100,000 blobs a store |
| Content check | Must parse as a share archive; every key on the published allow-list; at most 1 program, 100 dances, 500 records as `compendiumArchiveEntityCount` counts them, and 500 of the caller's own figures (the archive's existing cap) | Allow-list on record-shaped blobs only; other blobs unchecked |
| Lifetime | 30 days from publishing, fixed; reads do not extend it. A read checks the expiry time itself; the hourly sweep deletes the row | 30 days from the last request, reads included |
| Change after storing | None (write-once); removal only | Any holder may overwrite or delete |
| Creation rate, per client address | 5, refilled at 5 an hour; charged on `201` only | The same, for store creation |
| Creation rate, server-wide | 20 a minute; charged on `201` only | 60 a minute |
| Total held, server-wide | 1 GiB; `507` beyond. Also `507` below twice the free-space floor | No total; the 1 GiB free-space floor only |
| Read rate | Existing per-address row (5 a second, burst 300), plus 1 a second, burst 60, per item | Per-address row, plus 15 a second, burst 600, per store |
| Wrong phrase | Shares the existing failed-resolution rows (10 a minute per address, burst 20; 1,000 a minute server-wide) | The same |
| Uploads in flight | `POST` shares the existing large-body slots (4 per address, 16 server-wide, 60-second body deadline) | The same |

All of it is enforced in the server process, where the existing limits
are, behind the same proxy rule that gives the server the real client
address (sync spec §7.5, requirement 6). The 256 KiB figure is an estimate:
the spec measured a median dance at 1.7 KB and a program at 4 KB on the
wire, which puts a twenty-dance program near 40 KB, but share bundles were
not measured for this proposal and must be before the number is fixed.

The per-address and per-item request rows live in the server's bounded
table of recent keys, as the existing ones do, so they bound load and are
not exact counts.

**The published allow-list** is generated from the registry, as the sync
allow-list is: every `shareable` field that is not `notInShareFiles`, for
the eight record kinds a share file carries, plus the share-only
`userFigures` shape. It lives in `compendium_core`, so the server and the
importing client (§4, step 5) read one definition.

**What the operator can see.** The number of live published items and
their total size, and alerts when the total or the server-wide rate
refuses a publish. The server stores no address with an item. That is not
the same as the operator being unable to link one: the reference access
log records each request's client address, time, status and size (not its
target), and an item's expiry time gives away when it was published, so
someone holding both can match a publisher's address to an item by time.

**What the operator can do.**

- **Read one item, given its phrase:** the existing break-glass read,
  extended to published items and audited as it is today (sync spec §7.4).
  It stays a read.
- **Remove one item, given its phrase:** the same `DELETE /v1/published`
  any holder can send. No new command, and nothing but the running server
  writes to its database. The operator records the removal in the incident
  ticket, as the runbook already requires for a break-glass read.
- **Remove every item:** a start-up option on the server itself. It is the
  blunt remedy for a flood, and it is safe because an item is always a
  copy.

**Reports.** Someone who wants an item removed sends its phrase to the
contact address in the privacy policy. The app has no report button. This
proposal adds no way to search content, so a report without a phrase
cannot be acted on through any audited path.

**What an honest user meets at a limit.** Every refusal names the fallback
that already exists.

| Situation | What the app says, in substance |
| --- | --- |
| The bundle is over the size or count limit | This is too large to publish. Share it as a file instead. (Offers **Share file**.) |
| Sixth publish in an hour from one address | Too many items were published from this network recently. Try again in *n* minutes, or share a file. |
| The server is full, or refusing publishes | Athenaeum can't take published items right now. Share a file instead. |
| Nothing under the phrase | Nothing is published under that phrase on *server name*. It may have been mistyped, removed, published to a different server, or have expired; published items last 30 days. |
| Too many requests (`429`): the item is being read by many people at once, or this network has sent too many wrong phrases | Try again in *n* seconds. (The app does not retry by itself.) |
| The app is newer than the server and the bundle has a field the server does not know (`422`) | This server needs updating before it can take this. Share a file instead. |
| The server does not offer the feature | This server can't hold published items. |

Two rows are less exact than they read. A wrong phrase can be answered
`429` in place of `404` once the address's failed-resolution budget is
spent, which a hall behind one address can reach by mistyping. And an older
self-hosted server answers every method on this path `404`, so on import
the client cannot tell "this server has no such feature" from "nothing
under that phrase". This proposal leaves both as they are (§8, question
2).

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
4. **Counts.** The limits in §3 are applied again here; over any of them
   the item is refused. A file has only a warning at 500 records
   (`kSharedBundleSoftCapEntities`); for content pulled from a server this
   is a refusal.
5. **Only allow-listed fields survive.** Before decoding, the receiver
   drops every key that is not on the published allow-list, using the same
   generated definition the server checks against. So pay, a star rating,
   an address or a contact person placed in a hand-made item, or passed by
   a server that checks nothing, never reaches the plan. A key from a newer
   version is dropped, not refused. This is new: the file path does not do
   it today (Context, and §8 question 14).
6. **Import review.** The existing screen and importer. Nothing is written
   until the user confirms, and the result offers **Undo**. A dance that is
   new defaults to **Add**; one the importer recognises defaults to
   **Skip**; a program is always a new copy. Dances, programs, slots,
   venues, tags, sources and custom fields get fresh ids. Nothing is
   deleted. The two exceptions in Context apply and are taken up below.
7. **The item says nothing about who sent it.** A share file carries no
   sender, and the import screen must not imply one.

Existing dedupe applies as it does to a file. Two points follow from that
and are stated so they are not discovered later:

- The importer recognises a re-import by a key the *file* supplies. The
  keys of dances from widely imported sources are public, so a hostile item
  can make its dances appear as re-imports of dances the recipient has
  without ever having shared with them. The default for such a row is
  **Skip**. Replacing the local dance's choreography needs the user to
  choose **Re-import** or **Link**, but the review also has a bulk
  **Re-import** action that makes that choice for many rows in one tap.
- **Difficulty levels** (Context) are written without a choice, on this
  path as from a file: an item can replace the label and position of a
  level the recipient already has, and can add levels even when every dance
  is skipped. For content from a stranger's phrase that is not acceptable,
  and issue 1423's own acceptance criteria rule it out ("never delete or
  silently overwrite an existing local record"). The importer should stop
  doing both, on every import path, before this ships (§8, question 13).
- **A deleted venue can come back** (Context) if the item names a venue
  the recipient once imported and then deleted. The publisher would need
  that venue's original id, which only someone who shared it with them
  before has. Left as it is.

A harmful link in an imported dance is opened only if the user taps it.
That is the same exposure as a file and is left as it is.

### 5. The read-only pull, and the sync invariants

Issue 1423 says import needs a read-only sync path: a pass that issues
only `GET`s, attaches nothing and applies nothing without consent. **In
this design there is no such path, because import does not touch a store.**
It is one `GET` of a different resource, and what comes back goes to the
importer, not to the merge.

What the issue's acceptance criteria become:

- A recording HTTP client proves that one import sends exactly one
  `GET /v1/published` and nothing else, and that one tap of publish sends
  exactly one `POST /v1/published` and nothing else.
- A missing item is reported and no creation request follows.
- Import and publish write no sync ID, device ID, epoch, baseline or any
  other setting, and behave the same with Device Sync on, off or never
  configured.
- The single-flight rule (sync spec §6.12) is untouched: these requests
  use their own client and are not passes.

Effect on the spec's standing invariants:

- **I1 and I2** (sync spec §6.5) govern writes. Import writes through
  `CompendiumArchiveImporter`, which already exists and is already inside
  the ratchets. There is no new write path.
- **Absence never deletes; tombstones; last-writer-wins; the epoch.** None
  is reachable: no manifest is read and nothing is merged.
- **`tools/ci/check_sync_invariants.py`** checks source shapes, not
  behaviour, and scans `app/lib` and `packages/*/lib` only, so the server
  code is outside it. The certificate-hatch scan covers the new client code
  wherever it lives. The rule that every sync client unit imports and calls
  the one shared `normalizeSyncId` applies only to a file the script
  classifies as such by its path and name; the new client should be placed
  so that it does, and should normalise the phrase with that function
  (trim, NFC, lowercase), with its own five-word structural check beside
  it. The other rules (soft-delete joins, raw and typed I1/I2, the single
  `normalizeTitle`, no interactive upsert under `sync/`) are not touched,
  because this design adds no code that writes to the collection.
- **Enablement** (sync spec §6.1: "An unconfigured app MUST make no
  sync-related network call") is a normative sentence this design has to
  amend. Publishing and importing are requests the user starts each time,
  to the sync service, by people who may never have turned Device Sync on.
  They follow sync's transport rules (sync spec §8: TLS, the configured
  endpoint's origin only), not the guard the app's other imports use
  (`isBlockedImportHost` in `app/lib/src/data/import_io.dart`), which
  refuses the private hosts a self-hosted endpoint may have.

### 6. Server and specification changes

This design changes the server, which issue 1423 hoped to avoid. The
changes are additions; nothing about stores, blobs or manifests moves.

- Three routes, a `published` table (key, published and expiry times,
  size, body) in the existing database, a row in the hourly sweep, the
  generated allow-list, the start-up purge option, and the break-glass read
  extended to the new table.
- Every new column is classified in the server's own registry
  (`server/lib/src/privacy/server_field_registry.dart`), which a test
  ratchets against the schema. The body is third-party, shareable content,
  as `blob_files.body` is. What class the phrase's derived key takes is
  open: `storeAddress` is defined as the address of a shared store (§8,
  question 16).
- Sync spec: the endpoints in §5.2, the limits in §5.4, the enablement
  sentence in §6.1, storage and expiry in §7, the allow-list in §7.2, the
  break-glass read in §7.4, the enumeration arithmetic in §8, and
  conformance vectors in §9. The record wire version does not change.
- The server must be deployed before a client that offers the feature, and
  again before any client adds a field to what a share file carries, as it
  must for sync (sync spec §7.2, "Deployment ordering").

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
- §2 and §7 describe break-glass access and the diagnostic log for synced
  stores. Both would also cover published items: the operator could read
  one, and a refused request would leave its derived key in the diagnostic
  log, whose retention the spec requires be disclosed (sync spec §7.3).
- The policy should not say the service cannot tell who published an item
  (§3, "What the operator can see").
- If a takedown route is offered (§8, question 10), it belongs in the
  policy's §10.

**The registry and its documents.** The app stores nothing new, so the
app's registry gains no entry. The server's does (§6). Three texts need
widening: the `notInShareFiles` doc comment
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

**The name.** "Published" already means two other things here: the
developer-published collections the app can browse
(`app/lib/src/published_collections/`, and "Published collections" in the
privacy policy's §3), which are a catalogue of exactly the kind this
design refuses, and the `publishedSource` record. This document uses
"published item" as a working name only (§8, question 15).

## Rationale

The design follows from one observation: **the thing to hand over already
exists.** The share file is the project's reviewed answer to "what may one
caller give another": what it leaves out was settled field by field, by
the maintainer decisions cited in `share_sanitization.dart` and on
`notInShareFiles` in `data_classification.dart`; a registry-derived test
enforces it; and the recipient's side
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
- Its importer bridge would be new code under or beside
  `packages/compendium_core/lib/src/sync/`, inside the invariant checker's
  rules for that directory.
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

**I. Reserve a phrase for longer than its item lives,** or for good, so a
phrase can never name different content. Cheap (a key and two times a
row), but it keeps a derived identifier longer than the 30 days everything
else linkable is kept (ADR-004, "Even a derived identifier is linkable").
Offered in §8, question 7.

## Consequences

**Easier.** One caller can give another a dance or a program by saying
five words. The recipient needs no file handling and no pairing. Nobody
hands over a sync ID to share one dance.

**Harder, and accepted if this is accepted.**

- Athenaeum holds a second kind of content, readable by the operator, that
  is meant to be read by someone other than the person who put it there.
  That is a different kind of hosting from a relay for one person's
  devices, however small.
- The operator needs a way to receive and act on removal requests, and a
  procedure for it. Neither exists today.
- The privacy policy changes, and its promise that shares do not pass
  through us gains an exception.
- A published program cannot carry venue contact people. A share file
  still can.
- No editing, no renewal, no list of what you published. A caller who
  loses the phrase cannot remove the item; it expires.
- Anyone given the phrase can remove the item for everyone.
- Publishing can be denied to everyone by an attacker with many
  addresses. Purging cures a full quota; nothing in this design cures a
  held rate limit.
- Published items share the disk, the request and failure limits and the
  upload slots with sync, so they are not fully isolated from it.
- Server-first deployment, for the feature and for every later change to
  what a share file carries. Self-hosters must upgrade to use it.
- The receiving-side strip and the count refusal make the phrase path
  stricter than the file path, until the file path is brought level.

## Revisit triggers

These were written for a design in use, and lapse with it.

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

Question 1 was answered no on 22 December 2026, so questions 2 to 18 were
not answered and need no answer for this proposal. Questions 13 and 14 also
touch how the app imports share files today; rejecting this proposal decides
nothing about that. The recommendations are the author's, and so is every
value and rule above that a question does not name.

1. **Build this at all?** The alternative is to keep share files, links
   and codes only. *Recommendation:* build it, in exactly this small form,
   if you have seen callers held up by file sharing; otherwise close issue
   1423 as not planned. The cost is a second kind of hosted content and a
   removal procedure.
2. **A published item on the server, or a sync store per item?** The first
   adds to the server's interface: three routes on one new path, the
   phrase carried as a sync ID is, a new table, and the status codes in §1.
   The second (issue 1423's shape) changes no server, and loses write-once,
   fixed expiry and the share file's field rules. *Recommendation:* the
   published item, with the interface as §1 and §3 describe it, including
   the two inexact answers noted at the end of §3.
3. **Five words, or four like a sync ID?** *Recommendation:* five.
4. **How long does an item last?** Options: 30 days from publishing, fixed;
   something shorter (7 or 14 days); or 30 days from the last read, as
   stores work. *Recommendation:* 30 days, fixed.
5. **How big may an item be?** Proposed: 256 KiB, one program, 100 dances,
   500 records, 500 of the caller's own figures. *Recommendation:* those,
   after measuring real share bundles.
6. **Who may remove an item?** Options: anyone with the phrase; nobody (it
   only expires); or a separate removal code given to the publisher.
   *Recommendation:* anyone with the phrase. It keeps one thing to
   remember, and removal can only deny, never alter.
7. **How long is a phrase reserved after its item is removed?** Options:
   until the item would have expired (so at most 30 days), or longer, up to
   for good. Longer stops a phrase ever naming different content, and keeps
   a derived identifier past the 30 days the rest of the service observes.
   *Recommendation:* until the item would have expired, with the publish
   date shown at import.
8. **Should the app remember what you published,** so you can remove it
   later without having kept the phrase? It would be a new stored value to
   classify. *Recommendation:* no. Show the phrase once.
9. **Should a published item carry exactly what a share file carries**
   (venue name, website, schedule, price, sponsor and notes; program and
   dance notes; credited names), minus contact people? Or less, for example
   no venue record? *Recommendation:* exactly the share file, so there is
   one rule to explain.
10. **How are removal and copyright requests handled, and what may the
    operator do?** Proposed: requests by email to the address already in
    the privacy policy, with the phrase; no report button in the app; the
    operator can read one item through break-glass, remove one with the
    same request any holder can send, and purge all at start-up; no way to
    search content. Whether to publish terms for what may be published is
    yours. *Recommendation:* as proposed, and no terms page unless you want
    one.
11. **A 1 GiB total for published items, and refusing them below twice the
    free-space floor?** For stores you chose a floor over a total (sync
    spec §5.4, amended 2026-11-11). *Recommendation:* both here, because a
    refused publish loses nothing and a full disk stops sync.
12. **The rates:** 5 publishes then 5 an hour per address; 20 a minute
    server-wide; 1 read a second per item, burst 60; wrong phrases and
    uploads sharing the existing failure limits and upload slots.
    *Recommendation:* as stated, tunable by the operator.
13. **Stop imports writing difficulty levels without a choice?** Today a
    share file can relabel a level the recipient has, and add levels even
    if every dance is skipped. *Recommendation:* yes, on every import path,
    before this ships: never relabel an existing level, and add a level
    only with a dance that uses it.
14. **Should the receiving device keep only allow-listed fields** from what
    it pulls, dropping pay, rating, address and contact people? And should
    opening a *file* do the same, which it does not today?
    *Recommendation:* yes for the phrase path as part of this; decide the
    file path separately.
15. **What is it called?** "Publish" may suggest a public listing and
    already names two other things (§7, "The name"), and "phrase" is
    Device Sync's word. *Recommendation:* "Share by phrase" and "Get by
    phrase", a noun other than "sync phrase" for the five words, and a
    path and table name without "published".
16. **How is the phrase classified?** It is stored nowhere on a device, and
    the server keeps a key derived from it. `storeAddress` fits its
    handling (never logged, never stored in the clear) but is defined as
    the address of a shared store. *Recommendation:* widen `storeAddress`
    to cover it, in the app's registry text and the server's.
17. **Which server?** Proposed: the one Device Sync is set to use, which is
    the default Athenaeum unless changed, even when Device Sync is off,
    named on both screens, with Device Sync's existing warning when it is
    not the default. A phrase typed into an app pointed elsewhere goes to
    that server (§2). *Recommendation:* as proposed, accepting that.
18. **The wording changes in §7, the amendment to sync spec §6.1 (§5), and
    an ADR-004 addendum.** *Recommendation:* accept the direction; the
    wording is yours.
